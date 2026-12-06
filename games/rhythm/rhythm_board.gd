class_name RhythmBoard
extends Control
## 리듬 건반 판: 레인 6개, 판정선, 아래 건반(S D F J K L). 키보드나 손가락으로 레인을 누름
## 판 바탕은 크기가 바뀔 때만 다시 그리고, 노트 · 빛기둥 · 고리 · 꿀벌은 그려 둔 그림(Sprite2D)의 자리 · 크기 · 투명도만 바꿈

signal judged(i: int)            # 노트 하나의 판정이 끝남 (맞힘 · 미스 모두)

const JUDGE_COLORS := [Color("#FFD764"), Color("#7FD1FF"), Color("#9BE08F"), Color("#FF6B6B")]
const KEY_GAP := 10.0            # 판정선과 건반 사이
const POOL_RINGS := 12

var logic: RhythmLogic
var atlas: SpriteAtlas
var input_enabled := false
var time_source: Callable        # 지금 곡 시각 (초) 을 돌려주는 함수 (누른 순간의 시각을 정확히 재려고)
var travel := 1.0                # 노트가 화면 위에서 판정선까지 내려오는 시간
var lane_w := 100.0
var judge_y := 800.0             # 판정선 높이 (판 좌표)
var key_rect := Rect2()          # 건반 줄

var _mat: Material
var _notes_layer: Node2D
var _fx_layer: Node2D
var _active := {}                # 노트 번호 -> Sprite2D
var _free: Array[Sprite2D] = []
var _first := 0                  # 화면에 있을 수 있는 첫 노트
var _next := 0                   # 아직 화면에 안 나온 첫 노트
var _beams: Array[Sprite2D] = []
var _glows: Array[Sprite2D] = []
var _beam_tw: Array = []
var _rings: Array[Sprite2D] = []
var _ring_i := 0
var show_bee := true             # 꿀벌은 「왕벌의 비행」 때만 (게임 화면이 곡에 따라 정함)
var _bee: Sprite2D
var _bee_x := -1.0
var _holds := {}                 # 누른 것(키 · 손가락) -> 레인
var _held := PackedInt32Array()  # 레인마다 누르고 있는 개수
var _judge_label: Label
var _combo_label: Label
var _combo_cap: Label
var _center_label: Label
var _judge_tw: Tween
var _now := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_mat = UIKit.premult_material()
	_held.resize(RhythmLogic.LANES)
	_held.fill(0)
	var beam_layer := Node2D.new()
	add_child(beam_layer)
	_notes_layer = Node2D.new()
	add_child(_notes_layer)
	_fx_layer = Node2D.new()
	add_child(_fx_layer)
	for l in RhythmLogic.LANES:
		var b := _new_sprite(beam_layer)
		b.visible = false
		_beams.append(b)
		_beam_tw.append(null)
		var g := _new_sprite(_fx_layer)
		g.visible = false
		_glows.append(g)
	for k in POOL_RINGS:
		var r := _new_sprite(_fx_layer)
		r.visible = false
		_rings.append(r)
	_bee = _new_sprite(_fx_layer)
	_bee.visible = false

	_combo_label = UIKit.make_label("", 72, Color.WHITE, 900)
	_combo_label.add_theme_constant_override("outline_size", 10)
	_combo_label.add_theme_color_override("font_outline_color", RhythmArt.BG)
	_combo_cap = UIKit.make_label("콤보", 24, Color(1, 1, 1, 0.7), 800)
	_judge_label = UIKit.make_label("", 44, Color.WHITE, 900)
	_judge_label.add_theme_constant_override("outline_size", 10)
	_judge_label.add_theme_color_override("font_outline_color", RhythmArt.BG)
	_center_label = UIKit.make_label("", 64, Color.WHITE, 900)
	_center_label.add_theme_constant_override("outline_size", 12)
	_center_label.add_theme_color_override("font_outline_color", RhythmArt.BG)
	for l: Label in [_combo_label, _combo_cap, _judge_label, _center_label]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	resized.connect(_layout)


func _new_sprite(parent: Node) -> Sprite2D:
	var s := Sprite2D.new()
	s.material = _mat
	parent.add_child(s)
	return s


func setup(p_logic: RhythmLogic, p_atlas: SpriteAtlas, p_travel: float) -> void:
	logic = p_logic
	atlas = p_atlas
	travel = p_travel
	if not atlas.rebuilt.is_connected(_apply_all):
		atlas.rebuilt.connect(_apply_all)
	for i: int in _active.keys():
		_drop(i)
	_first = 0
	_next = 0
	_bee_x = -1.0
	_release_all()
	_combo_label.text = ""
	_combo_cap.visible = false
	_judge_label.text = ""
	_center_label.text = ""
	for r in _rings:
		r.visible = false
	_layout()


func _layout() -> void:
	if atlas == null or size.x < 10.0:
		return
	lane_w = size.x / RhythmLogic.LANES
	var key_h := clampf(lane_w * 1.05, 84.0, 140.0)
	key_rect = Rect2(0, size.y - key_h, size.x, key_h)
	judge_y = key_rect.position.y - KEY_GAP
	_combo_label.position = Vector2(0, judge_y * 0.3)
	_combo_label.size = Vector2(size.x, 90)
	_combo_cap.position = Vector2(0, judge_y * 0.3 + 84)
	_combo_cap.size = Vector2(size.x, 30)
	_judge_label.position = Vector2(0, judge_y * 0.5)
	_judge_label.size = Vector2(size.x, 60)
	_judge_label.pivot_offset = _judge_label.size / 2.0
	_center_label.position = Vector2(0, judge_y * 0.4)
	_center_label.size = Vector2(size.x, 90)
	queue_redraw()
	var px := get_viewport_transform().get_scale().x if is_inside_tree() else 1.0
	if not atlas.prepare(RhythmArt.atlas_sizes(lane_w, judge_y * 0.55, Vector2(lane_w, key_h) - Vector2(12, 12)), px, RhythmArt.paint_cell):
		_apply_all()


## 그림을 다시 붙이고 자리를 다시 잡음 (그림 모음이 다시 그려졌거나 크기가 바뀜)
func _apply_all() -> void:
	if atlas == null or atlas.count() == 0:
		return
	for l in RhythmLogic.LANES:
		var cx := (l + 0.5) * lane_w
		atlas.apply(_beams[l], RhythmArt.BEAM)
		_beams[l].position = Vector2(cx, judge_y - judge_y * 0.55 / 2.0)
		atlas.apply(_glows[l], RhythmArt.KEY_GLOW)
		_glows[l].position = Vector2(cx, key_rect.get_center().y)
	for r in _rings:
		atlas.apply(r, RhythmArt.RING)
	atlas.apply(_bee, RhythmArt.BEE)
	for i: int in _active.keys():
		atlas.apply(_active[i], logic.lanes[i])
	_place_notes()


func _draw() -> void:
	var w := size.x
	UIKit.draw_rbox(self, Rect2(Vector2.ZERO, size), RhythmArt.BG, 28)
	for l in RhythmLogic.LANES:
		if l % 2 == 1:
			draw_rect(Rect2(l * lane_w, 0, lane_w, key_rect.position.y), RhythmArt.LANE_ALT)
	for l in range(1, RhythmLogic.LANES):
		draw_line(Vector2(l * lane_w, 0), Vector2(l * lane_w, key_rect.position.y), Color(1, 1, 1, 0.08), 2.0)
	# 왼손 · 오른손 사이
	draw_line(Vector2(w / 2.0, 0), Vector2(w / 2.0, key_rect.position.y), Color(1, 1, 1, 0.16), 3.0)
	# 판정선
	draw_rect(Rect2(0, judge_y - 9, w, 18), Color(RhythmArt.LINE, 0.18))
	draw_rect(Rect2(0, judge_y - 3, w, 6), RhythmArt.LINE)
	# 건반
	var f := UIKit.font(900)
	var fs := int(clampf(lane_w * 0.36, 24, 44))
	for l in RhythmLogic.LANES:
		var kr := Rect2(l * lane_w + 6, key_rect.position.y + 6, lane_w - 12, key_rect.size.y - 12)
		var col: Color = RhythmArt.LANE_COLORS[l]
		UIKit.draw_rbox(self, Rect2(kr.position + Vector2(0, 5), kr.size), RhythmArt.KEY.darkened(0.35), kr.size.y * 0.22)
		UIKit.draw_rbox(self, kr, RhythmArt.KEY, kr.size.y * 0.22)
		UIKit.draw_rbox(self, Rect2(kr.position.x + kr.size.x * 0.25, kr.end.y - 14, kr.size.x * 0.5, 6), col, 3)
		var s: String = RhythmLogic.KEYS[l]
		var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, kr.get_center() + Vector2(-sw / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0 - 4), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.2))


# ══════════════════════════════════════════════════════
#  매 프레임: 노트 자리 · 놓친 노트 · 꿀벌
# ══════════════════════════════════════════════════════
func update_view(t: float, delta: float) -> void:
	_now = t
	if logic == null:
		return
	for i in logic.update(t):
		_on_judged(i)
	_place_notes()
	_move_bee(delta)


## 노트 i 의 화면 높이 (가운데)
func note_y(i: int) -> float:
	return judge_y - (logic.times[i] - _now) / travel * judge_y


func _place_notes() -> void:
	if logic == null or atlas == null or atlas.count() == 0:
		return
	var n := logic.count()
	# 판정선 아래로 빠져나가 판 밖으로 나간 노트는 치움 (놓친 노트는 계속 떨어짐)
	var gone_after := travel * (size.y - judge_y + lane_w * 0.4) / maxf(1.0, judge_y)
	while _first < n and logic.times[_first] < _now - gone_after:
		if _active.has(_first):
			_drop(_first)
		_first += 1
	while _next < n and logic.times[_next] <= _now + travel * 1.05:
		var j := logic.result_of(_next)
		if j < 0 or j == RhythmLogic.Judge.MISS:
			var s: Sprite2D = _free.pop_back() if not _free.is_empty() else _new_sprite(_notes_layer)
			atlas.apply(s, logic.lanes[_next])
			s.visible = true
			_active[_next] = s
		_next += 1
	for i: int in _active.keys():
		var s: Sprite2D = _active[i]
		s.position = Vector2((logic.lanes[i] + 0.5) * lane_w, note_y(i))
		var a := 0.35 if logic.result_of(i) == RhythmLogic.Judge.MISS else 1.0
		s.modulate = Color(a, a, a, a)


func _drop(i: int) -> void:
	var s: Sprite2D = _active[i]
	_active.erase(i)
	s.visible = false
	_free.append(s)


## 꿀벌: 판 위쪽에서 다음에 칠 노트의 레인 위로 날아다님
func _move_bee(delta: float) -> void:
	if not show_bee:
		_bee.visible = false
		return
	if atlas == null or atlas.count() == 0:
		return
	var target := size.x / 2.0
	var k := _first
	while k < logic.count() and (logic.is_judged(k) or logic.times[k] < _now):
		k += 1
	if k < logic.count():
		target = (logic.lanes[k] + 0.5) * lane_w
	if _bee_x < 0.0:
		_bee_x = target
	var nx := lerpf(_bee_x, target, 1.0 - exp(-delta * 7.0))
	if absf(nx - _bee_x) > 0.4:
		_bee.flip_h = nx < _bee_x
	_bee_x = nx
	_bee.visible = true
	_bee.position = Vector2(_bee_x, lane_w * 0.55 + sin(_now * 9.0) * 5.0)
	_bee.rotation = clampf((target - _bee_x) / lane_w, -1.0, 1.0) * 0.18


# ══════════════════════════════════════════════════════
#  누르기
# ══════════════════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if not input_enabled or logic == null or not is_inside_tree():
		return
	var k := event as InputEventKey
	if k != null:
		if k.echo:
			return
		var lane := RhythmLogic.KEYCODES.find(k.physical_keycode)
		if lane < 0:
			lane = RhythmLogic.KEYCODES.find(k.keycode)
		if lane < 0:
			return
		if k.pressed:
			_down(lane, "k%d" % lane)
		else:
			_up("k%d" % lane)
		get_viewport().set_input_as_handled()
		return
	var st := event as InputEventScreenTouch
	if st != null:
		if st.pressed:
			var lane := _lane_at(st.position)
			if lane >= 0:
				_down(lane, "t%d" % st.index)
				get_viewport().set_input_as_handled()
		else:
			_up("t%d" % st.index)
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.device != InputEvent.DEVICE_ID_EMULATION:
		if mb.pressed:
			var lane := _lane_at(mb.position)
			if lane >= 0:
				_down(lane, "m")
				get_viewport().set_input_as_handled()
		else:
			_up("m")


## 화면 위치 → 레인 (판 밖이면 -1)
func _lane_at(screen_pos: Vector2) -> int:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_pos
	if not Rect2(Vector2.ZERO, size).has_point(local):
		return -1
	return clampi(int(local.x / lane_w), 0, RhythmLogic.LANES - 1)


func _down(lane: int, who: String) -> void:
	if _holds.has(who):
		_up(who)
	_holds[who] = lane
	_held[lane] += 1
	_glows[lane].visible = true
	_glows[lane].modulate = _tint(RhythmArt.LANE_COLORS[lane], 1.0)
	var tw = _beam_tw[lane]
	if tw != null and (tw as Tween).is_valid():
		(tw as Tween).kill()
	_beams[lane].visible = true
	_beams[lane].modulate = _tint(RhythmArt.LANE_COLORS[lane], 1.0)
	var t := (time_source.call() as float) if time_source.is_valid() else _now
	# 그새 지나간 노트를 먼저 미스로 (press 안에서 조용히 처리되면 화면 · 점수판이 모름)
	for m in logic.update(t):
		_on_judged(m)
	var i := logic.press(lane, t)
	if i >= 0:
		_on_judged(i)


func _up(who: String) -> void:
	if not _holds.has(who):
		return
	var lane: int = _holds[who]
	_holds.erase(who)
	_held[lane] = maxi(0, _held[lane] - 1)
	if _held[lane] > 0:
		return
	_glows[lane].visible = false
	var b := _beams[lane]
	var col: Color = RhythmArt.LANE_COLORS[lane]
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: b.modulate = _tint(col, a), 1.0, 0.0, 0.14)
	tw.tween_callback(func() -> void: b.visible = false)
	_beam_tw[lane] = tw


func _release_all() -> void:
	for who: String in _holds.keys():
		_up(who)
	_holds.clear()


func set_input(on: bool) -> void:
	if input_enabled and not on:
		_release_all()
	input_enabled = on


static func _tint(c: Color, a: float) -> Color:
	return Color(c.r * a, c.g * a, c.b * a, a)


# ══════════════════════════════════════════════════════
#  판정 보여 주기
# ══════════════════════════════════════════════════════
func _on_judged(i: int) -> void:
	var j := logic.result_of(i)
	if j < 0:
		return
	if j != RhythmLogic.Judge.MISS:
		if _active.has(i):
			_drop(i)
		_ring((logic.lanes[i] + 0.5) * lane_w, JUDGE_COLORS[j])
	_show_judge(j)
	judged.emit(i)


func _ring(x: float, col: Color) -> void:
	var r := _rings[_ring_i]
	_ring_i = (_ring_i + 1) % _rings.size()
	if r.has_meta("tw"):
		var old := r.get_meta("tw") as Tween
		if old != null and old.is_valid():
			old.kill()
	var base := atlas.base_scale()
	r.visible = true
	r.position = Vector2(x, judge_y)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		r.scale = Vector2.ONE * base * lerpf(0.55, 1.25, k)
		r.modulate = _tint(col, 1.0 - k * k), 0.0, 1.0, 0.28)
	tw.tween_callback(func() -> void: r.visible = false)
	r.set_meta("tw", tw)


func _show_judge(j: int) -> void:
	_judge_label.text = RhythmLogic.JUDGE_NAMES[j]
	_judge_label.add_theme_color_override("font_color", JUDGE_COLORS[j])
	if _judge_tw != null and _judge_tw.is_valid():
		_judge_tw.kill()
	_judge_label.modulate.a = 1.0
	_judge_label.scale = Vector2(1.25, 1.25)
	_judge_tw = create_tween()
	_judge_tw.tween_property(_judge_label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_judge_tw.tween_property(_judge_label, "modulate:a", 0.0, 0.25).set_delay(0.35)
	var c := logic.combo
	_combo_label.text = str(c) if c >= 2 else ""
	_combo_cap.visible = c >= 2


## 판 가운데 큰 글씨 (준비 · 3 2 1). 빈 글자면 숨김
## 큰 글씨가 떠 있는 동안은 콤보 · 판정 글씨를 가려 겹치지 않게
func show_center(text: String) -> void:
	_center_label.text = text
	var clear := text.is_empty()
	_combo_label.visible = clear
	_combo_cap.visible = clear and logic != null and logic.combo >= 2
	_judge_label.visible = clear
