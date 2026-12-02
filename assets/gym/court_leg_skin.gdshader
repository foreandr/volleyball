shader_type spatial;
uniform vec4 skin_tint:source_color=vec4(1.); uniform sampler2D muscles:hint_normal; uniform sampler2D roughness_map; uniform float hem_y; uniform sampler2D skin_map:source_color; varying float y;
uniform vec2 knee_flex;
uniform vec2 calf_load;
uniform vec2 padded;
uniform float knee_height;
uniform float knee_center;
uniform float knee_depth;
uniform float open_back;
float rear_opening(float lateral,float height,float depth){
	float radius=length(vec2(lateral/.046,height/.031));
	return open_back*(1.-smoothstep(.37,.49,depth))*(1.-smoothstep(.92,1.,radius));
}
// Rounded foam face with lateral wings and articulation channels.
float pad_face(float lateral,float height){
	vec2 radius=vec2(lateral/.069,height/.070);
	return 1.-smoothstep(.72,1.06,length(radius));
}
float flex_channel(float lateral,float height,float bend){
	float line=abs(height+.014-abs(lateral)*.40);
	float lower_line=abs(height+.042-abs(lateral)*.24);
	float width=mix(.0035,.0075,bend);
	return max(1.-smoothstep(.0015,width,line),.72*(1.-smoothstep(.001,width*.8,lower_line)));
}
uniform int ankle_support; uniform int knee_support; uniform ivec2 ankle_options; uniform ivec2 calf_options; uniform ivec2 quad_options; varying flat int ankle_kind; varying flat int calf_kind; varying flat int quad_kind; uniform ivec2 knee_override=ivec2(0); varying flat int knee_kind; uniform float tights_hem = 2.; uniform vec4 sock_color:source_color;
uniform float sock_top; uniform vec4 sock_trim:source_color; uniform float striped;
uniform vec4 pad_color:source_color;
varying vec3 anatomy;
varying vec2 loads;
float contour(vec2 point,vec2 center,vec2 radius){
	vec2 d=(point-center)/radius;
	return exp(-dot(d,d));
}
varying float enabled_side;
varying float pad;
varying float knee_facing;
varying float foam;
varying float sock;
void vertex(){
	y=UV2.y;
	float flex=UV2.x>0.?knee_flex.x:knee_flex.y;
	float k=y-knee_height;
	int ankle=UV2.x>0.?ankle_options.x:ankle_options.y; ankle_kind=ankle==0?ankle_support:ankle-1; calf_kind=UV2.x>0.?calf_options.x:calf_options.y; quad_kind=UV2.x>0.?quad_options.x:quad_options.y;
	int selected_knee=UV2.x>0.?knee_override.x:knee_override.y;
	knee_kind=selected_knee==0?knee_support:max(0,selected_knee-2);
	float enabled=selected_knee>0 ? (selected_knee==2?1.:0.) : knee_support==0 ? (UV2.x>0.?padded.x:padded.y) : 0.;
	enabled_side=enabled;
	pad=enabled*(1.-smoothstep(.087,.094,abs(k)));
	float lateral=abs(UV2.x)-knee_center;
	float depth=.5+(COLOR.r*.6-.3-knee_depth)/.20;
	pad*=1.-rear_opening(lateral,k,depth);
	foam=pad*smoothstep(.49,.62,depth)*pad_face(lateral,k);
	knee_facing=depth;
	foam*=1.-mix(.24,.52,flex)*flex_channel(lateral,k,flex);
	sock=1.-smoothstep(sock_top,sock_top+.004,y);
	// Compress the sock inside the heel cup and release it above the collar.
	float inside_shoe=1.-smoothstep(.064,.117,y);
	float rolled_edge=pad*smoothstep(.073,.079,abs(k))*(1.-smoothstep(.083,.091,abs(k)));
	float ankle_shell=ankle_kind==2 ? .0045*(1.-smoothstep(.043,.061,abs(y-.148))) : 0.;
	float knee_shell=knee_kind==2 ? .006*(1.-smoothstep(.078,.099,abs(k))) : 0.;
	VERTEX+=NORMAL*(ankle_shell+knee_shell+pad*.005+rolled_edge*.003+foam*.018+sock*.002-inside_shoe*.012);
	anatomy=vec3(abs(UV2.x),y,COLOR.r);
	loads=vec2(flex,UV2.x>0.?calf_load.x:calf_load.y);
}
void fragment(){if(y>hem_y+.055 || y<.070)discard; ALBEDO=texture(skin_map,UV).rgb*skin_tint.rgb; NORMAL_MAP=texture(muscles,UV).rgb; NORMAL_MAP_DEPTH=.68; ROUGHNESS=.88*texture(roughness_map,UV).g; SPECULAR=.43;
	float yarn=.5+.5*cos(y*1250.)*(1.-smoothstep(.0007,.003,fwidth(y)));
	float tights=smoothstep(tights_hem,tights_hem+.004,y);
	int segment=y>knee_height?quad_kind:calf_kind; if(segment>0) tights=segment==2?smoothstep(.14,.16,y):0.;
	if(tights>.0){ ALBEDO=mix(ALBEDO,vec3(.032,.040,.052)*(.96+.04*yarn)*(1.-.18*(1.-smoothstep(.004,.010,y-tights_hem))),tights); NORMAL_MAP_DEPTH=.12; ROUGHNESS=.87; }
	float sock_mask=1.-smoothstep(sock_top,sock_top+.003,y);
	float pad_mask=enabled_side*(1.-smoothstep(.087,.091,abs(y-knee_height)));
	float back_hole=rear_opening(anatomy.x-knee_center,y-knee_height,knee_facing);
	pad_mask*=1.-back_hole;
	float below_cuff=sock_top-y;
	float stripe_dist=min(abs(below_cuff-.014),abs(below_cuff-.025));
	float stripe=striped*(1.-smoothstep(.002,.003+fwidth(y),stripe_dist));
	float cuff=1.-smoothstep(.030,.036,below_cuff);
	float angle=atan((anatomy.z-.5)*.6,anatomy.x-knee_center);
	float rib=cos(angle*56.)*(1.-smoothstep(.015,.055,fwidth(angle)));
	// Denser knitting wraps the ankle below the striped cuff.
	float course=y-.122-.018*cos(angle);
	float ankle_band=(1.-smoothstep(.012,.015,abs(course)))*(1.-cuff);
	float knit_phase=angle*45.+course*970.;
	float diagonal=cos(knit_phase)*(1.-smoothstep(.65,2.9,fwidth(knit_phase)));
	float selvage=1.-smoothstep(.0006,.0019+fwidth(course),abs(abs(course)-.010));
	vec3 sock_base=mix(sock_color.rgb,mix(sock_color.rgb*.78,sock_trim.rgb,.13),ankle_band);
	vec3 knit_color=mix(sock_base*(1.+ankle_band*(.075*diagonal-.13*selvage)),sock_trim.rgb,stripe);
	ALBEDO=mix(ALBEDO,knit_color*(.91+.09*yarn-.08*cuff+.095*cuff*rib),sock_mask);
	float height=y-knee_height;
	float lateral=anatomy.x-knee_center;
	float face=pad_face(lateral,height)*smoothstep(.49,.62,knee_facing);
	float channel=flex_channel(lateral,height,loads.x)*face;
	float binding=smoothstep(.075,.081,abs(height));
	// Foam bunches into a soft lip above each articulation groove on a bent knee.
	float fold_width=mix(.0035,.0075,loads.x);
	float fold_top=height+.014-abs(lateral)*.40-fold_width;
	float fold_bottom=height+.042-abs(lateral)*.24-fold_width*.8;
	float fold_edge=min(abs(fold_top),abs(fold_bottom));
	float foam_lip=(1.-smoothstep(.001,.004+fwidth(height),fold_edge))*face;
	float edging=1.-smoothstep(.001,.0035,abs(abs(height)-.076));
	float opening_edge=1.-smoothstep(.03,.14,abs(length(vec2(lateral/.046,height/.031))-1.));
	float edging_back=open_back*opening_edge*(1.-smoothstep(.37,.49,knee_facing));
	float cover=.74-.19*edging_back+.12*yarn+.14*face-.25*channel-.16*binding+.11*edging;
	// Perimeter stitching joins the abrasion-resistant face to the stretch sleeve.
	vec2 face_uv=vec2(lateral/.069,height/.070);
	float radius=length(face_uv);
	float rim_dist=abs(radius-.91);
	float seam=(1.-smoothstep(.016,.041+fwidth(radius),rim_dist))*smoothstep(.49,.62,knee_facing);
	float stitch_phase=atan(face_uv.y,face_uv.x)*52.;
	float stitch=.5+.5*cos(stitch_phase)*(1.-smoothstep(.55,2.6,fwidth(stitch_phase)));
	vec2 vent_grid=vec2(angle*5.73,height*105.);
	vent_grid.x+=.5*mod(floor(vent_grid.y),2.);
	float vent=1.-smoothstep(.12,.26,length(fract(vent_grid)-.5));
	float vent_zone=(1.-face)*(1.-smoothstep(.054,.069,abs(height)));
	cover+=foam_lip*(.08+.21*loads.x)+face*(.075-.11*yarn)-seam*(.27-.15*stitch)-.24*vent*vent_zone;
	// The elastic binding is knitted around the leg, across the direction of stretch.
	float cuff_phase=angle*96.;
	float cuff_ribs=cos(cuff_phase)*(1.-smoothstep(.65,2.8,fwidth(cuff_phase)));
	float folded_edge=1.-smoothstep(.0008,.0026+fwidth(height),abs(abs(height)-.084));
	cover+=binding*(.105*cuff_ribs+.14*folded_edge);
	ALBEDO=mix(ALBEDO,pad_color.rgb*cover,pad_mask);
	float support=0.;
	for(int joint=0;joint<2;joint++){
		int kind=joint==0?ankle_kind:knee_kind;
		if(kind==0) continue;
		float t=(y-(joint==0?.148:knee_height))/(joint==0?.056:.094);
		float wrap=abs(t+.25*cos(angle));
		float mask=1.-smoothstep(.93,1.,wrap);
		if(kind==1){
			float overlap=fract(t*2.2+angle/6.283);
			float lap=smoothstep(.78,.96,overlap);
			ALBEDO=mix(ALBEDO,vec3(.82,.78,.68)*(.97-.16*lap+.04*yarn),mask);
		}else{
			if(joint==1) mask*=smoothstep(.58,.80,radius)+(1.-smoothstep(.58,.80,radius))*(1.-face);
			float strap=1.-smoothstep(.10,.17,abs(abs(t+.19*cos(angle))-.53));
			float stay=smoothstep(.78,.95,abs(cos(angle)))*(1.-smoothstep(.65,.84,abs(t)));
			ALBEDO=mix(ALBEDO,mix(vec3(.044,.053,.060),vec3(.12,.14,.15),max(strap,stay))*(.94+.08*yarn),mask);
		}
		support=max(support,mask);
	}
	float gear=max(tights,max(support,max(pad_mask,sock_mask)));
	vec2 p=anatomy.xy;
	float front=smoothstep(.46,.61,anatomy.z);
	float quad=contour(p,vec2(.077,.555),vec2(.038,.076))+contour(p,vec2(.167,.666),vec2(.042,.135));
	float ham=contour(p,vec2(.084,.644),vec2(.034,.135))+contour(p,vec2(.172,.657),vec2(.039,.14));
	float calf=contour(p,vec2(.091,.316),vec2(.037,.081))+contour(p,vec2(.156,.352),vec2(.038,.079));
	float relief=mix(ham,quad,front)*(.005+.003*loads.x)+calf*(1.-front)*(.006+.003*loads.y);
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL),v=cross(NORMAL,dx);
	float determinant=dot(dx,u);
	// Give each foam lobe a crown and depress the stitched hinge as the knee bends.
	float foam_profile=.0045*face*(1.-smoothstep(.15,.98,radius))
		-.0026*channel-.0008*seam;
	float surface_height=relief*(1.-gear)+pad_mask*foam_profile;
	vec3 slope=dFdx(surface_height)*u+dFdy(surface_height)*v;
	if(abs(determinant)>1e-10) NORMAL=normalize(NORMAL-clamp(slope/determinant,vec3(-.8),vec3(.8)));
	NORMAL_MAP_DEPTH=mix(.93,.08,gear);
	SSS_STRENGTH=.18*(1.-gear);
	SPECULAR=mix(.36,.22,gear);
	ROUGHNESS=mix(ROUGHNESS,.88-.18*face*pad_mask,gear); SPECULAR=mix(SPECULAR,.25,max(gear,tights));}
