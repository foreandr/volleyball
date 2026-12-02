shader_type sky;

uniform sampler2D panorama : filter_linear, repeat_enable;
uniform float exposure = 1.35;
uniform bool compatibility = false;

void sky() {
	vec3 radiance = texture(panorama, SKY_COORDS).rgb * exposure;
	if (compatibility) {
		// Compatibility composites the sky in sRGB. Compress the HDR highlights first.
		radiance = pow(radiance / (vec3(1.0) + radiance), vec3(1.0 / 2.2));
	}
	COLOR = radiance;
}
