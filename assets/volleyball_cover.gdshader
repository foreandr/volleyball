shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 leather : source_color;
uniform vec4 accent : source_color;
uniform vec4 contrast : source_color;
uniform bool sweeping_panels = false;
uniform sampler2D markings : filter_linear_mipmap, repeat_disable;
uniform int marking_row = 0;
varying vec3 shell;

void vertex() {
	shell = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(shell);
	// Warp the six panel groups together so seams meet at their shared corners.
	float turn = sweeping_panels ? 0.64 * p.y : 0.17 * p.y;
	p.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p.xz;
	vec3 a = abs(p);
	vec2 panel;
	float group;
	if (a.x >= a.y && a.x >= a.z) {
		panel = vec2(p.y, p.z * sign(p.x)) / a.x;
		group = sign(p.x);
	} else if (a.y >= a.z) {
		panel = vec2(p.z, p.x * sign(p.y)) / a.y;
		group = sign(p.y) * 2.0;
	} else {
		panel = vec2(p.x, p.y * sign(p.z)) / a.z;
		group = sign(p.z) * 3.0;
	}
	float bow = (1.0-panel.y*panel.y) * (1.0-panel.x*panel.x) * (sweeping_panels ? 0.39 : 0.12);
	float across = panel.x + bow;
	float seam = min(1.0-max(abs(panel.x),abs(panel.y)), abs(abs(across)-0.333));
	float pixel = max(fwidth(across),0.0005);
	vec3 color = leather.rgb;
	if (across < -0.333) { color = group > 0.0 ? accent.rgb : contrast.rgb; }
	if (across > 0.333) { color = group > 0.0 ? contrast.rgb : accent.rgb; }
	float groove = 1.0-smoothstep(0.002,0.012+min(pixel,0.025),seam);
	color *= 1.0 - 0.36*groove;
	// Fine staggered dimples soften into the cover at playing distance.
	vec2 grain = panel*43.0;
	grain.x += 0.5*mod(floor(grain.y),2.0);
	vec2 d = fract(grain)-0.5;
	float detail = 1.0-smoothstep(0.25,1.2,pixel*43.0);
	float pit = (1.0-smoothstep(0.12,0.42,length(d)))*detail;
	if (group==3.0) {
		vec2 lettering=vec2((panel.x+0.04)/0.95+0.5,(0.21-panel.y)/0.24+0.5);
		vec2 uv=vec2(lettering.x,(clamp(lettering.y,0.0,1.0)+float(marking_row))/5.0);
		float ink=texture(markings,uv).r;
		if(all(greaterThanEqual(lettering,vec2(0.0))) && all(lessThanEqual(lettering,vec2(1.0)))) {
			color=mix(color,vec3(0.014,0.023,0.045),ink*0.93);
		}
		float r = length(panel-vec2(0.03,-0.58));
		color *= 1.0-0.55*(1.0-smoothstep(0.020,0.024+pixel,r));
		color *= 1.0-0.65*(1.0-smoothstep(0.004,0.007+pixel,r));
	}
	ALBEDO = color*(1.0-0.09*pit);
	ROUGHNESS = 0.55+0.22*groove+0.1*pit;
	SPECULAR = 0.32;
}
