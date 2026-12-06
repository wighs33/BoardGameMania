extends GameScreen
## 행성 합치기: 위에서 행성을 좌우로 옮겨 떨어뜨리고, 같은 행성 둘이 닿으면 한 단계 큰 행성 하나로 합쳐져요.
## 명왕성 → 달 → … → 목성 → 태양 (실제 크기 순서). 우주 위쪽 선을 넘어 쌓인 채 2초가 지나면 끝.
## 물리는 MergeBox (Godot 2D 물리, 동그라미), 규칙 숫자는 MergeLogic, 그림은 MergeArt.
## 손가락을 대고 좌우로 끌면 행성이 따라오고, 떼면 떨어져요. 팝업이 떠 있는 동안은 물리가 통째로 멈춤.

const OVER_DELAY := 1.0           # 넘친 뒤 결과 창이 뜨기까지
const SCORE_COLOR := Color("#5B4FC4")
const STRIP_H := 64.0             # 아래 행성 순서 줄 높이

var box: MergeBox
var atlas: SpriteAtlas

var _area: Control                # 우주 상자와 손에 든 행성이 있는 자리 (여기를 눌러 조준)
var _score_label: Label
var _best_label: Label
var _next_view: Control           # 다음 행성 (바뀔 때만 다시 그림)
var _strip: Control               # 행성 순서 (그림 모음이 바뀔 때만 다시 그림)
var _aiming := false
var _over_t := -1.0               # 넘친 뒤 흐른 시간 (-1 = 아직)
var _shown_next := -1
var _best_tier := 0               # 이 판에서 알림을 띄운 가장 큰 행성
var _cell_sizes: Array = []       # 그림 모음 칸 크기 (행성마다 크기가 달라 맞춰 그릴 때 씀)


# ══════════════════════════════════════════════════════
#  GameScreen 덮어쓰기
# ══════════════════════════════════════════════════════
func _game_title() -> String:
	return "행성 합치기"


func _rules_text() -> String:
	var names := " → ".join(MergeLogic.NAMES)
	return ("[b]떨어뜨리기[/b]  화면을 누른 채 좌우로 끌면 위의 행성이 따라와요. 손을 떼면 그 자리로 떨어져요.\n"
		+ "[b]합치기[/b]  같은 행성 둘이 닿으면 한 단계 큰 행성 하나가 돼요. 새로 생긴 행성이 또 같은 행성에 닿으면 연달아 합쳐져요.\n"
		+ "[b]행성 순서[/b]  " + names + " (11단계). 실제 크기 순서이고, 단계가 오를수록 행성도 조금씩 커져요. 떨어지는 것은 보통 명왕성~금성 다섯 가지 중 하나이고, 가끔(%d번에 1번쯤) 지구도 나와요. 위쪽에 다음 행성이 보여요.\n" % roundi(1.0 / MergeLogic.RARE_CHANCE)
		+ "[b]점수[/b]  합칠 때마다 새 단계 번호의 제곱만큼: 달 1 · 수성 4 · 화성 9 · … · 목성 81 · 태양 100. 태양 둘이 만나면 초신성이 되어 둘 다 사라지고 %d점!\n" % MergeLogic.SUPERNOVA_BONUS
		+ "[b]끝[/b]  우주 위쪽 빨간 점선을 넘어 쌓인 행성이 2초 동안 내려오지 않으면 끝나요. 선이 빨갛게 깜빡이면 조심!")


func _setup_title() -> String:
	return "태양까지 키워 볼까요?"


func _mode_ids() -> Array:
	return []


func _add_setup_options(b: VBoxContainer) -> void:
	var best := Global.get_stat(game_id, "best")
	var text := "최고 기록  %d점" % best if best > 0 else "같은 행성을 부딪쳐 태양까지 키워요!"
	b.add_child(UIKit.make_label(text, 28, UIKit.INK_SOFT, 800))


func _start_game() -> void:
	close_overlay()
	_restart()


func _is_game_over() -> bool:
	return box != null and box.logic.over


# ══════════════════════════════════════════════════════
#  화면 구성
# ══════════════════════════════════════════════════════
func _ready() -> void:
	game_id = "planetmerge"
	build_frame()
	# 혼자 하는 게임이라 플레이어 카드와 안내 줄 대신 점수 줄을 씀
	_cards_row.visible = false
	status_label.get_parent().visible = false

	atlas = SpriteAtlas.new()
	add_child(atlas)
	_cell_sizes = MergeArt.atlas_sizes()

	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 14)
	content.add_child(hud)
	hud.add_child(_make_score_panel())
	hud.add_child(_make_next_panel())

	_area = Control.new()
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_area.clip_contents = false
	_area.gui_input.connect(_on_area_input)
	_area.item_rect_changed.connect(_layout)   # 크기 · 자리가 바뀔 때 (상자를 화면 가운데에 맞추려고 자리도 봄)
	content.add_child(_area)

	box = MergeBox.new()
	box.atlas = atlas
	_area.add_child(box)
	box.merged.connect(_on_merged)
	box.dropped.connect(func(_t: int) -> void: _refresh_next())
	box.overflowed.connect(_on_overflow)

	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(0, STRIP_H)
	_strip.material = UIKit.premult_material()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.draw.connect(_draw_strip)
	content.add_child(_strip)
	atlas.rebuilt.connect(func() -> void:
		_strip.queue_redraw()
		_next_view.queue_redraw())

	_restart()
	show_setup()


func _make_score_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UIKit.panel_style(Color.WHITE, 30, 12)
	sb.content_margin_left = 22
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(col)
	col.add_child(UIKit.make_label("점수", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_LEFT))
	_score_label = UIKit.make_label("0", 44, SCORE_COLOR, 900, HORIZONTAL_ALIGNMENT_LEFT)
	# 왼쪽 맞춤 글자라 왼쪽 가운데를 축으로 커졌다 줄어듦 (가운데 축이면 커질 때 글자가 판 밖으로 밀려남)
	_score_label.resized.connect(func() -> void: _score_label.pivot_offset = Vector2(0, _score_label.size.y / 2.0))
	col.add_child(_score_label)
	_best_label = UIKit.make_label("", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
	_best_label.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(_best_label)
	return panel


func _make_next_panel() -> Control:
	var panel := PanelContainer.new()
	var sb := UIKit.panel_style(Color.WHITE, 30, 10)
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	panel.add_child(hb)
	hb.add_child(UIKit.make_label("다음", 22, UIKit.INK_SOFT, 800))
	_next_view = Control.new()
	_next_view.custom_minimum_size = Vector2(76, 76)
	_next_view.material = UIKit.premult_material()
	_next_view.draw.connect(_draw_next)
	hb.add_child(_next_view)
	return panel


## 우주 상자 자리 잡기: 가로는 화면 가운데에서 화면 여백까지 써서 벽이 화면 양끝에 딱 붙게,
## 세로는 손에 든 행성 칸 + 상자가 남는 자리 가운데에 오게
func _layout() -> void:
	if _area == null or box == null:
		return
	var held := MergeLogic.radius(MergeLogic.RARE_TIER)   # 손에 들 수 있는 가장 큰 행성 (가끔 나오는 지구)
	var need := Vector2(MergeBox.W + MergeBox.WALL * 2.0, MergeBox.H - MergeBox.DROP_Y + held + MergeBox.WALL + 8.0)
	var screen_w := get_viewport_rect().size.x
	var k := minf(1.0, minf(screen_w / need.x, _area.size.y / need.y))   # 화면이 모자라면 통째로 줄임
	box.scale = Vector2(k, k)
	box.set_side_fill(maxf(0.0, (screen_w / k - need.x) / 2.0))   # 줄였거나 화면이 넓으면 벽을 더 칠해서 양끝까지
	var top := -MergeBox.DROP_Y + held
	var mid := screen_w / 2.0 - _area.global_position.x   # 화면 가운데 (_area 안 좌표)
	box.position = Vector2(mid - MergeBox.W * k / 2.0, (_area.size.y - need.y * k) / 2.0 + top * k)
	var px := get_viewport_transform().get_scale().x * k
	atlas.prepare(MergeArt.atlas_sizes(), px, MergeArt.paint_cell)


# ══════════════════════════════════════════════════════
#  진행
# ══════════════════════════════════════════════════════
func _restart() -> void:
	_over_t = -1.0
	_best_tier = 0
	_aiming = false
	box.reset()
	box.set_paused(false)
	_score_label.text = "0"
	var best := Global.get_stat(game_id, "best")
	_best_label.text = "최고 %d" % best if best > 0 else ""
	_refresh_next()


func _process(delta: float) -> void:
	super(delta)
	if box == null:
		return
	box.set_paused(not _overlay_kind.is_empty() or box.logic.over)
	if _over_t >= 0.0 and _overlay_kind.is_empty():
		_over_t += delta
		if _over_t >= OVER_DELAY:
			_over_t = -1.0
			_show_over()


func _on_area_input(event: InputEvent) -> void:
	if box.logic.over:
		if event is InputEventMouseButton and event.pressed and _over_t < 0.0:
			reopen_result()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_aiming = true
			box.set_aim(_to_box_x(mb.position))
		elif _aiming:
			_aiming = false
			box.set_aim(_to_box_x(mb.position))
			box.drop()
	elif event is InputEventMouseMotion and _aiming:
		box.set_aim(_to_box_x((event as InputEventMouseMotion).position))


func _to_box_x(p: Vector2) -> float:
	return (p.x - box.position.x) / box.scale.x


func _on_merged(tier: int, at: Vector2, points: int) -> void:
	_score_label.text = str(box.logic.score)
	# 이 판에서 지구 이상 행성을 처음 만들면, 그리고 태양 둘이 만나면 알림
	if tier < 0:
		toast("태양 둘이 만나 초신성! +%d" % points)
	elif tier >= MergeLogic.FIRST_BIG and tier > _best_tier:
		_best_tier = tier
		toast("%s 탄생!" % MergeLogic.NAMES[tier])
	_score_label.scale = Vector2(1.2, 1.2)
	_score_label.create_tween().tween_property(_score_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if points <= 0:
		return
	# 합쳐진 자리에서 떠오르는 점수
	var l := UIKit.make_label("+%d" % points, 30 if points < 30 else 38, Color.WHITE, 900)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", SCORE_COLOR)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(l)
	l.reset_size()
	l.position = box.position + at * box.scale.x - l.size / 2.0
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func _refresh_next() -> void:
	if box.logic.next != _shown_next:
		_shown_next = box.logic.next
		_next_view.queue_redraw()


func _on_overflow() -> void:
	_aiming = false
	_over_t = 0.0
	toast("우주가 넘쳤어요!")


func _show_over() -> void:
	var L := box.logic
	var best := Global.get_stat(game_id, "best")
	var record := L.score > best
	Global.add_stat(game_id, "played")
	if record:
		Global.set_stat(game_id, "best", L.score)
	_best_label.text = "최고 %d" % maxi(best, L.score)
	var note := "점수  %d점\n최고 기록  %d점\n가장 큰 행성  %s" % [L.score, maxi(best, L.score), MergeLogic.NAMES[L.biggest]]
	show_result("새 기록!" if record else "우주가 가득 찼어요", UIKit.ORANGE if record else UIKit.PURPLE, record, -1, [], note, "다시 하기")


# ══════════════════════════════════════════════════════
#  그림 (바뀔 때만)
# ══════════════════════════════════════════════════════
func _draw_next() -> void:
	if atlas.count() == 0 or box == null:
		return
	var t := box.logic.next
	var sz: Vector2 = _cell_sizes[t]
	var k := minf(1.0, (_next_view.size.x - 4.0) / sz.x)
	atlas.draw_cell(_next_view, t, _next_view.size / 2.0, sz * k)


## 행성 순서: 한 줄에 명왕성~태양. 단계가 오를수록 조금씩 크게 (커지는 차례가 보이게)
func _draw_strip() -> void:
	if atlas.count() == 0:
		return
	var n := MergeLogic.TIERS
	var gap := 4.0
	var d := minf(58.0, (_strip.size.x - 20.0 - gap * (n - 1)) / n)
	var w := d * n + gap * (n - 1)
	# 이 층은 투명도가 곱해진 색으로 섞으므로 흰 반투명 = (0.55, 0.55, 0.55, 0.55)
	UIKit.draw_rbox(_strip, Rect2((_strip.size.x - w) / 2.0 - 10.0, 0, w + 20.0, STRIP_H), Color(0.55, 0.55, 0.55, 0.55), 22.0)
	var x0 := (_strip.size.x - w) / 2.0 + d / 2.0
	var big := MergeLogic.radius(n - 1)
	for t in n:
		var sz: Vector2 = _cell_sizes[t]
		var show := d * maxf(0.42, sqrt(MergeLogic.radius(t) / big))
		atlas.draw_cell(_strip, t, Vector2(x0 + t * (d + gap), STRIP_H / 2.0), sz * show / (MergeLogic.radius(t) * 2.0))
