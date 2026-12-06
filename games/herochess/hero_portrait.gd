class_name HeroPortrait
extends Control
## 정보 칸에 넣는 작은 초상화 (영웅 또는 성): 판과 같은 3D 모습 (흰 편 · 검은 편)을 작은 무대에 세워 보여 줌

var kind: int = 0
var side: int = 0          # 어느 편 영웅 · 성인지
var lives: int = 3
var _stage: HeroStage
var _thing: Node3D         # 지금 세워 둔 영웅(HeroPuppet) 또는 성
var _key: Array = []
var _since := 1.0          # 무대를 마지막으로 그린 뒤 흐른 시간: 숨쉬기만 하니 초당 30번만 그림


func _ready() -> void:
	HeroModels.init_looks()
	_stage = HeroStage.new(false)
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	material = UIKit.premult_material()


func _process(delta: float) -> void:
	_since += delta
	if _since >= HeroBoard.IDLE_STEP - 0.002 and is_visible_in_tree():
		_since = 0.0
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	var look := HeroModels.look_of(side, kind < 0 and lives <= 0)
	var key := [kind, look, size]
	if key == _key:
		return
	_key = key
	_since = 0.0
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _thing != null:
		_thing.queue_free()
	var s := minf(size.x, size.y)
	if kind < 0:
		_thing = HeroModels.castle(look)
		_stage.fit(size, s * 0.86, Vector2(size.x / 2.0, size.y * 0.82), _px())
	else:
		var p := HeroPuppet.new()
		_thing = p
		_stage.add_child(p)
		p.dress(kind, look, false)
		p.rotation.y = PI   # 앞모습
		p.scale = Vector3.ONE * HeroModels.SCALE
		_stage.fit(size, s * 0.9, Vector2(size.x / 2.0, size.y * 0.86), _px())
	if _thing.get_parent() == null:
		_stage.add_child(_thing)
	queue_redraw()


func _px() -> float:
	return maxf(0.25, get_viewport_transform().get_scale().x)


func _draw() -> void:
	if _stage == null:
		return
	var s := minf(size.x, size.y)
	# 발밑 그림자
	draw_set_transform(Vector2(size.x / 2.0, size.y * (0.82 if kind < 0 else 0.86)), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, s * (0.36 if kind < 0 else 0.2), Color(0, 0, 0, 0.16), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(_stage.get_texture(), Rect2(Vector2.ZERO, size), false)
