class_name MenuBackdrop
extends Control
## 메인 메뉴 바탕 ('잉크 밤 판', 2026-12-05)
## 머리 그림 아래쪽 보라(#1B0630)에서 더 짙은 밤(#12041F)으로 이어지는 바탕.
## 머리 그림의 반짝이 · 물감 방울이 화면 양옆 여백에 작게 흩어져 있음
## (카드에 가려 잘려 보이지 않게 여백 안에 다 들어가는 크기만).
## 크기가 바뀔 때만 다시 그림.

const TOP := Color("#1B0630")
const BOTTOM := Color("#12041F")
const MARGIN := 24.0   # main_menu 의 카드 양옆 여백
const COLORS := [TitleBanner.YELLOW, TitleBanner.PINK, TitleBanner.CYAN, TitleBanner.VIOLET, TitleBanner.ORANGE]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 10.0 or h < 10.0:
		return
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([TOP, TOP, BOTTOM, BOTTOM]))
	# 양옆 여백에 반짝이와 물감 방울 (머리 그림 아래부터)
	var rng := RandomNumberGenerator.new()
	rng.seed = 51205
	var y := TitleBanner.HEIGHT + 40.0
	var i := 0
	while y < h - 20.0:
		var right := i % 2 == 1
		var x := rng.randf_range(7.0, MARGIN - 9.0)
		var p := Vector2(w - x if right else x, y)
		var col: Color = COLORS[rng.randi() % COLORS.size()]
		if i % 3 == 0:
			_sparkle(p, rng.randf_range(5.0, 7.0), Color(col, 0.55))
		else:
			draw_circle(p, rng.randf_range(2.2, 3.6), Color(col, 0.4), true, -1.0, true)
		y += rng.randf_range(70.0, 130.0)
		i += 1


func _sparkle(p: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.25, -r * 0.25),
		p + Vector2(r, 0), p + Vector2(r * 0.25, r * 0.25), p + Vector2(0, r), p + Vector2(-r * 0.25, r * 0.25),
		p + Vector2(-r, 0), p + Vector2(-r * 0.25, -r * 0.25)]), col)
