shader_type spatial;
render_mode cull_disabled;

uniform vec4 tint : source_color = vec4(.13, .08, .06, 1.);
uniform vec3 crown;
uniform sampler2D hair_atlas : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_atlas = false;
varying vec3 strand_position;

void vertex() {
	strand_position = VERTEX - crown;
}

void fragment() {
	vec3 p = strand_position;
	float turn = atan(p.x, p.z + .00001);
	float rise = p.y;
	// Combine broad groups and fine strands. Disable fine contrast when
	// several strands occupy one pixel to avoid shimmer in the match camera.
	float flow = turn + 2.4 * rise + .19 * sin(3. * turn);
	float group = cos(17. * flow) * .52 + cos(28. * flow + 17. * rise) * .48;
	float width = max(length(dFdx(p)), length(dFdy(p)));
	float visible = 1. - smoothstep(.0005, .0032, width);
	float fine = cos(87. * flow + 34. * rise) * visible;
	float root = smoothstep(-.045, .046, rise);
	vec3 shade = tint.rgb * mix(.58, 1., root);
	vec3 base = has_atlas ? texture(hair_atlas, UV).rgb : vec3(1.);
	ALBEDO = shade * base * (1. + .15 * group + .12 * fine);
	ROUGHNESS = clamp(.72 + .09 * group - .075 * root, .55, .88);
	SPECULAR = .27;
}
