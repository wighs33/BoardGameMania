class_name PieceArt
extends RefCounted
## 눈 달린 귀여운 말(토큰) 그리기 – 보드, 플레이어 카드, 메뉴 마스코트에서 공용으로 사용

const EYE_INK := Color("#2B2B3A")


## ci: 그릴 CanvasItem, center: 바닥 기준 중심, r: 반지름
## t: 시간(깜빡임용), phase: 개체별 위상, lift: 0~1 점프 높이, happy: 웃는 눈, square: 네모 몸통, blink: 눈 감음 (-1 = t로 정함)
## tri: 세모 몸통 (집넓히기의 세모 말)
static func draw_piece(ci: CanvasItem, center: Vector2, r: float, color: Color, t: float = 0.0,
		phase: float = 0.0, lift: float = 0.0, happy: bool = false, square: bool = false, blink: int = -1, shadow: bool = true,
		tri: bool = false) -> void:
	if r <= 0.5:
		return
	var l := clampf(lift, 0.0, 1.0)
	if shadow:
		draw_shadow(ci, center, r, l)
	draw_body(ci, center - Vector2(0, l * r * 0.9), r, color, blinking(t, phase) if blink < 0 else blink == 1, happy, square,
		Look.BEAN, 1.0, tri)


static func blinking(t: float, phase: float) -> bool:
	return fmod(t + phase * 1.37, 3.7) < 0.12


## 바닥 그림자 (점프하면 작아짐)
static func draw_shadow(ci: CanvasItem, center: Vector2, r: float, l: float) -> void:
	ci.draw_set_transform(center + Vector2(0, r * 0.82), 0.0, Vector2(1.0, 0.3))
	ci.draw_circle(Vector2.ZERO, r * (0.95 - l * 0.3), Color(0.2, 0.1, 0.15, 0.2), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 메인 메뉴 마스코트 모양: 콩(보통 말) · 두뇌 · 전구 · 안경 쓴 아는 척 캐릭터
enum Look { BEAN, BRAIN, BULB, NERD }


## 몸통과 얼굴. c: 몸 가운데. look: 마스코트 모양 (전구는 happy 일 때 불이 켜지고, 안경 캐릭터는 안경을 치켜올림)
## stretch: 두뇌를 가로로 늘리는 배율, tri: 세모 몸통 (얼굴은 넓은 아래쪽에)
static func draw_body(ci: CanvasItem, c: Vector2, r: float, color: Color, blink: bool, happy: bool, square: bool, look: int = Look.BEAN, stretch: float = 1.0,
		tri: bool = false) -> void:
	if look == Look.BULB:
		_draw_bulb(ci, c, r, blink, happy)
		return
	if look == Look.NERD:
		_draw_nerd(ci, c, r, color, blink, happy)
		return
	if look == Look.BRAIN:
		_draw_brain(ci, c, r, color, stretch)
		return
	# 몸통 (아래 진한 테두리로 입체감)
	if tri:
		var body := tri_points(c, r)
		var under := PackedVector2Array()
		for p in body:
			under.append(p + Vector2(0, r * 0.14))
		ci.draw_colored_polygon(under, color.darkened(0.3))
		ci.draw_colored_polygon(body, color)
		ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.36), r * 0.13, Color(1, 1, 1, 0.5), true, -1.0, true)
		_draw_face(ci, c + Vector2(0, r * 0.26), r * 0.8, color, blink, happy)
		return
	if square:
		var h := r * 0.93
		UIKit.draw_rbox(ci, Rect2(c + Vector2(-h, -h + r * 0.14), Vector2(h, h) * 2.0), color.darkened(0.3), r * 0.42)
		UIKit.draw_rbox(ci, Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0), color, r * 0.42)
		UIKit.draw_rbox(ci, Rect2(c + Vector2(-h * 0.72, -h * 0.78), Vector2(r * 0.42, r * 0.22)), Color(1, 1, 1, 0.45), r * 0.11)
	else:
		ci.draw_circle(c + Vector2(0, r * 0.14), r, color.darkened(0.3), true, -1.0, true)
		ci.draw_circle(c, r, color, true, -1.0, true)
		ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.42), r * 0.2, Color(1, 1, 1, 0.5), true, -1.0, true)
	_draw_face(ci, c, r, color, blink, happy)


## 모서리가 둥근 세모 (위가 뾰족). 동그라미 말과 비슷한 크기가 되도록 c 둘레 r 안팎에 맞춤
static func tri_points(c: Vector2, r: float) -> PackedVector2Array:
	var rr := r * 0.32
	var v := [c + Vector2(0, -r * 0.62), c + Vector2(r * 0.78, r * 0.62), c + Vector2(-r * 0.78, r * 0.62)]
	var out := PackedVector2Array()
	for i in 3:
		var p: Vector2 = v[i]
		var a_in := (p - (v[(i + 2) % 3] as Vector2)).orthogonal().angle()   # 들어오는 변의 바깥쪽
		var a_out := ((v[(i + 1) % 3] as Vector2) - p).orthogonal().angle()  # 나가는 변의 바깥쪽
		var sweep := wrapf(a_out - a_in, -PI, PI)
		for k in 7:
			var a := a_in + sweep * k / 6.0
			out.append(p + Vector2(cos(a), sin(a)) * rr)
	return out


## 볼터치 · 눈 · 입 (몸이 어두우면 선을 밝은 색으로)
static func _draw_face(ci: CanvasItem, c: Vector2, r: float, color: Color, blink: bool, happy: bool) -> void:
	var blush := Color(1.0, 0.55, 0.6, 0.35)
	ci.draw_circle(c + Vector2(-r * 0.58, r * 0.3), r * 0.14, blush, true, -1.0, true)
	ci.draw_circle(c + Vector2(r * 0.58, r * 0.3), r * 0.14, blush, true, -1.0, true)
	var ink := EYE_INK if color.get_luminance() > 0.25 else Color("#F4F1F8")
	var lw := maxf(2.0, r * 0.11)
	for sx in [-1.0, 1.0]:
		var e: Vector2 = c + Vector2(sx * r * 0.33, -r * 0.04)
		if happy:
			ci.draw_arc(e + Vector2(0, r * 0.06), r * 0.15, PI * 1.1, PI * 1.9, 10, ink, lw, true)
		elif blink:
			ci.draw_line(e - Vector2(r * 0.15, 0), e + Vector2(r * 0.15, 0), ink, lw, true)
		else:
			_eye(ci, e, r)
	if happy:
		ci.draw_arc(c + Vector2(0, r * 0.2), r * 0.16, 0.15, PI - 0.15, 12, ink, lw, true)
	else:
		ci.draw_arc(c + Vector2(0, r * 0.22), r * 0.1, 0.3, PI - 0.3, 10, ink, lw * 0.9, true)


static func _eye(ci: CanvasItem, e: Vector2, r: float) -> void:
	ci.draw_circle(e, r * 0.23, Color.WHITE, true, -1.0, true)
	ci.draw_circle(e + Vector2(0, r * 0.04), r * 0.12, EYE_INK, true, -1.0, true)
	ci.draw_circle(e + Vector2(-r * 0.04, -r * 0.01), r * 0.04, Color.WHITE, true, -1.0, true)


## 전구 (표정 없음): 둥근 유리알 + 좁아지는 목 + 나사 받침, 안에 필라멘트, 둘레에 빛줄기. lit 이면 필라멘트가 달아올라 더 밝게 빛남
static func _draw_bulb(ci: CanvasItem, c: Vector2, r: float, _blink: bool, lit: bool) -> void:
	var g := c + Vector2(0, -r * 0.16)   # 유리알 가운데
	var gr := r * 0.84
	var glass := Color("#FFD43B") if lit else Color("#FFE89A")
	if lit:
		ci.draw_circle(g, gr * 1.3, Color(1.0, 0.85, 0.2, 0.22), true, -1.0, true)
	var ray := Color("#FFB61E") if lit else Color(1.0, 0.72, 0.12, 0.75)
	for i in 5:
		var a := deg_to_rad(-165.0 + 37.5 * i)
		var dir := Vector2(cos(a), sin(a))
		ci.draw_line(g + dir * gr * 1.22, g + dir * gr * (1.62 if lit else 1.5), ray, maxf(2.0, r * 0.12), true)
	ci.draw_circle(g + Vector2(0, r * 0.1), gr, glass.darkened(0.22), true, -1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.46, r * 0.36), c + Vector2(r * 0.46, r * 0.36),
		c + Vector2(r * 0.31, r * 0.74), c + Vector2(-r * 0.31, r * 0.74)]), glass.darkened(0.1))
	ci.draw_circle(g, gr, glass, true, -1.0, true)
	# 필라멘트: 받침에서 올라온 두 줄 사이에 꼬불꼬불한 선
	var wire := Color("#8A93A3")
	var fw := maxf(1.5, r * 0.07)
	var t0 := g + Vector2(-r * 0.3, r * 0.06)
	var t1 := g + Vector2(r * 0.3, r * 0.06)
	ci.draw_line(Vector2(c.x - r * 0.17, c.y + r * 0.66), t0, wire, fw, true)
	ci.draw_line(Vector2(c.x + r * 0.17, c.y + r * 0.66), t1, wire, fw, true)
	if lit:
		ci.draw_circle((t0 + t1) / 2.0, r * 0.42, Color(1.0, 0.98, 0.85, 0.55), true, -1.0, true)
	var coil := PackedVector2Array()
	for k in 9:
		coil.append(t0.lerp(t1, k / 8.0) + Vector2(0, -r * 0.13 if k % 2 == 1 else 0.0))
	ci.draw_polyline(coil, Color("#FF8A00") if lit else Color("#B08A55"), fw * 1.1, true)
	ci.draw_circle(g + Vector2(-gr * 0.42, -gr * 0.45), gr * 0.2, Color(1, 1, 1, 0.7), true, -1.0, true)
	# 나사 받침
	var top := c.y + r * 0.64
	var bw := r * 0.64
	UIKit.draw_rbox(ci, Rect2(Vector2(c.x - bw / 2.0, top + r * 0.04), Vector2(bw, r * 0.42)), Color("#7D8696"), r * 0.12)
	UIKit.draw_rbox(ci, Rect2(Vector2(c.x - bw / 2.0, top), Vector2(bw, r * 0.4)), Color("#B3BAC6"), r * 0.12)
	for k in 2:
		var y := top + r * (0.14 + 0.12 * k)
		ci.draw_line(Vector2(c.x - bw * 0.42, y), Vector2(c.x + bw * 0.42, y), Color("#7D8696"), maxf(1.5, r * 0.06), true)
	ci.draw_circle(Vector2(c.x, top + r * 0.44), r * 0.11, Color("#5E6672"), true, -1.0, true)


## 안경 쓴 아는 척 캐릭터: 둥근 몸에 동그란 안경, 한쪽만 올라간 입꼬리, 검지로 안경을 밀어 올리는 손 (사용자 스케치의 밈 자세).
## push 이면 안경을 쓱 치켜올려 렌즈가 번쩍임 (눈이 가려짐)
static func _draw_nerd(ci: CanvasItem, c: Vector2, r: float, color: Color, blink: bool, push: bool) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.14), r, color.darkened(0.3), true, -1.0, true)
	ci.draw_circle(c, r, color, true, -1.0, true)
	ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.5), r * 0.18, Color(1, 1, 1, 0.5), true, -1.0, true)
	var blush := Color(1.0, 0.55, 0.6, 0.35)
	ci.draw_circle(c + Vector2(-r * 0.6, r * 0.32), r * 0.13, blush, true, -1.0, true)
	ci.draw_circle(c + Vector2(r * 0.6, r * 0.32), r * 0.13, blush, true, -1.0, true)
	var ink := EYE_INK if color.get_luminance() > 0.25 else Color("#F4F1F8")
	var lw := maxf(2.0, r * 0.1)
	var lift := -r * 0.08 if push else 0.0
	var lr := r * 0.28
	var lens: Array[Vector2] = [c + Vector2(-r * 0.34, -r * 0.06 + lift), c + Vector2(r * 0.34, -r * 0.06 + lift)]
	var frame := Color("#2B2B3A")
	var fw := maxf(2.0, r * 0.09)
	for e in lens:
		if push:
			ci.draw_circle(e, lr, Color(1, 1, 1, 0.97), true, -1.0, true)
			ci.draw_line(e + Vector2(-lr * 0.6, lr * 0.2), e + Vector2(-lr * 0.1, -lr * 0.6), Color("#9FD3FF"), fw, true)
			ci.draw_line(e + Vector2(-lr * 0.15, lr * 0.5), e + Vector2(lr * 0.35, -lr * 0.15), Color("#9FD3FF"), fw * 0.7, true)
		else:
			ci.draw_circle(e, lr, Color(0.86, 0.94, 1.0, 0.45), true, -1.0, true)
			if blink:
				ci.draw_line(e - Vector2(r * 0.13, 0), e + Vector2(r * 0.13, 0), EYE_INK, lw, true)
			else:
				ci.draw_circle(e + Vector2(0, r * 0.02), r * 0.17, Color.WHITE, true, -1.0, true)
				ci.draw_circle(e + Vector2(r * 0.02, r * 0.05), r * 0.09, EYE_INK, true, -1.0, true)
				ci.draw_circle(e + Vector2(-r * 0.01, r * 0.02), r * 0.03, Color.WHITE, true, -1.0, true)
		ci.draw_arc(e, lr, 0, TAU, 28, frame, fw, true)
	# 코받침 · 안경다리
	var mid := (lens[0] + lens[1]) / 2.0
	ci.draw_arc(mid + Vector2(0, r * 0.04), r * 0.08, PI * 1.15, PI * 1.85, 8, frame, fw, true)
	ci.draw_line(lens[0] - Vector2(lr, 0), lens[0] - Vector2(lr + r * 0.2, -r * 0.05), frame, fw, true)
	ci.draw_line(lens[1] + Vector2(lr, 0), lens[1] + Vector2(lr + r * 0.2, r * 0.05), frame, fw, true)
	# 입: 한쪽 입꼬리만 올라간 으쓱한 입
	var m := c + Vector2(-r * 0.1, r * 0.33)
	ci.draw_arc(m, r * 0.12, PI * 0.1, PI * 0.8, 10, ink, lw * 0.9, true)
	ci.draw_line(m + Vector2(r * 0.11, r * 0.04), m + Vector2(r * 0.2, -r * 0.05), ink, lw * 0.9, true)
	if true:
		# 손: 오른쪽 아래에서 검지를 뻗어 코받침을 밀어 올림 (늘 보임)
		var fist := c + Vector2(r * 0.3, r * 0.4)
		var tip := mid + Vector2(r * 0.02, r * 0.05)
		var skin := color.lightened(0.28)
		var edge := color.darkened(0.4)
		var fwid := r * 0.15
		ci.draw_line(fist + Vector2(-r * 0.06, -r * 0.08), tip, edge, fwid + fw * 1.2, true)
		ci.draw_circle(fist, r * 0.21 + fw * 0.6, edge, true, -1.0, true)
		ci.draw_line(fist + Vector2(-r * 0.06, -r * 0.08), tip, skin, fwid, true)
		ci.draw_circle(fist, r * 0.21, skin, true, -1.0, true)
		ci.draw_arc(fist + Vector2(r * 0.02, r * 0.02), r * 0.11, PI * 0.9, PI * 1.6, 8, edge, fw * 0.6, true)   # 말아 쥔 손가락 주름
	if push:
		# 번쩍 별
		var st := lens[1] + Vector2(lr * 1.05, -lr * 1.05)
		var sl := r * 0.13
		ci.draw_line(st - Vector2(sl, 0), st + Vector2(sl, 0), Color.WHITE, fw * 0.8, true)
		ci.draw_line(st - Vector2(0, sl), st + Vector2(0, sl), Color.WHITE, fw * 0.8, true)


## 두뇌 (표정 없음): 옆에서 본 뇌. 대뇌(둥근 덩어리 여러 개) 전체에 꼬불꼬불한 주름, 뒤 아래에 줄무늬 소뇌, 그 앞에 뇌줄기.
## 앞(이마)은 왼쪽. stretch 로 가로로 늘림
const BRAIN_SIDE := [   # 대뇌 [가운데, 반지름] (r 단위)
	[Vector2(-0.75, -0.1), 0.68], [Vector2(-0.22, -0.38), 0.7], [Vector2(0.45, -0.32), 0.68],
	[Vector2(0.9, 0.02), 0.55], [Vector2(0.0, 0.12), 0.75], [Vector2(-0.5, 0.3), 0.5], [Vector2(0.25, 0.32), 0.55],
]
const BRAIN_GYRI := [   # 주름 [시작, 끝, 물결 크기, 물결 수]
	[Vector2(-0.85, 0.3), Vector2(0.5, 0.02), 0.05, 2.0],     # 옆쪽 큰 고랑 (관자엽 위)
	[Vector2(0.06, -0.92), Vector2(-0.12, -0.12), 0.07, 3.0],  # 가운데 고랑
	[Vector2(-1.15, -0.25), Vector2(-0.55, -0.6), 0.07, 3.0],
	[Vector2(-1.05, 0.08), Vector2(-0.4, -0.18), 0.06, 3.0],
	[Vector2(-0.65, -0.78), Vector2(-0.25, -0.6), 0.05, 2.0],
	[Vector2(0.35, -0.9), Vector2(0.95, -0.42), 0.07, 3.0],
	[Vector2(0.25, -0.45), Vector2(1.15, -0.1), 0.07, 4.0],
	[Vector2(-0.55, 0.55), Vector2(0.45, 0.45), 0.06, 3.0],
	[Vector2(0.75, 0.2), Vector2(1.25, 0.05), 0.05, 2.0],
]


static func _draw_brain(ci: CanvasItem, c: Vector2, r: float, color: Color, stretch: float) -> void:
	ci.draw_set_transform(c, 0.0, Vector2(stretch, 1.0))
	var dark := color.darkened(0.3)
	var line := color.darkened(0.32)
	var lw := maxf(1.6, r * 0.075)
	# 뇌줄기 · 소뇌 (대뇌 뒤에 깔림)
	ci.draw_line(Vector2(0.4, 0.55) * r, Vector2(0.5, 0.98) * r, color.darkened(0.22), r * 0.26, true)
	ci.draw_circle(Vector2(0.8, 0.64) * r, r * 0.32, dark, true, -1.0, true)
	ci.draw_circle(Vector2(0.8, 0.58) * r, r * 0.32, color.darkened(0.08), true, -1.0, true)
	for k in 3:
		ci.draw_arc(Vector2(0.8, 0.3 + 0.1 * k) * r, r * (0.3 - 0.03 * k), PI * 0.2, PI * 0.8, 10, line, lw * 0.8, true)
	# 대뇌: 아래 진한 테두리로 입체감
	for lobe in BRAIN_SIDE:
		ci.draw_circle((lobe[0] as Vector2) * r + Vector2(0, r * 0.12), float(lobe[1]) * r, dark, true, -1.0, true)
	for lobe in BRAIN_SIDE:
		ci.draw_circle((lobe[0] as Vector2) * r, float(lobe[1]) * r, color, true, -1.0, true)
	# 주름
	for gy in BRAIN_GYRI:
		var a0: Vector2 = gy[0]
		var a1: Vector2 = gy[1]
		var perp := Vector2(-(a1 - a0).y, (a1 - a0).x).normalized()
		var pts := PackedVector2Array()
		for k in 17:
			var t := k / 16.0
			pts.append((a0.lerp(a1, t) + perp * float(gy[2]) * sin(t * float(gy[3]) * PI)) * r)
		ci.draw_polyline(pts, line, lw, true)
	ci.draw_circle(Vector2(-0.55, -0.72) * r, r * 0.09, Color(1, 1, 1, 0.55), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
