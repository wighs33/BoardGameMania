class_name HeroPuppet
extends Node3D
## 히어로 체스 말 하나: 영웅키우기와 똑같은 얼굴 없는 사람(GrowPerson)에 그 영웅을 알아보는 물건을 달아 줌.
## 기사가 말을 타면 말 위에 앉힘. 판이 자리 · 방향 · 크기를 정해 주면, 걷기 · 숨쉬기 · 날개 살랑임은 여기서 함.
## 크기 HeroModels.SCALE, 앞쪽 -Z

var kind := -1
var look := ""
var mounted := false
var person: GrowPerson
var horse: Node3D
## 이번 프레임에 움직인 빠르기 (판 단위/초). 0 보다 크면 걷거나 말이 달림
var speed := 0.0

var _sways: Array = []        # [노드, 흔들 정보]
var _bulb: MeshInstance3D     # 로봇 안테나 불빛
var _lines: Array = []        # 선 색으로 칠하는 도형 (표창 가운데 · 대검 홈 · 주교관 십자)
var _greys: Array = []        # 회색으로 칠하는 도형 (닌자 머리띠)
var _t := randf() * 10.0
var _gait := 0.0              # 말 다리 흔들림 단계
var _rest := 0.0              # 0 = 서 있음, 1 = 걸음 (부드럽게)
var _spin_t := -1.0           # 한 바퀴 도는 중이면 흐른 시간
var _spin_len := 0.5
var _excite := 0.0            # 남은 시간 동안 날개 · 끈을 세게 퍼덕임
var _sway_t := randf() * 10.0 # 살랑임 단계
var _great: Node3D            # 전사가 등에 멘 대검 (공격할 때 뽑아 두 손으로 내려침)
var _great_back := Transform3D()
var _cleave_t := -1.0         # 대검을 뽑아 휘두르는 중이면 흐른 시간
var _cleave_len := 0.5


## 모습을 맞춤: 영웅 종류 · 색 묶음 · 말 탐. 종류나 말이 바뀌면 사람을 새로 만듦 (무대에 놓이기 전이면 놓일 때)
func dress(k: int, look_name: String, ride: bool) -> void:
	if k != kind or ride != mounted or person == null:
		kind = k
		mounted = ride
		look = look_name
		if is_inside_tree():
			_build()
	elif look_name != look:
		look = look_name
		person.look = look
		_paint_lines()


func _ready() -> void:
	if person == null and kind >= 0:
		_build()


func _build() -> void:
	if person != null:
		person.queue_free()
	person = GrowPerson.new()
	person.flash_look = HeroModels.FLASH   # 윤곽선 셰이더가 다른 영웅키우기 flash 를 쓰면 처음 맞을 때 셰이더를 새로 준비하느라 멈칫함
	person.look = look
	add_child(person)
	_sways.clear()
	_lines.clear()
	_great = null
	_cleave_t = -1.0
	_greys.clear()
	_bulb = null
	horse = null
	var it := HeroModels.items(kind)
	person.arm_hold = it["hold"]
	for which: String in it["shapes"]:
		person.set_shape(which, it["shapes"][which][0], it["shapes"][which][1])
	for e: Array in it["list"]:
		person.equip(e[0], e[1])
		if e[2] != null:
			_sways.append([e[0], e[2]])
		if (e[0] as Node3D).name == "Greatsword":
			_great = e[0]
			_great_back = _great.transform
		var b := (e[0] as Node3D).get_node_or_null("Bulb")
		if b != null:
			_bulb = b
		for m: Node in (e[0] as Node3D).get_children():
			if m.has_meta("line"):
				_lines.append(m)
			elif m.has_meta("grey"):
				_greys.append(m)
	if mounted:
		horse = HeroModels.horse()
		person.equip(horse, "root")
		person.seat = HeroModels.HORSE_SEAT
		person.ride = 1.0
	if _bulb != null:
		_bulb.material_override = HeroModels.body_mat(look)
	_paint_lines()


## 대검: 팔을 들어 올리는 동안 등에서 뽑아 오른손에 (날이 팔을 따라 이어지게), 내려친 뒤 다시 등에 멤
func _update_cleave(delta: float) -> void:
	_cleave_t += delta
	var g := _cleave_t / _cleave_len
	var in_hand := g >= 0.12 and g < 0.88
	var parent := person.hand(1) if in_hand else person.body()
	if _great.get_parent() != parent:
		_great.reparent(parent, false)
		# 손에서는 손잡이를 쥐고 날이 팔 끝으로 뻗음 (대검 노드의 +Y 가 손잡이 쪽)
		_great.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 0)) if in_hand else _great_back
	if g >= 1.0:
		_cleave_t = -1.0


func _paint_lines() -> void:
	for m: MeshInstance3D in _lines:
		m.material_override = HeroModels.line_mat(look)
	for m: MeshInstance3D in _greys:
		m.material_override = HeroModels.body_mat(HeroModels.grey_look(look))


## 쓰러짐 (사라지는 영웅)
func knock_out() -> void:
	if person != null:
		person.knock_out()


## 몸짓 (GrowPerson.gesture). "spin" 이면 몸 전체가 한 바퀴 돎. 천사는 몸짓하는 동안 날개를 퍼덕임
func gesture(name: String, length: float) -> void:
	if person == null:
		return
	person.gesture(name, length)
	if name == "cleave" and _great != null:
		_cleave_t = 0.0
		_cleave_len = length
	if name == "spin":
		_spin_t = 0.0
		_spin_len = length
	if kind == HeroLogic.Kind.ANGEL:
		excite(length)


## 맞음: 뒤로 휘청하며 잠깐 회색으로 번쩍
func hurt() -> void:
	if person != null:
		person.hurt()


## t 초 동안 날개 · 머리띠 끈 같은 흔들리는 물건을 세게 퍼덕임
func excite(t: float) -> void:
	_excite = maxf(_excite, t)


func _process(delta: float) -> void:
	if person == null:
		return
	_t += delta
	var sc := maxf(scale.x, 0.01)
	_rest = lerpf(_rest, 1.0 if speed > 0.05 else 0.0, 1.0 - exp(-10.0 * delta))
	# 말을 타면 사람은 걷지 않고 말 다리가 움직임
	person.speed = 0.0 if mounted else speed / sc
	_excite = maxf(_excite - delta, 0.0)
	var hard := 1.0 if _excite > 0.0 else 0.0
	_sway_t += delta * (1.0 + 2.0 * hard)   # 퍼덕일 때는 세 배 빠르게 (단계는 이어지게)
	for s: Array in _sways:
		var n: Node3D = s[0]
		var info: Dictionary = s[1]
		var r: Vector3 = info["base"]
		r[int(info["axis"])] += sin(_sway_t * float(info["speed"])) * float(info["amp"]) * (1.0 + 1.2 * hard)
		n.rotation = r
	if _cleave_t >= 0.0:
		_update_cleave(delta)
	if _spin_t >= 0.0:
		_spin_t += delta
		var k := minf(_spin_t / _spin_len, 1.0)
		person.rotation.y = TAU * smoothstep(0.0, 1.0, k)
		if k >= 1.0:
			_spin_t = -1.0
			person.rotation.y = 0.0
	if _bulb != null:
		_bulb.material_override = HeroModels.body_mat(HeroModels.other_look(look) if HeroArt.robot_on(_t) else look)
	if horse != null:
		if speed > 0.05:
			_gait = wrapf(_gait + speed / sc * delta / 0.5 * TAU, 0.0, TAU)
		var legs: Array = horse.get_meta("legs")
		for i in legs.size():
			var sw := sin(_gait + (0.0 if i == 0 or i == 3 else PI)) * 0.6 * _rest
			(legs[i] as Node3D).rotation.x = sw
		(horse.get_meta("tail") as Node3D).rotation.z = sin(_t * 3.0) * 0.18
		horse.position.y = absf(sin(_gait)) * 0.04 * _rest
		person.seat = HeroModels.HORSE_SEAT + horse.position.y
