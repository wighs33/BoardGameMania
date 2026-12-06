class_name SpriteAtlas
extends SubViewport
## 그림 모음: 크기가 제각각인 그림 여러 장을 화면 해상도에 맞춰 한 번만 그려 두고, Sprite2D 가 잘라 씀
## (도형 수십 개짜리 그림을 매 프레임 새로 그리면 폰이 뜨거워져요. 그려 둔 그림은 자리 · 크기 · 각도만 바꿔 움직임)
## 투명한 화면에 그린 그림이라 색에 투명도가 이미 곱해져 있음 → 쓰는 쪽은 UIKit.premult_material() 로 그려야 함
##
## 쓰는 법: prepare(크기들, 화면 배율, 그리는 함수) → apply(sprite, 번호) 로 Sprite2D 에 붙임.
## 그리는 함수는 painter(ci: CanvasItem, i: int, rect: Rect2) — rect 는 화면 좌표 크기 그대로인 i 번 그림 자리

const MAX_W := 2048        # 그림 모음 한 줄 가로 한도 (픽셀)
const PAD := 3.0           # 그림 사이 여백 (가장자리 번짐 자리)

signal rebuilt             # 다시 그렸음 (붙여 둔 Sprite2D 는 apply 로 다시 붙여야 함)

var _sizes: Array = []     # 그림마다 크기 (화면 좌표)
var _px := 0.0             # 화면 배율 (화면 좌표 1 = 몇 픽셀)
var _scale := 1.0          # 그려 두는 배율 (작은 화면에서는 두 배로 그려 줄여 쓰면 가장자리가 매끈함)
var _cells: Array[Rect2] = []   # 그림마다 픽셀 자리
var _painter: Node2D
var _paint: Callable


func _init() -> void:
	disable_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_painter = Node2D.new()
	_painter.draw.connect(_on_draw)
	add_child(_painter)
	set_process(false)


func _process(_delta: float) -> void:
	if UIKit.release_paint(self, _painter):
		set_process(false)


## 그림 크기나 화면 배율이 바뀌었을 때만 다시 그림. 다시 그리면 true
func prepare(sizes: Array, px_scale: float, painter: Callable) -> bool:
	if sizes == _sizes and is_equal_approx(px_scale, _px):
		return false
	_sizes = sizes.duplicate()
	_px = px_scale
	_paint = painter
	_scale = maxf(0.1, px_scale) * (2.0 if px_scale < 1.2 else 1.0)
	_pack()
	_painter.scale = Vector2(_scale, _scale)
	_painter.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE
	set_process(true)
	rebuilt.emit()
	return true


func count() -> int:
	return _cells.size()


## 선반 쌓기: 큰 그림부터 한 줄씩 채우고, 줄이 넘치면 다음 줄로
func _pack() -> void:
	_cells.clear()
	_cells.resize(_sizes.size())
	var order: Array = range(_sizes.size())
	order.sort_custom(func(a: int, b: int) -> bool: return (_sizes[a] as Vector2).y > (_sizes[b] as Vector2).y)
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	var w_max := 1.0
	for i: int in order:
		var px_size := ((_sizes[i] as Vector2) * _scale).ceil() + Vector2(PAD, PAD) * 2.0
		if x > 0.0 and x + px_size.x > MAX_W:
			x = 0.0
			y += row_h
			row_h = 0.0
		_cells[i] = Rect2(Vector2(x, y), px_size)
		x += px_size.x
		w_max = maxf(w_max, x)
		row_h = maxf(row_h, px_size.y)
	size = Vector2i(int(ceilf(w_max)), int(ceilf(y + row_h)))


func _on_draw() -> void:
	if not _paint.is_valid():
		return
	for i in _cells.size():
		var s: Vector2 = _sizes[i]
		_paint.call(_painter, i, Rect2(_cells[i].get_center() / _scale - s / 2.0, s))


## Sprite2D 에 i 번 그림을 붙임 (가운데 기준, 화면 좌표 크기 그대로 보이게 줄임). scale 은 이 값에 곱해서 쓸 것
func apply(sprite: Sprite2D, i: int) -> void:
	sprite.texture = get_texture()
	sprite.region_enabled = true
	sprite.region_rect = _cells[i]
	sprite.scale = Vector2.ONE / _scale


## Sprite2D 의 기본 크기 배율 (apply 가 넣는 값)
func base_scale() -> float:
	return 1.0 / _scale


## 그림 하나를 바로 그림 (아이콘 · 미리보기용). size: 보일 크기
func draw_cell(ci: CanvasItem, i: int, center: Vector2, show_size: Vector2, rot: float = 0.0) -> void:
	var r := _cells[i]
	var s: Vector2 = (r.size / _scale) * (show_size.x / (_sizes[i] as Vector2).x)
	ci.draw_set_transform(center, rot, Vector2.ONE)
	ci.draw_texture_rect_region(get_texture(), Rect2(-s / 2.0, s), r)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
