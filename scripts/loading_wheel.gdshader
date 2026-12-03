shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radius = length(p);
	float ring = 1.0 - smoothstep(0.045, 0.08, abs(radius - 0.39));
	float phase = fract(atan(p.y, p.x) / TAU - TIME * 0.85);
	float brightness = smoothstep(0.1, 0.94, phase);
	COLOR = vec4(mix(vec3(0.19, 0.32, 0.37), vec3(0.40, 0.91, 0.81), brightness), ring);
}
