shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec4 shallow_color : source_color = vec4(0.25, 0.66, 0.72, 1.0);
uniform vec4 deep_color : source_color = vec4(0.035, 0.22, 0.34, 1.0);
uniform float wave_amplitude : hint_range(0.0, 0.5) = 0.16;
uniform float wave_frequency : hint_range(0.002, 0.12) = 0.028;
uniform float wave_speed : hint_range(0.0, 3.0) = 0.8;
uniform float ripple_strength : hint_range(0.0, 0.08) = 0.018;

void vertex() {
	float a = sin(VERTEX.x * wave_frequency + TIME * wave_speed);
	float b = cos(VERTEX.z * wave_frequency * 0.73 - TIME * wave_speed * 0.82);
	float c = sin((VERTEX.x + VERTEX.z) * wave_frequency * 0.41 + TIME * wave_speed * 0.53);
	VERTEX.y += (a * 0.48 + b * 0.34 + c * 0.18) * wave_amplitude;
}

void fragment() {
	float depth_band = smoothstep(0.0, 0.34, UV.y);
	float ripple = sin((UV.x * 1.7 + UV.y) * 92.0 + TIME * 1.1) * ripple_strength;
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, depth_band);
	water += vec3(ripple, ripple * 1.12, ripple * 1.08);
	ALBEDO = water;
	METALLIC = 0.24;
	ROUGHNESS = 0.22;
}
