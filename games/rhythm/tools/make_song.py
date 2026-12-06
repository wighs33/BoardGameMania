"""리듬 건반 - 곡 만들기 (노트 차트 + 피아노 음원)

../source/ 의 MIDI 음표로 곡마다
  1) 선율(노트 차트의 바탕)을 뽑아 ../songs/<곡>.gd 로 쓰고
  2) 피아노 한 대로 친 연주를 실제 피아노 샘플(사운드폰트)로 만들어 ../songs/<곡>.wav 로 씀
     (녹음된 연주는 쓰지 않음. 노트와 소리가 같은 음표에서 나와서 박자가 정확히 맞음)

곡 (SONGS):
  bee       「왕벌의 비행」 림스키코르사코프 - IMSLP #872813 관현악 MIDI (Charles A Johnson, CC BY 4.0) → 피아노 한 대 편곡
  mountain  「산왕의 궁전에서」 그리그 - Mutopia Project 피아노 악보 MIDI (공유 저작물) → 적힌 그대로
  turkish   「터키 행진곡」 모차르트 - Mutopia Project 피아노 악보 MIDI (공유 저작물) → 적힌 그대로
            (MIDI 에 빠르기가 없어(LilyPond 기본 60) bpm 으로 4분음표 = 120 을 줌. 셈여림 · 페달도 없어서 고른 세기로)
곡 설정 bar_start: 첫 마디(못갖춘마디) 뒤 첫 온마디가 시작하는 16분음표 칸. 레인을 마디마다 정할 때 씀

쓰는 법 (프로젝트 폴더에서, numpy 필요):
  python -P games/rhythm/tools/make_song.py <SalamanderGrandPiano-V3+20200602.sf2 경로> [곡 ...]   (곡을 안 적으면 모두)
  python -P games/rhythm/tools/make_song.py --synth bee      (사운드폰트 없이 예전 신스 관현악. 관현악 MIDI 곡만)
사운드폰트: Salamander Grand Piano V3+20200602 SF2 (Alexander Holm, CC BY 3.0) - FreePats 에서 받음
  https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html  (SalamanderGrandPiano-SF2-V3+20200602.tar.xz, 296MiB)
  풀면 1.2GB 라 저장소에는 넣지 않음.

노트 차트 파일에는 선율 음마다 [16분음표 칸, 음 높이, 시각(1/1000초)] 을 씀 (빠르기가 바뀌는 곡도 시각이 맞게).

선율 뽑기
  orchestra (왕벌의 비행): 16분음표 한 칸씩, 한 박(4칸)마다 악기 줄 가운데 16분음표가 3칸 이상 차 있고 음이 가장 많이
    바뀌는 줄 (같은 음을 되풀이하는 현악기 트레몰로보다 반음씩 오르내리는 벌 소리가 뽑히게). 같으면 칸이 많은 쪽,
    그래도 같으면 PRIORITY 순서. 한 줄에 두 음이 겹치면(플루트 1·2 옥타브) 높은 음. 16분음표 줄이 없는 박은
    그 칸에서 시작하는 가장 높은 음(끝의 화음 등).
  top (산왕의 궁전에서 · 터키 행진곡): 오른손 트랙에서 16분음표 칸마다 그 칸에 시작하는 가장 높은 음.
    GRACE 칸보다 짧은 꾸밈음은 노트로 안 씀 (소리에는 남음).

피아노 연주
  reduce (왕벌의 비행): 선율은 노트 시각 그대로 또렷하게. 반주 = 나머지 악기 음에서
    - 선율과 같은 음, 선율을 옥타브로 겹친 빠른 음은 뺌 (치는 음이 묻히지 않게)
    - 같은 음을 16분음표로 되풀이하는 트레몰로는 한 음으로 묶고 박마다 다시 침
    - 여러 악기가 같은 때 같은 음이면 하나로, 한 때에 ACC_MAX 음까지 (가장 낮은 음 + 위에서부터)
    - 원래 세기(셈여림)를 따라 선율보다 여리게. 반주 전체 크기는 선율의 ACC_LEVEL 배로 맞춤
  as_written (산왕의 궁전에서 · 터키 행진곡): 두 손 음표를 적힌 그대로 침.
    - 세기: 이 MIDI 는 셈여림이 오른손에만 들어 있어서, 마디마다 오른손 세기를 두 손에 똑같이 씀.
      곡에서 가장 센 곳에 처음 닿은 뒤로는 끝까지 그 세기 (그 뒤 마디 몇 개가 표시 없이 여린 기본값으로 떨어져 있음).
      MIDI 세기 범위(dyn 앞 둘)를 피아노 세기 범위(dyn 뒤 둘)로 넓혀 씀. 선율 음은 MEL_PLUS 만큼 세게
    - 페달 (pedal_track 이 있는 곡): 그 트랙의 서스테인 페달(CC64)을 두 손에 모두. 페달을 밟은 채 뗀 음은 페달을 뗄 때까지 울리고,
      같은 음을 다시 치면 거기서 끊음
"""
import bisect
import math
import os
import struct
import sys
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(HERE)
SRC = os.path.join(GAME, "source")
OUT = os.path.join(GAME, "songs")

SONGS = {
    "bee": dict(
        midi="PMLP3170-Bumble_bee.mid", title="왕벌의 비행", composer="림스키코르사코프",
        melody="orchestra", arrange="reduce",
        origin="니콜라이 림스키코르사코프 (1844-1908), 오페라 「살탄 황제 이야기」 3막 간주곡 (1899-1900)",
        source='IMSLP #872813 "PMLP3170-Bumble_bee.mid", Charles A Johnson (2023), CC BY 4.0',
        credit="음표: Charles A Johnson (IMSLP, CC BY 4.0)",
        how="관현악 MIDI 를 피아노 한 대 편곡(선율 + 줄인 반주)으로 바꿔"),
    "mountain": dict(
        midi="Dans_l_antre_du_roi_de_la_montagne.mid", title="산왕의 궁전에서", composer="그리그",
        melody="top", mel_track=1, pedal_track=2, arrange="as_written", dyn=(62, 101, 46, 108),
        origin="에드바르 그리그 (1843-1907), 「페르 귄트」 모음곡 1번 작품 46 의 4곡",
        source="Mutopia Project 피아노 악보 (The University Society, 1918 판) 의 MIDI, 공유 저작물",
        credit="음표: Mutopia Project 피아노 악보 (공유 저작물)",
        how="피아노 악보 MIDI 를 적힌 그대로 (셈여림 · 페달은 두 손에 맞춰)"),
    "turkish": dict(
        midi="KV331_3_RondoAllaTurca.mid", title="터키 행진곡", composer="모차르트",
        melody="top", mel_track=1, pedal_track=None, arrange="as_written", dyn=(62, 101, 46, 108),
        bpm=120, bar_start=4,
        origin="볼프강 아마데우스 모차르트 (1756-1791), 피아노 소나타 11번 K. 331 의 3악장 「Rondo alla Turca」 (1783년 무렵)",
        source="Mutopia Project 피아노 악보 (IMSLP 악보를 Rune Zedeler · Chris Sawer 가 LilyPond 로 옮김) 의 MIDI, 공유 저작물",
        credit="음표: Mutopia Project 피아노 악보 (공유 저작물)",
        how="피아노 악보 MIDI 를 적힌 그대로 (빠르기는 4분음표 = 120 으로 정함)"),
}

SR = 24000                  # 소리 표본 수 (초당). 폰 스피커에는 충분하고 파일이 작음
MELODY_BOOST = 1.45         # 선율로 뽑힌 음은 조금 더 크게 (치는 음이 잘 들리게)
SEED = 7

# 트랙 번호 (MIDI 안 순서): 1 Fl, 2 Ob, 3 EH, 4 Cl, 5 Bn, 6 Hn, 7 Tp, 8 V1, 9 V2, 10 Va, 11 Vc, 12 Cb
PRIORITY = [8, 1, 4, 2, 3, 9, 10, 5, 11, 12, 6, 7]
TRIM = {1: 1.0, 2: 0.75, 3: 0.7, 4: 0.85, 5: 0.75, 6: 0.55, 7: 0.45, 8: 0.85, 9: 0.65, 10: 0.6, 11: 0.75, 12: 0.8}


# ══════════════════════════════════════════════════════
#  MIDI 읽기
# ══════════════════════════════════════════════════════
def _varlen(b, i):
    v = 0
    while True:
        c = b[i]
        i += 1
        v = (v << 7) | (c & 0x7F)
        if c < 0x80:
            return v, i


def read_midi(path):
    data = open(path, "rb").read()
    assert data[:4] == b"MThd", "MIDI 파일이 아님"
    hlen = struct.unpack(">I", data[4:8])[0]
    _fmt, ntrk, div = struct.unpack(">HHH", data[8:14])
    pos = 8 + hlen
    tracks, tempos, timesigs = [], [], []
    for _ in range(ntrk):
        assert data[pos:pos + 4] == b"MTrk"
        tlen = struct.unpack(">I", data[pos + 4:pos + 8])[0]
        b = data[pos + 8:pos + 8 + tlen]
        pos += 8 + tlen
        i = tick = status = 0
        name = ""
        notes, opened, progs, ccs = [], {}, [], []
        while i < len(b):
            dt, i = _varlen(b, i)
            tick += dt
            if b[i] >= 0x80:
                status = b[i]
                i += 1
            if status == 0xFF:
                typ = b[i]
                i += 1
                ln, i = _varlen(b, i)
                payload = b[i:i + ln]
                i += ln
                if typ == 0x03:
                    name = payload.decode("latin-1")
                elif typ == 0x51:
                    tempos.append((tick, int.from_bytes(payload, "big")))
                elif typ == 0x58:
                    timesigs.append((tick, payload[0], 2 ** payload[1]))
                elif typ == 0x2F:
                    break
                continue
            if status in (0xF0, 0xF7):
                ln, i = _varlen(b, i)
                i += ln
                continue
            hi, ch = status & 0xF0, status & 0x0F
            if hi in (0xC0, 0xD0):
                if hi == 0xC0:
                    progs.append((tick, b[i]))
                i += 1
                continue
            d1, d2 = b[i], b[i + 1]
            i += 2
            if hi == 0x90 and d2 > 0:
                if d1 in opened:
                    on, vel = opened.pop(d1)
                    notes.append([on, tick, d1, vel])
                opened[d1] = (tick, d2)
            elif hi == 0x80 or hi == 0x90:
                if d1 in opened:
                    on, vel = opened.pop(d1)
                    notes.append([on, tick, d1, vel])
            elif hi == 0xB0:
                ccs.append((tick, d1, d2))
        notes.sort()
        tracks.append({"name": name, "notes": notes, "progs": progs, "ccs": ccs})
    return div, tracks, sorted(tempos), timesigs


def last_before(events, tick, default):
    v = default
    for e in events:
        if e[0] <= tick:
            v = e[-1]
        else:
            break
    return v


class TempoMap:
    def __init__(self, tempos, div):
        self.div = div
        self.pts = [(0, 0.0, 500000)]
        for tk, us in tempos:
            t0, s0, u0 = self.pts[-1]
            s = s0 + (tk - t0) * u0 / 1e6 / div
            if tk == t0:
                self.pts[-1] = (tk, s0, us)
            else:
                self.pts.append((tk, s, us))

    def sec(self, tick):
        p = self.pts[0]
        for q in self.pts:
            if q[0] <= tick:
                p = q
        return p[1] + (tick - p[0]) * p[2] / 1e6 / self.div


# ══════════════════════════════════════════════════════
#  선율 뽑기
# ══════════════════════════════════════════════════════
def extract_melody(div, tracks):
    slot = div // 4                     # 16분음표 한 칸 (틱)
    tol = slot // 6
    short = slot * 1.25
    last = max(n[1] for t in tracks for n in t["notes"])
    nslots = last // slot + 1
    starts = {}                         # (트랙, 칸) -> [(음, 짧은 음인지, 음 정보)]
    for ti, t in enumerate(tracks):
        for n in t["notes"]:
            s = (n[0] + tol) // slot
            if abs(n[0] - s * slot) <= tol:
                starts.setdefault((ti, s), []).append((n[2], n[1] - n[0] <= short, n))
    melody = {}                          # 칸 -> 음
    chosen = set()                       # 선율로 쓰인 음 (트랙, 시작 틱, 음) - 소리를 조금 키움
    fallback_beats = []
    for beat in range(nslots // 4 + 1):
        slots = range(beat * 4, beat * 4 + 4)
        best = None
        for rank, ti in enumerate(PRIORITY):
            line = []
            for s in slots:
                c = [x for x in starts.get((ti, s), []) if x[1]]
                line.append(max(c, key=lambda x: x[0]) if c else None)
            filled = sum(1 for x in line if x)
            if filled < 3:
                continue
            moves = sum(1 for a, b in zip(line, line[1:]) if a and b and a[0] != b[0])
            key = (moves, filled, -rank)
            if best is None or key > best[0]:
                best = (key, ti, line)
        if best:
            ti = best[1]
            for s, x in zip(slots, best[2]):
                if x:
                    melody[s] = x[0]
                    chosen.add((ti, x[2][0], x[0]))
            continue
        any_here = False
        for s in slots:
            c = [(x[0], ti) for (ti, ss), xs in starts.items() if ss == s for x in xs]
            if c:
                p, ti = max(c)
                melody[s] = p
                chosen.add((ti, s * slot, p))
                any_here = True
        if any_here:
            fallback_beats.append(beat)
    return melody, chosen, fallback_beats


GRACE = 0.4                 # 이보다 짧은(16분음표 칸 비율) 음은 꾸밈음: 노트로 안 씀


def top_melody(div, tracks, ti):
    """트랙 ti 에서 16분음표 칸마다 그 칸에 시작하는 가장 높은 음. 꾸밈음은 뺌.
    꾸밈음 바로 뒤라 칸보다 조금 늦게 울리는 음(이 MIDI 끝쪽 화음 몇 개)은 앞 칸의 음으로 치고, 노트 시각은 실제로 울리는 시각.
    돌려주는 값: ({칸: 음}, 선율로 쓰인 음 {(트랙, 시작 틱, 음)}, {칸: 노트 시각(틱)})"""
    slot = div // 4
    snap = slot // 6                    # 이만큼 안이면 칸 시각에 맞춰 침 (written_notes 와 같음)
    notes = tracks[ti]["notes"]
    grace_ends = [off for on, off, _p, _v in notes if off - on < slot * GRACE]

    def slot_of(on, off):
        if off - on < slot * GRACE:
            return None
        s = (on + snap) // slot
        if abs(on - s * slot) <= snap:
            return s
        if any(on - 4 <= e <= on for e in grace_ends):
            return on // slot
        return None

    melody, at = {}, {}
    off_grid = 0
    for on, off, p, _v in notes:
        s = slot_of(on, off)
        if s is None:
            off_grid += off - on >= slot * GRACE
            continue
        if p > melody.get(s, -1):
            melody[s] = p
            at[s] = s * slot if abs(on - s * slot) <= snap else on
    chosen = set((ti, on, p) for on, off, p, _v in notes if slot_of(on, off) is not None and melody[slot_of(on, off)] == p)
    late = sum(1 for s in at if at[s] != s * slot)
    print("선율(트랙 %d 위 성부) %d음 (꾸밈음 뒤라 조금 늦게 울리는 음 %d), 뺀 꾸밈음 %d, 칸에서 벗어나 뺀 음 %d" % (
        ti, len(melody), late, len(grace_ends), off_grid))
    return melody, chosen, at


# ══════════════════════════════════════════════════════
#  신스
# ══════════════════════════════════════════════════════
def formant(f, centre, width, gain):
    return 1.0 + gain * np.exp(-((f - centre) / width) ** 2)


# kind: 소리 모양. spec(k, f) = k번째 배음 세기, a/d/s/r = 엔벌로프 (초 / 비율), vib = 비브라토 깊이,
# voices = 겹쳐 내는 소리 수 (현악 합주처럼 조금씩 어긋난 음), pluck = 튕기는 소리의 줄어드는 시간
INSTRUMENTS = {
    "flute": dict(spec=lambda k, f: np.where(k == 1, 1.0, 0.42 * 0.5 ** (k - 2)) / (1 + (f / 3200) ** 2),
                  a=0.014, d=0.08, s=0.85, r=0.06, vib=0.0035, voices=1, noise=0.04),
    "oboe": dict(spec=lambda k, f: k ** -0.6 * formant(f, 1300, 600, 2.0) / (1 + (f / 4500) ** 2),
                 a=0.012, d=0.06, s=0.8, r=0.05, vib=0.003, voices=1),
    "ehorn": dict(spec=lambda k, f: k ** -0.7 * formant(f, 950, 450, 2.0) / (1 + (f / 3500) ** 2),
                  a=0.014, d=0.06, s=0.8, r=0.06, vib=0.003, voices=1),
    "clarinet": dict(spec=lambda k, f: np.where(k % 2 == 1, 1.0 / k, 0.12 / k) / (1 + (f / 3000) ** 2),
                     a=0.012, d=0.05, s=0.85, r=0.05, vib=0.0, voices=1),
    "bassoon": dict(spec=lambda k, f: k ** -0.8 * formant(f, 480, 250, 1.5) / (1 + (f / 2200) ** 2),
                    a=0.014, d=0.06, s=0.8, r=0.06, vib=0.0, voices=1),
    "horn": dict(spec=lambda k, f: k ** -1.5 / (1 + (f / 1500) ** 2),
                 a=0.035, d=0.1, s=0.85, r=0.12, vib=0.0, voices=2),
    "muted": dict(spec=lambda k, f: k ** -0.7 * formant(f, 1800, 700, 2.5) / (1 + (f / 4000) ** 2),
                  a=0.012, d=0.08, s=0.7, r=0.06, vib=0.0, voices=1),
    "trumpet": dict(spec=lambda k, f: k ** -0.75 / (1 + (f / 4200) ** 2),
                    a=0.012, d=0.08, s=0.8, r=0.06, vib=0.0, voices=1),
    "strings": dict(spec=lambda k, f: (1.0 / k) / (1 + (f / 3600) ** 2) * formant(f, 2600, 700, 0.6),
                    a=0.014, d=0.08, s=0.85, r=0.08, vib=0.004, voices=3),
    "lowstrings": dict(spec=lambda k, f: (1.0 / k) / (1 + (f / 1800) ** 2),
                       a=0.02, d=0.08, s=0.85, r=0.09, vib=0.003, voices=3),
    "pizz": dict(spec=lambda k, f: k ** -1.3 / (1 + (f / 2500) ** 2),
                 a=0.003, d=0.0, s=0.0, r=0.05, vib=0.0, voices=1, pluck=0.22),
}
PROGRAM = {73: "flute", 68: "oboe", 69: "ehorn", 71: "clarinet", 70: "bassoon", 60: "horn", 59: "muted",
           56: "trumpet", 48: "strings", 45: "pizz"}


def instrument(track, prog):
    kind = PROGRAM.get(prog, "strings")
    if kind == "strings" and track in (11, 12):
        kind = "lowstrings"
    return INSTRUMENTS[kind]


def render_note(inst, pitch, dur, rng):
    f0 = 440.0 * 2 ** ((pitch - 69) / 12.0)
    pluck = inst.get("pluck")
    rel = inst["r"]
    total = dur + rel * 5 if not pluck else min(dur + rel * 5, 1.6)
    n = int(total * SR)
    t = np.arange(n) / SR
    long_note = dur > 0.35
    a = inst["a"] * (3.0 if long_note else 1.0)
    # 엔벌로프
    if pluck:
        tau = pluck * (1.0 + max(0.0, (60 - pitch) / 24.0))
        env = (1 - np.exp(-t / a)) * np.exp(-t / tau)
        env *= np.where(t < dur, 1.0, np.exp(-(t - dur) / (rel * 2)))
    else:
        env = np.minimum(t / a, 1.0)
        dec = inst["s"] + (1 - inst["s"]) * np.exp(-np.maximum(t - a, 0) / max(inst["d"], 1e-3))
        env = env * dec
        held = env[min(int(dur * SR), n - 1)]
        env = np.where(t < dur, env, held * np.exp(-(t - dur) / rel))
    fade = min(n, int(0.004 * SR))
    env[-fade:] *= np.linspace(1, 0, fade)
    # 비브라토 (긴 음만, 조금 늦게 들어옴)
    vib = inst["vib"] if long_note else 0.0
    out = np.zeros(n)
    voices = inst["voices"]
    detunes = [0.0] if voices == 1 else list(np.linspace(-7, 7, voices))
    for cents in detunes:
        f = f0 * 2 ** (cents / 1200.0)
        if vib > 0:
            depth = vib * np.clip((t - 0.15) / 0.3, 0, 1)
            inst_f = f * (1 + depth * np.sin(2 * math.pi * (5.2 + rng.random() * 0.8) * t + rng.random() * 6.28))
            phase = 2 * math.pi * np.cumsum(inst_f) / SR
        else:
            phase = 2 * math.pi * f * t
        kmax = int(min(SR * 0.45, 9000) // f)
        if kmax < 1:
            continue
        ks = np.arange(1, kmax + 1)
        amps = inst["spec"](ks, ks * f)
        amps = amps / np.sqrt(np.sum(amps ** 2))
        for k, amp in zip(ks, amps):
            if amp < 0.004:
                continue
            out += amp * np.sin(k * phase + rng.random() * 6.28)
    out /= max(1, len(detunes)) ** 0.5
    if inst.get("noise"):
        noise = rng.standard_normal(n)
        kern = np.hanning(9)
        noise = np.convolve(noise, kern / kern.sum(), mode="same")
        out += inst["noise"] * noise * np.minimum(t / 0.02, 1.0)
    return out * env


def reverb_ir(rng):
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    ir = rng.standard_normal(n) * np.exp(-t / 0.32)
    spec = np.fft.rfft(ir)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    spec /= 1 + (freqs / 4500) ** 2
    ir = np.fft.irfft(spec, n)
    pre = int(0.018 * SR)
    ir = np.concatenate([np.zeros(pre), ir])
    return ir / np.sqrt(np.sum(ir ** 2))


def fft_convolve(x, h):
    size = 1 << int(math.ceil(math.log2(len(x) + len(h))))
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(h, size), size)
    return y[:len(x) + len(h) - 1]


# ══════════════════════════════════════════════════════
#  피아노 (사운드폰트)
# ══════════════════════════════════════════════════════
PIANO_SR = 48000            # 살라만더 샘플 빠르기. 이 빠르기로 치고 섞은 뒤 마지막에 SR 로 줄임
ONSET = 0.013               # 샘플 머리의 조용한 틈 (재 보니 10~17ms) - 이만큼 일찍 쳐서 소리가 노트 시각에 맞게
VEL_TRACK = 0.75            # 세기 → 크기 (원래 살라만더 SFZ 의 amp_veltrack 75%)
ACC_MAX = 5                 # 한 때에 치는 반주 음 수 상한
ACC_LEVEL = 0.6             # 반주 전체 크기 = 선율 크기 x 이 값
BASS_TRACKS = (11, 12)      # 첼로 · 콘트라베이스: 반주 안에서 조금 세게 (왼손 베이스)
ALIGN_MAX = 24              # 좌우 마이크 시간차 맞추기 최대 (48kHz 표본, 0.5ms)


def mel_vel(v):
    """원래 세기(29~121) → 선율 피아노 세기 (여린 곳도 치는 음은 들리게 58 아래로는 안 내림)"""
    return int(round(min(110, max(58, 58 + 0.55 * (v - 30)))))


def acc_vel(v, bass):
    return int(round(min(84, max(30, 32 + 0.45 * (v - 30) + (6 if bass else 0)))))


def merge_repeats(notes, slot, short):
    """같은 음을 16분음표(이하) 간격으로 되풀이하는 짧은 음들 → 한 음으로 묶고 박(4칸)마다 다시 치기"""
    by_pitch = {}
    for n in notes:
        by_pitch.setdefault(n[2], []).append(n)
    out = []
    for p, ns in by_pitch.items():
        run = []
        for n in ns + [None]:
            if n is not None and n[1] - n[0] <= short and run and n[0] - run[-1][0] <= slot * 1.01:
                run.append(n)
                continue
            if len(run) >= 3:
                a, b = run[0][0], run[-1][1]
                beat = slot * 4
                cuts = [a] + [k * beat for k in range(a // beat + 1, (b - 1) // beat + 1)] + [b]
                for x, y in zip(cuts, cuts[1:]):
                    v = max(m[3] for m in run if x <= m[0] < y) if any(x <= m[0] < y for m in run) else run[0][3]
                    out.append([x, y, p, v])
            else:
                out.extend(run)
            run = [n] if n is not None and n[1] - n[0] <= short else []
            if n is not None and n[1] - n[0] > short:
                out.append(n)
    return sorted(out)


def piano_notes(div, tracks, tm, melody, chosen):
    """[(시작 초, 길이 초, 음, 세기, 선율인지)]"""
    slot = div // 4
    tol = slot // 6
    short = slot * 1.25
    out = []
    # 선율: 노트 칸 시각 그대로, 뽑힌 음의 길이와 원래 세기
    src = {}
    for ti, t in enumerate(tracks):
        for on, off, p, v in t["notes"]:
            s = (on + tol) // slot
            if melody.get(s) == p and ((ti, on, p) in chosen or (ti, s * slot, p) in chosen):
                src[s] = (off - on, v)
    for s, p in sorted(melody.items()):
        dur_t, v = src.get(s, (slot, 80))
        out.append((tm.sec(s * slot), max(0.06, tm.sec(s * slot + dur_t) - tm.sec(s * slot)), p, mel_vel(v), True))
    # 반주
    acc = {}
    dropped = merged = 0
    for ti, t in enumerate(tracks):
        if not t["notes"]:
            continue
        notes = merge_repeats(t["notes"], slot, short)
        merged += len(t["notes"]) - len(notes)
        for on, off, p, v in notes:
            if (ti, on, p) in chosen:
                continue
            s = (on + tol) // slot
            grid = abs(on - s * slot) <= tol
            mp = melody.get(s) if grid else None
            if mp is not None and (p == mp or ((p - mp) % 12 == 0 and off - on <= short)):
                dropped += 1
                continue
            start = tm.sec(s * slot) if grid else tm.sec(on)
            k = (round(start, 4), p)
            dur = max(0.06, tm.sec(off) - tm.sec(on))
            vel = acc_vel(v, ti in BASS_TRACKS)
            old = acc.get(k)
            acc[k] = (start, max(dur, old[1]) if old else dur, p, max(vel, old[3]) if old else vel, False)
    by_time = {}
    for n in acc.values():
        by_time.setdefault(n[0], []).append(n)
    capped = 0
    for start, ns in sorted(by_time.items()):
        ns.sort(key=lambda n: n[2])
        if len(ns) > ACC_MAX:
            keep = [ns[0]]
            pcs = set()
            rest = []
            for n in reversed(ns[1:]):
                if n[2] % 12 not in pcs and len(keep) < ACC_MAX:
                    keep.append(n)
                    pcs.add(n[2] % 12)
                else:
                    rest.append(n)
            capped += len(ns) - len(keep)
            ns = keep
        out.extend(ns)
    print("피아노: 선율 %d음, 반주 %d음 (선율 겹침 뺌 %d, 트레몰로 묶음 %d, 한 때 %d음 넘어 뺌 %d)" % (
        len(melody), len(out) - len(melody), dropped, merged, ACC_MAX, capped))
    return out


MEL_PLUS = 6                # as_written: 선율 음은 이만큼 세게


def written_notes(div, tracks, tm, melody, chosen, song, bar_ticks):
    """피아노 악보 MIDI 를 적힌 그대로: [(시작 초, 길이 초, 음, 세기, 선율인지)] (위 머리말의 as_written)"""
    slot = div // 4
    tol = slot // 6
    in_lo, in_hi, out_lo, out_hi = song["dyn"]
    allnotes = sorted((on, off, p, v, ti) for ti, t in enumerate(tracks) for on, off, p, v in t["notes"])
    last = max(n[1] for n in allnotes)

    # 셈여림: 마디마다 오른손 세기 → 두 손. 가장 센 곳에 처음 닿은 뒤로는 끝까지 그 세기
    nbars = last // bar_ticks + 1
    bar_v = [None] * nbars
    for on, _off, _p, v in tracks[song["mel_track"]]["notes"]:
        b = on // bar_ticks
        bar_v[b] = max(bar_v[b] or 0, v)
    peak = max(v for v in bar_v if v is not None)
    level, cur, reached = [], next(v for v in bar_v if v is not None), False
    for v in bar_v:
        cur = peak if reached else (v if v is not None else cur)
        reached = reached or cur >= peak
        level.append(cur)

    def vel_of(on, is_mel):
        v = level[on // bar_ticks]
        x = out_lo + (v - in_lo) * (out_hi - out_lo) / (in_hi - in_lo)
        return int(round(min(127, max(1, x + (MEL_PLUS if is_mel else 0)))))

    # 페달: (틱, 밟음) - 뗀 시각이 밟은 동안이면 페달을 뗄 때까지
    pt = song.get("pedal_track")
    ped = sorted((tk, v >= 64) for tk, c, v in tracks[pt]["ccs"] if c == 64) if pt is not None else []
    ped_ticks = [e[0] for e in ped]

    def sustained(off):
        i = bisect.bisect_right(ped_ticks, off) - 1
        if i < 0 or not ped[i][1]:
            return off
        for tk, down in ped[i + 1:]:
            if not down:
                return tk
        return last

    onsets = {}
    for on, _off, p, _v, _ti in allnotes:
        onsets.setdefault(p, []).append(on)
    out = []
    held = 0
    for on, off, p, v, ti in allnotes:
        end = sustained(off)
        later = onsets[p]
        j = bisect.bisect_right(later, on)
        if j < len(later):
            end = min(end, later[j])          # 같은 음을 다시 치면 거기서 끊음
        held += end > off
        s = (on + tol) // slot
        grid = abs(on - s * slot) <= tol
        is_mel = (ti, on, p) in chosen
        start = tm.sec(s * slot) if grid else tm.sec(on)
        out.append((start, max(0.06, tm.sec(end) - tm.sec(on)), p, vel_of(on, is_mel), is_mel))
    print("피아노: 음 %d개 (선율 %d), 페달로 길어진 음 %d, 마디 세기 %s" % (
        len(out), sum(1 for n in out if n[4]), held, " ".join(str(v) for v in level)))
    return out


def mono_aligned(l, r):
    """두 마이크(AB) 소리를 시간차를 맞춰 한 채널로 (그냥 더하면 높은 음에서 서로 깎임)"""
    n = min(len(l), 9600)
    a = l[:n].astype(np.float64)
    b = r[:n].astype(np.float64)
    best, lag = -2.0, 0
    for k in range(-ALIGN_MAX, ALIGN_MAX + 1):
        c = np.dot(a[k:], b[:n - k]) if k >= 0 else np.dot(a[:n + k], b[-k:])
        if c > best:
            best, lag = c, k
    if lag > 0:
        r = np.concatenate([np.zeros(lag, np.float32), r[:len(r) - lag]])
    elif lag < 0:
        r = np.concatenate([r[-lag:], np.zeros(-lag, np.float32)])
    return (l + r) * 0.5


def halve_rate(x, to_n):
    """PIANO_SR → SR: 주파수 영역에서 SR/2 아래만 남겨 줄임.
    뒤에 0.5초 빈 소리를 덧대서 거르기가 첫 음의 앞울림을 끝에 감아 붙이지 않게 함 (그러면 끝의 빈 꼬리가 안 잘림)"""
    pad = SR // 2
    x = np.concatenate([x, np.zeros(pad * (PIANO_SR // SR))])
    to_n_p = to_n + pad
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / PIANO_SR)
    nyq = SR * 0.5
    spec *= 0.5 * (1 - np.tanh((f - nyq * 0.92) / (nyq * 0.025)))
    keep = to_n_p // 2 + 1
    return (np.fft.irfft(spec[:keep], to_n_p) * (to_n_p / n))[:to_n]


def render_piano(sf, notes, total_sec, acc_level):
    """선율 · 반주를 따로 쳐서 합침. acc_level 이 있으면 반주 전체 크기를 선율 크기 x acc_level 로 맞춤"""
    to_n = int(total_sec * SR)
    n = to_n * (PIANO_SR // SR)
    buses = {True: np.zeros(n, np.float32), False: np.zeros(n, np.float32)}
    missing = 0
    for start, dur, p, vel, is_mel in notes:
        lr = sf.render(0, p, vel, dur, PIANO_SR, vel_track=VEL_TRACK)
        if lr is None:
            missing += 1
            continue
        sig = mono_aligned(*lr)
        a = int(round((start - ONSET) * PIANO_SR))
        if a < 0:
            sig = sig[-a:]
            a = 0
        b = min(n, a + len(sig))
        buses[is_mel][a:b] += sig[:b - a]
    assert missing == 0, "사운드폰트에 없는 음 %d개" % missing
    mel = halve_rate(buses[True].astype(np.float64), to_n)
    acc = halve_rate(buses[False].astype(np.float64), to_n)
    rm = math.sqrt(float(np.mean(mel ** 2)))
    ra = math.sqrt(float(np.mean(acc ** 2)))
    if acc_level is not None:
        acc *= acc_level * rm / max(ra, 1e-9)
        print("  선율 크기 %.4f, 반주 크기 %.4f → x%.2f" % (rm, ra, acc_level * rm / max(ra, 1e-9)))
    else:
        print("  선율 크기 %.4f, 반주 크기 %.4f (그대로)" % (rm, ra))
    return mel + acc


# ══════════════════════════════════════════════════════
#  쓰기
# ══════════════════════════════════════════════════════
def write_gd(sid, song, melody, at, tm, length, bar_slots, bar_start, piano):
    """melody: {칸: 음}, at: {칸: 노트 시각(틱)} → ../songs/<곡>.gd"""
    sound = (song["how"] + " Salamander Grand Piano 샘플(Alexander Holm, CC BY 3.0)로 친 피아노 연주" if piano
             else "직접 만든 신스 관현악 연주")
    items = [(s, p, int(round(tm.sec(at[s]) * 1000))) for s, p in sorted(melody.items())]
    lines = []
    for i in range(0, len(items), 8):
        lines.append("\t" + " ".join("%d, %d, %d," % x for x in items[i:i + 8]))
    body = "\n".join(lines)
    text = f'''extends RefCounted
## 리듬 건반 곡 「{song["title"]}」 - tools/make_song.py 가 MIDI 에서 뽑아 만든 파일이에요. 손으로 고치지 말고 스크립트를 다시 돌리세요.
## 음원({sid}.wav)도 같은 스크립트가 같은 음표로 만들었어요. {sound}예요.
## 원곡: {song["origin"]}
## 음표: {song["source"]}

const ID := "{sid}"
const TITLE := "{song["title"]}"
const COMPOSER := "{song["composer"]}"
const CREDIT := "{song["credit"]}"
const AUDIO := "res://games/rhythm/songs/{sid}.wav"
const BEAT_SLOTS := 4          # 한 박 = 16분음표 4칸
const BAR_SLOTS := {bar_slots}          # 한 마디 = 16분음표 {bar_slots}칸
const BAR_START := {bar_start}           # 첫 온마디가 시작하는 칸 (0 이 아니면 그 앞은 못갖춘마디)
const LENGTH := {length:.3f}       # 음원 길이 (초)

## 선율: [16분음표 칸 번호, 음 높이(MIDI 번호), 곡 시작부터 그 음까지 걸린 시간(1/1000초)] 이 셋씩 이어짐
const NOTES: PackedInt32Array = [
{body}
]
'''
    path = os.path.join(OUT, sid + ".gd")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return path


def render_synth(tracks, tm, chosen, rng, total_sec):
    """예전 신스 관현악 (사운드폰트 없이): 모든 악기를 직접 만든 소리로"""
    total = int(total_sec * SR)
    dry = np.zeros(total)
    for ti, t in enumerate(tracks):
        if not t["notes"]:
            continue
        vols = [(tk, v) for tk, c, v in t["ccs"] if c == 7]
        rms_t = 0.0
        for on, off, pitch, vel in t["notes"]:
            prog = last_before(t["progs"], on, 48)
            vol = last_before(vols, on, 100)
            inst = instrument(ti, prog)
            dur = max(0.03, tm.sec(off) - tm.sec(on))
            gain = TRIM.get(ti, 0.7) * (vel / 127.0) ** 1.6 * (vol / 127.0) ** 1.6
            if (ti, on, pitch) in chosen:
                gain *= MELODY_BOOST
            sig = render_note(inst, pitch, dur, rng) * gain
            s = int(tm.sec(on) * SR)
            e = min(total, s + len(sig))
            dry[s:e] += sig[:e - s]
            rms_t += float(np.sum(sig ** 2))
        print("  %-22s 음 %4d  세기 %.1f" % (t["name"], len(t["notes"]), math.sqrt(rms_t / total) * 1000))
    return dry


def make(sid, sf, synth):
    song = SONGS[sid]
    print("== %s 「%s」" % (sid, song["title"]))
    rng = np.random.default_rng(SEED)
    div, tracks, tempos, timesigs = read_midi(os.path.join(SRC, song["midi"]))
    if song.get("bpm"):
        assert len(tempos) <= 1, "빠르기가 바뀌는 MIDI 에는 bpm 을 주지 않음"
        tempos = [(0, int(round(60e6 / song["bpm"])))]
    tm = TempoMap(tempos, div)
    num, den = (timesigs[0][1], timesigs[0][2]) if timesigs else (4, 4)
    assert len(set((n, d) for _, n, d in timesigs)) <= 1, "박자가 바뀌는 곡은 아직 지원 안 함 (마디 = 칸 수)"
    assert den == 4, "한 박 = 4분음표인 곡만 (난이도의 한 박 · 반 박)"
    bar_slots = num * 16 // den
    print("빠르기 %s, %d/%d박" % (" → ".join("%.1f" % (60e6 / us) for _, us in tempos), num, den))

    if song["melody"] == "orchestra":
        melody, chosen, fallback = extract_melody(div, tracks)
        at = {s: s * (div // 4) for s in melody}
        print("선율 음 %d개, 16분음표 줄이 없어 가장 높은 음을 쓴 박: %s" % (len(melody), fallback))
    else:
        melody, chosen, at = top_melody(div, tracks, song["mel_track"])

    last_off = max(tm.sec(n[1]) for t in tracks for n in t["notes"])
    if synth:
        assert song["arrange"] == "reduce", "--synth 는 관현악 MIDI 곡만"
        dry = render_synth(tracks, tm, chosen, rng, last_off + 2.0)
        wet_level = 0.32
    else:
        if song["arrange"] == "reduce":
            notes, acc_level = piano_notes(div, tracks, tm, melody, chosen), ACC_LEVEL
        else:
            notes, acc_level = written_notes(div, tracks, tm, melody, chosen, song, div * 4 * num // den), None
        end = max(n[0] + n[1] for n in notes)
        dry = render_piano(sf, notes, end + 4.0, acc_level)
        wet_level = 0.25
    total = len(dry)

    wet = fft_convolve(dry, reverb_ir(rng))[:total]
    wet *= wet_level * np.sqrt(np.mean(dry ** 2)) / max(1e-9, np.sqrt(np.mean(wet ** 2)))
    mix = dry + wet
    # 끝의 조용한 꼬리 자르기
    loud = np.nonzero(np.abs(mix) > np.max(np.abs(mix)) * 0.002)[0]
    mix = mix[:loud[-1] + int(0.05 * SR)]
    mix = np.tanh(mix / np.max(np.abs(mix)) * 1.25) / np.tanh(1.25) * 0.9
    fade = int(0.05 * SR)
    mix[-fade:] *= np.linspace(1, 0, fade)
    pcm = np.clip(mix * 32767, -32768, 32767).astype("<i2")
    wav_path = os.path.join(OUT, sid + ".wav")
    with wave.open(wav_path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    length = len(pcm) / SR
    gd_path = write_gd(sid, song, melody, at, tm, length, bar_slots, song.get("bar_start", 0), not synth)
    print("음원 %.2f초 -> %s (%d KB)" % (length, wav_path, os.path.getsize(wav_path) // 1024))
    print("선율 -> %s" % gd_path)


def main(argv):
    synth = bool(argv) and argv[0] == "--synth"
    if not argv or (not synth and not os.path.isfile(argv[0])) or any(a not in SONGS for a in argv[1:]):
        print(__doc__)
        sys.exit("사운드폰트(.sf2) 경로나 --synth 를 주고, 그 뒤에 곡(%s)을 적으세요" % ", ".join(SONGS))
    sf = None
    if not synth:
        sys.path.insert(0, HERE)
        import sf2
        sf = sf2.SoundFont(argv[0])
    os.makedirs(OUT, exist_ok=True)
    for sid in argv[1:] or list(SONGS):
        make(sid, sf, synth)


if __name__ == "__main__":
    main(sys.argv[1:])
