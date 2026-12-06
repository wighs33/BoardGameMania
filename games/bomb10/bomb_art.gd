class_name BombArt
extends RefCounted
## 폭탄 10 그림: 숫자가 적힌 동그란 폭탄 (보통 · 고른 것)과 터질 때 불꽃 · 연기. 코드로 그린 캐주얼 스타일
## 그림 모음 칸 번호: 0~8 = 숫자 1~9 보통, 9~17 = 숫자 1~9 고름 (빨갛게 달아오르고 심지에 불이 붙음),
## 18 = 펑 불꽃, 19 = 연기, 20 = 금 폭탄, 21 = 고른 금 폭탄, 22 = 금 폭탄이 생길 때 반짝임

const BODY := Color("#3A3656")      # 폭탄 몸
const PICK := Color("#E5533D")      # 고른 폭탄 몸
const RING := Color("#FFC93C")      # 고른 폭탄 둘레
const CAP := Color("#A9B1C4")       # 심지 꽂는 쇠 마개
const FUSE := Color("#C9A26B")      # 심지
const GOLD_BODY := Color("#F0B429") # 금 폭탄 몸
const GOLD_PICK := Color("#FFC94A") # 고른 금 폭탄 몸 (둘레는 빨강)
const BOOM := 18
const SMOKE := 19
const GOLD_CELL := 20               # 금 폭탄 (21 = 고른 금 폭탄)
const SHINE := 22
const BOMB_R := 0.39                # 폭탄 몸 반지름 = 칸 (짧은 변) 의 이만큼. 지름이 칸의 0.78 이라 이웃 폭탄과 칸의 0.22 넘게 띄움


## cell: 칸의 짧은 변 (폭탄 그림은 정사각형)
static func atlas_sizes(cell: float) -> Array:
	var out: Array = []
	for i in 18:
		out.append(Vector2(cell, cell))
	out.append(Vector2(cell, cell) * 2.0)   # 펑 불꽃은 칸보다 크게
	out.append(Vector2(cell, cell))         # 연기
	out.append(Vector2(cell, cell))         # 금 폭탄
	out.append(Vector2(cell, cell))         # 고른 금 폭탄
	out.append(Vector2(cell, cell) * 1.8)   # 반짝임
	return out


## 그림 모음 칸 하나 (SpriteAtlas 의 painter)
static func paint_cell(ci: CanvasItem, i: int, rect: Rect2) -> void:
	if i == BOOM:
		draw_boom(ci, rect.get_center(), rect.size.x * 0.5)
	elif i == SMOKE:
		draw_smoke(ci, rect.get_center(), rect.size.x * 0.5)
	elif i == GOLD_CELL or i == GOLD_CELL + 1:
		draw_gold(ci, rect.get_center(), rect.size.x * BOMB_R, i == GOLD_CELL + 1)
	elif i == SHINE:
		draw_shine(ci, rect.get_center(), rect.size.x * 0.5)
	else:
		draw_bomb(ci, rect.get_center(), rect.size.x * BOMB_R, i % 9 + 1, i >= 9)


## 칸 값 (1~9, BombLogic.GOLD) 의 그림 칸 번호
static func cell_index(n: int, picked: bool) -> int:
	if n == BombLogic.GOLD:
		return GOLD_CELL + (1 if picked else 0)
	return n - 1 + (9 if picked else 0)


## 폭탄 하나. c: 몸 가운데 (칸 가운데에 둠: 보이는 폭탄 한가운데를 누르면 칸 한가운데), r: 몸 반지름, n: 숫자
## 마개 · 심지 · 불꽃 · 고른 둘레까지 반지름의 1.2배 안에 들어감 (r = 칸의 BOMB_R 이면 칸 밖으로 안 나감)
static func draw_bomb(ci: CanvasItem, c: Vector2, r: float, n: int, picked: bool = false) -> void:
	var body := PICK if picked else BODY
	_shell(ci, c, r, body, RING, picked)
	# 숫자: 흰 글씨에 진한 테두리
	var f := UIKit.font(900)
	var fs := int(r * 1.12)
	var s := str(n)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := c + Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0 + r * 0.02)
	ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(r * 0.2)), body.darkened(0.55))
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## 금 폭탄: 금빛 몸에 흰 * (고르면 빨간 둘레 + 심지에 불). 크기 · 마개 · 심지는 숫자 폭탄과 같음
static func draw_gold(ci: CanvasItem, c: Vector2, r: float, picked: bool = false) -> void:
	var body := GOLD_PICK if picked else GOLD_BODY
	_shell(ci, c, r, body, PICK, picked)
	# 반짝이는 별 하나 (오른쪽 아래)
	ci.draw_colored_polygon(_star_pts(c + Vector2(r * 0.56, r * 0.52), r * 0.2, r * 0.05, 4, 0.0), Color(1, 1, 1, 0.9))
	_asterisk(ci, c + Vector2(0, r * 0.02), r * 0.46, Color.WHITE, body.darkened(0.5))


## 별표 * : 가운데에서 여섯 갈래 (위아래 한 줄 + 비스듬한 두 줄), 끝은 둥글게, 진한 테두리
static func _asterisk(ci: CanvasItem, c: Vector2, s: float, ink: Color, edge: Color) -> void:
	for layer in 2:
		var w := s * (0.5 if layer == 0 else 0.28)
		var col := edge if layer == 0 else ink
		for j in 3:
			var a := -PI / 2.0 + j * PI / 3.0
			var d := Vector2(cos(a), sin(a)) * s
			ci.draw_line(c - d, c + d, col, w, true)
			ci.draw_circle(c - d, w / 2.0, col, true, -1.0, true)
			ci.draw_circle(c + d, w / 2.0, col, true, -1.0, true)


## 폭탄 몸 · 마개 · 심지 (숫자 · 금 폭탄 같이 씀). picked: 둘레 ring 색 동그라미 + 심지 끝 불꽃
static func _shell(ci: CanvasItem, c: Vector2, r: float, body: Color, ring: Color, picked: bool) -> void:
	if picked:
		ci.draw_circle(c, r * 1.12, ring, true, -1.0, true)
	# 오른쪽 위로 비스듬히 꽂힌 마개와 휘어진 심지
	var dir := Vector2(cos(-0.9), sin(-0.9))
	var side := dir.orthogonal()
	var base := c + dir * r * 0.8
	var cap := PackedVector2Array([base - side * r * 0.18, base + side * r * 0.18,
		base + side * r * 0.18 + dir * r * 0.24, base - side * r * 0.18 + dir * r * 0.24])
	var tip := c + Vector2(0.97, -1.02) * r
	var fuse := PackedVector2Array()
	var p0 := c + dir * r * 1.0
	var p1 := c + Vector2(0.7, -1.12) * r
	for k in 9:
		var t := k / 8.0
		fuse.append(p0.lerp(p1, t).lerp(p1.lerp(tip, t), t))
	ci.draw_polyline(fuse, FUSE.darkened(0.25), maxf(2.5, r * 0.13), true)
	ci.draw_polyline(fuse, FUSE, maxf(1.5, r * 0.07), true)
	ci.draw_colored_polygon(cap, CAP.darkened(0.3))
	ci.draw_colored_polygon(PackedVector2Array([cap[0] + side * r * 0.04, cap[1] - side * r * 0.04,
		cap[2] - side * r * 0.04 - dir * r * 0.04, cap[3] + side * r * 0.04 - dir * r * 0.04]), CAP)
	# 몸: 아래쪽 진한 테두리 + 위쪽 반짝임
	ci.draw_circle(c, r, body.darkened(0.45), true, -1.0, true)
	ci.draw_circle(c + Vector2(0, -r * 0.05), r * 0.91, body, true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.42, -r * 0.42), r * 0.17, Color(1, 1, 1, 0.35), true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.62, -r * 0.14), r * 0.06, Color(1, 1, 1, 0.3), true, -1.0, true)
	# 심지 끝: 고른 폭탄은 불꽃, 아니면 그을린 끝
	if picked:
		_spark(ci, tip, r * 0.24)
	else:
		ci.draw_circle(tip, r * 0.07, Color("#5A4632"), true, -1.0, true)


## 심지 끝 불꽃: 주황 별 + 노란 별 + 흰 점
static func _spark(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_colored_polygon(_star_pts(p, s, s * 0.45, 8, 0.2), Color("#FF8A2A"))
	ci.draw_colored_polygon(_star_pts(p, s * 0.68, s * 0.3, 8, 0.6), Color("#FFD23F"))
	ci.draw_circle(p, s * 0.2, Color.WHITE, true, -1.0, true)


static func _star_pts(p: Vector2, outer: float, inner: float, n: int, turn: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in n * 2:
		var a := turn + TAU * j / (n * 2)
		pts.append(p + Vector2(cos(a), sin(a)) * (outer if j % 2 == 0 else inner))
	return pts


## 펑 불꽃: 들쭉날쭉한 주황 · 노랑 · 흰 겹 (R: 칸 반 크기)
static func draw_boom(ci: CanvasItem, c: Vector2, R: float) -> void:
	var outer := PackedVector2Array()
	var mid := PackedVector2Array()
	for j in 24:
		var a := TAU * j / 24.0
		var jag := 0.88 + 0.12 * sin(j * 2.7)
		outer.append(c + Vector2(cos(a), sin(a)) * R * (0.95 * jag if j % 2 == 0 else 0.6))
		mid.append(c + Vector2(cos(a + 0.13), sin(a + 0.13)) * R * (0.7 * jag if j % 2 == 0 else 0.44))
	ci.draw_colored_polygon(outer, Color("#FF6B2C"))
	ci.draw_colored_polygon(mid, Color("#FFD23F"))
	ci.draw_circle(c, R * 0.3, Color("#FFF6D5"), true, -1.0, true)


## 금 폭탄이 생길 때 뒤에서 퍼지는 금빛 반짝임: 열두 갈래 별 두 겹 (R: 그림 반 크기)
static func draw_shine(ci: CanvasItem, c: Vector2, R: float) -> void:
	ci.draw_colored_polygon(_star_pts(c, R * 0.98, R * 0.36, 12, 0.0), Color("#FFD54A"))
	ci.draw_colored_polygon(_star_pts(c, R * 0.66, R * 0.3, 12, 0.26), Color("#FFF2B3"))


## 연기 한 뭉치: 아래는 조금 진하고 위는 밝은 동그라미 넷 (R: 칸 반 크기)
static func draw_smoke(ci: CanvasItem, c: Vector2, R: float) -> void:
	var puffs := [[-0.3, 0.12, 0.36], [0.3, 0.14, 0.34], [0.0, -0.1, 0.44], [0.05, 0.25, 0.32]]
	for q in puffs:
		ci.draw_circle(c + Vector2(q[0], q[1] + 0.06) * R, q[2] * R, Color("#CFC9DA"), true, -1.0, true)
	for q in puffs:
		ci.draw_circle(c + Vector2(q[0], q[1]) * R, q[2] * R * 0.9, Color("#EEEAF3"), true, -1.0, true)
