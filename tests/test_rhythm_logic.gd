extends SceneTree
## 리듬 건반 헤드리스 테스트 (곡 두 개의 데이터 · 차트 · 레인 · 판정 · 점수 · 콤보 · 판 입력 · 게임 화면 흐름)
## 실행: Godot_console.exe --headless --path . -s res://tests/test_rhythm_logic.gd --fixed-fps 60
## 게임 화면 흐름 검사가 기록을 저장하므로 빈 시험용 파일(TEST_SAVE)에 쓰고 끝나면 지움. 진짜 저장 파일은 그대로

const J := RhythmLogic.Judge
const TEST_SAVE := "user://_test_rhythm.cfg"
var _fail := 0


func _initialize() -> void:
	_test_song_data()
	_test_levels()
	_test_song_lanes()
	_test_lane_rule_on_song()
	_test_judge_windows()
	_test_press_and_miss()
	_test_same_lane_order()
	_test_score()
	_test_perfect_runs()
	_then_screens()


## 판 · 게임 화면은 트리가 준비되고 자동 로드(Global)가 붙은 뒤에 검사해야 해서 몇 프레임 기다림
func _then_screens() -> void:
	for k in 3:
		await process_frame
	# 게임 화면이 기록 · 설정을 저장하므로, 실제 기록 파일 대신 빈 시험용 파일을 씀 (끝나면 지움)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	root.get_node("Global").use_save_file(TEST_SAVE)
	_test_board_input()
	_test_game_flow()
	for k in 6:   # 오디오 서버가 멈춘 재생을 놓아줄 때까지 (바로 끄면 음원이 새는 것처럼 보임). 헤드리스는 프레임이 실제 시간보다 빨리 돌아 실제로 기다림
		OS.delay_msec(50)
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("RESULT: ", "ALL PASSED" if _fail == 0 else "%d FAILED" % _fail)
	quit(1 if _fail > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail += 1
		print("  FAIL: ", msg)


## 시험용 차트: notes = [[시각, 레인], ...]
func _chart(notes: Array) -> RhythmLogic:
	var L := RhythmLogic.new()
	for n: Array in notes:
		L.times.append(float(n[0]))
		L.lanes.append(int(n[1]))
		L.pitches.append(60)
	L.reset()
	return L


# ══════════════════════════════════════════════════════
#  곡 데이터
# ══════════════════════════════════════════════════════
## 곡 파일의 노트를 [[칸, 음, 시각(ms)], ...] 로
func _triples(song: Variant) -> Array:
	var N: PackedInt32Array = song.NOTES
	var out: Array = []
	for k in range(0, N.size(), 3):
		out.append([N[k], N[k + 1], N[k + 2]])
	return out


func _test_song_data() -> void:
	_check(RhythmSongs.count() == 3, "three songs (%d)" % RhythmSongs.count())
	_check(RhythmSongs.index_of("bee") == 0 and RhythmSongs.index_of("mountain") == 1 and RhythmSongs.index_of("turkish") == 2
		and RhythmSongs.index_of("x") == -1, "index_of")
	_check(RhythmSongs.stat_key("best", 1, 2) == "best_mountain_hard", "record key per song and level")
	for i in RhythmSongs.count():
		var s: Variant = RhythmSongs.song(i)
		var name: String = s.ID
		var N: PackedInt32Array = s.NOTES
		_check(N.size() % 3 == 0, "%s: notes come in [slot, pitch, ms] triples" % name)
		_check(s.AUDIO == "res://games/rhythm/songs/%s.wav" % name and s.BEAT_SLOTS == 4, "%s: audio path, 4 slots a beat" % name)
		var t := _triples(s)
		var sorted := true
		var in_range := true
		for k in t.size():
			if k > 0 and (t[k][0] <= t[k - 1][0] or t[k][2] <= t[k - 1][2]):
				sorted = false
			if t[k][1] < 21 or t[k][1] > 108:
				in_range = false
		_check(sorted, "%s: one note per 16th slot, slots and times in order" % name)
		_check(in_range, "%s: pitches on the piano" % name)
		var last_t: float = t[t.size() - 1][2] / 1000.0
		_check(last_t < s.LENGTH and s.LENGTH < last_t + 8.0, "%s: last note %.2f s inside the %.2f s audio" % [name, last_t, s.LENGTH])
		var stream := load(s.AUDIO) as AudioStream
		_check(stream != null, "%s: audio loads" % name)
		if stream != null:
			_check(absf(stream.get_length() - s.LENGTH) < 0.05, "%s: audio length %.2f = LENGTH" % [name, stream.get_length()])

	# 왕벌의 비행: 2/4박, 4분음표 = 120 → 16분음표 한 칸 = 0.125초
	var bee := _triples(RhythmSongs.song(0))
	_check(bee.size() == 876 and RhythmSongs.song(0).BAR_SLOTS == 8, "bee: 876 notes, 8 slots a bar (%d)" % bee.size())
	var on_grid := true
	for n: Array in bee:
		if n[2] != n[0] * 125:
			on_grid = false
	_check(on_grid, "bee: time = slot x 0.125 s")
	# 첫 마디: A6 에서 반음씩 내려오는 벌 소리 (A6 G#6 G6 F#6 G6 F#6 F6 E6)
	var first := []
	for k in 8:
		first.append(bee[k][1])
	_check(first == [93, 92, 91, 90, 91, 90, 89, 88], "bee: opening bar %s" % [first])

	# 산왕의 궁전에서: 4/4박, 4분음표 = 138 → 50마디(칸 784)부터 154
	var mt := _triples(RhythmSongs.song(1))
	_check(mt.size() == 502 and RhythmSongs.song(1).BAR_SLOTS == 16, "mountain: 502 notes, 16 slots a bar (%d)" % mt.size())
	var theme := []
	for k in range(1, 8):
		theme.append(mt[k][1])
	_check(theme == [35, 37, 38, 40, 42, 38, 42], "mountain: theme B C# D E F# D F# (%s)" % [theme])
	var tempo_ok := true
	var late := 0
	for n: Array in mt:
		var slot: int = n[0]
		var expect := slot * 60000.0 / 138.0 / 4.0 if slot < 784 else 784 * 60000.0 / 138.0 / 4.0 + (slot - 784) * 60000.0 / 154.0 / 4.0
		var d: float = n[2] - expect
		if d > 1.0:
			late += 1          # 꾸밈음 뒤라 조금 늦게 울리는 화음: 노트도 실제로 울리는 시각에
			if d > 70.0:
				tempo_ok = false
		elif d < -1.0:
			tempo_ok = false
	_check(tempo_ok and late == 4, "mountain: times follow the tempo change; 4 chords after grace notes sit where they sound (%d)" % late)

	# 터키 행진곡: 2/4박, 4분음표 = 120 (MIDI 에 빠르기가 없어 정함), 한 박짜리 못갖춘마디로 시작
	var tk := _triples(RhythmSongs.song(2))
	var tks: Variant = RhythmSongs.song(2)
	_check(tk.size() == 607 and tks.BAR_SLOTS == 8 and tks.BAR_START == 4, "turkish: 607 notes, 8 slots a bar, first full bar at slot 4 (%d)" % tk.size())
	var tk_grid := true
	for n: Array in tk:
		if n[2] != n[0] * 125:
			tk_grid = false
	_check(tk_grid, "turkish: time = slot x 0.125 s")
	var opening := []
	for k in 10:
		opening.append(tk[k][1])
	_check(opening == [71, 69, 68, 69, 72, 74, 72, 71, 72, 76], "turkish: B A G# A | C, D C B C | E (%s)" % [opening])


func _test_levels() -> void:
	for si in RhythmSongs.count():
		var song: Variant = RhythmSongs.song(si)
		var t := _triples(song)
		var charts := []
		for lv in 3:
			var L := RhythmLogic.new()
			L.setup(lv, song)
			charts.append(L)
		var hard: RhythmLogic = charts[2]
		_check(hard.count() == t.size(), "%s hard = every melody note (%d)" % [song.ID, hard.count()])
		var lane_of := {}
		var slot_of := {}
		for k in t.size():
			lane_of[snappedf(hard.times[k], 0.001)] = hard.lanes[k]
			slot_of[snappedf(t[k][2] / 1000.0, 0.001)] = t[k][0]
		for lv in 2:
			var L: RhythmLogic = charts[lv]
			var step: int = RhythmLogic.LEVEL_STEP[lv]
			var ok := true
			var same_lane := true
			for i in L.count():
				if int(slot_of.get(snappedf(L.times[i], 0.001), 1)) % step != 0:
					ok = false
				if lane_of.get(snappedf(L.times[i], 0.001), -1) != L.lanes[i]:
					same_lane = false
			_check(ok, "%s %s: notes only every %d slots" % [song.ID, RhythmLogic.LEVEL_NAMES[lv], step])
			_check(same_lane, "%s %s: the same note sits in the same lane as on hard" % [song.ID, RhythmLogic.LEVEL_NAMES[lv]])
			# 그 칸에 선율 음이 있으면 빠짐없이 들어감
			var expect := 0
			for n: Array in t:
				if int(n[0]) % step == 0:
					expect += 1
			_check(L.count() == expect, "%s %s: %d notes (expected %d)" % [song.ID, RhythmLogic.LEVEL_NAMES[lv], L.count(), expect])
		var easy: RhythmLogic = charts[0]
		var normal: RhythmLogic = charts[1]
		_check(easy.count() < normal.count() and normal.count() <= hard.count(), "%s: easy %d < normal %d <= hard %d" % [
			song.ID, easy.count(), normal.count(), hard.count()])
		print("  %s notes: easy %d, normal %d, hard %d; per second %.1f / %.1f / %.1f" % [song.ID, easy.count(), normal.count(),
			hard.count(), easy.count() / song.LENGTH, normal.count() / song.LENGTH, hard.count() / song.LENGTH])
	# 산왕의 궁전에서는 선율이 8분음표보다 잘게 쪼개지지 않아 보통 = 어려움
	var m := RhythmLogic.new()
	m.setup(1, RhythmSongs.song(1))
	var mh := RhythmLogic.new()
	mh.setup(2, RhythmSongs.song(1))
	_check(m.count() == mh.count(), "mountain: normal = hard (melody never faster than half a beat)")


func _test_song_lanes() -> void:
	# 마디 1 (칸 0~7): 60 61 62 65 → 가장 낮은 음 S(0), 가장 높은 음 L(5), 사이는 비율대로
	# 마디 2 (칸 8~15): 70 만 두 번 → 곡 전체 음역 60~80 에서의 자리: (70-60)/(80-60)*5 = 2.5 → 3
	# 마디 3: 80, 60 → 60 은 S, 80 은 L
	var notes := PackedInt32Array([0, 60, 0, 1, 61, 125, 2, 62, 250, 6, 65, 750, 8, 70, 1000, 12, 70, 1500, 16, 80, 2000, 20, 60, 2600])
	var out := RhythmLogic.song_lanes(notes, 8)
	var lanes := []
	for n: Array in out:
		lanes.append(n[2])
	_check(lanes == [0, 1, 2, 5, 3, 3, 5, 0], "bar lowest = S, highest = L, single-pitch bar by song range: %s" % [lanes])
	_check(is_equal_approx(out[7][3], 2.6), "note time comes from the ms field (%.3f)" % out[7][3])
	var L := RhythmLogic.new()
	L.setup_notes(2, notes, 8)
	_check(L.count() == 8 and is_equal_approx(L.times[3], 0.75), "setup_notes uses the times")
	# 못갖춘마디: 칸 0~3 은 앞 마디, 칸 4 부터 첫 온마디 (bar_start = 4)
	var up := PackedInt32Array([0, 60, 0, 2, 62, 250, 4, 64, 500, 6, 70, 750])
	var with_pickup := []
	for n: Array in RhythmLogic.song_lanes(up, 8, 4):
		with_pickup.append(n[2])
	var without := []
	for n: Array in RhythmLogic.song_lanes(up, 8):
		without.append(n[2])
	_check(with_pickup == [0, 5, 0, 5] and without == [0, 1, 2, 5], "pickup bar is its own bar (%s / %s)" % [with_pickup, without])


func _test_lane_rule_on_song() -> void:
	for si in RhythmSongs.count():
		var song: Variant = RhythmSongs.song(si)
		var out := RhythmLogic.song_lanes(song.NOTES, song.BAR_SLOTS, song.BAR_START)
		var ok := true
		var bars := {}
		for n: Array in out:
			var bar := floori(float(int(n[0]) - int(song.BAR_START)) / int(song.BAR_SLOTS))
			if not bars.has(bar):
				bars[bar] = []
			bars[bar].append(n)
		var multi := 0
		for bar: int in bars:
			var ns: Array = bars[bar]
			var lo := 999
			var hi := -1
			for n: Array in ns:
				lo = mini(lo, n[1])
				hi = maxi(hi, n[1])
			if hi == lo:
				continue
			multi += 1
			for n: Array in ns:
				if n[1] == lo and n[2] != 0:
					ok = false
				if n[1] == hi and n[2] != RhythmLogic.LANES - 1:
					ok = false
			# 높은 음일수록 오른쪽 (같거나)
			for a: Array in ns:
				for b: Array in ns:
					if a[1] < b[1] and a[2] > b[2]:
						ok = false
		_check(ok, "%s: every bar: lowest note in S, highest in L, higher never left of lower (%d bars)" % [song.ID, multi])
	# 왕벌의 비행 첫 마디 (A6 → E6): 가장 높은 A6 는 L, 가장 낮은 E6 은 S
	var bee := RhythmLogic.song_lanes(RhythmSongs.song(0).NOTES, 8)
	_check(bee[0][2] == 5 and bee[7][2] == 0, "bee: opening bar runs from L down to S")


# ══════════════════════════════════════════════════════
#  판정 · 점수 · 콤보
# ══════════════════════════════════════════════════════
func _test_judge_windows() -> void:
	_check(RhythmLogic.judge_of(0.0) == J.PERFECT, "0 = perfect")
	_check(RhythmLogic.judge_of(0.04) == J.PERFECT and RhythmLogic.judge_of(-0.04) == J.PERFECT, "±0.04 = perfect")
	_check(RhythmLogic.judge_of(0.041) == J.GREAT and RhythmLogic.judge_of(-0.08) == J.GREAT, "0.041 / -0.08 = great")
	_check(RhythmLogic.judge_of(0.081) == J.GOOD and RhythmLogic.judge_of(-0.12) == J.GOOD, "0.081 / -0.12 = good")
	_check(RhythmLogic.judge_of(0.121) == -1 and RhythmLogic.judge_of(-0.121) == -1, "beyond 0.12 = no hit")
	_check(RhythmLogic.travel_time(3) == 1.0, "speed 3 = 1 s from the top to the line")
	_check(RhythmLogic.travel_time(1) > RhythmLogic.travel_time(2) and RhythmLogic.travel_time(4) > RhythmLogic.travel_time(5), "higher speed = faster")


func _test_press_and_miss() -> void:
	var L := _chart([[1.0, 0], [1.0, 5], [2.0, 0], [3.0, 2]])
	_check(L.press(0, 0.85) == -1 and L.done == 0, "pressing 0.15 s early does nothing (no miss)")
	_check(L.press(3, 1.0) == -1, "pressing an empty lane does nothing")
	_check(L.press(0, 0.97) == 0 and L.result_of(0) == J.PERFECT, "0.03 s early = perfect")
	_check(L.press(5, 1.1) == 1 and L.result_of(1) == J.GOOD, "0.1 s late = good")
	_check(L.combo == 2 and L.max_combo == 2, "combo 2")
	_check(L.press(0, 1.5) == -1, "next note in lane 0 is still far")
	var missed := L.update(2.2)
	_check(missed == PackedInt32Array([2]) and L.result_of(2) == J.MISS, "a note not hit 0.12 s after the line is a miss")
	_check(L.combo == 0 and L.max_combo == 2, "miss breaks the combo, max stays")
	# 지나간 노트를 늦게 누르면: 그 노트는 미스가 되고, 누른 것은 아무 일도 없음
	_check(L.press(2, 3.13) == -1, "0.13 s late = not a hit")
	_check(L.result_of(3) == J.MISS and L.finished(), "the passed note is a miss; all judged")
	_check(L.counts == [1, 0, 1, 2], "counts %s" % [L.counts])


func _test_same_lane_order() -> void:
	# 어려움의 같은 음 되풀이: 같은 레인에 0.125초 간격
	var L := _chart([[1.0, 2], [1.125, 2], [1.25, 2]])
	_check(L.press(2, 1.06) == 0 and L.result_of(0) == J.GREAT, "first press takes the first note (great)")
	_check(L.press(2, 1.1) == 1 and L.result_of(1) == J.PERFECT, "second press takes the second (perfect)")
	# 첫 노트를 건너뛰고 셋째 노트 때 누르면 앞 노트들은 미스, 셋째를 침
	var M := _chart([[1.0, 2], [1.125, 2], [1.25, 2]])
	_check(M.press(2, 1.26) == 2, "late press takes the third note")
	_check(M.result_of(0) == J.MISS and M.result_of(1) == J.MISS and M.result_of(2) == J.PERFECT,
		"the two passed notes (0.26, 0.135 s late) are misses, the third perfect")
	# 둘째 노트 때 (첫 노트에서 0.1초 늦게) 누르면 첫 노트가 굿 (먼저 내려온 노트부터)
	var K := _chart([[1.0, 2], [1.125, 2]])
	_check(K.press(2, 1.1) == 0 and K.result_of(0) == J.GOOD and K.result_of(1) == -1, "both in range: the earlier note first")


func _test_score() -> void:
	var L := _chart([[1.0, 0], [2.0, 1], [3.0, 2]])
	L.press(0, 1.0)
	L.press(1, 2.07)
	L.update(4.0)
	_check(L.counts == [1, 1, 0, 1], "perfect, great, miss")
	_check(L.score() == 1000000 * 170 / 300, "score = 1,000,000 x (100 + 70 + 0) / 300 = %d" % L.score())
	_check(not L.full_combo() and not L.all_perfect(), "not a full combo")
	var G := _chart([[1.0, 0], [2.0, 1]])
	G.press(0, 1.1)
	G.press(1, 2.0)
	_check(G.score() == 1000000 * 130 / 200 and G.full_combo() and not G.all_perfect(), "good + perfect = full combo, 650,000")
	_check(RhythmLogic.comma(1000000) == "1,000,000" and RhythmLogic.comma(5) == "5" and RhythmLogic.comma(12345) == "12,345", "comma format")


func _test_perfect_runs() -> void:
	for si in RhythmSongs.count():
		var song: Variant = RhythmSongs.song(si)
		for lv in 3:
			var L := RhythmLogic.new()
			L.setup(lv, song)
			var rng := RandomNumberGenerator.new()
			rng.seed = 11 + lv
			var ok := true
			for i in L.count():
				var t := L.times[i] + rng.randf_range(-0.035, 0.035)
				if L.press(L.lanes[i], t) != i:
					ok = false
			L.update(song.LENGTH + 1.0)
			_check(ok and L.all_perfect() and L.score() == RhythmLogic.MAX_SCORE and L.max_combo == L.count(),
				"%s %s: hitting every note within ±0.035 s = all perfect, 1,000,000, combo %d" % [song.ID, RhythmLogic.LEVEL_NAMES[lv], L.max_combo])
	# 아무것도 안 치면 모두 미스, 0점
	var Z := RhythmLogic.new()
	Z.setup(1, RhythmSongs.song(0))
	Z.update(RhythmSongs.song(0).LENGTH + 1.0)
	_check(Z.finished() and Z.score() == 0 and Z.counts[J.MISS] == Z.count() and Z.max_combo == 0, "no presses: all miss, 0 points")


# ══════════════════════════════════════════════════════
#  판 입력 (키보드 · 손가락)
# ══════════════════════════════════════════════════════
var _now := 0.0
var _judged: Array = []


func _make_board(L: RhythmLogic) -> RhythmBoard:
	var b := RhythmBoard.new()
	b.size = Vector2(672, 1000)
	root.add_child(b)
	var atlas := SpriteAtlas.new()
	root.add_child(atlas)
	b.setup(L, atlas, 1.0)
	b.time_source = func() -> float: return _now
	b.set_input(true)
	b.judged.connect(func(i: int) -> void: _judged.append(i))
	return b


func _key(b: RhythmBoard, code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	b._input(e)


func _touch(b: RhythmBoard, index: int, lane: int, down: bool, y: float = 500.0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = Vector2((lane + 0.5) * b.lane_w, y)
	b._input(e)


func _test_board_input() -> void:
	var L := _chart([[1.0, 0], [1.0, 5], [2.0, 2], [2.0, 3], [3.0, 1], [4.0, 4]])
	var b := _make_board(L)
	_check(is_equal_approx(b.lane_w, 112.0), "6 lanes of 112 px on a 672 px board")
	_check(b.judge_y < b.key_rect.position.y and b.key_rect.end.y <= b.size.y + 0.01, "judgment line above the keys")
	# 키보드: S 와 L 을 같이
	_now = 1.01
	_key(b, KEY_S, true)
	_key(b, KEY_L, true)
	_check(L.result_of(0) == J.PERFECT and L.result_of(1) == J.PERFECT, "S and L hit lanes 0 and 5")
	_check(_judged == [0, 1], "judged signal for both")
	_check(b._glows[0].visible and b._beams[5].visible, "pressed keys light up")
	_key(b, KEY_S, false)
	_key(b, KEY_L, false)
	_check(not b._glows[0].visible, "released key goes dark")
	# 꾹 누르고 있으면 (키 반복) 다시 치지 않음
	var echo := InputEventKey.new()
	echo.physical_keycode = KEY_F
	echo.pressed = true
	echo.echo = true
	_now = 2.0
	b._input(echo)
	_check(L.result_of(2) == -1, "key repeat does not count as a press")
	# 손가락 두 개 (F, J 레인)
	_touch(b, 0, 2, true)
	_touch(b, 1, 3, true, 980.0)   # 건반 위를 눌러도 그 레인
	_check(L.result_of(2) == J.PERFECT and L.result_of(3) == J.PERFECT, "two fingers on lanes 2 and 3")
	_touch(b, 0, 2, false)
	_touch(b, 1, 3, false)
	# 손가락에서 흉내 낸 마우스 눌림은 무시 (두 번 치지 않게)
	_now = 3.0
	var fake := InputEventMouseButton.new()
	fake.button_index = MOUSE_BUTTON_LEFT
	fake.pressed = true
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.position = Vector2(1.5 * b.lane_w, 500)
	b._input(fake)
	_check(L.result_of(4) == -1, "mouse emulated from touch is ignored")
	# 진짜 마우스는 됨 (PC)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = Vector2(1.5 * b.lane_w, 500)
	b._input(mouse)
	_check(L.result_of(4) == J.PERFECT, "a real mouse click hits lane 1")
	# 입력을 끄면 (팝업) 아무것도 안 됨
	b.set_input(false)
	_now = 4.0
	_key(b, KEY_K, true)
	_check(L.result_of(4 + 1) == -1, "no input while disabled")
	# 화면: 노트가 판정선 위에서 내려옴
	b.set_input(true)
	b.update_view(3.5, 0.016)
	_check(b._active.has(5) and absf(b.note_y(5) - b.judge_y * 0.5) < 0.01, "note 0.5 s away is halfway down at speed 3")
	b.update_view(4.2, 0.016)
	_check(L.result_of(5) == J.MISS and _judged.has(5), "a passed note is reported as a miss")
	root.remove_child(b)
	b.free()


# ══════════════════════════════════════════════════════
#  게임 화면: 곡 목록 → 설정 → 시작 → 치기 → 멈춤 · 이어 하기 → 결과 · 기록
# ══════════════════════════════════════════════════════
## overlay 안의 글자들 (곡 카드 내용 확인용)
func _texts(n: Node) -> Array:
	var out: Array = []
	if n is Label:
		out.append((n as Label).text)
	for c in n.get_children():
		out.append_array(_texts(c))
	return out


func _test_game_flow() -> void:
	var gl := root.get_node("Global")
	# 곡마다 기록을 두기 전의 기록 (왕벌의 비행 하나뿐일 때) → 왕벌의 비행 기록으로 옮겨짐
	gl.set_stat("rhythm", "best_hard", 123456)
	gl.set_stat("rhythm", "combo_hard", 77)
	var g = (load("res://games/rhythm/rhythm_game.tscn") as PackedScene).instantiate()   # 타입을 적으면 Global 이 붙기 전에 컴파일됨
	root.add_child(g)
	_check(gl.get_stat("rhythm", "best_bee_hard") == 123456 and gl.get_stat("rhythm", "combo_bee_hard") == 77, "old records move to the bee")
	_check(int(gl.get_setting("rhythm", "records_by_song", 0)) == 1, "records moved only once")
	_check(g._overlay_kind == "songs", "opens with the song list")
	var texts := _texts(g.overlay)
	_check(texts.has("왕벌의 비행") and texts.has("산왕의 궁전에서") and texts.has("터키 행진곡"), "all songs listed")
	_check(texts.has("최고 어려움 123,456점") and texts.has("아직 기록 없음"), "cards show each song's best (%s)" % [texts])
	# 곡 목록 → 게임 방법 → 곡 목록
	g._rules_from_songs = true
	g.show_rules(false)
	g._close_rules()
	_check(g._overlay_kind == "songs", "rules opened from the list go back to the list")
	# 산왕의 궁전에서 고르기 → 설정
	g._pick_song(1)
	_check(g._overlay_kind == "setup" and g._song == 1, "picking a song opens the setup")
	_check(_texts(g.overlay).has("「산왕의 궁전에서」"), "setup title is the song")
	_check((g.player.stream as AudioStream).resource_path == "res://games/rhythm/songs/mountain.wav", "the song's audio is loaded")
	_check(g._song_label.text == "산왕의 궁전에서", "song name on the progress bar")
	_check(not g.board.show_bee, "no bee on the board for the mountain king")
	# 설정 → 게임 방법 → 설정, 뒤로 가기 → 곡 목록
	g.show_rules(true)
	g._close_rules()
	_check(g._overlay_kind == "setup", "rules opened from the setup go back to the setup")
	g._on_back()
	_check(g._overlay_kind == "songs", "back from the setup = song list")
	g._pick_song(1)
	g._level = 0
	g._speed = 3
	g._start_game()
	_check(g._overlay_kind == "" and g._running and g.logic.level == 0, "start on easy")
	_check(g.logic.count() == 304, "mountain easy chart (%d notes)" % g.logic.count())
	_check(str(gl.get_setting("rhythm", "song", "")) == "mountain", "chosen song remembered")
	_check(g._clock < 0.0, "notes fall before the music starts")
	# 곡 시작: 시각이 0 을 넘으면 음악이 나옴
	g._clock = 0.5
	g._clock_us = Time.get_ticks_usec()
	g._process(0.016)
	_check(g._audio_started and g.player.playing, "music plays after time 0")
	# 첫 노트를 정확히 침 (S D F J K L 중 그 레인 키)
	var L: RhythmLogic = g.logic
	var i := 0
	while i < L.count() and L.times[i] < 1.0:
		i += 1
	g._ticking = false               # 시각을 멈춰 누른 순간을 정확히
	g._clock = L.times[i]
	var e := InputEventKey.new()
	e.physical_keycode = RhythmLogic.KEYCODES[L.lanes[i]]
	e.pressed = true
	g.board._input(e)
	_check(L.result_of(i) == J.PERFECT, "key press on time = perfect (note %d at %.2f)" % [i, L.times[i]])
	e.pressed = false
	g.board._input(e)
	g._ticking = true
	g._clock_us = Time.get_ticks_usec()
	# 게임 방법 팝업 → 음악 · 시각 멈춤
	g.show_rules(false)
	g._process(0.016)
	var stopped_at: float = g._clock
	_check(g._paused and g.player.stream_paused and not g.board.input_enabled, "popup pauses music and input")
	g._process(0.5)
	_check(g._clock == stopped_at, "time stands still while paused")
	g._close_rules()
	_check(g._overlay_kind == "", "rules opened in the game just close")
	g._process(0.016)
	_check(g._paused and g._resume_left > 0.0 and g.board._center_label.text == "3", "closing starts 3-2-1")
	_check(not g.board._combo_label.visible and not g.board._judge_label.visible, "combo / judge text hidden under the count")
	g._process(1.0)
	_check(g.board._center_label.text == "2" or g.board._center_label.text == "1", "counting down (%s)" % g.board._center_label.text)
	g._process(1.0)
	_check(not g._paused and not g.player.stream_paused and g.board.input_enabled, "resumed after the count")
	_check(g.board._combo_label.visible and g.board._judge_label.visible, "combo / judge text back after the count")
	# 곡 끝까지: 남은 노트는 놓침 → 결과 팝업, 기록 저장 (음원 위치로 시각을 되돌리지 않게 음악은 멈춤)
	g.player.stop()
	g._clock = RhythmSongs.song(1).LENGTH + 0.1
	g._clock_us = Time.get_ticks_usec()
	g._process(0.016)
	_check(not g._running and L.finished(), "song over")
	g._process(1.1)
	_check(g._overlay_kind == "result", "result popup")
	_check(gl.get_stat("rhythm", "best_mountain_easy") == L.score() and L.score() > 0, "best score saved per song and level (%d)" % L.score())
	_check(gl.get_stat("rhythm", "combo_mountain_easy") >= 1, "max combo saved")
	_check(gl.get_stat("rhythm", "best_bee_easy") == 0, "other song's record untouched")
	_check(gl.get_stat("rhythm", "best_easy") == L.score(), "menu card record = best over all songs")
	_check(gl.get_stat("rhythm", "played") >= 1, "play counted")
	# 결과 → 설정 바꾸기 (같은 곡) → 다른 곡 → 왕벌의 비행
	g.show_setup()
	_check(g._overlay_kind == "setup" and g._song == 1, "change settings keeps the song")
	g.show_songs()
	_check(_texts(g.overlay).has("최고 쉬움 %s점" % RhythmLogic.comma(L.score())), "the list shows the new record")
	g._pick_song(0)
	_check((g.player.stream as AudioStream).resource_path == "res://games/rhythm/songs/bee.wav" and g.logic.count() == 223,
		"switching back loads the bee (%d notes on easy)" % g.logic.count())
	_check(g.board.show_bee, "the bee flies again for the bee")
	root.remove_child(g)
	g.free()
