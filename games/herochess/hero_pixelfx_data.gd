class_name HeroPixelFxData
extends RefCounted
## pixelfx(MIT) 스프라이트 시트 정보. pixelfx/export_godot.mjs 가 만든 파일 (손으로 고치지 않음)
## 이름: {w, h: 프레임 크기, n: 장 수, cols: 한 줄 장 수, fps, pivot: 효과 원점(발밑) 픽셀, loop}

const DATA := {
	"thrust": {"w": 149, "h": 73, "n": 19, "cols": 4, "fps": 30, "pivot": Vector2(9, 59), "loop": false},   # melee/thrust
	"slash": {"w": 131, "h": 104, "n": 19, "cols": 4, "fps": 30, "pivot": Vector2(44, 92), "loop": false},   # melee/sword-slash
	"reap": {"w": 130, "h": 69, "n": 20, "cols": 4, "fps": 15, "pivot": Vector2(60, 59), "loop": false},   # melee/scythe-reap
	"spin": {"w": 180, "h": 103, "n": 11, "cols": 3, "fps": 15, "pivot": Vector2(78, 83), "loop": false},   # melee/spin-slash
	"crit": {"w": 175, "h": 133, "n": 10, "cols": 3, "fps": 15, "pivot": Vector2(78, 103), "loop": false},   # impacts/crit-hit
	"hitspark": {"w": 124, "h": 73, "n": 16, "cols": 4, "fps": 30, "pivot": Vector2(35, 57), "loop": false},   # impacts/hit-spark
	"pillar": {"w": 192, "h": 231, "n": 14, "cols": 5, "fps": 7.5, "pivot": Vector2(96, 204), "loop": false},   # holy/holy-pillar
	"smite": {"w": 182, "h": 176, "n": 16, "cols": 4, "fps": 10, "pivot": Vector2(91, 148), "loop": false},   # holy/smite
	"slam": {"w": 246, "h": 148, "n": 15, "cols": 4, "fps": 10, "pivot": Vector2(123, 104), "loop": false},   # impacts/ground-slam
	"landing": {"w": 138, "h": 43, "n": 14, "cols": 3, "fps": 15, "pivot": Vector2(70, 28), "loop": false},   # impacts/heavy-landing
	"poof": {"w": 93, "h": 78, "n": 19, "cols": 4, "fps": 15, "pivot": Vector2(44, 66), "loop": false},   # spawn/poof
	"zap": {"w": 131, "h": 106, "n": 13, "cols": 4, "fps": 15, "pivot": Vector2(76, 53), "loop": false},   # lightning/zap-hit
	"stunned": {"w": 51, "h": 41, "n": 16, "cols": 4, "fps": 15, "pivot": Vector2(25, 56), "loop": true},   # status/stunned
	"blessing": {"w": 54, "h": 127, "n": 19, "cols": 7, "fps": 15, "pivot": Vector2(27, 108), "loop": true},   # holy/blessing
	"manaburst": {"w": 174, "h": 147, "n": 11, "cols": 4, "fps": 10, "pivot": Vector2(91, 121), "loop": false},   # arcane/mana-burst
	"earthspike": {"w": 245, "h": 141, "n": 11, "cols": 3, "fps": 10, "pivot": Vector2(115, 123), "loop": false},   # nature/earth-spike
	"dirt": {"w": 243, "h": 161, "n": 8, "cols": 3, "fps": 7.5, "pivot": Vector2(128, 127), "loop": false},   # explosions/dirt-explosion
	"explosion": {"w": 207, "h": 180, "n": 10, "cols": 3, "fps": 7.5, "pivot": Vector2(104, 136), "loop": false},   # explosions/small-explosion
	"shield": {"w": 74, "h": 78, "n": 16, "cols": 5, "fps": 15, "pivot": Vector2(37, 63), "loop": true},   # holy/divine-shield
	"block": {"w": 113, "h": 80, "n": 25, "cols": 5, "fps": 30, "pivot": Vector2(20, 65), "loop": false},   # impacts/shield-block
	"sunburst": {"w": 112, "h": 112, "n": 16, "cols": 4, "fps": 15, "pivot": Vector2(56, 56), "loop": true},   # holy/sunburst
	"hex": {"w": 104, "h": 111, "n": 19, "cols": 5, "fps": 10, "pivot": Vector2(50, 104), "loop": false},   # shadow/hex-sigil
	"fireball": {"w": 119, "h": 56, "n": 18, "cols": 3, "fps": 15, "pivot": Vector2(95, 28), "loop": true},   # fire/fireball
	"darkball": {"w": 119, "h": 56, "n": 18, "cols": 3, "fps": 15, "pivot": Vector2(95, 28), "loop": true},   # fire/fireball
}
