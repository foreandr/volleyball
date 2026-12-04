shader_type spatial;
uniform bool sport_surface=false;
uniform float seam_strength=.08;
uniform vec4 perimeter : source_color = vec4(.59,.16,.22,1.);
uniform sampler2D crest : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec2 court_half_size = vec2(5.,9.);
varying vec3 court;
void vertex(){court=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
	vec2 i=floor(p),u=fract(p); u=u*u*(3.0-2.0*u);
	return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),u.x),u.y);
}
void fragment(){
	vec2 p=court.xz;
	float row=floor(p.x/0.095);
	vec2 board=vec2(p.x/.095,p.y/1.68+hash(vec2(row,3.))*5.);
	float seed=hash(floor(board));
	vec2 q=fract(board);
	// Long growth rings follow each board. Fade fine grain as the viewing
	// footprint widens so the boards don't shimmer from the match camera.
	vec2 grain_uv=vec2(p.x*92.+1.2*sin(p.y*2.+seed*30.),p.y*2.5);
	float grain_visibility=1.-smoothstep(.35,1.25,max(fwidth(grain_uv.x),fwidth(grain_uv.y)));
	float grain=mix(.5,noise2(grain_uv),grain_visibility);
	float growth=.5+.5*sin(q.x*17.+seed*5.+1.3*sin(p.y*1.15+seed*9.));
	growth=mix(.5,growth,1.-smoothstep(.28,1.6,fwidth(q.x)*17.));
	vec3 maple=mix(vec3(.575,.408,.255),vec3(.735,.552,.374),seed*.73+grain*.15+growth*.12);
	float edge=min(min(q.x,1.-q.x)*.095,min(q.y,1.-q.y)*1.68);
	float joint=1.-smoothstep(0.,max(.0015,fwidth(edge)),edge);
	ALBEDO=maple*(1.-0.11*joint);
	if(sport_surface){
		vec2 tile_edge=abs(fract(p*2.)-.5);
		float seam=smoothstep(.47,.50,max(tile_edge.x,tile_edge.y))*(1.-smoothstep(.01,.06,max(fwidth(p.x),fwidth(p.y))));
		vec2 edge_dist=abs(p-vec2(0.,4.))-court_half_size;
		ALBEDO=(max(edge_dist.x,edge_dist.y)<0.?mix(perimeter.rgb,vec3(.54,.48,.51),.64):mix(perimeter.rgb,vec3(.20,.23,.26),.66))*(1.-seam_strength*seam);
	}
	// Screen-printed school crest and perimeter paint sit beneath the varnish.
	vec2 mark_uv=vec2(.5-p.x/3.6,.5+(p.y-6.25)/3.6);
	if(all(greaterThanEqual(mark_uv,vec2(0.))) && all(lessThanEqual(mark_uv,vec2(1.)))){
		vec4 mark=texture(crest,mark_uv);
		ALBEDO=mix(ALBEDO,mark.rgb,mark.a*.91);
	}
	vec2 bounds=abs(p-vec2(0.,4.))-court_half_size;
	float outer=max(bounds.x,bounds.y);
	float band=smoothstep(.04,.06,outer)*(1.-smoothstep(.43,.45,outer));
	ALBEDO=mix(ALBEDO,perimeter.rgb*(1.+grain*.1),band);
	float scuff=noise2(p*vec2(8.,85.))*noise2(p*1.8);
	// Dust collects along the bleacher bases; pivoting shoes leave broken rubber arcs.
	float dust=smoothstep(5.6,8.0,abs(p.x))*smoothstep(.26,.73,noise2(p*1.7))*(.45+.55*noise2(p*42.));
	vec2 tile=floor(p/.67);
	vec2 d=fract(p/.67)-vec2(.32+.32*hash(tile),.48);
	float spin=hash(tile+9.)*6.283;
	d=mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*d;
	float rub=(1.-smoothstep(.007,.027,abs(length(d*vec2(1.,1.65))-.23)))*smoothstep(.02,.13,d.x)*step(.85,hash(tile+3.))*noise2(p*95.);
	ALBEDO=mix(ALBEDO,vec3(.17,.14,.10),dust*.32+rub*.46);
	float worn_finish=smoothstep(.22,.64,scuff);
	ROUGHNESS=clamp(.32+grain*.045+dust*.22+rub*.24+.17*worn_finish,.30,.79);
	SPECULAR=.46;
	float lanes=exp(-pow((abs(p.x)-2.7)/1.25,2.))*smoothstep(-5.,-2.,p.y)*(1.-smoothstep(5.,8.,p.y));
	CLEARCOAT=clamp(.44-.14*lanes-.30*dust-.20*rub-.10*worn_finish,.05,.44);
	CLEARCOAT_ROUGHNESS=.25+.13*lanes+.16*rub+.07*worn_finish;
}
