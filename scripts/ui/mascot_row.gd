class_name MascotRow
extends Control
## 메인 메뉴 제목 위에서 차례로 폴짝 뛰는 마스코트 3개 (사용자 스케치): 전구 · 두뇌 · 안경 쓴 아는 척 캐릭터
## 뛰어오를 때 전구는 불이 켜지고, 안경 캐릭터는 안경을 치켜올려 렌즈가 번쩍임

## [모양, 색, 제목 폭 안의 가로 자리(0 = 왼쪽 끝, 1 = 오른쪽 끝), 크기(제목 폭 비율), 가로 늘리기] – 스케치에서 잰 값
const CAST := [
	[PieceArt.Look.BULB, Color("#FFD43B"), 0.19, 0.073, 1.0],
	[PieceArt.Look.BRAIN, Color("#FF8FB8"), 0.5, 0.085, 1.4],
	[PieceArt.Look.NERD, Color("#4D96FF"), 0.84, 0.083, 1.0],
]

var title: WavyTitle   # 바로 아래 제목 (그 글자 폭에 맞춰 놓음)
var _t: float = 0.0
var _pieces: Array[PieceNode] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in CAST.size():
		var p := PieceNode.new(CAST[i][1], float(i))
		p.look = CAST[i][0]
		p.stretch = CAST[i][4]
		add_child(p)
		_pieces.append(p)


func _process(delta: float) -> void:
	_t += delta
	var tw := title.text_width if title != null and title.text_width > 0.0 else size.x * 0.8
	var left := size.x / 2.0 - tw / 2.0
	for i in _pieces.size():
		var s := sin(_t * 3.0 - i * 0.8)
		var r: float = tw * float(CAST[i][3])
		_pieces[i].r = r
		_pieces[i].happy = s > 0.6
		# 발밑이 줄 바닥에 오도록 (제목 바로 위)
		_pieces[i].position = Vector2(left + tw * float(CAST[i][2]), size.y - 4.0 - r * 1.12)
		_pieces[i].pose(_t, maxf(0.0, s) * 0.5)
