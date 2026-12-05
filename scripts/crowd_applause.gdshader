shader_type spatial;
uniform float applause_blend = 1.0;
uniform float hand_closure = -1.0;
uniform bool roof = false;
uniform float offset = 0.0;

vec3 turn(vec3 v, vec3 from, vec3 to) {
	vec3 a = normalize(from);
	vec3 b = normalize(to);
	vec3 k = cross(a, b);
	return v + cross(k,v) + cross(k,cross(k,v)) / max(0.001,1.0+dot(a,b));
}

void vertex() {
	vec3 rest_position = VERTEX;
	vec3 rest_normal = NORMAL;
	float side = UV.x;
	if (UV.y > 0.5) {
		vec3 shoulder = vec3(side*.157,.55,.03);
		vec3 elbow = vec3(side*.205,.29,.145);
		vec3 wrist = vec3(side*.13,.18,.30);
		float beat = hand_closure >= 0.0 ? 1.0-hand_closure : .5+.5*cos(TIME*(15.0+offset*.3)+offset);
		vec3 raised = roof ? vec3(side*.265,.74,.10) : vec3(side*.23,.40,.18);
		vec3 palm = roof ? vec3(side*(.068+.04*beat),.97,.14) : vec3(side*(.045+.175*beat),.54,.30);
		if (UV.y < 1.5) {
			VERTEX = shoulder + turn(VERTEX-shoulder,elbow-shoulder,raised-shoulder);
			NORMAL = turn(NORMAL,elbow-shoulder,raised-shoulder);
		} else if (UV.y < 2.5) {
			VERTEX = raised + turn(VERTEX-elbow,wrist-elbow,palm-raised);
			NORMAL = turn(NORMAL,wrist-elbow,palm-raised);
		} else {
			VERTEX += palm-wrist;
		}
	}
	VERTEX = mix(rest_position, VERTEX, applause_blend);
	NORMAL = normalize(mix(rest_normal, NORMAL, applause_blend));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
