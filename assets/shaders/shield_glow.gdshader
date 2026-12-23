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
uniform float sway_speed = 1.6;
uniform float sway_amount : hint_range(0.0, 0.5) = 0.025;
uniform float sway_scale : hint_range(0.0, 8.0) = 2.5;
uniform float color_distort : hint_range(0.0, 1.0) = 0.15;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float ang = atan(p.y, p.x);
    float d = length(p);

    // Шумное колыхание края: небольшие органические волны по углу и времени.
    float n = noise(vec2(ang * sway_scale, TIME * sway_speed)) - 0.5;
    float sway = n * sway_amount;
    float dd = d + sway;

    if (d > 1.0) {
        discard;
    }

    // Плавно гасим пиксели у самой границы, чтобы не было жёсткого круга.
    float edge_fade = 1.0 - smoothstep(0.90, 1.0, dd);
    float rim = smoothstep(rim_start, rim_end, dd) * edge_fade;
    float inner = (1.0 - smoothstep(0.0, rim_end, dd)) * inner_alpha;
    float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_strength;
    float alpha = (inner + rim) * glow_strength * pulse;

    // Слегка искажаем цвет шумом, чтобы свечение «жило».
    vec3 col = glow_color.rgb * (1.0 + n * color_distort * 2.0);

    COLOR = vec4(col, clamp(alpha, 0.0, 1.0) * glow_color.a);
}
