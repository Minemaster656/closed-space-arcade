shader_type canvas_item;
render_mode blend_mix;

// Мягкое свечение по краю круглого щита. Цвет задаётся из Shield.gd:
// голубой для обычного щита, фиолетовый для отражающего.

uniform vec4 glow_color : source_color = vec4(0.25, 0.65, 1.0, 1.0);
uniform float glow_strength : hint_range(0.0, 2.0) = 0.9;
uniform float rim_start : hint_range(0.0, 1.0) = 0.52;
uniform float rim_end : hint_range(0.0, 1.0) = 0.96;
uniform float inner_alpha : hint_range(0.0, 1.0) = 0.10;
uniform float pulse_speed = 2.0;
uniform float pulse_strength = 0.12;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (d > 1.0) {
		discard;
	}

	// Плавно гасим пиксели у самой границы, чтобы не было жёсткого круга.
	float edge_fade = 1.0 - smoothstep(0.90, 1.0, d);
	float rim = smoothstep(rim_start, rim_end, d) * edge_fade;
	float inner = (1.0 - smoothstep(0.0, rim_end, d)) * inner_alpha;
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_strength;
	float alpha = (inner + rim) * glow_strength * pulse;

	COLOR = vec4(glow_color.rgb, clamp(alpha, 0.0, 1.0) * glow_color.a);
}
