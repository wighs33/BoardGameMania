# pixelfx 고지

- 무엇: 코드로 그리는 도트 이펙트 모음. 히어로 체스의 공격 · 능력 · 이동 효과로 쓴다.
- 출처: https://github.com/patch-gg/pixelfx (0.3.0). 효과를 스프라이트 시트로 뽑아 이 폴더에 넣었다
  (효과마다 `<이름>.png` 색 층, `<이름>_glow.png` 빛 층, 정보는 `../hero_pixelfx_data.gd`).
- 쓰는 효과: melee/thrust, melee/sword-slash, melee/scythe-reap, melee/spin-slash, impacts/crit-hit, impacts/hit-spark,
  holy/holy-pillar, holy/smite, impacts/ground-slam, impacts/heavy-landing, spawn/poof, lightning/zap-hit, status/stunned,
  holy/blessing, arcane/mana-burst, nature/earth-spike, explosions/dirt-explosion, explosions/small-explosion,
  holy/divine-shield, impacts/shield-block, holy/sunburst, shadow/hex-sigil, fire/fireball (보라 팔레트로 한 번 더)
- 라이선스: MIT. 아래 고지를 함께 싣는다.
- pixelfx 안의 일부(`src/core/sim.js`, 파일 첫머리에 적힌 효과)는 Sprite Fusion의 효과(Hugo Duprez, MIT)를,
  `src/core/act.js`는 Hollow Crown(rehan-remade, MIT)을 고쳐 쓴 것이다.

```
MIT License

Copyright (c) 2026 Patch
Copyright (c) 2026 Hugo Duprez

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
