shader_type spatial;
render_mode cull_disabled;

uniform vec4 top_color : source_color;
uniform vec4 pants_color : source_color;
uniform float sleeve_end = .46;
uniform int uniform_role = 0;
varying vec3 pattern;

void vertex() {
	pattern = vec3(UV2,COLOR.r*.6-.3);
	float above_waist = smoothstep(1.02,1.10,pattern.y);
	float torso = (1.0-smoothstep(.25,.41,abs(pattern.x)))*above_waist;
	float trouser_leg = (1.0-smoothstep(.89,1.08,pattern.y))*smoothstep(.10,.23,pattern.y);
	float folds = .0035*sin(pattern.y*91.0+pattern.x*18.0)*sin(pattern.z*26.0);
	VERTEX += NORMAL*(.018+.014*torso+.010*trouser_leg+folds);
}

void fragment() {
	float x = abs(pattern.x);
	float y = pattern.y;
	float neckline = 1.539-.022*(1.0-smoothstep(.02,.095,x))*smoothstep(.045,.105,pattern.z);
	bool shirt = y>=1.028 && y<=neckline && x<=sleeve_end;
	bool trousers = y>=.087 && y<1.028;
	if (!shirt && !trousers) discard;
	float weave = sin(pattern.y*810.0+pattern.z*226.0)*sin(pattern.x*391.0-pattern.z*207.0);
	float collar = smoothstep(neckline-.030,neckline-.013,y)*(1.0-smoothstep(.07,.12,x));
	float sleeve = smoothstep(sleeve_end-.025,sleeve_end-.010,x);
	float hem = 1.0-smoothstep(1.033,1.046,y);
	float denim = .10*(1.0-smoothstep(.04,.115,abs(x-.149)))*smoothstep(.16,.55,y);
	float seam = (1.0-smoothstep(.002,.010,abs(pattern.z+.018)))*smoothstep(.18,.23,x);
	vec3 top = top_color.rgb;
	float cuffs = smoothstep(sleeve_end-.034,sleeve_end-.012,x);
	if (uniform_role == 1) {
		float stripe_edge = abs(fract((pattern.x+pattern.z*.18)/.087)-.5);
		float aa = max(.015, fwidth(pattern.x)/.087);
		float stripe = 1.0-smoothstep(.22-aa,.22+aa,stripe_edge);
		float sleeves = smoothstep(.22,.29,x);
		top = mix(top,vec3(.025,.029,.035),max(stripe*(1.0-sleeves),max(cuffs,collar)));
	} else if (uniform_role == 2) {
		float trim = smoothstep(1.386,1.397,y)*(1.0-smoothstep(1.406,1.416,y));
		top = mix(top,vec3(.68,.78,.82),max(.88*trim,cuffs*.65));
	}
	ALBEDO = shirt ? top*(1.0-.18*max(collar,max(sleeve,hem))) : pants_color.rgb*(1.0+denim-.15*seam);
	ALBEDO *= 1.0+.018*weave+.026*sin(pattern.y*54.0+pattern.z*39.0);
	ROUGHNESS = .91;
}
