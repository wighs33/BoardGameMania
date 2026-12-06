extends GameScreen
## 리듬 건반: 피아노 곡에 맞춰 내려오는 노트를 판정선에서 S D F J K L (휴대폰은 레인을 손가락으로) 로 쳐요.
## 들어가면 곡 목록이 먼저 나오고, 곡을 고르면 난이도 · 노트 속도 팝업. 뒤로 가기는 설정 → 곡 목록 → 메뉴 순서.
## 규칙 숫자는 RhythmLogic, 판 그림 · 입력은 RhythmBoard, 곡 목록은 RhythmSongs (곡 선율 · 음원은 tools/make_song.py 가 MIDI 음표로 만듦).
## 곡 시각: 프레임마다 흐른 시간만큼 가고, 음원이 실제로 재생 중이면 그 위치 쪽으로 조금씩 맞춤.
## 팝업이 떠 있는 동안은 음악과 시각이 멈추고, 닫으면 3 · 2 · 1 을 센 뒤 이어서 쳐요.

const LEAD := 2.0                 # 곡이 시작되기 전 노트가 내려올 여유 (초)
const COUNT_STEP := 0.6           # 이어 하기 3 · 2 · 1 한 칸 (초)

var logic: RhythmLogic
var board: RhythmBoard
var atlas: SpriteAtlas
var player: AudioStreamPlayer

var _song := 0                    # RhythmSongs.LIST 번호
var _level := 1
var _speed := RhythmLogic.DEFAULT_SPEED
var _rules_from_songs := false    # 게임 방법을 곡 목록에서 열었으면 닫을 때 곡 목록으로
var _clock := -LEAD               # 곡 시각 (초, 0 = 음원 첫 소리)
var _clock_us := 0                # _clock 을 마지막으로 맞춘 순간 (Time.get_ticks_usec)
var _ticking := false
var _audio_started := false
var _audio_seen := -1.0
var _running := false
var _paused := false
var _resume_left := 0.0           # 이어 하기 카운트다운 남은 시간 (0 = 세는 중 아님)
var _end_t := -1.0

var _score_label: Label
var _best_label: Label
var _song_label: Label
var _time_label: Label
var _bar: Control
var _bar_w := -1
var _shown_score := -1


# ══════════════════════════════════════════════════════
#  GameScreen 덮어쓰기
# ══════════════════════════════════════════════════════
func _game_title() -> String:
	return "리듬 건반"


func _rules_text() -> String:
	var songs: Array = []
	for i in RhythmSongs.count():
		var s: Variant = RhythmSongs.song(i)
		var counts: Array = []
		for lv in RhythmLogic.LEVEL_NAMES.size():
			var l := RhythmLogic.new()
			l.setup(lv, s)
			counts.append("%s %d" % [RhythmLogic.LEVEL_NAMES[lv], l.count()])
		songs.append("· 「%s」 %s (%s) - 노트 %s. %s" % [s.TITLE, s.COMPOSER, RhythmSongs.length_text(i), " · ".join(counts), s.CREDIT])
	return ("[b]치는 법[/b]  노트가 아래 [b]판정선[/b]에 닿는 순간 그 레인을 눌러요. 키보드는 왼손 [b]S D F[/b], 오른손 [b]J K L[/b]. "
		+ "휴대폰은 레인을 손가락으로 톡! 여러 손가락으로 같이 눌러도 돼요.\n"
		+ "[b]레인[/b]  음 높이대로 놓여요. 한 마디 안에서 가장 낮은 음은 S, 가장 높은 음은 L.\n"
		+ "[b]난이도[/b]  쉬움 = 한 박에 1개, 보통 = 반 박에 1개, 어려움 = 모든 음. 선율이 반 박보다 잘게 쪼개지지 않는 곡은 보통과 어려움이 같아요.\n"
		+ "[b]판정[/b]  퍼펙트 ±0.04초 · 그레이트 ±0.08초 · 굿 ±0.12초, 그보다 늦으면 미스. 노트가 없는 곳을 누르는 건 괜찮아요.\n"
		+ "[b]점수[/b]  모두 퍼펙트면 [b]1,000,000점[/b]. 노트마다 같은 몫으로 퍼펙트 100% · 그레이트 70% · 굿 30% · 미스 0. "
		+ "미스만 콤보가 끊겨요. 실패 없이 곡이 끝날 때까지 쳐요. 최고 기록은 곡마다, 난이도마다 따로.\n"
		+ "[b]속도[/b]  노트가 내려오는 빠르기 1~5 (3 = 화면 위에서 판정선까지 1초).\n"
		+ "[b]곡[/b]\n" + "\n".join(songs) + "\n"
		+ "모두 MIDI 음표를 Salamander Grand Piano 샘플(Alexander Holm, CC BY 3.0)로 연주했고, 선율을 뽑아 노트로 바꿨어요.")


func _setup_title() -> String:
	return "「%s」" % _cur().TITLE


func _mode_ids() -> Array:
	return []


func _add_setup_options(b: VBoxContainer) -> void:
	# 고른 곡 + 다른 곡 고르기
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	b.add_child(row)
	var info := UIKit.make_label("%s · %s" % [_cur().COMPOSER, RhythmSongs.length_text(_song)], 26, UIKit.INK_SOFT, 800,
		HORIZONTAL_ALIGNMENT_LEFT)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var other := UIKit.make_button("다른 곡", UIKit.PURPLE, Vector2(170, 70), 26)
	other.pressed.connect(show_songs)
	row.add_child(other)

	add_choice_row(b, "난이도", RhythmLogic.LEVEL_NAMES, _level, UIKit.ORANGE, func(i: int) -> void: _level = i)
	var speeds: Array = []
	for s in RhythmLogic.SPEEDS.size():
		speeds.append(str(s + 1))
	add_choice_row(b, "노트 속도", speeds, _speed - 1, UIKit.PURPLE, func(i: int) -> void: _speed = i + 1)
	var lines: Array = []
	for lv in RhythmLogic.LEVEL_IDS.size():
		var best := Global.get_stat(game_id, RhythmSongs.stat_key("best", _song, lv))
		var combo := Global.get_stat(game_id, RhythmSongs.stat_key("combo", _song, lv))
		lines.append("%s  %s" % [RhythmLogic.LEVEL_NAMES[lv],
			("%s점 · 최대 콤보 %d" % [RhythmLogic.comma(best), combo]) if best > 0 or combo > 0 else "기록 없음"])
	b.add_child(UIKit.make_label("이 곡 최고 기록\n" + "\n".join(lines), 24, UIKit.INK_SOFT, 800))


func _on_setup_opened() -> void:
	_rules_from_songs = false
	_stop()


func _start_game() -> void:
	Global.set_setting(game_id, "song", _cur().ID)
	Global.set_setting(game_id, "level", _level)
	Global.set_setting(game_id, "speed", _speed)
	close_overlay()
	_restart()


func _close_rules() -> void:
	if _rules_from_songs:
		show_songs()
	else:
		super()


## 뒤로 가기: 설정 → 곡 목록 → 메뉴
func _on_back() -> void:
	match _overlay_kind:
		"setup":
			show_songs()
		"songs":
			Global.go_home()
		_:
			super()


# ══════════════════════════════════════════════════════
#  곡 목록
# ══════════════════════════════════════════════════════
func _cur() -> Variant:
	return RhythmSongs.song(_song)


func show_songs() -> void:
	_token += 1
	_stop()
	hide_curtain()
	var box := open_overlay("songs")
	box.add_child(UIKit.make_label("어떤 곡을 쳐 볼까요?", 40, UIKit.INK, 800))
	for i in RhythmSongs.count():
		box.add_child(_make_song_card(i))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var rules := UIKit.make_button("게임 방법", UIKit.ORANGE, Vector2(0, 84), 28)
	rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules.pressed.connect(func() -> void:
		_rules_from_songs = true
		show_rules(false))
	row.add_child(rules)
	var home := UIKit.make_button("메뉴로", UIKit.PURPLE, Vector2(0, 84), 28)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.pressed.connect(Global.go_home)
	row.add_child(home)


## 곡 카드 한 장: 제목 · 작곡가 · 길이 · 이 곡 최고 기록 (기록이 있는 가장 어려운 난이도). 지난번에 친 곡은 테두리
func _make_song_card(i: int) -> Button:
	var s: Variant = RhythmSongs.song(i)
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 170)
	var accent := Color("#E0559F")
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := UIKit.panel_style(Color("#FFF7FB") if st.begins_with("hover") else Color.WHITE, 30, 0)
		sb.shadow_size = 0
		sb.set_border_width_all(4)
		sb.border_width_bottom = 9 if not st.ends_with("pressed") else 5
		sb.border_color = accent if i == _song else Color("#E6DDEE")
		card.add_theme_stylebox_override(st, sb)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	UIKit.add_press_effect(card)
	card.pressed.connect(_pick_song.bind(i))

	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26 if side in ["left", "right"] else 14)
	card.add_child(m)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 16)
	m.add_child(hb)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	hb.add_child(col)
	col.add_child(UIKit.make_label(s.TITLE, 36, UIKit.INK, 900, HORIZONTAL_ALIGNMENT_LEFT))
	col.add_child(UIKit.make_label("%s · %s" % [s.COMPOSER, RhythmSongs.length_text(i)], 24, UIKit.INK_SOFT, 800,
		HORIZONTAL_ALIGNMENT_LEFT))
	var rec := "아직 기록 없음"
	for lv in range(RhythmLogic.LEVEL_IDS.size() - 1, -1, -1):
		var best := Global.get_stat(game_id, RhythmSongs.stat_key("best", i, lv))
		if best > 0:
			rec = "최고 %s %s점" % [RhythmLogic.LEVEL_NAMES[lv], RhythmLogic.comma(best)]
			break
	col.add_child(UIKit.make_label(rec, 22, UIKit.GOLD.darkened(0.25) if rec != "아직 기록 없음" else UIKit.GREY, 800,
		HORIZONTAL_ALIGNMENT_LEFT))
	for c in col.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play := UiIcon.new()
	play.kind = "play"
	play.custom_minimum_size = Vector2(76, 76)
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bsb := UIKit.panel_style(accent, 38, 0)
	bsb.shadow_size = 0
	badge.add_theme_stylebox_override("panel", bsb)
	badge.add_child(play)
	hb.add_child(badge)
	return card


func _pick_song(i: int) -> void:
	if i != _song:
		_song = i
		_load_song()
	show_setup()


## 고른 곡의 음원 · 차트 · 진행 줄 준비
func _load_song() -> void:
	player.stop()
	player.stream = load(_cur().AUDIO)
	board.show_bee = _cur().ID == "bee"
	logic.setup(_level, _cur())
	board.setup(logic, atlas, RhythmLogic.travel_time(_speed))
	board.update_view(-LEAD, 0.0)
	_clock = -LEAD
	_song_label.text = _cur().TITLE
	_bar_w = -1
	_shown_score = -1
	_update_hud()


## 곡마다 기록을 따로 두기 전(왕벌의 비행 하나뿐일 때)의 기록을 왕벌의 비행 기록으로 옮김 (한 번만)
func _move_old_records() -> void:
	if int(Global.get_setting(game_id, "records_by_song", 0)) == 1:
		return
	var bee := RhythmSongs.index_of("bee")
	for lv in RhythmLogic.LEVEL_IDS.size():
		for kind in ["best", "combo"]:
			var old := Global.get_stat(game_id, "%s_%s" % [kind, RhythmLogic.LEVEL_IDS[lv]])
			var key := RhythmSongs.stat_key(kind, bee, lv)
			if old > Global.get_stat(game_id, key):
				Global.set_stat(game_id, key, old)
	Global.set_setting(game_id, "records_by_song", 1)


func _is_game_over() -> bool:
	return not _running


# ══════════════════════════════════════════════════════
#  화면 구성
# ══════════════════════════════════════════════════════
func _ready() -> void:
	game_id = "rhythm"
	_move_old_records()
	_song = maxi(0, RhythmSongs.index_of(str(Global.get_setting(game_id, "song", "bee"))))
	_level = clampi(int(Global.get_setting(game_id, "level", 1)), 0, RhythmLogic.LEVEL_IDS.size() - 1)
	_speed = clampi(int(Global.get_setting(game_id, "speed", RhythmLogic.DEFAULT_SPEED)), 1, RhythmLogic.SPEEDS.size())
	build_frame()
	# 혼자 하는 게임이라 플레이어 카드와 안내 줄 대신 점수 · 곡 진행 줄을 씀
	_cards_row.visible = false
	status_label.get_parent().visible = false

	atlas = SpriteAtlas.new()
	add_child(atlas)

	var hud := HBoxContainer.new()
	hud.add_theme_constant_override("separation", 14)
	content.add_child(hud)
	hud.add_child(_make_score_panel())
	hud.add_child(_make_song_panel())

	board = RhythmBoard.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.time_source = song_time
	board.judged.connect(_on_judged)
	content.add_child(board)
	attach_toast(board)

	player = AudioStreamPlayer.new()
	add_child(player)

	logic = RhythmLogic.new()
	_load_song()
	show_songs()


func _make_score_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	var sb := UIKit.panel_style(Color.WHITE, 30, 12)
	sb.content_margin_left = 22
	sb.content_margin_right = 18
	panel.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	panel.add_child(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var cap := UIKit.make_label("점수", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_LEFT)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	_best_label = UIKit.make_label("", 20, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(_best_label)
	_score_label = UIKit.make_label("0", 42, Color("#E0559F"), 900, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(_score_label)
	return panel


func _make_song_panel() -> Control:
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
	_song_label = UIKit.make_label("", 22, UIKit.INK_SOFT, 800, HORIZONTAL_ALIGNMENT_LEFT)
	_song_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_song_label.clip_text = true
	row.add_child(_song_label)
	_time_label = UIKit.make_label("", 28, UIKit.INK, 900, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(_time_label)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 26)
	_bar.draw.connect(_draw_bar)
	_bar.resized.connect(func() -> void:
		_bar_w = -1
		_update_hud())
	col.add_child(_bar)
	return panel


# ══════════════════════════════════════════════════════
#  진행
# ══════════════════════════════════════════════════════
func _restart() -> void:
	player.stop()
	logic.setup(_level, _cur())
	board.setup(logic, atlas, RhythmLogic.travel_time(_speed))
	_clock = -LEAD
	_clock_us = Time.get_ticks_usec()
	_ticking = true
	_audio_started = false
	_audio_seen = -1.0
	_running = true
	_paused = false
	_resume_left = 0.0
	_end_t = -1.0
	board.set_input(true)
	board.show_center("준비!")
	_shown_score = -1
	var best := Global.get_stat(game_id, RhythmSongs.stat_key("best", _song, _level))
	_best_label.text = "최고 %s" % RhythmLogic.comma(best) if best > 0 else RhythmLogic.LEVEL_NAMES[_level]
	_update_hud()


## 판을 멈춤 (설정 팝업 등)
func _stop() -> void:
	_running = false
	_paused = false
	_ticking = false
	_resume_left = 0.0
	if player != null:
		player.stop()
	if board != null:
		board.set_input(false)
		board.show_center("")


## 지금 곡 시각 (누른 순간 정확히 재려고 마지막으로 맞춘 뒤 흐른 시간까지 더함)
func song_time() -> float:
	if not _ticking:
		return _clock
	return _clock + (Time.get_ticks_usec() - _clock_us) / 1000000.0


func _process(delta: float) -> void:
	super(delta)
	if logic == null:
		return
	var popup := not _overlay_kind.is_empty()
	if _running:
		if popup:
			if not _paused:
				_set_paused(true)
			_resume_left = 0.0
		elif _paused:
			if _resume_left <= 0.0:
				_resume_left = COUNT_STEP * 3.0
			_resume_left -= delta
			if _resume_left <= 0.0:
				_resume_left = 0.0
				board.show_center("")
				_set_paused(false)
			else:
				board.show_center(str(ceili(_resume_left / COUNT_STEP)))
		if not _paused:
			_tick()
			board.update_view(_clock, delta)
			if _clock >= 0.0 and _clock < 0.6:
				board.show_center("")
			_update_hud()
			if logic.finished() and _clock >= _cur().LENGTH:
				_finish()
	if _end_t >= 0.0 and not popup:
		_end_t += delta
		if _end_t >= 1.0:
			_end_t = -1.0
			_show_over()


## 곡 시각을 한 프레임만큼 보냄. 음원이 실제로 재생 중이면 그 위치 쪽으로 조금씩 맞춤 (크게 어긋나면 바로)
func _tick() -> void:
	var now_us := Time.get_ticks_usec()
	_clock += (now_us - _clock_us) / 1000000.0
	_clock_us = now_us
	if not _audio_started and _clock >= 0.0:
		_audio_started = true
		player.play(minf(_clock, _cur().LENGTH))
	if player.playing:
		var pos := player.get_playback_position()
		if pos != _audio_seen:
			_audio_seen = pos
			var audio_t := pos + AudioServer.get_time_since_last_mix() - clampf(AudioServer.get_output_latency(), 0.0, 0.5)
			var diff := audio_t - _clock
			if absf(diff) > 0.12:
				_clock = audio_t
			else:
				_clock += diff * 0.08


func _set_paused(on: bool) -> void:
	_paused = on
	board.set_input(not on)
	if _audio_started:
		player.stream_paused = on
	if on:
		_clock = song_time()
		_ticking = false
	else:
		_clock_us = Time.get_ticks_usec()
		_ticking = true


func _on_judged(_i: int) -> void:
	_update_hud()


func _finish() -> void:
	if not _running:
		return
	_running = false
	_ticking = false
	board.set_input(false)
	_end_t = 0.0
	if logic.all_perfect():
		toast("올 퍼펙트!")
	elif logic.full_combo():
		toast("풀 콤보!")
	else:
		toast("연주 끝!")


func _show_over() -> void:
	var best_key := RhythmSongs.stat_key("best", _song, _level)
	var combo_key := RhythmSongs.stat_key("combo", _song, _level)
	var best := Global.get_stat(game_id, best_key)
	var best_combo := Global.get_stat(game_id, combo_key)
	var score := logic.score()
	var record := score > best
	Global.add_stat(game_id, "played")
	if record:
		Global.set_stat(game_id, best_key, score)
	if logic.max_combo > best_combo:
		Global.set_stat(game_id, combo_key, logic.max_combo)
	# 메뉴 카드용: 모든 곡 가운데 이 난이도 최고 점수
	var all_key: String = "best_" + RhythmLogic.LEVEL_IDS[_level]
	if score > Global.get_stat(game_id, all_key):
		Global.set_stat(game_id, all_key, score)
	_best_label.text = "최고 %s" % RhythmLogic.comma(maxi(best, score))
	var c: Array = logic.counts
	var note := "「%s」\n%s · 속도 %d\n점수  %s\n퍼펙트 %d · 그레이트 %d · 굿 %d · 미스 %d\n최대 콤보  %d / %d\n최고 기록  %s" % [
		_cur().TITLE, RhythmLogic.LEVEL_NAMES[_level], _speed, RhythmLogic.comma(score), c[0], c[1], c[2], c[3],
		logic.max_combo, logic.count(), RhythmLogic.comma(maxi(best, score))]
	var title := "연주 끝!"
	var color := UIKit.PURPLE
	if logic.all_perfect():
		title = "올 퍼펙트!"
	elif logic.full_combo():
		title = "풀 콤보!"
	elif record:
		title = "새 기록!"
	if title != "연주 끝!":
		color = UIKit.ORANGE
	show_result(title, color, title != "연주 끝!", -1, [], note, "다시 하기")


func _update_hud() -> void:
	if _score_label == null or logic == null:
		return
	var s := logic.score()
	if s != _shown_score:
		_shown_score = s
		_score_label.text = RhythmLogic.comma(s)
	var length: float = _cur().LENGTH
	var left := clampf(length - maxf(_clock, 0.0), 0.0, length)
	var sec := int(ceilf(left))
	var text := "%d:%02d" % [sec / 60, sec % 60]
	if _time_label.text != text:
		_time_label.text = text
	var w := int(_bar.size.x * (1.0 - left / length))
	if w != _bar_w:
		_bar_w = w
		_bar.queue_redraw()


func _draw_bar() -> void:
	var full := Rect2(Vector2.ZERO, _bar.size)
	UIKit.draw_rbox(_bar, full, Color("#EEE8F3"), _bar.size.y / 2.0)
	if _bar_w > 2:
		UIKit.draw_rbox(_bar, Rect2(Vector2.ZERO, Vector2(maxf(_bar_w, _bar.size.y), _bar.size.y)), Color("#FFC93C"), _bar.size.y / 2.0)
