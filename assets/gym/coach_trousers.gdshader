shader_type spatial;
uniform vec3 inertia; uniform float motion; varying vec2 cut; varying float azimuth;
float ankle_fold(float height,float angle){
	float gathered=smoothstep(.092,.135,height)*(1.-smoothstep(.22,.42,height));
	float crease=height-.157-.022*cos(angle);
	return gathered*.0025*exp(-crease*crease/.0009)*sin(crease*97.);
}
float knee_fold(vec2 pattern,float angle){
	float offset=pattern.y-.493+.032*cos(angle)+.012*sin(2.*angle);
	float rear=1.-smoothstep(-.45,.82,sin(angle));
	float envelope=exp(-offset*offset/.0031);
	return .0065*rear*envelope*sin(offset*106.+.42*sin(angle));
}
void vertex(){
	cut=UV2;
	azimuth=atan(COLOR.r*.6-.30,abs(cut.x)-.13);
	float ankle=smoothstep(.092,.135,cut.y)*(1.-smoothstep(.22,.42,cut.y));
	float gather=ankle_fold(cut.y,azimuth);
	VERTEX+=NORMAL*(ankle*.005+gather+knee_fold(cut,azimuth));
	float weight=1.-smoothstep(.38,1.02,UV2.y);
	VERTEX+=weight*inertia*.38;
	VERTEX+=NORMAL*(.019+.004*weight+.005*weight*motion*sin(UV2.y*28.+UV2.x*22.-TIME*12.));
}
void fragment(){
	if(cut.y<.088 || cut.y>1.12)discard;
	float cuff=1.-smoothstep(.111,.116,cut.y);
	float side=1.-smoothstep(.15,.24,abs(sin(azimuth)));
	side*=smoothstep(.14,.20,abs(cut.x))*smoothstep(.11,.14,cut.y);
	// A tapered woven stripe follows the outseam from hip to ankle.
	float outseam=sin(azimuth+.10*sin((cut.y-.12)*3.8));
	float width=mix(.12,.24,smoothstep(.14,.86,cut.y));
	float dist=abs(outseam)-width;
	float aa=max(.012,fwidth(dist));
	float outer=smoothstep(.14,.19,abs(cut.x))*smoothstep(.11,.13,cut.y);
	float insert=(1.-smoothstep(-aa,aa,dist))*outer;
	float piping=(1.-smoothstep(.014,.026+aa,abs(dist)))*outer;
	ALBEDO=mix(vec3(.026,.042,.055),vec3(.041,.060,.069),side);
	ALBEDO=mix(ALBEDO,vec3(.054,.104,.083),insert);
	ALBEDO=mix(ALBEDO,vec3(.23,.26,.225),piping*.78);
	float rib=cos(azimuth*65.)*(1.-smoothstep(.009,.045,fwidth(azimuth)));
	ALBEDO*=1.-cuff*(.24-.08*rib);
	float relief=knee_fold(cut,azimuth)+ankle_fold(cut.y,azimuth);
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL), v=cross(NORMAL,dx);
	float det=dot(dx,u);
	if(abs(det)>1e-10) NORMAL=normalize(NORMAL-(u*dFdx(relief)+v*dFdy(relief))/det);
	ROUGHNESS=mix(.77,.88,cuff);
}
