class_name RhythmLogic
extends RefCounted
## 리듬 건반 규칙: 곡(RhythmSongs 의 곡 파일)의 선율로 노트 차트를 만들고, 누른 시각으로 판정 · 점수 · 콤보를 셈
## 화면 · 소리와 상관없이 시각(곡 시작부터 초)만 받아서 계산함 → 헤드리스 테스트로 그대로 검사
##
## 사용자가 정한 규칙 (2026-12-05)
##  - 레인 6개 (키보드 S D F J K L, 손가락으로 레인을 눌러도 됨)
##  - 난이도 3가지: 쉬움 = 한 박에 1개, 보통 = 반 박에 1개, 어려움 = 모든 음. 최고 기록은 난이도마다 따로
##  - 곡을 고를 수 있음 (2026-12-05 추가). 최고 기록은 곡마다, 난이도마다 따로
##  - 레인: 한 마디 안에서 가장 낮은 음은 S, 가장 높은 음은 L, 그 사이는 음 높이 비율대로
##  - 판정 4단계: 퍼펙트 ±0.04초 · 그레이트 ±0.08초 · 굿 ±0.12초 · 그 밖은 미스
##  - 점수: 모두 퍼펙트면 1,000,000점. 노트마다 같은 몫, 퍼펙트 100% · 그레이트 70% · 굿 30% · 미스 0
##  - 콤보는 점수와 따로 보여 주고 최대 콤보도 기록. 실패 없이 곡 끝까지 연주
##  - 노트 속도는 시작 전에 1~5단계 (기본 3 = 화면 위에서 판정선까지 1초)
## 내가 정한 기본값 (사용자에게 알림)
##  - 한 마디에 한 가지 음만 나오면, 곡 전체 음역에서 그 음이 얼마나 높은지로 레인을 정함
##  - 근처(굿 범위 안)에 노트가 없을 때 누른 것은 아무 일도 없음 (미스 아님)
##  - 퍼펙트 · 그레이트 · 굿은 콤보가 이어지고 미스만 콤보가 끊김
##  - 같은 레인에서 판정 범위 안 노트가 둘이면 먼저 내려온 노트부터

enum Judge { PERFECT, GREAT, GOOD, MISS }

const LANES := 6
const KEYS := ["S", "D", "F", "J", "K", "L"]
const KEYCODES := [KEY_S, KEY_D, KEY_F, KEY_J, KEY_K, KEY_L]
const LEVEL_IDS := ["easy", "normal", "hard"]
const LEVEL_NAMES := ["쉬움", "보통", "어려움"]
const LEVEL_STEP := [4, 2, 1]                 # 노트를 두는 16분음표 칸 간격: 한 박 · 반 박 · 모든 음
const JUDGE_NAMES := ["퍼펙트", "그레이트", "굿", "미스"]
const WINDOW := [0.04, 0.08, 0.12]            # 판정 범위 (± 초): 퍼펙트 · 그레이트 · 굿
const POINTS := [100, 70, 30, 0]              # 노트 한 개 몫에서 받는 비율 (%)
const MAX_SCORE := 1000000
const SPEEDS := [1.6, 1.25, 1.0, 0.8, 0.65]   # 속도 1~5: 노트가 화면 위에서 판정선까지 내려오는 시간 (초)
const DEFAULT_SPEED := 3

var level := 1
var times := PackedFloat64Array()   # 노트마다 판정선에 닿는 시각 (곡 시작부터 초), 빠른 순
var lanes := PackedByteArray()      # 노트마다 레인 (0 = S … 5 = L)
var pitches := PackedInt32Array()   # 노트마다 음 높이 (MIDI 번호)
var results := PackedByteArray()    # 노트마다 판정 결과 (0 = 아직, 1 + Judge)
var counts := [0, 0, 0, 0]          # 판정별 개수
var combo := 0
var max_combo := 0
var points := 0                     # 받은 몫 합 (노트마다 0~100)
var done := 0                       # 판정이 끝난 노트 수
var last_judge := -1
var last_dt := 0.0                  # 마지막으로 친 노트와 어긋난 시간 (+ 늦게, - 일찍)

var _lane_notes: Array = []         # 레인마다 그 레인 노트 번호들 (빠른 순)
var _lane_ptr := PackedInt32Array() # 레인마다 아직 판정 안 된 첫 노트 자리
var _miss_ptr := 0                  # 놓침 검사를 여기부터


## 곡 선율 전체의 레인 (난이도와 상관없이 같은 음은 같은 레인).
## notes: [칸, 음, 시각(1/1000초)] 이 셋씩. bar_start: 첫 온마디가 시작하는 칸 (그 앞 못갖춘마디도 한 마디로 침)
## 돌려주는 값: [[칸, 음, 레인, 시각(초)], ...]
static func song_lanes(notes: PackedInt32Array, bar_slots: int, bar_start: int = 0) -> Array:
	var out: Array = []
	if notes.is_empty():
		return out
	var song_lo := 999
	var song_hi := -1
	for k in range(1, notes.size(), 3):
		song_lo = mini(song_lo, notes[k])
		song_hi = maxi(song_hi, notes[k])
	var k := 0
	while k < notes.size():
		var bar := floori(float(notes[k] - bar_start) / bar_slots)
		var e := k
		var lo := 999
		var hi := -1
		while e < notes.size() and floori(float(notes[e] - bar_start) / bar_slots) == bar:
			lo = mini(lo, notes[e + 1])
			hi = maxi(hi, notes[e + 1])
			e += 3
		for j in range(k, e, 3):
			var p := notes[j + 1]
			var lane: int
			if hi > lo:
				lane = roundi(float(p - lo) * (LANES - 1) / float(hi - lo))
			elif song_hi > song_lo:
				lane = roundi(float(p - song_lo) * (LANES - 1) / float(song_hi - song_lo))
			else:
				lane = (LANES - 1) / 2
			out.append([notes[j], p, lane, notes[j + 2] / 1000.0])
		k = e
	return out


## 차트 만들기. lv: 0 쉬움, 1 보통, 2 어려움. song: 곡 파일 (RhythmSongs.song(i))
func setup(lv: int, song: Variant) -> void:
	setup_notes(lv, song.NOTES, song.BAR_SLOTS, song.BAR_START)


## 차트 만들기 (곡 데이터를 직접 줌). notes: [칸, 음, 시각(1/1000초)] 이 셋씩
func setup_notes(lv: int, notes: PackedInt32Array, bar_slots: int, bar_start: int = 0) -> void:
	level = clampi(lv, 0, LEVEL_STEP.size() - 1)
	var step: int = LEVEL_STEP[level]
	times.clear()
	lanes.clear()
	pitches.clear()
	for n: Array in song_lanes(notes, bar_slots, bar_start):
		if int(n[0]) % step != 0:
			continue
		times.append(float(n[3]))
		pitches.append(int(n[1]))
		lanes.append(int(n[2]))
	reset()


## 같은 차트로 처음부터
func reset() -> void:
	results.resize(times.size())
	results.fill(0)
	counts = [0, 0, 0, 0]
	combo = 0
	max_combo = 0
	points = 0
	done = 0
	last_judge = -1
	last_dt = 0.0
	_miss_ptr = 0
	_lane_notes.clear()
	for l in LANES:
		_lane_notes.append([])
	for i in times.size():
		(_lane_notes[lanes[i]] as Array).append(i)
	_lane_ptr.resize(LANES)
	_lane_ptr.fill(0)


func count() -> int:
	return times.size()


func finished() -> bool:
	return done >= times.size()


func is_judged(i: int) -> bool:
	return results[i] != 0


## 노트 i 의 판정 (-1 = 아직)
func result_of(i: int) -> int:
	return int(results[i]) - 1


## 지금까지 점수 (모두 퍼펙트면 MAX_SCORE)
func score() -> int:
	if times.is_empty():
		return 0
	return MAX_SCORE * points / (100 * times.size())


func full_combo() -> bool:
	return finished() and counts[Judge.MISS] == 0


func all_perfect() -> bool:
	return finished() and counts[Judge.PERFECT] == times.size()


## 어긋난 시간 → 판정 (굿 범위 밖이면 -1)
static func judge_of(dt: float) -> int:
	var a := absf(dt)
	for j in WINDOW.size():
		if a <= WINDOW[j] + 1e-9:
			return j
	return -1


## 레인을 누름 (t: 누른 시각). 판정한 노트 번호를 돌려줌 (-1 = 근처에 노트가 없어 아무 일도 없음)
func press(lane: int, t: float) -> int:
	if lane < 0 or lane >= LANES:
		return -1
	update(t)
	var list: Array = _lane_notes[lane]
	var ptr := _lane_ptr[lane]
	while ptr < list.size() and results[list[ptr]] != 0:
		ptr += 1
	_lane_ptr[lane] = ptr
	if ptr >= list.size():
		return -1
	var i: int = list[ptr]
	var dt := t - times[i]
	var j := judge_of(dt)
	if j < 0:
		return -1        # 아직 멀리 있는 노트 (지나간 노트는 update 가 이미 미스로 처리함)
	last_dt = dt
	_judge(i, j)
	return i


## 시각 t 까지 굿 범위를 지나도록 안 친 노트를 미스로. 이번에 미스가 된 노트 번호들
func update(t: float) -> PackedInt32Array:
	var missed := PackedInt32Array()
	var i := _miss_ptr
	while i < times.size() and t - times[i] > WINDOW[Judge.GOOD]:
		if results[i] == 0:
			_judge(i, Judge.MISS)
			missed.append(i)
		i += 1
	while _miss_ptr < times.size() and results[_miss_ptr] != 0:
		_miss_ptr += 1
	return missed


func _judge(i: int, j: int) -> void:
	results[i] = j + 1
	counts[j] += 1
	points += POINTS[j]
	done += 1
	last_judge = j
	if j == Judge.MISS:
		combo = 0
	else:
		combo += 1
		max_combo = maxi(max_combo, combo)


## 노트가 내려오는 시간 (속도 1~5)
static func travel_time(speed: int) -> float:
	return SPEEDS[clampi(speed, 1, SPEEDS.size()) - 1]


## 1234567 → "1,234,567"
static func comma(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
