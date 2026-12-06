extends Node
## 전역 싱글톤 (Autoload: Global)
## - 게임 목록(허브에 표시될 보드게임들)
## - 설정/기록 저장
## - 화면 전환 페이드

const SAVE_PATH := "user://boardgamemania.cfg"
const HOME_SCENE := "res://scenes/main_menu.tscn"

## 새 게임을 추가하려면 여기에 항목을 하나 더 넣고 available 을 true 로!
var games: Array[Dictionary] = [
	{
		"id": "herochess",
		"title": "히어로 체스",
		"desc": "능력이 다른 영웅 10명으로\n상대 성을 무너뜨려요!",
		"tags": ["1~2인", "전략"],
		"scene": "res://games/herochess/hero_game.tscn",
		"color": Color("#3FA9F5"),
		"icon": "hero",
		"available": true,
	},
	{
		"id": "house",
		"title": "집넓히기",
		"desc": "동그라미·네모·세모 말로\n벽을 세워 내 집을 넓혀요!",
		"tags": ["1~3인", "전략"],
		"scene": "res://games/wall/wall_game.tscn",
		"color": Color("#FF8A65"),
		"icon": "house",
		"available": true,
	},
	{
		"id": "omok",
		"title": "오목",
		"desc": "다섯 알을 먼저\n나란히 놓으면 승리!",
		"tags": ["1~2인", "클래식"],
		"scene": "res://games/omok/omok_game.tscn",
		"color": Color("#9C88FF"),
		"icon": "omok",
		"available": true,
	},
	{
		"id": "reversi",
		"title": "리버시",
		"desc": "상대 돌을 사이에 끼워\n내 색으로 뒤집어요",
		"tags": ["1~2인", "클래식"],
		"scene": "res://games/reversi/reversi_game.tscn",
		"color": Color("#44C47A"),
		"icon": "reversi",
		"available": true,
	},
	{
		"id": "liar",
		"title": "라이어 찾기",
		"desc": "제시어를 모르는 라이어를\n다 같이 찾아내요!",
		"tags": ["3~8인", "파티"],
		"scene": "res://games/liar/liar_game.tscn",
		"color": Color("#26B8C9"),
		"icon": "liar",
		"available": true,
	},
	{
		"id": "davinci",
		"title": "비밀 숫자",
		"desc": "상대의 숨은 숫자 타일을\n추리해서 맞혀요",
		"tags": ["1~4인", "추리"],
		"scene": "res://games/davinci/davinci_game.tscn",
		"color": Color("#5C6BC0"),
		"icon": "davinci",
		"available": true,
	},
	{
		"id": "rummy",
		"title": "타일 러미",
		"desc": "숫자 타일로 묶음을 만들어\n먼저 다 내면 승리!",
		"tags": ["1~4인", "숫자"],
		"scene": "res://games/rummy/rummy_game.tscn",
		"color": Color("#F5A623"),
		"icon": "rummy",
		"available": true,
	},
	{
		"id": "fruitbell",
		"title": "과일 종치기",
		"desc": "같은 과일이 딱 5개면\n누구보다 빨리 종을 쳐요!",
		"tags": ["1~4인", "순발력"],
		"scene": "res://games/fruitbell/fruit_game.tscn",
		"color": Color("#FF6F91"),
		"icon": "fruit",
		"available": true,
	},
	{
		"id": "drawquiz",
		"title": "그림 퀴즈",
		"desc": "그림을 그리고 맞혀요!\n혼자서는 AI 그림 맞히기",
		"tags": ["1~8인", "파티"],
		"scene": "res://games/drawquiz/draw_game.tscn",
		"color": Color("#00B8A9"),
		"icon": "draw",
		"available": true,
	},
	{
		"id": "planetmerge",
		"title": "행성 합치기",
		"desc": "같은 행성을 부딪쳐\n태양까지 키워요!",
		"tags": ["1인", "퍼즐"],
		"scene": "res://games/planetmerge/merge_game.tscn",
		"color": Color("#5B4FC4"),
		"icon": "planet",
		"available": true,
	},
	{
		"id": "bomb10",
		"title": "폭탄 10",
		"desc": "사각형으로 묶어\n합이 10이면 펑!",
		"tags": ["1인", "숫자"],
		"scene": "res://games/bomb10/bomb_game.tscn",
		"color": Color("#FF7A3D"),
		"icon": "bomb",
		"available": true,
	},
	{
		"id": "rhythm",
		"title": "리듬 건반",
		"desc": "피아노 곡에 맞춰\n내려오는 노트를 톡톡!",
		"tags": ["1인", "리듬"],
		"scene": "res://games/rhythm/rhythm_game.tscn",
		"color": Color("#E0559F"),
		"icon": "rhythm",
		"available": true,
		# 최고 기록이 곡마다 · 난이도마다 따로라 카드에는 가장 어려운 난이도의 (모든 곡 가운데) 최고 기록을 보여 줌
		"best_keys": [["best_hard", "어려움"], ["best_normal", "보통"], ["best_easy", "쉬움"]],
	},
]

## 기록 · 설정 파일. 테스트는 use_save_file() 로 다른 파일에 써서 실제 기록을 건드리지 않음
var save_path := SAVE_PATH
var _cfg := ConfigFile.new()
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	_cfg.load(save_path)
	get_tree().root.theme = UIKit.make_theme()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = UIKit.BG_TOP
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


# ── 화면 전환 ──────────────────────────────────────────
func goto_scene(path: String) -> void:
	if _busy or path.is_empty():
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.18)
	await t.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(_fade, "modulate:a", 0.0, 0.25)
	await t2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func go_home() -> void:
	goto_scene(HOME_SCENE)


# ── 설정 / 기록 ────────────────────────────────────────
## 이제부터 path 파일을 기록 · 설정 파일로 씀 (테스트용: 실제 기록 파일은 그대로 둠)
func use_save_file(path: String) -> void:
	save_path = path
	_cfg = ConfigFile.new()
	_cfg.load(path)


func get_setting(game_id: String, key: String, default: Variant) -> Variant:
	return _cfg.get_value("settings_" + game_id, key, default)


func set_setting(game_id: String, key: String, value: Variant) -> void:
	_cfg.set_value("settings_" + game_id, key, value)
	_cfg.save(save_path)


func get_stat(game_id: String, key: String) -> int:
	return int(_cfg.get_value("stats_" + game_id, key, 0))


func add_stat(game_id: String, key: String, amount: int = 1) -> void:
	_cfg.set_value("stats_" + game_id, key, get_stat(game_id, key) + amount)
	_cfg.save(save_path)


## 더하지 않고 값을 그대로 적음 (최고 기록 등)
func set_stat(game_id: String, key: String, value: int) -> void:
	_cfg.set_value("stats_" + game_id, key, value)
	_cfg.save(save_path)


# ── 노치/홈바 안전 영역 (모바일) ───────────────────────
func safe_top() -> int:
	if not OS.has_feature("mobile"):
		return 0
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0
	var vp := get_tree().root.get_visible_rect().size
	return maxi(0, int(safe.position.y * vp.y / float(win.y)))


func safe_bottom() -> int:
	if not OS.has_feature("mobile"):
		return 0
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0
	var vp := get_tree().root.get_visible_rect().size
	return maxi(0, int((win.y - safe.end.y) * vp.y / float(win.y)))
