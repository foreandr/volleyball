shader_type spatial;
render_mode cull_disabled;
uniform vec4 net_color : source_color;
uniform float age = -1.0;
uniform vec2 center;
uniform float contact_duration;
uniform float signed_stretch;
uniform float softness;
uniform bool tape_hit;
uniform float half_width;

void vertex() {
	vec2 d = VERTEX.xy - center;
	float t = age - abs(d.x)*0.018 - abs(d.y)*0.03;
	if (t >= 0.0) {
		float after = t - contact_duration;
		float wave = after <= 0.0 ? -sin(PI*t/contact_duration)
			: 0.68*(1.0-0.3*softness)*exp(-4.5*after)*sin(26.0*(1.0-0.25*softness)*after);
		float width = tape_hit ? 1.2 : 0.75+0.15*softness;
		float shape = exp(-d.x*d.x/(2.0*width*width)-d.y*d.y/(0.25+0.1*softness));
		float anchor = clamp((half_width-abs(VERTEX.x))*2.0,0.0,1.0);
		float center_anchor = clamp((half_width-abs(center.x))*2.0,0.1,1.0);
		float motion = signed_stretch*wave*shape*min(1.0,anchor/center_anchor);
		VERTEX.yz += vec2(-abs(motion)*0.08,motion);
	}
}

void fragment() {
	ALBEDO = net_color.rgb;
	ROUGHNESS = 1.0;
}
