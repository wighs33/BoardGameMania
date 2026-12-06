class_name HeroStage
extends SubViewport
## 영웅키우기와 같은 3D 무대 하나: 58° 로 내려다보는 직교 카메라 (+ 해와 그림자). 배경은 투명.
## 2D 화면에 그림으로 얹어 씀 (UIKit.premult_material 로 그려야 가장자리가 매끈함).
## 바닥 위 점 (x, 0, z) 는 화면에서 (x, z × SQ) 로, 높이 y 는 위로 y × CQ 만큼 보임 (칸 1 = ppu 화면 px)

const PITCH := 58.0
const SQ := 0.848048096   # sin 58°: 바닥 깊이가 화면에서 줄어드는 비율
const CQ := 0.529919264   # cos 58°: 높이가 화면에서 보이는 비율
const DIST := 20.0

var cam: Camera3D
var sun: DirectionalLight3D


func _init(with_sun: bool = true) -> void:
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if with_sun:
		# 영웅키우기와 같은 해: 그림자가 오른쪽 아래(화면 쪽)로 부드럽게 드리움
		sun = DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-66, 215, 0)
		sun.light_energy = 0.16
		sun.light_specular = 0.0
		sun.shadow_enabled = true
		sun.shadow_blur = 2.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 32.0
		add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 1.0
	cam.far = 40.0
	cam.rotation = Vector3(-deg_to_rad(PITCH), 0, 0)
	add_child(cam)


## 무대 그림을 view 크기(화면 좌표) Control 에 그릴 때: 세상 원점이 그 Control 의 origin 자리에, 1 = ppu px 로 보이게.
## px_scale: 화면 좌표 → 실제 화소 배율 (그만큼 촘촘하게 그림)
func fit(view: Vector2, ppu: float, origin: Vector2, px_scale: float) -> void:
	if ppu <= 0.0 or view.x < 1.0 or view.y < 1.0:
		return
	var want := Vector2i(maxi(1, ceili(view.x * px_scale)), maxi(1, ceili(view.y * px_scale)))
	if size != want:
		size = want
	cam.size = view.x / ppu
	var d := origin - view / 2.0
	var target := Vector3.RIGHT * (-d.x / ppu) + cam.basis.y * (d.y / ppu)
	cam.position = target + cam.basis.z * DIST


## 세상 점 p 가 화면에서 세상 원점으로부터 떨어진 정도 (칸 단위, 아래가 +)
static func screen(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z * SQ - p.y * CQ)
