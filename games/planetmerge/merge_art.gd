class_name MergeArt
extends RefCounted
## 행성 합치기 그림: 명왕성~태양 11가지와 합쳐질 때 반짝임 (코드로 그린 캐주얼 스타일)
## 행성 하나 = 바탕색 + 무늬(동그라미 안으로 잘라 냄) + 오른쪽 아래 그늘 + 왼쪽 위 빛 + 얼굴 + 진한 테두리
## 얼굴은 행성마다 표정이 다름 (명왕성 수줍음 · 달 졸림 · 수성 깜짝 · 화성 씩씩 · 금성 윙크 메롱 · 지구 활짝 ·
## 해왕성 울먹 · 천왕성 어질어질 · 토성 선글라스 · 목성 깔깔 · 태양 반짝반짝). 무늬는 얼굴을 가리지 않는 자리에
## 부딪치는 모양은 반지름 MergeLogic.radius 동그라미 그대로라, 토성 고리 · 태양 불꽃도 그 안에 들어가게 그림
## SpriteAtlas 에 한 번만 그려 두고 Sprite2D 로 옮기기만 함

const COLORS := [
	Color("#D9B38C"),   # 명왕성
	Color("#C9CDD6"),   # 달
	Color("#B0927E"),   # 수성
	Color("#E2683C"),   # 화성
	Color("#F2C46B"),   # 금성
	Color("#3E8EE6"),   # 지구
	Color("#4766E0"),   # 해왕성
	Color("#8FDDE3"),   # 천왕성
	Color("#E8C47E"),   # 토성
	Color("#E39A5B"),   # 목성
	Color("#FFC93C"),   # 태양
]
const POP := 11            # 그림 모음에서 반짝임 칸 번호 (행성 11개 다음)
const WAVE := 12           # 그림 모음에서 충격파 고리 칸 번호
const WAVE_R := 90.0       # 충격파 칸(200 × 200)에 그린 고리 반지름
const SATURN := 8          # 토성 단계 (몸 + 고리라 그림 · 물리 모양이 다름)
const RING_REACH := 1.3    # 토성 고리 끝 = 몸 반지름의 1.3배 (몸은 다른 행성처럼 MergeLogic.radius 크기라 천왕성보다 큼)
const SATURN_BODY := 1.0 / RING_REACH   # 토성 몸 반지름 (고리 끝까지가 1)
const SATURN_TILT := -0.3  # 고리 기울기 (라디안)
const RING_RY := 0.3       # 고리 바깥 타원 세로 반지름 (반지름 1 기준)
const RING_IN := Vector2(0.83, 0.2)     # 고리 안쪽 타원 (고리 끝 반지름 1 기준)
const RING_GAP := Vector2(0.915, 0.25)  # 고리 사이 틈 (카시니 틈: 안쪽 B 고리 · 바깥 A 고리)
const RING_ICE := 13       # 그림 모음에서 고리 얼음 알갱이 칸 번호
const RING_ROCK := 14      # 그림 모음에서 고리 돌 알갱이 칸 번호
const BIT_R := 5.0         # 알갱이 칸(12 × 12)에 그린 알갱이 반지름
const INK := Color("#3B2235")         # 눈 · 입 선
const MOUTH := Color("#8A2B3E")       # 벌린 입 속
const TONGUE := Color("#FF7E8E")
const BLUSH := Color(1.0, 0.45, 0.6, 0.45)


## 그림이 차지하는 반지름: 몸 반지름, 토성은 고리 끝까지
static func reach(tier: int) -> float:
	var r := MergeLogic.radius(tier)
	return r * RING_REACH if clampi(tier, 0, MergeLogic.TIERS - 1) == SATURN else r


## 그림 모음에 넣을 그림 크기들 (행성 11개 + 반짝임). 지름에 가장자리 여유만
static func atlas_sizes() -> Array:
	var out: Array = []
	for t in MergeLogic.TIERS:
		out.append(Vector2.ONE * (reach(t) * 2.0 + 10.0))
	out.append(Vector2(140, 140))
	out.append(Vector2(200, 200))
	out.append(Vector2(12, 12))
	out.append(Vector2(12, 12))
	return out


## 그림 모음 칸 하나 그리기 (SpriteAtlas 의 painter)
static func paint_cell(ci: CanvasItem, i: int, rect: Rect2) -> void:
	if i == POP:
		draw_pop(ci, rect.get_center(), rect.size.x * 0.5)
	elif i == WAVE:
		draw_wave(ci, rect.get_center(), WAVE_R)
	elif i == RING_ICE:
		draw_ring_ice(ci, rect.get_center(), BIT_R)
	elif i == RING_ROCK:
		draw_ring_rock(ci, rect.get_center(), BIT_R)
	else:
		draw_unit(ci, i, rect.get_center(), reach(i))


## 행성 하나. c: 가운데, r: 그림 반지름 (reach 면 게임 크기 그대로, 토성은 고리 끝까지)
static func draw_unit(ci: CanvasItem, tier: int, c: Vector2, r: float) -> void:
	tier = clampi(tier, 0, MergeLogic.TIERS - 1)
	var col: Color = COLORS[tier]
	var edge := _edge(r)
	if tier == SATURN:
		_saturn(ci, c, r, col, edge)
		return
	if tier == 10:
		_sun(ci, c, r, col, edge)
		return
	var disk := _body(ci, c, r, col, edge)
	match tier:
		0:   # 명왕성: 베이지 + 밝은 하트 무늬
			_fill(ci, _blob(_at(c, r, -0.45, -0.36), 0.22 * r, 0.2 * r, 1.0), disk, col.darkened(0.16))
			_fill(ci, _heart(_at(c, r, 0.36, 0.54), 0.32 * r), disk, Color("#F6E9D4"))
		1:   # 달: 회색 + 어두운 바다 + 구덩이
			_fill(ci, _blob(_at(c, r, -0.22, -0.18), 0.34 * r, 0.26 * r, 2.0), disk, col.darkened(0.14))
			_fill(ci, _blob(_at(c, r, 0.3, 0.12), 0.2 * r, 0.16 * r, 4.0), disk, col.darkened(0.14))
			_crater(ci, _at(c, r, 0.26, -0.45), 0.13 * r, col)
			_crater(ci, _at(c, r, -0.34, 0.4), 0.16 * r, col)
			_crater(ci, _at(c, r, 0.38, 0.46), 0.1 * r, col)
		2:   # 수성: 잿빛 갈색 + 구덩이 많이
			_fill(ci, _blob(_at(c, r, 0.2, 0.25), 0.3 * r, 0.22 * r, 3.0), disk, col.darkened(0.1))
			_crater(ci, _at(c, r, -0.35, -0.5), 0.14 * r, col)
			_crater(ci, _at(c, r, 0.45, -0.45), 0.1 * r, col)
			_crater(ci, _at(c, r, 0.1, 0.64), 0.15 * r, col)
			_crater(ci, _at(c, r, -0.52, 0.42), 0.09 * r, col)
			_crater(ci, _at(c, r, 0.48, 0.42), 0.11 * r, col)
			_crater(ci, _at(c, r, 0.0, -0.62), 0.08 * r, col)
		3:   # 화성: 붉은 주황 + 어두운 땅 + 흰 극관
			_fill(ci, _blob(_at(c, r, -0.18, 0.1), 0.42 * r, 0.22 * r, 5.0), disk, col.darkened(0.2))
			_fill(ci, _blob(_at(c, r, 0.46, 0.34), 0.2 * r, 0.16 * r, 6.0), disk, col.darkened(0.2))
			_fill(ci, _ellipse(_at(c, r, 0.0, -0.98), 0.52 * r, 0.3 * r), disk, Color("#FFF6F0"))
			_fill(ci, _ellipse(_at(c, r, 0.05, 1.0), 0.3 * r, 0.14 * r), disk, Color("#FBE3D8"))
		4:   # 금성: 옅은 노랑 + 소용돌이 구름 띠
			_fill(ci, _band(c, r, -0.46, 0.13, 0.07, 1.3, 0.3), disk, col.lightened(0.35))
			_fill(ci, _band(c, r, -0.08, 0.17, 0.09, 1.1, 2.0), disk, col.lightened(0.3))
			_fill(ci, _band(c, r, 0.2, 0.07, 0.06, 1.5, 1.0), disk, col.darkened(0.12))
			_fill(ci, _band(c, r, 0.46, 0.12, 0.07, 1.2, 4.0), disk, col.lightened(0.3))
		5:   # 지구: 파란 바다 + 초록 땅 + 흰 구름
			_fill(ci, _blob(_at(c, r, -0.3, -0.12), 0.34 * r, 0.42 * r, 7.0), disk, Color("#4FBF5E"))
			_fill(ci, _blob(_at(c, r, 0.42, 0.4), 0.3 * r, 0.24 * r, 8.0), disk, Color("#4FBF5E"))
			_fill(ci, _blob(_at(c, r, 0.38, -0.52), 0.16 * r, 0.12 * r, 9.0), disk, Color("#4FBF5E"))
			_fill(ci, _ellipse(_at(c, r, 0.1, -0.24), 0.36 * r, 0.065 * r, -0.15), disk, Color(1, 1, 1, 0.85))
			_fill(ci, _ellipse(_at(c, r, -0.12, 0.6), 0.42 * r, 0.07 * r, 0.1), disk, Color(1, 1, 1, 0.85))
			_fill(ci, _ellipse(_at(c, r, 0.6, 0.04), 0.22 * r, 0.05 * r, -0.2), disk, Color(1, 1, 1, 0.8))
			_fill(ci, _ellipse(_at(c, r, 0.0, -0.98), 0.5 * r, 0.2 * r), disk, Color(1, 1, 1, 0.9))
		6:   # 해왕성: 짙은 파랑 + 밝은 띠 + 검은 점 + 흰 구름
			_fill(ci, _band(c, r, -0.5, 0.12, 0.03, 1.0, 0.5), disk, col.lightened(0.2))
			_fill(ci, _band(c, r, 0.42, 0.16, 0.03, 1.0, 2.5), disk, col.lightened(0.15))
			_fill(ci, _ellipse(_at(c, r, 0.34, 0.56), 0.18 * r, 0.09 * r, -0.1), disk, col.darkened(0.42))
			_fill(ci, _ellipse(_at(c, r, 0.4, 0.43), 0.13 * r, 0.03 * r, -0.1), disk, Color(1, 1, 1, 0.85))
			_fill(ci, _ellipse(_at(c, r, -0.2, -0.56), 0.14 * r, 0.03 * r), disk, Color(1, 1, 1, 0.7))
		7:   # 천왕성: 옅은 하늘색 + 흐린 띠
			_fill(ci, _band(c, r, -0.4, 0.22, 0.02, 1.0, 0.0), disk, col.lightened(0.3))
			_fill(ci, _band(c, r, 0.1, 0.1, 0.02, 1.0, 1.5), disk, col.lightened(0.18))
			_fill(ci, _band(c, r, 0.48, 0.16, 0.02, 1.0, 3.0), disk, col.darkened(0.1))
		9:   # 목성: 주황 줄무늬 + 붉은 점
			var light := Color("#F7D7B0")
			var dark := Color("#C26C38")
			_fill(ci, _band(c, r, -0.66, 0.14, 0.03, 1.6, 0.4), disk, dark)
			_fill(ci, _band(c, r, -0.38, 0.18, 0.04, 1.4, 1.2), disk, light)
			_fill(ci, _band(c, r, -0.1, 0.13, 0.04, 1.8, 2.2), disk, dark)
			_fill(ci, _band(c, r, 0.17, 0.18, 0.04, 1.3, 3.0), disk, light)
			_fill(ci, _band(c, r, 0.46, 0.12, 0.03, 1.6, 4.1), disk, dark.lightened(0.1))
			_fill(ci, _band(c, r, 0.72, 0.14, 0.03, 1.2, 5.0), disk, light)
			_fill(ci, _ellipse(_at(c, r, 0.5, 0.5), 0.18 * r, 0.1 * r, -0.2), disk, Color("#B9402B"))
			_fill(ci, _ellipse(_at(c, r, 0.5, 0.5), 0.1 * r, 0.05 * r, -0.2), disk, Color("#DE6A4C"))
	_light(ci, c, r - edge * 0.5, disk)
	# 작은 행성일수록 얼굴을 조금 크게 (귀엽게)
	_face(ci, tier, c + Vector2(0, 0.12) * r, r * (1.12 - 0.012 * tier))
	_rim(ci, c, r, edge, col)


## 테두리 두께
static func _edge(r: float) -> float:
	return 1.0 + r * 0.045


## 토성 고리의 바깥 테두리 (그린 선 두께까지 포함, 가운데 기준, 기울어진 채). 물리 모양으로 씀:
## 토성 = 이 볼록한 타원 + 반지름 r * SATURN_BODY 동그라미(몸). 그림과 딱 맞음
static func saturn_hull(r: float) -> PackedVector2Array:
	var edge := _edge(r)
	var rx := r - edge * 0.15
	var ry := r * RING_RY + edge * 0.35
	var out := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		out.append(Vector2(cos(a) * rx, sin(a) * ry).rotated(SATURN_TILT))
	return out


# ── 행성 몸 ──────────────────────────────────────────
## 바탕 동그라미를 칠하고, 무늬를 잘라 낼 동그라미 모양을 돌려줌
static func _body(ci: CanvasItem, c: Vector2, r: float, col: Color, edge: float) -> PackedVector2Array:
	var rr := r - edge * 0.5
	ci.draw_circle(c, rr, col, true, -1.0, true)
	return _ellipse(c, rr, rr, 0.0, _sides(r))


## 진한 테두리 (무늬 끝의 계단도 덮음)
static func _rim(ci: CanvasItem, c: Vector2, r: float, edge: float, col: Color) -> void:
	ci.draw_arc(c, r - edge * 0.5, 0.0, TAU, _sides(r), col.darkened(0.5), edge, true)


## 오른쪽 아래 그늘(초승달 모양) + 왼쪽 위 빛
static func _light(ci: CanvasItem, c: Vector2, r: float, disk: PackedVector2Array) -> void:
	var cut := _ellipse(c - Vector2(0.22, 0.22) * r, r * 1.04, r * 1.04, 0.0, _sides(r))
	for part in Geometry2D.clip_polygons(disk, cut):
		ci.draw_colored_polygon(part, Color(0.08, 0.03, 0.2, 0.22))
	ci.draw_colored_polygon(_ellipse(_at(c, r, -0.42, -0.42), 0.2 * r, 0.11 * r, -PI / 4.0), Color(1, 1, 1, 0.42))
	ci.draw_circle(_at(c, r, -0.18, -0.62), 0.05 * r, Color(1, 1, 1, 0.42), true, -1.0, true)


## 토성: r = 고리 끝까지. 몸은 r * SATURN_BODY, 비스듬한 고리가 r 까지. 고리 뒤쪽 반 → 몸 → 고리 앞쪽 반 순서
static func _saturn(ci: CanvasItem, c: Vector2, r: float, col: Color, edge: float) -> void:
	var tilt := SATURN_TILT
	var ring := Color("#EED7A1")
	var ring_dark := Color("#8E6E3C")
	var rb := r * SATURN_BODY
	_ring_half(ci, c, r, tilt, false, ring, ring_dark, edge)
	var disk := _body(ci, c, rb, col, edge)
	_fill(ci, _band(c, rb, -0.34, 0.12, 0.03, 1.0, 0.5), disk, col.darkened(0.14))
	_fill(ci, _band(c, rb, -0.02, 0.2, 0.03, 1.0, 1.5), disk, col.lightened(0.25))
	_fill(ci, _band(c, rb, 0.36, 0.14, 0.03, 1.0, 2.5), disk, col.darkened(0.12))
	_light(ci, c, rb - edge * 0.5, disk)
	_face(ci, SATURN, c + Vector2(0, -0.12) * rb, rb * 0.95)
	_rim(ci, c, rb, edge, col)
	_ring_half(ci, c, r, tilt, true, ring, ring_dark, edge)


## 고리 반쪽 (front = 몸 앞쪽 아래 반). 바깥 · 안쪽 가장자리에만 선을 그어 두 반쪽이 이음매 없이 붙게
static func _ring_half(ci: CanvasItem, c: Vector2, r: float, tilt: float, front: bool,
		fill: Color, line: Color, edge: float) -> void:
	var n := 24
	var from := 0.0 if front else PI
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var gap := PackedVector2Array()
	for i in n + 1:
		var a := from + PI * float(i) / n
		var d := Vector2(cos(a), sin(a))
		outer.append(c + (d * Vector2(r - edge * 0.5, r * RING_RY)).rotated(tilt))
		inner.append(c + (d * RING_IN * r).rotated(tilt))
		gap.append(c + (d * RING_GAP * r).rotated(tilt))
	var poly := outer.duplicate()
	var back := inner.duplicate()
	back.reverse()
	poly.append_array(back)
	ci.draw_colored_polygon(poly, fill)
	ci.draw_polyline(gap, Color(line, 0.45), maxf(1.0, edge * 0.5), true)
	ci.draw_polyline(outer, line, edge * 0.7, true)
	ci.draw_polyline(inner, line, edge * 0.7, true)


## 태양: 불꽃 가장자리 + 노란 얼굴 + 밝은 속 (그늘 없음)
static func _sun(ci: CanvasItem, c: Vector2, r: float, col: Color, edge: float) -> void:
	var flame := PackedVector2Array()
	var n := 96
	for i in n:
		var a := TAU * float(i) / n
		var k := 0.9 + 0.1 * pow(0.5 + 0.5 * cos(a * 12.0), 2.0)
		flame.append(c + Vector2(cos(a), sin(a)) * (r - 1.0) * k)
	ci.draw_colored_polygon(flame, Color("#F2851C"))
	ci.draw_polyline(flame + PackedVector2Array([flame[0]]), Color("#E06A10"), 1.5, true)
	for inner in Geometry2D.offset_polygon(flame, -edge):
		ci.draw_colored_polygon(inner, Color("#FFA92E"))
	ci.draw_circle(c, r * 0.8, col, true, -1.0, true)
	ci.draw_arc(c, r * 0.8, 0.0, TAU, _sides(r), Color("#F2961E"), edge * 0.6, true)
	ci.draw_circle(c + Vector2(-0.06, -0.06) * r, r * 0.58, Color("#FFE170"), true, -1.0, true)
	ci.draw_circle(c + Vector2(-0.12, -0.12) * r, r * 0.34, Color("#FFF0A8"), true, -1.0, true)
	for p: Vector2 in [Vector2(0.52, -0.22), Vector2(0.3, 0.58), Vector2(-0.36, 0.55)]:
		ci.draw_circle(c + p * r, r * 0.06, Color("#F7B733"), true, -1.0, true)
	ci.draw_colored_polygon(_ellipse(_at(c, r, -0.36, -0.4), 0.17 * r, 0.09 * r, -PI / 4.0), Color(1, 1, 1, 0.5))
	_face(ci, 10, c + Vector2(0, 0.06) * r, r * 0.72)


# ── 얼굴 ────────────────────────────────────────────
## 행성마다 다른 표정. fc: 얼굴 가운데, k: 얼굴 크기 (반지름쯤). 눈은 (±0.28, -0.04)k, 입은 (0, 0.2)k 자리
static func _face(ci: CanvasItem, tier: int, fc: Vector2, k: float) -> void:
	var lw := maxf(1.0, k * 0.06)
	var le := fc + Vector2(-0.28, -0.04) * k
	var re := fc + Vector2(0.28, -0.04) * k
	var m := fc + Vector2(0, 0.2) * k
	match tier:
		0:   # 명왕성: 수줍게 웃음 (가장 작아서)
			_blush(ci, fc, k)
			_eye_happy(ci, le, k, lw)
			_eye_happy(ci, re, k, lw)
			_mouth_smile(ci, m, 0.1 * k, lw)
		1:   # 달: 졸림 (밤에만 떠서)
			_eye_sleepy(ci, le, k, lw)
			_eye_sleepy(ci, re, k, lw)
			_mouth_o(ci, m + Vector2(0, 0.03) * k, 0.045 * k, 0.055 * k)
		2:   # 수성: 깜짝 놀람 (해에 너무 가까워서)
			_eye_round(ci, le, k, lw)
			_eye_round(ci, re, k, lw)
			for e: Vector2 in [le, re]:
				ci.draw_arc(e + Vector2(0, -0.2) * k, 0.1 * k, PI + 0.6, TAU - 0.6, 10, INK, lw, true)
			_mouth_o(ci, m + Vector2(0, 0.05) * k, 0.07 * k, 0.09 * k)
		3:   # 화성: 씩씩 (붉은 전쟁의 별)
			_eye_dot(ci, le, k)
			_eye_dot(ci, re, k)
			_brows(ci, fc, k, lw * 1.2, -0.13, -0.27)
			_mouth_frown(ci, m + Vector2(0, 0.03) * k, 0.1 * k, lw)
		4:   # 금성: 윙크하며 메롱
			_blush(ci, fc, k)
			_eye_dot(ci, le, k)
			_eye_happy(ci, re, k, lw)
			_mouth_tongue(ci, m, 0.13 * k, lw)
		5:   # 지구: 활짝 웃음
			_blush(ci, fc, k)
			_eye_dot(ci, le, k)
			_eye_dot(ci, re, k)
			_mouth_open(ci, m + Vector2(0, -0.04) * k, 0.15 * k, lw, 1)
		6:   # 해왕성: 울먹 (가장 멀고 추워서)
			_eye_glossy(ci, le, k)
			_eye_glossy(ci, re, k)
			_brows(ci, fc, k, lw, -0.29, -0.19)
			_mouth_frown(ci, m + Vector2(0, 0.04) * k, 0.08 * k, lw)
			_tear(ci, le + Vector2(-0.07, 0.19) * k, k)
		7:   # 천왕성: 어질어질 (누워서 돌아서)
			_eye_spiral(ci, le, k, lw, 1.0)
			_eye_spiral(ci, re, k, lw, -1.0)
			_mouth_wavy(ci, m + Vector2(0, 0.03) * k, 0.12 * k, lw)
		8:   # 토성: 선글라스 멋쟁이 (고리 장식)
			_shades(ci, le, re, k, lw)
			_mouth_smirk(ci, m, 0.12 * k, lw)
		9:   # 목성: 깔깔 (가장 큰 행성)
			_eye_squeeze(ci, le, k, lw, 1.0)
			_eye_squeeze(ci, re, k, lw, -1.0)
			_mouth_open(ci, m + Vector2(0, -0.05) * k, 0.18 * k, lw, 1)
		10:  # 태양: 반짝반짝
			_blush(ci, fc, k)
			_eye_star(ci, le, k)
			_eye_star(ci, re, k)
			_mouth_open(ci, m + Vector2(0, -0.04) * k, 0.18 * k, lw, 2)


static func _blush(ci: CanvasItem, fc: Vector2, k: float) -> void:
	for sx in [-1.0, 1.0]:
		ci.draw_colored_polygon(_ellipse(fc + Vector2(0.47 * sx, 0.13) * k, 0.12 * k, 0.07 * k), BLUSH)


## 눈썹: inner_y 가 눈썹 안쪽 끝 높이, outer_y 가 바깥쪽 끝 높이 (안쪽이 낮으면 화남, 높으면 걱정)
static func _brows(ci: CanvasItem, fc: Vector2, k: float, lw: float, inner_y: float, outer_y: float) -> void:
	for sx in [-1.0, 1.0]:
		ci.draw_line(fc + Vector2(0.42 * sx, outer_y) * k, fc + Vector2(0.16 * sx, inner_y) * k, INK, lw, true)


## 동그란 까만 눈 + 반짝
static func _eye_dot(ci: CanvasItem, p: Vector2, k: float) -> void:
	ci.draw_circle(p, 0.095 * k, INK, true, -1.0, true)
	ci.draw_circle(p + Vector2(-0.03, -0.035) * k, 0.035 * k, Color.WHITE, true, -1.0, true)


## 촉촉한 눈 (반짝이 둘)
static func _eye_glossy(ci: CanvasItem, p: Vector2, k: float) -> void:
	ci.draw_circle(p, 0.11 * k, INK, true, -1.0, true)
	ci.draw_circle(p + Vector2(-0.035, -0.04) * k, 0.048 * k, Color.WHITE, true, -1.0, true)
	ci.draw_circle(p + Vector2(0.04, 0.045) * k, 0.022 * k, Color.WHITE, true, -1.0, true)


## 웃는 눈 ∩
static func _eye_happy(ci: CanvasItem, p: Vector2, k: float, lw: float) -> void:
	ci.draw_arc(p + Vector2(0, 0.045) * k, 0.085 * k, PI + 0.3, TAU - 0.3, 12, INK, lw, true)


## 감은 눈 ∪ (졸림)
static func _eye_sleepy(ci: CanvasItem, p: Vector2, k: float, lw: float) -> void:
	ci.draw_arc(p + Vector2(0, -0.04) * k, 0.085 * k, 0.3, PI - 0.3, 12, INK, lw, true)


## 휘둥그런 눈 (흰자 + 작은 눈동자)
static func _eye_round(ci: CanvasItem, p: Vector2, k: float, lw: float) -> void:
	ci.draw_circle(p, 0.13 * k, Color.WHITE, true, -1.0, true)
	ci.draw_arc(p, 0.13 * k, 0.0, TAU, 24, INK, lw * 0.8, true)
	ci.draw_circle(p + Vector2(0, 0.01) * k, 0.055 * k, INK, true, -1.0, true)


## 질끈 감은 눈 > (dir -1 이면 <)
static func _eye_squeeze(ci: CanvasItem, p: Vector2, k: float, lw: float, dir: float) -> void:
	ci.draw_polyline(PackedVector2Array([p + Vector2(-0.07 * dir, -0.075) * k, p + Vector2(0.06 * dir, 0.0) * k,
		p + Vector2(-0.07 * dir, 0.075) * k]), INK, lw * 1.1, true)


## 별 눈
static func _eye_star(ci: CanvasItem, p: Vector2, k: float) -> void:
	var star := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		star.append(p + Vector2.from_angle(a) * k * (0.15 if i % 2 == 0 else 0.065))
	ci.draw_colored_polygon(star, Color("#B4501E"))
	ci.draw_circle(p + Vector2(-0.025, -0.03) * k, 0.025 * k, Color.WHITE, true, -1.0, true)


## 빙글빙글 눈 (dir 로 도는 방향)
static func _eye_spiral(ci: CanvasItem, p: Vector2, k: float, lw: float, dir: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		pts.append(p + Vector2.from_angle(dir * t * TAU * 1.6) * 0.14 * k * t)
	ci.draw_polyline(pts, INK, lw * 0.6, true)


## 선글라스: 윗변이 납작한 알 두 개 + 다리 + 반짝
static func _shades(ci: CanvasItem, le: Vector2, re: Vector2, k: float, lw: float) -> void:
	var glass := Color("#231A33")
	for p: Vector2 in [le, re]:
		var lens := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			var v := Vector2(cos(a) * 0.17, sin(a) * 0.12)
			if v.y < 0.0:
				v.y *= 0.5
			lens.append(p + v * k)
		ci.draw_colored_polygon(lens, glass)
		ci.draw_line(p + Vector2(-0.1, 0.02) * k, p + Vector2(-0.03, -0.04) * k, Color(1, 1, 1, 0.75), lw * 0.8, true)
	ci.draw_line(le + Vector2(0.15, -0.04) * k, re + Vector2(-0.15, -0.04) * k, glass, lw * 1.2, true)


## 웃는 입 ‿
static func _mouth_smile(ci: CanvasItem, m: Vector2, w: float, lw: float) -> void:
	ci.draw_arc(m - Vector2(0, w * 0.6), w, 0.55, PI - 0.55, 14, INK, lw, true)


## 시무룩한 입 ⌒
static func _mouth_frown(ci: CanvasItem, m: Vector2, w: float, lw: float) -> void:
	ci.draw_arc(m + Vector2(0, w * 0.6), w, PI + 0.55, TAU - 0.55, 14, INK, lw, true)


## 동그랗게 벌린 입 o
static func _mouth_o(ci: CanvasItem, m: Vector2, rx: float, ry: float) -> void:
	ci.draw_colored_polygon(_ellipse(m, rx, ry, 0.0, 16), INK)
	ci.draw_colored_polygon(_ellipse(m + Vector2(0, ry * 0.2), rx * 0.6, ry * 0.55, 0.0, 12), MOUTH)


## 물결 입 ~
static func _mouth_wavy(ci: CanvasItem, m: Vector2, w: float, lw: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		pts.append(m + Vector2(lerpf(-w, w, t), sin(t * TAU * 2.0) * w * 0.12))
	ci.draw_polyline(pts, INK, lw * 0.85, true)


## 한쪽만 올라간 입 (씩)
static func _mouth_smirk(ci: CanvasItem, m: Vector2, w: float, lw: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(m + Vector2(lerpf(-0.7, 0.8, t), 0.22 * sin(t * PI) - 0.32 * t * t) * w)
	ci.draw_polyline(pts, INK, lw, true)


## 크게 벌린 입 D: 위는 평평, 아래는 둥글게. inner 1 = 혀, 2 = 윗니 + 혀
static func _mouth_open(ci: CanvasItem, m: Vector2, w: float, lw: float, inner: int) -> void:
	var poly := PackedVector2Array()
	for i in 17:
		var a := PI * i / 16.0
		poly.append(m + Vector2(cos(a) * w, sin(a) * w * 0.9))
	ci.draw_colored_polygon(poly, MOUTH)
	for part in Geometry2D.intersect_polygons(_ellipse(m + Vector2(0, 0.78 * w), 0.55 * w, 0.4 * w), poly):
		ci.draw_colored_polygon(part, TONGUE)
	if inner == 2:
		var band := PackedVector2Array([m + Vector2(-w, -1.0), m + Vector2(w, -1.0), m + Vector2(w, w * 0.24), m + Vector2(-w, w * 0.24)])
		for part in Geometry2D.intersect_polygons(band, poly):
			ci.draw_colored_polygon(part, Color.WHITE)
	ci.draw_polyline(poly + PackedVector2Array([poly[0]]), INK, lw, true)


## 메롱: 웃는 입 + 오른쪽으로 내민 혀
static func _mouth_tongue(ci: CanvasItem, m: Vector2, w: float, lw: float) -> void:
	var t0 := m - Vector2(0, w * 0.6) + Vector2.from_angle(1.25) * w   # 웃는 입 선 위의 한 점
	var tg := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		tg.append(t0 + Vector2(cos(a) * 0.32 * w, sin(a) * 0.45 * w))
	ci.draw_colored_polygon(tg, TONGUE)
	ci.draw_polyline(tg, INK, lw * 0.8, true)
	ci.draw_line(t0, t0 + Vector2(0, 0.22 * w), Color(INK, 0.45), lw * 0.6, true)
	_mouth_smile(ci, m, w, lw)


## 눈물 한 방울 (위가 뾰족)
static func _tear(ci: CanvasItem, p: Vector2, k: float) -> void:
	var drop := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		drop.append(p + Vector2(0.4 * sin(a) * (1.0 - cos(a)), -cos(a)) * 0.07 * k)
	ci.draw_colored_polygon(drop, Color("#9BDCFF"))
	ci.draw_circle(p + Vector2(-0.012, 0.02) * k, 0.012 * k, Color.WHITE, true, -1.0, true)


# ── 무늬 도우미 ──────────────────────────────────────
## 무늬 모양을 행성 동그라미 안으로 잘라 칠함
static func _fill(ci: CanvasItem, poly: PackedVector2Array, disk: PackedVector2Array, col: Color) -> void:
	for part in Geometry2D.intersect_polygons(poly, disk):
		ci.draw_colored_polygon(part, col)


## 구덩이: 진한 동그라미 + 조금 밝은 안쪽 (오른쪽 아래로 치우쳐 움푹해 보이게)
static func _crater(ci: CanvasItem, p: Vector2, cr: float, col: Color) -> void:
	ci.draw_circle(p, cr, col.darkened(0.22), true, -1.0, true)
	ci.draw_circle(p + Vector2(cr, cr) * 0.18, cr * 0.72, col.darkened(0.08), true, -1.0, true)


static func _at(c: Vector2, r: float, x: float, y: float) -> Vector2:
	return c + Vector2(x, y) * r


static func _sides(r: float) -> int:
	return clampi(int(r * 0.6), 24, 72)


static func _ellipse(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return out


## 울퉁불퉁한 덩어리 (땅 · 바다 · 얼룩). ph 로 모양을 바꿈 (같은 ph 면 늘 같은 모양)
static func _blob(c: Vector2, rx: float, ry: float, ph: float, n: int = 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		var w := 1.0 + 0.16 * sin(a * 3.0 + ph) + 0.09 * sin(a * 5.0 + ph * 2.3)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry) * w)
	return out


## 가로 물결 띠 (가스 행성 줄무늬). 좌표는 반지름 r 을 1 로 본 값
static func _band(c: Vector2, r: float, y0: float, thick: float, amp: float, freq: float, ph: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var x := -1.1 + 2.2 * float(i) / n
		var y := y0 + amp * sin(x * freq * PI + ph)
		var t := thick * (0.5 + 0.12 * sin(x * 2.0 * PI + ph * 1.7))
		top.append(c + Vector2(x, y - t) * r)
		bot.append(c + Vector2(x, y + t) * r)
	bot.reverse()
	top.append_array(bot)
	return top


## 하트 (명왕성 무늬). size: 대략 폭
static func _heart(c: Vector2, size: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := size / 32.0
	for i in 36:
		var t := TAU * float(i) / 36
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		out.append(c + Vector2(x, y + 2.5) * k)
	return out


## 합쳐질 때 퍼지는 충격파: 가운데가 밝고 안쪽으로 번지는 옅은 하늘색 고리 (R = 고리 반지름)
static func draw_wave(ci: CanvasItem, c: Vector2, rr: float) -> void:
	var tint := Color("#D6ECFF")
	ci.draw_arc(c, rr * 0.84, 0.0, TAU, 64, Color(tint, 0.18), rr * 0.14, true)
	ci.draw_arc(c, rr * 0.93, 0.0, TAU, 64, Color(tint, 0.45), rr * 0.07, true)
	ci.draw_arc(c, rr * 0.97, 0.0, TAU, 64, Color(1, 1, 1, 0.9), rr * 0.035, true)


## 토성 고리 위 한 점 (토성 가운데 기준, 고리 기울기 포함). r: 고리 끝 반지름 · u: 고리 안쪽 0 ~ 바깥 1
## (고리 선에 걸리지 않게 띠 안쪽 80%만 씀) · a: 타원 위 각도 (sin a > 0 = 몸 앞쪽 아래 반)
static func ring_point(r: float, u: float, a: float) -> Vector2:
	var outer := Vector2(1.0 - _edge(r) * 0.5 / r, RING_RY)
	var e := RING_IN.lerp(outer, 0.1 + 0.8 * clampf(u, 0.0, 1.0)) * r
	return Vector2(cos(a) * e.x, sin(a) * e.y).rotated(SATURN_TILT)


## 고리 알갱이가 보이는 정도: 앞쪽 반은 늘 보이고, 뒤쪽 반은 몸 뒤로 가려짐 (몸 테두리 근처에서 흐려짐)
static func ring_bit_alpha(r: float, u: float, a: float) -> float:
	if sin(a) >= 0.0:
		return 1.0
	var d := ring_point(r, u, a).length() - r * SATURN_BODY
	return clampf((d - 1.0) / 4.0, 0.0, 1.0)


## 고리 얼음 알갱이: 반짝이는 흰 알맹이 + 옅은 빛 (rr: 빛 반지름)
static func draw_ring_ice(ci: CanvasItem, c: Vector2, rr: float) -> void:
	ci.draw_circle(c, rr, Color(1.0, 0.98, 0.88, 0.5), true, -1.0, true)
	ci.draw_circle(c, rr * 0.6, Color(1, 1, 1, 1), true, -1.0, true)


## 고리 돌 알갱이: 진한 갈색 알맹이 + 작은 빛
static func draw_ring_rock(ci: CanvasItem, c: Vector2, rr: float) -> void:
	ci.draw_circle(c, rr * 0.7, Color("#8E6E3C"), true, -1.0, true)
	ci.draw_circle(c + Vector2(-0.25, -0.25) * rr, rr * 0.25, Color("#E2C994"), true, -1.0, true)


## 합쳐질 때 터지는 반짝임: 흰 고리와 작은 별 여덟 개
static func draw_pop(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r * 0.62, 0.0, TAU, 40, Color(1, 1, 1, 0.9), r * 0.08, true)
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var p := c + Vector2(cos(a), sin(a)) * r * 0.85
		var star := PackedVector2Array()
		for j in 8:
			var b := TAU * j / 8.0
			star.append(p + Vector2(cos(b), sin(b)) * r * (0.13 if j % 2 == 0 else 0.05))
		ci.draw_colored_polygon(star, Color("#FFF3B0") if k % 2 == 0 else Color.WHITE)
