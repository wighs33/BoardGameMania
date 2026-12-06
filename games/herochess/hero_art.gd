class_name HeroArt
extends RefCounted
## 히어로 체스 2D 그림 조각 – 하트 · 배리어 방울 · 별 · 표창 · 불꽃 (판 위 영웅 · 성 · 벽은 3D: HeroModels · HeroPuppet)
## 하트 줄은 HeroHearts, 초상화는 HeroPortrait

const GOLD := Color("#FFC93C")
const HEART := Color("#FF4F6D")
const METAL_DARK := Color("#8E99A8")
const STONE := Color("#B9B4C6")

## 흰 영웅으로 그릴 편 (혼자 · 온라인은 나, 둘이서는 빨강). 나머지 편은 검은 영웅
static var white_team := 0


## 배리어 테두리를 도는 반짝이 (방울 반지름 단위)
static func bubble_star(t: float, phase: float, i: int) -> Vector2:
	var a := t * 1.6 + phase + TAU * i / 3.0
	return Vector2(cos(a), sin(a))


## 로봇 안테나 불
static func robot_on(t: float) -> bool:
	return fmod(t, 1.2) < 0.6


## 배리어 방울의 앞쪽: 진한 바깥 선 + 굵은 하늘색 테 + 흰 안쪽 선 + 광택
static func _bubble(ci: CanvasItem, sc: Vector2, big: float, r: float) -> void:
	ci.draw_circle(sc, big, Color(0.8, 0.96, 1.0, 0.1), true, -1.0, true)
	ci.draw_arc(sc, big + r * 0.09, 0, TAU, 48, Color("#1B5AA6"), maxf(2.0, r * 0.08), true)
	ci.draw_arc(sc, big, 0, TAU, 48, Color("#45CBFF"), maxf(3.0, r * 0.17), true)
	ci.draw_arc(sc, big - r * 0.11, 0, TAU, 48, Color(1, 1, 1, 0.8), maxf(1.2, r * 0.05), true)
	ci.draw_arc(sc, big * 0.76, PI * 1.1, PI * 1.42, 10, Color(1, 1, 1, 0.92), maxf(2.0, r * 0.14), true)
	ci.draw_circle(sc + Vector2(-0.3, -0.83) * big * 0.76, r * 0.08, Color(1, 1, 1, 0.92), true, -1.0, true)


# ── 불꽃 · 표창 · 하트 ──────────────────────────────
static func _flame(ci: CanvasItem, p: Vector2, h: float, t: float) -> void:
	var k := 1.0 + 0.15 * sin(t * 9.0)
	var outer := PackedVector2Array([p + Vector2(-h * 0.45, 0), p + Vector2(-h * 0.3, -h * 0.7 * k), p + Vector2(0, -h * 1.25 * k),
		p + Vector2(h * 0.3, -h * 0.75 * k), p + Vector2(h * 0.45, 0), p + Vector2(0, h * 0.3)])
	ci.draw_colored_polygon(outer, Color("#FF7A3D"))
	var inner := PackedVector2Array([p + Vector2(-h * 0.22, 0), p + Vector2(0, -h * 0.7 * k), p + Vector2(h * 0.22, 0), p + Vector2(0, h * 0.18)])
	ci.draw_colored_polygon(inner, Color("#FFD54A"))


## 표창 (따라 한 모습의 닌자 표시)
static func _shuriken(ci: CanvasItem, c: Vector2, rad: float, t: float) -> void:
	var spin := sin(t * 1.5) * 0.15
	var pts := PackedVector2Array()
	for i in 8:
		var a := spin + TAU * i / 8.0 - PI / 2.0
		var d := rad if i % 2 == 0 else rad * 0.38
		pts.append(c + Vector2(cos(a), sin(a)) * d)
	ci.draw_colored_polygon(pts, METAL_DARK)
	_outline(ci, pts, METAL_DARK.darkened(0.4), maxf(1.0, rad * 0.12))
	ci.draw_circle(c, rad * 0.2, STONE.darkened(0.3), true, -1.0, true)
	ci.draw_circle(c + Vector2(-rad * 0.25, -rad * 0.35), rad * 0.12, Color(1, 1, 1, 0.5), true, -1.0, true)


## 지뢰 불빛이 켜져 있는지 (깜빡임)
static func mine_on(t: float) -> bool:
	return fmod(t * 1.6, 1.0) < 0.5


static func draw_heart(ci: CanvasItem, c: Vector2, s: float, full: bool = true, color: Color = HEART) -> void:
	## s = 하트 너비
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * s / 34.0)
	if full:
		var sh := PackedVector2Array()
		for q in pts:
			sh.append(q + Vector2(0, s * 0.07))
		ci.draw_colored_polygon(sh, color.darkened(0.3))
		ci.draw_colored_polygon(pts, color)
		ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.12), s * 0.1, Color(1, 1, 1, 0.55), true, -1.0, true)
	else:
		ci.draw_colored_polygon(pts, Color(0.55, 0.5, 0.62, 0.35))
		_outline(ci, pts, Color(0.55, 0.5, 0.62, 0.7), maxf(1.5, s * 0.07))


## 하트 여러 개 한 줄 (가운데 정렬)
static func draw_hearts(ci: CanvasItem, center: Vector2, s: float, lives: int, max_lives: int) -> void:
	var gap := s * 1.12
	var x0 := center.x - gap * (max_lives - 1) / 2.0
	for i in max_lives:
		draw_heart(ci, Vector2(x0 + gap * i, center.y), s, i < lives)


# ── 도우미 ─────────────────────────────────────────────
static func _outline(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, color, width, true)


static func _star(ci: CanvasItem, c: Vector2, rad: float, color: Color) -> void:
	if rad < 0.8:
		return
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + PI * i / 5.0
		var rr := rad if i % 2 == 0 else rad * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, color)
