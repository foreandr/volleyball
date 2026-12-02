shader_type spatial;

uniform bool sand = false;
uniform vec2 court_half_size = vec2(5.0, 9.0);
uniform sampler2D panorama : filter_linear, repeat_enable;
uniform float panorama_energy = 1.0;
uniform sampler2D surface_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 surface_point;

void vertex() {
	surface_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float filtered_noise(vec2 uv) {
	vec2 tile = floor(uv);
	vec2 f = fract(uv);
	vec2 weight = f * f * (3.0 - 2.0 * f);
	float detail = mix(
		mix(hash(tile), hash(tile + vec2(1.0, 0.0)), weight.x),
		mix(hash(tile + vec2(0.0, 1.0)), hash(tile + vec2(1.0)), weight.x), weight.y);
	float footprint = max(fwidth(uv.x), fwidth(uv.y));
	return mix(detail, 0.5, smoothstep(0.4, 1.4, footprint));
}

void fragment() {
	vec2 p = surface_point.xz - vec2(0.0, 4.0);
	float patches = filtered_noise(p * 0.36);
	float clumps = filtered_noise(p * 3.2);
	vec2 distance_from_court = abs(p) - court_half_size;
	float court = 1.0 - smoothstep(-0.4, 1.9, max(distance_from_court.x, distance_from_court.y));
	float center_wear = exp(-0.52 * abs(p.x)) * court;

	if (sand) {
		// Loose grains collect around the flatter, more heavily used middle.
		vec3 loose_sand = mix(vec3(0.69, 0.54, 0.36), vec3(0.83, 0.71, 0.51), patches);
		vec3 packed_sand = vec3(0.67, 0.52, 0.34);
		float packed = (0.17 + clumps * 0.3) * court + 0.17 * center_wear;
		float ripple_phase = p.x * 14.0 + sin(p.y * 0.92) + patches * 3.0;
		float ripple = sin(ripple_phase) * (1.0 - smoothstep(0.5, 2.4, fwidth(ripple_phase)));
		ALBEDO = mix(loose_sand, packed_sand, packed) *
			(1.0 + 0.024 * ripple * (1.0 - 0.8 * court));
		ROUGHNESS = mix(0.9, 0.78, packed);
		SPECULAR = 0.26;
	} else {
		// Grass stays greener around the perimeter. Approaches and takeoffs
		// leave mixed blades and exposed soil rather than a hard color seam.
		vec3 turf = mix(vec3(0.095, 0.154, 0.048), vec3(0.211, 0.275, 0.083), patches);
		float approach = exp(-0.7 * abs(abs(p.x) - 3.4)) * (1.0 - smoothstep(2.0, 7.0, abs(p.y)));
		float wear = court * (0.09 + 0.28 * approach + 0.18 * center_wear) * (0.5 + clumps);
		vec3 soil = mix(vec3(0.20, 0.137, 0.067), vec3(0.32, 0.23, 0.108), clumps);
		ALBEDO = mix(turf, soil, clamp(wear, 0.0, 0.66));
		ROUGHNESS = mix(0.94, 0.85, wear);
		SPECULAR = 0.18;
	}

	// Blend the playable foreground into the static photographic horizon.
	float backdrop = smoothstep(22.0, 44.0, length(p));
	if (backdrop < 1.0) {
		vec2 uv = p / (sand ? 2.0 : 25.1);
		vec3 scanned = texture(surface_color, uv).rgb;
		vec3 tone = sand ? vec3(2.65, 2.55, 2.4) : vec3(0.93, 1.36, 0.75);
		ALBEDO = mix(ALBEDO, scanned * tone, sand ? 0.62 : 0.69);
		float detail = 1.0 - smoothstep(15.0, 30.0, distance(surface_point, CAMERA_POSITION_WORLD));
		if (detail > 0.0) {
			NORMAL_MAP = texture(surface_normal, uv).rgb;
			NORMAL_MAP_DEPTH = detail * (sand ? 0.40 : 0.27);
		}
	}
	if (OUTPUT_IS_SRGB && sand) {
		// Keep textured sand below highlight clipping in the SDR lighting pass.
		ALBEDO *= 0.74;
	}
	if (backdrop > 0.0) {
		vec3 ray = normalize(surface_point - CAMERA_POSITION_WORLD);
		vec2 uv = vec2(fract(atan(ray.x, -ray.z) / TAU + 1.0), acos(clamp(ray.y, -1.0, 1.0)) / PI);
		vec3 radiance = texture(panorama, uv).rgb * panorama_energy;
		if (OUTPUT_IS_SRGB) {
			radiance = pow(radiance / (vec3(1.0) + radiance), vec3(1.0 / 2.2));
		}
		EMISSION = radiance * backdrop;
		ALBEDO *= 1.0 - backdrop;
		SPECULAR *= 1.0 - backdrop;
	}
}
