extends Control
## 두뇌게임마니아 – 메인 메뉴 (게임 모음 허브)
## '잉크 밤 판' (2026-12-05): 머리 그림의 짙은 보라를 화면 전체로 잇고, 카드 전체를 누르는 곳으로.
## 목록은 머리 그림의 흘러내린 물감 밑으로 밀려 들어감 (머리 그림을 목록 위에 그림).

const SIDE := 24          # 화면 양옆 여백
const GAP := 20           # 카드 사이


func _ready() -> void:
	add_child(MenuBackdrop.new())

	var top := Global.safe_top() + TitleBanner.HEIGHT

	# ── 게임 목록: 머리 그림 물감 줄기 바로 위에서 시작해 그 밑으로 밀려 들어감 ──
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_top = top - 30
	scroll.offset_bottom = -Global.safe_bottom()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", SIDE)
	pad.add_theme_constant_override("margin_right", SIDE)
	pad.add_theme_constant_override("margin_top", 30 + 22)   # 물감 줄기 아래 + 기록 딱지가 튀어나올 자리
	pad.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(pad)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", GAP)
	pad.add_child(list)

	for g in Global.games:
		var card := GameCard.new(g)
		var scene_path: String = g["scene"]
		card.activated.connect(func() -> void: Global.goto_scene(scene_path))
		list.add_child(card)

	var foot := UIKit.make_label("v0.1 · 새로운 게임이 곧 찾아와요!", 20, Color("#8B77B0"))
	foot.custom_minimum_size = Vector2(0, 56)
	list.add_child(foot)

	# ── 머리 그림: 화면 위를 꽉 채운 보라 판 (선글라스 낀 뇌 · 전구 · 느낌표 · 제목) ──
	var banner := TitleBanner.new()
	banner.top_pad = Global.safe_top()
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_bottom = top
	add_child(banner)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
