// pixelfx(https://github.com/patch-gg/pixelfx, MIT) 효과를 히어로 체스(Godot)가 쓰는 스프라이트 시트로 뽑는다.
// 효과마다 두 장: <name>.png = 색 층, <name>_glow.png = 빛 층(빛 세기를 알파로 바꾼 색). 프레임 격자, 모든 프레임에서 그려진 곳만 남기고 잘라 냄.
// 판의 차례가 늘어지지 않게 앞부분(end 초까지)만, step 장마다 한 장씩 뽑는다. 정보는 hero_pixelfx_data.gd 의 DATA 상수로 씀.
// 사용: node games/herochess/pixelfx/export_godot.mjs <pixelfx 저장소 폴더> <Godot 프로젝트 루트>
// 뽑은 뒤 Godot 에서 다시 불러오고(import), 새 png 의 .import 는 compress/mode=2 (VRAM 압축)로 바꿔 그래픽 메모리를 줄인다.
import { mkdirSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const [pixelfxDir, projectDir] = process.argv.slice(2);
const lib = (file) => import(pathToFileURL(join(resolve(pixelfxDir), file)).href);
const { loadEffect, renderFrames } = await lib("tools/lib/fxlib.mjs");
const { encodePNG } = await lib("tools/lib/png.mjs");

// name: 게임에서 부르는 이름, id: pixelfx 효과, end: 뽑을 길이(초), step: 몇 장마다 한 장, options: 팔레트 등
const LIST = [
  { name: "thrust", id: "melee/thrust", end: 0.6, step: 1 },
  { name: "slash", id: "melee/sword-slash", end: 0.6, step: 1 },
  { name: "reap", id: "melee/scythe-reap", end: 1.3, step: 2 },
  { name: "spin", id: "melee/spin-slash", end: 0.7, step: 2 },
  { name: "crit", id: "impacts/crit-hit", end: 0.6, step: 2 },
  { name: "hitspark", id: "impacts/hit-spark", end: 0.5, step: 1 },
  { name: "pillar", id: "holy/holy-pillar", end: 1.8, step: 4 },
  { name: "smite", id: "holy/smite", end: 1.5, step: 3 },
  { name: "slam", id: "impacts/ground-slam", end: 1.4, step: 3 },
  { name: "landing", id: "impacts/heavy-landing", end: 0.9, step: 2 },
  { name: "poof", id: "spawn/poof", end: 1.2, step: 2 },
  { name: "zap", id: "lightning/zap-hit", end: 0.8, step: 2 },
  { name: "stunned", id: "status/stunned", end: 1.0, step: 2 },
  { name: "blessing", id: "holy/blessing", end: 1.2, step: 2 },
  { name: "manaburst", id: "arcane/mana-burst", end: 1.0, step: 3 },
  { name: "earthspike", id: "nature/earth-spike", end: 1.0, step: 3 },
  { name: "dirt", id: "explosions/dirt-explosion", end: 1.0, step: 4 },
  { name: "explosion", id: "explosions/small-explosion", end: 1.2, step: 4 },
  { name: "shield", id: "holy/divine-shield", end: 1.0, step: 2 },
  { name: "block", id: "impacts/shield-block", end: 0.8, step: 1 },
  { name: "sunburst", id: "holy/sunburst", end: 1.0, step: 2 },
  { name: "hex", id: "shadow/hex-sigil", end: 1.8, step: 3 },
  { name: "fireball", id: "fire/fireball", end: 1.2, step: 2 },
  { name: "darkball", id: "fire/fireball", end: 1.2, step: 2,
    options: { palette: ["#12051f", "#2b0f4a", "#5a2d82", "#8a4fc0", "#c9a6ff", "#f4ecff"] } },
];

const outDir = join(resolve(projectDir), "games/herochess/pixelfx");
mkdirSync(outDir, { recursive: true });
const data = {};

for (const e of LIST) {
  const fx = await loadEffect(e.id);
  const r = renderFrames(fx, { bg: "none", actor: false, options: e.options ?? {} });
  const pick = [];
  for (let i = 0; i < r.n; i += e.step) if (i / r.fps <= e.end + 1e-6) pick.push(r.frames[i]);
  // 모든 고른 프레임에서 그려진 곳 (색 또는 빛)
  let x0 = r.w, y0 = r.h, x1 = -1, y1 = -1;
  for (const f of pick) for (let y = 0; y < r.h; y++) for (let x = 0; x < r.w; x++) {
    const i = y * r.w + x;
    if ((f.raw[i] >>> 24) > 0 || (f.light[i] & 0xffffff)) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  }
  x0 = Math.max(0, x0 - 1); y0 = Math.max(0, y0 - 1); x1 = Math.min(r.w - 1, x1 + 1); y1 = Math.min(r.h - 1, y1 + 1);
  const w = x1 - x0 + 1, h = y1 - y0 + 1, n = pick.length;
  const cols = Math.min(n, Math.max(1, Math.ceil(Math.sqrt((n * h) / w))));
  const rows = Math.ceil(n / cols);
  const color = new Uint8ClampedArray(cols * w * rows * h * 4);
  const glow = new Uint8ClampedArray(color.length);
  pick.forEach((f, k) => {
    const left = (k % cols) * w, top = Math.floor(k / cols) * h;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const from = (y + y0) * r.w + x + x0;
      const to = ((top + y) * cols * w + left + x) * 4;
      const c = f.raw[from]; // 32비트 ABGR
      color[to] = c & 255; color[to + 1] = (c >>> 8) & 255; color[to + 2] = (c >>> 16) & 255; color[to + 3] = c >>> 24;
      const l = f.light[from];
      const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
      const a = Math.max(lr, lg, lb);
      if (a > 0) {
        glow[to] = Math.min(255, (lr * 255) / a); glow[to + 1] = Math.min(255, (lg * 255) / a); glow[to + 2] = Math.min(255, (lb * 255) / a);
        glow[to + 3] = a;
      }
    }
  });
  writeFileSync(join(outDir, `${e.name}.png`), encodePNG(cols * w, rows * h, color));
  writeFileSync(join(outDir, `${e.name}_glow.png`), encodePNG(cols * w, rows * h, glow));
  data[e.name] = { w, h, n, cols, fps: r.fps / e.step, pivot: [fx.meta.origin[0] - x0, fx.meta.origin[1] - y0], loop: !!fx.meta.loop, id: e.id };
  console.log(`${e.name}: ${e.id} ${w}x${h} x${n} sheet ${cols * w}x${rows * h}`);
}

// GDScript 상수 (내보낸 게임에서도 읽히게 json 대신 스크립트로)
const gd = ["class_name HeroPixelFxData", "extends RefCounted",
  "## pixelfx(MIT) 스프라이트 시트 정보. pixelfx/export_godot.mjs 가 만든 파일 (손으로 고치지 않음)",
  "## 이름: {w, h: 프레임 크기, n: 장 수, cols: 한 줄 장 수, fps, pivot: 효과 원점(발밑) 픽셀, loop}", "",
  "const DATA := {"];
for (const [k, v] of Object.entries(data)) {
  gd.push(`\t"${k}": {"w": ${v.w}, "h": ${v.h}, "n": ${v.n}, "cols": ${v.cols}, "fps": ${v.fps}, "pivot": Vector2(${v.pivot[0]}, ${v.pivot[1]}), "loop": ${v.loop}},   # ${v.id}`);
}
gd.push("}", "");
writeFileSync(join(resolve(projectDir), "games/herochess/hero_pixelfx_data.gd"), gd.join("\n"));
console.log("done", Object.keys(data).length);
