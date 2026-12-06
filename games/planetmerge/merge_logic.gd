class_name MergeLogic
extends RefCounted
## 행성 합치기 규칙 (물리 없이 숫자만): 행성 단계 · 크기 · 점수 · 다음 행성 뽑기 · 넘침 판정
## 행성은 동그라미라서 물리 모양도 동그라미 하나. 물리는 MergeBox 가 Godot 2D 물리로 맡음

## 명왕성부터 태양까지 11단계 (실제 크기 순서). 같은 행성 둘이 닿으면 다음 단계 하나로
const NAMES := ["명왕성", "달", "수성", "화성", "금성", "지구", "해왕성", "천왕성", "토성", "목성", "태양"]
## 몸 반지름 (화면 좌표, 토성은 고리를 뺀 몸). 실제 비율(태양은 지구의 109배)은 너무 커서 단계마다 조금씩 커지게
## 토성 고리는 몸 밖으로 더 나옴 (MergeArt.reach)
## (2026-12-05 처음 크기 18 · 24 · 31 · 39 · 47 · 57 · 69 · 83 · 99 · 117 · 140 에서 모두 10% 키움)
const RADII := [20.0, 26.0, 34.0, 43.0, 52.0, 63.0, 76.0, 91.0, 109.0, 129.0, 154.0]
const TIERS := 11
const SPAWN_TIERS := 5          # 보통 떨어지는 것은 명왕성~금성 5가지 중 하나 (같은 확률)
const RARE_TIER := 5            # 가끔은 지구가 떨어짐 (떨어질 수 있는 가장 큰 행성)
const RARE_CHANCE := 0.05       # 지구가 나올 확률 5% (20번에 1번쯤). 나머지 95% 를 명왕성~금성이 19% 씩
const FIRST_BIG := 5            # 지구부터는 이 판에서 처음 만들면 알림
const OVER_TIME := 2.0          # 행성이 우주 위쪽 선을 넘은 채 이만큼(초) 머물면 끝
const SETTLE := 1.0             # 떨어뜨린 행성은 이 시간 동안 넘침을 세지 않음 (위에서 떨어지는 중이라)
const SUPERNOVA_BONUS := 200    # 태양 둘이 만나 둘 다 사라지면 받는 점수
## 실제 자전 주기 (시간, 별을 기준으로 한 바퀴). 달은 공전과 같은 27.3일, 태양은 적도 25.4일
## 방향은 따르지 않고 모두 같은 쪽으로 돎 (금성 · 천왕성 · 명왕성의 거꾸로 도는 것은 무시)
const DAY_HOURS := [153.3, 655.7, 1407.6, 24.62, 5832.5, 23.93, 16.11, 17.24, 10.56, 9.925, 609.1]
const FASTEST_TURN := 4.0       # 가장 빨리 도는 목성이 한 바퀴 도는 시간(초). 나머지는 실제 비율 그대로
## 토성 고리: 그린 고리 안쪽 ~ 바깥 = 실제 B 고리 안쪽 92,000 km ~ A 고리 바깥 136,775 km (토성 가운데에서)
const RING_KM := Vector2(92000.0, 136775.0)
const SATURN_GM := 37931187.0   # 토성 중력 상수 (km³/s²)
## 행성 재질 (실제로 무엇으로 되어 있나). 단단할수록 덜 물렁함 (MergeBox.JELLY)
enum Stuff { ROCK, ICE, ICE_GIANT, GAS_GIANT, PLASMA }
const STUFF_NAMES := ["암석", "얼음", "얼음 거인", "가스 거인", "플라스마"]
## 명왕성 얼음 · 달 수성 화성 금성 지구 암석(금속 핵) · 해왕성 천왕성 얼음 거인(가스 껍질 아래 얼음 · 물) · 토성 목성 가스 거인 · 태양 플라스마
const STUFF := [Stuff.ICE, Stuff.ROCK, Stuff.ROCK, Stuff.ROCK, Stuff.ROCK, Stuff.ROCK,
	Stuff.ICE_GIANT, Stuff.ICE_GIANT, Stuff.GAS_GIANT, Stuff.GAS_GIANT, Stuff.PLASMA]

var score := 0
var merges := 0
var biggest := 0                # 지금까지 만든 가장 높은 단계
var dropped := 0
var current := 0                # 지금 손에 든 행성
var next := 0                   # 그다음 행성
var over := false
var _rng: RandomNumberGenerator


func setup(rng: RandomNumberGenerator = null) -> void:
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	score = 0
	merges = 0
	biggest = 0
	dropped = 0
	over = false
	current = _draw_tier()
	next = _draw_tier()


static func radius(tier: int) -> float:
	return RADII[clampi(tier, 0, TIERS - 1)]


## 이 단계를 만들면 얻는 점수: 단계 번호의 제곱. 달 1 · 수성 4 · 화성 9 · … · 목성 81 · 태양 100
static func points_for(tier: int) -> int:
	return tier * tier


## 이 행성이 한 바퀴 자전하는 시간 (초): 목성 4초 · 토성 4.3 · 지구 9.6 · 명왕성 62 · 달 264 · 금성 2350 (39분)
static func spin_period(tier: int) -> float:
	return FASTEST_TURN * DAY_HOURS[clampi(tier, 0, TIERS - 1)] / DAY_HOURS.min()


## 이 행성의 재질 (Stuff)
static func stuff(tier: int) -> int:
	return STUFF[clampi(tier, 0, TIERS - 1)]


## 토성 고리 알갱이가 고리를 한 바퀴 도는 시간 (초). u: 고리 안쪽 0 ~ 바깥 1
## 실제 공전 주기(케플러 법칙: 안쪽일수록 빠름, B 고리 안쪽 7.9시간 ~ A 고리 바깥 14.3시간)를 자전과 같은 비율(목성 9.9시간 = 4초)로 줄임
static func ring_period(u: float) -> float:
	var a := lerpf(RING_KM.x, RING_KM.y, clampf(u, 0.0, 1.0))
	var hours := TAU * sqrt(a * a * a / SATURN_GM) / 3600.0
	return FASTEST_TURN * hours / DAY_HOURS.min()


## 자전 빠르기 (rad/s)
static func spin_speed(tier: int) -> float:
	return TAU / spin_period(tier)


## 태양 둘이 만나 둘 다 사라질 때 얻는 점수
static func vanish_bonus() -> int:
	return SUPERNOVA_BONUS


## 같은 단계 tier 둘이 합쳐짐: 새 단계를 돌려줌 (-1 = 태양 둘이라 둘 다 사라짐). 점수도 여기서 올라감
func merge(tier: int) -> int:
	merges += 1
	if tier >= TIERS - 1:
		score += vanish_bonus()
		return -1
	var t := tier + 1
	score += points_for(t)
	biggest = maxi(biggest, t)
	return t


## 손에 든 행성을 떨어뜨림: 그 단계를 돌려주고, 다음 것이 손으로 오고, 새 다음 것을 뽑음
func take() -> int:
	var t := current
	current = next
	next = _draw_tier()
	dropped += 1
	biggest = maxi(biggest, t)
	return t


func _draw_tier() -> int:
	if _rng.randf() < RARE_CHANCE:
		return RARE_TIER
	return _rng.randi_range(0, SPAWN_TIERS - 1)


## 넘침 시계 한 칸: over_t(선을 넘은 채 머문 시간)를 돌려줌. top < 0 = 행성 윗끝이 선 위
static func tick_over(over_t: float, age: float, top: float, dt: float) -> float:
	if age < SETTLE or top >= 0.0:
		return 0.0
	return over_t + dt
