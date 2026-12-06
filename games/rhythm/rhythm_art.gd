class_name RhythmArt
extends RefCounted
## 리듬 건반 그림: 레인 색 노트 · 누를 때 레인 빛기둥 · 건반 눌림 · 맞힘 고리 · 꿀벌. 코드로 그린 캐주얼 스타일
## SpriteAtlas 에 한 번만 그려 두고 Sprite2D 로 자리 · 크기 · 투명도만 바꿈
## 그림 모음 칸 번호: 0~5 = 레인 0~5 노트, 6 = 빛기둥(흰색, 레인 색은 modulate 로), 7 = 건반 눌림(흰색),
## 8 = 맞힘 고리(흰색), 9 = 꿀벌

const LANE_COLORS := [Color("#FF7EB6"), Color("#4DA3FF"), Color("#FFC93C"), Color("#FFC93C"), Color("#4DA3FF"), Color("#FF7EB6")]
const BG := Color("#2E2650")           # 판 바탕
const LANE_ALT := Color("#342B5A")     # 한 칸 건너 레인 바탕
const LINE := Color("#FFD764")         # 판정선
const KEY := Color("#463C70")          # 건반
const BEAM := 6
const KEY_GLOW := 7
const RING := 8
const BEE := 9
const NOTE_H := 0.3                    # 노트 높이 = 레인 폭의 이만큼
const NOTE_W := 0.84                   # 노트 폭 = 레인 폭의 이만큼


## lane_w: 레인 폭, beam_h: 빛기둥 높이, key: 건반 크기 (모두 화면 좌표)
static func atlas_sizes(lane_w: float, beam_h: float, key: Vector2) -> Array:
	var out: Array = []
	for i in 6:
		out.append(Vector2(lane_w * NOTE_W, lane_w * NOTE_H))
	out.append(Vector2(lane_w, beam_h))
	out.append(key)
	out.append(Vector2(lane_w, lane_w) * 1.1)
	out.append(Vector2(lane_w, lane_w * 0.8) * 0.95)
	return out


static func paint_cell(ci: CanvasItem, i: int, rect: Rect2) -> void:
	if i < 6:
		draw_note(ci, rect, LANE_COLORS[i])
	elif i == BEAM:
		_draw_beam(ci, rect)
	elif i == KEY_GLOW:
		UIKit.draw_rbox(ci, rect.grow(-2.0), Color(1, 1, 1, 0.32), rect.size.y * 0.22)
	elif i == RING:
		var r := rect.size.x * 0.5
		ci.draw_arc(rect.get_center(), r * 0.8, 0.0, TAU, 48, Color.WHITE, r * 0.12, true)
		ci.draw_circle(rect.get_center(), r * 0.62, Color(1, 1, 1, 0.22), true, -1.0, true)
	elif i == BEE:
		draw_bee(ci, rect.get_center(), rect.size.x * 0.5)


## 노트 하나: 통통한 알약 모양 (아래 그림자, 위 반짝임)
static func draw_note(ci: CanvasItem, r: Rect2, c: Color) -> void:
	var rad := r.size.y * 0.5
	var body := Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 3))
	UIKit.draw_rbox(ci, Rect2(body.position + Vector2(0, 2), body.size), c.darkened(0.35), rad)
	UIKit.draw_rbox(ci, body, c, rad)
	UIKit.draw_rbox(ci, Rect2(body.position + Vector2(body.size.x * 0.06, body.size.y * 0.14), Vector2(body.size.x * 0.88, body.size.y * 0.38)),
		c.lightened(0.35), rad * 0.5)
	ci.draw_line(body.position + Vector2(body.size.x * 0.2, body.size.y * 0.3), body.position + Vector2(body.size.x * 0.42, body.size.y * 0.3),
		Color(1, 1, 1, 0.85), maxf(1.5, body.size.y * 0.12), true)


## 빛기둥: 아래(판정선 쪽)가 밝고 위로 갈수록 사라짐
static func _draw_beam(ci: CanvasItem, r: Rect2) -> void:
	var top := Color(1, 1, 1, 0.0)
	var bottom := Color(1, 1, 1, 0.42)
	ci.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## 꿀벌 (오른쪽을 봄). c: 가운데, s: 반 크기
static func draw_bee(ci: CanvasItem, c: Vector2, s: float) -> void:
	var rx := s * 0.62
	var ry := s * 0.44
	var body_c := c + Vector2(-s * 0.08, s * 0.12)
	var ink := Color("#3A2B3E")
	# 날개 (몸 뒤)
	for w: Array in [[Vector2(-s * 0.22, -s * 0.36), -0.5], [Vector2(s * 0.06, -s * 0.42), 0.35]]:
		ci.draw_set_transform(body_c + (w[0] as Vector2), float(w[1]), Vector2(0.62, 1.0))
		ci.draw_circle(Vector2.ZERO, s * 0.34, Color(0.86, 0.95, 1.0, 0.9), true, -1.0, true)
		ci.draw_arc(Vector2.ZERO, s * 0.34, 0.0, TAU, 32, Color(1, 1, 1, 1), maxf(1.5, s * 0.05), true)
	ci.draw_set_transform(Vector2.ZERO)
	# 침
	ci.draw_colored_polygon(PackedVector2Array([body_c + Vector2(-rx * 0.92, -ry * 0.18), body_c + Vector2(-rx * 0.92, ry * 0.18),
		body_c + Vector2(-rx * 1.25, 0)]), ink)
	# 몸: 노랑 타원 + 진한 줄무늬 2개
	ci.draw_set_transform(body_c, 0.0, Vector2(1.0, ry / rx))
	ci.draw_circle(Vector2.ZERO, rx + maxf(1.5, s * 0.05), ink, true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, rx, Color("#FFC93C"), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)
	for band: Vector2 in [Vector2(-0.62, -0.38), Vector2(-0.12, 0.12)]:
		_ellipse_band(ci, body_c, rx, ry, band.x * rx, band.y * rx, ink)
	# 머리
	var head := body_c + Vector2(rx * 0.92, -ry * 0.12)
	var hr := s * 0.3
	ci.draw_line(head + Vector2(hr * 0.1, -hr * 0.8), head + Vector2(hr * 0.5, -hr * 1.6), ink, maxf(1.5, s * 0.05), true)
	ci.draw_circle(head + Vector2(hr * 0.5, -hr * 1.6), s * 0.06, ink, true, -1.0, true)
	ci.draw_circle(head, hr + maxf(1.5, s * 0.05), ink, true, -1.0, true)
	ci.draw_circle(head, hr, Color("#FFD764"), true, -1.0, true)
	ci.draw_circle(head + Vector2(hr * 0.35, -hr * 0.1), hr * 0.26, ink, true, -1.0, true)
	ci.draw_circle(head + Vector2(hr * 0.42, -hr * 0.2), hr * 0.09, Color.WHITE, true, -1.0, true)
	ci.draw_circle(head + Vector2(hr * 0.1, hr * 0.42), hr * 0.18, Color(1, 0.45, 0.55, 0.55), true, -1.0, true)


## 타원 몸 안의 세로 띠 (x0~x1 사이를 타원 둘레로 자름)
static func _ellipse_band(ci: CanvasItem, c: Vector2, rx: float, ry: float, x0: float, x1: float, col: Color) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var n := 8
	for k in n + 1:
		var x := lerpf(x0, x1, float(k) / n)
		var h := ry * sqrt(maxf(0.0, 1.0 - (x / rx) * (x / rx)))
		top.append(c + Vector2(x, -h))
		bottom.append(c + Vector2(x, h))
	bottom.reverse()
	ci.draw_colored_polygon(top + bottom, col)
