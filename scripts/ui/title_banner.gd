class_name TitleBanner
extends Control
## 메인 메뉴 머리 그림 (사용자 스케치 + 참고 뇌 그림, 2026-12-05)
## 뇌는 Google Noto Emoji 의 뇌 SVG (Apache 2.0, assets/CREDITS.md). 선글라스는 여기서 그 위에 그림
## 화면 위를 꽉 채운 진한 보라 판에 물감이 튀고 숫자가 떠다님.
## 가운데 선글라스 낀 뇌, 왼쪽 위 기울어진 전구, 오른쪽 느낌표, 아래 입체 제목.
## 판 아래 가장자리는 물감처럼 흘러내림.
## 그림은 크기가 바뀔 때만 다시 그리고, 매 프레임엔 자리 · 각도 · 투명도만 바꿈 (폰 발열 방지)

const HEIGHT := 350.0                      # 안전 영역 아래 그림 높이 (main_menu 가 이만큼 비워 둠)
const BRAIN_TEX := preload("res://assets/noto_emoji_brain_u1f9e0.svg")   # 5배로 불러와 640×640
const BRAIN_CENTER := Vector2(320, 268)    # 그 그림 속 대뇌 한가운데 (선글라스 자리)
const BRAIN_W := 597.0                     # 그 그림에서 뇌가 차지한 폭
## 제목 글자: Bagel Fat One (OFL) 글자 모양을 SVG 로 뽑아 테두리 · 분홍 입체 · 두 단 앞면까지 그려 둔 그림
## (tools/make_title_svg.py 로 만듦, assets/CREDITS.md). 글자마다 기울고 통통 튐
const TITLE_TEX := preload("res://assets/title_logo.svg")
const TITLE_SIZE := Vector2(1015, 237)               # SVG 크기
const TITLE_FACE := Rect2(20.3, 20.3, 974.1, 163.7)  # 그 안에서 글자 앞면이 차지한 상자
const TITLE_BOTTOM := 230.9                          # 그림자까지 포함한 아래 끝
const BG_TOP := Color("#2E0B45")
const BG_BOTTOM := Color("#1B0630")
const INK := Color("#160420")
const PINK := Color("#FF2D7A")
const ORANGE := Color("#FF8A1E")
const YELLOW := Color("#FFC93C")
const BLUE := Color("#3B6BFF")
const CYAN := Color("#19C3E6")
const VIOLET := Color("#9B4DFF")

## 물감 덩어리 [뇌 가운데 기준 자리(u 단위), 반지름(u), 색]
const SPLASHES := [
	[Vector2(-0.36, -0.08), 0.13, PINK],
	[Vector2(0.34, -0.16), 0.12, CYAN],
	[Vector2(0.42, 0.05), 0.09, VIOLET],
	[Vector2(-0.3, 0.12), 0.1, ORANGE],
	[Vector2(-0.16, -0.22), 0.08, BLUE],
	[Vector2(0.18, 0.15), 0.07, PINK],
	[Vector2(-0.12, 0.17), 0.05, YELLOW],
	[Vector2(-0.56, -0.02), 0.06, CYAN],
	[Vector2(0.56, -0.2), 0.06, ORANGE],
]
## 떠다니는 숫자 · 기호 [글자, 자리(u), 크기(u), 색, 동그라미 안에?]
const FLOATERS := [
	["6", Vector2(-0.56, -0.17), 0.04, YELLOW, true],
	["1", Vector2(-0.21, -0.165), 0.032, CYAN, true],
	["2", Vector2(0.21, -0.165), 0.032, VIOLET, true],
	["3", Vector2(0.51, -0.16), 0.04, PINK, true],
	["4", Vector2(-0.56, 0.03), 0.065, ORANGE, false],
	["0", Vector2(0.53, 0.05), 0.06, YELLOW, false],
]

var top_pad := 0.0   # 화면 위 안전 영역(노치) 높이: 그림은 그 아래부터

var _t: float = 0.0
var _key: Array = []
var _u: float = 1.0
var _brain: Node2D
var _brain_pos := Vector2.ZERO
var _bulb: Node2D
var _bulb_rot: float = 0.0
var _glow: Node2D
var _bang: Node2D
var _bang_rot: float = 0.0
var _floaters: Array = []   # [노드, 기준 자리, 위상, 빠르기]
var _sparks: Array = []     # [노드, 위상, 빠르기]
static var _shader: Shader
static var _glint: Shader


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	var key := [size, top_pad]
	if key != _key:
		_key = key
		_build()
	if _brain == null:
		return
	var u := _u
	_brain.position = _brain_pos + Vector2(0, sin(_t * 2.2) * u * 0.006)
	_brain.rotation = sin(_t * 1.1) * 0.025
	_bulb.rotation = _bulb_rot + sin(_t * 1.7) * 0.06
	_glow.modulate.a = 0.72 + 0.28 * sin(_t * 3.1)
	# 느낌표: 2.4초마다 쭉 늘었다 돌아옴
	var b := fmod(_t + 1.0, 2.4)
	var pop := sin(b / 0.45 * PI) if b < 0.45 else 0.0
	_bang.scale = Vector2(1.0 - pop * 0.07, 1.0 + pop * 0.16)
	_bang.rotation = _bang_rot + sin(_t * 2.0) * 0.05
	for f in _floaters:
		var n: Node2D = f[0]
		var ph: float = f[2]
		var sp: float = f[3]
		n.position = (f[1] as Vector2) + Vector2(sin(_t * sp * 0.7 + ph) * u * 0.008, sin(_t * sp + ph) * u * 0.014)
		n.rotation = sin(_t * sp * 0.6 + ph) * 0.12
	for s in _sparks:
		var k := absf(sin(_t * float(s[2]) + float(s[1])))
		(s[0] as Node2D).scale = Vector2.ONE * (0.35 + 0.65 * k)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_floaters.clear()
	_sparks.clear()
	_brain = null
	var w := size.x
	var h := size.y
	if w < 50.0 or h < 50.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	var base := h - 28.0   # 흘러내리기 전 바닥선

	# ── 크기: 제목 폭 u 를 기준으로 모두 맞춤 (스케치 비율) ──
	var u := minf(w * 0.84, 660.0)
	u = minf(u, (h - top_pad - 60.0) / 0.5)
	_u = u
	var tf := TITLE_TEX.get_width() / TITLE_SIZE.x   # 불러온 배율이 달라도 맞게
	var tk := u / (TITLE_FACE.size.x * tf)
	var left := (w - u) / 2.0
	var title_pos := Vector2(left - TITLE_FACE.position.x * tf * tk, base + 4.0 - TITLE_BOTTOM * tf * tk)
	var top := title_pos.y + TITLE_FACE.position.y * tf * tk   # 글자 윗선
	var center := Vector2(left + 0.517 * u, top - 0.14 * u)   # 대뇌 한가운데 (대뇌 아래가 제목 윗선에 살짝 걸침)

	# ── 판: 위는 화면 끝까지, 아래는 물감처럼 흘러내림 ──
	var card := Node2D.new()
	add_child(card)
	var edge := _drip_edge(w, base, rng)
	card.draw.connect(_draw_card.bind(card, edge, h))

	# ── 물감 튀김 (한 장에 모두) ──
	var paint := Node2D.new()
	card.add_child(paint)
	var splash_data: Array = []
	for sp in SPLASHES:
		splash_data.append([center + (sp[0] as Vector2) * u, float(sp[1]) * u, sp[2], rng.randi()])
	paint.draw.connect(_draw_splashes.bind(paint, splash_data, center, u, base - 12.0))

	# ── 떠다니는 숫자 · 기호, 반짝이 ──
	for fl in FLOATERS:
		var n := Node2D.new()
		n.draw.connect(_draw_floater.bind(n, String(fl[0]), float(fl[2]) * u, fl[3], bool(fl[4])))
		card.add_child(n)
		var p: Vector2 = center + (fl[1] as Vector2) * u
		n.position = p
		_floaters.append([n, p, rng.randf() * TAU, rng.randf_range(1.0, 1.8)])
	for i in 7:
		var n := Node2D.new()
		var r := u * rng.randf_range(0.012, 0.022)
		n.draw.connect(_draw_spark.bind(n, r, Color(1, 1, 1, 0.9) if i % 2 == 0 else Color("#FFE9A0")))
		n.position = Vector2(rng.randf_range(0.04, 0.96) * w, rng.randf_range(top_pad + 0.02 * u, top - 0.02 * u))
		card.add_child(n)
		_sparks.append([n, rng.randf() * TAU, rng.randf_range(1.6, 3.0)])

	# ── 전구 (왼쪽 위, 위가 왼쪽으로 기움) ──
	_bulb = Node2D.new()
	_bulb.position = Vector2(left + 0.155 * u, top - 0.24 * u)
	_bulb_rot = -0.32
	card.add_child(_bulb)
	var gr := 0.058 * u
	_glow = Node2D.new()
	_glow.draw.connect(_draw_glow.bind(_glow, gr))
	_bulb.add_child(_glow)
	var bulb_art := Node2D.new()
	bulb_art.draw.connect(_draw_bulb.bind(bulb_art, gr))
	_bulb.add_child(bulb_art)

	# ── 느낌표 (오른쪽, 위가 오른쪽으로 기움). 아래 끝을 축으로 늘어남 ──
	var bh := 0.22 * u
	_bang = Node2D.new()
	_bang.position = Vector2(left + 0.875 * u, top - 0.03 * u)
	_bang_rot = 0.24
	card.add_child(_bang)
	var bang_art := Node2D.new()
	bang_art.position = Vector2(0, -bh * 0.5)
	bang_art.draw.connect(_draw_bang.bind(bang_art, bh))
	_bang.add_child(bang_art)

	# ── 뇌 + 선글라스 ──
	_brain = Node2D.new()
	_brain_pos = center
	_brain.position = center
	card.add_child(_brain)
	var spr := Sprite2D.new()
	spr.texture = BRAIN_TEX
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var f := BRAIN_TEX.get_width() / 640.0   # 불러온 배율이 달라도 맞게
	var k := 0.46 * u / (BRAIN_W * f)          # 뇌 폭 = 제목 폭의 46%
	spr.scale = Vector2(k, k)
	spr.position = -BRAIN_CENTER * f * k
	_brain.add_child(spr)
	_add_glasses(_brain, u * 0.85)   # 선글라스 치수는 뇌 폭 0.54u 기준으로 잡았음 (지금 뇌 폭 0.46u)

	# ── 제목: SVG 글자 그림 (앞면에만 4초마다 빛줄기가 지나감) ──
	var title := Sprite2D.new()
	title.texture = TITLE_TEX
	title.centered = false
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.scale = Vector2(tk, tk)
	title.position = title_pos
	var mat := ShaderMaterial.new()
	mat.shader = _face_shader()
	mat.set_shader_parameter("aspect", TITLE_SIZE.y / TITLE_SIZE.x)
	title.material = mat
	card.add_child(title)


# ── 판 ──────────────────────────────────────────────
## 아래 가장자리: 살짝 물결치는 바닥선에 둥근 끝이 달린 물감 줄기가 몇 개 흘러내림
func _drip_edge(w: float, base: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var drips: Array = []
	var x := rng.randf_range(20.0, 60.0)
	while x < w - 20.0:
		drips.append([x, rng.randf_range(9.0, 17.0), rng.randf_range(10.0, 26.0)])
		x += rng.randf_range(70.0, 150.0)
	var pts := PackedVector2Array()
	var step := 3.0
	var n := int(w / step) + 1
	for i in n + 1:
		var px := minf(i * step, w)
		var y := base + sin(px * 0.021) * 3.0
		var d := 0.0
		for dr in drips:
			var t: float = (px - float(dr[0])) / float(dr[1])
			if absf(t) < 1.6:
				# 목은 가늘고 끝은 둥근 물방울
				var tip := float(dr[2]) * sqrt(maxf(0.0, 1.0 - t * t)) if absf(t) < 1.0 else 0.0
				var neck := float(dr[2]) * 0.35 * exp(-t * t * 1.5)
				d = maxf(d, maxf(tip, neck))
		pts.append(Vector2(px, y + d))
	return pts


func _draw_card(n: Node2D, edge: PackedVector2Array, h: float) -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(edge[edge.size() - 1].x, 0)])
	for i in range(edge.size() - 1, -1, -1):
		pts.append(edge[i])
	var cols := PackedColorArray()
	for p in pts:
		cols.append(BG_TOP.lerp(BG_BOTTOM, clampf(p.y / h, 0.0, 1.0)))
	n.draw_polygon(pts, cols)
	n.draw_polyline(edge, BG_BOTTOM, 2.0, true)


# ── 물감 ────────────────────────────────────────────
## floor_y: 이보다 아래로는 줄기 · 방울을 내지 않음 (판 밖 크림색 바탕에 묻지 않게)
func _draw_splashes(n: Node2D, data: Array, center: Vector2, u: float, floor_y: float) -> void:
	# 뇌 뒤 은은한 빛 (판 바닥선을 넘지 않는 크기)
	var gmax := minf(0.36 * u, floor_y - center.y)
	for i in 6:
		n.draw_circle(center, gmax * (1.0 - i * 0.14), Color(VIOLET, 0.05), true, -1.0, true)
	for sp in data:
		var c: Vector2 = sp[0]
		var r: float = sp[1]
		var col: Color = sp[2]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(sp[3])
		var out := (c - center).normalized() if c.distance_to(center) > 1.0 else Vector2.RIGHT
		# 바깥쪽으로 뻗는 줄기와 방울
		for j in rng.randi_range(2, 4):
			var dir := out.rotated(rng.randf_range(-1.1, 1.1))
			var length := r * rng.randf_range(0.7, 1.5)
			if c.y + dir.y * (r * 0.7 + length) > floor_y:
				dir.y = -absf(dir.y)
			var from := c + dir * r * 0.7
			_tendril(n, from, dir, length, r * rng.randf_range(0.18, 0.3), rng.randf_range(-1.0, 1.0), col)
		for j in rng.randi_range(3, 6):
			var dir := out.rotated(rng.randf_range(-1.6, 1.6))
			var p := c + dir * r * rng.randf_range(1.3, 2.3)
			if p.y < floor_y:
				n.draw_circle(p, r * rng.randf_range(0.05, 0.13), col, true, -1.0, true)
		_fill(n, _blob(c, r, rng), col)
		# 위쪽 밝은 물기
		_fill(n, _blob(c + Vector2(-r * 0.22, -r * 0.25), r * 0.45, rng), col.lightened(0.22))


static func _blob(c: Vector2, r: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var a1 := rng.randf() * TAU
	var a2 := rng.randf() * TAU
	var a3 := rng.randf() * TAU
	var pts := PackedVector2Array()
	for i in 48:
		var t := i / 48.0 * TAU
		var k := 1.0 + 0.16 * sin(3.0 * t + a1) + 0.09 * sin(5.0 * t + a2) + 0.05 * sin(9.0 * t + a3)
		pts.append(c + Vector2(cos(t), sin(t)) * r * k)
	return pts


## 끝이 가늘어지며 휘는 물감 줄기 + 끝 방울
static func _tendril(ci: CanvasItem, from: Vector2, dir: Vector2, length: float, width: float, bend: float, col: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var end := from
	for i in 13:
		var t := i / 12.0
		var p := from + dir * length * t + perp * bend * sin(t * PI) * length * 0.18
		var hw := width * (1.0 - 0.72 * t) * 0.5
		left.append(p + perp * hw)
		right.append(p - perp * hw)
		end = p
	right.reverse()
	_fill(ci, left + right, col)
	ci.draw_circle(end + dir * width * 0.2, width * 0.42, col, true, -1.0, true)


static func _fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col)
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, col, 1.5, true)


# ── 숫자 · 반짝이 ───────────────────────────────────
func _draw_floater(n: Node2D, ch: String, r: float, col: Color, ring: bool) -> void:
	var f := UIKit.font(900)
	var fs := int(r * (1.25 if ring else 1.6))
	var sz := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(-sz.x / 2.0, fs * 0.36)
	if ring:
		n.draw_circle(Vector2.ZERO, r, col, true, -1.0, true)
		n.draw_circle(Vector2.ZERO, r * 0.78, col.darkened(0.55), true, -1.0, true)
		n.draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.25))
	else:
		n.draw_string_outline(f, pos + Vector2(0, fs * 0.06), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, int(fs * 0.16)), INK)
		n.draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func _draw_spark(n: Node2D, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0
		pts.append(Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.28))
	_fill(n, pts, col)


# ── 전구 ────────────────────────────────────────────
static func _draw_glow(n: Node2D, gr: float) -> void:
	for i in 7:
		n.draw_circle(Vector2.ZERO, gr * (2.5 - i * 0.2), Color(1.0, 0.85, 0.3, 0.07), true, -1.0, true)
	# 빛줄기
	for i in 7:
		var a := -PI / 2.0 + (i - 3) * 0.42
		var d := Vector2(cos(a), sin(a))
		n.draw_line(d * gr * 1.4, d * gr * (1.85 if i % 2 == 0 else 1.7), Color("#FFE45C"), gr * 0.16, true)
		n.draw_circle(d * gr * 1.4, gr * 0.08, Color("#FFE45C"), true, -1.0, true)
		n.draw_circle(d * gr * (1.85 if i % 2 == 0 else 1.7), gr * 0.08, Color("#FFE45C"), true, -1.0, true)


static func _draw_bulb(n: Node2D, gr: float) -> void:
	var glass := Color("#FFD43B")
	# 유리알 + 좁아지는 목
	var neck := PackedVector2Array([
		Vector2(-gr * 0.62, gr * 0.5), Vector2(-gr * 0.4, gr * 1.02),
		Vector2(gr * 0.4, gr * 1.02), Vector2(gr * 0.62, gr * 0.5)])
	_fill(n, neck, glass.darkened(0.08))
	n.draw_circle(Vector2.ZERO, gr, glass.darkened(0.08), true, -1.0, true)
	n.draw_circle(Vector2(-gr * 0.06, -gr * 0.06), gr * 0.92, glass, true, -1.0, true)
	n.draw_circle(Vector2(-gr * 0.2, -gr * 0.18), gr * 0.6, Color("#FFF0A0"), true, -1.0, true)
	# 필라멘트: 받침에서 올라온 두 줄 사이에 불꽃처럼 꼬불꼬불
	var wire := Color("#B07A30")
	var fw := maxf(1.5, gr * 0.07)
	var t0 := Vector2(-gr * 0.3, gr * 0.05)
	var t1 := Vector2(gr * 0.3, gr * 0.05)
	n.draw_line(Vector2(-gr * 0.16, gr * 0.98), t0, wire, fw, true)
	n.draw_line(Vector2(gr * 0.16, gr * 0.98), t1, wire, fw, true)
	var coil := PackedVector2Array()
	for k in 7:
		coil.append(t0.lerp(t1, k / 6.0) + Vector2(0, -gr * (0.32 if k % 2 == 1 else 0.0)))
	n.draw_polyline(coil, Color("#FFFBE6"), fw * 3.2, true)
	n.draw_polyline(coil, Color("#FF7A00"), fw * 1.3, true)
	# 반짝 하이라이트
	n.draw_circle(Vector2(-gr * 0.5, -gr * 0.45), gr * 0.17, Color(1, 1, 1, 0.85), true, -1.0, true)
	n.draw_circle(Vector2(-gr * 0.28, -gr * 0.68), gr * 0.07, Color(1, 1, 1, 0.85), true, -1.0, true)
	# 나사 받침 (줄무늬)
	for k in 3:
		var y := gr * (1.02 + k * 0.2)
		var wdt := gr * (0.86 - k * 0.06)
		UIKit.draw_rbox(n, Rect2(-wdt / 2.0, y, wdt, gr * 0.2), Color("#C9CFE6") if k % 2 == 0 else Color("#8E97BB"), gr * 0.08)
	n.draw_circle(Vector2(0, gr * 1.66), gr * 0.16, Color("#3A3550"), true, -1.0, true)


# ── 느낌표 ──────────────────────────────────────────
static func _draw_bang(n: Node2D, bh: float) -> void:
	var bar := _round_poly([
		Vector2(-bh * 0.16, -bh * 0.5), Vector2(bh * 0.16, -bh * 0.5),
		Vector2(bh * 0.08, bh * 0.2), Vector2(-bh * 0.08, bh * 0.2)], bh * 0.07)
	var dot_c := Vector2(0, bh * 0.4)
	var dot_r := bh * 0.095
	var off := Vector2(bh * 0.05, bh * 0.05)
	# 진한 테두리 → 분홍 입체 → 노란 앞면
	var ol := maxf(3.0, bh * 0.05)
	for o in [off, Vector2.ZERO]:
		n.draw_polyline(_closed(_offset(bar, o)), INK, ol * 2.0, true)
		n.draw_circle(dot_c + o, dot_r + ol, INK, true, -1.0, true)
	for i in 5:
		var o := off * (i + 1) / 5.0
		_fill(n, _offset(bar, o), PINK.darkened(0.15))
		n.draw_circle(dot_c + o, dot_r, PINK.darkened(0.15), true, -1.0, true)
	_fill(n, bar, YELLOW)
	n.draw_circle(dot_c, dot_r, YELLOW, true, -1.0, true)
	# 하이라이트
	n.draw_line(Vector2(-bh * 0.07, -bh * 0.4), Vector2(-bh * 0.035, bh * 0.02), Color(1, 1, 1, 0.75), bh * 0.035, true)
	n.draw_circle(dot_c + Vector2(-dot_r * 0.35, -dot_r * 0.35), dot_r * 0.28, Color(1, 1, 1, 0.75), true, -1.0, true)


static func _offset(pts: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + o)
	return out


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


## 볼록한 꼭짓점들을 둥글게 깎은 다각형
static func _round_poly(corners: Array, rc: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := corners.size()
	for i in n:
		var p: Vector2 = corners[i]
		var a: Vector2 = corners[(i - 1 + n) % n]
		var b: Vector2 = corners[(i + 1) % n]
		var r := minf(rc, minf(p.distance_to(a), p.distance_to(b)) * 0.45)
		var p0 := p + (a - p).normalized() * r
		var p1 := p + (b - p).normalized() * r
		for k in 7:
			var t := k / 6.0
			out.append(p0.lerp(p, t).lerp(p.lerp(p1, t), t))
	return out


# ── 선글라스 ────────────────────────────────────────
func _add_glasses(holder: Node2D, u: float) -> void:
	var frame := Color("#0E0414")
	var lens_w := 0.135 * u
	var lens_h := 0.075 * u
	var gy := -0.012 * u
	var glasses := Node2D.new()
	holder.add_child(glasses)
	var shape := _round_poly([
		Vector2(-lens_w / 2.0, -lens_h / 2.0), Vector2(lens_w / 2.0, -lens_h / 2.0),
		Vector2(lens_w * 0.38, lens_h / 2.0), Vector2(-lens_w * 0.34, lens_h / 2.0)], lens_h * 0.3)
	glasses.draw.connect(func() -> void:
		var t := maxf(2.0, u * 0.014)
		# 다리: 테 양끝에서 뇌 가장자리까지
		glasses.draw_line(Vector2(-0.19 * u, gy - lens_h * 0.36), Vector2(-0.255 * u, gy - lens_h * 0.6), frame, t * 1.2, true)
		glasses.draw_line(Vector2(0.19 * u, gy - lens_h * 0.36), Vector2(0.255 * u, gy - lens_h * 0.6), frame, t * 1.2, true)
		# 윗테 (두 렌즈를 잇는 굵은 막대)
		UIKit.draw_rbox(glasses, Rect2(-0.2 * u, gy - lens_h * 0.62, 0.4 * u, t * 2.0), frame, t)
		# 코받침 다리
		glasses.draw_line(Vector2(-lens_w * 0.3, gy - lens_h * 0.2), Vector2(lens_w * 0.3, gy - lens_h * 0.2), frame, t * 1.3, true))
	for side in [-1.0, 1.0]:
		var lens := Node2D.new()
		lens.position = Vector2(side * 0.112 * u, gy)
		lens.draw.connect(_draw_lens.bind(lens, shape))
		# 3.4초마다 빛줄기가 렌즈를 비스듬히 지나감 (유리 모양 안에서만 그려지게 셰이더로)
		var mat := ShaderMaterial.new()
		mat.shader = _glint_shader()
		mat.set_shader_parameter("w", lens_w * 0.5)
		mat.set_shader_parameter("delay", 0.0 if side < 0.0 else 0.12)
		lens.material = mat
		holder.add_child(lens)
		var rim := Node2D.new()   # 테는 셰이더 없이 유리 위에
		rim.draw.connect(func() -> void: rim.draw_polyline(_closed(shape), frame, maxf(2.0, u * 0.012) * 2.0, true))
		lens.add_child(rim)


static func _draw_lens(n: Node2D, shape: PackedVector2Array) -> void:
	# 렌즈: 위는 거의 검정, 아래로 갈수록 보라 → 분홍 빛이 비침
	var cols := PackedColorArray()
	var ys := 1.0
	for p in shape:
		ys = maxf(ys, absf(p.y))
	for p in shape:
		var k := clampf((p.y / ys + 1.0) / 2.0, 0.0, 1.0)
		cols.append(Color("#1A0A2E").lerp(Color("#5B1E7A"), k))
	n.draw_polygon(shape, cols)
	# 가만히 있는 반사광 두 줄
	var h := ys
	n.draw_line(Vector2(-h * 0.9, -h * 0.25), Vector2(-h * 0.45, -h * 0.7), Color(1, 1, 1, 0.55), h * 0.2, true)
	n.draw_line(Vector2(-h * 0.35, -h * 0.1), Vector2(-h * 0.15, -h * 0.35), Color(1, 1, 1, 0.4), h * 0.12, true)


# ── 제목 ────────────────────────────────────────────
## SVG 제목 그림 위에 4초마다 비스듬한 빛줄기가 왼쪽에서 오른쪽으로 지나감.
## 밝은 앞면(크림 · 노랑)에만 비치고, 잉크 테두리 · 분홍 입체에는 안 비침
static func _face_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type canvas_item;
uniform float aspect;   // 그림 높이 / 폭
void fragment() {
	float face = smoothstep(0.6, 0.78, COLOR.g);
	float cyc = mod(TIME, 4.0) / 1.2;
	float pos = mix(-0.12, 1.12, cyc);
	float d = abs(UV.x - UV.y * aspect * 0.5 - pos);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), smoothstep(0.045, 0.012, d) * step(cyc, 1.0) * 0.9 * face);
}
"""
	return _shader


static func _glint_shader() -> Shader:
	if _glint == null:
		_glint = Shader.new()
		_glint.code = """
shader_type canvas_item;
uniform float w;
uniform float delay;
varying vec2 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float cyc = (mod(TIME - delay, 3.4)) / 0.55;
	float pos = mix(-w * 1.7, w * 1.7, cyc);
	float d = abs(lp.x + lp.y * 0.55 - pos);
	float band = smoothstep(w * 0.2, w * 0.08, d) + 0.7 * smoothstep(w * 0.07, w * 0.02, abs(d - w * 0.34));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), clamp(band, 0.0, 1.0) * step(cyc, 1.0) * 0.85);
}
"""
	return _glint
