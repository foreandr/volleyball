shader_type spatial;
render_mode cull_disabled;
uniform int print_style; uniform vec3 inertia; uniform float motion; uniform float hem_y; uniform vec2 stride; uniform vec4 accent:source_color; varying float depth; uniform vec4 cloth:source_color; uniform sampler2D knit_surface:repeat_enable,filter_linear_mipmap_anisotropic; varying vec2 rest;
uniform sampler2D leg_number:source_color,filter_linear_mipmap_anisotropic;
uniform bool mirror_print = false;
float pleat_height(vec2 pattern,float hem,float ripple){
	float raised=pattern.x>0.?stride.x:stride.y;
	float pleat=sin(abs(pattern.x)*99.+pattern.y*31.);
	return hem*((.009+raised*.010)*pleat+motion*.014*ripple);
}
void vertex(){rest=UV2; depth=COLOR.r*.6-.3;
	float hem=1.-smoothstep(hem_y,hem_y+.22,rest.y);
	float ripple=sin(rest.x*47.+rest.y*25.-TIME*14.);
	float fold_height=pleat_height(rest,hem,ripple);
	VERTEX+=NORMAL*(.004+hem*(.013+motion*.012)+fold_height);
	VERTEX+=hem*inertia*.65;
	VERTEX.y+=hem*motion*.009*ripple;}
void fragment(){

	// A bound side vent gives the cuff clearance over the outside of the thigh.
	float side=smoothstep(.135,.19,abs(rest.x));
	// Dolphin hems sweep upward over the outer thigh. The rear panel hangs lower.
	float vent_depth=depth+.018;
	float vent_span=mix(.047,.080,smoothstep(-.012,.012,vent_depth));
	float sweep=1.-smoothstep(0.,vent_span,abs(vent_depth));
	float vent=side*(.043*sweep+.009*smoothstep(.01,.095,vent_depth));
	float edge_height=rest.y-hem_y-vent;
	if(edge_height<-.001) discard;
	float hem=1.-smoothstep(.005,.009,edge_height);
	float outer=smoothstep(.12,.17,abs(rest.x));
	float opening=.028+.034*(1.-smoothstep(hem_y,hem_y+.19,rest.y));
	float seam=abs(depth+.018)-opening;
	float panel=outer*(1.-smoothstep(-.002,.002,seam));
	// Open-knit side inserts end above the folded leg opening.
	vec2 cell=vec2(depth/.0042,rest.y/.0048);
	float detail=1.-smoothstep(.22,.8,max(fwidth(cell.x),fwidth(cell.y)));
	cell.x+=.5*mod(floor(cell.y),2.);
	float eyelet=1.-smoothstep(.12,.36,length(fract(cell)-.5));
	vec3 insert=accent.rgb*(1.12-.49*detail*eyelet*(1.-hem));
	if(print_style==1){panel=0.;}
	if(print_style==3){panel=outer*(1.-smoothstep(.002,.005,abs(abs(seam)-.014)));}
	if(print_style==4){panel=1.-smoothstep(.004,.009,abs(edge_height-.045-.22*abs(rest.x)));}
	ALBEDO=mix(cloth.rgb,insert,panel);
	float waistband=smoothstep(.984,.992,rest.y);
	ALBEDO*=1.-waistband*(.19+.055*cos(rest.y*1130.));
	ALBEDO=mix(ALBEDO,cloth.rgb*1.55,hem*.75);
	float topstitch=1.-smoothstep(.00065,.0015+fwidth(edge_height),abs(edge_height-.006));
	ALBEDO*=1.-.21*topstitch;
	float piping=outer*(1.-smoothstep(.001,.003+fwidth(seam),abs(seam)));
	ALBEDO=mix(ALBEDO,mix(cloth.rgb,accent.rgb,.42)*1.8,piping*.82);
	// Recover the changing pleat slope in view space so the gym lights
	// follow the raised thigh and the fabric settling around the cuff.
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 tx=cross(dy,NORMAL), ty=cross(NORMAL,dx);
	float area=dot(dx,tx);
	// Evaluate folds across the panel so lighting stays smooth across mesh edges.
	float fold_height=pleat_height(rest,1.-smoothstep(hem_y,hem_y+.22,rest.y),
		sin(rest.x*47.+rest.y*25.-TIME*14.));
	vec3 slope=(tx*dFdx(fold_height)+ty*dFdy(fold_height))*sign(area)/max(abs(area),.0000001);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-.65),vec3(.65))*.62);
	float folds=sin(rest.x*84.+rest.y*38.)*hem;
	vec3 yarn=texture(knit_surface,UV*28.).rgb;
	vec2 grain=(yarn.rg-.5)*.32;
	NORMAL_MAP=normalize(vec3(grain+vec2(folds*.12,.035*hem),1.))*.5+.5;
	ALBEDO*=.97+.06*yarn.b;
	// A smaller transfer on the left leg matches the player's jersey number.
	vec2 number_uv=vec2((rest.x-.105)/.072+.5,(hem_y+.085-rest.y)/.041);
	if(mirror_print) number_uv.x=1.-number_uv.x;
	if(FRONT_FACING && depth>.041 && all(greaterThanEqual(number_uv,vec2(0.))) && all(lessThanEqual(number_uv,vec2(1.)))){
		float ink=texture(leg_number,number_uv).a;
		ALBEDO=mix(ALBEDO,vec3(.86,.82,.72),ink*.94);
	}
	// The folded cuff exposes the reverse of the fabric during a raised stride.
	if(!FRONT_FACING){
		ALBEDO=mix(cloth.rgb*.61,cloth.rgb*.89,hem)*(.92+.16*yarn.b);
		NORMAL_MAP_DEPTH=.45;
	}
	ROUGHNESS=.78+.06*hem+.07*(yarn.b-.5);
}
