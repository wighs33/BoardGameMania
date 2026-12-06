class_name BombBoard
extends Control
## 폭탄 10 판: 폭탄 198개를 그려 둔 그림(Sprite2D)으로 깔고, 손가락으로 끈 사각형을 칸 단위로 보여 줌
## 판 바탕은 크기가 바뀔 때만 다시 그리고, 폭탄은 고를 때 그림 칸만 바꾸고 터질 때는 그려 둔 불꽃 · 연기의 자리 · 크기 · 투명도만 바꿈

signal picked(r: Rect2i, start: Vector2i)   # 손을 뗐을 때 고른 사각형과 처음 누른 칸

const PAD := 10.0                 # 판 테두리와 폭탄 사이
const TAP_SLOP := 0.45            # 누른 자리에서 칸 크기의 이만큼 안에서만 움직였으면 누른 폭탄 한 칸 그대로
                                  # (손가락 떨림, 뗄 때 손끝이 미끄러지는 것 때문에 옆 · 위 폭탄이 같이 잡히지 않게)
const STICKY := 0.2               # 끄는 중 이웃 칸으로 넘어가려면 칸 경계를 칸 크기의 이만큼 더 넘어가야 함 (경계에서 떨지 않게)
const STRETCH := 1.12             # 칸 한 변이 다른 변보다 이만큼까지만 길어짐 (판이 너무 납작하거나 길쭉하게 벌어지지 않게)

var logic: BombLogic
var atlas: SpriteAtlas
var input_enabled := false
var cell := Vector2(60, 60)       # 한 칸 가로 · 세로 (화면 좌표). 판이 자리를 꽉 채우게 따로 늘어남
var origin := Vector2.ZERO        # 첫 칸 왼쪽 위

var _layer: Node2D                # 폭탄들
var _fx: Node2D                   # 터지는 불꽃 · 연기
var _shake_tw: Tween
var _bombs: Array[Sprite2D] = []
var _picked := PackedByteArray()  # 칸마다 지금 고른 상태인지
var _sel: Panel                   # 고르는 사각형
var _sel_style: StyleBoxFlat
var _sum: PanelContainer          # 사각형 안 숫자 합
var _sum_label: Label
var _sum_style: StyleBoxFlat
var _flash_tw: Tween              # 틀린 사각형이 흐려지는 중
var _start := Vector2i.ZERO
var _cur := Vector2i.ZERO          # 끄는 손가락이 있는 칸 (STICKY 만큼 늦게 따라감)
var _press_at := Vector2.ZERO      # 누른 자리
var _moved := false                # 누른 자리에서 TAP_SLOP 밖으로 나간 적이 있음 = 진짜 끌기
var _drag := false
var _rect := Rect2i()
var _mat: Material


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_mat = UIKit.premult_material()
	_layer = Node2D.new()
	add_child(_layer)
	_fx = Node2D.new()
	add_child(_fx)
	_sel = Panel.new()
	_sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_style = StyleBoxFlat.new()
	_sel_style.bg_color = Color(1, 1, 1, 0.22)
	_sel_style.set_border_width_all(4)
	_sel_style.border_color = Color("#3D3450")
	_sel_style.set_corner_radius_all(14)
	_sel.add_theme_stylebox_override("panel", _sel_style)
	_sel.visible = false
	add_child(_sel)
	_sum = PanelContainer.new()
	_sum.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sum_style = StyleBoxFlat.new()
	_sum_style.set_corner_radius_all(30)
	_sum_style.set_border_width_all(3)
	_sum_style.content_margin_left = 12
	_sum_style.content_margin_right = 12
	_sum_style.content_margin_top = 0
	_sum_style.content_margin_bottom = 2
	_sum.add_theme_stylebox_override("panel", _sum_style)
	_sum_label = UIKit.make_label("", 26, Color.WHITE, 900)
	_sum.add_child(_sum_label)
	_sum.visible = false
	add_child(_sum)
	resized.connect(_layout)


func setup(p_logic: BombLogic, p_atlas: SpriteAtlas) -> void:
	logic = p_logic
	atlas = p_atlas
	if not atlas.rebuilt.is_connected(_refresh_all):
		atlas.rebuilt.connect(_refresh_all)
	for s in _bombs:
		s.queue_free()
	_bombs.clear()
	for n in _fx.get_children():
		n.queue_free()
	_stop_shake()
	_picked.resize(BombLogic.COLS * BombLogic.ROWS)
	_picked.fill(0)
	for i in BombLogic.COLS * BombLogic.ROWS:
		var s := Sprite2D.new()
		s.material = _mat
		_layer.add_child(s)
		_bombs.append(s)
	_cancel()
	_layout()


func _layout() -> void:
	if logic == null or size.x < 10.0:
		return
	# 가로 · 세로 따로 자리를 꽉 채움 (세로가 모자란 화면에서도 가로는 끝까지 넓혀 폭탄 사이를 띄움).
	# 한쪽만 너무 벌어지지 않게 다른 변의 STRETCH 배까지만
	var room := (size - Vector2(PAD, PAD) * 2.0) / Vector2(BombLogic.COLS, BombLogic.ROWS)
	cell = Vector2(minf(room.x, room.y * STRETCH), minf(room.y, room.x * STRETCH))
	origin = ((size - Vector2(BombLogic.COLS, BombLogic.ROWS) * cell) / 2.0).floor()
	queue_redraw()
	var px := get_viewport_transform().get_scale().x if is_inside_tree() else 1.0
	if not atlas.prepare(BombArt.atlas_sizes(_side()), px, BombArt.paint_cell):
		_refresh_all()


## 폭탄 그림을 판 상태대로 다시 붙임 (새 판 · 크기 바뀜)
func _refresh_all() -> void:
	if logic == null or atlas.count() == 0:
		return
	for i in _bombs.size():
		var s := _bombs[i]
		if s.has_meta("tw"):
			var tw := s.get_meta("tw") as Tween
			if tw != null and tw.is_valid():
				tw.kill()
			s.remove_meta("tw")
		s.position = _center(i)
		s.rotation = 0.0
		s.modulate = Color.WHITE
		s.z_index = 0
		var v := logic.cells[i]
		s.visible = v > 0
		if v > 0:
			atlas.apply(s, BombArt.cell_index(v, _picked[i] == 1))


## 칸의 짧은 변 (폭탄 그림 크기)
func _side() -> float:
	return minf(cell.x, cell.y)


## 폭탄 몸 반지름 (화면 좌표)
func bomb_radius() -> float:
	return _side() * BombArt.BOMB_R


## 폭탄 i 의 가운데 (칸 크기가 정수가 아니라서 그림이 흐려지지 않게 화면 점에 맞춤)
func _center(i: int) -> Vector2:
	return (origin + (Vector2(i % BombLogic.COLS, i / BombLogic.COLS) + Vector2(0.5, 0.5)) * cell).round()


func cell_at(p: Vector2) -> Vector2i:
	var c := ((p - origin) / cell).floor()
	return Vector2i(clampi(int(c.x), 0, BombLogic.COLS - 1), clampi(int(c.y), 0, BombLogic.ROWS - 1))


## 판 바탕: 모래색 상자 + 칸마다 옅은 점 (크기가 바뀔 때만)
func _draw() -> void:
	if logic == null:
		return
	var board := Rect2(origin, Vector2(BombLogic.COLS, BombLogic.ROWS) * cell).grow(PAD)
	UIKit.draw_rbox(self, Rect2(board.position + Vector2(0, 8), board.size), Color("#C29457"), 28)
	UIKit.draw_rbox(self, board, Color("#E6C48A"), 28)
	UIKit.draw_rbox(self, board.grow(-6), Color("#F8EBCF"), 24)
	for y in BombLogic.ROWS:
		for x in BombLogic.COLS:
			draw_circle(origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell, _side() * 0.08, Color("#EBD6AC"), true, -1.0, true)


# ══════════════════════════════════════════════════════
#  고르기
# ══════════════════════════════════════════════════════
func _gui_input(event: InputEvent) -> void:
	if not input_enabled or logic == null:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_drag = true
			_moved = false
			_press_at = mb.position
			_start = cell_at(mb.position)
			_cur = _start
			_select(BombLogic.rect_of(_start, _start))
		elif _drag:
			# 뗀 자리는 쓰지 않음: 손을 떼는 순간의 미끄러짐이 사각형을 바꾸지 않게
			_drag = false
			var r := _rect
			_cancel()
			picked.emit(r, _start)
	elif event is InputEventMouseMotion and _drag:
		var p := (event as InputEventMouseMotion).position
		if not _moved and p.distance_to(_press_at) < _side() * TAP_SLOP:
			return
		_moved = true
		var c := _sticky_cell(p)
		if c != _cur:
			_cur = c
			_select(BombLogic.rect_of(_start, _cur))


## 끄는 손가락의 칸: 지금 칸에서 경계를 STICKY 만큼 넘어가야 이웃 칸으로 바뀜
func _sticky_cell(p: Vector2) -> Vector2i:
	var f := (p - origin) / cell
	var x := _cur.x
	var y := _cur.y
	if f.x < _cur.x - STICKY or f.x >= _cur.x + 1 + STICKY:
		x = floori(f.x)
	if f.y < _cur.y - STICKY or f.y >= _cur.y + 1 + STICKY:
		y = floori(f.y)
	return Vector2i(clampi(x, 0, BombLogic.COLS - 1), clampi(y, 0, BombLogic.ROWS - 1))


func _select(r: Rect2i) -> void:
	_rect = r
	var inside := PackedByteArray()
	inside.resize(_picked.size())
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			inside[y * BombLogic.COLS + x] = 1
	_set_picked(inside)
	_stop_flash()
	_sel.visible = true
	_sel.position = origin + Vector2(r.position) * cell - Vector2(4, 4)
	_sel.size = Vector2(r.size) * cell + Vector2(8, 8)
	var sum := logic.rect_sum(r)
	var golds := logic.golds_in(r)
	var ok := logic.can_clear(r)
	# 맞으면 초록, 넘치거나 금 폭탄과 안 맞으면 빨강, 모자라면 진한 색
	var ink := UIKit.GREEN.darkened(0.15) if ok else (Color("#E8505B") if sum > BombLogic.TARGET or golds > 0 else Color("#3D3450"))
	_sel_style.border_color = ink
	# 합 풍선: 폭탄이 둘 이상일 때만 (한 개면 제 숫자라 볼 것이 없고, 위 폭탄을 가려 그 폭탄이 잡힌 것처럼 보임).
	# 흰 알약을 사각형 위 테두리에 걸쳐 둬서 폭탄이 아니라 사각형에 붙은 표시로 보이게 (손가락에도 덜 가림).
	# 금 폭탄이 들어 있으면 합 대신 *
	_sum.visible = logic.bombs_in(r).size() >= 2
	_sum_label.text = "*" if golds > 0 else str(sum)
	_sum_style.bg_color = UIKit.GREEN if ok else Color.WHITE
	_sum_style.border_color = ink
	_sum_label.add_theme_color_override("font_color", Color.WHITE if ok else ink)
	_sum.reset_size()
	var top := _sel.position + Vector2(_sel.size.x / 2.0 - _sum.size.x / 2.0, -_sum.size.y / 2.0)
	if top.y < 0.0:
		top.y = _sel.position.y + _sel.size.y - _sum.size.y / 2.0
	top.x = clampf(top.x, 0.0, size.x - _sum.size.x)
	_sum.position = top


func _set_picked(flags: PackedByteArray) -> void:
	for i in _bombs.size():
		var want := flags[i] if i < flags.size() else 0
		if want == _picked[i]:
			continue
		_picked[i] = want
		var v := logic.cells[i]
		if v > 0 and atlas.count() > 0:
			atlas.apply(_bombs[i], BombArt.cell_index(v, want == 1))


func _stop_flash() -> void:
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_flash_tw = null
	_sel.modulate.a = 1.0


func _cancel() -> void:
	_stop_flash()
	_drag = false
	_sel.visible = false
	_sum.visible = false
	var none := PackedByteArray()
	none.resize(_picked.size())
	if logic != null:
		_set_picked(none)


## 지운 폭탄들이 차례로 펑! 터짐: 폭탄이 살짝 부풀었다 사라지고, 그 자리에 불꽃이 커지며 흐려지고 연기가 피어오름.
## 셋 이상이면 판이 잠깐 흔들림. 모두 그려 둔 그림의 자리 · 크기 · 투명도만 바꿈 (다시 그리지 않음).
## gold_at: 금 폭탄이 생기는 칸 (-1 = 없음). 다 터진 뒤 그 자리에서 금 폭탄이 반짝이며 튀어나옴
func explode(gone: PackedInt32Array, gold_at: int = -1) -> void:
	if atlas == null or atlas.count() == 0:
		for i in gone:
			_bombs[i].visible = false
		return
	var k := 0
	var gold_delay := (gone.size() - 1) * 0.045 + 0.2   # 마지막 폭탄이 터지고 조금 뒤
	var gold_done := false
	for i in gone:
		var s := _bombs[i]
		_kill_tw(s)
		var delay := k * 0.045
		s.z_index = 5
		var base := Vector2.ONE * atlas.base_scale()
		s.scale = base
		var tw := s.create_tween()
		s.set_meta("tw", tw)
		tw.tween_property(s, "scale", base * 1.3, 0.08).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			s.visible = false
			s.scale = base
			s.z_index = 0)
		if i == gold_at:
			tw.tween_interval(maxf(0.01, gold_delay - delay - 0.08))
			_pop_gold(tw, i)
			gold_done = true
		_burst(s.position, delay + 0.06, k)
		k += 1
	if gold_at >= 0 and not gold_done:   # 빈칸을 누르고 끌었을 때: 빈 자리에서 바로 튀어나옴
		var g := _bombs[gold_at]
		_kill_tw(g)
		var gt := g.create_tween()
		g.set_meta("tw", gt)
		gt.tween_interval(gold_delay)
		_pop_gold(gt, gold_at)
	if gone.size() >= 3:
		_shake(minf(12.0, 3.0 + gone.size() * 0.8), (k - 1) * 0.045 + 0.08)


func _kill_tw(s: Sprite2D) -> void:
	if s.has_meta("tw"):
		var tw := s.get_meta("tw") as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		s.remove_meta("tw")


## 금 폭탄이 튀어나옴 (tw 에 이어 붙임): 그림 칸을 금 폭탄으로 바꿔 작게 나타나 통 커지고, 뒤에서 금빛이 퍼짐
func _pop_gold(tw: Tween, i: int) -> void:
	var s := _bombs[i]
	var base := Vector2.ONE * atlas.base_scale()
	tw.tween_callback(func() -> void:
		if logic.cells[i] != BombLogic.GOLD:   # 그새 터뜨렸으면 그만
			return
		atlas.apply(s, BombArt.cell_index(BombLogic.GOLD, _picked[i] == 1))
		s.scale = base * 0.2
		s.visible = true
		s.z_index = 6
		_shine(s.position))
	tw.tween_property(s, "scale", base, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: s.z_index = 0)


## 금빛 반짝임: 폭탄들 바로 위, 튀어나오는 금 폭탄 바로 뒤 (z 5) 에서 돌며 커지고 흐려짐
func _shine(at: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.material = _mat
	atlas.apply(sp, BombArt.SHINE)
	sp.position = at
	sp.z_index = 5
	_layer.add_child(sp)
	var full := sp.scale
	sp.scale = full * 0.3
	var tw := sp.create_tween().set_parallel(true)
	tw.tween_property(sp, "scale", full * 1.1, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "rotation", 0.7, 0.5)
	tw.tween_property(sp, "modulate", Color(0, 0, 0, 0), 0.28).set_delay(0.22)   # 미리 곱한 알파라 네 값을 같이 줄임
	tw.chain().tween_callback(sp.queue_free)


func _fx_sprite(cell_i: int, at: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.material = _mat
	atlas.apply(sp, cell_i)
	sp.position = at
	sp.modulate.a = 0.0
	_fx.add_child(sp)
	return sp


## 한 자리의 불꽃과 연기 둘
func _burst(at: Vector2, delay: float, k: int) -> void:
	var boom := _fx_sprite(BombArt.BOOM, at)
	var base := boom.scale
	boom.scale = base * 0.3
	boom.rotation = k * 1.7
	var tw := boom.create_tween().set_parallel(true)
	tw.tween_property(boom, "modulate:a", 1.0, 0.02).set_delay(delay)
	tw.tween_property(boom, "scale", base * 1.05, 0.24).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(boom, "rotation", boom.rotation + 0.5, 0.3).set_delay(delay)
	tw.tween_property(boom, "modulate:a", 0.0, 0.18).set_delay(delay + 0.14)
	tw.chain().tween_callback(boom.queue_free)
	for j in 2:
		var side := -1.0 if j == 0 else 1.0
		var u := _side()
		var puff := _fx_sprite(BombArt.SMOKE, at + Vector2(side * u * 0.18, u * 0.05))
		var pb := puff.scale
		puff.scale = pb * 0.5
		var d := delay + 0.1 + j * 0.05
		var pt := puff.create_tween().set_parallel(true)
		pt.tween_property(puff, "modulate:a", 0.85, 0.06).set_delay(d)
		pt.tween_property(puff, "position", puff.position + Vector2(side * u * 0.25, -u * 0.75), 0.7).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pt.tween_property(puff, "scale", pb * 1.15, 0.7).set_delay(d)
		pt.tween_property(puff, "modulate:a", 0.0, 0.4).set_delay(d + 0.3)
		pt.chain().tween_callback(puff.queue_free)


## 폭탄과 불꽃 층만 잠깐 흔듦 (power: 처음 흔들림 크기, delay: 언제부터)
func _shake(power: float, delay: float) -> void:
	_stop_shake()
	_shake_tw = create_tween()
	_shake_tw.tween_interval(delay)
	_shake_tw.tween_method(func(t: float) -> void:
		var o := Vector2(sin(t * 61.0), cos(t * 47.0)) * power * (1.0 - t)
		_layer.position = o
		_fx.position = o, 0.0, 1.0, 0.32)
	_shake_tw.tween_callback(_reset_shake)


func _stop_shake() -> void:
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
	_shake_tw = null
	_reset_shake()


func _reset_shake() -> void:
	_layer.position = Vector2.ZERO
	_fx.position = Vector2.ZERO


## 10이 아닌 사각형을 놓았을 때 사각형을 잠깐 빨갛게 보여 줌
func flash_wrong(r: Rect2i) -> void:
	_sel.visible = true
	_sel.position = origin + Vector2(r.position) * cell - Vector2(4, 4)
	_sel.size = Vector2(r.size) * cell + Vector2(8, 8)
	_sel_style.border_color = Color("#E8505B")
	_sel.modulate.a = 1.0
	_flash_tw = _sel.create_tween()
	_flash_tw.tween_property(_sel, "modulate:a", 0.0, 0.35)
	_flash_tw.tween_callback(func() -> void:
		_flash_tw = null
		if not _drag:
			_sel.visible = false
		_sel.modulate.a = 1.0)
