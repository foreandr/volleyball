shader_type spatial;
render_mode cull_disabled;

uniform sampler2D eye_atlas : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec2 iris = (UV - vec2(.498, .500)) / .106;
	float radius = length(iris);
	float pixel = max(fwidth(radius), .01);
	float iris_mask = 1. - smoothstep(.96 - pixel, 1. + pixel, radius);
	float pupil = 1. - smoothstep(.29 - pixel, .29 + pixel, radius);
	float angle = atan(iris.y + .00001, iris.x);
	float fibres = .55 * cos(37. * angle + 4. * radius) + .45 * cos(61. * angle - 7. * radius);
	float detail = 1. - smoothstep(.025, .090, pixel);
	float inner = smoothstep(.33, .69, radius);
	float limbal = smoothstep(.77, 1., radius);
	vec3 colour = mix(vec3(.133, .070, .030), vec3(.220, .127, .056), inner);
	colour *= (1. + fibres * detail * .22) * (1. - limbal * .71);
	colour = mix(colour, vec3(.014, .010, .008), pupil);

	// Keep the original lid-edge shading. Current lights provide the catchlight.
	vec3 sclera = texture(eye_atlas, UV).rgb;
	float tone = dot(sclera, vec3(.2126, .7152, .0722));
	sclera = mix(sclera, vec3(tone), .52);
	ALBEDO = mix(sclera, colour, iris_mask);
	ROUGHNESS = .27;
	SPECULAR = .48;
}
