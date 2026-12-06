extends SceneTree
## 행성 합치기 테스트: 규칙 숫자(MergeLogic) + Godot 2D 물리로 실제로 떨어뜨려 합쳐지는지(MergeBox)
## 실행: Godot_console.exe --headless --path . -s res://tests/test_merge_logic.gd --fixed-fps 60
## (--fixed-fps 60 이 없으면 물리 시간이 실제 시간대로 흘러서 1분 넘게 걸려요)

const FPS := 60
var _fail := 0


func _initialize() -> void:
	_test_tables()
	_test_take()
	_test_merge_score()
	_test_tick_over()
	_run_physics()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail += 1
		print("  FAIL: ", msg)


# ══════════════════════════════════════════════════════
#  규칙 숫자
# ══════════════════════════════════════════════════════
func _test_tables() -> void:
	var L := MergeLogic
	_check(L.TIERS == 11 and L.NAMES.size() == 11 and L.RADII.size() == 11, "11 tiers")
	_check(MergeArt.COLORS.size() == L.TIERS and MergeArt.POP == L.TIERS and MergeArt.WAVE == L.TIERS + 1, "a color per planet, pop and wave after them")
	_check(L.NAMES == ["명왕성", "달", "수성", "화성", "금성", "지구", "해왕성", "천왕성", "토성", "목성", "태양"], "planet ladder in real size order")
	for t in range(1, L.TIERS):
		_check(L.radius(t) > L.radius(t - 1), "%s body bigger than %s" % [L.NAMES[t], L.NAMES[t - 1]])
	var S := MergeArt.SATURN
	_check(MergeArt.reach(S) > L.radius(S + 1) and MergeArt.reach(S) < L.radius(L.TIERS - 1),
		"토성 ring reaches past 목성's body but stays inside 태양's (%.0f)" % MergeArt.reach(S))
	_check(MergeArt.reach(S - 1) == L.radius(S - 1), "only 토성 has a ring")
	_check(L.radius(L.TIERS - 1) * 2.0 < MergeBox.W * 0.5, "the sun fits in the box with room")
	_check(L.radius(-3) == L.radius(0) and L.radius(99) == L.radius(L.TIERS - 1), "radius clamps")
	var pts := []
	for t in L.TIERS:
		pts.append(L.points_for(t))
	_check(pts == [0, 1, 4, 9, 16, 25, 36, 49, 64, 81, 100], "points table %s" % [pts])
	_check(L.vanish_bonus() == 200, "two suns make a supernova for 200")
	_check(L.SPAWN_TIERS == 5 and L.NAMES[L.SPAWN_TIERS - 1] == "금성", "drops are 명왕성~금성")
	_check(L.NAMES[L.RARE_TIER] == "지구" and is_equal_approx(L.RARE_CHANCE, 0.05), "sometimes (5%) a 지구 drops")
	_check(L.NAMES[L.FIRST_BIG] == "지구", "big-planet toasts start at 지구")
	# 자전: 목성이 4초에 한 바퀴, 나머지는 실제 자전 주기 비율 그대로
	_check(L.DAY_HOURS.size() == L.TIERS, "a spin period per planet")
	_check(is_equal_approx(L.spin_period(9), 4.0), "목성 turns once in 4 s (%.2f)" % L.spin_period(9))
	_check(absf(L.spin_period(5) - 9.64) < 0.01 and absf(L.spin_period(8) - 4.26) < 0.01,
		"지구 9.6 s, 토성 4.3 s: real ratio to 목성 (%.2f, %.2f)" % [L.spin_period(5), L.spin_period(8)])
	_check(absf(L.spin_period(4) / L.spin_period(5) - 5832.5 / 23.93) < 0.01, "금성 day is 243.7 Earth days long")
	var order := range(L.TIERS)
	order.sort_custom(func(a: int, b: int) -> bool: return L.spin_period(a) < L.spin_period(b))
	_check(order == [9, 8, 6, 7, 5, 3, 0, 10, 1, 2, 4], "spin order 목성 fastest .. 금성 slowest %s" % [order])
	# 재질: 단단할수록 덜 물렁함
	var ST := MergeLogic.Stuff
	_check(L.STUFF.size() == L.TIERS, "a stuff per planet")
	_check(L.stuff(0) == ST.ICE and L.stuff(1) == ST.ROCK and L.stuff(5) == ST.ROCK and L.stuff(6) == ST.ICE_GIANT
		and L.stuff(7) == ST.ICE_GIANT and L.stuff(8) == ST.GAS_GIANT and L.stuff(9) == ST.GAS_GIANT and L.stuff(10) == ST.PLASMA,
		"명왕성 ice, 달~지구 rock, 해왕성 천왕성 ice giants, 토성 목성 gas giants, 태양 plasma")
	var J := MergeBox.JELLY
	_check(J.size() == L.STUFF_NAMES.size(), "jelly per stuff")
	for i in range(1, J.size()):
		_check(J[i].gain > J[i - 1].gain and J[i].most > J[i - 1].most and J[i].from < J[i - 1].from
			and J[i].w < J[i - 1].w and J[i].zeta < J[i - 1].zeta,
			"%s is softer than %s" % [L.STUFF_NAMES[i], L.STUFF_NAMES[i - 1]])
	var sizes := MergeArt.atlas_sizes()
	_check(sizes.size() == L.TIERS + 4 and MergeArt.RING_ICE == L.TIERS + 2 and MergeArt.RING_ROCK == L.TIERS + 3,
		"atlas has 11 planets + pop + wave + 2 ring bits")
	# 토성 고리 알갱이: 실제 공전 주기 비율 (안쪽일수록 빠름), 고리 띠 안에서만, 몸 뒤로 지나가면 숨음
	_check(absf(L.ring_period(0.0) - 3.19) < 0.02 and absf(L.ring_period(1.0) - 5.78) < 0.02,
		"ring bits go round in 3.2 s (inner, 7.9 h) .. 5.8 s (outer, 14.3 h): %.2f, %.2f" % [L.ring_period(0.0), L.ring_period(1.0)])
	_check(L.ring_period(0.0) < L.spin_period(MergeArt.SATURN), "the inner ring goes round faster than 토성 spins (as in real life)")
	var R := MergeArt.reach(MergeArt.SATURN)
	var inside := true
	for u in [0.0, 0.5, 1.0]:
		for k in 24:
			var a := TAU * k / 24.0
			var q := MergeArt.ring_point(R, u, a).rotated(-MergeArt.SATURN_TILT)
			var lo := pow(q.x / (MergeArt.RING_IN.x * R), 2) + pow(q.y / (MergeArt.RING_IN.y * R), 2)
			var hi := pow(q.x / R, 2) + pow(q.y / (MergeArt.RING_RY * R), 2)
			inside = inside and lo > 1.0 and hi < 1.0
	_check(inside, "ring bits stay on the ring band")
	_check(MergeArt.ring_bit_alpha(R, 0.5, PI / 2.0) == 1.0 and MergeArt.ring_bit_alpha(R, 0.5, -PI / 2.0) == 0.0
		and MergeArt.ring_bit_alpha(R, 0.5, -0.05) == 1.0,
		"front bits show, bits behind the body hide, bits at the tips show")
	for t in L.TIERS:
		var s: Vector2 = sizes[t]
		_check(s.x == s.y and s.x > MergeArt.reach(t) * 2.0, "%s cell is a square around the planet" % L.NAMES[t])


func _test_take() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var L := MergeLogic.new()
	L.setup(rng)
	var counts := []
	counts.resize(MergeLogic.RARE_TIER + 1)
	counts.fill(0)
	var ok := true
	var n := 40000
	for i in n:
		var cur := L.current
		var nxt := L.next
		var t := L.take()
		if t != cur or L.current != nxt:
			ok = false
		if t < 0 or t > MergeLogic.RARE_TIER:
			ok = false
		else:
			counts[t] += 1
	_check(ok, "take returns current, next moves up, only 명왕성~금성 or 지구")
	_check(L.dropped == n, "dropped count")
	var normal := (1.0 - MergeLogic.RARE_CHANCE) / MergeLogic.SPAWN_TIERS
	for t in MergeLogic.SPAWN_TIERS:
		_check(absf(counts[t] / float(n) - normal) < 0.01, "spawn rate of %s near 19%%: %s" % [MergeLogic.NAMES[t], counts])
	var rare: float = counts[MergeLogic.RARE_TIER] / float(n)
	print("  drops in %d: %s (지구 %.1f%%)" % [n, counts, rare * 100.0])
	_check(absf(rare - MergeLogic.RARE_CHANCE) < 0.005, "지구 drops about 1 in 20 (%.3f)" % rare)


func _test_merge_score() -> void:
	var L := MergeLogic.new()
	L.setup()
	_check(L.merge(0) == 1 and L.score == 1, "명왕성 -> 달, 1 point")
	_check(L.merge(4) == 5 and L.score == 1 + 25, "금성 -> 지구, 25 points")
	_check(L.biggest >= 5, "biggest so far = 지구 or more")
	_check(L.merge(9) == 10 and L.score == 26 + 100, "목성 -> 태양, 100")
	_check(L.merge(10) == -1 and L.score == 126 + 200, "two suns vanish, 200")
	_check(L.merges == 4, "merge count")


func _test_tick_over() -> void:
	var dt := 1.0 / FPS
	_check(MergeLogic.tick_over(0.5, 0.2, -10.0, dt) == 0.0, "fresh planet does not count")
	_check(MergeLogic.tick_over(0.5, 3.0, 5.0, dt) == 0.0, "below the line resets")
	_check(is_equal_approx(MergeLogic.tick_over(0.5, 3.0, -5.0, dt), 0.5 + dt), "above the line adds up")
	var t := 0.0
	var frames := 0
	while t < MergeLogic.OVER_TIME:
		t = MergeLogic.tick_over(t, 5.0, -1.0, dt)
		frames += 1
	_check(frames == MergeLogic.OVER_TIME * FPS or frames == MergeLogic.OVER_TIME * FPS + 1, "over after 2 s (%d frames)" % frames)


# ══════════════════════════════════════════════════════
#  물리 (실제로 떨어뜨림)
# ══════════════════════════════════════════════════════
func _run_physics() -> void:
	await _test_pair_merges()
	await _test_no_merge_different()
	await _test_chain()
	await _test_aim_clamp()
	await _test_saturn_shape()
	await _test_spin()
	await _test_spin_push()
	await _test_squish()
	await _test_soft()
	await _test_shock()
	await _test_biggest_vanish()
	await _test_pause()
	await _test_fill_until_over()
	print("RESULT: ", "ALL PASSED" if _fail == 0 else "%d FAILED" % _fail)
	quit(1 if _fail > 0 else 0)


func _box(seed_value: int = 1) -> MergeBox:
	var b := MergeBox.new()
	root.add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	b.reset(rng)
	return b


func _free(b: MergeBox) -> void:
	root.remove_child(b)
	b.free()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tiers(b: MergeBox) -> Array:
	var out := []
	for f in b.units:
		out.append(f.tier)
	out.sort()
	return out


func _floor_y(t: int) -> float:
	return MergeBox.H - MergeLogic.radius(t)


## 같은 행성 둘: 하나를 바닥에 두고 하나를 위에서 떨어뜨리면 한 단계 위 하나가 됨
func _test_pair_merges() -> void:
	var b := _box()
	b._make_unit(2, Vector2(300, _floor_y(2)))
	b.logic.current = 2
	b.set_aim(300)
	_check(b.drop(), "can drop at start")
	_check(not b.drop(), "can't drop again right away")
	var merged := []
	b.merged.connect(func(t: int, _at: Vector2, p: int) -> void: merged.append([t, p]))
	await _frames(FPS * 2)
	_check(_tiers(b) == [3], "two 수성 -> one 화성, got %s" % [_tiers(b)])
	_check(merged == [[3, 9]], "merged signal (tier, points) %s" % [merged])
	_check(b.logic.score == 9, "score 9, got %d" % b.logic.score)
	_check(b.can_drop(), "next planet ready after the gap")
	if b.units.size() == 1:
		var f: MergeBox.Unit = b.units[0]
		_check(is_equal_approx(f.k, 1.0) and f.grow_t >= 1.0, "merged planet grew to full size")
		_check(absf(f.position.y - _floor_y(3)) < 3.0, "merged planet rests on the floor (y %.1f)" % f.position.y)
	_free(b)


func _test_no_merge_different() -> void:
	var b := _box()
	b._make_unit(1, Vector2(300, _floor_y(1)))
	b._make_unit(2, Vector2(300, MergeBox.H - 200))
	await _frames(FPS * 2)
	_check(_tiers(b) == [1, 2], "달 and 수성 stay apart, got %s" % [_tiers(b)])
	_check(b.logic.score == 0, "no score")
	_free(b)


## 연달아 합치기: 왼쪽 벽 옆 바닥에 달, 그 옆에 명왕성. 명왕성을 하나 더 떨어뜨리면 달이 되고, 그 달이 옆 달과 닿아 수성
func _test_chain() -> void:
	var b := _box()
	var r1 := MergeLogic.radius(1)
	var r0 := MergeLogic.radius(0)
	b._make_unit(1, Vector2(r1, _floor_y(1)))
	b._make_unit(0, Vector2(r1 * 2.0 + r0 + 1.0, _floor_y(0)))
	b._make_unit(0, Vector2(r1 * 2.0 + r0 + 1.0, MergeBox.H - 200.0))
	await _frames(FPS * 3)
	_check(_tiers(b) == [2], "chain 명왕성 -> 달 -> 수성, got %s" % [_tiers(b)])
	_check(b.logic.score == 1 + 4, "chain score 5, got %d" % b.logic.score)
	_free(b)


## 조준: 벽에 닿지 않게 반지름만큼 안쪽에서 떨어짐
func _test_aim_clamp() -> void:
	var b := _box()
	b.logic.current = 4
	b.set_aim(-50.0)
	_check(is_equal_approx(b.clamp_x(b.aim_x, 4), MergeLogic.radius(4) + 1.0), "aim at the left wall stops a radius away")
	_check(b.drop(), "drop at the wall")
	var f: MergeBox.Unit = b.units[0]
	_check(is_equal_approx(f.position.x, MergeLogic.radius(4) + 1.0), "dropped at x %.1f" % f.position.x)
	await _frames(FPS)
	_check(f.position.x >= MergeLogic.radius(4) - 1.0, "stays inside the wall (x %.1f)" % f.position.x)
	_free(b)


## 토성: 물리 모양이 그림(몸 + 비스듬한 고리)과 같아서, 바닥에 놓이면 그림 아랫끝이 바닥에 닿음 (떠 있지 않음)
func _test_saturn_shape() -> void:
	var S := MergeArt.SATURN
	var r := MergeArt.reach(S)   # 고리 끝까지
	var b := _box()
	var f := b._make_unit(S, Vector2(300, MergeBox.H - r - 40.0))
	f.spin = 0.0     # 고리를 그림 처음 각도(비스듬히 누움)로 멈춰 두고 잼
	f.spin_v = 0.0
	b._turn(f)
	_check(f.shapes.size() == 2, "saturn = body circle + ring")
	_check(is_equal_approx(f.core, r * MergeArt.SATURN_BODY) and is_equal_approx(f.core, MergeLogic.radius(S)),
		"body circle is the drawn body, sized like the other planets (%.0f > 천왕성 %.0f)" % [f.core, MergeLogic.radius(S - 1)])
	_check(is_equal_approx(f.mass, pow(f.core / 30.0, 2.0)), "the ring adds no weight")
	var far := 0.0
	for p in f.hull:
		far = maxf(far, p.length())
	_check(far <= r + 0.01 and far > r - 2.0, "ring reaches the edge of the drawing (%.1f of %.1f)" % [far, r])
	await _frames(FPS * 3)
	_check(absf(f.bottom() - MergeBox.H) < 2.5, "saturn rests on the floor, no gap (bottom %.1f)" % f.bottom())
	_check(f.top() > MergeBox.H - r * 2.0 + 20.0, "lying saturn is lower than a full circle (top %.1f)" % f.top())
	# 위에서 떨어진 달이 처음 닿는 높이: 몸 위는 몸 꼭대기에서, 고리 끝 위는 고리 끝에서 (예전 큰 동그라미 높이가 아님)
	var r1 := MergeLogic.radius(1)
	var hit := await _first_touch(b, f, Vector2(f.position.x, MergeBox.H - 330.0))
	_check(absf(hit - (f.position.y - f.core - r1)) < 6.0, "a moon touches the top of the body (y %.1f, want %.1f)" % [hit, f.position.y - f.core - r1])
	var tip := f.ring_point(0)
	var past := tip.x + 4.0   # 고리 끝 바로 바깥: 몸에는 닿을 수 없는 자리 (고리가 없으면 그냥 지나감)
	_check(past - f.position.x > f.core + r1, "a moon over the ring tip could not touch the body")
	hit = await _first_touch(b, f, Vector2(past, MergeBox.H - 330.0))
	_check(hit < tip.y - r1 * 0.5 and hit > tip.y - r1 - 8.0, "a moon dropped over the ring tip touches the ring (y %.1f, tip %.1f)" % [hit, tip.y])
	_free(b)
	# 합쳐져 생긴 토성도 작게 시작해서 몸 · 고리가 함께 커짐
	b = _box()
	var u := MergeLogic.radius(S - 1)
	b._make_unit(S - 1, Vector2(300, MergeBox.H - u))
	b._make_unit(S - 1, Vector2(300, MergeBox.H - u * 3.0 - 10.0))
	await _frames(FPS * 3)
	_check(_tiers(b) == [S], "two 천왕성 -> 토성, got %s" % [_tiers(b)])
	if b.units.size() == 1:
		var n: MergeBox.Unit = b.units[0]
		_check(is_equal_approx(n.k, 1.0) and n.shapes[1].scale.is_equal_approx(Vector2.ONE), "merged saturn grew ring and body to full size")
		_check(absf(n.bottom() - MergeBox.H) < 4.0, "merged saturn rests on the floor (bottom %.1f)" % n.bottom())   # 고리가 돌며 들썩여서 조금 넉넉히
	_free(b)


## 자전: 행성은 실제 자전 주기 비율로 제자리에서 돌고(굴러가지 않음), 멈추면 자전도 멈춤.
## 토성은 고리 물리 모양도 그림과 같은 각도로 돌아서, 고리가 서면 몸 위로 솟고 바닥에선 제자리에서 들썩이기만 함
func _test_spin() -> void:
	var b := _box()
	var f := b._make_unit(5, Vector2(300, _floor_y(5)))
	await _frames(FPS)
	var s0 := f.spin
	var x0 := f.position.x
	var r0 := f.rotation
	await _frames(FPS * 2)
	var turned := angle_difference(s0, f.spin)
	var want := MergeBox.SPIN_DIR * MergeLogic.spin_speed(5) * 2.0
	_check(absf(turned - want) < 0.02, "지구 turns %.3f rad in 2 s (want %.3f)" % [turned, want])
	_check(absf(f.position.x - x0) < 0.5 and absf(f.rotation - r0) < 0.01, "spins in place, does not roll away (x %.1f -> %.1f)" % [x0, f.position.x])
	b.set_paused(true)
	await _frames(2)
	var s1 := f.spin
	await _frames(30)
	_check(f.spin == s1, "paused: no spin")
	b.set_paused(false)
	_free(b)
	# 손에서 돌던 각도 그대로 떨어짐
	b = _box()
	b._held_spin = 1.25
	b.logic.current = 3
	b.drop()
	_check(b.units.size() == 1 and is_equal_approx(b.units[0].spin, 1.25), "a dropped planet keeps the angle it had in hand")
	_free(b)
	# 토성
	b = _box()
	var S := MergeArt.SATURN
	var sat := b._make_unit(S, Vector2(300, _floor_y(S)))
	var x1 := sat.position.x
	var lo := INF
	var hi := -INF
	var stood := false
	var lay := false
	var same := true
	for i in int(FPS * MergeLogic.spin_period(S) * 2.0):
		await physics_frame
		same = same and is_equal_approx(sat.shapes[1].rotation, sat.spin)
		if i > FPS:
			lo = minf(lo, sat.bottom())
			hi = maxf(hi, sat.bottom())
		stood = stood or sat.top() < sat.position.y - sat.core - 20.0
		lay = lay or absf(sat.position.y + sat.core - MergeBox.H) < 1.5
	_check(same, "the ring collision turns with the picture")
	_check(stood and lay, "the ring stands up over the body, then lies down so the body touches the floor")
	_check(lo > MergeBox.H - 10.0 and hi < MergeBox.H + 4.0, "spinning saturn stays on the floor, only hopping a little (bottom %.1f..%.1f)" % [lo, hi])
	_check(absf(sat.position.x - x1) < 3.0, "spinning saturn does not roll away (x %.1f -> %.1f)" % [x1, sat.position.x])
	_free(b)


## 자전이 닿은 행성을 밂: 빨리 도는 목성 꼭대기에 얹힌 명왕성은 꼭대기 표면이 도는 쪽(왼쪽)으로 끌려가 미끄러져 내려가고,
## 목성은 거의 안 밀림. 거의 안 도는 금성 위의 달은 그대로. 자전을 멈춘 목성 위의 명왕성도 그대로 (밀어낸 것이 자전 때문인지)
func _test_spin_push() -> void:
	for c in [[9, 0, true], [9, 0, false], [4, 1, true]]:
		var t: int = c[0]
		var b := _box()
		var big := b._make_unit(t, Vector2(300, _floor_y(t)))
		if not c[2]:
			big.spin_v = 0.0
		var small := b._make_unit(c[1], Vector2(300, _floor_y(t) - MergeLogic.radius(t) - MergeLogic.radius(c[1])))
		small.spin_v = 0.0   # 얹힌 행성 자신의 자전은 빼고 봄
		var x0 := small.position.x
		var bx := big.position.x
		await _frames(FPS * 2)
		var dx := small.position.x - x0
		var what := "%s on a %s %s" % [MergeLogic.NAMES[c[1]], "spinning" if c[2] else "still", MergeLogic.NAMES[t]]
		if t == 9 and c[2]:
			_check(dx < -40.0, "%s is carried the way the top turns (left) and slides off (dx %.1f)" % [what, dx])
			_check(absf(big.position.x - bx) < 3.0, "the heavy 목성 itself barely moves (%.1f)" % (big.position.x - bx))
		else:
			_check(absf(dx) < 3.0, "%s stays put (dx %.1f)" % [what, dx])
		_free(b)
	# 멈추면 밀지 않음
	var b2 := _box()
	b2._make_unit(9, Vector2(300, _floor_y(9)))
	var p := b2._make_unit(0, Vector2(300, _floor_y(9) - MergeLogic.radius(9) - MergeLogic.radius(0)))
	p.spin_v = 0.0
	await _frames(3)
	b2.set_paused(true)
	var v0 := p.linear_velocity
	b2._physics_process(1.0 / FPS)
	_check(p.linear_velocity == v0, "paused: no push")
	b2.set_paused(false)
	_free(b2)


## 물렁함: 떨어져 바닥에 부딪치면 눌렸다가 출렁이고, 가만히 놓이면 제 모양으로 멈춤
func _test_squish() -> void:
	var b := _box()
	var f := b._make_unit(3, Vector2(300, MergeBox.H - 400.0))
	var most := 0.0
	var stretched := false
	for i in FPS * 2:
		await physics_frame
		most = maxf(most, f.wob)
		stretched = stretched or f.wob < -0.01
	_check(most > 0.03 and most <= f.jelly.most, "landing squishes the rocky planet a little (%.3f)" % most)
	_check(stretched, "it springs back past round (jelly wobble)")
	_check(f.wob_dir.y < -0.8, "squished along the floor normal %s" % f.wob_dir)
	await _frames(FPS)
	var still := true
	for i in FPS:
		await physics_frame
		still = still and f.wob == 0.0
	_check(still, "a resting planet stays round")
	_free(b)


## 재질마다 물렁함: 같은 높이에서 떨어지면 암석 < 얼음 거인 < 가스 거인 순으로 많이 눌리고, 가스 행성은 더 오래 출렁임.
## 바닥에 가만히 있던 목성도 위에 떨어진 금성에 눌리고 (같은 금성에 맞은 지구보다 많이), 다시 동그랗게 멈춤
func _test_soft() -> void:
	var most := {}
	var lasts := {}
	for t in [5, 6, 9]:   # 지구(암석) · 해왕성(얼음 거인) · 목성(가스 거인)
		var b := _box()
		var f := b._make_unit(t, Vector2(300, MergeBox.H - 450.0))
		var m := 0.0
		var last := 0
		for i in FPS * 3:
			await physics_frame
			m = maxf(m, f.wob)
			if f.wob != 0.0:
				last = i
		most[t] = m
		lasts[t] = last
		_free(b)
	print("  landing squish: 지구 %.3f, 해왕성 %.3f, 목성 %.3f; wobbles until frame 지구 %d, 해왕성 %d, 목성 %d" % [
		most[5], most[6], most[9], lasts[5], lasts[6], lasts[9]])
	_check(most[5] < most[6] and most[6] < most[9], "softer stuff squishes more (지구 %.3f < 해왕성 %.3f < 목성 %.3f)" % [most[5], most[6], most[9]])
	_check(lasts[9] > lasts[5], "gas wobbles longer than rock (%d vs %d frames)" % [lasts[9], lasts[5]])
	# 맞은 쪽: 바닥에 가만히 있다가 위에 떨어진 금성에 눌림
	var hit := {}
	for t in [5, 9]:
		var b := _box()
		var o := b._make_unit(t, Vector2(300, _floor_y(t)))
		await _frames(FPS)
		b._make_unit(4, Vector2(300, _floor_y(t) - MergeLogic.radius(t) - 260.0))
		var m := 0.0
		var dir := Vector2.ZERO
		for i in FPS * 2:
			await physics_frame
			if o.wob > m:
				m = o.wob
				dir = o.wob_dir
		hit[t] = m
		if t == 9:
			_check(dir.y < -0.8, "hit from above: the top caves in, the bottom stays on the floor %s" % dir)
			await _frames(FPS * 3)
			_check(o.wob == 0.0, "the gas giant settles round again (%.3f)" % o.wob)
		_free(b)
	print("  hit by a 금성 from above: 지구 %.3f, 목성 %.3f" % [hit[5], hit[9]])
	_check(hit[9] > 0.03 and hit[9] > hit[5], "a 금성 landing on a resting 목성 squishes it more than a 지구 (%.3f vs %.3f)" % [hit[9], hit[5]])


## 충격파: 합쳐지면 가까운 행성은 바깥쪽으로 살짝 밀리고, 먼 행성은 그대로
func _test_shock() -> void:
	var b := _box()
	var y := MergeBox.H - 300.0
	var near := b._make_unit(0, Vector2(230, y))     # 합쳐질 자리(300)에서 왼쪽으로 70
	var far := b._make_unit(0, Vector2(420, y))      # 오른쪽으로 120 (금성 충격파가 닿는 94 밖)
	b.set_paused(true)   # 중력 없이 충격파만 보려고 물리를 멈춤
	await _frames(2)
	near.linear_velocity = Vector2.ZERO
	far.linear_velocity = Vector2.ZERO
	b._shock(Vector2(300, y), MergeLogic.radius(4))
	var v := near.linear_velocity
	_check(v.x < -30.0 and absf(v.y) < 1.0, "near planet is pushed away from the merge (%s)" % v)
	_check(v.length() <= MergeBox.SHOCK_PUSH, "only a slight push (%.0f px/s)" % v.length())
	_check(far.linear_velocity == Vector2.ZERO, "far planet is untouched")
	b.set_paused(false)
	_free(b)
	# 실제로 합쳐질 때: 옆에 있던 행성이 밀려나며 물렁하게 출렁임
	b = _box()
	var r2 := MergeLogic.radius(2)
	b._make_unit(2, Vector2(300, _floor_y(2)))
	var side := b._make_unit(0, Vector2(300 + r2 + MergeLogic.radius(0) + 2.0, _floor_y(0)))
	await _frames(FPS)
	var x0 := side.position.x
	b._make_unit(2, Vector2(300, MergeBox.H - 200.0))
	var shook := 0.0
	for i in FPS * 2:
		await physics_frame
		shook = maxf(shook, absf(side.wob))
	_check(_tiers(b) == [0, 3], "수성 pair merged, 명왕성 still there, got %s" % [_tiers(b)])
	_check(side.position.x > x0 + 3.0, "the neighbour was pushed outward (%.1f -> %.1f)" % [x0, side.position.x])
	_check(shook > 0.01, "the neighbour wobbles from the shock (%.3f)" % shook)
	_free(b)


## 달 하나를 at 에서 떨어뜨려 target 에 처음 닿은 때의 달 가운데 높이 (닿지 않으면 INF). 재고 나서 달은 치움
func _first_touch(b: MergeBox, target: MergeBox.Unit, at: Vector2) -> float:
	var g := b._make_unit(1, at)
	var y := INF
	for i in FPS * 2:
		await physics_frame
		if target in g.get_colliding_bodies():
			y = g.position.y
			break
	b._remove(g)
	await _frames(5)
	return y


func _test_biggest_vanish() -> void:
	var b := _box()
	var top := MergeLogic.TIERS - 1
	var r := MergeLogic.radius(top)
	b._make_unit(top, Vector2(300, MergeBox.H - r))
	b._make_unit(top, Vector2(300, MergeBox.H - r * 3.0 - 20.0))
	await _frames(FPS * 2)
	_check(b.units.is_empty(), "two suns vanish, left %s" % [_tiers(b)])
	_check(b.logic.score == 200, "200 points, got %d" % b.logic.score)
	_free(b)


## 멈추면 공중의 행성도 그대로, 풀면 다시 떨어짐
func _test_pause() -> void:
	var b := _box()
	var f := b._make_unit(3, Vector2(300, 100))
	await _frames(10)
	b.set_paused(true)
	await _frames(2)
	var y0 := f.position.y
	await _frames(30)
	_check(is_equal_approx(f.position.y, y0), "paused: no fall (%.2f -> %.2f)" % [y0, f.position.y])
	_check(not b.drop(), "can't drop while paused")
	b.set_paused(false)
	await _frames(10)
	_check(f.position.y > y0 + 5.0, "resumed: falls again")
	_free(b)


## 아무 데나 계속 떨어뜨리면: 행성은 상자 밖으로 나가지 않고, 넘치면 끝나며, 끝날 땐 정말 선 위에 행성이 있음
func _test_fill_until_over() -> void:
	var b := _box(5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var over := [false]
	var top_at_over := [INF]   # 끝나는 순간 가장 높은 행성 윗끝 (그 뒤로 조금 가라앉을 수 있어서 바로 잼)
	b.overflowed.connect(func() -> void:
		over[0] = true
		for f in b.units:
			top_at_over[0] = minf(top_at_over[0], f.top()))
	var escaped := 0
	var early_over := false
	var drops := 0
	while not over[0] and drops < 1500:
		b.set_aim(rng.randf_range(0.0, MergeBox.W))
		if b.drop():
			drops += 1
		await _frames(int(FPS * MergeBox.DROP_GAP) + 1)
		if drops <= 12 and over[0]:
			early_over = true
		for f in b.units:
			if f.position.x < -10.0 or f.position.x > MergeBox.W + 10.0 or f.position.y > MergeBox.H + 10.0:
				escaped += 1
	print("  fill: %d drops, %d merges, score %d, biggest %s, units left %d, pulled back inside %d" % [drops, b.logic.merges,
		b.logic.score, MergeLogic.NAMES[b.logic.biggest], b.units.size(), b.rescued])
	_check(over[0], "random dropping ends with an overflow")
	_check(b.logic.over, "logic knows it's over")
	_check(not early_over, "no overflow in the first 12 drops")
	_check(escaped == 0, "no planet left the box (%d)" % escaped)
	_check(top_at_over[0] < 0.0, "a planet is above the line when it ends (%.1f)" % top_at_over[0])
	_check(b.logic.merges > 10, "merges happen while filling (%d)" % b.logic.merges)
	_check(not b.drop(), "no dropping after the end")
	_free(b)
