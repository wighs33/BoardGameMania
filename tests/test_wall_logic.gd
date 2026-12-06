extends SceneTree
## 집넓히기 로직/AI 헤드리스 테스트 (9×9 판, 동그라미 · 네모 · 세모, 세모는 집에 들기 전까지 내 벽을 넘음)
## 실행: Godot_console.exe --headless --path . -s res://tests/test_wall_logic.gd

const ROUND := WallLogic.Kind.ROUND
const SQUARE := WallLogic.Kind.SQUARE
const TRI := WallLogic.Kind.TRI
const FAR := Vector2i(8, 8)   # 9×9 판의 오른쪽 아래 구석

var _fail := 0


func _init() -> void:
	_test_board_size()
	_test_moves()
	_test_tri_own_wall()
	_test_tri_other_walls()
	_test_tri_no_push()
	_test_tri_with_break()
	_test_tri_house_lock()
	_test_tri_lock_other_cases()
	_test_stuck_pair()
	_test_wall_break()
	_test_trio_setup()
	_test_duel_setup()
	_test_enclosure()
	_test_ai_apply_undo()
	_test_menu_entry()
	for lv in [[0, 1, 2], [2, 2, 2]]:
		_selfplay_trio(lv)
	for pair in [[1, 2], [2, 1]]:
		_selfplay_duel(pair)
	print("RESULT: ", "ALL PASSED" if _fail == 0 else "%d FAILED" % _fail)
	quit(1 if _fail > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail += 1
		print("  FAIL: ", msg)


## 배치가 끝난 2인 판. pieces: [[플레이어, 칸, 종류], ...]
func _board(pieces: Array, wall_break: bool = false) -> WallLogic:
	var L := WallLogic.new()
	L.setup(2, [[], []], pieces, wall_break)
	return L


## 말 하나만 있는 판 (상대 말은 먼 구석)
func _single(kind: int, at: Vector2i) -> WallLogic:
	return _board([[0, at, kind], [1, FAR, ROUND]])


## 판은 3인전 · 1:1 모두 9×9
func _test_board_size() -> void:
	var T := WallLogic.new()
	T.setup_trio()
	var D := WallLogic.new()
	D.setup_duel()
	for L in [T, D]:
		_check(L.size == 9, "board is 9x9, got %d" % L.size)
		_check(L.h_walls.size() == 72 and L.v_walls.size() == 72, "9x9 wall slots 72/72")
		_check(L.in_bounds(Vector2i(8, 8)) and not L.in_bounds(Vector2i(9, 0)), "bounds 0..8")
	_check(T.clone().size == 9, "clone keeps the size")
	var E := _single(SQUARE, Vector2i(8, 4))
	_check(E.is_wall(Vector2i(8, 4), 1) and not E.destinations(0).has(Vector2i(9, 4)), "edge at x=8")
	_check(E.destinations(0).has(Vector2i(6, 4)), "square goes 2 left from the edge")


func _test_moves() -> void:
	var R := _single(ROUND, Vector2i(3, 3))
	_check(R.phase == WallLogic.Phase.MOVE and R.current == 0, "no placement -> MOVE, first player")
	var dr := R.destinations(0)
	_check(dr.size() == 9, "round reach 8 (1 step + diagonals) + stay, got %d" % dr.size())
	_check(dr.has(Vector2i(4, 4)) and not dr.has(Vector2i(3, 1)), "round turns, no straight 2")
	_check(dr.has(Vector2i(3, 3)) and (dr[Vector2i(3, 3)]["path"] as Array).is_empty(), "round can stay (0-step move)")
	var S := _single(SQUARE, Vector2i(3, 3))
	var ds := S.destinations(0)
	_check(ds.size() == 9, "square reach 8 (straight 1~2) + stay, got %d" % ds.size())
	_check(ds.has(Vector2i(3, 1)) and not ds.has(Vector2i(4, 4)), "square goes straight 2, cannot turn")
	var T := _single(TRI, Vector2i(3, 3))
	var dt := T.destinations(0)
	_check(dt.size() == 5, "triangle reach 4 (1 step) + stay, got %d" % dt.size())
	for c in [Vector2i(3, 2), Vector2i(4, 3), Vector2i(3, 4), Vector2i(2, 3), Vector2i(3, 3)]:
		_check(dt.has(c), "triangle reaches %s" % c)
	_check(not dt.has(Vector2i(3, 1)) and not dt.has(Vector2i(4, 4)), "triangle: no 2 steps, no diagonal")
	for e in dt.values():
		_check(not (e as Dictionary).has("push"), "no push info any more")
	# 네 변이 모두 (남의) 벽이면 벽 세울 곳이 없어 제자리도 불가
	var M := _single(TRI, Vector2i(0, 0))
	M.set_wall(Vector2i(0, 0), 1, 2)
	M.set_wall(Vector2i(0, 0), 2, 2)
	_check(M.destinations(0).is_empty(), "fully walled piece cannot act")


## 세모는 내가 세운 벽을 넘어 1칸 감 (부수지 않고, 벽은 그대로 남음)
func _test_tri_own_wall() -> void:
	var L := _single(TRI, Vector2i(3, 3))
	L.set_wall(Vector2i(3, 3), 1, 1)   # 오른쪽: 내 벽
	L.set_wall(Vector2i(3, 3), 0, 1)   # 위: 내 벽
	var d := L.destinations(0)
	_check(d.size() == 5, "own walls do not block the triangle, got %d" % d.size())
	var e: Dictionary = d.get(Vector2i(4, 3), {})
	_check((e.get("broken", Vector2i(0, 0)) as Vector2i).x < 0, "crossing an own wall is not a break: %s" % e)
	_check((e.get("path", []) as Array) == [Vector2i(4, 3)], "still just 1 cell")
	_check(L.move_piece(0, Vector2i(4, 3)), "cross own wall")
	_check(L.piece_pos[0] == Vector2i(4, 3) and L.is_wall(Vector2i(3, 3), 1), "the crossed wall stays")
	_check(not L.open_dirs(Vector2i(4, 3)).has(3), "cannot wall the side that already has my wall")
	L.cancel_move()
	_check(L.piece_pos[0] == Vector2i(3, 3) and L.phase == WallLogic.Phase.MOVE, "cancel puts it back")
	_check(L.move_piece(0, Vector2i(3, 2)) and L.place_wall(1), "cross the top wall, then wall")
	# 동그라미 · 네모는 내 벽도 못 넘음
	for kind in [ROUND, SQUARE]:
		var K := _single(kind, Vector2i(3, 3))
		K.set_wall(Vector2i(3, 3), 1, 1)
		var dk := K.destinations(0)
		_check(not dk.has(Vector2i(4, 3)) and not dk.has(Vector2i(5, 3)), "kind %d stopped by its own wall" % kind)
	# 판 끝은 내 벽이 아님
	var B := _single(TRI, Vector2i(0, 3))
	_check(not B.destinations(0).has(Vector2i(-1, 3)), "edge is never crossed")
	_check(not B.can_cross(0, B.wall_slot(Vector2i(0, 3), 3)), "can_cross false on the edge")


## 상대 벽은 못 넘음. 내 벽 안에 갇혀도 세모는 빠져나옴
func _test_tri_other_walls() -> void:
	var L := _single(TRI, Vector2i(3, 3))
	L.set_wall(Vector2i(3, 3), 1, 2)   # 파랑 벽
	L.set_wall(Vector2i(3, 3), 2, 1)   # 내 벽
	var d := L.destinations(0)
	_check(not d.has(Vector2i(4, 3)), "enemy wall blocks the triangle")
	_check(d.has(Vector2i(3, 4)), "own wall below is crossed")
	_check(not L.move_piece(0, Vector2i(4, 3)), "crossing an enemy wall is refused")
	# 파랑의 세모는 빨강 벽을 못 넘고, 파랑 벽은 넘음
	var P := _board([[0, Vector2i(0, 0), ROUND], [1, Vector2i(5, 5), TRI]])
	P.set_wall(Vector2i(5, 5), 0, 1)
	P.set_wall(Vector2i(5, 5), 3, 2)
	var dp := P.destinations(1)
	_check(not dp.has(Vector2i(5, 4)) and dp.has(Vector2i(4, 5)), "blue triangle: red wall blocks, blue wall crossed")
	# 내 벽과 판 끝으로 꽉 막힌 구석: 동그라미는 아무것도 못 하지만 세모는 내 벽을 넘어 나감
	for kind in [ROUND, TRI]:
		var C := _single(kind, Vector2i(0, 0))
		C.set_wall(Vector2i(0, 0), 1, 1)
		C.set_wall(Vector2i(0, 0), 2, 1)
		var dc := C.destinations(0)
		_check(not dc.has(Vector2i(0, 0)), "kind %d: no free side, cannot stay" % kind)
		if kind == TRI:
			_check(dc.has(Vector2i(1, 0)) and dc.has(Vector2i(0, 1)) and dc.size() == 2, "triangle leaves through its own walls: %s" % [dc.keys()])
		else:
			_check(dc.is_empty(), "round is stuck in the corner")


## 밀기는 없음: 상대 말이 있는 칸으로는 세모도 못 감
func _test_tri_no_push() -> void:
	var L := _board([[0, Vector2i(3, 3), TRI], [1, Vector2i(4, 3), ROUND], [1, Vector2i(3, 2), SQUARE]])
	var d := L.destinations(0)
	_check(not d.has(Vector2i(4, 3)) and not d.has(Vector2i(3, 2)), "triangle cannot enter enemy cells")
	_check(not L.move_piece(0, Vector2i(4, 3)), "push move refused")
	_check(L.piece_pos[1] == Vector2i(4, 3), "enemy did not move")
	# 내 벽 너머에 상대 말이 있어도 못 들어감
	var W := _board([[0, Vector2i(3, 3), TRI], [1, Vector2i(4, 3), ROUND]])
	W.set_wall(Vector2i(3, 3), 1, 1)
	_check(not W.destinations(0).has(Vector2i(4, 3)), "own wall crossed but the cell is taken")
	var K := _board([[0, Vector2i(3, 3), TRI], [0, Vector2i(4, 3), ROUND], [1, FAR, ROUND]])
	_check(not K.destinations(0).has(Vector2i(4, 3)), "own piece also blocks")


## 3인전 벽 부수기와 함께: 내 벽은 부수기를 안 쓰고, 남의 벽은 부수기를 써야 함
func _test_tri_with_break() -> void:
	var L := _board([[0, Vector2i(3, 3), TRI], [1, FAR, ROUND]], true)
	L.set_wall(Vector2i(3, 3), 1, 1)   # 내 벽
	L.set_wall(Vector2i(3, 3), 3, 2)   # 파랑 벽
	var db := L.destinations(0, true)
	_check(((db.get(Vector2i(4, 3), {}) as Dictionary).get("broken", Vector2i(0, 0)) as Vector2i).x < 0, "own wall: no break needed")
	_check(((db.get(Vector2i(2, 3), {}) as Dictionary).get("broken", WallLogic.NO_SLOT) as Vector2i).x >= 0, "enemy wall: needs the break")
	_check(L.move_piece(0, Vector2i(4, 3), true), "cross own wall in break mode")
	_check(L.breaks_left[0] == 1 and L.is_wall(Vector2i(3, 3), 1), "break kept, wall kept")
	L.cancel_move()
	_check(L.move_piece(0, Vector2i(2, 3), true), "break the enemy wall")
	_check(L.breaks_left[0] == 0 and not L.is_wall(Vector2i(3, 3), 3), "break used on the enemy wall")


## 세모가 있는 구역이 한 번 집(내 말만 있는 구역)이 되면 그 세모는 끝까지 벽을 못 넘음
## 왼쪽 위 2칸 집 {(0,0),(1,0)}: (1,0) 오른쪽 · 아래는 미리 세운 내 벽, 세모가 (0,0) 아래에 벽을 세워 닫음
func _test_tri_house_lock() -> void:
	# 0 빨강 세모 (0,0), 1 빨강 동그라미 (4,4), 2 파랑 동그라미 (8,8), 3 파랑 네모 (3,0)
	var L := _board([[0, Vector2i(0, 0), TRI], [0, Vector2i(4, 4), ROUND], [1, FAR, ROUND], [1, Vector2i(3, 0), SQUARE]], true)
	L.set_wall(Vector2i(1, 0), 1, 1)
	L.set_wall(Vector2i(1, 0), 2, 1)
	_check(L.tri_locked == PackedByteArray([0, 0, 0, 0]), "nothing locked at the start")
	_check(not L.in_house(0) and L.can_cross(0, L.wall_slot(Vector2i(1, 0), 1)), "before the house: the triangle may cross its own wall")
	# 제자리에서 (0,0) 아래에 벽을 세워 집을 닫음
	_check(L.move_piece(0, Vector2i(0, 0)) and L.place_wall(2), "stay + close the house")
	_check(L.in_house(0) and L.tri_locked[0] == 1, "triangle in a house is locked")
	_check(L.tri_locked[1] == 0 and L.tri_locked[2] == 0 and L.tri_locked[3] == 0, "other pieces untouched")
	_check(L.phase == WallLogic.Phase.MOVE and L.current == 1, "game goes on (the rest is still shared)")
	_check(L.move_piece(2, Vector2i(8, 7)) and L.place_wall(3), "blue plays")
	var d := L.destinations(0)
	_check(d.has(Vector2i(0, 0)) and d.has(Vector2i(1, 0)) and d.size() == 2, "locked triangle moves only inside the house: %s" % [d.keys()])
	_check(not d.has(Vector2i(0, 1)), "locked triangle does not cross its own wall")
	_check(not L.can_cross(0, L.wall_slot(Vector2i(1, 0), 1)), "can_cross false once locked")
	_check(not L.move_piece(0, Vector2i(0, 1)), "crossing move refused")
	# 벽 부수기는 그대로 쓸 수 있음 (내 벽이라도 부수기 1회를 써야 함)
	var db := L.destinations(0, true)
	_check(((db.get(Vector2i(0, 1), {}) as Dictionary).get("broken", WallLogic.NO_SLOT) as Vector2i).x >= 0, "locked triangle may still use the wall break")
	_check(L.clone().tri_locked[0] == 1, "clone keeps the lock")
	# 파랑이 부수기로 집을 열고 들어와도 잠금은 그대로
	_check(L.move_piece(1, Vector2i(4, 3)) and L.place_wall(0), "red round plays")
	_check(L.current == 1 and L.move_piece(3, Vector2i(1, 0), true) and L.move_broken.x >= 0, "blue square breaks into the house")
	_check(L.place_wall(1), "blue walls behind itself")
	_check(not L.in_house(0), "the house is shared now")
	_check(L.tri_locked[0] == 1, "the lock stays after the house is broken open")
	_check(not L.destinations(0).has(Vector2i(0, 1)), "still no crossing")


## 상대 말이 같은 구역에 있으면 집이 아님 · 상대 벽으로 닫혀도 잠김 · 내 벽을 넘어 빈 구역에 들어가 집이 되면 잠김
func _test_tri_lock_other_cases() -> void:
	# 같은 구역에 파랑 말이 있으면 집이 아님
	var S := _board([[0, Vector2i(0, 0), TRI], [1, Vector2i(1, 0), ROUND], [1, FAR, SQUARE]])
	S.set_wall(Vector2i(1, 0), 1, 2)
	S.set_wall(Vector2i(1, 0), 2, 2)
	_check(S.move_piece(0, Vector2i(0, 0)) and S.place_wall(2), "red walls below (0,0)")
	_check(not S.in_house(0) and S.tri_locked[0] == 0, "shared region is not a house")
	# 파랑이 세운 벽으로 닫혀도 빨강 세모는 잠김
	# 0 빨강 세모 (0,0), 1 빨강 동그라미 (5,5), 2 파랑 동그라미 (1,1), 3 파랑 네모 (8,8)
	var C := _board([[0, Vector2i(0, 0), TRI], [0, Vector2i(5, 5), ROUND], [1, Vector2i(1, 1), ROUND], [1, FAR, SQUARE]])
	C.set_wall(Vector2i(1, 0), 2, 2)
	C.set_wall(Vector2i(1, 0), 1, 1)
	_check(C.move_piece(1, Vector2i(5, 4)) and C.place_wall(0), "red round plays")
	_check(C.tri_locked[0] == 0, "corner still open below (0,0)")
	_check(C.move_piece(2, Vector2i(0, 1)) and C.place_wall(0), "blue round closes the corner with a blue wall")
	_check(C.tri_locked[0] == 1, "a house closed by blue still locks red's triangle")
	# 내 벽을 넘어 빈 구역 {(0,0),(0,1)} 에 들어간 뒤 벽을 세워 혼자 있게 되면 잠김
	var F := _board([[0, Vector2i(1, 0), TRI], [0, Vector2i(5, 5), ROUND], [1, FAR, ROUND]])
	F.set_wall(Vector2i(0, 0), 1, 1)   # (0,0)|(1,0) 사이 내 벽
	F.set_wall(Vector2i(0, 1), 2, 2)   # (0,1) 아래 파랑 벽
	F.set_wall(Vector2i(0, 1), 1, 2)   # (0,1)|(1,1) 사이 파랑 벽
	_check(F.move_piece(0, Vector2i(0, 0)) and F.place_wall(2), "cross into the empty pocket, wall below")
	_check(F.tri_locked[0] == 1, "triangle alone in the pocket is in a house -> locked")
	# 말 놓는 동안에는 잠기지 않음 (벽이 없고 한 사람 말만 놓인 판이어도)
	var P := WallLogic.new()
	P.setup_duel()
	P.place_piece(Vector2i(2, 2), TRI)
	_check(P.tri_locked == PackedByteArray([0]), "no lock while placing")


## 아래쪽 두 칸짜리 구역에 서로 다른 편 말 둘이 갇힌 상황 (실제 플레이에서 나온 막힘)
## 옆칸이 상대 말뿐이라 둘 다 움직일 수 없지만, 제자리에서 사이에 벽을 세워 끝낼 수 있어야 한다
## (둘러싼 벽은 모두 파랑 벽이라 빨강 세모도 못 넘음)
func _test_stuck_pair() -> void:
	for kind in [ROUND, TRI]:
		var L := _board([[0, Vector2i(2, 8), kind], [1, Vector2i(3, 8), ROUND]])
		L.set_wall(Vector2i(2, 8), 3, 2)
		L.set_wall(Vector2i(2, 8), 0, 2)
		L.set_wall(Vector2i(3, 8), 0, 2)
		L.set_wall(Vector2i(3, 8), 1, 2)
		_check(not L.is_finished(), "kind%d stuck pair shares a region" % kind)
		_check(L.player_can_act(0) and L.player_can_act(1), "kind%d both stuck pieces can still act" % kind)
		var d := L.destinations(0)
		_check(d.size() == 1 and d.has(Vector2i(2, 8)), "kind%d only option is staying" % kind)
		var mv := WallAI.new(WallAI.Level.HARD).choose_move(L.clone(), 0)
		_check(not mv.is_empty() and mv[1] == Vector2i(2, 8) and int(mv[2]) == 1, "kind%d AI walls off the pair: %s" % [kind, mv])
		_check(L.move_piece(0, Vector2i(2, 8)) and L.place_wall(1), "kind%d stay + wall" % kind)
		_check(L.phase == WallLogic.Phase.OVER and L.is_finished(), "kind%d game ends after splitting the pair" % kind)
	# 둘러싼 벽이 내 벽이면 세모는 빠져나갈 수 있음
	var E := _board([[0, Vector2i(2, 8), TRI], [1, Vector2i(3, 8), ROUND]])
	E.set_wall(Vector2i(2, 8), 3, 1)
	E.set_wall(Vector2i(2, 8), 0, 1)
	E.set_wall(Vector2i(3, 8), 0, 2)
	E.set_wall(Vector2i(3, 8), 1, 2)
	var de := E.destinations(0)
	_check(de.has(Vector2i(1, 8)) and de.has(Vector2i(2, 7)), "triangle escapes through its own walls")


func _test_wall_break() -> void:
	var L := _board([[0, Vector2i(0, 0), ROUND], [1, FAR, ROUND]], true)
	L.set_wall(Vector2i(0, 0), 1, 2)   # 오른쪽 벽
	_check(not L.destinations(0, false).has(Vector2i(1, 0)), "wall blocks normally")
	var db := L.destinations(0, true)
	_check(db.has(Vector2i(1, 0)) and (db[Vector2i(1, 0)]["broken"] as Vector2i).x >= 0, "break lets you pass")
	_check(L.move_piece(0, Vector2i(1, 0), true), "move with break")
	_check(not L.is_wall(Vector2i(0, 0), 1) and L.breaks_left[0] == 0, "wall removed, break used")
	L.cancel_move()
	_check(L.is_wall(Vector2i(0, 0), 1) and L.breaks_left[0] == 1 and L.piece_pos[0] == Vector2i(0, 0), "cancel restores wall and break")
	L.move_piece(0, Vector2i(1, 0), true)
	L.place_wall(2)
	_check(L.breaks_left[0] == 0, "break consumed after turn")
	_check(L.destinations(L.pieces_of(1)[0], true).size() > 0, "other player still has a break")


func _kinds_of(L: WallLogic, p: int) -> Array:
	var out := []
	for i in L.pieces_of(p):
		out.append(L.piece_kind[i])
	out.sort()
	return out


## 3인전: 각자 세 모양을 하나씩, 1-2-3-3-2-1-1-2-3 순서로 골라 놓음
func _test_trio_setup() -> void:
	var L := WallLogic.new()
	L.setup_trio()
	_check(L.piece_pos.is_empty() and L.phase == WallLogic.Phase.PLACE, "trio starts empty")
	_check(L.remaining_kinds(0) == [ROUND, SQUARE, TRI], "each player has round, square, triangle")
	var cells := [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 8), Vector2i(8, 8), Vector2i(4, 4),
		Vector2i(4, 0), Vector2i(0, 4), Vector2i(8, 4), Vector2i(4, 8)]
	var order := []
	for i in cells.size():
		order.append(L.current)
		if i == 0:
			_check(L.place_piece(cells[i], TRI), "player 1 may start with the triangle")
			_check(L.remaining_kinds(0) == [ROUND, SQUARE], "triangle used up")
		elif i == 5:
			_check(not L.place_piece(cells[i], TRI), "a second triangle is refused")
			_check(L.place_piece(cells[i], SQUARE), "player 1 picks the square")
		else:
			_check(L.place_piece(cells[i]), "trio place %s" % cells[i])
	_check(not L.place_piece(Vector2i(9, 9)), "outside the 9x9 board refused")
	_check(order == [0, 1, 2, 2, 1, 0, 0, 1, 2], "trio snake order 1-2-3-3-2-1-1-2-3, got %s" % [order])
	_check(L.phase == WallLogic.Phase.MOVE and L.current == 0, "first player moves first")
	_check(L.breaks_left == PackedInt32Array([1, 1, 1]), "trio has wall breaks")
	for p in 3:
		_check(_kinds_of(L, p) == [ROUND, SQUARE, TRI], "player %d has one of each shape" % p)


## 1:1: 고정 자리 없이 각자 세 모양을 1-2-2-1-1-2 순서로 놓음, 벽 부수기 없음
func _test_duel_setup() -> void:
	var L := WallLogic.new()
	L.setup_duel()
	_check(L.piece_pos.is_empty(), "duel has no fixed pieces")
	var order := []
	for c in [Vector2i(3, 3), Vector2i(3, 4), Vector2i(4, 3), Vector2i(2, 2), Vector2i(1, 1), Vector2i(8, 8)]:
		order.append(L.current)
		_check(L.place_piece(c), "duel place %s" % c)
	_check(order == [0, 1, 1, 0, 0, 1], "duel order 1-2-2-1-1-2, got %s" % [order])
	_check(_kinds_of(L, 0) == [ROUND, SQUARE, TRI] and _kinds_of(L, 1) == [ROUND, SQUARE, TRI], "3 shapes each")
	_check(L.breaks_left == PackedInt32Array([0, 0]), "no wall break in duel")
	_check(L.phase == WallLogic.Phase.MOVE and L.current == 0, "duel: first player moves first")


func _test_enclosure() -> void:
	var L := _board([[0, Vector2i(0, 0), ROUND], [1, FAR, ROUND]])
	L.set_wall(Vector2i(1, 0), 1, 1)
	L.set_wall(Vector2i(1, 1), 1, 1)
	L.set_wall(Vector2i(0, 1), 2, 1)
	L.set_wall(Vector2i(1, 1), 2, 1)
	_check(L.is_finished(), "enclosed -> finished")
	var sc := L.scores()
	_check(int(sc[0]["area"]) == 4 and int(sc[1]["area"]) == 77, "areas 4/77, got %s" % [sc])
	_check(L.winner() == 1 and L.ranking() == [1, 0], "blue wins")


## AI 가 내 벽 넘는 수를 보고, 해 보고 되돌릴 때 판이 그대로 돌아오는지
func _test_ai_apply_undo() -> void:
	var L := _board([[0, Vector2i(3, 3), TRI], [0, Vector2i(1, 1), SQUARE], [1, Vector2i(5, 3), ROUND], [1, Vector2i(3, 5), SQUARE]], true)
	L.set_wall(Vector2i(3, 3), 0, 1)   # 내 벽 (세모가 넘을 수 있음)
	L.set_wall(Vector2i(3, 3), 1, 2)   # 파랑 벽 (부수기를 써야 함)
	var ai := WallAI.new(WallAI.Level.HARD)
	var moves: Array = ai._moves(L, 0)
	_check(moves.any(func(m: Array) -> bool: return m[0] == 0 and m[1] == Vector2i(3, 2) and (m[3] as Vector2i).x < 0), "AI sees crossing its own wall")
	_check(moves.any(func(m: Array) -> bool: return m[0] == 0 and m[1] == Vector2i(4, 3) and (m[3] as Vector2i).x >= 0), "AI sees breaking the enemy wall")
	_check(moves.all(func(m: Array) -> bool: return m.size() == 4), "move = [piece, cell, dir, broken]")
	var pos := L.piece_pos.duplicate()
	var hw := L.h_walls.duplicate()
	var vw := L.v_walls.duplicate()
	for mv in moves:
		var saved: Array = ai._apply(L, mv, 0, true)
		ai._undo(L, mv, 0, saved)
		_check(L.piece_pos == pos and L.h_walls == hw and L.v_walls == vw and L.breaks_left[0] == 1 and L.tri_locked == PackedByteArray([0, 0, 0, 0]), "AI undo restores %s" % [mv])
	var pick: Array = ai.choose_move(L.clone(), 0)
	_check(not pick.is_empty() and L.move_piece(pick[0], pick[1], (pick[3] as Vector2i).x >= 0) and L.place_wall(pick[2]), "AI move is legal: %s" % [pick])
	# 수를 해 보면 집에 들어간 세모가 잠기고, 되돌리면 풀림
	var H := _board([[0, Vector2i(0, 0), TRI], [0, Vector2i(4, 4), ROUND], [1, FAR, ROUND]])
	H.set_wall(Vector2i(1, 0), 1, 1)
	H.set_wall(Vector2i(1, 0), 2, 1)
	var close := [0, Vector2i(0, 0), 2, WallLogic.NO_SLOT]
	var plain: Array = ai._apply(H, close, 0)
	_check(H.tri_locked[0] == 0, "scoring-only apply skips the lock check")
	ai._undo(H, close, 0, plain)
	var sv: Array = ai._apply(H, close, 0, true)
	_check(H.tri_locked[0] == 1 and (sv[2] as Array) == [0], "AI apply locks the housed triangle")
	_check(not ai._moves(H, 0).any(func(m: Array) -> bool: return m[0] == 0 and m[1] == Vector2i(0, 1)), "AI sees no crossing after the lock")
	ai._undo(H, close, 0, sv)
	_check(H.tri_locked[0] == 0 and not H.is_wall(Vector2i(0, 0), 2), "AI undo unlocks")


## 메뉴에는 집넓히기 카드 하나만
func _test_menu_entry() -> void:
	var gl: Node = load("res://scripts/global.gd").new()
	var house: Array = gl.games.filter(func(g: Dictionary) -> bool: return g["id"] == "house")
	_check(house.size() == 1, "one 집넓히기 card")
	if house.size() == 1:
		_check(house[0]["title"] == "집넓히기" and ResourceLoader.exists(house[0]["scene"]), "집넓히기 card: %s" % house[0])
	for g in gl.games:
		_check(not (g["id"] in ["wall", "wall2"]) and str(g["scene"]).find("wall2") < 0, "old wall cards gone: %s" % g["id"])
	_check(not ResourceLoader.exists("res://games/wall/wall2_game.tscn"), "wall2 scene removed")
	gl.free()


## 이번 이동이 세모가 내 벽을 넘은 것인지
func _crossed_own_wall(L: WallLogic, mv: Array) -> bool:
	var i: int = mv[0]
	if L.piece_kind[i] != TRI:
		return false
	var from := L.piece_pos[i]
	var to: Vector2i = mv[1]
	var d := WallLogic.DIRS.find(to - from)
	return d >= 0 and L.is_wall(from, d)


func _run(L: WallLogic, ais: Array) -> Dictionary:
	var max_ms := 0
	var moves := 0
	var guard := 0
	var breaks := 0
	var crosses := 0
	while L.phase != WallLogic.Phase.OVER and guard < 800:
		guard += 1
		var ai: WallAI = ais[L.current]
		var t0 := Time.get_ticks_msec()
		if L.phase == WallLogic.Phase.PLACE:
			var pl: Array = ai.choose_placement(L.clone(), L.current)
			_check(L.place_piece(pl[0], pl[1]), "AI placement legal")
		else:
			var mv: Array = ai.choose_move(L.clone(), L.current)
			if mv.is_empty():
				_check(false, "AI found no move")
				break
			var brk := (mv[3] as Vector2i).x >= 0
			if not brk and _crossed_own_wall(L, mv):
				crosses += 1
				_check(L.tri_locked[int(mv[0])] == 0, "a locked triangle never crosses")
			_check(L.move_piece(mv[0], mv[1], brk), "AI move legal")
			_check(L.place_wall(mv[2]), "AI wall legal")
			if brk:
				breaks += 1
			moves += 1
		max_ms = maxi(max_ms, Time.get_ticks_msec() - t0)
	_check(L.phase == WallLogic.Phase.OVER, "game finished")
	var locks := 0
	for i in L.tri_locked.size():
		locks += L.tri_locked[i]
		if L.piece_kind[i] != TRI:
			_check(L.tri_locked[i] == 0, "only triangles get locked")
	return {"moves": moves, "max_ms": max_ms, "breaks": breaks, "crosses": crosses, "locks": locks}


func _selfplay_trio(lv: Array) -> void:
	var L := WallLogic.new()
	L.setup_trio()
	var r := _run(L, [WallAI.new(lv[0]), WallAI.new(lv[1]), WallAI.new(lv[2])])
	var sc := L.scores()
	var areas := []
	for p in 3:
		areas.append(int(sc[p]["area"]))
		_check(_kinds_of(L, p) == [ROUND, SQUARE, TRI], "AI placed one of each shape")
	print("3인 AI%s: %d턴, 땅 %s, 순위 %s, 벽부수기 %d회, 세모 내 벽 넘기 %d회, 집에 든 세모 %d개, 최대 생각 %dms" % [lv, r["moves"], areas, L.ranking(), r["breaks"], r["crosses"], r["locks"], r["max_ms"]])


func _selfplay_duel(pair: Array) -> void:
	var L := WallLogic.new()
	L.setup_duel()
	var r := _run(L, [WallAI.new(pair[0]), WallAI.new(pair[1])])
	var sc := L.scores()
	print("1:1 AI%d vs AI%d: %d턴, 땅 %d:%d, 승자 %d, 세모 내 벽 넘기 %d회, 집에 든 세모 %d개, 최대 생각 %dms" % [pair[0], pair[1], r["moves"], int(sc[0]["area"]), int(sc[1]["area"]), L.winner(), r["crosses"], r["locks"], r["max_ms"]])
