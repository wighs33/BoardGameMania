class_name MergeBox
extends Node2D
## 행성 합치기 우주 상자: Godot 2D 물리로 행성이 떨어지고 구르고, 같은 행성 둘이 닿으면 다음 단계 하나로 합쳐짐
## 물리 모양은 그림과 같음: 행성은 동그라미, 토성은 몸 동그라미 + 비스듬한 고리 타원 (그림과 함께 돎)
## 좌표: (0, 0) = 상자 안쪽 왼쪽 위 = 넘침 선의 왼쪽 끝. x 0~W, y 0~H 가 상자 안. 손에 든 행성은 선 위(DROP_Y)에 있음
## 그림은 SpriteAtlas 에 한 번 그려 둔 것을 Sprite2D 로 붙여서 물리 몸과 함께 움직이기만 함 (매 프레임 다시 그리지 않음)
## 물렁함: 부딪쳐 속도가 확 바뀌면 그림이 그 방향으로 눌렸다가 용수철처럼 출렁이며 돌아옴 (그림의 크기 · 각도만 바꿈)
## 재질(MergeLogic.STUFF)마다 달라서 암석 행성은 조금 · 짧게, 가스 행성은 많이 · 느리게 · 오래 출렁임.
## 위에 떨어진 행성에 맞은 쪽도 (가만히 있었어도) 눌림
## 자전: 행성마다 실제 자전 주기 비율로 제자리에서 빙글 돎 (MergeLogic.spin_period). 구르는 것과 따로, 그림 각도만 돌리고
## 토성은 고리 물리 모양도 같이 돌려서 그림과 맞춤.
## 도는 표면은 닿은 행성을 마찰처럼 끌고 감 (_spin_push): 닿은 행성이 표면이 도는 쪽으로 밀려 자리가 퍼져 나감
## 토성 고리: 고리 위 얼음 · 돌 알갱이가 평면 안에서 고리 타원을 따라 돎 (안쪽일수록 빠름, MergeLogic.ring_period). 그림만, 물리는 그대로

signal merged(tier: int, at: Vector2, points: int)   # tier = 새로 생긴 단계 (-1 = 태양 둘이 사라짐)
signal dropped(tier: int)
signal overflowed                                     # 넘침 선 위에 OVER_TIME 동안 머문 행성이 있음 → 끝

const W := 684.0            # 상자 안쪽 폭: 벽(양쪽 WALL)까지 치면 720 화면 양옆에 딱 붙음
const H := 780.0            # 상자 안쪽 높이 (넘침 선 ~ 바닥). 720×1280 화면에 손에 든 지구 자리까지 넣으면 99% 크기로 들어감
const WALL := 18.0          # 벽 두께 (그림)
const WALL_PHYS := 80.0     # 벽 두께 (물리: 두껍게 해서 빠른 행성도 뚫지 않게)
const WALL_UP := 700.0      # 벽은 선 위로도 이만큼 (보이지 않게) 이어져서 행성이 상자 밖으로 넘어가지 않음
const DROP_Y := -76.0       # 손에 든 행성 가운데 높이 (선 위)
const DROP_GAP := 0.5       # 떨어뜨린 뒤 다음 행성이 손에 오기까지 (초)
const GROW := 0.14          # 합쳐진 행성이 제 크기로 커지는 시간
const DANGER := 80.0        # 행성 윗끝이 선 아래 이 거리 안에 오면 선이 깜빡이기 시작
## 원하는 자리에 놓으면 그 자리에 머물게: 튀지 않고(탄력 0), 잘 미끄러지지 않고, 구르는 것 · 움직임이 금방 잦아듦
## (무작위 더미에 떨어뜨려 잰 값: 닿은 뒤 튀어 오르는 속도 평균 101 → 20 px/s, 놓은 자리에서 벗어난 거리 평균 67 → 44 px)
const FRICTION := 0.5
const BOUNCE := 0.0
const LINEAR_DAMP := 0.8    # 움직임 감쇠 (떨어지는 속도는 초당 1200 px 쯤에서 더 빨라지지 않음)
const ANGULAR_DAMP := 3.0   # 구르는 것 감쇠
const SHOCK_REACH := 1.8    # 충격파가 퍼지는 거리: 합쳐진 자리 가운데에서 합쳐진 행성 반지름의 몇 배까지 (고리도 여기서 멈춤)
const SHOCK_PUSH := 200.0   # 가운데에 붙은 행성이 받을 밀림 속도 (px/s). 멀수록 약해져 끝에서 0. 바로 옆 행성은 80~90 쯤
const SHOCK_TIME := 0.35    # 충격파 고리가 퍼지는 시간
const SHOCK_SQUISH := 0.14  # 가운데에 붙은 행성이 눌릴 정도 (바로 옆 행성은 0.06 쯤)
const SQUISH := 1.0 / 8000.0  # 속도 변화 1 px/s 당 눌리는 정도 (재질 배율 gain 을 곱함)
## 재질별 물렁함 (MergeLogic.Stuff 순서)
## gain: 눌리는 정도 배율 · most: 가장 많이 눌릴 때 (지름 대비) · from: 이보다 작은 속도 변화(px/s)는 무시
## w: 출렁이는 빠르기 (rad/s, 작을수록 느릿느릿) · zeta: 잦아드는 정도 (작을수록 오래 출렁)
const JELLY := [
	{"gain": 0.75, "most": 0.11, "from": 60.0, "w": 19.0, "zeta": 0.26},   # 암석: 조금 · 짧게 탱
	{"gain": 0.9, "most": 0.13, "from": 55.0, "w": 17.0, "zeta": 0.24},    # 얼음
	{"gain": 1.5, "most": 0.20, "from": 40.0, "w": 12.0, "zeta": 0.18},    # 얼음 거인
	{"gain": 2.2, "most": 0.26, "from": 30.0, "w": 9.5, "zeta": 0.14},     # 가스 거인: 많이 · 느리게 · 오래 출렁
	{"gain": 2.6, "most": 0.30, "from": 25.0, "w": 8.5, "zeta": 0.12},     # 플라스마 (태양): 가장 물렁
]
const SPIN_DIR := -1.0       # 자전 방향: 화면에서 시계 반대 방향 (모든 행성 같게). 토성 고리 알갱이도 같은 쪽
const SPIN_GRIP := 6.0      # 닿은 행성이 도는 표면 빠르기를 따라잡는 빠르기 (1/s)
const SPIN_PUSH_MAX := 450.0   # 도는 표면이 미는 가속도 한도 (px/s²). 중력(980)의 절반쯤이라 옆 행성을 들어 올리지는 못함
const RING_BITS := 16       # 토성 고리 위 알갱이 수 (셋 중 하나는 돌, 나머지는 얼음)
const LINE_COLOR := Color("#FF6B8A")


class Unit extends RigidBody2D:
	var tier := 0
	var age := 0.0          # 떨어뜨리거나 생긴 뒤 흐른 시간
	var over_t := 0.0       # 넘침 선을 넘은 채 머문 시간
	var grow_t := 1.0       # 합쳐져 커지는 중 (0 → 1)
	var k0 := 1.0           # 커지기 시작한 크기 (제 크기 = 1)
	var k := 1.0            # 지금 크기 (합쳐져 커지는 중에만 1 보다 작음)
	var gone := false       # 합쳐져서 없어짐
	var core := 0.0         # 몸 동그라미 반지름 (제 크기일 때)
	var hull := PackedVector2Array()   # 몸 밖으로 나온 부분의 테두리 (토성 고리, 제 크기 · 몸 기준 좌표)
	var shapes: Array[CollisionShape2D] = []
	var bits: Array[Sprite2D] = []   # 토성 고리 알갱이 (토성 그림의 자식이라 자전 · 물렁함 · 커짐을 따라감)
	var bit_u: Array[float] = []     # 알갱이 자리: 고리 안쪽 0 ~ 바깥 1
	var bit_a: Array[float] = []     # 알갱이가 고리 타원 위에 있는 각도
	var bit_w: Array[float] = []     # 알갱이가 도는 빠르기 (rad/s)
	var sprite: Sprite2D
	var pivot: Node2D       # 그림을 눌린 방향으로 찌그러뜨리는 받침 (sprite 의 부모)
	var wob := 0.0          # 눌린 정도 (+ 눌림, - 늘어남)
	var wob_v := 0.0        # 눌린 정도가 바뀌는 빠르기
	var wob_dir := Vector2.UP   # 눌린 방향 (상자 기준, 부딪친 면에서 바깥쪽)
	var jelly: Dictionary = {}  # 재질별 물렁함 (JELLY 한 줄)
	var last_v := Vector2.ZERO  # 지난 프레임 속도 (부딪침 재기)
	var spin := 0.0         # 자전한 각도 (몸 기준, 구른 각도와 따로)
	var spin_v := 0.0       # 자전 빠르기 (rad/s, 부호 = 방향)

	## 가운데에서 가장 먼 점까지 (제 크기). 토성은 고리 끝까지
	func radius() -> float:
		return MergeArt.reach(tier)

	## 지금 크기로 가장 먼 점까지
	func reach() -> float:
		return radius() * k

	## 윗끝의 y (상자 좌표). 토성은 구르고 자전한 고리까지 셈
	func top() -> float:
		var t := position.y - core * k
		if not hull.is_empty():
			var tr := Transform2D(rotation + spin, position)
			for p in hull:
				t = minf(t, (tr * (p * k)).y)
		return t

	## 아랫끝의 y (테스트 확인용)
	func bottom() -> float:
		var b := position.y + core * k
		if not hull.is_empty():
			var tr := Transform2D(rotation + spin, position)
			for p in hull:
				b = maxf(b, (tr * (p * k)).y)
		return b

	## 고리 끝 한 점 (상자 좌표, 테스트 확인용)
	func ring_point(i: int) -> Vector2:
		return Transform2D(rotation + spin, position) * (hull[i] * k)

	func set_k(v: float) -> void:
		k = v
		for cs in shapes:
			cs.scale = Vector2(v, v)


var logic := MergeLogic.new()
var atlas: SpriteAtlas = null   # null 이면 그림 없이 (헤드리스 테스트)
var units: Array[Unit] = []
var paused := false
var cooldown := 0.0             # 남은 시간 동안은 못 떨어뜨림 (다음 행성이 아직 손에 안 옴)
var aim_x := W / 2.0
var rescued := 0                # 상자 밖으로 밀려나서 안으로 되돌린 횟수 (테스트 확인용)
var danger := 0.0               # 0 = 안전 ~ 1 = 곧 끝남 (선 깜빡임 세기)

var _material: PhysicsMaterial
var _mat: Material = null       # 그려 둔 그림을 찍는 재질 (투명도가 곱해진 색)
var _layer: Node2D              # 행성들
var _fx: Node2D                 # 반짝임
var _held: Sprite2D             # 손에 든 행성
var _guide: Node2D              # 떨어질 자리 점선
var _line: Node2D               # 넘침 선
var _t := 0.0
var _space := RID()
var side_fill := 0.0            # 벽을 바깥으로 더 칠하는 폭 (화면이 더 넓거나 상자를 줄였을 때도 벽이 화면 양끝에 붙게, 그림만)
var _back: Node2D               # 상자 바탕 그림 (한 번만 그림)
var _gravity := Vector2.ZERO    # 한 프레임 속도 변화에서 중력 몫은 빼고 부딪침만 봄
var _held_spin := 0.0           # 손에 든 행성이 자전한 각도 (떨어뜨리면 이어서 돎)
var _spin_rng := RandomNumberGenerator.new()   # 합쳐져 생긴 행성의 처음 자전 각도


func _init() -> void:
	_material = PhysicsMaterial.new()
	_material.friction = FRICTION
	_material.bounce = BOUNCE
	_gravity = (ProjectSettings.get_setting("physics/2d/default_gravity_vector", Vector2.DOWN) as Vector2) \
		* float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	_back = Node2D.new()
	_back.draw.connect(_draw_box.bind(_back))
	add_child(_back)
	_guide = Node2D.new()
	_guide.draw.connect(_draw_guide.bind(_guide))
	add_child(_guide)
	_layer = Node2D.new()
	add_child(_layer)
	_held = Sprite2D.new()
	add_child(_held)
	_line = Node2D.new()
	_line.draw.connect(_draw_line.bind(_line))
	add_child(_line)
	_fx = Node2D.new()
	add_child(_fx)
	_build_walls()
	logic.setup()


func _ready() -> void:
	_space = get_world_2d().space
	if atlas != null:
		_mat = UIKit.premult_material()
		_held.material = _mat
		atlas.rebuilt.connect(_reapply)
	_update_held()


func _exit_tree() -> void:
	# 멈춰 둔 물리 공간을 되살려 둠 (다른 화면이 같은 공간을 씀)
	if _space.is_valid():
		PhysicsServer2D.space_set_active(_space, true)


func _build_walls() -> void:
	var body := StaticBody2D.new()
	body.physics_material_override = _material
	var tall := H + WALL_UP
	for rect: Rect2 in [
			Rect2(-WALL_PHYS, -WALL_UP, WALL_PHYS, tall + WALL_PHYS),          # 왼쪽 벽
			Rect2(W, -WALL_UP, WALL_PHYS, tall + WALL_PHYS),                   # 오른쪽 벽
			Rect2(-WALL_PHYS, H, W + WALL_PHYS * 2.0, WALL_PHYS)]:             # 바닥
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = rect.size
		cs.shape = sh
		cs.position = rect.get_center()
		body.add_child(cs)
	add_child(body)


# ══════════════════════════════════════════════════════
#  진행
# ══════════════════════════════════════════════════════
## 처음부터 다시: 행성을 모두 치우고 새 판
func reset(rng: RandomNumberGenerator = null) -> void:
	for f in units:
		if f.get_parent() == _layer:
			_layer.remove_child(f)
		f.queue_free()
	units.clear()
	for n in _fx.get_children():
		n.queue_free()
	logic.setup(rng)
	if rng != null:
		_spin_rng.seed = rng.seed
	else:
		_spin_rng.randomize()
	cooldown = 0.0
	danger = 0.0
	aim_x = W / 2.0
	rescued = 0
	_update_held()


## 벽을 바깥으로 v 만큼 더 칠함 (상자 좌표). 바뀔 때만 다시 그림
func set_side_fill(v: float) -> void:
	if is_equal_approx(v, side_fill):
		return
	side_fill = v
	_back.queue_redraw()


## 팝업이 떠 있거나 끝났을 때 물리를 통째로 멈춤
func set_paused(p: bool) -> void:
	if p == paused:
		return
	paused = p
	if _space.is_valid():
		PhysicsServer2D.space_set_active(_space, not p)


func can_drop() -> bool:
	return not logic.over and not paused and cooldown <= 0.0


## 손에 든 행성이 떨어질 가로 자리 (상자 안 좌표)
func set_aim(x: float) -> void:
	aim_x = clampf(x, 0.0, W)
	_update_held()


## 벽에 닿지 않게 반지름만큼 안쪽으로
func clamp_x(x: float, tier: int) -> float:
	var r := MergeArt.reach(tier)
	return clampf(x, r + 1.0, W - r - 1.0)


## 손에 든 행성을 떨어뜨림. 못 떨어뜨리면 false
func drop() -> bool:
	if not can_drop():
		return false
	var t := logic.take()
	var f := _make_unit(t, Vector2(clamp_x(aim_x, t), DROP_Y))
	f.spin = _held_spin   # 손에서 돌던 각도 그대로 이어서
	_turn(f)
	_held_spin = _spin_rng.randf() * TAU
	cooldown = DROP_GAP
	_update_held()
	dropped.emit(t)
	return true


## grow_from > 0 이면 그 반지름에서 제 크기로 커지며 생김 (합쳐진 행성)
func _make_unit(tier: int, at: Vector2, vel: Vector2 = Vector2.ZERO, grow_from: float = -1.0) -> Unit:
	var f := Unit.new()
	f.tier = tier
	var r := f.radius()
	f.position = at
	f.linear_velocity = vel
	f.last_v = vel
	f.physics_material_override = _material
	f.linear_damp = LINEAR_DAMP
	f.angular_damp = ANGULAR_DAMP
	var body := MergeLogic.radius(tier)
	f.mass = pow(body / 30.0, 2.0)     # 몸 넓이에 비례 (토성 고리는 뺌)
	f.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	f.contact_monitor = true
	f.max_contacts_reported = 8
	f.spin_v = SPIN_DIR * MergeLogic.spin_speed(tier)
	f.jelly = JELLY[MergeLogic.stuff(tier)]
	f.spin = _spin_rng.randf() * TAU
	f.core = r
	if tier == MergeArt.SATURN:
		f.core = r * MergeArt.SATURN_BODY
		f.hull = MergeArt.saturn_hull(r)
		f.can_sleep = false   # 고리가 계속 돌아서 잠들면 옆 행성을 뚫고 지나감
		f.lock_rotation = true   # 구르지 않게: 구르면 바닥을 미는 고리 때문에 바퀴처럼 굴러가 버림 (그림은 자전으로 계속 돎)
	var circle := CircleShape2D.new()
	circle.radius = f.core
	var cs := CollisionShape2D.new()
	cs.shape = circle
	f.add_child(cs)
	f.shapes.append(cs)
	if not f.hull.is_empty():
		var ring := ConvexPolygonShape2D.new()
		ring.points = f.hull
		var rs := CollisionShape2D.new()
		rs.shape = ring
		f.add_child(rs)
		f.shapes.append(rs)
	if grow_from > 0.0 and grow_from < body:   # 합쳐진 행성 몸 크기에서 제 몸 크기로
		f.grow_t = 0.0
		f.k0 = grow_from / body
		f.set_k(f.k0)
	if atlas != null:
		f.pivot = Node2D.new()
		f.add_child(f.pivot)
		f.sprite = Sprite2D.new()
		f.sprite.material = _mat
		atlas.apply(f.sprite, tier)
		f.pivot.add_child(f.sprite)
		_size_sprite(f)
		if tier == MergeArt.SATURN:
			_add_ring_bits(f)
	_turn(f)
	_layer.add_child(f)
	units.append(f)
	return f


func _physics_process(delta: float) -> void:
	if paused:
		return
	cooldown = maxf(0.0, cooldown - delta)
	if cooldown <= 0.0 and not _held.visible and not logic.over:
		_update_held()
	_keep_inside()
	for f in units:
		f.age += delta
		if f.grow_t < 1.0:
			f.grow_t = minf(1.0, f.grow_t + delta / GROW)
			f.set_k(lerpf(f.k0, 1.0, f.grow_t))
			_size_sprite(f)
		_squish(f, delta)
		f.spin = fposmod(f.spin + f.spin_v * delta, TAU)
		_turn(f)
	_spin_push(delta)
	# 같은 행성 둘이 닿아 있으면 합침 (먼저 찾은 짝부터, 한 행성은 한 번만)
	for f in units.duplicate():
		if f.gone:
			continue
		for b in f.get_colliding_bodies():
			var o := b as Unit
			if o != null and o != f and not o.gone and o.tier == f.tier:
				_merge(f, o)
				break
	_check_over(delta)


func _merge(a: Unit, b: Unit) -> void:
	a.gone = true
	b.gone = true
	var at := (a.position + b.position) / 2.0
	var vel := (a.linear_velocity + b.linear_velocity) / 2.0
	var old := a.tier
	var r_old := MergeLogic.radius(a.tier)   # 합쳐진 행성 몸 크기 (새 행성이 여기서부터 커짐)
	_remove(a)
	_remove(b)
	var before := logic.score
	var t := logic.merge(old)
	if t >= 0:
		var r := MergeArt.reach(t)
		at = Vector2(clampf(at.x, r, W - r), minf(at.y, H - r))   # 벽 · 바닥에 걸쳐 생기지 않게
		var f := _make_unit(t, at, vel * 0.5, r_old)
		f.age = MergeLogic.SETTLE   # 합쳐져 생긴 행성은 바로 넘침을 셈
	var big := MergeLogic.radius(maxi(t, old))
	_shock(at, big, 1.6 if t < 0 else 1.0)   # 태양 둘이 사라질 때(초신성)는 더 세게
	_pop(at, big)
	merged.emit(t, at, logic.score - before)


## 충격파: 합쳐진 자리에서 고리가 퍼지고, 닿는 행성은 바깥쪽으로 살짝 밀려남 (밀리면 물렁하게 출렁임)
## r: 합쳐진 행성 반지름, power: 세기 배율
func _shock(at: Vector2, r: float, power: float = 1.0) -> void:
	var reach := r * SHOCK_REACH * power
	for o in units:
		if o.gone or o.grow_t < 1.0:   # 방금 생긴 행성(가운데)은 그대로
			continue
		var d := o.position - at
		var dist := d.length() - o.reach()
		if dist >= reach or d.length() < 0.001:
			continue
		var fall := 1.0 - maxf(0.0, dist) / reach
		o.linear_velocity += d.normalized() * SHOCK_PUSH * power * fall
		o.last_v = o.linear_velocity   # 밀린 속도를 부딪침으로 다시 세지 않게
		_kick(o, d.normalized(), SHOCK_SQUISH * power * fall * o.jelly.gain)
	if atlas == null:
		return
	var s := Sprite2D.new()
	s.material = _mat
	atlas.apply(s, MergeArt.WAVE)
	s.position = at
	var k := atlas.base_scale() / MergeArt.WAVE_R
	s.scale = Vector2.ONE * k * r * 0.9
	s.modulate.a = 0.6
	_fx.add_child(s)
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector2.ONE * k * reach, SHOCK_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, SHOCK_TIME)
	tw.chain().tween_callback(s.queue_free)


## 물렁하게: 한 프레임 속도 변화(중력 몫 뺌)가 크면 부딪친 것 → 그 방향으로 눌렀다가 감쇠 용수철로 출렁이며 제 모양
## 물리 모양은 그대로이고 그림만 찌그러짐
func _squish(f: Unit, delta: float) -> void:
	var dv := f.linear_velocity - f.last_v - _gravity * delta
	f.last_v = f.linear_velocity
	var hit := dv.length()
	var j := f.jelly
	if hit > j.from:
		_kick(f, dv / hit, (hit - j.from) * SQUISH * j.gain)
		_hit_back(f, dv / hit, hit)
	if f.wob == 0.0 and f.wob_v == 0.0:
		return
	var w: float = j.w
	f.wob_v += (-w * w * f.wob - 2.0 * j.zeta * w * f.wob_v) * delta
	f.wob = clampf(f.wob + f.wob_v * delta, -j.most, j.most)
	if absf(f.wob) < 0.002 and absf(f.wob_v) < 0.05:
		f.wob = 0.0
		f.wob_v = 0.0
	_bend(f)


## f 가 dir 쪽으로 세게 밀렸으면, 민 상대 행성(f 아래 · 옆에 닿아 있는 것)도 눌림. 가만히 바닥에 있던 행성도 위에 떨어진 행성에 눌리게.
## 받은 세기 = f 의 속도 변화 × √(f 무게 / 상대 무게): 무거울수록 덜 받지만, 가스 행성은 물렁해서 그래도 많이 눌림
## 눌리는 방향은 부딪친 쪽에서 안쪽 (반대편 끝은 제자리, 바닥에 놓인 행성은 바닥에 붙은 채 윗면이 꺼짐)
func _hit_back(f: Unit, dir: Vector2, hit: float) -> void:
	for b in f.get_colliding_bodies():
		var o := b as Unit
		if o == null or o.gone:
			continue
		var to := f.position - o.position
		if to.length() < 0.001 or to.normalized().dot(dir) < 0.5:   # f 를 이쪽으로 민 상대만
			continue
		var felt := hit * sqrt(f.mass / o.mass)
		if felt > o.jelly.from:
			_kick(o, to.normalized(), (felt - o.jelly.from) * SQUISH * o.jelly.gain)


## dir 방향으로 kick 만큼 눌리게 출렁임을 시작 (이미 더 크게 출렁이는 중이면 그대로). 재질의 가장 많이 눌릴 때를 넘지 않음
func _kick(f: Unit, dir: Vector2, kick: float) -> void:
	var w: float = f.jelly.w
	kick = minf(kick, f.jelly.most)
	var now := maxf(absf(f.wob), absf(f.wob_v) / (w * 1.4))   # 지금 출렁임 세기 (막 시작해 아직 안 눌렸어도 셈)
	if kick > now:
		f.wob_dir = dir
		f.wob_v = kick * w * 1.4   # 첫 출렁임이 kick 만큼 눌리게


## 그림을 눌린 방향으로 찌그러뜨림: 받침을 그 방향으로 돌려 납작하게 하고 그림은 거꾸로 돌려 놓음.
## 닿은 쪽 끝은 제자리에 두어서 눌릴 때 바닥에서 떠 보이지 않게
func _bend(f: Unit) -> void:
	if f.pivot == null:
		return
	if f.wob == 0.0:
		f.pivot.transform = Transform2D.IDENTITY
		f.sprite.rotation = f.spin
		return
	var n := f.wob_dir.rotated(-f.rotation)
	var a := n.angle()
	f.pivot.rotation = a
	f.pivot.scale = Vector2(1.0 - f.wob, 1.0 + f.wob * 0.7)
	f.pivot.position = -n * f.core * f.k * f.wob
	f.sprite.rotation = f.spin - a


## 자전이 닿은 행성을 밂: 도는 표면이 마찰로 끌고 가듯, 닿은 행성을 그 자리 표면이 움직이는 쪽(접선)으로 밀어서 자리가 퍼져 나감.
## 세기 = 닿은 자리 표면 빠르기 (자전 빠르기 × 가운데에서 닿은 자리까지): 목성 203 · 토성 161(고리 끝은 209) · 천왕성 82 ·
## 해왕성 74 · 지구 41 · 화성 27 px/s, 명왕성 · 태양은 아주 조금, 달 · 수성 · 금성은 1 px/s 도 안 돼서 밀지 않음.
## 닿은 행성의 미끄러지는 빠르기가 표면 빠르기를 따라잡을 때까지 밀고, 무거운 쪽은 덜 밀림 (힘 = 가속도 × 가벼운 쪽 무게).
## 민 행성은 같은 힘으로 반대쪽으로 밀림. 밀린 행성은 돌지 않고 자리만 옮겨짐. 바닥 · 벽은 밀지 않음 (도는 행성이 굴러가지 않게)
func _spin_push(delta: float) -> void:
	for f in units:
		if f.gone or f.spin_v == 0.0:
			continue
		for b in f.get_colliding_bodies():
			var o := b as Unit
			if o == null or o == f or o.gone:
				continue
			var d := o.position - f.position
			var dist := d.length()
			if dist < 0.001:
				continue
			var n := d / dist
			var r := clampf(dist - o.core * o.k, f.core * f.k, f.reach())   # 가운데에서 닿은 자리까지 (토성은 고리에서 닿으면 더 멂)
			var surf := Vector2(-n.y, n.x) * (f.spin_v * r)   # 닿은 자리 표면이 움직이는 속도
			var speed := surf.length()
			if speed < 1.0:
				continue
			var t := surf / speed
			var slip := speed - (o.linear_velocity - f.linear_velocity).dot(t)   # 닿은 행성이 표면을 아직 못 따라잡은 만큼
			if slip <= 0.0:
				continue
			var force := minf(slip * SPIN_GRIP, SPIN_PUSH_MAX) * minf(o.mass, f.mass)
			o.linear_velocity += t * (force / o.mass * delta)
			f.linear_velocity -= t * (force / f.mass * delta)


## 자전한 각도를 그림에 (눌린 받침이 돌아간 만큼 빼서) 놓고, 토성은 고리 물리 모양도 같은 각도로 돌림
func _turn(f: Unit) -> void:
	for i in range(1, f.shapes.size()):
		f.shapes[i].rotation = f.spin
	if f.sprite != null:
		f.sprite.rotation = f.spin - f.pivot.rotation


## 쌓인 더미에 눌려 벽 · 바닥 밖으로 밀려난 행성을 상자 안으로 되돌림 (드문 일, 안전장치)
func _keep_inside() -> void:
	for f in units:
		var p := f.position
		if p.x >= 0.0 and p.x <= W and p.y <= H:
			continue
		var r := f.reach()
		var to := Vector2(clampf(p.x, r, W - r), minf(p.y, H - r))
		# 물리 몸은 position 을 바꿔도 물리 쪽 자리가 덮어써서, 물리 서버에 바로 옮김
		PhysicsServer2D.body_set_state(f.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(f.rotation, to))
		PhysicsServer2D.body_set_state(f.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		f.position = to
		rescued += 1


## 물리 공간에서 바로 빼냄 (queue_free 만 하면 이번 프레임 물리에 남아서 새 행성을 세게 밀어냄)
func _remove(f: Unit) -> void:
	units.erase(f)
	if f.get_parent() == _layer:
		_layer.remove_child(f)
	f.queue_free()


func _check_over(delta: float) -> void:
	var worst := 0.0
	var near := INF
	for f in units:
		var top := f.top()
		f.over_t = MergeLogic.tick_over(f.over_t, f.age, top, delta)
		worst = maxf(worst, f.over_t)
		if f.age >= MergeLogic.SETTLE:
			near = minf(near, top)
	if worst > 0.0:
		danger = 0.5 + 0.5 * worst / MergeLogic.OVER_TIME
	elif near < DANGER:
		danger = 0.5 * (1.0 - near / DANGER)
	else:
		danger = 0.0
	if worst >= MergeLogic.OVER_TIME and not logic.over:
		logic.over = true
		_held.visible = false
		_guide.visible = false
		overflowed.emit()


# ══════════════════════════════════════════════════════
#  그림
# ══════════════════════════════════════════════════════
func _process(delta: float) -> void:
	_t += delta
	# 넘침 선: 위험할수록 진하고 빠르게 깜빡임 (색만 바꿈, 다시 그리지 않음)
	var a := 0.4
	if danger > 0.0:
		a = 0.55 + 0.45 * absf(sin(_t * (4.0 + danger * 8.0)))
	_line.modulate = Color(1, 1, 1, a)
	if _held.visible:
		_held.position.y = DROP_Y + sin(_t * 3.0) * 3.0
		if not paused:
			_held_spin = fposmod(_held_spin + SPIN_DIR * MergeLogic.spin_speed(logic.current) * delta, TAU)
			_held.rotation = _held_spin
	# 토성 고리 알갱이: 고리 타원을 따라 돎 (자리만 옮김, 다시 그리지 않음)
	if not paused and atlas != null:
		for f in units:
			if f.bits.is_empty():
				continue
			for i in f.bits.size():
				f.bit_a[i] = fposmod(f.bit_a[i] + f.bit_w[i] * delta, TAU)
			_place_bits(f)


func _update_held() -> void:
	var show := not logic.over and cooldown <= 0.0
	_held.visible = show and atlas != null
	_guide.visible = show
	var x := clamp_x(aim_x, logic.current)
	_guide.position.x = x
	if atlas != null and atlas.count() > 0:
		atlas.apply(_held, logic.current)
	_held.position = Vector2(x, DROP_Y)
	_held.rotation = _held_spin


func _size_sprite(f: Unit) -> void:
	if f.sprite == null or atlas == null:
		return
	var k := f.k
	if f.grow_t < 1.0:
		k *= 1.0 + 0.1 * sin(f.grow_t * PI)
	f.sprite.scale = Vector2.ONE * atlas.base_scale() * k


## 그림 모음을 다시 그렸으면 붙여 둔 그림도 다시 붙임
func _reapply() -> void:
	for f in units:
		if f.sprite != null:
			atlas.apply(f.sprite, f.tier)
			_size_sprite(f)
			_dress_bits(f)
			_place_bits(f)
	_update_held()


## 토성 고리 알갱이를 얹음: 고리 안쪽부터 바깥까지 고르게, 각도는 겹치지 않게 흩어 놓음
func _add_ring_bits(f: Unit) -> void:
	for i in RING_BITS:
		var s := Sprite2D.new()
		s.material = _mat
		s.rotation = MergeArt.SATURN_TILT   # 고리처럼 비스듬히 누운 납작한 알갱이
		f.sprite.add_child(s)
		f.bits.append(s)
		var u := fposmod(0.17 + i * 0.618034, 1.0)
		f.bit_u.append(u)
		f.bit_a.append(fposmod(i * 2.399963 + _spin_rng.randf_range(-0.2, 0.2), TAU))
		f.bit_w.append(SPIN_DIR * TAU / MergeLogic.ring_period(u))
	_dress_bits(f)
	_place_bits(f)


## 알갱이에 그림을 붙임: 셋 중 하나는 돌, 나머지는 얼음. 크기는 조금씩 다르고 고리처럼 납작하게
func _dress_bits(f: Unit) -> void:
	for i in f.bits.size():
		var s := f.bits[i]
		atlas.apply(s, MergeArt.RING_ROCK if i % 3 == 0 else MergeArt.RING_ICE)
		var k := 0.95 + 0.45 * fposmod(i * 0.381966, 1.0)
		s.scale = Vector2(k, k * 0.62)   # 부모(토성 그림)가 이미 그림 모음 배율이라 여기선 알갱이 크기만


## 알갱이를 고리 위 제자리에 (몸 뒤로 지나가는 동안은 숨김)
func _place_bits(f: Unit) -> void:
	var r := f.radius()
	var to_px := 1.0 / atlas.base_scale()   # 토성 그림 안 좌표 = 그림 모음 픽셀
	for i in f.bits.size():
		var s := f.bits[i]
		s.position = MergeArt.ring_point(r, f.bit_u[i], f.bit_a[i]) * to_px
		var a := MergeArt.ring_bit_alpha(r, f.bit_u[i], f.bit_a[i])
		s.modulate = Color(a, a, a, a)   # 투명도가 곱해진 색으로 섞으므로 색도 같이 곱함
		s.visible = a > 0.0


## 합쳐진 자리에 반짝임 (그려 둔 그림을 키우며 흐리게)
func _pop(at: Vector2, r: float) -> void:
	if atlas == null:
		return
	var s := Sprite2D.new()
	s.material = _mat
	atlas.apply(s, MergeArt.POP)
	s.position = at
	var base := atlas.base_scale() * r / 60.0
	s.scale = Vector2.ONE * base * 0.6
	_fx.add_child(s)
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector2.ONE * base * 1.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(s.queue_free)


## 우주 상자: 짙은 남색 밤하늘 + 보라 테두리 + 작은 별 (한 번만 그림)
func _draw_box(ci: Node2D) -> void:
	var wall := Color("#5B4FC4")
	var inside := Color("#1C1F45")
	var side := WALL + side_fill
	var outer := Rect2(-side, -14.0, W + side * 2.0, H + 14.0 + WALL)
	UIKit.draw_rbox(ci, Rect2(outer.position + Vector2(0, 8), outer.size), wall.darkened(0.35), 30)
	UIKit.draw_rbox(ci, outer, wall, 30)
	UIKit.draw_rbox(ci, Rect2(-side + 5, -10.0, 8, H * 0.6), Color(1, 1, 1, 0.25), 4)
	UIKit.draw_rbox(ci, Rect2(0, -14.0, W, H + 14.0), inside, 22)
	ci.draw_rect(Rect2(0, -14.0, W, 30.0), inside)
	# 옅은 성운 두 덩이 (상자 안쪽으로 잘라 냄: 벽 밖으로 번지지 않게)
	var clip := PackedVector2Array([Vector2(0, -14), Vector2(W, -14), Vector2(W, H), Vector2(0, H)])
	for nb: Array in [[Vector2(140, 260), 170.0, Color("#3A2F7A")], [Vector2(470, 600), 200.0, Color("#23407A")]]:
		for k in 8:
			var rr: float = nb[1] * (1.0 - k * 0.11)
			var disk := PackedVector2Array()
			for i in 48:
				disk.append(nb[0] + Vector2.from_angle(TAU * i / 48.0) * rr)
			for part in Geometry2D.intersect_polygons(disk, clip):
				ci.draw_colored_polygon(part, Color(nb[2], 0.09))
	# 작은 별 (자리는 늘 같게)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 70:
		var p := Vector2(rng.randf_range(8.0, W - 8.0), rng.randf_range(0.0, H - 8.0))
		var s := rng.randf_range(1.0, 2.6)
		ci.draw_circle(p, s, Color(1, 1, 1, rng.randf_range(0.25, 0.7)), true, -1.0, true)
	for k in 6:
		var p := Vector2(rng.randf_range(30.0, W - 30.0), rng.randf_range(30.0, H - 60.0))
		var s := rng.randf_range(5.0, 8.0)
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.22, -s * 0.22), p + Vector2(s, 0),
			p + Vector2(s * 0.22, s * 0.22), p + Vector2(0, s), p + Vector2(-s * 0.22, s * 0.22), p + Vector2(-s, 0),
			p + Vector2(-s * 0.22, -s * 0.22)]), Color(1, 1, 0.9, 0.6))


## 넘침 선: 상자 위쪽 끝의 빨간 점선 (한 번만 그리고 modulate 로 깜빡임)
func _draw_line(ci: Node2D) -> void:
	var x := 0.0
	while x < W:
		ci.draw_line(Vector2(x, 0), Vector2(minf(x + 18.0, W), 0), LINE_COLOR, 4.0, true)
		x += 30.0


## 떨어질 자리 안내: 손에 든 행성 아래로 내려가는 옅은 점선 (한 번만 그리고 자리만 옮김)
func _draw_guide(ci: Node2D) -> void:
	var y := DROP_Y
	while y < H:
		var c := Color(0.55, 0.45, 0.6, 0.28) if y < 0.0 else Color(1, 1, 1, 0.22)
		ci.draw_line(Vector2(0, y), Vector2(0, minf(y + 14.0, H)), c, 3.0, true)
		y += 26.0
