# 두뇌게임마니아 제목 글자를 Bagel Fat One (OFL) 글자 모양으로 SVG 로 만든다.
# 글꼴 파일은 게임에 넣지 않는다. 받는 곳: https://github.com/google/fonts/tree/main/ofl/bagelfatone
# 사용: python make_title_svg.py <fontTools 가 깔린 폴더> <BagelFatOne-Regular.ttf> assets/title_logo.svg <치수.json>
# 다시 만들었으면 치수.json 의 W·H / face / art_bottom 을
# scripts/ui/title_banner.gd 의 TITLE_SIZE / TITLE_FACE / TITLE_BOTTOM 에 옮겨 적는다.
import sys, math, json
sys.path.insert(0, sys.argv[1])
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.misc.transform import Transform

font = TTFont(sys.argv[2])
gs = font.getGlyphSet()
cmap = font.getBestCmap()
upm = font['head'].unitsPerEm

TEXT = "두뇌게임마니아"
EM = 168.0                                  # 글자 크기 (px / em)
ROT = [-6, 4, -3, 5, -4, 3, -6]             # 글자마다 기울기 (도)
DY = [0.04, -0.03, 0.02, -0.05, 0.03, -0.02, 0.04]   # 글자마다 위아래 통통 (em)
SC = [1.06, 1.06, 1.0, 1.0, 1.0, 1.0, 1.0]  # '두뇌'만 살짝 크게
TRACK = -0.06                               # 자간 (em): 테두리가 서로 겹쳐 한 덩어리
STROKE = 0.17 * EM                          # 잉크 테두리 (양쪽 합)
DEPTH = 0.10 * EM                           # 분홍 입체 두께
SHADOW = 0.07 * EM                          # 입체 아래 그림자
STEPS = 12
INK = "#160420"
PINK = (0xFF, 0x2D, 0x7A)

def glyph_ts(ox, oy):
    out = []
    x = 0.0
    for i, ch in enumerate(TEXT):
        gn = cmap[ord(ch)]
        aw = font['hmtx'][gn][0]
        s = EM / upm * SC[i]
        bp = BoundsPen(gs); gs[gn].draw(bp)
        xmin, ymin, xmax, ymax = bp.bounds
        cx, cy = (xmin + xmax) / 2, (ymin + ymax) / 2
        px = ox + x + cx * s
        py = oy - cy * s + DY[i] * EM
        t = Transform().translate(px, py).rotate(math.radians(ROT[i])).scale(s, -s).translate(-cx, -cy)
        out.append((gn, t))
        x += aw * s + TRACK * EM
    return out

def path_d(ts, dx=0.0, dy=0.0):
    parts = []
    for gn, t in ts:
        pen = SVGPathPen(gs, ntos=lambda v: ("%.1f" % v).rstrip('0').rstrip('.'))
        gs[gn].draw(TransformPen(pen, Transform().translate(dx, dy).transform(t)))
        parts.append(pen.getCommands())
    return " ".join(parts)

def bounds(ts):
    bp = BoundsPen(gs)
    for gn, t in ts:
        gs[gn].draw(TransformPen(bp, t))
    return bp.bounds   # xmin, ymin, xmax, ymax

# 1차: 글자 면 테두리 상자를 재서 여백을 정함
b = bounds(glyph_ts(0.0, 0.0))
m = STROKE / 2 + 6
ox, oy = -b[0] + m, -b[1] + m
ts = glyph_ts(ox, oy)
fx0, fy0, fx1, fy1 = bounds(ts)
W = math.ceil(fx1 + m)
H = math.ceil(fy1 + DEPTH + SHADOW + STROKE / 2 + 10)

def hexc(c):
    return "#%02X%02X%02X" % tuple(max(0, min(255, round(v))) for v in c)

svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">']
# 앞면: 위는 크림, 아래는 노랑 — 경계가 또렷한 셀 셰이딩 두 단
svg.append(f'<defs><linearGradient id="face" gradientUnits="userSpaceOnUse" x1="0" y1="{fy0:.1f}" x2="0" y2="{fy1:.1f}">'
           '<stop offset="0" stop-color="#FFFFF6"/><stop offset="0.5" stop-color="#FFF4CF"/>'
           '<stop offset="0.5" stop-color="#FFC93C"/><stop offset="1" stop-color="#FFAE1F"/></linearGradient></defs>')
# 그림자
svg.append(f'<g opacity="0.38"><path d="{path_d(ts, 0, DEPTH + SHADOW)}" fill="#000" stroke="#000" '
           f'stroke-width="{STROKE + 8:.1f}" stroke-linejoin="round"/></g>')
# 잉크 테두리 (입체 깊이만큼 쌓음)
for i in range(STEPS + 1):
    svg.append(f'<path d="{path_d(ts, 0, DEPTH * i / STEPS)}" fill="{INK}" stroke="{INK}" '
               f'stroke-width="{STROKE:.1f}" stroke-linejoin="round"/>')
# 분홍 입체 (아래로 갈수록 짙게)
for i in range(STEPS, 0, -1):
    k = 1 - 0.38 * i / STEPS
    svg.append(f'<path d="{path_d(ts, 0, DEPTH * i / STEPS)}" fill="{hexc([v * k for v in PINK])}"/>')
# 앞면
svg.append(f'<path d="{path_d(ts)}" fill="url(#face)"/>')
svg.append('</svg>')
open(sys.argv[3], 'w', encoding='utf-8', newline='\n').write("\n".join(svg) + "\n")
json.dump({"W": W, "H": H, "face": [round(fx0, 1), round(fy0, 1), round(fx1, 1), round(fy1, 1)],
           "art_bottom": round(fy1 + DEPTH + SHADOW + STROKE / 2 + 4, 1), "em": EM},
          open(sys.argv[4], 'w'), indent=1)
