class_name RhythmSongs
extends RefCounted
## 리듬 건반 곡 목록. 곡 파일(songs/<곡>.gd · <곡>.wav)은 tools/make_song.py 가 MIDI 음표로 만들어요.
## 곡 파일마다 ID · TITLE · COMPOSER · CREDIT · AUDIO · BEAT_SLOTS · BAR_SLOTS · BAR_START(첫 온마디 칸) · LENGTH ·
## NOTES([16분음표 칸, 음 높이, 시각(1/1000초)] 이 셋씩) 가 있어요.
## 기록 이름: best_<곡>_<난이도> · combo_<곡>_<난이도> (곡마다, 난이도마다 따로).
## best_<난이도> 는 모든 곡 가운데 가장 높은 점수 (메뉴 카드에 보여 줌).

const LIST := [
	preload("res://games/rhythm/songs/bee.gd"),
	preload("res://games/rhythm/songs/mountain.gd"),
	preload("res://games/rhythm/songs/turkish.gd"),
]


static func count() -> int:
	return LIST.size()


## 곡 스크립트 (상수 TITLE · NOTES … 를 읽을 수 있음)
static func song(i: int) -> Variant:
	return LIST[clampi(i, 0, LIST.size() - 1)]


static func index_of(id: String) -> int:
	for i in LIST.size():
		if song(i).ID == id:
			return i
	return -1


## kind: "best" 또는 "combo"
static func stat_key(kind: String, song_i: int, lv: int) -> String:
	return "%s_%s_%s" % [kind, song(song_i).ID, RhythmLogic.LEVEL_IDS[lv]]


## 1:54 처럼 (판 위 남은 시간과 같게 올림)
static func length_text(song_i: int) -> String:
	var sec := ceili(song(song_i).LENGTH)
	return "%d:%02d" % [sec / 60, sec % 60]
