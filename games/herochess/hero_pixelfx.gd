class_name HeroPixelFx
extends RefCounted
## pixelfx(https://github.com/patch-gg/pixelfx, MIT) 도트 효과 시트를 한 장면씩 그림. 고지: pixelfx/NOTICE.md
## 효과마다 색 층(<이름>.png)과 빛 층(<이름>_glow.png, 빛 세기를 알파로 바꾼 색) 두 장. 시트 정보는 HeroPixelFxData.
## 그림은 판을 만들 때 warm() 이 뒤에서(다른 스레드) 미리 불러 둠: 게임 중 효과가 처음 나올 때 불러오느라 멈칫하지 않게.
## 점이 또렷하게 보이도록 그리는 층은 texture_filter = NEAREST 로 둠

const DIR := "res://games/herochess/pixelfx/"

static var _tex := {}   # 이름 -> [색, 빛]
static var _warming := false


## 모든 효과 그림을 뒤에서 불러오기 시작 (한 번만). 다 오기 전에 쓰면 그 그림만 기다렸다 받음
static func warm() -> void:
	if _warming:
		return
	_warming = true
	for name: String in HeroPixelFxData.DATA:
		for path in _paths(name):
			ResourceLoader.load_threaded_request(path)


static func _paths(name: String) -> Array:
	return [DIR + name + ".png", DIR + name + "_glow.png"]


static func _take(path: String) -> Texture2D:
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var r := ResourceLoader.load_threaded_get(path)
		if r is Texture2D:
			return r
	return load(path)


static func has(name: String) -> bool:
	return HeroPixelFxData.DATA.has(name)


## 한 번 다 보여 주는 데 걸리는 시간 (초, 빠르기 1 기준)
static func length(name: String) -> float:
	var d: Dictionary = HeroPixelFxData.DATA[name]
	return float(d["n"]) / float(d["fps"])


static func is_loop(name: String) -> bool:
	return bool(HeroPixelFxData.DATA[name]["loop"])


static func _textures(name: String) -> Array:
	if not _tex.has(name):
		var p := _paths(name)
		_tex[name] = [_take(p[0]), _take(p[1])]
	return _tex[name]


## 효과 name 을 t 초째 장면으로 그림 (끝났으면 false). at: 효과의 anchor 점이 놓일 화면 자리,
## anchor: 효과 원점(발밑)에서 비켜난 점 (효과 점 단위, 그 점을 중심으로 돌림), sc: 효과 점 하나의 화면 크기,
## flip: 좌우 뒤집기, angle: 돌리기, glow: 빛 층을 그림, a: 불투명도
static func draw(ci: CanvasItem, name: String, t: float, at: Vector2, sc: float, flip: bool = false, angle: float = 0.0,
		glow: bool = false, a: float = 1.0, anchor: Vector2 = Vector2.ZERO) -> bool:
	var d: Dictionary = HeroPixelFxData.DATA[name]
	var n: int = d["n"]
	var i := int(t * float(d["fps"]))
	if bool(d["loop"]):
		i = posmod(i, n)
	elif i >= n or i < 0:
		return false
	var w: int = d["w"]
	var h: int = d["h"]
	var cols: int = d["cols"]
	var src := Rect2((i % cols) * w, (i / cols) * h, w, h)
	var tex: Texture2D = _textures(name)[1 if glow else 0]
	var pivot: Vector2 = d["pivot"] + anchor
	ci.draw_set_transform(at, angle, Vector2(-sc if flip else sc, sc))
	ci.draw_texture_rect_region(tex, Rect2(-pivot, Vector2(w, h)), src, Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO)
	return true
