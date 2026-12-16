shader_type spatial;
uniform float progress;
void vertex(){
 float seed=fract(sin(float(INSTANCE_ID)*1.7+MODEL_MATRIX[3].z*4.3)*356.79);
 float t=progress-.24*seed;
 float rise=smoothstep(0.,.48,t);
 float chant=sin(t*13.+seed*2.);
 float lift=rise*(.37+.055*chant);
 float side=UV.x;
 if(UV.y>.5){
  vec3 shoulder=vec3(.157*side,.55,.03);
  vec3 elbow=vec3(.205*side,.29,.145);
  vec3 wrist=vec3(.13*side,.18,.30);
  float a=smoothstep(.05,.51,t);
  vec3 upper=normalize(mix(elbow-shoulder,vec3(.09*side,.26,.06),a))*.29;
  vec3 lower=normalize(mix(wrist-elbow,vec3(side*(.17*chant-.03),.19,.035),a))*.205;
  vec3 origin=UV.y<1.5?shoulder:elbow;
  vec3 from=normalize(UV.y<1.5?elbow-shoulder:wrist-elbow);
  vec3 to=normalize(UV.y<1.5?upper:lower);
  vec3 axis=cross(from,to);
  vec3 p=VERTEX-origin;
  vec3 rot=p+cross(axis,p)+cross(axis,cross(axis,p))/max(.001,1.+dot(from,to));
  if(UV.y>2.5) VERTEX+=shoulder+upper+lower-wrist;
  else VERTEX=shoulder+rot+(UV.y<1.5?vec3(0.):upper);
 }
 float body=UV.y>.5?1.:smoothstep(-.04,.24,VERTEX.y+.2-.85*VERTEX.z);
 VERTEX.y+=body*lift;
 VERTEX.z+=body*.32*rise;
 VERTEX.x+=body*.04*chant*rise;
}
void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=1.;}
