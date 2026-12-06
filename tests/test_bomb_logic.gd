extends SceneTree
## 폭탄 10 로직 헤드리스 테스트
## 실행: Godot_console.exe --headless --path . -s res://tests/test_bomb_logic.gd

const C := BombLogic.COLS
const R := BombLogic.ROWS
var _fail := 0


func _initialize() -> void:
	_test_deal()
	_test_rect_of()
	_test_sum_and_clear()
	_test_empty_cells_count_zero()
	_test_has_move()
	_test_find_move_matches_brute()
	_test_gold()
	_test_gold_moves()
	_test_play_out()
	_test_board_input()
	print("RESULT: ", "ALL PASSED" if _fail == 0 else "%d FAILED" % _fail)
	quit(1 if _fail > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail += 1
		print("  FAIL: ", msg)


## 판을 직접 깔기: rows 는 위에서부터 한 줄씩 (모자란 칸은 0)
func _board(rows: Array) -> BombLogic:
	var vals := []
	vals.resize(C * R)
	vals.fill(0)
	for y in rows.size():
		var row: Array = rows[y]
		for x in row.size():
			vals[y * C + x] = row[x]
	var L := BombLogic.new()
	L.setup(null, vals)
	return L


func _test_deal() -> void:
	_check(C == 11 and R == 18 and C * R == 198, "11 x 18 = 198 bombs")
	_check(BombLogic.TIME_LIMIT == 120.0, "2 minutes")
	var counts := []
	counts.resize(10)
	counts.fill(0)
	for seed in 30:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var L := BombLogic.new()
		L.setup(rng)
		var total := 0
		var ok := true
		for v in L.cells:
			if v < 1 or v > 9:
				ok = false
			total += v
			counts[v] += 1
		_check(ok, "every cell 1~9 (seed %d)" % seed)
		_check(total % 10 == 0, "total is a multiple of 10 (seed %d: %d)" % [seed, total])
		_check(L.remaining() == C * R and L.score == 0 and not L.over, "fresh board")
	for n in range(1, 10):
		var share: float = counts[n] / (30.0 * C * R)
		_check(share > 0.08 and share < 0.145, "number %d about 1/9 (%.3f)" % [n, share])


func _test_rect_of() -> void:
	_check(BombLogic.rect_of(Vector2i(3, 5), Vector2i(1, 2)) == Rect2i(1, 2, 3, 4), "corners in any order")
	_check(BombLogic.rect_of(Vector2i(4, 4), Vector2i(4, 4)) == Rect2i(4, 4, 1, 1), "single cell")
	_check(BombLogic.rect_of(Vector2i(-3, -1), Vector2i(20, 30)) == Rect2i(0, 0, C, R), "clamped to the board")


func _test_sum_and_clear() -> void:
	var L := _board([[3, 7, 5], [1, 8, 4], [6, 2, 9]])
	var r := Rect2i(0, 0, 2, 1)
	_check(L.rect_sum(r) == 10, "3 + 7 = 10")
	var gone := L.try_clear(r)
	_check(Array(gone) == [0, 1], "3 and 7 cleared: %s" % [gone])
	_check(L.score == 2 and L.clears == 1, "2 points")
	_check(L.value(0, 0) == 0 and L.value(1, 0) == 0 and L.value(2, 0) == 5, "board after clearing")
	# 합이 10이 아니면 아무 일도 없음
	var before := L.cells.duplicate()
	_check(L.try_clear(Rect2i(0, 1, 2, 1)).is_empty(), "1 + 8 = 9 is not 10")
	_check(L.try_clear(Rect2i(0, 1, 3, 2)).is_empty(), "29 is not 10")
	_check(L.cells == before and L.score == 2, "nothing changed")
	# 세로 · 넓은 사각형도 됨: 2 + 8 = 10 (가운데 줄 아래쪽 두 칸)
	_check(Array(L.try_clear(Rect2i(1, 1, 1, 2))) == [C + 1, 2 * C + 1], "vertical 8 + 2")
	_check(L.score == 4, "4 points")
	# 끝난 판에서는 못 지움
	L.over = true
	_check(L.try_clear(Rect2i(0, 1, 1, 1)).is_empty(), "no clearing after the end")


func _test_empty_cells_count_zero() -> void:
	var L := _board([[1, 5, 9], [0, 4, 0]])
	_check(L.try_clear(Rect2i(1, 0, 1, 2)).size() == 0, "5 + 4 = 9")
	L.cells[1] = 0   # 가운데 5를 지운 셈
	_check(L.rect_sum(Rect2i(0, 0, 3, 1)) == 10, "1 + (empty) + 9")
	_check(L.try_clear(Rect2i(0, 0, 3, 2)).is_empty(), "with the 4 below it is 14, not 10")
	var gone := L.try_clear(Rect2i(0, 0, 3, 1))
	_check(Array(gone) == [0, 2], "1 and 9 cleared over the empty cell: %s" % [gone])
	_check(L.score == 2, "score = bombs cleared (2), got %d" % L.score)
	_check(L.value(1, 1) == 4, "the 4 below stays")


func _test_has_move() -> void:
	var nines := []
	for y in R:
		var row := []
		row.resize(C)
		row.fill(9)
		nines.append(row)
	var L := _board(nines)
	_check(not L.has_move(), "all 9s: no move")
	_check(L.find_move().size == Vector2i.ZERO, "find_move gives an empty rect")
	nines[16][9] = 1
	L = _board(nines)
	_check(L.has_move(), "9 + 1 in the corner")
	_check(L.find_move() == Rect2i(8, 16, 2, 1) or L.find_move() == Rect2i(9, 15, 1, 2), "found 9 + 1: %s" % L.find_move())
	var empty := _board([])
	_check(not empty.has_move(), "empty board: no move")


## 누적합으로 찾은 것과 모든 사각형을 직접 더한 것이 같은지 (빈칸 섞인 판)
func _test_find_move_matches_brute() -> void:
	for seed in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + seed
		var L := BombLogic.new()
		L.setup(rng)
		# 많이 비우고 큰 숫자만 남겨 10이 드문 판을 만듦
		for i in L.cells.size():
			if rng.randf() < 0.75 or L.cells[i] < 6:
				L.cells[i] = 0
		var brute := false
		for y0 in R:
			for y1 in range(y0, R):
				for x0 in C:
					for x1 in range(x0, C):
						if L.rect_sum(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)) == 10:
							brute = true
							break
					if brute:
						break
				if brute:
					break
			if brute:
				break
		var found := L.find_move()
		_check(L.has_move() == brute, "has_move matches brute force (seed %d)" % seed)
		if found.size != Vector2i.ZERO:
			_check(L.rect_sum(found) == 10, "found rect sums to 10")


const G := BombLogic.GOLD


## 금 폭탄: 4개 이상 터뜨리면 처음 누른 칸에 생기고, 아무 숫자 폭탄 하나와만 함께 터짐
func _test_gold() -> void:
	_check(BombLogic.GOLD_FROM == 4, "a gold bomb from 4 bombs")
	var L := _board([[1, 2, 3, 4, 5], [9, 0, 0, 0, 6]])
	var gone := L.try_clear(Rect2i(0, 0, 4, 1), Vector2i(2, 0))
	_check(gone.size() == 4, "1 + 2 + 3 + 4 cleared")
	_check(L.last_gold == 2 and L.value(2, 0) == G, "gold bomb where the finger first pressed (got %d)" % L.last_gold)
	_check(L.value(0, 0) == 0 and L.value(1, 0) == 0 and L.value(3, 0) == 0 and L.value(4, 0) == 5, "the rest are gone")
	_check(L.score == 4 and L.clears == 1 and L.golds_made == 1 and L.remaining() == 4, "4 points, 1 gold made")
	_check(L.rect_sum(Rect2i(0, 0, C, R)) == 5 + 9 + 6, "a gold bomb adds nothing to a sum")
	# 셋이면 안 생김
	var L3 := _board([[1, 2, 7]])
	L3.try_clear(Rect2i(0, 0, 3, 1), Vector2i(1, 0))
	_check(L3.last_gold == -1 and L3.value(1, 0) == 0 and L3.golds_made == 0, "3 bombs: no gold")
	# 빈칸을 누르고 끌어도 그 빈칸에
	var Le := _board([[1, 0, 2, 3, 4]])
	Le.try_clear(Rect2i(0, 0, 5, 1), Vector2i(1, 0))
	_check(Le.value(1, 0) == G, "pressed on an empty cell: gold there")
	# 오른쪽 아래에서 왼쪽 위로 끌면 오른쪽 아래에
	var Lr := _board([[1, 2], [3, 4]])
	Lr.try_clear(Rect2i(0, 0, 2, 2), Vector2i(1, 1))
	_check(Lr.value(1, 1) == G and Lr.value(0, 0) == 0, "dragged up-left: gold at the press (bottom right)")
	# 누른 칸을 안 주면 (프로그램이 부를 때) 왼쪽 위
	var Ln := _board([[0, 0], [0, 1, 2, 3, 4]])
	Ln.try_clear(Rect2i(1, 1, 4, 1))
	_check(Ln.value(1, 1) == G, "no press given: top-left cell")

	# 금 폭탄 + 숫자 폭탄 하나: 숫자는 상관없이 둘이 함께 터짐 (사이에 빈칸이 있어도)
	_check(L.can_clear(Rect2i(2, 0, 3, 1)), "gold + 5 with an empty cell between")
	var g := L.try_clear(Rect2i(2, 0, 3, 1))
	_check(Array(g) == [2, 4], "gold and 5 cleared: %s" % [g])
	_check(L.score == 6 and L.gold_clears == 1 and L.clears == 1, "gold use: 2 more points, not a 10")
	_check(L.last_gold == -1, "a gold use makes no new gold")
	for n in [1, 9]:
		var Lg := _board([[G, n]])
		_check(Lg.try_clear(Rect2i(0, 0, 2, 1)).size() == 2, "gold + %d" % n)

	# 안 되는 것: 금 폭탄 혼자, 숫자 둘 (합이 10이어도), 금 폭탄 둘
	var M := _board([[G, 3, 7, G], [0, 0, 0, 4], [G, G, 5]])
	_check(not M.can_clear(Rect2i(0, 0, 1, 1)), "a gold bomb alone")
	_check(not M.can_clear(Rect2i(0, 0, 3, 1)), "gold + 3 + 7: only one number bomb may go with a gold bomb")
	_check(not M.can_clear(Rect2i(2, 0, 2, 2)), "gold + 7 + 4")
	_check(not M.can_clear(Rect2i(0, 2, 3, 1)), "two golds + 5")
	_check(not M.can_clear(Rect2i(0, 2, 2, 1)), "two golds")
	_check(not M.can_clear(Rect2i(0, 0, 4, 1)), "3 + 7 = 10 but with gold bombs in it")
	var before := M.cells.duplicate()
	_check(M.try_clear(Rect2i(0, 0, 3, 1)).is_empty() and M.cells == before and M.score == 0, "refused: nothing changes")
	_check(M.can_clear(Rect2i(1, 0, 2, 1)), "3 + 7 still works on its own")


## 금 폭탄이 있으면 숫자 폭탄이 남아 있는 한 늘 할 것이 있고, 찾은 사각형은 늘 터뜨릴 수 있음
func _test_gold_moves() -> void:
	var nines := []
	for y in R:
		var row := []
		row.resize(C)
		row.fill(9)
		nines.append(row)
	nines[9][5] = G
	var L := _board(nines)
	var m := L.find_move()
	_check(m.size != Vector2i.ZERO and L.can_clear(m) and m.get_area() == 2, "all 9s with a gold: gold + a neighbour (%s)" % m)
	# 금 폭탄을 사이에 둔 3 + 7 은 10이 아님 → 금 폭탄 + 숫자 하나로 찾음
	var A := _board([[3, G, 7]])
	m = A.find_move()
	_check(A.can_clear(m) and A.golds_in(m) == 1 and m.get_area() == 2, "3 gold 7: a gold move (%s)" % m)
	# 금 폭탄만 남으면 끝
	_check(not _board([[G, 0, G]]).has_move(), "only gold bombs left: no move")
	# 금 폭탄 둘이 숫자 하나를 사이에 두면 가장 작은 사각형은 금 폭탄 하나만 담음
	var B := _board([[G, 0, 0], [0, 0, 0], [0, 0, 4], [0, 0, 0], [G]])
	m = B.find_move()
	_check(B.can_clear(m), "two golds around one number: found %s" % m)
	# 무작위 판에 금 폭탄을 섞어도 찾은 것과 모든 사각형을 직접 본 것이 같음
	for seed in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + seed
		var Lr := BombLogic.new()
		Lr.setup(rng)
		for i in Lr.cells.size():
			var u := rng.randf()
			if u < 0.8 or Lr.cells[i] < 6:
				Lr.cells[i] = 0
			if u > 0.985 - seed * 0.004:
				Lr.cells[i] = G
		var brute := false
		for y0 in R:
			for y1 in range(y0, R):
				for x0 in C:
					for x1 in range(x0, C):
						if Lr.can_clear(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)):
							brute = true
							break
					if brute:
						break
				if brute:
					break
			if brute:
				break
		var found := Lr.find_move()
		_check(Lr.has_move() == brute, "has_move with golds matches brute force (seed %d)" % seed)
		if found.size != Vector2i.ZERO:
			_check(Lr.can_clear(found), "found rect can be cleared (seed %d: %s)" % [seed, found])


## 찾은 것을 계속 터뜨리면: 점수 = 터뜨린 폭탄 수 (생긴 금 폭탄 포함), 끝엔 더 터뜨릴 게 없음
func _test_play_out() -> void:
	var made := 0
	var used := 0
	for seed in 5:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + seed
		var L := BombLogic.new()
		L.setup(rng)
		var steps := 0
		while L.has_move() and steps < 300:
			var gone := L.try_clear(L.find_move())
			_check(gone.size() >= 2, "a move needs at least two bombs")
			steps += 1
		_check(L.score == C * R + L.golds_made - L.remaining(), "score = cleared bombs (seed %d)" % seed)
		_check(L.clears + L.gold_clears == steps, "clear count")
		made += L.golds_made
		used += L.gold_clears
		_check(not L.has_move(), "stuck at the end")
		print("  seed %d: %d clears (%d with gold, %d golds made), %d bombs" % [seed, steps, L.gold_clears, L.golds_made, L.score])
	_check(made > 0 and used > 0, "golds were made (%d) and used (%d)" % [made, used])


# ══════════════════════════════════════════════════════
#  판 입력: 누른 칸이 그대로 잡히는지 (손가락 떨림 · 뗄 때 미끄러짐)
# ══════════════════════════════════════════════════════
var _picks: Array = []
var _starts: Array = []


func _make_board() -> BombBoard:
	var b := BombBoard.new()
	b.size = Vector2(672, 1009)
	root.add_child(b)
	var atlas := SpriteAtlas.new()
	root.add_child(atlas)
	var L := BombLogic.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	L.setup(rng)
	b.setup(L, atlas)
	b.input_enabled = true
	b.picked.connect(func(r: Rect2i, start: Vector2i) -> void:
		_picks.append(r)
		_starts.append(start))
	return b


func _mouse(b: BombBoard, kind: String, p: Vector2) -> void:
	var e: InputEvent
	if kind == "move":
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = p
		e = m
	else:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = kind == "down"
		mb.position = p
		e = mb
	b._gui_input(e)


## 칸 (x, y) 안의 점: f = 칸 안 비율 (0.5, 0.5 = 가운데)
func _pt(b: BombBoard, x: int, y: int, f: Vector2 = Vector2(0.5, 0.5)) -> Vector2:
	return b.origin + (Vector2(x, y) + f) * b.cell


## 누르고, 몇 군데 지나서, 뗌 → 고른 사각형
func _gesture(b: BombBoard, pts: Array) -> Rect2i:
	_picks.clear()
	_starts.clear()
	_mouse(b, "down", pts[0])
	for i in range(1, pts.size()):
		_mouse(b, "move", pts[i])
	_mouse(b, "up", pts[pts.size() - 1])
	return _picks[0] if _picks.size() == 1 else Rect2i(-1, -1, 0, 0)


func _test_board_input() -> void:
	var b := _make_board()
	var c := minf(b.cell.x, b.cell.y)
	_check(c > 50.0, "cell size %s" % b.cell)
	# 판이 가로를 꽉 채우고 (672 자리), 폭탄 사이가 옆으로 15 · 위아래로 12 넘게 떨어짐
	var board_w := b.cell.x * C + BombBoard.PAD * 2.0
	_check(board_w > 668.0 and board_w <= 672.01, "board fills the width (%.1f of 672)" % board_w)
	var d := b.bomb_radius() * 2.0
	_check(b.cell.x - d > 15.0, "side gap between bombs %.1f px" % (b.cell.x - d))
	_check(b.cell.y - d > 12.0, "gap between rows %.1f px" % (b.cell.y - d))
	_check(b.cell.x <= b.cell.y * BombBoard.STRETCH + 0.01 and b.cell.y <= b.cell.x * BombBoard.STRETCH + 0.01, "cells are not stretched too far %s" % b.cell)
	# 가운데를 톡 누름
	_check(_gesture(b, [_pt(b, 4, 6)]) == Rect2i(4, 6, 1, 1), "tap on the middle")
	# 폭탄 위쪽 끝을 누르고, 떼는 순간 손가락이 위로 조금 미끄러짐 (칸 경계를 넘음)
	var top := _pt(b, 4, 6, Vector2(0.5, 0.12))
	var r := _gesture(b, [top, top + Vector2(0, -c * 0.2), top + Vector2(0, -c * 0.3)])
	_check(r == Rect2i(4, 6, 1, 1), "tap near the top, slipping up on release: got %s" % r)
	# 아래쪽 끝을 누르고 아래로 미끄러짐
	var low := _pt(b, 4, 6, Vector2(0.5, 0.9))
	r = _gesture(b, [low, low + Vector2(0, c * 0.3)])
	_check(r == Rect2i(4, 6, 1, 1), "tap near the bottom, slipping down: got %s" % r)
	# 옆으로 떨림
	var side := _pt(b, 4, 6, Vector2(0.9, 0.5))
	r = _gesture(b, [side, side + Vector2(c * 0.25, -c * 0.1), side + Vector2(c * 0.15, 0)])
	_check(r == Rect2i(4, 6, 1, 1), "tap near the right edge with jitter: got %s" % r)
	# 진짜로 끌면 그대로 넓어짐: 가운데에서 오른쪽 아래 두 칸 너머 가운데로
	r = _gesture(b, [_pt(b, 2, 3), _pt(b, 3, 3), _pt(b, 4, 4), _pt(b, 4, 5)])
	_check(r == Rect2i(2, 3, 3, 3), "real drag 2,3 -> 4,5: got %s" % r)
	_check(_starts == [Vector2i(2, 3)], "the pressed cell comes with the rect: %s" % [_starts])
	r = _gesture(b, [_pt(b, 6, 9), _pt(b, 5, 8), _pt(b, 4, 7)])
	_check(r == Rect2i(4, 7, 3, 3) and _starts == [Vector2i(6, 9)], "drag up-left: pressed cell 6,9 (%s)" % [_starts])
	# 바로 위 칸 가운데로 끌면 위 칸까지
	r = _gesture(b, [_pt(b, 5, 8), _pt(b, 5, 7)])
	_check(r == Rect2i(5, 7, 1, 2), "drag one cell up: got %s" % r)
	# 넓혔다가 되돌아오면 줄어듦
	r = _gesture(b, [_pt(b, 1, 1), _pt(b, 3, 1), _pt(b, 3, 3), _pt(b, 2, 2)])
	_check(r == Rect2i(1, 1, 2, 2), "drag out and back: got %s" % r)
	# 판 밖으로 끌어도 판 끝에서 멈춤
	r = _gesture(b, [_pt(b, 8, 15), _pt(b, 8, 15) + Vector2(c * 5, c * 5)])
	_check(r == Rect2i(8, 15, C - 8, R - 15), "drag past the corner: got %s" % r)
	# 금 폭탄 + 숫자 하나를 고르면 합 풍선에 * 가 초록으로, 숫자가 둘이면 빨강
	b.logic.cells[2 * C + 3] = G
	b.logic.cells[2 * C + 4] = 9
	b.logic.cells[2 * C + 5] = 1
	b._select(Rect2i(3, 2, 2, 1))
	_check(b._sum.visible and b._sum_label.text == "*" and b._sum_style.bg_color == UIKit.GREEN, "gold + 9: green *")
	b._select(Rect2i(3, 2, 3, 1))
	_check(b._sum_label.text == "*" and b._sum_style.bg_color == Color.WHITE and b._sel_style.border_color == Color("#E8505B"), "gold + 9 + 1: red")
	b._cancel()
	root.remove_child(b)
	b.free()
