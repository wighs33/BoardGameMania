class_name HeroBoard
extends Control
## 히어로 체스 판 – 영웅키우기와 같은 3D 무대와 터치 입력. 공격 효과 모양은 HeroFx
## 영웅은 영웅키우기와 똑같은 얼굴 없는 사람(흰 편 · 검은 편)에 영웅마다 알아보는 물건을 단 것 (HeroPuppet · HeroModels).
## 층 (아래 → 위): 판 옆면(2D) → 3D 무대 [바닥 + 영웅 · 성 · 벽 · 포탑 · 지뢰 · 십자가, 해 그림자]
##   → 유령 무대(반투명) → 효과 · 표시 아이콘(2D) → 영웅 표식 · 별 · 배리어 · 성 하트(2D)
## 바닥은 칸 · 이동 점 · 선택 고리 같은 바닥 표시를 2D 로 그린 그림(_ground)을 3D 바닥에 입힌 것: 바뀔 때만 다시 그림.
## 2D 로 얹는 것들은 3D 자리를 화면에 비춘 자리에 그림 (HeroStage.screen)

signal cell_tapped(c: Vector2i)

const FLOOR_A := Color(0.93, 0.93, 0.93)     # 영웅키우기 바닥 색
const FLOOR_B := Color(0.885, 0.885, 0.885)
const FLOOR_DOT := Color(0.76, 0.76, 0.76)   # 영웅키우기 바닥의 점
const FLOOR_OUT := Color(0.7, 0.7, 0.7)      # 칸 둘레 띠 (영웅키우기의 격투장 밖)
const FLOOR_LINE := Color(0.1, 0.1, 0.1)     # 칸 둘레 선 (영웅키우기의 경계선)
const CASTLE_CELL := Color(0.82, 0.82, 0.82)
const SIDE_C := Color(0.5, 0.5, 0.5)         # 판 앞 옆면
const INK_MARK := Color(0.1, 0.1, 0.1)       # 밝은 바닥 위 무채색 표시
const MOVE_C := Color("#2FBF71")
const ATTACK_C := Color("#FF4F5E")
const SKILL_C := Color("#FFB61E")
const SWAP_C := Color("#A77BFF")
const SHIELD_C := Color("#4FB3FF")
const DELETE_C := Color("#6B3FA0")
const SUMMON_C := Color("#FFC93C")
const GOLD := Color("#FFC93C")
const PURPLE_DARK := Color("#5A2D82")
const SPRING_C := Color("#8FD8F2")           # 치유의 샘 물
const SPRING_RIM := Color("#5FA9C8")         # 치유의 샘 테두리

const PAD := 0.24                  # 칸 둘레 띠 (칸 단위)
const SIDE_H := 0.2                # 판 옆면 두께 (칸 단위, 화면에서)
const TOP_ROOM := 0.75             # 맨 윗줄 영웅 머리 · 성 하트가 들어갈 위쪽 여유 (칸 단위)
const DARK_HZ := 12.0              # 흑기사의 불꽃을 1초에 다시 그리는 횟수
const PULSE_HZ := 12.0             # 반짝이는 표시를 1초에 다시 그리는 횟수
const GHOST_A := 0.58              # 유령의 불투명도
const IDLE_STEP := 1.0 / 30.0      # 가만히 있을 때(숨쉬기 · 살랑임만) 3D 무대를 다시 그리는 간격: 초당 30번
const LIVELY_HOLD := 1.2           # 움직임이 끝난 뒤에도 이만큼은 매 프레임 그림 (몸짓 · 돌아서기 · 걸음 멈춤이 끝나도록)
const POOF := 0.75                 # 쓰러져 사라지기까지 (쓰러짐 0.45 + 작아짐 0.3)
const CHEST := 0.45                # 효과를 얹는 높이 (사람 키 단위)
const NO_CELL := Vector2i(-99, -99)
## 효과 이름 → pixelfx 도트 효과 [시트, 빠르기, 놓는 법, 크기]. 놓는 법: "feet" = a 칸 바닥(발밑)에,
## "melee" = a 칸 영웅 가슴에서 b 칸 쪽으로 (좌우 뒤집고 기울임), "shot" = a 에서 b 로 날아감, "mid" = a · b 칸 사이 변, "b" = b 칸 바닥
## 여기 없는 효과(하트 등)는 HeroFx 그림으로
const PIXEL := {
	"lance": ["thrust", 1.3, "melee", 1.2], "slash": ["slash", 1.3, "melee", 1.15], "reap": ["reap", 1.8, "melee", 1.2],
	"burst": ["crit", 1.2, "feet", 0.9], "holy": ["pillar", 2.0, "feet", 0.75], "fireball": ["fireball", 1.0, "shot", 1.0],
	"stars": ["sunburst", 2.2, "feet", 0.8], "crosshit": ["smite", 1.8, "feet", 0.85], "shock": ["slam", 2.2, "feet", 0.9],
	"ring": ["spin", 1.3, "feet", 1.0], "spook": ["hex", 2.2, "feet", 1.0], "pop": ["block", 1.4, "feet", 1.1],
	"dust": ["landing", 1.8, "feet", 1.0], "smoke": ["poof", 1.7, "feet", 1.1], "spark": ["hitspark", 1.1, "feet", 1.0],
	"zap": ["zap", 1.3, "feet", 1.0], "stun": ["stunned", 1.0, "feet", 1.3], "rise": ["blessing", 1.4, "feet", 1.1],
	"swirl": ["manaburst", 2.0, "feet", 0.8], "build": ["earthspike", 2.2, "mid", 0.8], "crumble": ["dirt", 2.2, "mid", 0.7],
	"boom": ["explosion", 2.0, "feet", 0.8], "bubble": ["shield", 1.0, "feet", 1.2], "copy": ["manaburst", 2.0, "b", 0.8],
}
const PX_ANCHOR := Vector2(0, -14)   # "melee" 효과를 돌리는 점: 원점(발밑)에서 가슴 높이
## 공격에 쓴 능력 종류 → 공격하는 영웅의 몸짓 (닌자가 따라 하면 따라 한 영웅의 몸짓)
const ATTACK_MOTION := {
	HeroLogic.Kind.KNIGHT: "thrust", HeroLogic.Kind.SOLDIER: "swing", HeroLogic.Kind.ANGEL: "cast",
	HeroLogic.Kind.MAGICIAN: "raise_l", HeroLogic.Kind.PRIEST: "swing", HeroLogic.Kind.ROBOT: "reach",
	HeroLogic.Kind.WARRIOR: "cleave", HeroLogic.Kind.NINJA: "throw", HeroLogic.Kind.REAPER: "swing",
	HeroLogic.Kind.ARCHITECT: "swing",
}

var logic: HeroLogic
var input_enabled: bool = false
var selected: int = -1
var marks: Dictionary = {}         # 칸 -> 표시 종류 (move/attack/castle/stay/swap/barrier/exorcise/wall/summon/place …)
var pickable: Array = []           # 고를 수 있는 영웅 (살짝 반짝)
var info_id: int = -1              # 정보 칸에 보여 주는 영웅 (테두리)
var hide_team: int = -1            # 배치 중 숨기는 팀
var home_glow: int = -1            # 배치 중 밝게 보여 줄 끝줄의 주인
var castle_glow: int = -1          # 소환할 수 있는 성
var flip: bool = false             # 판을 180° 돌려 보여 줌 (온라인 대전에서 위쪽 자리인 사람: 내 성이 아래로)

var _draw_pos: Dictionary = {}     # 영웅 -> 그릴 위치(칸 좌표)
var _slides: Dictionary = {}       # 영웅 -> [경로(Array[Vector2]), 시작 시각, 걸리는 시간]
var _poofs: Array = []             # [{id, cell, t0}] 사라지는 영웅 (반짝이 조각)
var _spawns: Dictionary = {}       # 영웅 -> 나타난 시각
var _fx: Array = []                # [{k, a, b, t0, d, c}]
var _castle_hit: Array = [-10.0, -10.0]
var _hop: Dictionary = {}          # 영웅 -> 시각
var _wall_seen: Dictionary = {}    # 벽 키 -> 처음 보인 시각
var _time: float = 0.0
# 유령 (쓰러진 영웅): 같은 사람을 반투명하게
var _ghost_draw: Dictionary = {}   # 유령 -> 그릴 위치(칸 좌표)
var _cross_draw: Dictionary = {}   # 플레이어 -> [쓰러진 천사의 십자가 자리(칸 좌표), 나타난 시각]
var _gslides: Dictionary = {}      # 유령 -> [경로, 시작 시각, 걸리는 시간]
var _ghost_born: Dictionary = {}   # 유령 -> 나타난 시각
# 몸짓 (이동 · 능력 순간)
var _acts: Array = []              # [{id, m(몸짓), target(칸 또는 NO_CELL), t0, len}] 아직 시작 안 한 몸짓
var _face: Dictionary = {}         # 영웅 -> [바라볼 방향(yaw), 그때까지]
var _fly: Dictionary = {}          # 영웅 -> [시작 시각, 걸리는 시간, 높이] 날아서 이동

# 화면 배치
var _cell: float = 0.0             # 칸 하나 = 화면 px (가로)
var _scr0 := Vector2.ZERO          # 세상 원점(판 가운데 바닥)이 보이는 화면 자리
var _g0 := Vector2.ZERO            # 바닥 그림에서 (0, 0) 칸 모서리 자리
var _px := 1.0                     # 화면 좌표 → 실제 화소

# 3D
var _stage: HeroStage              # 판 · 영웅 · 물건
var _gstage: HeroStage             # 유령 (반투명하게 얹음)
var _ground_vp: SubViewport        # 바닥 그림 (2D)
var _gfloor: Control               # 바닥 그림: 칸
var _gmarks: Control               # 바닥 그림: 바닥 표시
var _floor: MeshInstance3D
var _floor_size := Vector2.ZERO
var _puppets: Dictionary = {}      # 영웅 -> HeroPuppet
var _last_pos: Dictionary = {}     # 영웅 -> 지난 프레임 자리 (걷는 빠르기 · 방향)
var _dying: Array = []             # [{p: HeroPuppet, t0, down}]
var _gpuppets: Dictionary = {}     # 유령 -> HeroPuppet
var _glast: Dictionary = {}
var _castles: Array = [null, null] # 성 노드
var _castle_look: Array = ["", ""]
var _crosses: Dictionary = {}      # 플레이어 -> [노드, 색 묶음]
var _walls3d: Dictionary = {}      # 벽 키 -> [노드, 세로 변인지, 시작 모서리, 끝 모서리, 색 묶음]
var _turrets3d: Dictionary = {}    # 칸 번호 -> [노드, 색 묶음]
var _mines3d: Dictionary = {}      # 칸 번호 -> [노드, 색 묶음]
var _cells_key: int = 0            # 벽 · 포탑 · 지뢰가 바뀌었는지

# 2D 층
var _view: Control                 # 3D 무대 그림
var _ghost_view: Control           # 유령 무대 그림
var _fxg: Control                  # 도트 효과 빛 (보통으로 옅게: 밝은 바닥에서도 보이게)
var _fxc: Control                  # 도트 효과 색
var _fxa: Control                  # 도트 효과 빛 (더해서 밝게)
var _over: Control                 # 효과 · 표시 아이콘 · 사라지는 조각
var _tags: Control                 # 영웅 표식 · 별 · 배리어 · 성 하트
var _keys: Dictionary = {}         # 층 -> 마지막으로 그린 모습
var _lively_until := 0.0           # 이 시각까지는 3D 무대를 매 프레임 그림
var _stage_drawn := -10.0          # 3D 무대를 마지막으로 그린 시각


func _init() -> void:
	HeroModels.init_looks()
	_ground_vp = SubViewport.new()
	_ground_vp.transparent_bg = false
	_ground_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_ground_vp)
	_gfloor = _add_layer(_draw_floor, null, _ground_vp)
	_gmarks = _add_layer(_draw_ground, null, _ground_vp)
	HeroPixelFx.warm()
	_stage = HeroStage.new(true)
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED   # 그릴 프레임은 _refresh 가 고름
	add_child(_stage)
	_gstage = HeroStage.new(false)
	_gstage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_gstage)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://games/herochess/hero_floor.gdshader")
	mat.set_shader_parameter("ground", _ground_vp.get_texture())
	_floor = MeshInstance3D.new()
	_floor.mesh = PlaneMesh.new()
	_floor.material_override = mat
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_floor)
	var pm := UIKit.premult_material()
	_view = _add_layer(_draw_view, pm)
	_ghost_view = _add_layer(_draw_ghost_view, pm)
	_fxg = _add_layer(_draw_pixel_fx.bind(0))
	_fxc = _add_layer(_draw_pixel_fx.bind(1))
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_fxa = _add_layer(_draw_pixel_fx.bind(2), add)
	for l: Control in [_fxg, _fxc, _fxa]:
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over = _add_layer(_draw_over)
	_tags = _add_layer(_draw_tags)


func _add_layer(painter: Callable, mat: Material = null, parent: Node = self) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = mat
	c.draw.connect(painter)
	parent.add_child(c)
	if parent == self:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func setup(L: HeroLogic) -> void:
	logic = L
	selected = -1
	marks = {}
	pickable = []
	info_id = -1
	_slides.clear()
	_poofs.clear()
	_spawns.clear()
	_fx.clear()
	_hop.clear()
	_wall_seen.clear()
	_castle_hit = [-10.0, -10.0]
	_keys.clear()
	_cells_key = 0
	for d in _dying:
		(d["p"] as Node).queue_free()
	_dying.clear()
	_acts.clear()
	_face.clear()
	_fly.clear()
	sync()
	_mark_walls_seen()


## 그림 위치를 로직 위치에 맞춤
func sync() -> void:
	_draw_pos.clear()
	_slides.clear()
	_ghost_draw.clear()
	_gslides.clear()
	for id in HeroLogic.KINDS * 2:
		if logic.alive(id):
			_draw_pos[id] = Vector2(logic.pos[id])
		elif logic.has_ghost(id):
			_ghost_draw[id] = Vector2(logic.ghost_pos[id])
	_cross_draw.clear()
	for p in 2:
		if logic.cross[p] >= 0:
			_cross_draw[p] = [Vector2(logic.cross_cell(p)), -10.0]
	_last_pos.clear()
	_glast.clear()


# ── 쓰러진 천사의 십자가 ───────────────────────────────
func cross_spawn(p: int, cell: Vector2i, delay: float = 0.0) -> void:
	_cross_draw[p] = [Vector2(cell), _time + delay]


func cross_gone(p: int) -> void:
	_cross_draw.erase(p)


# ── 유령 ───────────────────────────────────────────────
func ghost_spawn(id: int, cell: Vector2i, delay: float = 0.0) -> void:
	_ghost_draw[id] = Vector2(cell)
	_ghost_born[id] = _time + delay


func ghost_slide(id: int, cells: Array, dur: float) -> void:
	var pts: Array[Vector2] = []
	for c in cells:
		pts.append(Vector2(c))
	_gslides[id] = [pts, _time, dur]
	_ghost_draw[id] = pts[0]


func ghost_poof(id: int) -> void:
	if _ghost_draw.has(id):
		var c: Vector2 = _ghost_draw[id]
		_fx.append({"k": "spook", "a": c, "b": c, "t0": _time, "d": 0.8, "c": Color("#B9C6FF")})
	_ghost_draw.erase(id)
	_gslides.erase(id)


## 유령을 그릴 자리 [칸 가운데에서 비켜난 정도(칸 단위, 화면 기준), 크기]. 부활시키러 온 천사와 같은 칸이면 구석에 작게
func _ghost_spot(id: int) -> Array:
	var gc: Vector2i = logic.ghost_pos[id]
	if gc != HeroLogic.NONE and Vector2(gc) == _ghost_draw[id] and logic.at(gc) >= 0:
		return [Vector2(-0.29, 0.25), 0.6]
	return [Vector2(0, 0.06), 1.0]


## 영웅 또는 유령이 그려지는 위치 (없으면 null)
func _any_pos(id: int) -> Variant:
	if _draw_pos.has(id):
		return _draw_pos[id]
	if _ghost_draw.has(id):
		return _ghost_draw[id]
	return null


func _mark_walls_seen() -> void:
	for i in HeroLogic.W * HeroLogic.H:
		if logic.wall_v[i] != 0:
			_wall_seen["v%d" % i] = -10.0
		if logic.wall_h[i] != 0:
			_wall_seen["h%d" % i] = -10.0


# ── 애니메이션 요청 ────────────────────────────────────
func slide(id: int, from: Vector2i, to: Vector2i, dur: float = 0.28, delay: float = 0.0) -> void:
	slide_path(id, [from, to], dur, delay)


func slide_path(id: int, cells: Array, dur: float, delay: float = 0.0) -> void:
	var pts: Array[Vector2] = []
	for c in cells:
		pts.append(Vector2(c))
	_slides[id] = [pts, _time + delay, dur]
	_draw_pos[id] = pts[0]
	_hop[id] = _time + delay


## 영웅이 사라지는 효과 (지금 그려진 자리에서): 뒤로 쓰러졌다가 작아지며 사라짐
func poof(id: int, delay: float = 0.0) -> void:
	var at: Vector2 = _draw_pos.get(id, Vector2(-5, -5))
	_poofs.append({"id": id, "cell": at, "t0": _time + delay})
	if at.x > -1.0:
		fx("smoke", Vector2i(at.round()), Vector2i(at.round()), Color.WHITE, delay + 0.4)
	if _puppets.has(id):
		_dying.append({"p": _puppets[id], "t0": _time + delay, "down": false})
		_puppets.erase(id)
	_last_pos.erase(id)
	_draw_pos.erase(id)
	_slides.erase(id)


## 부활 · 소환으로 나타남
func spawn(id: int, cell: Vector2i, delay: float = 0.0) -> void:
	_draw_pos[id] = Vector2(cell)
	_spawns[id] = _time + delay
	_last_pos.erase(id)
	fx("rise", cell, cell, GOLD, delay)


func fx(kind: String, a: Vector2i, b: Vector2i = Vector2i(-99, -99), color: Color = Color.WHITE, delay: float = 0.0,
		dur: float = -1.0) -> void:
	if b == Vector2i(-99, -99):
		b = a
	if kind == "spark" and color.b > 0.8 and color.r < 0.6:
		kind = "zap"   # 로봇의 푸른 불꽃은 전기
	var d := dur if dur > 0.0 else _fx_dur(kind)
	if PIXEL.has(kind):
		var px: Array = PIXEL[kind]
		if px[2] != "shot" and not HeroPixelFx.is_loop(px[0]):
			d = HeroPixelFx.length(px[0]) / float(px[1])
		elif dur <= 0.0:
			d = 0.9
	_fx.append({"k": kind, "a": Vector2(a), "b": Vector2(b), "t0": _time + delay, "d": d, "c": color})


func _fx_dur(kind: String) -> float:
	match kind:
		"holy", "rise", "reap", "spook", "boom":
			return 0.8
		"heart":
			return 0.9
		"dust", "smoke":
			return 0.55
	return 0.6


## 공격 효과: 영웅마다 다르게 (style = 공격에 쓴 능력 종류). by: 공격한 영웅 (있으면 그 영웅이 공격 몸짓)
func attack_fx(style: int, from: Vector2i, cell: Vector2i, delay: float = 0.0, by: int = -1) -> void:
	var K := HeroLogic.Kind
	if by >= 0:
		var motion: String = ATTACK_MOTION.get(style, "swing")
		if motion == "cleave":
			# 전사: 등의 대검을 뽑아 두 손으로 머리 위까지 들었다가 내려침
			act(by, motion, cell, delay, 0.6)
			delay += 0.22
		else:
			act(by, motion, cell, delay, 0.45)
			delay += 0.1   # 몸짓이 내려치는 순간에 맞춰
	match style:
		K.KNIGHT:
			fx("lance", from, cell, GOLD, delay, 0.35)
			fx("burst", cell, cell, GOLD, delay + 0.18)
		K.SOLDIER:
			fx("slash", from, cell, Color.WHITE, delay)
			fx("spark", cell, cell, Color.WHITE, delay + 0.12)
		K.ANGEL:
			fx("holy", cell, cell, GOLD, delay)
		K.MAGICIAN:
			fx("fireball", from, cell, Color("#FF8A3D"), delay, 0.45)
			fx("boom", cell, cell, Color("#FF7EB6"), delay + 0.4)
		K.REAPER:
			fx("reap", from, cell, Color.WHITE, delay)
		K.PRIEST:
			fx("crosshit", cell, cell, Color("#FFD34D"), delay)
		K.WARRIOR:
			fx("shock", cell, cell, Color("#E0884A"), delay)
		K.NINJA:
			fx("shuriken", from, cell, Color.WHITE, delay + 0.05, 0.4)
			fx("burst", cell, cell, ATTACK_C, delay + 0.35)
		_:
			fx("burst", cell, cell, ATTACK_C, delay)


## 영웅 몸짓 (이동 · 능력 순간): delay 뒤에 motion 을 length 초 동안 하고, target 칸이 있으면 그쪽을 봄.
## 몸짓마다 어울리는 효과도 붙음 (휘두른 자국 · 반짝임 · 먼지 …). motion: GrowPerson.gesture 이름
func act(id: int, motion: String, target: Vector2i = NO_CELL, delay: float = 0.0, length: float = 0.5) -> void:
	_acts.append({"id": id, "m": motion, "target": target, "t0": _time + delay, "len": length})
	var at: Variant = _any_pos(id)
	if at == null:
		return
	var c := Vector2i((at as Vector2).round())
	match motion:
		"slam", "cleave":
			fx("dust", c, c, Color.WHITE, delay + length * 0.42)
		"cast", "raise_l", "raise_r":
			fx("stars", c, c, GOLD, delay + length * 0.2)
		"reach":
			fx("spark", c, c, Color("#7FE3FF"), delay + length * 0.25)
		"spin":
			fx("ring", c, c, Color.WHITE, delay + length * 0.2, 0.45)
		"dash":
			fx("dust", c, c, Color.WHITE, delay)


## 맞은 영웅: 뒤로 휘청하며 번쩍
func hurt(id: int, delay: float = 0.0) -> void:
	_acts.append({"id": id, "m": "hurt", "target": NO_CELL, "t0": _time + delay, "len": 0.3})


## 날아서 이동 (천사): dur 초 동안 height 만큼 떠올랐다 내려앉고 날개를 퍼덕임
func fly(id: int, dur: float, height: float = 0.55, delay: float = 0.0) -> void:
	_fly[id] = [_time + delay, dur, height]
	_acts.append({"id": id, "m": "flap", "target": NO_CELL, "t0": _time + delay, "len": dur})


func castle_hit(p: int, delay: float = 0.0) -> void:
	_castle_hit[p] = _time + delay
	fx("heart", HeroLogic.CASTLE[p], HeroLogic.CASTLE[p], HeroArt.HEART, delay)


func hop(id: int) -> void:
	_hop[id] = _time


func _process(delta: float) -> void:
	_time += delta
	for id in _slides.keys():
		var s: Array = _slides[id]
		var pts: Array = s[0]
		var k := clampf((_time - float(s[1])) / float(s[2]), 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var segs := pts.size() - 1
		var f := e * segs
		var i := mini(int(f), segs - 1)
		_draw_pos[id] = (pts[i] as Vector2).lerp(pts[i + 1], f - i)
		if k >= 1.0:
			_draw_pos[id] = pts[-1]
			_slides.erase(id)
	for id in _gslides.keys():
		var gs: Array = _gslides[id]
		var gpts: Array = gs[0]
		var gk := clampf((_time - float(gs[1])) / float(gs[2]), 0.0, 1.0)
		var gsegs := gpts.size() - 1
		if gsegs <= 0:
			_gslides.erase(id)
			continue
		var gf := gk * gsegs
		var gi := mini(int(gf), gsegs - 1)
		_ghost_draw[id] = (gpts[gi] as Vector2).lerp(gpts[gi + 1], gf - gi)
		if gk >= 1.0:
			_ghost_draw[id] = gpts[-1]
			_gslides.erase(id)
	# 끝난 움직임 · 효과 지우기
	for id in _hop.keys():
		if _time - float(_hop[id]) >= 0.32:
			_hop.erase(id)
	for id in _spawns.keys():
		if _time - float(_spawns[id]) >= 0.4:
			_spawns.erase(id)
	for id in _ghost_born.keys():
		if _time - float(_ghost_born[id]) >= 0.45:
			_ghost_born.erase(id)
	for i in range(_poofs.size() - 1, -1, -1):
		if _time - float(_poofs[i]["t0"]) > POOF:
			_poofs.remove_at(i)
	for i in range(_fx.size() - 1, -1, -1):
		if _time - float(_fx[i]["t0"]) >= float(_fx[i]["d"]):
			_fx.remove_at(i)
	if logic != null and size.x >= 10.0 and is_visible_in_tree():
		_refresh(delta)


## 남은 애니메이션 시간
func busy_time() -> float:
	var left := 0.0
	for id in _slides:
		var s: Array = _slides[id]
		left = maxf(left, float(s[1]) + float(s[2]) - _time)
	for id in _gslides:
		var gs: Array = _gslides[id]
		left = maxf(left, float(gs[1]) + float(gs[2]) - _time)
	for f in _poofs:
		left = maxf(left, float(f["t0"]) + 0.55 - _time)
	for f in _fx:
		left = maxf(left, float(f["t0"]) + float(f["d"]) * 0.7 - _time)
	return left


# ── 배치 · 좌표 ────────────────────────────────────────
func _layout() -> void:
	var gw := HeroLogic.W + PAD * 2.0
	var gh := HeroLogic.H + PAD * 2.0
	_cell = minf(size.x / gw, (size.y - 8.0) / (gh * HeroStage.SQ + SIDE_H + TOP_ROOM))
	var board_h := (gh * HeroStage.SQ + SIDE_H) * _cell
	var top := (size.y - board_h + TOP_ROOM * _cell) / 2.0
	_scr0 = Vector2(size.x / 2.0, top + gh * HeroStage.SQ * _cell / 2.0).round()
	_g0 = Vector2(PAD, PAD) * _cell
	_px = maxf(0.25, get_viewport_transform().get_scale().x)


## 판을 돌려 보여 주면 칸 좌표도 돌림
func _q(p: Vector2) -> Vector2:
	return Vector2(HeroLogic.W - 1, HeroLogic.H - 1) - p if flip else p


## 칸 좌표 p (가운데) → 3D 자리 (높이 y)
func _world(p: Vector2, y: float = 0.0) -> Vector3:
	var q := _q(p)
	return Vector3(q.x + 0.5 - HeroLogic.W / 2.0, y, q.y + 0.5 - HeroLogic.H / 2.0)


## 칸 모서리 좌표 v (0~W, 0~H) → 3D 자리
func _world_pt(v: Vector2) -> Vector3:
	if flip:
		v = Vector2(HeroLogic.W, HeroLogic.H) - v
	return Vector3(v.x - HeroLogic.W / 2.0, 0.0, v.y - HeroLogic.H / 2.0)


## 3D 자리 → 이 판(Control)의 화면 자리
func _scr(w: Vector3) -> Vector2:
	return _scr0 + HeroStage.screen(w) * _cell


## 바닥 그림 좌표: 칸 가운데
func _center(p: Vector2) -> Vector2:
	return _g0 + (_q(p) + Vector2(0.5, 0.5)) * _cell


func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(_g0 + _q(Vector2(c)) * _cell, Vector2(_cell, _cell))


## 바닥 그림 좌표: 칸 모서리 v
func _pt(v: Vector2) -> Vector2:
	if flip:
		v = Vector2(HeroLogic.W, HeroLogic.H) - v
	return _g0 + v * _cell


## 효과를 얹을 화면 자리 (칸 가운데, 가슴 높이)
func _fx_pt(p: Vector2) -> Vector2:
	return _scr(_world(p, CHEST * HeroModels.SCALE))


## 편 p 의 영웅이 바라보는 쪽 (화면 아래쪽 편은 위로, 위쪽 편은 아래로 = 상대 성 쪽)
func _home_yaw(p: int) -> float:
	var bottom := (HeroLogic.CASTLE[p].y > HeroLogic.H / 2.0) != flip
	return 0.0 if bottom else PI


# ── 매 프레임 ──────────────────────────────────────────
func _refresh(delta: float) -> void:
	_layout()
	var gsize := Vector2(HeroLogic.W + PAD * 2.0, HeroLogic.H + PAD * 2.0)
	var place: Array = [size, flip, HeroLogic.H, _px]
	if _keys.get(self) != place:
		_keys[self] = place
		queue_redraw()
		_view.queue_redraw()
		_gfloor.queue_redraw()
		_ground_dirty()
		_lively_until = maxf(_lively_until, _time + 0.1)
		_stage.fit(size, _cell, _scr0, _px)
		_gstage.fit(size, _cell, _scr0, _px)
		var gpx := Vector2i((gsize * _cell * _px).ceil())
		_ground_vp.size = gpx
		_ground_vp.canvas_transform = Transform2D(0.0, Vector2(_px, _px), 0.0, Vector2.ZERO)
		_gfloor.size = gsize * _cell
		_gmarks.size = gsize * _cell
	if _floor_size != gsize:
		_floor_size = gsize
		(_floor.mesh as PlaneMesh).size = gsize
	_scan_cells()
	_update_heroes(delta)
	_update_ghosts(delta)
	_update_objects()
	# 바닥 표시
	var pulse_step := int(_time * PULSE_HZ)
	var spots: Array = []
	var cursed := false
	var dark := false
	for id in _ghost_draw:
		spots.append(_ghost_spot(id))
		spots.append(logic.has_ghost(id))
		cursed = cursed or logic.cursed_by[id] >= 0
	for id in _draw_pos:
		dark = dark or (logic.alive(id) and logic.dark[id] != 0)
		cursed = cursed or (logic.alive(id) and logic.cursed_by[id] >= 0)
	var pulsing := cursed or selected >= 0 or castle_glow >= 0 or home_glow >= 0 or not pickable.is_empty() or not marks.is_empty()
	var gkey: Array = place + [home_glow, castle_glow, hash(_ghost_draw), hash(_draw_pos), spots, pickable, selected, info_id,
		hash(marks), hash(logic.cursed_by) if cursed else 0, hash(logic.dark) if dark else 0,
		pulse_step if pulsing else 0, int(_time * DARK_HZ) if dark else 0]
	if _keys.get(_gmarks) != gkey:
		_keys[_gmarks] = gkey
		_gmarks.queue_redraw()
		_ground_dirty()
	# 2D 로 얹는 것: 움직이는 동안은 매 프레임
	var moving := not _poofs.is_empty() or not _fx.is_empty() or not _slides.is_empty() or not _gslides.is_empty() \
		or not _hop.is_empty() or not _spawns.is_empty()
	_redraw_if(_over, place + [_time if moving else 0.0, hash(marks), selected, pulse_step if not marks.is_empty() else 0])
	for l: Control in [_fxg, _fxc, _fxa]:
		_redraw_if(l, place + [_time if not _fx.is_empty() else 0.0])
	_redraw_if(_tags, place + [_time if moving or _tags_animated() else 0.0, hash(_draw_pos), _tags_state(), logic.lives,
		hash(_ghost_draw), HeroArt.white_team])
	var ghosts := not _ghost_draw.is_empty()
	_redraw_if(_ghost_view, [ghosts, size])
	# 3D 무대: 무언가 움직이는 동안(과 끝난 뒤 조금)은 매 프레임, 가만히 서서 숨쉬기 · 살랑임만 할 때는 초당 30번만 그림
	var hit_t := maxf(float(_castle_hit[0]), float(_castle_hit[1]))
	if moving or not _acts.is_empty() or not _face.is_empty() or not _fly.is_empty() or not _dying.is_empty() \
			or (_time >= hit_t and _time - hit_t < 0.6):
		_lively_until = _time + LIVELY_HOLD
	if _time < _lively_until or _time - _stage_drawn >= IDLE_STEP - 0.002:
		_stage_drawn = _time
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
		if ghosts:
			_gstage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _redraw_if(layer: Control, key: Array) -> void:
	if _keys.get(layer) != key:
		_keys[layer] = key
		layer.queue_redraw()


## 바닥 그림을 다음 프레임에 한 번 다시 그림
func _ground_dirty() -> void:
	_ground_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _pulse() -> float:
	return 0.5 + 0.5 * sin(_time * 5.0)


# ── 영웅 ───────────────────────────────────────────────
func _update_heroes(delta: float) -> void:
	for id: int in _puppets.keys():
		if not _draw_pos.has(id):
			(_puppets[id] as Node).queue_free()
			_puppets.erase(id)
			_last_pos.erase(id)
	for id: int in _draw_pos:
		var p: HeroPuppet = _puppets.get(id)
		if p == null:
			p = HeroPuppet.new()
			_stage.add_child(p)
			_puppets[id] = p
			p.rotation.y = _home_yaw(HeroLogic.owner_of(id))
		var owner := HeroLogic.owner_of(id)
		var live := logic.alive(id)
		p.dress(_shown_kind(id), HeroModels.look_of(owner, live and logic.disabled_by[id] >= 0, live and logic.dark[id] != 0),
			live and logic.horse[id] != 0)
		var lift := _lift(id)
		var sc := _spawn_scale(id)
		var w := _world(_draw_pos[id], lift)
		if live and _shares_cell(id):
			# 천사가 영웅 칸에 잠깐 함께 서 있으면 영웅을 오른쪽 뒤로 비켜 작게
			w += Vector3(0.24, 0, -0.28)
			sc *= 0.78
		# 말 탄 기사는 옆으로 돌아 서서 말 모습이 보이게 (체스 나이트처럼). 몸짓 중이면 그 대상 쪽
		var home := _home_yaw(owner) - (PI / 2.0 if p.mounted else 0.0)
		if _face.has(id):
			if _time < float(_face[id][1]):
				home = float(_face[id][0])
			else:
				_face.erase(id)
		_place(p, w, sc, _last_pos.get(id), home, delta)
		_last_pos[id] = w
		p.visible = owner != hide_team and sc > 0.01
	_start_acts()
	for i in range(_dying.size() - 1, -1, -1):
		var d: Dictionary = _dying[i]
		var dp: HeroPuppet = d["p"]
		var age := _time - float(d["t0"])
		dp.speed = 0.0
		if age >= 0.0 and not d["down"]:
			d["down"] = true
			dp.knock_out()
		if age > 0.45:
			var k := clampf((age - 0.45) / (POOF - 0.45), 0.0, 1.0)
			dp.scale = Vector3.ONE * HeroModels.SCALE * maxf(0.02, 1.0 - k)
		if age >= POOF:
			dp.queue_free()
			_dying.remove_at(i)


## 자리 · 크기 · 방향 맞춤: 움직이면 걷는 쪽을 보고, 멈추면 상대 쪽으로 돌아섬
func _place(p: HeroPuppet, w: Vector3, sc: float, prev: Variant, home: float, delta: float) -> void:
	var mv := Vector3.ZERO
	if prev != null:
		mv = w - (prev as Vector3)
		mv.y = 0.0
		if mv.length() > 0.6:   # 순간이동 · 되돌리기
			mv = Vector3.ZERO
	p.speed = mv.length() / delta if delta > 0.0 else 0.0
	var yaw := atan2(-mv.x, -mv.z) if mv.length() > 0.0005 else home
	p.rotation.y = lerp_angle(p.rotation.y, yaw, 1.0 - exp(-14.0 * delta))
	p.position = w
	p.scale = Vector3.ONE * HeroModels.SCALE * maxf(sc, 0.02)


## 때가 된 몸짓을 시작함 (그 영웅이 판에 없으면 버림)
func _start_acts() -> void:
	for i in range(_acts.size() - 1, -1, -1):
		var a: Dictionary = _acts[i]
		if _time < float(a["t0"]):
			continue
		_acts.remove_at(i)
		var id: int = a["id"]
		var p: HeroPuppet = _puppets.get(id)
		if p == null:
			continue
		match str(a["m"]):
			"hurt":
				p.hurt()
			"flap":
				p.excite(float(a["len"]))
			_:
				p.gesture(str(a["m"]), float(a["len"]))
				var target: Vector2i = a["target"]
				if target != NO_CELL and _draw_pos.has(id):
					var d := _world(Vector2(target)) - _world(_draw_pos[id])
					if Vector2(d.x, d.z).length() > 0.1:
						_face[id] = [atan2(-d.x, -d.z), _time + float(a["len"])]


## 뛰어오르는 높이 (움직이기 시작할 때 폴짝, 천사는 날아서 이동)
func _lift(id: int) -> float:
	var h := 0.0
	if _hop.has(id):
		var k := (_time - float(_hop[id])) / 0.32
		if k > 0.0 and k < 1.0:
			h = sin(k * PI) * 0.3
	if _fly.has(id):
		var f: Array = _fly[id]
		var k := (_time - float(f[0])) / float(f[1])
		if k >= 1.0:
			_fly.erase(id)
		elif k > 0.0:
			h = maxf(h, sin(k * PI) * float(f[2]))
	return h


## 부활 · 소환으로 나타나는 크기 (살짝 커졌다 돌아옴)
func _spawn_scale(id: int) -> float:
	if not _spawns.has(id):
		return 1.0
	var sc := clampf((_time - float(_spawns[id])) / 0.4, 0.0, 1.0)
	return sc * (1.0 + 0.3 * sin(sc * PI))


## 그려지는 모습 (따라 한 모습을 유지하는 닌자는 그 영웅)
func _shown_kind(id: int) -> int:
	var kind := HeroLogic.kind_of(id)
	if kind == HeroLogic.Kind.NINJA and logic.alive(id):
		var form: int = logic.ninja_form[HeroLogic.owner_of(id)]
		if form >= 0:
			return form
	return kind


## 천사가 영웅 칸에 잠깐 함께 서 있는지
func _shares_cell(id: int) -> bool:
	return logic.at(logic.pos[id]) != id


## 이번 차례에 이미 행동했는지 (체크 표시)
func _checked(id: int) -> bool:
	return logic.phase == HeroLogic.Phase.ACT and HeroLogic.owner_of(id) == logic.current and logic.has_acted(id) and logic.act_hero != id


# ── 유령 ───────────────────────────────────────────────
func _update_ghosts(delta: float) -> void:
	for id: int in _gpuppets.keys():
		if not _ghost_draw.has(id):
			(_gpuppets[id] as Node).queue_free()
			_gpuppets.erase(id)
			_glast.erase(id)
	for id: int in _ghost_draw:
		var p: HeroPuppet = _gpuppets.get(id)
		var owner := HeroLogic.owner_of(id)
		if p == null:
			p = HeroPuppet.new()
			_gstage.add_child(p)
			_gpuppets[id] = p
			p.rotation.y = _home_yaw(owner)
		p.dress(HeroLogic.kind_of(id), HeroModels.look_of(owner), false)
		var spot := _ghost_spot(id)
		var off: Vector2 = spot[0]
		var sc := float(spot[1])
		if _ghost_born.has(id):
			sc *= clampf((_time - float(_ghost_born[id])) / 0.45, 0.0, 1.0)
		var w := _world(_ghost_draw[id], 0.1 + sin(_time * 2.2 + id) * 0.05) + Vector3(off.x, 0, off.y)
		var prev: Variant = _glast.get(id)
		if prev != null:
			prev = Vector3((prev as Vector3).x, w.y, (prev as Vector3).z)
		_place(p, w, sc, prev, _home_yaw(owner), delta)
		_glast[id] = w
		p.visible = sc > 0.01


# ── 성 · 십자가 · 벽 · 포탑 · 지뢰 ──────────────────────
## 벽 · 포탑 · 지뢰 목록 (판이 바뀌었을 때만 다시 훑음)
func _scan_cells() -> void:
	var key := hash([logic.get_instance_id(), logic.wall_v, logic.wall_h, logic.turret, logic.mines, HeroArt.white_team, HeroLogic.H])
	if key == _cells_key:
		return
	_cells_key = key
	var seen := {}
	var walls := {}
	var turrets := {}
	var mines := {}
	for i in HeroLogic.W * HeroLogic.H:
		var x := i % HeroLogic.W
		var y := i / HeroLogic.W
		if logic.wall_v[i] != 0:
			var p: int = logic.wall_v[i] - 1
			seen["v%d" % i] = _wall_seen.get("v%d" % i, _time)
			walls["v%d" % i] = [true, Vector2(x + 1, y), Vector2(x + 1, y + 1), HeroModels.look_of(p)]
		if logic.wall_h[i] != 0:
			var p: int = logic.wall_h[i] - 1
			seen["h%d" % i] = _wall_seen.get("h%d" % i, _time)
			walls["h%d" % i] = [false, Vector2(x, y + 1), Vector2(x + 1, y + 1), HeroModels.look_of(p)]
		var c := Vector2i(x, y)
		if logic.turret_at(c) >= 0:
			turrets[i] = HeroModels.look_of(logic.turret_at(c))
		if logic.mine_at(c) >= 0:
			mines[i] = HeroModels.look_of(logic.mine_at(c))
	_wall_seen = seen
	for k: String in _walls3d.keys():
		if not walls.has(k) or walls[k][3] != _walls3d[k][4]:
			(_walls3d[k][0] as Node).queue_free()
			_walls3d.erase(k)
	for k: String in walls:
		if not _walls3d.has(k):
			var n := HeroModels.wall(walls[k][3], walls[k][0])
			_stage.add_child(n)
			_walls3d[k] = [n] + walls[k]
	_sync_nodes(_turrets3d, turrets, func(l: String) -> Node3D: return HeroModels.turret(l))
	_sync_nodes(_mines3d, mines, func(l: String) -> Node3D: return HeroModels.mine(l))


func _sync_nodes(have: Dictionary, want: Dictionary, maker: Callable) -> void:
	for k: int in have.keys():
		if not want.has(k) or want[k] != have[k][1]:
			(have[k][0] as Node).queue_free()
			have.erase(k)
	for k: int in want:
		if not have.has(k):
			var n: Node3D = maker.call(want[k])
			_stage.add_child(n)
			have[k] = [n, want[k]]


func _update_objects() -> void:
	# 성: 목숨이 0 이면 무너져 기울고 바램, 맞으면 흔들림, 깃발은 펄럭임
	for p in 2:
		var lives: int = logic.lives[p]
		var look := HeroModels.look_of(p, lives <= 0)
		if _castles[p] == null or _castle_look[p] != look:
			if _castles[p] != null:
				(_castles[p] as Node).queue_free()
			_castles[p] = HeroModels.castle(look)
			_castle_look[p] = look
			_stage.add_child(_castles[p])
		var c: Node3D = _castles[p]
		c.position = _world(Vector2(HeroLogic.CASTLE[p]))
		var hit := clampf(1.0 - (_time - float(_castle_hit[p])) / 0.6, 0.0, 1.0) if _time >= float(_castle_hit[p]) else 0.0
		var body: Node3D = c.get_node("Body")
		body.position = Vector3(sin(hit * 40.0) * hit * 0.06, -0.1 if lives <= 0 else 0.0, 0)
		body.rotation.z = 0.14 if lives <= 0 else 0.0
		(c.get_meta("flag") as Node3D).rotation.y = sin(_time * (9.0 if lives == 1 else 4.0)) * 0.35
		(c.get_meta("flag") as Node3D).visible = lives > 0
	# 쓰러진 천사의 십자가
	for p: int in _crosses.keys():
		if not _cross_draw.has(p) or _crosses[p][1] != HeroModels.look_of(p):
			(_crosses[p][0] as Node).queue_free()
			_crosses.erase(p)
	for p: int in _cross_draw:
		if not _crosses.has(p):
			var n := HeroModels.cross(HeroModels.look_of(p))
			_stage.add_child(n)
			_crosses[p] = [n, HeroModels.look_of(p)]
		var cn: Node3D = _crosses[p][0]
		var grow := clampf((_time - float(_cross_draw[p][1])) / 0.4, 0.0, 1.0)
		cn.visible = grow > 0.0
		cn.position = _world(_cross_draw[p][0])
		cn.scale = Vector3.ONE * maxf(grow, 0.02)
		(cn.get_meta("up") as Node3D).rotation.z = sin(_time * 2.4 + p) * 0.06
	# 벽: 새로 세운 벽은 땅에서 솟아오름
	for k: String in _walls3d:
		var e: Array = _walls3d[k]
		var n: Node3D = e[0]
		var a := _world_pt(e[2])
		var b := _world_pt(e[3])
		n.position = (a + b) / 2.0
		var pop := clampf((_time - float(_wall_seen.get(k, -10.0))) / 0.3, 0.0, 1.0)
		n.scale = Vector3(1.0, maxf(pop, 0.02), 1.0)
	for i: int in _turrets3d:
		var t: Node3D = _turrets3d[i][0]
		t.position = _world(Vector2(i % HeroLogic.W, i / HeroLogic.W))
		(t.get_meta("flag") as Node3D).rotation.y = sin(_time * 4.0 + i) * 0.35
	for i: int in _mines3d:
		var m: Node3D = _mines3d[i][0]
		var look: String = _mines3d[i][1]
		m.position = _world(Vector2(i % HeroLogic.W, i / HeroLogic.W)) + Vector3(0.28, 0, 0.26)
		var on := HeroArt.mine_on(_time + i % HeroLogic.W * 0.3)
		(m.get_meta("bulb") as MeshInstance3D).material_override = HeroModels.body_mat(HeroModels.other_look(look) if on else look)


# ── 그리기: 판 옆면 · 3D 무대 ──────────────────────────
func _draw() -> void:
	if logic == null or _cell <= 0.0:
		return
	var gw := (HeroLogic.W + PAD * 2.0) * _cell
	var half_d := (HeroLogic.H / 2.0 + PAD) * HeroStage.SQ * _cell
	var left := _scr0.x - gw / 2.0
	var top := _scr0.y - half_d
	var front := _scr0.y + half_d
	var side := SIDE_H * _cell
	# 판 그림자 · 앞 옆면 (바닥 윗면은 3D 무대)
	draw_rect(Rect2(left + 4.0, top + 10.0, gw, front - top + side), Color(0, 0, 0, 0.12))
	draw_rect(Rect2(left, front - 1.0, gw, side + 1.0), SIDE_C)
	draw_rect(Rect2(left, front - 1.0, gw, maxf(1.5, _cell * 0.03)), SIDE_C.darkened(0.25))


func _draw_view() -> void:
	if _cell > 0.0:
		_view.draw_texture_rect(_stage.get_texture(), Rect2(Vector2.ZERO, size), false)


func _draw_ghost_view() -> void:
	if _cell > 0.0 and not _ghost_draw.is_empty():
		_ghost_view.draw_texture_rect(_gstage.get_texture(), Rect2(Vector2.ZERO, size), false, Color(GHOST_A, GHOST_A, GHOST_A, GHOST_A))


# ── 그리기: 바닥 그림 ──────────────────────────────────
func _draw_floor() -> void:
	if logic == null or _cell <= 0.0:
		return
	var ci := _gfloor
	ci.draw_rect(Rect2(Vector2.ZERO, ci.size), FLOOR_OUT)
	for y in HeroLogic.H:
		for x in HeroLogic.W:
			ci.draw_rect(cell_rect(Vector2i(x, y)), FLOOR_A if (x + y) % 2 == 0 else FLOOR_B)
	for p in 2:
		ci.draw_rect(cell_rect(HeroLogic.CASTLE[p]), CASTLE_CELL)
		# 치유의 샘: 성 바로 앞 칸의 물웅덩이 (자기 편 영웅의 상태이상을 풀어 줌)
		var sc := _center(Vector2(HeroLogic.spring_cell(p)))
		ci.draw_circle(sc, _cell * 0.4, SPRING_RIM, true, -1.0, true)
		ci.draw_circle(sc, _cell * 0.35, SPRING_C, true, -1.0, true)
		ci.draw_arc(sc, _cell * 0.24, 0, TAU, 28, Color(1, 1, 1, 0.6), maxf(1.5, _cell * 0.035), true)
		ci.draw_arc(sc, _cell * 0.12, 0, TAU, 20, Color(1, 1, 1, 0.5), maxf(1.2, _cell * 0.03), true)
		ci.draw_circle(sc + Vector2(-0.16, -0.17) * _cell, _cell * 0.045, Color(1, 1, 1, 0.75), true, -1.0, true)
	# 영웅키우기 바닥의 점: 칸 모서리마다
	for y in range(1, HeroLogic.H):
		for x in range(1, HeroLogic.W):
			ci.draw_circle(_g0 + Vector2(x, y) * _cell, _cell * 0.045, FLOOR_DOT, true, -1.0, true)
	var lw := maxf(2.0, _cell * 0.05)
	ci.draw_rect(Rect2(_g0, Vector2(HeroLogic.W, HeroLogic.H) * _cell).grow(lw * 0.5), FLOOR_LINE, false, lw)


func _draw_ground() -> void:
	if logic == null or _cell <= 0.0:
		return
	var ci := _gmarks
	var pulse := _pulse()
	# 배치할 끝줄 · 소환할 성
	if home_glow >= 0:
		for c in logic.back_row_cells(home_glow):
			ci.draw_rect(cell_rect(c).grow(-2.0), Color(MOVE_C, 0.14 + 0.1 * pulse))
	if castle_glow >= 0:
		var cc := _center(Vector2(HeroLogic.CASTLE[castle_glow]))
		ci.draw_rect(cell_rect(HeroLogic.CASTLE[castle_glow]).grow(-2.0), Color(SUMMON_C, 0.3 + 0.25 * pulse))
		ci.draw_arc(cc, _cell * 0.55, 0, TAU, 32, SUMMON_C, 3.0 + 2.0 * pulse, true)
	# 흑기사: 발밑에 일렁이는 보라 불꽃
	for id: int in _draw_pos:
		if logic.alive(id) and logic.dark[id] != 0:
			var dc := _center(_draw_pos[id])
			ci.draw_circle(dc, _cell * (0.42 + 0.03 * sin(_time * 5.0)), Color(0.35, 0.12, 0.55, 0.4), true, -1.0, true)
			for j in 10:
				var fa := TAU * j / 10.0 + _time * 1.4
				var fl := _cell * (0.1 + 0.05 * sin(_time * 7.0 + j * 1.7))
				var fb := dc + Vector2(cos(fa), sin(fa)) * _cell * 0.36
				ci.draw_line(fb, fb + Vector2(cos(fa), sin(fa)) * fl, Color("#B45CFF"), maxf(2.0, _cell * 0.06), true)
		if logic.alive(id) and logic.cursed_by[id] >= 0:
			ci.draw_arc(_center(_draw_pos[id]), _cell * 0.45, 0, TAU, 32, Color(PURPLE_DARK, 0.55 + 0.25 * sin(_time * 4.0)), maxf(2.0, _cell * 0.05), true)
	# 유령: 발밑에 밝은 빛 무리, 저주 걸린 유령은 보라 고리
	for id in _ghost_draw:
		var spot := _ghost_spot(id)
		var gp := _center(_ghost_draw[id]) + (spot[0] as Vector2) * _cell
		ci.draw_circle(gp, _cell * 0.36 * float(spot[1]), Color(1, 1, 1, 0.75), true, -1.0, true)
		if logic.cursed_by[id] >= 0 and logic.has_ghost(id):
			ci.draw_arc(_center(_ghost_draw[id]), _cell * 0.43, 0, TAU, 32, Color(PURPLE_DARK, 0.5 + 0.25 * sin(_time * 4.0)), maxf(2.0, _cell * 0.05), true)
	# 고를 수 있는 영웅 · 선택 · 정보 칸 영웅
	for id in pickable:
		var pp: Variant = _any_pos(id)
		if pp != null and id != selected:
			var pc := _center(pp)
			ci.draw_circle(pc, _cell * 0.38, Color(1, 1, 1, 0.55 + 0.3 * pulse), true, -1.0, true)
			ci.draw_arc(pc, _cell * 0.38, 0, TAU, 32, Color(INK_MARK, 0.25 + 0.3 * pulse), 2.5, true)
	var sp: Variant = _any_pos(selected) if selected >= 0 else null
	if sp != null:
		var sc := _center(sp)
		ci.draw_circle(sc, _cell * 0.43, Color(1, 0.85, 0.3, 0.6), true, -1.0, true)
		ci.draw_arc(sc, _cell * 0.43, 0, TAU, 32, SKILL_C, 3.5, true)
	var ip: Variant = _any_pos(info_id) if info_id >= 0 and info_id != selected else null
	if ip != null:
		ci.draw_arc(_center(ip), _cell * 0.41, 0, TAU, 32, Color(INK_MARK, 0.8), 2.5, true)
	_draw_marks(ci, pulse)


## 바닥 표시 (이동 점 · 공격 · 능력 대상 · 소환 칸 · 벽 자리)
func _draw_marks(ci: CanvasItem, pulse: float) -> void:
	var from: Vector2 = _draw_pos.get(selected, Vector2(-5, -5))
	for c0 in marks:
		var c: Vector2i = HeroLogic.real_cell(c0)
		var p := _center(Vector2(c))
		var kind := str(marks[c0])
		match kind:
			"move":
				ci.draw_circle(p, _cell * (0.13 + 0.03 * pulse), Color(MOVE_C, 0.9), true, -1.0, true)
			"stay":
				ci.draw_arc(p, _cell * 0.44, 0, TAU, 32, MOVE_C, 3.0 + 2.0 * pulse, true)
			"advance":
				# 전사: 한 칸 더 전진
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(SKILL_C, 0.16 + 0.12 * pulse))
				ci.draw_circle(p, _cell * (0.15 + 0.03 * pulse), Color(SKILL_C, 0.95), true, -1.0, true)
			"copy":
				# 닌자: 눌러서 이동과 능력을 따라 할 앞 줄 영웅
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(GOLD, 0.2 + 0.12 * pulse))
				ci.draw_arc(p, _cell * 0.44, 0, TAU, 32, GOLD, 3.0 + 2.0 * pulse, true)
			"revive":
				ci.draw_circle(p, _cell * 0.5, Color(SUMMON_C, 0.16 + 0.1 * pulse), true, -1.0, true)
				ci.draw_arc(p, _cell * 0.46, 0, TAU, 32, SUMMON_C, 3.0 + 2.0 * pulse, true)
			"summon", "place", "rise", "return":
				var col := MOVE_C if kind == "place" else SUMMON_C
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(col, 0.2 + 0.14 * pulse))
				ci.draw_circle(p, _cell * 0.1, Color(col, 0.85), true, -1.0, true)
			"mine":
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(SKILL_C, 0.16 + 0.12 * pulse))
				ci.draw_circle(p, _cell * 0.15, Color(0.22, 0.2, 0.28, 0.45 + 0.2 * pulse), true, -1.0, true)
				ci.draw_arc(p, _cell * 0.3, 0, TAU, 28, SKILL_C, 2.5 + 1.5 * pulse, true)
			"mine_off":
				# 이미 지뢰가 있는 칸: 지뢰끼리 터져서 사라짐
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(ATTACK_C, 0.14 + 0.1 * pulse))
				ci.draw_arc(p, _cell * 0.3, 0, TAU, 28, ATTACK_C, 2.5 + 1.5 * pulse, true)
				var q := _cell * 0.14
				ci.draw_line(p + Vector2(-q, -q), p + Vector2(q, q), ATTACK_C, 2.5 + pulse, true)
				ci.draw_line(p + Vector2(-q, q), p + Vector2(q, -q), ATTACK_C, 2.5 + pulse, true)
			"attack", "castle", "fire", "sweep":
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(ATTACK_C, 0.2 + 0.12 * pulse))
				ci.draw_arc(p, _cell * 0.42, 0, TAU, 32, ATTACK_C, 3.0 + 2.0 * pulse, true)
			"swap", "barrier", "exorcise", "carry", "push", "pull", "land", "warp", "curse", "doom", "seal", "steer":
				var col: Color = _mark_color(kind)
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(col, 0.18 + 0.12 * pulse))
				ci.draw_arc(p, _cell * 0.44, 0, TAU, 32, col, 3.0 + 2.0 * pulse, true)
			"wall", "unwall", "break", "turret":
				if from.x < -1.0:
					continue
				var a := _center(from)
				var mid := (a + p) / 2.0
				var perp := Vector2((p - a).y, -(p - a).x).normalized() * _cell * 0.42
				var col := Color("#B8754A") if kind == "wall" else ATTACK_C
				ci.draw_line(mid - perp, mid + perp, Color(col, 0.5 + 0.35 * pulse), maxf(4.0, _cell * 0.16), true)
				if kind != "wall":
					var s := _cell * 0.12
					ci.draw_line(mid + Vector2(-s, -s), mid + Vector2(s, s), Color.WHITE, 3.0, true)
					ci.draw_line(mid + Vector2(-s, s), mid + Vector2(s, -s), Color.WHITE, 3.0, true)
				ci.draw_rect(cell_rect(c).grow(-3.0), Color(col, 0.12 + 0.08 * pulse))


func _mark_color(kind: String) -> Color:
	return {"swap": SWAP_C, "barrier": SHIELD_C, "exorcise": DELETE_C, "carry": SUMMON_C, "push": SKILL_C, "pull": SUMMON_C,
		"land": MOVE_C, "warp": SWAP_C, "curse": PURPLE_DARK, "doom": ATTACK_C, "seal": SWAP_C, "steer": SUMMON_C}.get(kind, SKILL_C)


# ── 그리기: 효과 · 표시 아이콘 (화면) ───────────────────
func _draw_over() -> void:
	if logic == null or _cell <= 0.0:
		return
	# 능력 대상 칸 위의 아이콘 (맞바꾸기 · 봉인 · 해골)
	for c0 in marks:
		var kind := str(marks[c0])
		var ip := _scr(_world(Vector2(HeroLogic.real_cell(c0)), 1.2 * HeroModels.SCALE))
		match kind:
			"swap", "warp":
				_arrows(_over, ip, _cell * 0.16, SWAP_C)
			"seal":
				_lock(_over, ip, _cell * 0.13)
			"exorcise", "curse", "doom":
				_skull(_over, ip, _cell * 0.13)
	# 효과 (도트 효과가 없는 것만: 하트 등)
	for e: Dictionary in _fx:
		if PIXEL.has(str(e["k"])) or str(e["k"]) == "cross":
			continue
		var k := (_time - float(e["t0"])) / float(e["d"])
		if k >= 0.0 and k < 1.0:
			HeroFx.draw(_over, str(e["k"]), _fx_pt(e["a"]), _fx_pt(e["b"]), _cell * 1.2, k, e["c"])


## 도트 효과 (pixelfx). layer 0 = 빛을 옅게 깔기, 1 = 색, 2 = 빛을 더하기
func _draw_pixel_fx(layer: int) -> void:
	if logic == null or _cell <= 0.0:
		return
	var ci: CanvasItem = [_fxg, _fxc, _fxa][layer]
	var unit := _cell / 62.0 * 0.95   # 효과 점 하나의 화면 크기 (판 칸 62px 기준)
	for e: Dictionary in _fx:
		var kind := str(e["k"])
		if not PIXEL.has(kind):
			continue
		var age := _time - float(e["t0"])
		var d := float(e["d"])
		if age < 0.0 or age >= d:
			continue
		var px: Array = PIXEL[kind]
		var sheet: String = px[0]
		var mode: String = px[2]
		var sc := unit * float(px[3])
		var t := age * float(px[1])
		var a := 1.0
		if HeroPixelFx.is_loop(sheet) or mode == "shot":
			a = clampf((d - age) / 0.2, 0.0, 1.0)   # 반복하는 것은 끝에서 흐려지며 사라짐
		var alpha := a * (0.3 if layer == 0 else 1.0)   # 밝은 바닥에서 빛이 하얀 덩어리가 되지 않게 옅게
		var glow := layer != 1
		var pa: Vector2 = e["a"]
		var pb: Vector2 = e["b"]
		match mode:
			"melee":
				var from := _fx_pt(pa)
				var dir := _fx_pt(pb) - from
				var flip := dir.x < -0.5
				var ang := 0.0
				if dir.length() > 1.0:
					ang = atan2(-dir.y, -dir.x) if flip else atan2(dir.y, dir.x)
				HeroPixelFx.draw(ci, sheet, t, from, sc, flip, ang, glow, alpha, PX_ANCHOR)
			"shot":
				# 날아가는 불덩이: 머리가 원점, 꼬리는 뒤로
				var from := _fx_pt(pa)
				var to := _fx_pt(pb)
				var k := clampf(age / d, 0.0, 1.0)
				var dirv := to - from
				var name := "darkball" if Color(e["c"]).b > Color(e["c"]).r else sheet
				HeroPixelFx.draw(ci, name, t, from.lerp(to, k), sc, false, dirv.angle() if dirv.length() > 1.0 else 0.0, glow, alpha)
			"mid":
				var mid := (_scr(_world(pa)) + _scr(_world(pb))) / 2.0
				HeroPixelFx.draw(ci, sheet, t, mid, sc, false, 0.0, glow, alpha)
			"b":
				HeroPixelFx.draw(ci, sheet, t, _scr(_world(pb)), sc, false, 0.0, glow, alpha)
			_:
				HeroPixelFx.draw(ci, sheet, t, _scr(_world(pa)), sc, false, 0.0, glow, alpha)


# ── 그리기: 영웅 표식 · 성 하트 (화면) ──────────────────
## 표식이 있는 영웅들의 상태 (바뀌면 다시 그림)
func _tags_state() -> Array:
	var out: Array = []
	for id: int in _draw_pos:
		if logic.alive(id):
			out.append([id, logic.disabled_by[id], logic.barrier[id], logic.stunned[id], logic.cursed_by[id], logic.sealed[id],
				_shown_kind(id), _checked(id), logic.horse[id], HeroLogic.owner_of(id) == hide_team])
	return out


## 계속 움직이는 표식이 있는지 (도는 별 · 배리어 · 해골 · 표창 · 불)
func _tags_animated() -> bool:
	for p in 2:
		if logic.lives[p] == 1:
			return true
	for id: int in _draw_pos:
		if logic.alive(id) and (logic.disabled_by[id] >= 0 or logic.barrier[id] != 0 or logic.stunned[id] != 0
				or logic.cursed_by[id] >= 0 or _shown_kind(id) != HeroLogic.kind_of(id)):
			return true
	for id: int in _ghost_draw:
		if logic.cursed_by[id] >= 0:
			return true
	return false


func _draw_tags() -> void:
	if logic == null or _cell <= 0.0:
		return
	var ci := _tags
	# 성 하트 · 목숨 1 이면 탑 위 불
	for p in 2:
		var cw := _world(Vector2(HeroLogic.CASTLE[p]))
		HeroArt.draw_hearts(ci, _scr(cw + Vector3(0, 0.98, 0)), _cell * 0.27, logic.lives[p], HeroLogic.START_LIVES)
		if logic.lives[p] == 1:
			for x: float in [-0.3, 0.3]:
				HeroArt._flame(ci, _scr(cw + Vector3(x, 0.62, 0.1)), _cell * 0.16, _time + x * 3.0)
	for id: int in _draw_pos:
		if not logic.alive(id) or HeroLogic.owner_of(id) == hide_team or not _puppets.has(id):
			continue
		var p: HeroPuppet = _puppets[id]
		if not p.visible:
			continue
		var s := p.scale.x / HeroModels.SCALE
		var feet := _scr(Vector3(p.position.x, 0.0, p.position.z))
		var up := Vector2(0, -HeroStage.CQ * _cell * HeroModels.SCALE * s)   # 사람 키 1 만큼 위
		var seat := HeroModels.HORSE_SEAT if logic.horse[id] != 0 else 0.0
		var lift := Vector2(0, -HeroStage.CQ * _cell * p.position.y)
		var head := feet + lift + up * (1.12 + seat)
		var body := feet + lift + up * (0.55 + seat)
		if logic.barrier[id] != 0:
			var wob := 1.0 + 0.035 * sin(_time * 4.0 + id * 0.9)
			var big := _cell * HeroModels.SCALE * (0.56 if seat > 0.0 else 0.48) * s * wob
			HeroArt._bubble(ci, body, big, _cell * 0.33 * HeroModels.SCALE * s)
			for i in 3:
				HeroArt._star(ci, body + HeroArt.bubble_star(_time, id * 0.9, i) * big, _cell * 0.056, Color(0.95, 0.95, 0.95, 0.95))
		if logic.disabled_by[id] >= 0:
			# 기절(전사 옆): 머리 위를 도는 금빛 별
			for i in 3:
				var a := _time * 3.0 + TAU * i / 3.0
				HeroArt._star(ci, head + Vector2(cos(a) * 0.22, -0.1 + sin(a) * 0.06) * _cell * s, _cell * 0.056, GOLD)
		if logic.stunned[id] != 0:
			# 기절(로봇에게 밀림, 1턴): 머리 위 소용돌이와 도는 노란 별
			var sh := head + Vector2(0, -_cell * 0.12)
			ci.draw_arc(sh, _cell * 0.17, 0, TAU, 24, Color(GOLD, 0.65), maxf(1.5, _cell * 0.03), true)
			for i in 3:
				var sa := _time * 4.0 + TAU * i / 3.0
				HeroArt._star(ci, sh + Vector2(cos(sa) * 0.22, sin(sa) * 0.07) * _cell, _cell * 0.1, GOLD)
		if logic.cursed_by[id] >= 0:
			# 저주: 머리 옆에서 일렁이는 해골
			_skull(ci, head + Vector2(_cell * 0.3, -_cell * (0.02 + 0.03 * sin(_time * 4.0))), _cell * 0.14)
		if logic.sealed[id] != 0:
			_lock(ci, feet + Vector2(_cell * 0.32, -_cell * 0.12), _cell * 0.13)
		if _shown_kind(id) != HeroLogic.kind_of(id):
			# 다른 영웅 모습의 닌자: 작은 표창
			var bp := head + Vector2(-_cell * 0.3, _cell * 0.04)
			ci.draw_circle(bp, _cell * 0.15, Color(0.17, 0.15, 0.22, 0.85), true, -1.0, true)
			HeroArt._shuriken(ci, bp, _cell * 0.12, _time)
		if _checked(id):
			_draw_check(ci, head + Vector2(_cell * 0.3, _cell * 0.1))
	# 저주 걸린 유령: 해골
	for id: int in _ghost_draw:
		if logic.cursed_by[id] >= 0 and logic.has_ghost(id):
			var gp := _scr(_world(_ghost_draw[id], 1.15 * HeroModels.SCALE))
			_skull(ci, gp + Vector2(_cell * 0.3, -_cell * 0.03 * sin(_time * 4.0 + id)), _cell * 0.13)


func _draw_check(ci: CanvasItem, p: Vector2) -> void:
	var s := _cell * 0.13
	ci.draw_circle(p, s * 1.2, Color(0.24, 0.2, 0.31, 0.8), true, -1.0, true)
	ci.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.55, 0), p + Vector2(-s * 0.1, s * 0.45), p + Vector2(s * 0.6, -s * 0.45)]),
		Color.WHITE, maxf(1.5, s * 0.35), true)


func _arrows(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(p, s * 1.3, Color.WHITE, true, -1.0, true)
	ci.draw_arc(p, s * 0.75, PI * 0.15, PI * 1.05, 10, col, maxf(2.0, s * 0.3), true)
	ci.draw_arc(p, s * 0.75, PI * 1.15, PI * 2.05, 10, col, maxf(2.0, s * 0.3), true)


## 자물쇠 (봉인)
func _lock(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_circle(p, s * 1.35, Color.WHITE, true, -1.0, true)
	ci.draw_arc(p + Vector2(0, -s * 0.15), s * 0.5, PI, TAU, 14, PURPLE_DARK, maxf(1.5, s * 0.26), true)
	ci.draw_rect(Rect2(p + Vector2(-s * 0.72, -s * 0.15), Vector2(s * 1.44, s * 1.0)), PURPLE_DARK)
	ci.draw_circle(p + Vector2(0, s * 0.3), s * 0.2, Color.WHITE, true, -1.0, true)


func _skull(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_circle(p, s * 1.15, Color.WHITE, true, -1.0, true)
	ci.draw_circle(p + Vector2(-s * 0.38, -s * 0.05), s * 0.28, PURPLE_DARK, true, -1.0, true)
	ci.draw_circle(p + Vector2(s * 0.38, -s * 0.05), s * 0.28, PURPLE_DARK, true, -1.0, true)
	ci.draw_rect(Rect2(p + Vector2(-s * 0.35, s * 0.45), Vector2(s * 0.7, s * 0.3)), PURPLE_DARK)


# ── 입력 ───────────────────────────────────────────────
## 바닥을 누른 칸. 빈 칸인데 그 앞(화면 아래) 칸 영웅의 몸을 누른 것이면 그 영웅 칸
func _gui_input(event: InputEvent) -> void:
	if not input_enabled or logic == null or _cell <= 0.0:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var c := _cell_at(mb.position)
		if logic.in_bounds(c):
			cell_tapped.emit(c)
		accept_event()


func _cell_at(pos: Vector2) -> Vector2i:
	var rel := pos - _scr0
	var f := Vector2(rel.x / _cell + HeroLogic.W / 2.0, rel.y / (_cell * HeroStage.SQ) + HeroLogic.H / 2.0)
	var c := Vector2i(floori(f.x), floori(f.y))
	if flip:
		c = Vector2i(HeroLogic.W - 1 - c.x, HeroLogic.H - 1 - c.y)
	if logic.in_bounds(c) and (marks.has(c) or logic.at(c) >= 0 or HeroLogic.CASTLE.has(c)):
		return c
	# 영웅 몸 (발끝 위로 키만큼, 어깨 폭) 을 눌렀는지: 화면 아래쪽(앞) 영웅부터
	var best := Vector2i(-1, -1)
	var best_y := -INF
	for id: int in _puppets:
		var p: HeroPuppet = _puppets[id]
		if not p.visible or not logic.alive(id):
			continue
		var feet := _scr(Vector3(p.position.x, 0.0, p.position.z))
		var h := HeroStage.CQ * _cell * HeroModels.SCALE * (1.15 + (HeroModels.HORSE_SEAT if logic.horse[id] != 0 else 0.0))
		if absf(pos.x - feet.x) < _cell * 0.3 and pos.y <= feet.y and pos.y >= feet.y - h and feet.y > best_y:
			best_y = feet.y
			best = logic.pos[id]
	return best if best.x >= 0 else c
