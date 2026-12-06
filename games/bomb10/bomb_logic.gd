class_name BombLogic
extends RefCounted
## 폭탄 10 규칙: 1~9가 적힌 폭탄이 격자로 깔린 판에서 사각형을 그려 그 안의 숫자 합이 딱 10이면
## 사각형 안의 폭탄이 모두 터지고, 터진 폭탄 수만큼 점수를 얻음. 제한 시간 안에 최대한 많이.
## 빈칸(이미 사라진 자리)은 0으로 셈. 칸 좌표는 (x 열, y 줄), 왼쪽 위가 (0, 0)
## 금 폭탄: 한 번에 GOLD_FROM 개 이상 터뜨리면 처음 누른 칸에 * 가 적힌 금 폭탄이 생김.
## 금 폭탄은 숫자 합에 들어가지 않고, 사각형 안에 금 폭탄 하나와 숫자 폭탄 딱 하나(숫자는 상관없음)만 있을 때 둘이 함께 터짐

const COLS := 11                 # 가로 칸 (세로 화면이라 가로 11 × 세로 18 = 폭탄 198개)
const ROWS := 18
const TARGET := 10
const TIME_LIMIT := 120.0        # 제한 시간 (초)
const GOLD := 10                 # 금 폭탄 칸 값 (숫자 합에는 0으로 셈)
const GOLD_FROM := 4             # 한 번에 이만큼 이상 터뜨리면 금 폭탄이 생김

var cells := PackedByteArray()   # 0 = 빈칸, 1~9 = 숫자 폭탄, GOLD = 금 폭탄
var score := 0                   # 지운 폭탄 수 (금 폭탄도 1개)
var clears := 0                  # 10을 만든 횟수
var gold_clears := 0             # 금 폭탄으로 터뜨린 횟수
var golds_made := 0              # 생긴 금 폭탄 수
var last_gold := -1              # 마지막 try_clear 에서 금 폭탄이 생긴 칸 번호 (-1 = 안 생김)
var over := false


## 새 판. values 를 주면 그대로 깔고 (테스트용), 아니면 1~9를 고르게 뽑아 깔되 모든 숫자의 합이 10의 배수가 되게 맞춤
func setup(rng: RandomNumberGenerator = null, values: Array = []) -> void:
	cells.resize(COLS * ROWS)
	score = 0
	clears = 0
	gold_clears = 0
	golds_made = 0
	last_gold = -1
	over = false
	if not values.is_empty():
		for i in cells.size():
			cells[i] = int(values[i]) if i < values.size() else 0
		return
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var total := 0
	for i in cells.size():
		cells[i] = rng.randi_range(1, 9)
		total += cells[i]
	# 합이 10의 배수가 될 때까지 9가 아닌 아무 폭탄에 1씩 더함 (많아야 9번)
	while total % TARGET != 0:
		var i := rng.randi_range(0, cells.size() - 1)
		if cells[i] < 9:
			cells[i] += 1
			total += 1


func value(x: int, y: int) -> int:
	return cells[y * COLS + x]


func remaining() -> int:
	var n := 0
	for v in cells:
		if v > 0:
			n += 1
	return n


## 두 칸을 꼭짓점으로 하는 사각형 (판 밖은 잘라 냄)
static func rect_of(a: Vector2i, b: Vector2i) -> Rect2i:
	var x0 := clampi(mini(a.x, b.x), 0, COLS - 1)
	var y0 := clampi(mini(a.y, b.y), 0, ROWS - 1)
	var x1 := clampi(maxi(a.x, b.x), 0, COLS - 1)
	var y1 := clampi(maxi(a.y, b.y), 0, ROWS - 1)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)


## 사각형 안 숫자 합 (빈칸 · 금 폭탄은 0)
func rect_sum(r: Rect2i) -> int:
	var s := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var v := cells[y * COLS + x]
			if v != GOLD:
				s += v
	return s


## 사각형 안 금 폭탄 수
func golds_in(r: Rect2i) -> int:
	var n := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if cells[y * COLS + x] == GOLD:
				n += 1
	return n


## 사각형을 터뜨릴 수 있는지: 금 폭탄 없이 숫자 합이 딱 10, 또는 금 폭탄 하나 + 숫자 폭탄 딱 하나 (숫자는 상관없음)
func can_clear(r: Rect2i) -> bool:
	var golds := golds_in(r)
	if golds == 0:
		return rect_sum(r) == TARGET
	return golds == 1 and bombs_in(r).size() == 2


## 사각형 안 폭탄 칸 번호들
func bombs_in(r: Rect2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if cells[y * COLS + x] > 0:
				out.append(y * COLS + x)
	return out


## 터뜨릴 수 있으면 (can_clear) 폭탄을 지우고 지운 칸 번호들을 돌려줌. 아니면 빈 배열 (판은 그대로).
## start: 처음 누른 칸. 10으로 GOLD_FROM 개 이상 터뜨리면 그 칸에 금 폭탄이 생김 (last_gold).
## start 가 사각형 밖이면 (누른 자리 없이 부를 때) 사각형 왼쪽 위 칸
func try_clear(r: Rect2i, start: Vector2i = Vector2i(-1, -1)) -> PackedInt32Array:
	last_gold = -1
	if over or not can_clear(r):
		return PackedInt32Array()
	var with_gold := golds_in(r) > 0
	var gone := bombs_in(r)
	for i in gone:
		cells[i] = 0
	score += gone.size()
	if with_gold:
		gold_clears += 1
	else:
		clears += 1
		if gone.size() >= GOLD_FROM:
			if not r.has_point(start):
				start = r.position
			last_gold = start.y * COLS + start.x
			cells[last_gold] = GOLD
			golds_made += 1
	return gone


## 터뜨릴 수 있는 사각형 하나를 찾음 (없으면 크기 0).
## 먼저 금 폭탄 없이 합이 10인 사각형: 누적합으로 모든 사각형을 살핌 (11×18 판에서 약 1만 1천 개).
## 없으면 금 폭탄 + 숫자 폭탄 하나: 둘을 꼭짓점으로 하는 사각형 중 가장 작은 것 (그 안에는 다른 폭탄이 있을 수 없음:
## 있으면 그 폭탄과 만드는 사각형이 더 작으니까). 그래서 금 폭탄이 있으면 숫자 폭탄이 남아 있는 한 늘 할 것이 있음
func find_move() -> Rect2i:
	var w := COLS + 1
	var pre := PackedInt32Array()   # 숫자 합 누적
	var gpre := PackedInt32Array()  # 금 폭탄 수 누적
	pre.resize(w * (ROWS + 1))
	gpre.resize(w * (ROWS + 1))
	var golds := PackedInt32Array()
	var nums := PackedInt32Array()
	for y in ROWS:
		for x in COLS:
			var v := cells[y * COLS + x]
			var g := 1 if v == GOLD else 0
			if g == 1:
				golds.append(y * COLS + x)
				v = 0
			elif v > 0:
				nums.append(y * COLS + x)
			pre[(y + 1) * w + x + 1] = v + pre[y * w + x + 1] + pre[(y + 1) * w + x] - pre[y * w + x]
			gpre[(y + 1) * w + x + 1] = g + gpre[y * w + x + 1] + gpre[(y + 1) * w + x] - gpre[y * w + x]
	for y0 in ROWS:
		for y1 in range(y0 + 1, ROWS + 1):
			for x0 in COLS:
				for x1 in range(x0 + 1, COLS + 1):
					var s := pre[y1 * w + x1] - pre[y0 * w + x1] - pre[y1 * w + x0] + pre[y0 * w + x0]
					if s == TARGET and gpre[y1 * w + x1] - gpre[y0 * w + x1] - gpre[y1 * w + x0] + gpre[y0 * w + x0] == 0:
						return Rect2i(x0, y0, x1 - x0, y1 - y0)
					if s > TARGET:
						break   # 오른쪽으로 넓힐수록 합은 줄지 않음
	var best := Rect2i()
	var best_area := COLS * ROWS + 1
	for gi in golds:
		for ni in nums:
			var r := rect_of(Vector2i(gi % COLS, gi / COLS), Vector2i(ni % COLS, ni / COLS))
			if r.get_area() < best_area:
				best_area = r.get_area()
				best = r
	return best


func has_move() -> bool:
	return find_move().size != Vector2i.ZERO
