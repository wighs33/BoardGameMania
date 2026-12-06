extends GameScreen
## 폭탄 10: 1~9가 적힌 폭탄 판에서 손가락으로 사각형을 그려 숫자 합이 딱 10이 되면 그 안의 폭탄이 펑! 터져요.
## 터진 폭탄 수만큼 점수. 제한 시간 2분. 더 만들 수 있는 10이 없거나 다 지우면 일찍 끝나요.
## 한 번에 4개 이상 터뜨리면 처음 누른 자리에 금 폭탄(*)이 생기고, 금 폭탄은 아무 숫자 폭탄 하나와 함께 터뜨릴 수 있어요.
## 규칙 숫자는 BombLogic, 판 그림 · 고르기 · 터지는 효과는 BombBoard. 팝업이 떠 있는 동안은 시간이 멈춤.

const WARN_TIME := 10.0           # 남은 시간이 이보다 적으면 시간 막대가 빨개짐

var logic: BombLogic
var board: BombBoard
var atlas: SpriteAtlas

var _score_label: Label
var _best_label: Label
var _time_label: Label
var _bar: Control                 # 남은 시간 막대 (채운 길이가 1픽셀 이상 바뀔 때만 다시 그림)
var _bar_w := -1
var _bar_warn := false
var _time_left := BombLogic.TIME_LIMIT
var _running := false
var _end_reason := ""
var _end_t := -1.0                # 끝난 뒤 흐른 시간 (-1 = 아직)


# ══════════════════════════════════════════════════════
#  GameScreen 덮어쓰기
# ══════════════════════════════════════════════════════
func _game_title() -> String:
	return "폭탄 10"


func _rules_text() -> String:
	return ("[b]판[/b]  가로 %d × 세로 %d, 폭탄 %d개에 1~9가 적혀 있어요.\n" % [BombLogic.COLS, BombLogic.ROWS, BombLogic.COLS * BombLogic.ROWS]
		+ "[b]10 만들기[/b]  폭탄 위를 손가락으로 끌어 사각형을 그려요. 사각형 안 숫자의 합이 [b]딱 10[/b]이면 그 안의 폭탄이 모두 [b]펑![/b] 터져요. 빈칸은 0으로 쳐요.\n"
		+ "[b]금 폭탄[/b]  한 번에 폭탄을 [b]%d개 이상[/b] 터뜨리면, 처음 누른 자리에 [b]*[/b]가 적힌 금 폭탄이 생겨요. 금 폭탄은 숫자와 상관없이 [b]숫자 폭탄 딱 하나[/b]와 같이 사각형에 넣으면 함께 터져요.\n" % BombLogic.GOLD_FROM
		+ "[b]점수[/b]  터진 폭탄 1개에 1점 (금 폭탄도 1점). 폭탄을 많이 담은 사각형일수록 점수가 커요.\n"
		+ "[b]시간[/b]  2분 안에 최대한 많이! 더 만들 수 있는 10이 없거나 폭탄을 다 터뜨리면 일찍 끝나요.\n"
		+ "[b]꿀팁[/b]  1+9, 2+8 같은 짝만 찾지 말고, 빈칸을 사이에 둔 먼 폭탄끼리도 묶어 보세요.")


func _setup_title() -> String:
	return "10을 만들어 터뜨려 볼까요?"


func _mode_ids() -> Array:
	return []


func _add_setup_options(b: VBoxContainer) -> void:
	var best := Global.get_stat(game_id, "best")
	var text := "최고 기록  %d개" % best if best > 0 else "2분 동안 폭탄을 최대한 많이 터뜨려요!"
	b.add_child(UIKit.make_label(text, 28, UIKit.INK_SOFT, 800))


func _on_setup_opened() -> void:
	if board != null:
		board.input_enabled = false


func _start_game() -> void:
	close_overlay()
	_restart()


func _is_game_over() -> bool:
	return logic != null and logic.over


# ══════════════════════════════════════════════════════
#  화면 구성
# ══════════════════════════════════════════════════════
func _ready() -> void:
	game_id = "bomb10"
	build_frame()
	# 혼자 하는 게임이라 플레이어 카드와 안내 줄 대신 점수 · 시간 줄을 씀
	_cards_row.visible = false
	status_label.get_parent().visible = false

	atlas = SpriteAtlas.new()
	add_child(atlas)

	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 14)
	content.add_child(hud)
	hud.add_child(_make_score_panel())
	hud.add_child(_make_time_panel())

	board = BombBoard.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.picked.connect(_on_picked)
	content.add_child(board)
	attach_toast(board)

	logic = BombLogic.new()
	_restart()
	board.input_enabled = false
	_running = false
	show_setup()


func _make_score_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	var sb := UIKit.panel_style(Color.WHITE, 30, 12)
	sb.content_margin_left = 22
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(col)
	col.add_child(UIKit.make_label("점수", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_LEFT))
	_score_label = UIKit.make_label("0", 44, BombArt.PICK, 900, HORIZONTAL_ALIGNMENT_LEFT)
	# 왼쪽 맞춤 글자라 왼쪽 가운데를 축으로 커졌다 줄어듦 (가운데 축이면 커질 때 글자가 판 밖으로 밀려남)
	_score_label.resized.connect(func() -> void: _score_label.pivot_offset = Vector2(0, _score_label.size.y / 2.0))
	col.add_child(_score_label)
	_best_label = UIKit.make_label("", 20, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
	_best_label.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(_best_label)
	return panel


func _make_time_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := UIKit.panel_style(Color.WHITE, 30, 12)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var cap := UIKit.make_label("남은 시간", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_LEFT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	_time_label = UIKit.make_label("2:00", 28, UIKit.INK, 900, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(_time_label)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 26)
	_bar.draw.connect(_draw_bar)
	_bar.resized.connect(func() -> void:
		_bar_w = -1
		_update_time())
	col.add_child(_bar)
	return panel


# ══════════════════════════════════════════════════════
#  진행
# ══════════════════════════════════════════════════════
func _restart() -> void:
	logic.setup()
	board.setup(logic, atlas)
	board.input_enabled = true
	_time_left = BombLogic.TIME_LIMIT
	_running = true
	_end_t = -1.0
	_end_reason = ""
	_score_label.text = "0"
	var best := Global.get_stat(game_id, "best")
	_best_label.text = "최고 %d" % best if best > 0 else ""
	_bar_w = -1
	_update_time()


func _process(delta: float) -> void:
	super(delta)
	if logic == null:
		return
	var popup := not _overlay_kind.is_empty()
	board.input_enabled = _running and not popup
	if _running and not popup:
		_time_left = maxf(0.0, _time_left - delta)
		_update_time()
		if _time_left <= 0.0:
			_finish("시간 끝!")
	if _end_t >= 0.0 and not popup:
		_end_t += delta
		if _end_t >= 1.0:
			_end_t = -1.0
			_show_over()


func _on_picked(r: Rect2i, start: Vector2i) -> void:
	if not _running:
		return
	var gone := logic.try_clear(r, start)
	if gone.is_empty():
		if logic.bombs_in(r).size() >= 2:   # 폭탄 하나만 톡 누른 것은 틀린 표시 없이 넘어감
			board.flash_wrong(r)
		return
	board.explode(gone, logic.last_gold)
	_score_label.text = str(logic.score)
	_score_label.scale = Vector2(1.25, 1.25)
	_score_label.create_tween().tween_property(_score_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if logic.last_gold >= 0:
		toast("펑펑! 폭탄 %d개 한꺼번에! 금 폭탄 등장" % gone.size())
	if logic.remaining() == 0:
		_finish("모두 터뜨렸어요!")
	elif not logic.has_move():
		_finish("더 만들 10이 없어요")


func _finish(reason: String) -> void:
	if not _running:
		return
	_running = false
	logic.over = true
	board.input_enabled = false
	_end_reason = reason
	_end_t = 0.0
	toast(reason)


func _show_over() -> void:
	var best := Global.get_stat(game_id, "best")
	var record := logic.score > best
	Global.add_stat(game_id, "played")
	if record:
		Global.set_stat(game_id, "best", logic.score)
	_best_label.text = "최고 %d" % maxi(best, logic.score)
	var used := BombLogic.TIME_LIMIT - _time_left
	var how := "10 만들기 %d번" % logic.clears
	if logic.gold_clears > 0:
		how += ", 금 폭탄 %d번" % logic.gold_clears
	var note := "%s\n터뜨린 폭탄  %d개 (%s)\n최고 기록  %d개" % [_end_reason, logic.score, how, maxi(best, logic.score)]
	if _time_left > 0.0:
		note += "\n걸린 시간  %d:%02d" % [int(used) / 60, int(used) % 60]
	show_result("새 기록!" if record else "끝!", UIKit.ORANGE if record else UIKit.PURPLE, record, -1, [], note, "다시 하기")


func _update_time() -> void:
	var sec := int(ceilf(_time_left))
	var text := "%d:%02d" % [sec / 60, sec % 60]
	if _time_label.text != text:
		_time_label.text = text
	var warn := _time_left < WARN_TIME and _running
	var w := int(_bar.size.x * _time_left / BombLogic.TIME_LIMIT)
	if w != _bar_w or warn != _bar_warn:
		if warn != _bar_warn or _bar_w < 0:
			_time_label.add_theme_color_override("font_color", Color("#E8505B") if warn else UIKit.INK)
		_bar_w = w
		_bar_warn = warn
		_bar.queue_redraw()


func _draw_bar() -> void:
	var full := Rect2(Vector2.ZERO, _bar.size)
	UIKit.draw_rbox(_bar, full, Color("#EEE8F3"), _bar.size.y / 2.0)
	if _bar_w > 2:
		var col := Color("#E8505B") if _bar_warn else UIKit.GREEN
		UIKit.draw_rbox(_bar, Rect2(Vector2.ZERO, Vector2(maxf(_bar_w, _bar.size.y), _bar.size.y)), col, _bar.size.y / 2.0)
