// 히어로 체스 윤곽선: HeroPerson 기본 윤곽선(hero_person_outline)과 같은 껍데기인데 깊이를 쓰지 않음 (depth_draw_never).
// 깊이를 안 쓰는 재질은 그림자 계산에 안 들어가서, 윤곽선 껍데기를 그림자 지도에 한 번 더 그리지 않음
// (그림자는 몸이 드리우고, 윤곽선은 몸보다 2px 넓을 뿐이라 그림자 모양은 그대로).
// 몸(불투명)을 다 그린 뒤에 그려지고 깊이 시험은 그대로 해서, 앞에 있는 몸에 가리는 것도 그대로.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never;

uniform vec4 line_color : source_color = vec4(1.0);
uniform float width_px = 2.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(dir);
	dir = len > 0.0001 ? dir / len : vec2(0.0);
	clip.xy += dir * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
