shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 start_point;
uniform vec3 end_point;
uniform float radius;
uniform bool paired;
uniform vec3 other_start;
uniform vec3 other_end;
uniform float strength;
void fragment(){
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz - start_point;
	vec3 axis = end_point - start_point;
	float t = clamp(dot(p,axis) / max(dot(axis,axis),0.00001),0.0,1.0);
	float d = length(p - t * axis) / radius;
	if (paired) {
		p += start_point - other_start;
		axis = other_end - other_start;
		t = clamp(dot(p,axis) / max(dot(axis,axis),0.00001),0.0,1.0);
		d = min(d,length(p - t * axis) / radius);
	}
	if (d >= 1.0) { discard; }
	float rim = 1.0 - abs(dot(NORMAL,VIEW));
	ALBEDO = mix(vec3(1.0,0.78,0.015),vec3(1.0,0.94,0.23),rim);
	ALPHA = strength * (1.0 - smoothstep(0.68,1.0,d));
}
