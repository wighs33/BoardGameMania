class_name GameIcon
extends Control
## 게임 목록 카드에 들어가는 그림 아이콘 (코드로 그림)
## 바탕은 한 번만 그리고, 움직이는 것은 따로 그려 둔 조각의 자리 · 각도만 옮겨요. 화면 밖 아이콘은 쉼

var kind: String = "house"
var accent: Color = Color("#FF8A65")
var _t: float = 0.0
var _key: Array = []
var _parts: Array[Node2D] = []     # 움직이는 조각
var _r := Rect2()                  # 안쪽 그림 자리
var _flip_side: bool = true
var _doodle_k: float = -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if not is_visible_in_tree() or not get_global_rect().intersects(get_viewport_rect()):
		return
	var key := [size, kind, accent]
	if key != _key:
		_key = key
		_build()
	_animate()


func _layout() -> Rect2:
	var s := minf(size.x, size.y)
	return Rect2((size - Vector2(s, s)) / 2.0, Vector2(s, s * 0.95))


func _draw() -> void:
	var rect := _layout()
	var s := rect.size.x
	UIKit.draw_rbox(self, Rect2(rect.position + Vector2(0, s * 0.05), rect.size), accent.darkened(0.25), s * 0.26)
	UIKit.draw_rbox(self, rect, accent, s * 0.26)
	var r := Rect2(rect.position + Vector2(s * 0.17, s * 0.15), Vector2(s * 0.66, s * 0.66))
	match kind:
		"house":
			_draw_wall(r)
		"omok":
			_draw_omok(r)
		"reversi":
			_draw_flip(r)
		"davinci":
			for i in [0, 1, 3]:
				_draw_code_tile(self, r, i, Vector2.ZERO)
		"rummy":
			_draw_rummy(r)
		"hero":
			_draw_hero_chess(r)
		"fruit":
			pass
		"draw":
			_draw_paper(r)
		"grow":
			_draw_arena(r)
		"planet":
			_draw_space_box(r)
		"bomb":
			_draw_bomb_tray(r)
		"rhythm":
			_draw_lanes(r)


# ── 움직이는 조각 ──────────────────────────────────────
func _part(at: Vector2, painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.position = at
	n.draw.connect(func() -> void: painter.call(n))
	add_child(n)
	_parts.append(n)
	return n


func _piece(at: Vector2, rad: float, color: Color, phase: float, happy: bool = false, square: bool = false, tri: bool = false) -> void:
	var p := PieceNode.new(color, phase, happy, square)
	p.tri = tri
	p.r = rad
	p.position = at
	add_child(p)
	_parts.append(p)


func _build() -> void:
	for n in _parts:
		n.queue_free()
	_parts.clear()
	_doodle_k = -1.0
	queue_redraw()
	var rect := _layout()
	var s := rect.size.x
	_r = Rect2(rect.position + Vector2(s * 0.17, s * 0.15), Vector2(s * 0.66, s * 0.66))
	var o := _r.position
	var c := _r.size.x
	match kind:
		"house":
			# 동그라미 · 네모 · 세모 말
			var k := c / 3.0
			_piece(o + Vector2(0.5, 0.5) * k, k * 0.34, UIKit.PLAYER_COLORS[0], 0.0, true)
			_piece(o + Vector2(2.5, 2.5) * k, k * 0.32, UIKit.PLAYER_COLORS[1], 1.0, false, true)
			_piece(o + Vector2(2.5, 0.5) * k, k * 0.34, UIKit.PLAYER_COLORS[2], 2.0, false, false, true)
		"reversi":
			var k := c / 4.0
			_part(o + Vector2(3.5, 1.5) * k, func(n: Node2D) -> void:
				n.draw_circle(Vector2.ZERO, k * 0.38, Color("#2B2B3A") if _flip_side else Color("#FFFFFF"), true, -1.0, true))
		"liar":
			_piece(o + Vector2(c * 0.16, c * 0.8), c * 0.15, UIKit.PLAYER_COLORS[1], 0.0, true)
			_piece(o + Vector2(c * 0.84, c * 0.8), c * 0.15, UIKit.PLAYER_COLORS[3], 2.0, true)
			_piece(o + Vector2(c * 0.5, c * 0.84), c * 0.2, Color("#3D3450"), 1.0)
			_part(o + Vector2(c * 0.5, c * 0.28), _draw_balloon)
		"davinci":
			_part(o, func(n: Node2D) -> void: _draw_code_tile(n, _r, 2, -o))
		"rummy":
			_part(o + Vector2(c * 0.8, c * 0.2), _draw_joker)
		"hero":
			# 판 위의 검은 영웅(창) 뒤, 흰 영웅(마법사 모자) 앞: 영웅키우기와 같은 얼굴 없는 사람 (조각 자리 = 발끝)
			for k in 2:
				var white := k == 1
				_part(o + (Vector2(0.3, 0.86) if white else Vector2(0.7, 0.56)) * c, func(n: Node2D) -> void:
					var body := Color("#FAFAFA") if white else Color("#161616")
					var line := Color("#161616") if white else Color.WHITE
					var h := c * 0.44
					n.draw_set_transform(Vector2(h * 0.12, 0), 0.0, Vector2(1.0, 0.3))
					n.draw_circle(Vector2.ZERO, h * 0.3, Color(0, 0, 0, 0.18), true, -1.0, true)
					n.draw_set_transform(Vector2.ZERO)
					if not white:
						_draw_lance(n, h, body, line)
					_draw_person(n, h, body, line, false)
					if white:
						_draw_wizard_hat(n, h, body, line))
		"fruit":
			var cw := c * 0.42
			for k: int in [3, 2]:
				_part(o + Vector2(c * (0.02 if k == 3 else 0.56), c * 0.02) + Vector2(cw, cw * 1.38) / 2.0, func(n: Node2D) -> void:
					FruitArt.draw_card(n, Rect2(-Vector2(cw, cw * 1.38) / 2.0, Vector2(cw, cw * 1.38)), FruitLogic.card(FruitLogic.Fruit.STRAWBERRY, k)))
			var bc := o + Vector2(c * 0.5, c * 0.8)
			_part(bc, func(n: Node2D) -> void: FruitArt.draw_bell_base(n, Vector2.ZERO, c * 0.24))
			_part(bc, func(n: Node2D) -> void: FruitArt.draw_bell_top(n, Vector2.ZERO, c * 0.24))
		"draw":
			var paper := Rect2(Vector2(0, c * 0.04), Vector2(c, c * 0.8))
			_part(o, func(n: Node2D) -> void:
				DrawDoodles.draw(n, DrawDoodles.strokes("사과"), paper.grow(-c * 0.1), minf(_doodle_k, 1.0), maxf(2.5, c * 0.045)))
			_part(o + Vector2(c * 0.86, c * 0.72), func(n: Node2D) -> void:
				n.draw_line(Vector2.ZERO, Vector2(c * 0.22, -c * 0.32), Color("#FFC93C"), c * 0.1, true)
				n.draw_line(Vector2.ZERO, Vector2(c * 0.05, -c * 0.07), Color("#3D3450"), c * 0.1, true))
		"grow":
			# 뒤의 검은 적 둘 → 앞의 흰 영웅 (조각 자리 = 발끝, 그래서 기울이면 발끝을 축으로 흔들림)
			for at: Vector2 in [Vector2(0.14, 0.6), Vector2(0.86, 0.64)]:
				_part(o + at * c, func(n: Node2D) -> void:
					_draw_person(n, c * 0.42, Color("#161616"), Color.WHITE, at.x > 0.5))
			_part(o + Vector2(0.5, 0.86) * c, func(n: Node2D) -> void:
				_draw_person(n, c * 0.52, Color("#FAFAFA"), Color("#161616"), false))
		"planet":
			# 우주 상자 위에서 좌우로 오가는 화성 (손에 든 행성)
			_part(o + Vector2(0.5, 0.08) * c, func(n: Node2D) -> void: MergeArt.draw_unit(n, 3, Vector2.ZERO, c * 0.1))
		"bomb":
			# 합이 10인 두 폭탄(3 · 7)을 두른 고르기 사각형 (깜빡임)
			var k := c / 3.0
			_part(o + Vector2(k, k * 0.5), func(n: Node2D) -> void:
				var box := Rect2(-k * 0.98, -k * 0.48, k * 1.96, k * 0.96)
				n.draw_rect(box, Color(1, 1, 1, 0.25))
				n.draw_rect(box, Color("#2E9E62"), false, maxf(2.0, c * 0.03), true))
		"rhythm":
			# 레인 3개에 번갈아 내려오는 노트 + 위에서 날아다니는 꿀벌
			var lw := c / 3.0
			for k in 3:
				var col: Color = RhythmArt.LANE_COLORS[[0, 2, 4][k]]
				_part(o + Vector2((k + 0.5) * lw, 0), func(n: Node2D) -> void:
					var w := lw * RhythmArt.NOTE_W
					var h := lw * RhythmArt.NOTE_H
					RhythmArt.draw_note(n, Rect2(-w / 2.0, -h / 2.0, w, h), col))
			_part(o + Vector2(c * 0.72, c * 0.02), func(n: Node2D) -> void: RhythmArt.draw_bee(n, Vector2.ZERO, c * 0.2))


func _animate() -> void:
	var o := _r.position
	var c := _r.size.x
	var bob := sin(_t * 3.0) * 0.5 + 0.5
	match kind:
		"house":
			(_parts[0] as PieceNode).pose(_t, bob * 0.3)
			(_parts[1] as PieceNode).pose(_t, 0.3 - bob * 0.3)
			(_parts[2] as PieceNode).pose(_t, bob * 0.18)
		"reversi":
			var flip := sin(_t * 2.0)
			_parts[0].scale.x = maxf(0.08, absf(flip))
			if (flip > 0.0) != _flip_side:
				_flip_side = flip > 0.0
				_parts[0].queue_redraw()
		"liar":
			(_parts[0] as PieceNode).pose(_t, bob * 0.2)
			(_parts[1] as PieceNode).pose(_t, (1.0 - bob) * 0.2)
			(_parts[2] as PieceNode).pose(_t)
			_parts[3].position.y = o.y + c * 0.28 - bob * c * 0.04
		"davinci":
			_parts[0].position.y = o.y - (sin(_t * 3.5) * 0.5 + 0.5) * c * 0.08
		"rummy":
			_parts[0].rotation = -0.25 + sin(_t * 2.5) * 0.06
		"hero":
			_parts[0].position.y = o.y + c * 0.56 - (1.0 - bob) * c * 0.03
			_parts[1].position.y = o.y + c * 0.86 - bob * c * 0.03
		"fruit":
			var wob := sin(_t * 2.5) * 0.06
			_parts[0].rotation = -0.18 + wob
			_parts[1].rotation = 0.16 - wob
			_parts[3].position.x = o.x + c * 0.5 + (sin(_t * 60.0) * c * 0.24 * 0.05 if fmod(_t, 2.2) < 0.4 else 0.0)
		"draw":
			var k := minf(snappedf(fmod(_t * 0.5, 1.6), 0.02), 1.0)
			if k != _doodle_k:
				_doodle_k = k
				_parts[0].queue_redraw()
		"planet":
			_parts[0].position.x = o.x + c * (0.5 + 0.3 * sin(_t * 1.6))
		"bomb":
			_parts[0].modulate.a = 0.55 + 0.45 * sin(_t * 4.0)
		"rhythm":
			# 노트는 레인 위에서 판정선까지 내려오고 다시 위로 (레인마다 1/3 박씩 어긋남)
			for k in 3:
				var f := fmod(_t * 0.9 + k * 0.37, 1.0)
				_parts[k].position.y = o.y + c * (0.1 + f * 0.6)
				_parts[k].modulate.a = minf(1.0, f * 6.0)
			_parts[3].position = o + Vector2(c * (0.6 + 0.12 * sin(_t * 1.3)), c * (0.02 + 0.03 * sin(_t * 7.0)))
		"grow":
			_parts[0].rotation = sin(_t * 3.0) * 0.07
			_parts[1].rotation = -sin(_t * 3.0 + 1.2) * 0.07
			_parts[2].position.y = o.y + c * 0.86 - bob * c * 0.04


func _draw_wall(r: Rect2) -> void:
	var n := 3
	var c := r.size.x / n
	var g := c * 0.16
	UIKit.draw_rbox(self, r.grow(g), Color("#F6D2A2"), c * 0.3)
	for y in n:
		for x in n:
			var col := Color("#D3E3FF")
			if x < 2 and y < 2:
				col = Color("#FFD3D3")
			UIKit.draw_rbox(self, Rect2(r.position + Vector2(x, y) * c + Vector2(g, g) * 0.5, Vector2(c - g, c - g)), col, c * 0.22)
	var wall := Color("#4A3F5C")
	UIKit.draw_rbox(self, Rect2(r.position.x + 2 * c - g * 0.5, r.position.y - g * 0.5, g, c * 2 + g), wall, g * 0.5)
	UIKit.draw_rbox(self, Rect2(r.position.x - g * 0.5, r.position.y + 2 * c - g * 0.5, c * 2 + g, g), wall, g * 0.5)


func _draw_omok(r: Rect2) -> void:
	UIKit.draw_rbox(self, r.grow(r.size.x * 0.06), Color("#F3C77B"), r.size.x * 0.12)
	var n := 5
	var step := r.size.x / (n - 1)
	var line := Color("#9C6B3A")
	for i in n:
		draw_line(r.position + Vector2(i * step, 0), r.position + Vector2(i * step, r.size.y), line, 2.0, true)
		draw_line(r.position + Vector2(0, i * step), r.position + Vector2(r.size.x, i * step), line, 2.0, true)
	var stones := [[1, 1, 0], [2, 2, 1], [3, 1, 0], [2, 1, 1], [1, 3, 0], [3, 3, 1]]
	for st in stones:
		var p: Vector2 = r.position + Vector2(st[0], st[1]) * step
		var col := Color("#2B2B3A") if int(st[2]) == 0 else Color("#FFFFFF")
		draw_circle(p + Vector2(0, step * 0.06), step * 0.36, Color(0, 0, 0, 0.2), true, -1.0, true)
		draw_circle(p, step * 0.36, col, true, -1.0, true)


func _draw_flip(r: Rect2) -> void:
	UIKit.draw_rbox(self, r.grow(r.size.x * 0.06), Color("#2E9E62"), r.size.x * 0.12)
	var n := 4
	var c := r.size.x / n
	for i in range(1, n):
		draw_line(r.position + Vector2(i * c, 0), r.position + Vector2(i * c, r.size.y), Color(0, 0, 0, 0.2), 2.0, true)
		draw_line(r.position + Vector2(0, i * c), r.position + Vector2(r.size.x, i * c), Color(0, 0, 0, 0.2), 2.0, true)
	var discs := [[1, 1, 0], [2, 1, 1], [1, 2, 1], [2, 2, 0]]   # 오른쪽 위 [3, 1]은 뒤집히는 조각
	for d in discs:
		var p: Vector2 = r.position + (Vector2(d[0], d[1]) + Vector2(0.5, 0.5)) * c
		var col := Color("#2B2B3A") if int(d[2]) == 0 else Color("#FFFFFF")
		draw_circle(p, c * 0.38, col, true, -1.0, true)


## 물음표 말풍선
func _draw_balloon(n: Node2D) -> void:
	var c := _r.size.x
	n.draw_colored_polygon(PackedVector2Array([Vector2(-c * 0.06, c * 0.14), Vector2(c * 0.06, c * 0.14), Vector2(0, c * 0.25)]), Color.WHITE)
	n.draw_circle(Vector2.ZERO, c * 0.2, Color.WHITE, true, -1.0, true)
	var f := UIKit.font(900)
	var fs := int(c * 0.3)
	var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	n.draw_string(f, Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FF5E5E"))


func _draw_code_tile(ci: CanvasItem, r: Rect2, i: int, off: Vector2) -> void:
	var c := r.size.x
	var tw := c * 0.22
	var th := tw * 1.42
	var f := UIKit.font(900)
	var num: int = [1, 4, -1, 9][i]
	var tr := Rect2(r.position + off + Vector2(i * (tw + c * 0.04), c * 0.5 - th / 2.0), Vector2(tw, th))
	var body := Color("#2B2B3A") if i % 2 == 0 else Color("#FBFAFD")
	var ink := Color("#F4F1F8") if i % 2 == 0 else Color("#2B2B3A")
	UIKit.draw_rbox(ci, Rect2(tr.position + Vector2(0, th * 0.07), tr.size), body.darkened(0.35), tw * 0.22)
	UIKit.draw_rbox(ci, tr, body, tw * 0.22)
	var s := "?" if num < 0 else str(num)
	var fs := int(th * 0.5)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, tr.get_center() + Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), s,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFC93C") if num < 0 else ink)


func _draw_hero_chess(r: Rect2) -> void:
	# 영웅키우기 바닥 같은 판: 회색 띠 · 밝은 칸 · 칸 모서리 점 · 검은 둘레 선
	var c := r.size.x
	var k := c / 3.0
	var slab := Rect2(r.position + Vector2(0, c * 0.1), Vector2(c, c * 0.82)).grow(c * 0.07)
	UIKit.draw_rbox(self, Rect2(slab.position + Vector2(0, c * 0.06), slab.size), Color(0.5, 0.5, 0.5), c * 0.08)
	UIKit.draw_rbox(self, slab, Color(0.7, 0.7, 0.7), c * 0.08)
	var board := slab.grow(-c * 0.07)
	var ch := board.size.y / 3.0
	for i in 3:
		for j in 3:
			draw_rect(Rect2(board.position + Vector2(i * k, j * ch), Vector2(k, ch)), Color(0.93, 0.93, 0.93) if (i + j) % 2 == 0 else Color(0.885, 0.885, 0.885))
	for i in range(1, 3):
		for j in range(1, 3):
			draw_circle(board.position + Vector2(i * k, j * ch), c * 0.016, Color(0.76, 0.76, 0.76), true, -1.0, true)
	draw_rect(board, Color(0.1, 0.1, 0.1), false, maxf(1.5, c * 0.018))


## 마법사 모자 (사람 키 h, 발끝 원점): 챙 + 뒤로 살짝 기운 고깔. 선 색으로 한 겹 크게 그린 뒤 몸 색으로 덮음
func _draw_wizard_hat(n: CanvasItem, h: float, body: Color, line: Color) -> void:
	var o := maxf(1.5, h * 0.06)
	var cone := PackedVector2Array([Vector2(-h * 0.15, -h * 0.98), Vector2(h * 0.15, -h * 0.98), Vector2(h * 0.07, -h * 1.48)])
	for pass_i in 2:
		var col := line if pass_i == 0 else body
		var g := o if pass_i == 0 else 0.0
		if pass_i == 0:
			n.draw_polyline(PackedVector2Array([cone[0], cone[1], cone[2], cone[0]]), col, o * 2.0, true)
		n.draw_colored_polygon(cone, col)
		UIKit.draw_rbox(n, Rect2(Vector2(-h * 0.27, -h * 1.02), Vector2(h * 0.54, h * 0.07)).grow(g), col, h * 0.035 + g)


## 기사의 창 (오른손에서 위로 기울어 뻗은 긴 원뿔)
func _draw_lance(n: CanvasItem, h: float, body: Color, line: Color) -> void:
	var o := maxf(1.5, h * 0.06)
	var base := Vector2(h * 0.2, -h * 0.3)
	var tip := Vector2(h * 0.42, -h * 1.45)
	var side := (tip - base).orthogonal().normalized() * h * 0.06
	var pts := PackedVector2Array([base - side, base + side, tip])
	n.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), line, o * 2.0, true)
	n.draw_colored_polygon(pts, body)


func _draw_rummy(r: Rect2) -> void:
	var c := r.size.x
	var tw := c * 0.27
	var th := tw * 1.36
	var f := UIKit.font(900)
	var nums := [3, 4, 5]
	for i in 3:
		var tr := Rect2(r.position + Vector2(c * 0.02 + i * (tw + c * 0.03), c * 0.52 - th / 2.0), Vector2(tw, th))
		UIKit.draw_rbox(self, Rect2(tr.position + Vector2(0, th * 0.07), tr.size), Color("#E0C9A2"), tw * 0.2)
		UIKit.draw_rbox(self, tr, Color("#FFF8EC"), tw * 0.2)
		var s := str(nums[i])
		var fs := int(th * 0.5)
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(tr.get_center().x - w / 2.0, tr.position.y + th * 0.42 + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#E8505B"))
		draw_circle(Vector2(tr.get_center().x, tr.position.y + th * 0.8), tw * 0.1, Color("#E8505B"), true, -1.0, true)


## 조커 한 장 (살짝 기울어져 통통)
func _draw_joker(n: Node2D) -> void:
	var tw := _r.size.x * 0.27
	var th := tw * 1.36
	var jt := Rect2(-tw / 2.0, -th / 2.0, tw, th)
	UIKit.draw_rbox(n, Rect2(jt.position + Vector2(0, th * 0.07), jt.size), Color("#E0C9A2"), tw * 0.2)
	UIKit.draw_rbox(n, jt, Color("#FFF8EC"), tw * 0.2)
	n.draw_circle(Vector2(0, -th * 0.05), tw * 0.3, UIKit.GOLD, true, -1.0, true)
	n.draw_circle(Vector2(-tw * 0.11, -th * 0.09), tw * 0.045, Color("#3D3450"), true, -1.0, true)
	n.draw_circle(Vector2(tw * 0.11, -th * 0.09), tw * 0.045, Color("#3D3450"), true, -1.0, true)
	n.draw_arc(Vector2(0, -th * 0.04), tw * 0.15, 0.3, PI - 0.3, 10, Color("#3D3450"), 2.0, true)


## 영웅키우기: 둥근 격투장 바닥 (비스듬히 내려다본 원)
func _draw_arena(r: Rect2) -> void:
	var c := r.size.x
	draw_set_transform(r.position + Vector2(c * 0.5, c * 0.74), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2(0, c * 0.08), c * 0.6, Color(0, 0, 0, 0.18), true, -1.0, true)
	draw_circle(Vector2.ZERO, c * 0.6, Color("#161616"), true, -1.0, true)
	draw_circle(Vector2.ZERO, c * 0.56, Color("#EDEDED"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## 얼굴 없는 사람 하나 (발끝이 원점, 키 h). 선 색으로 한 겹 크게 그린 뒤 몸 색으로 덮어 윤곽선을 만듦.
## fist = true 면 앞으로 내민 주먹 (왼쪽으로)
func _draw_person(n: CanvasItem, h: float, body: Color, line: Color, fist: bool) -> void:
	var o := maxf(1.5, h * 0.06)
	var limb := h * 0.12
	for pass_i in 2:
		var col := line if pass_i == 0 else body
		var g := o if pass_i == 0 else 0.0
		for s: float in [-1.0, 1.0]:
			UIKit.draw_rbox(n, Rect2(Vector2(s * h * 0.075 - limb / 2.0, -h * 0.36), Vector2(limb, h * 0.36)).grow(g), col, limb / 2.0 + g)
		var arm_l := Rect2(Vector2(-h * 0.21 - limb / 2.0, -h * 0.66), Vector2(limb, h * 0.32))
		if fist:
			arm_l = Rect2(Vector2(-h * 0.5, -h * 0.6), Vector2(h * 0.34, limb))
		UIKit.draw_rbox(n, arm_l.grow(g), col, limb / 2.0 + g)
		UIKit.draw_rbox(n, Rect2(Vector2(h * 0.21 - limb / 2.0, -h * 0.66), Vector2(limb, h * 0.32)).grow(g), col, limb / 2.0 + g)
		UIKit.draw_rbox(n, Rect2(Vector2(-h * 0.15, -h * 0.72), Vector2(h * 0.3, h * 0.42)).grow(g), col, h * 0.12 + g)
		n.draw_circle(Vector2(0, -h * 0.86), h * 0.15 + g, col, true, -1.0, true)


func _draw_paper(r: Rect2) -> void:
	var c := r.size.x
	var paper := Rect2(r.position + Vector2(0, c * 0.04), Vector2(c, c * 0.8))
	UIKit.draw_rbox(self, Rect2(paper.position + Vector2(0, c * 0.04), paper.size), Color(0, 0, 0, 0.15), c * 0.12)
	UIKit.draw_rbox(self, paper, Color.WHITE, c * 0.12)


## 행성 합치기: 짙은 남색 우주 상자 안에 쌓인 토성 · 지구 · 달
func _draw_space_box(r: Rect2) -> void:
	var c := r.size.x
	var wall := Color("#5B4FC4")
	var box := Rect2(r.position + Vector2(c * 0.02, c * 0.2), Vector2(c * 0.96, c * 0.8))
	UIKit.draw_rbox(self, Rect2(box.position + Vector2(0, c * 0.04), box.size), wall.darkened(0.35), c * 0.12)
	UIKit.draw_rbox(self, box, wall, c * 0.12)
	var inner := box.grow_individual(-c * 0.06, 0.0, -c * 0.06, -c * 0.06)
	UIKit.draw_rbox(self, inner, Color("#1C1F45"), c * 0.08)
	for p: Vector2 in [Vector2(0.2, 0.34), Vector2(0.55, 0.3), Vector2(0.82, 0.42), Vector2(0.42, 0.48)]:
		draw_circle(r.position + p * c, maxf(1.0, c * 0.012), Color(1, 1, 1, 0.6), true, -1.0, true)
	draw_line(inner.position, inner.position + Vector2(inner.size.x, 0), Color("#FF6B8A"), maxf(1.5, c * 0.02), true)
	var floor_y := inner.end.y
	MergeArt.draw_unit(self, 8, Vector2(inner.position.x + c * 0.3, floor_y - c * 0.24), c * 0.26)
	MergeArt.draw_unit(self, 5, Vector2(inner.end.x - c * 0.17, floor_y - c * 0.15), c * 0.15)
	MergeArt.draw_unit(self, 1, Vector2(inner.end.x - c * 0.22, floor_y - c * 0.38), c * 0.09)


## 폭탄 10: 모래색 상자에 숫자 폭탄 3 × 3
func _draw_bomb_tray(r: Rect2) -> void:
	var c := r.size.x
	var k := c / 3.0
	UIKit.draw_rbox(self, Rect2(r.position + Vector2(0, c * 0.04), r.size).grow(c * 0.06), Color("#C29457"), c * 0.12)
	UIKit.draw_rbox(self, r.grow(c * 0.06), Color("#F8EBCF"), c * 0.12)
	var nums := [3, 7, 5, 1, 8, 4, 6, 2, 9]
	for i in 9:
		var at := r.position + (Vector2(i % 3, i / 3) + Vector2(0.5, 0.5)) * k
		BombArt.draw_bomb(self, at, k * 0.36, nums[i], i < 2)


## 리듬 건반: 어두운 레인 3개 + 판정선 + 건반
func _draw_lanes(r: Rect2) -> void:
	var c := r.size.x
	var lw := c / 3.0
	var panel := Rect2(r.position + Vector2(-c * 0.06, -c * 0.06), Vector2(c * 1.12, c * 1.04))
	UIKit.draw_rbox(self, Rect2(panel.position + Vector2(0, c * 0.04), panel.size), RhythmArt.BG.darkened(0.4), c * 0.12)
	UIKit.draw_rbox(self, panel, RhythmArt.BG, c * 0.12)
	draw_rect(Rect2(r.position.x + lw, panel.position.y + c * 0.04, lw, c * 0.72), RhythmArt.LANE_ALT)
	var line_y := r.position.y + c * 0.76
	draw_rect(Rect2(r.position.x - c * 0.02, line_y - c * 0.015, c * 1.04, c * 0.03), RhythmArt.LINE)
	for k in 3:
		var kr := Rect2(r.position.x + k * lw + c * 0.03, line_y + c * 0.05, lw - c * 0.06, c * 0.13)
		UIKit.draw_rbox(self, kr, RhythmArt.KEY.lightened(0.1), c * 0.04)
