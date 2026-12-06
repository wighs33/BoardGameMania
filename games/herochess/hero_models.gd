class_name HeroModels
extends RefCounted
## 히어로 체스 3D 모양: 영웅키우기와 똑같은 사람(GrowPerson)에 다는 영웅별 물건, 기사의 말, 성 · 포탑 · 지뢰 · 십자가 · 벽.
## 모두 영웅키우기처럼 빛을 안 받는 한 가지 색 + 화면 기준 윤곽선 (색 묶음 = GrowPerson look).
## 흰 편 = 흰 몸에 검은 선, 검은 편 = 검은 몸에 흰 선. 길이 단위는 사람 키 ≈ 1.07, 앞쪽 -Z
##   기사: 창 (말을 타면 말 위)   병사: 칼 · 둥근 방패   천사: 머리 위 고리 · 날개   마법사: 챙 달린 높은 고깔 · 구슬 지팡이
##   성직자: 주교관 · 십자 지팡이 로봇: 각진 몸통 · 팔다리 · 안테나 · 귀 나사 · 태엽   전사: 뿔 투구 · 등의 대검  닌자: 회색 머리띠 · 양손 표창
##   사신: 큰 낫               건축가: 긴 손잡이 망치

const K := HeroLogic.Kind
const SCALE := 1.0        # 판 위 사람 크기 (칸 = 1)

# 색 묶음: [몸 색, 선 색]
const WHITE := "hc_white"
const BLACK := "hc_black"
const LOOKS := {
	"hc_white": [Color(0.98, 0.98, 0.98), Color(0.05, 0.05, 0.05)],
	"hc_black": [Color(0.06, 0.06, 0.06), Color(1, 1, 1)],
	"hc_white_bound": [Color(0.7, 0.7, 0.7), Color(0.05, 0.05, 0.05)],   # 무력: 회색으로 바램
	"hc_black_bound": [Color(0.38, 0.38, 0.38), Color(1, 1, 1)],
	"hc_dark": [Color(0.17, 0.09, 0.27), Color(0.8, 0.55, 1.0)],         # 흑기사
	"hc_grey_w": [Color(0.55, 0.55, 0.55), Color(0.05, 0.05, 0.05)],     # 회색 물건 (닌자 머리띠): 흰 편은 검은 선
	"hc_grey_b": [Color(0.5, 0.5, 0.5), Color(1, 1, 1)],                 # 검은 편은 흰 선
	"hc_flash": [Color(0.55, 0.55, 0.55), Color(1, 1, 1)],               # 맞는 순간 번쩍 (영웅키우기 flash 와 같은 색, 윤곽선만 히어로 체스 것)
}
const FLASH := "hc_flash"

const OUTLINE := preload("res://games/herochess/hero_outline.gdshader")

static var _ready_looks := false
static var _meshes := {}
static var _line_mats := {}
static var _merged := {}   # 합친 도형 (같은 조각 · 같은 자리면 다시 씀)


## 색 묶음을 GrowPerson 에 등록 (한 번만). 윤곽선은 그림자 계산에 안 들어가는 히어로 체스 것으로 바꿈
static func init_looks() -> void:
	if _ready_looks:
		return
	_ready_looks = true
	for n: String in LOOKS:
		(GrowPerson.look_material(n).next_pass as ShaderMaterial).shader = OUTLINE
		GrowPerson.set_colors(LOOKS[n][0], LOOKS[n][1], 2.0, n)


## 편 p 의 색 묶음 (무력 · 흑기사면 그 모습)
static func look_of(p: int, bound: bool = false, dark: bool = false) -> String:
	if dark:
		return "hc_dark"
	var base := WHITE if p == HeroArt.white_team else BLACK
	return base + "_bound" if bound else base


## 회색 물건의 색 묶음 (윤곽선은 그 편 선 색)
static func grey_look(look: String) -> String:
	return "hc_grey_w" if look.begins_with(WHITE) else "hc_grey_b"


## 반대 편 색 묶음 (로봇 불빛처럼 깜빡일 때)
static func other_look(look: String) -> String:
	return BLACK if look.begins_with(WHITE) else WHITE


static func body_mat(look: String) -> StandardMaterial3D:
	init_looks()
	return GrowPerson.look_material(look)


## 선 색 한 가지로 칠하는 재질 (성 문 · 포탑 눈처럼 몸에 그린 무늬)
static func line_mat(look: String) -> StandardMaterial3D:
	if not _line_mats.has(look):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = LOOKS[look][1]
		_line_mats[look] = m
	return _line_mats[look]


# ══════════════════════════════════════════════════════
#  도형 (윤곽선이 모서리에서 끊기지 않게 법선을 평균낸 것)
# ══════════════════════════════════════════════════════
## 같은 자리 꼭짓점의 법선을 평균: 몸 재질은 빛을 안 받아 겉모습은 그대로고, 윤곽선 껍데기만 이어짐
static func _smooth(src: PrimitiveMesh) -> ArrayMesh:
	var arrays := src.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var acc := {}
	for i in verts.size():
		var k := (verts[i] * 2000.0).round()
		acc[k] = acc.get(k, Vector3.ZERO) + norms[i]
	for i in verts.size():
		var n: Vector3 = acc[(verts[i] * 2000.0).round()]
		norms[i] = n.normalized() if n.length() > 0.0001 else norms[i]
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func _cached(key: String, maker: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = maker.call()
	return _meshes[key]


static func cyl(top: float, bottom: float, h: float, seg: int = 12) -> Mesh:
	return _cached("cyl%s_%s_%s_%d" % [top, bottom, h, seg], func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = seg
		m.rings = 1
		return _smooth(m))


static func box(s: Vector3) -> Mesh:
	return _cached("box%s" % s, func() -> Mesh:
		var m := BoxMesh.new()
		m.size = s
		return _smooth(m))


static func cap(r: float, h: float) -> Mesh:
	return _cached("cap%s_%s" % [r, h], func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		m.radial_segments = 10
		m.rings = 3
		return m)


static func ball(r: float, half: bool = false) -> Mesh:
	return _cached("ball%s_%s" % [r, half], func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r if half else r * 2.0
		m.is_hemisphere = half
		m.radial_segments = 16
		m.rings = 8
		return _smooth(m) if half else m)


static func torus(inner: float, outer: float) -> Mesh:
	return _cached("tor%s_%s" % [inner, outer], func() -> Mesh:
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 24
		m.ring_segments = 8
		return m)


## 원호를 따라 휘며 가늘어지는 관 (XY 평면, 원 중심 = 원점, 반지름 R, 각 a0 → a1, 굵기 r0 → r1).
## 끝은 뾰족하게 닫음. 납작하게 하려면 노드 scale.z 를 줄임
static func arc_tube(R: float, a0: float, a1: float, r0: float, r1: float) -> Mesh:
	return _cached("arc%s_%s_%s_%s_%s" % [R, a0, a1, r0, r1], func() -> Mesh:
		const SEG := 16
		const RING := 8
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var dir := signf(a1 - a0)
		var ends := []
		for i in SEG + 1:
			var t := float(i) / SEG
			var a := lerpf(a0, a1, t)
			var c := Vector3(R * cos(a), R * sin(a), 0.0)
			var tangent := Vector3(-sin(a), cos(a), 0.0) * dir
			var side := tangent.cross(Vector3.BACK).normalized()
			var r := lerpf(r0, r1, t)
			for j in RING:
				var phi := TAU * j / RING
				var n := side * cos(phi) + Vector3.BACK * sin(phi)
				st.set_normal(n)
				st.add_vertex(c + n * r)
			if i == 0:
				ends.append([c, -tangent, r])
			elif i == SEG:
				ends.append([c, tangent, maxf(r, 0.004)])
		for i in SEG:
			for j in RING:
				var a := i * RING + j
				var b := i * RING + (j + 1) % RING
				st.add_index(a)
				st.add_index(b)
				st.add_index(a + RING)
				st.add_index(b)
				st.add_index(b + RING)
				st.add_index(a + RING)
		for e in 2:
			var c: Vector3 = ends[e][0]
			var out: Vector3 = ends[e][1]
			st.set_normal(out)
			st.add_vertex(c + out * float(ends[e][2]))
			var tip := (SEG + 1) * RING + e
			var ring0 := 0 if e == 0 else SEG * RING
			for j in RING:
				var a := ring0 + j
				var b := ring0 + (j + 1) % RING
				st.add_index(tip)
				if e == 0:
					st.add_index(b)
					st.add_index(a)
				else:
					st.add_index(a)
					st.add_index(b)
		return st.commit())


## 도형 하나를 parent 아래에 놓음 (mat 이 null 이면 나중에 GrowPerson 이 색을 입힘)
static func part(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE,
		mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.scale = scl
	if mat != null:
		m.material_override = mat
	parent.add_child(m)
	return m


## 선 색으로 칠할 도형 (닌자 머리띠처럼 몸과 반대 색 무늬): HeroPuppet 이 색 묶음에 맞춰 칠함
static func _line_part(m: MeshInstance3D) -> void:
	m.set_meta("own_material", true)
	m.set_meta("line", true)


## 회색으로 칠할 도형 (닌자 머리띠): HeroPuppet 이 편에 맞는 회색 색 묶음(윤곽선 있음)을 입힘
static func _grey_part(m: MeshInstance3D) -> void:
	m.set_meta("own_material", true)
	m.set_meta("grey", true)


static func _node(pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	return n


## 함께 움직이는 조각들을 칠하는 법(몸 색 · 선 색 · 회색 · 따로 정한 재질)마다 도형 하나로 합침: 그리기 횟수가 줄어듦.
## root 아래 조각은 root 기준 자리 그대로 굳혀 넣음 (조각마다 법선은 따로라 윤곽선도 그대로).
## keep 에 든 노드(따로 움직이는 깃발 · 다리 · 깜빡이는 불빛 등)와 그 아래는 건드리지 않음. 아직 무대에 놓기 전에 부름
static func merge(root: Node3D, keep: Array = []) -> void:
	var groups := {}   # 칠하는 법 -> [[조각, root 기준 자리]]
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		for c: Node in (top[0] as Node).get_children():
			if c in keep or not c is Node3D:
				continue
			var xf: Transform3D = top[1] * (c as Node3D).transform
			if c is MeshInstance3D:
				var m := c as MeshInstance3D
				var key := "body"
				if m.has_meta("line"):
					key = "line"
				elif m.has_meta("grey"):
					key = "grey"
				elif m.material_override != null:
					key = "mat%d" % m.material_override.get_instance_id()
				elif m.has_meta("own_material"):
					continue
				if not groups.has(key):
					groups[key] = []
				groups[key].append([m, xf])
			stack.append([c, xf])
	for key: String in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var sig := key
		for e: Array in list:
			sig += "|%d %s" % [(e[0] as MeshInstance3D).mesh.get_instance_id(), e[1]]
		if not _merged.has(sig):
			_merged[sig] = _bake(list)
		var first: MeshInstance3D = list[0][0]
		var merged := MeshInstance3D.new()
		merged.name = "Merged_" + key
		merged.mesh = _merged[sig]
		merged.material_override = first.material_override
		for meta: StringName in first.get_meta_list():
			merged.set_meta(meta, first.get_meta(meta))
		root.add_child(merged)
		for e: Array in list:
			var m: MeshInstance3D = e[0]
			m.get_parent().remove_child(m)
			m.free()
	_prune(root, keep)


## 조각들을 root 기준 자리로 옮겨 도형 하나 (자리 · 법선 · 순서만, 몸 재질은 빛을 안 받아 그것만 있으면 됨)
static func _bake(list: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var index := PackedInt32Array()
	for e: Array in list:
		var mesh: Mesh = (e[0] as MeshInstance3D).mesh
		var xf: Transform3D = e[1]
		var mirror := xf.basis.determinant() < 0.0
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base := verts.size()
			for i in v.size():
				verts.append(xf * v[i])
				# 윤곽선 셰이더가 쓰는 것과 같게 (조각 자리의 선형 부분을 곱함)
				norms.append((xf.basis * n[i]).normalized())
			if idx.is_empty():
				idx.resize(v.size())
				for i in v.size():
					idx[i] = i
			for t in range(0, idx.size(), 3):
				index.append(base + idx[t])
				if mirror:
					index.append(base + idx[t + 2])
					index.append(base + idx[t + 1])
				else:
					index.append(base + idx[t + 1])
					index.append(base + idx[t + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## 합치고 나서 빈 껍데기 노드(조각을 담던 것) 지우기
static func _prune(n: Node, keep: Array) -> void:
	for c: Node in n.get_children():
		if c in keep:
			continue
		_prune(c, keep)
		if c.get_child_count() == 0 and not c is MeshInstance3D and c.get_class() == "Node3D" and c.name.begins_with("@"):
			n.remove_child(c)
			c.free()


# ══════════════════════════════════════════════════════
#  영웅 물건
# ══════════════════════════════════════════════════════
## 영웅 kind 의 물건들 [[노드, 다는 자리("body" · "hand_l" · "hand_r"), 흔들 정보 또는 null], …]
## 흔들 정보 {axis: 0 x · 2 z, amp, speed, base}: 날개 · 머리띠 끈처럼 가만히 있어도 살랑임
## hold: 팔을 앞으로 드는 정도 (GrowPerson.arm_hold), shapes: 바꿀 몸 도형 {부위: [모양, 크기]} (로봇의 각진 몸)
static func items(kind: int) -> Dictionary:
	var list: Array = []
	var hold := Vector2.ZERO
	var shapes := {}   # 바꿀 몸 도형 (없으면 사람 그대로)
	match kind:
		K.KNIGHT:
			# 창: 손잡이 앞 손 가리개 + 앞으로 기운 긴 원뿔
			var lance := _node(Vector3.ZERO, Vector3(-0.25, 0, -0.12))
			part(lance, cyl(0.0, 0.055, 1.0), Vector3(0, 0.38, 0))
			part(lance, cyl(0.022, 0.09, 0.1), Vector3(0, 0.02, 0))
			list.append([lance, "hand_r", null])
			hold = Vector2(0.0, 0.35)
		K.SOLDIER:
			# 칼: 치켜든 납작한 날 + 가로 날밑 + 손잡이. 왼손에 둥근 방패
			var sword := _node(Vector3.ZERO, Vector3(0, 0, -0.2))
			part(sword, cap(0.042, 0.46), Vector3(0, 0.33, 0), Vector3.ZERO, Vector3(1, 1, 0.35))
			part(sword, cap(0.024, 0.2), Vector3(0, 0.08, 0), Vector3(0, 0, PI / 2.0))
			part(sword, cyl(0.02, 0.02, 0.12, 8), Vector3(0, 0.0, 0))
			part(sword, ball(0.032), Vector3(0, -0.07, 0))
			list.append([sword, "hand_r", null])
			var shield := _node(Vector3(-0.05, 0.1, -0.03))
			shield.basis = Basis(Quaternion(Vector3.UP, Vector3(-0.62, 0.05, -0.78).normalized()))
			part(shield, cyl(0.17, 0.17, 0.045, 18), Vector3.ZERO)
			part(shield, ball(0.045), Vector3(0, 0.03, 0))
			list.append([shield, "hand_l", null])
			hold = Vector2(0.45, 0.5)
		K.ANGEL:
			# 머리 위 고리 + 등의 날개 둘 (살랑임)
			var halo := _node(Vector3(0, 1.2, 0.02), Vector3(0.28, 0, 0))
			part(halo, torus(0.085, 0.13), Vector3.ZERO)
			list.append([halo, "body", null])
			for side: float in [-1.0, 1.0]:
				var wing := _node(Vector3(0.08 * side, 0.72, 0.1), Vector3(-0.12, 0, -0.62 * side))
				part(wing, ball(1.0), Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(0.15, 0.3, 0.045))
				part(wing, ball(1.0), Vector3(0.07 * side, 0.12, 0.01), Vector3(0, 0, 0.5 * side), Vector3(0.1, 0.2, 0.04))
				list.append([wing, "body", {"axis": 2, "amp": 0.16 * side, "speed": 4.0, "base": wing.rotation}])
		K.MAGICIAN:
			# 챙 넓은 높은 고깔 + 왼손에 든 지팡이 (긴 막대 끝에 고리와 둥근 구슬)
			var hat := _node(Vector3(0, 1.03, 0.01))
			part(hat, cyl(0.22, 0.22, 0.024, 24), Vector3.ZERO)
			part(hat, cyl(0.0, 0.155, 0.6, 16), Vector3(0, 0.305, 0))
			list.append([hat, "body", {"axis": 2, "amp": 0.05, "speed": 2.5, "base": hat.rotation}])
			var wand := _node(Vector3.ZERO, Vector3(0, 0, 0.1))
			part(wand, cyl(0.02, 0.026, 1.1, 8), Vector3(0, 0.2, 0))
			part(wand, torus(0.03, 0.055), Vector3(0, 0.76, 0))
			part(wand, ball(0.075), Vector3(0, 0.84, 0))
			list.append([wand, "hand_l", null])
			hold = Vector2(0.25, 0.0)
		K.PRIEST:
			# 주교관: 머리를 두른 띠 + 앞뒤로 납작하고 위가 뾰족하게 솟은 모자, 앞 · 뒤에 선 색 십자
			var mitre := _node(Vector3(0, 1.0, 0))
			part(mitre, torus(0.148, 0.192), Vector3.ZERO)
			part(mitre, ball(1.0), Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(0.15, 0.3, 0.09))
			part(mitre, cyl(0.0, 0.075, 0.16, 12), Vector3(0, 0.46, 0), Vector3.ZERO, Vector3(1, 1, 0.6))
			for z: float in [-0.088, 0.088]:
				_line_part(part(mitre, box(Vector3(0.028, 0.14, 0.012)), Vector3(0, 0.2, z)))
				_line_part(part(mitre, box(Vector3(0.095, 0.028, 0.012)), Vector3(0, 0.22, z)))
			list.append([mitre, "body", null])
			# 십자 지팡이: 긴 막대 위에 가로대
			var staff := _node(Vector3.ZERO, Vector3(-0.08, 0, 0))
			part(staff, cyl(0.02, 0.02, 1.06, 8), Vector3(0, 0.2, 0))
			part(staff, cap(0.026, 0.28), Vector3(0, 0.56, 0), Vector3(0, 0, PI / 2.0))
			list.append([staff, "hand_r", null])
			hold = Vector2(0.0, 0.25)
		K.ROBOT:
			# 몸통 · 팔 · 다리를 같은 크기의 각진 상자로 (머리는 그대로 둥긂)
			# + 안테나 (끝 불빛이 깜빡임) + 머리 양옆 나사 + 등의 태엽 열쇠
			shapes = {"torso": [box(Vector3(0.3, 0.46, 0.3)), Vector3(1, 1, 0.78)],   # 사람 몸통 캡슐: 폭 0.3 · 높이 0.46, 두께 0.78배
				"arm": [box(Vector3(0.1, 0.34, 0.1)), Vector3.ONE],                   # 팔 캡슐: 반지름 0.05 · 길이 0.34
				"leg": [box(Vector3(0.124, 0.4, 0.124)), Vector3.ONE]}                # 다리 캡슐: 반지름 0.062 · 길이 0.4
			var ant := _node(Vector3(0, 1.07, 0))
			part(ant, cyl(0.016, 0.016, 0.26, 8), Vector3(0, 0.13, 0))
			var bulb := part(ant, ball(0.06), Vector3(0, 0.28, 0))
			bulb.name = "Bulb"
			bulb.set_meta("own_material", true)
			list.append([ant, "body", null])
			for side: float in [-1.0, 1.0]:
				var bolt := _node(Vector3(0.17 * side, 0.93, 0))
				part(bolt, cyl(0.06, 0.06, 0.1, 12), Vector3.ZERO, Vector3(0, 0, PI / 2.0))
				list.append([bolt, "body", null])
			var key := _node(Vector3(0, 0.6, 0.12))
			part(key, cyl(0.02, 0.02, 0.16, 8), Vector3(0, 0, 0.08), Vector3(PI / 2.0, 0, 0))
			for side: float in [-1.0, 1.0]:
				part(key, ball(1.0), Vector3(0.075 * side, 0, 0.17), Vector3.ZERO, Vector3(0.08, 0.06, 0.025))
			list.append([key, "body", {"axis": 2, "amp": 0.6, "speed": 2.0, "base": key.rotation}])
		K.WARRIOR:
			# 뿔 투구: 머리띠 + 바깥으로 뻗었다 위로 휘는 큰 뿔 둘 + 등의 대검
			var helm := _node(Vector3(0, 0.99, 0))
			part(helm, torus(0.148, 0.19), Vector3.ZERO)
			list.append([helm, "body", null])
			for side: float in [-1.0, 1.0]:
				var horn := _node(Vector3(0.15 * side, 1.0, 0), Vector3(0, 0.0 if side > 0.0 else PI, 0.25))
				part(horn, arc_tube(0.17, -PI / 2.0, 0.35, 0.055, 0.0), Vector3(0, 0.17, 0))
				list.append([horn, "body", null])
			# 등에 비스듬히 멘 대검: 넓고 납작한 날 (가운데 선 색 홈) + 뾰족한 끝 + 넓은 날밑 + 손잡이가 오른 어깨 위로
			var great := _node()
			great.name = "Greatsword"
			great.transform = Transform3D(Basis(Vector3.BACK, -0.3), Vector3(0, 0.74, 0.17))   # 앞에서도 손잡이가 머리 위로 보이게
			part(great, box(Vector3(0.13, 0.62, 0.03)), Vector3(0, -0.19, 0))
			part(great, cyl(0.065, 0.0, 0.14, 4), Vector3(0, -0.57, 0), Vector3.ZERO, Vector3(1, 1, 0.33))
			_line_part(part(great, box(Vector3(0.026, 0.5, 0.034)), Vector3(0, -0.2, 0)))
			part(great, box(Vector3(0.3, 0.05, 0.06)), Vector3(0, 0.14, 0))
			part(great, cyl(0.022, 0.022, 0.18, 8), Vector3(0, 0.25, 0))
			part(great, ball(0.036), Vector3(0, 0.36, 0))
			list.append([great, "body", null])
		K.NINJA:
			# 회색 머리띠 + 뒤통수 매듭에서 늘어진 회색 끈 둘 + 양손에 표창
			var band := _node(Vector3(0, 0.96, 0))
			_grey_part(part(band, torus(0.148, 0.19), Vector3.ZERO))
			_grey_part(part(band, ball(0.05), Vector3(0, 0, 0.18)))
			list.append([band, "body", null])
			for side: float in [-1.0, 1.0]:
				var tail := _node(Vector3(0.03 * side, 0.96, 0.19), Vector3(2.75, 0, 0.45 * side))
				_grey_part(part(tail, cap(0.03, 0.3), Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1, 1, 0.45)))
				list.append([tail, "body", {"axis": 2, "amp": 0.18 * side, "speed": 6.0 + side, "base": tail.rotation}])
			# 양손에 눕혀 든 표창 (살랑 돌림)
			for hand: String in ["hand_l", "hand_r"]:
				var star := shuriken()
				star.position = Vector3(0, -0.02, -0.05)
				list.append([star, hand, {"axis": 1, "amp": 0.5, "speed": 3.0 + (0.7 if hand == "hand_r" else 0.0), "base": star.rotation}])
			hold = Vector2(0.5, 0.5)
		K.REAPER:
			# 큰 낫: 긴 자루 끝에서 바깥으로 휘어 내려오는 날
			var scythe := _node(Vector3.ZERO, Vector3(-0.06, 0, 0))
			part(scythe, cyl(0.021, 0.021, 1.2, 8), Vector3(0, 0.18, 0))
			var blade := part(scythe, arc_tube(0.36, PI / 2.0, PI / 2.0 - 1.2, 0.05, 0.004), Vector3(0, 0.78 - 0.36, 0))
			blade.scale = Vector3(1, 1, 0.45)
			list.append([scythe, "hand_r", null])
			hold = Vector2(0.0, 0.2)
		K.ARCHITECT:
			# 긴 손잡이 망치 (모자 없음): 손잡이를 길게 세우고 끝에 굵은 가로 머리 → T 모양
			var hammer := _node(Vector3.ZERO, Vector3(0, 0, -0.15))
			part(hammer, cyl(0.022, 0.026, 0.62, 8), Vector3(0, 0.17, 0))
			part(hammer, box(Vector3(0.24, 0.11, 0.11)), Vector3(0, 0.52, 0))
			list.append([hammer, "hand_r", null])
			hold = Vector2(0.0, 0.3)
	for e: Array in list:
		merge(e[0])
	return {"list": list, "hold": hold, "shapes": shapes}


## 표창: 가운데 둥근 판 + 사방으로 뻗은 납작한 날 넷 (바닥과 나란히 눕힘), 가운데 구멍은 선 색
static func shuriken() -> Node3D:
	var star := _node(Vector3.ZERO, Vector3(-PI / 2.0, 0, 0))
	part(star, cyl(0.042, 0.042, 0.03, 12), Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
	for k in 4:
		var blade := _node(Vector3.ZERO, Vector3(0, 0, k * PI / 2.0))
		part(blade, cyl(0.0, 0.045, 0.11, 4), Vector3(0, 0.085, 0), Vector3.ZERO, Vector3(1, 1, 0.3))
		star.add_child(blade)
	_line_part(part(star, cyl(0.016, 0.016, 0.036, 8), Vector3.ZERO, Vector3(PI / 2.0, 0, 0)))
	merge(star)
	return star


# ══════════════════════════════════════════════════════
#  기사의 말
# ══════════════════════════════════════════════════════
const HORSE_SEAT := 0.24   # 말에 탄 사람을 올려 앉히는 높이


## 말 (앞쪽 -Z). 다리 넷은 meta "legs" 로 (걸을 때 흔듦). 색은 GrowPerson 에 달면 입혀짐
static func horse() -> Node3D:
	var h := Node3D.new()
	part(h, cap(0.165, 0.78), Vector3(0, 0.46, 0.02), Vector3(PI / 2.0, 0, 0))
	var legs: Array[Node3D] = []
	for z: float in [-0.24, 0.26]:
		for x: float in [-0.09, 0.09]:
			var leg := _node(Vector3(x, 0.4, z))
			part(leg, cap(0.042, 0.42), Vector3(0, -0.2, 0))
			h.add_child(leg)
			legs.append(leg)
	part(h, cap(0.08, 0.4), Vector3(0, 0.64, -0.33), Vector3(-0.55, 0, 0))
	var head := part(h, cap(0.072, 0.3), Vector3(0, 0.79, -0.47), Vector3(-1.25, 0, 0))
	head.name = "Head"
	for x: float in [-0.04, 0.04]:
		part(h, cyl(0.0, 0.025, 0.08, 6), Vector3(x, 0.9, -0.4), Vector3(-0.3, 0, 0))
	var tail := _node(Vector3(0, 0.55, 0.38), Vector3(2.4, 0, 0))
	part(tail, cap(0.04, 0.34), Vector3(0, 0.15, 0))
	h.add_child(tail)
	h.set_meta("legs", legs)
	h.set_meta("tail", tail)
	merge(h, legs + [tail])
	return h


# ══════════════════════════════════════════════════════
#  판 위 물건 (성 · 포탑 · 지뢰 · 십자가 · 벽): 편 색 묶음 look
# ══════════════════════════════════════════════════════
static func _paint(n: Node, look: String) -> void:
	var mat := body_mat(look)
	if n is MeshInstance3D and n.material_override == null:
		n.material_override = mat
	for c in n.get_children():
		_paint(c, look)


## 성: 가운데 건물 + 양옆 탑 + 흉벽 + 문 + 깃발 (앞쪽이 화면 쪽 +Z). 깃발은 meta "flag"
static func castle(look: String) -> Node3D:
	var c := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	c.add_child(body)
	part(body, box(Vector3(0.56, 0.4, 0.46)), Vector3(0, 0.2, 0))
	for k in 3:
		part(body, box(Vector3(0.1, 0.09, 0.1)), Vector3(-0.17 + k * 0.17, 0.44, 0.16))
	for x: float in [-0.3, 0.3]:
		part(body, cyl(0.13, 0.13, 0.56, 14), Vector3(x, 0.28, 0.1))
		part(body, cyl(0.16, 0.16, 0.08, 14), Vector3(x, 0.58, 0.1))
		part(body, box(Vector3(0.06, 0.1, 0.02)), Vector3(x, 0.36, 0.23), Vector3.ZERO, Vector3.ONE, line_mat(look))
	part(body, box(Vector3(0.17, 0.22, 0.02)), Vector3(0, 0.11, 0.235), Vector3.ZERO, Vector3.ONE, line_mat(look))
	part(body, cyl(0.012, 0.012, 0.36, 6), Vector3(0, 0.58, -0.05))
	var flag := _node(Vector3(0, 0.7, -0.05))
	part(flag, box(Vector3(0.22, 0.13, 0.016)), Vector3(0.11, 0, 0))
	body.add_child(flag)
	c.set_meta("flag", flag)
	merge(body, [flag])
	_paint(c, look)
	return c


## 포탑: 둥근 돌탑 + 넓은 테 + 흉벽 + 눈 구멍 + 깃발
static func turret(look: String) -> Node3D:
	var t := Node3D.new()
	part(t, cyl(0.19, 0.21, 0.42, 16), Vector3(0, 0.21, 0))
	part(t, cyl(0.24, 0.24, 0.07, 16), Vector3(0, 0.44, 0))
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		part(t, box(Vector3(0.08, 0.08, 0.08)), Vector3(cos(a) * 0.19, 0.51, sin(a) * 0.19))
	part(t, box(Vector3(0.12, 0.06, 0.02)), Vector3(0, 0.27, 0.205), Vector3.ZERO, Vector3.ONE, line_mat(look))
	part(t, cyl(0.01, 0.01, 0.26, 6), Vector3(0, 0.6, 0))
	var flag := _node(Vector3(0, 0.68, 0))
	part(flag, box(Vector3(0.16, 0.1, 0.014)), Vector3(0.08, 0, 0))
	t.add_child(flag)
	t.set_meta("flag", flag)
	merge(t, [flag])
	_paint(t, look)
	return t


## 지뢰: 납작한 원판 + 둥근 덮개 + 깜빡이는 불 (meta "bulb")
static func mine(look: String) -> Node3D:
	var m := Node3D.new()
	part(m, cyl(0.13, 0.14, 0.05, 16), Vector3(0, 0.025, 0))
	part(m, ball(0.085, true), Vector3(0, 0.05, 0))
	for k in 6:
		var a := TAU * k / 6.0
		part(m, cyl(0.012, 0.012, 0.08, 6), Vector3(cos(a) * 0.15, 0.03, sin(a) * 0.15), Vector3(0, -a, PI / 2.0))
	var bulb := part(m, ball(0.032), Vector3(0, 0.14, 0))
	m.set_meta("bulb", bulb)
	merge(m, [bulb])
	_paint(m, look)
	return m


## 쓰러진 천사의 십자가: 흙더미에 꽂힌 십자가
static func cross(look: String) -> Node3D:
	var c := Node3D.new()
	part(c, ball(0.2, true), Vector3(0, 0, 0), Vector3.ZERO, Vector3(1, 0.45, 1))
	var up := _node(Vector3(0, 0.06, 0))
	part(up, box(Vector3(0.09, 0.56, 0.07)), Vector3(0, 0.28, 0))
	part(up, box(Vector3(0.34, 0.09, 0.07)), Vector3(0, 0.4, 0))
	c.add_child(up)
	c.set_meta("up", up)
	merge(c, [up])
	merge(up)
	_paint(c, look)
	return c


## 벽: 두 칸 사이 변을 따라 선 낮은 돌담 (along_z = 세로 변)
static func wall(look: String, along_z: bool) -> Node3D:
	var w := Node3D.new()
	var s := Vector3(0.12, 0.3, 0.86) if along_z else Vector3(0.86, 0.3, 0.12)
	part(w, box(s), Vector3(0, 0.15, 0))
	_paint(w, look)
	return w
