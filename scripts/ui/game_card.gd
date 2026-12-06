class_name GameCard
extends Control
## 메인 메뉴 게임 카드 ('잉크 밤 판', 2026-12-05)
## 짙은 보라 판 + 굵은 잉크 테두리 + 아래쪽 게임색 입체면 (머리 그림 제목의 '잉크 외곽 + 입체면'을 이어받음).
## 카드 전체가 누르는 곳: 누르면 판이 입체면만큼 내려앉음. 목록을 미는 손가락은 그대로 목록이 받음.
## 아이콘: assets/game_icons/<게임 id>.png 가 있으면 그 그림, 없으면 게임 원래 아이콘 (GameIcon).
## 게임 정보(인원 · 장르)는 제목 아래 글줄, 내 기록(승리 · 최고)은 오른쪽 위에 붙은 금색 딱지.
## 판은 크기 · 눌림이 바뀔 때만 다시 그림.

signal activated

const HEIGHT := 180.0
const DEPTH := 10.0          # 아래 입체면 두께
const RADIUS := 26.0
const ICON := 124.0
const PAD := 16.0
const FACE := Color("#2A0E44")
const FACE_HI := Color("#4A2270")
const INK := Color("#160420")
const EDGE := Color("#0B0214")   # 카드 테두리: 짙은 바탕 위에서도 또렷하게 바탕보다 더 짙음
const DESC := Color("#CDBDE8")
const GOLD := Color("#FFC93C")
const ICON_DIR := "res://assets/game_icons/"
const TAP_SLOP := 14.0       # 이보다 많이 움직이면 누르기가 아니라 목록 밀기

var game: Dictionary = {}

var _color := Color.WHITE
var _available := true
var _content: Control
var _tile: Control
var _col: VBoxContainer
var _chev: Control
var _tab: Node2D
var _tab_w := 0.0
var _pressed := false
var _down := false
var _down_pos := Vector2.ZERO
var _scroll0 := 0
static var _icon_cache := {}


func _init(g: Dictionary = {}) -> void:
	game = g


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS   # 목록 밀기도 위(ScrollContainer)로 넘어감
	custom_minimum_size = Vector2(0, HEIGHT)
	_available = bool(game.get("available", true))
	_color = game.get("color", Color.WHITE) if _available else Color("#6E5C88")

	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)

	# ── 아이콘 칸: 그림 파일이 있으면 그 그림, 없으면 게임 원래 아이콘 (GameIcon) ──
	_tile = Control.new()
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.size = Vector2(ICON, ICON)
	var tex := _icon_texture(String(game.get("id", "")))
	_tile.draw.connect(_draw_tile.bind(tex != null))
	_content.add_child(_tile)
	if tex == null:
		var gi := GameIcon.new()
		gi.kind = String(game.get("icon", ""))
		gi.accent = _color
		gi.size = Vector2(ICON, ICON)
		_tile.add_child(gi)
	else:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var s := ICON * 1.16   # 칸 밖으로 살짝 튀어나온 스티커
		tr.size = Vector2(s, s)
		tr.position = Vector2(ICON - s, ICON - s) * 0.5
		_tile.add_child(tr)

	# ── 글: 제목 / 설명 / 게임 정보 ──
	_col = VBoxContainer.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_theme_constant_override("separation", 2)
	_content.add_child(_col)

	var title := UIKit.make_label(String(game.get("title", "")), 38, Color.WHITE, 900, HORIZONTAL_ALIGNMENT_LEFT)
	_col.add_child(title)
	var desc := UIKit.make_label(String(game.get("desc", "")), 22, DESC, 700, HORIZONTAL_ALIGNMENT_LEFT)
	desc.add_theme_constant_override("line_spacing", -3)
	_col.add_child(desc)

	var info := HBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 7)
	var info_col := _color.lightened(0.38)
	var person := Control.new()
	person.mouse_filter = Control.MOUSE_FILTER_IGNORE
	person.custom_minimum_size = Vector2(18, 26)
	person.draw.connect(_draw_person.bind(person, info_col))
	info.add_child(person)
	var tags: Array = game.get("tags", [])
	var info_text := " · ".join(PackedStringArray(tags.map(func(t): return String(t))))
	if not _available:
		info_text += " · 준비 중"
	info.add_child(UIKit.make_label(info_text, 22, info_col, 800, HORIZONTAL_ALIGNMENT_LEFT))
	_col.add_child(info)

	# ── 들어가기 표시: 작은 › (시선을 뺏지 않게) ──
	_chev = Control.new()
	_chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chev.draw.connect(_draw_chevron)
	_content.add_child(_chev)

	# ── 내 기록 딱지 ──
	var rec := _record_text()
	if rec != "":
		_tab = Node2D.new()
		var fnt := UIKit.font(900)
		_tab_w = fnt.get_string_size(rec, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 52.0
		_tab.rotation = 0.035
		_tab.draw.connect(_draw_tab.bind(rec))
		_content.add_child(_tab)

	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _content != null:
		_layout()
		queue_redraw()


func _layout() -> void:
	var w := size.x
	var fh := HEIGHT - DEPTH
	_content.size = Vector2(w, fh)
	_tile.position = Vector2(PAD, (fh - ICON) * 0.5)
	var left := PAD + ICON + 22.0
	_col.position = Vector2(left, 6)
	_col.size = Vector2(maxf(0.0, w - left - 52.0), fh - 12.0)
	_chev.position = Vector2(w - 34.0, fh * 0.5)
	if _tab != null:
		_tab.position = Vector2(w - 22.0 - _tab_w, -15.0)


# ── 누르기 ───────────────────────────────────────────
func _gui_input(e: InputEvent) -> void:
	if not _available:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_down_pos = e.global_position
			_scroll0 = _scroll_pos()
			_set_pressed(true)
		elif _down:
			_down = false
			_set_pressed(false)
			if Rect2(Vector2.ZERO, size).has_point(e.position) and _scroll_pos() == _scroll0:
				activated.emit()
	elif e is InputEventMouseMotion and _down:
		if e.global_position.distance_to(_down_pos) > TAP_SLOP or _scroll_pos() != _scroll0:
			_down = false
			_set_pressed(false)


func _set_pressed(v: bool) -> void:
	if _pressed == v:
		return
	_pressed = v
	_content.position.y = DEPTH - 3.0 if v else 0.0
	queue_redraw()


func _scroll_pos() -> int:
	var p := get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	return (p as ScrollContainer).scroll_vertical if p != null else 0


# ── 판 ─────────────────────────────────────────────
func _draw() -> void:
	var w := size.x
	var h := HEIGHT
	var fh := h - DEPTH
	var fy := DEPTH - 3.0 if _pressed else 0.0
	# 누르는 동안: 판이 내려앉고 게임색이 번짐 (손가락에 가려도 둘레로 보이게)
	var face := FACE.lerp(_color, 0.22) if _pressed else FACE
	var face_hi := FACE_HI.lerp(_color, 0.3) if _pressed else FACE_HI
	UIKit.draw_rbox(self, Rect2(-3, -3, w + 6, h + 6), EDGE, RADIUS + 3)         # 바깥 테두리 (바탕보다 짙게)
	UIKit.draw_rbox(self, Rect2(0, DEPTH, w, fh), _color.darkened(0.08), RADIUS)  # 게임색 입체면
	UIKit.draw_rbox(self, Rect2(0, fy, w, fh + 3), EDGE, RADIUS)                 # 판과 입체면 사이 잉크 줄
	UIKit.draw_rbox(self, Rect2(0, fy, w, fh), face_hi, RADIUS)                  # 판 위 가장자리 빛 (경계가 또렷한 띠)
	UIKit.draw_rbox(self, Rect2(0, fy + 4, w, fh - 4), face, RADIUS)
	if not _available:
		UIKit.draw_rbox(self, Rect2(0, fy, w, fh), Color(INK, 0.35), RADIUS)


func _draw_tile(picture: bool) -> void:
	var t := _tile
	if not picture:
		# 게임 원래 아이콘이 제 바탕(게임색 둥근 판)을 그림 → 둘레에 잉크 테두리만
		UIKit.draw_rbox(t, Rect2(-4, -4, ICON + 8, ICON + 8), INK, ICON * 0.26 + 4)
		return
	var poly := _rrect_poly(Rect2(0, 0, ICON, ICON), 22.0)
	UIKit.draw_rbox(t, Rect2(-3, -3, ICON + 6, ICON + 6), INK, 25)
	t.draw_colored_polygon(poly, _color)
	# 셀 셰이딩: 왼쪽 위 밝은 면 (경계가 또렷한 한 단계)
	var hi := PackedVector2Array([Vector2(-10, -10), Vector2(ICON * 0.8, -10), Vector2(-10, ICON * 0.8)])
	for part in Geometry2D.intersect_polygons(poly, hi):
		t.draw_colored_polygon(part, _color.lightened(0.14))


func _draw_person(n: Control, col: Color) -> void:
	var cy := n.size.y * 0.5
	n.draw_circle(Vector2(9, cy - 6), 4.6, col, true, -1.0, true)
	UIKit.draw_rbox(n, Rect2(1.5, cy, 15, 9), col, 6)


func _draw_chevron() -> void:
	var col := Color(_color.lightened(0.25), 0.9)
	_chev.draw_polyline(PackedVector2Array([Vector2(-6, -12), Vector2(6, 0), Vector2(-6, 12)]), col, 4.5, true)


func _draw_tab(rec: String) -> void:
	var th := 36.0
	UIKit.draw_rbox(_tab, Rect2(-3, -3, _tab_w + 6, th + 6), INK, 12)
	UIKit.draw_rbox(_tab, Rect2(0, 0, _tab_w, th), GOLD, 10)
	UIKit.draw_rbox(_tab, Rect2(0, th - 6, _tab_w, 6), GOLD.darkened(0.18), 3)
	_tab.draw_colored_polygon(_star(Vector2(20, th * 0.5 - 1), 10.0), INK)
	_tab.draw_string(UIKit.font(900), Vector2(36, th * 0.5 + 7), rec, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)


func _record_text() -> String:
	var id := String(game.get("id", ""))
	if id == "" or not _available:
		return ""
	var parts: PackedStringArray = []
	var wins := Global.get_stat(id, "wins")
	if wins > 0:
		parts.append("%d승" % wins)
	var best := Global.get_stat(id, "best")
	if best > 0:
		parts.append("최고 %s" % RhythmLogic.comma(best))
	# 난이도마다 따로 기록하는 게임: 기록이 있는 가장 어려운 난이도 하나
	for bk: Array in game.get("best_keys", []):
		var v := Global.get_stat(id, bk[0])
		if v > 0:
			parts.append("%s %s" % [bk[1], RhythmLogic.comma(v)])
			break
	return " · ".join(parts)


# ── 아이콘 그림 ─────────────────────────────────────
## assets/game_icons/<id>.png 를 읽음 (없으면 null). 작게 줄여 보여 주므로 밉맵을 붙여 둠
static func _icon_texture(id: String) -> Texture2D:
	if id == "":
		return null
	if _icon_cache.has(id):
		return _icon_cache[id]
	var tex: Texture2D = null
	var path := ICON_DIR + id + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
		var img := tex.get_image() if tex != null else null
		if img != null and not img.has_mipmaps():
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_icon_cache[id] = tex
	return tex


# ── 그리기 도우미 ───────────────────────────────────
static func _rrect_poly(r: Rect2, rad: float, seg: int = 6) -> PackedVector2Array:
	var cs := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad),
		r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	var a0 := [PI, PI * 1.5, 0.0, PI * 0.5]
	var pts := PackedVector2Array()
	for i in 4:
		for k in seg + 1:
			var a: float = a0[i] + PI * 0.5 * k / seg
			pts.append(cs[i] + Vector2(cos(a), sin(a)) * rad)
	return pts


static func _star(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * i / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	return pts
