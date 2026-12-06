// 히어로 체스 바닥: 칸 · 바닥 표시를 그린 2D 그림(ground)을 그대로 입히고,
// 해 그림자만 영웅키우기 바닥처럼 0.55 배로 어둡게 (빛 받는 곳 = 그림 색 그대로).
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

uniform sampler2D ground : source_color, filter_linear;

void fragment() {
	ALBEDO = texture(ground, UV).rgb;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += vec3(0.55 + 0.45 * ATTENUATION);
}
