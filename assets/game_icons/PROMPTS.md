# 게임 아이콘 이미지 생성 프롬프트

메인 메뉴 카드의 아이콘 칸에 들어갈 그림입니다. 지금은 칸마다 게임 원래 아이콘(코드로 그린 `GameIcon`)이 나옵니다. 그림 파일을 넣으면 그 그림으로 바뀝니다.

## 넣는 법

1. 그림을 **`assets/game_icons/<게임 id>.png`** 로 저장합니다 (예: `herogrow.png`).
   - 정사각형 512×512 또는 1024×1024, **배경이 투명한 PNG**.
   - 투명 배경을 못 만드는 도구라면 흰 단색 배경으로 만든 뒤 배경을 지웁니다.
2. Godot 편집기를 한 번 열어 그림을 불러오게 합니다.
3. 메뉴를 열면 원래 아이콘 대신 그 그림이 자동으로 나옵니다. 그림은 칸보다 16% 크게 얹혀 스티커처럼 살짝 튀어나옵니다.

칸 바탕은 게임 고유색으로 칠해져 있습니다. 그래서 프롬프트마다 "그 색을 주인공 색으로 쓰지 말 것"을 넣었습니다. 같은 색이면 바탕에 묻혀 사라집니다.

## 공통 스타일 (모든 프롬프트 끝에 그대로 붙임)

헤더 그림(선글라스 낀 뇌, 전구, 느낌표, 물감 튀김)과 같은 결을 노린 문장입니다.

```
Style: playful cartoon game icon, single centered object, chunky rounded proportions,
very thick dark plum outline (#160420) around every shape, vivid flat cel shading with exactly
one hard-edged highlight tone and one hard-edged shadow tone (no soft gradients),
saturated candy palette (hot pink #FF2D7A, orange #FF8A1E, sunny yellow #FFC93C,
cyan #19C3E6, violet #9B4DFF, white), two or three tiny paint-splash droplets as accents,
simple bold silhouette that still reads at 64 px, object fills about 85% of the canvas,
transparent background, square 1:1, 1024x1024.
Avoid: text, letters, numbers, logos, frames, borders, background scenery, cast shadow on the
ground, photorealism, 3D render look, glossy plastic, thin lines, tiny details.
```

---

## 먼저 요청한 4개

### herogrow.png — 영웅키우기 (칸 색 #F05D5E 코랄 빨강)
```
A brave little chibi archer hero in a cyan hood, pulling back a glowing yellow bow and aiming
straight up, while a wobbly black goo blob with two angry white eyes rises from below.
The hero and arrow are the focus. Do not use coral red (#F05D5E) as a main color; it is the
tile color behind the icon.
```

### herochess.png — 히어로 체스 (칸 색 #3FA9F5 파랑)
```
A chess-piece hero: a chunky golden knight-style chess piece wearing a tiny red cape and
holding a sword, standing in front of a small crumbling stone castle tower with a pink flag.
Do not use sky blue (#3FA9F5) as a main color; it is the tile color behind the icon.
```

### house.png — 집넓히기 (칸 색 #FF8A65 살구 주황)
```
A cute cozy little house being built on a grid board: its walls are thick violet wall segments,
and around it sit three chunky game pieces, a yellow circle, a cyan square and a pink triangle,
the triangle pushing forward with a small motion swoosh.
Do not use apricot orange (#FF8A65) as a main color; it is the tile color behind the icon.
```

### omok.png — 오목 (칸 색 #9C88FF 연보라)
```
A corner of a light wooden game board where five glossy black stones stand in a perfect
diagonal row with a yellow sparkle line running through them, and two white stones
sit nearby.
Do not use lavender (#9C88FF) as a main color; it is the tile color behind the icon.
```

---

## 나머지 9개 (같은 틀)

### reversi.png — 리버시 (칸 색 #44C47A 초록)
```
One big round game disc caught mid-flip, half black and half white, with curved yellow motion
arcs around it and a second disc already flipped below.
Do not use green (#44C47A) as a main color; it is the tile color behind the icon.
```

### liar.png — 라이어 찾기 (칸 색 #26B8C9 청록)
```
A big yellow magnifying glass hovering over three round speech bubbles; inside the lens one
bubble wears a sneaky pink party mask, the other two bubbles are plain white.
Do not use teal (#26B8C9) as a main color; it is the tile color behind the icon.
```

### davinci.png — 비밀 숫자 (칸 색 #5C6BC0 남색)
```
Three chunky standing game tiles in a row: two show bold dot patterns (no digits), the middle
one is face-down in hot pink with a big white question-mark shape, a small spotlight glow on it.
Do not use indigo (#5C6BC0) as a main color; it is the tile color behind the icon.
```

### rummy.png — 타일 러미 (칸 색 #F5A623 호박색)
```
A fanned hand of four chunky cream game tiles, each with a different colored gem dot pattern
(red, blue, black, cyan), and in front a grinning joker tile with a tiny jester hat.
Do not use amber (#F5A623) as a main color; it is the tile color behind the icon.
```

### fruitbell.png — 과일 종치기 (칸 색 #FF6F91 분홍)
```
A shiny golden service bell being slapped by a cartoon hand, with a strawberry, a banana slice
and a lime wedge bouncing up from the impact and yellow impact lines.
Do not use pink (#FF6F91) as a main color; it is the tile color behind the icon.
```

### drawquiz.png — 그림 퀴즈 (칸 색 #00B8A9 청록)
```
A chunky yellow crayon scribbling a simple doodle of a cat face on a white sheet of paper,
with a big pink speech bubble containing a question-mark shape popping out from the corner.
Do not use teal green (#00B8A9) as a main color; it is the tile color behind the icon.
```

### planetmerge.png — 행성 합치기 (칸 색 #5B4FC4 보라)
```
Two small cute planets (one cyan with a ring, one pink with craters) bumping into each other and
merging into a bigger glowing orange sun-like planet, with star sparkles at the collision.
Do not use deep violet (#5B4FC4) as a main color; it is the tile color behind the icon.
```

### bomb10.png — 폭탄 10 (칸 색 #FF7A3D 주황)
```
A round glossy cartoon bomb, dark plum with a lit sparkling fuse, sitting on a small grid of
cream tiles that are lighting up in a rectangle selection with a cyan outline.
Do not use orange (#FF7A3D) as a main color; it is the tile color behind the icon.
```

### rhythm.png — 리듬 건반 (칸 색 #E0559F 자홍)
```
A short slanted row of chunky piano keys (white and black) with three glowing cyan and yellow
note blocks falling onto them, one key pressed down with a burst of sparkles.
Do not use magenta (#E0559F) as a main color; it is the tile color behind the icon.
```
