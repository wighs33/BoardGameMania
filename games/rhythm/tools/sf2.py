"""SF2(사운드폰트) 읽기 + 음 하나 연주 - make_song.py 가 피아노 소리를 만들 때 씀 (numpy 만 필요)

SoundFont 2.01 규격에서 쓰는 것만: 프리셋 → 악기 → 샘플 영역(건반 · 세기 범위), 음높이(루트 · 조율),
샘플 시작 · 끝 · 루프 옮김, 볼륨 엔벌로프(딜레이 · 어택 · 홀드 · 디케이 · 서스테인 · 릴리스, 건반 따라 홀드 · 디케이),
감쇠(initialAttenuation), 좌우(pan), 기본 모듈레이터 가운데 세기 → 소리 크기.
필터 · 모듈레이션 엔벌로프 · LFO · 코러스 · 리버브 보내기는 쓰지 않음.
"""
import math
import mmap
import struct

import numpy as np

# 제너레이터 번호
START_OFS, END_OFS, LOOP_START_OFS, LOOP_END_OFS, START_COARSE = 0, 1, 2, 3, 4
END_COARSE = 12
PAN = 17
DELAY_VOL, ATTACK_VOL, HOLD_VOL, DECAY_VOL, SUSTAIN_VOL, RELEASE_VOL = 33, 34, 35, 36, 37, 38
KEY_TO_HOLD, KEY_TO_DECAY = 39, 40
INSTRUMENT = 41
KEY_RANGE, VEL_RANGE = 43, 44
LOOP_START_COARSE = 45
ATTENUATION = 48
LOOP_END_COARSE = 50
COARSE_TUNE, FINE_TUNE = 51, 52
SAMPLE_ID, SAMPLE_MODES = 53, 54
SCALE_TUNING = 56
ROOT_KEY = 58

DEFAULTS = {DELAY_VOL: -12000, ATTACK_VOL: -12000, HOLD_VOL: -12000, DECAY_VOL: -12000,
            RELEASE_VOL: -12000, SCALE_TUNING: 100, ROOT_KEY: -1}
# 프리셋 쪽 값을 더하지 않는 제너레이터 (악기 쪽에만 뜻이 있음)
INST_ONLY = {START_OFS, END_OFS, LOOP_START_OFS, LOOP_END_OFS, START_COARSE, END_COARSE,
             LOOP_START_COARSE, LOOP_END_COARSE, SAMPLE_ID, SAMPLE_MODES, ROOT_KEY, 46, 47, 57}
RANGES = {KEY_RANGE, VEL_RANGE}


def _tc(v):
    """타임센트 → 초"""
    return 2.0 ** (v / 1200.0)


class SoundFont:
    def __init__(self, path):
        self._f = open(path, "rb")
        self._m = mmap.mmap(self._f.fileno(), 0, access=mmap.ACCESS_READ)
        m = self._m
        assert m[:4] == b"RIFF" and m[8:12] == b"sfbk", "SF2 파일이 아님"
        self.smpl = None
        pdta = {}
        pos = 12
        end = 8 + struct.unpack("<I", m[4:8])[0]
        while pos < end:
            cid = m[pos:pos + 4]
            size = struct.unpack("<I", m[pos + 4:pos + 8])[0]
            if cid == b"LIST":
                kind = m[pos + 8:pos + 12]
                sub = pos + 12
                while sub < pos + 8 + size:
                    sid = m[sub:sub + 4]
                    ssize = struct.unpack("<I", m[sub + 4:sub + 8])[0]
                    if kind == b"sdta" and sid == b"smpl":
                        self.smpl = np.frombuffer(m, dtype="<i2", count=ssize // 2, offset=sub + 8)
                    elif kind == b"pdta":
                        pdta[sid.decode()] = (sub + 8, ssize)
                    sub += 8 + ssize + (ssize & 1)
            pos += 8 + size + (size & 1)
        assert self.smpl is not None, "smpl 덩어리가 없음"

        def records(name, fmt):
            off, size = pdta[name]
            n = struct.calcsize(fmt)
            return [struct.unpack(fmt, m[off + i * n:off + (i + 1) * n]) for i in range(size // n)]

        self.phdr = records("phdr", "<20sHHHIII")
        self.pbag = records("pbag", "<HH")
        self.pgen = records("pgen", "<HH")
        self.pmod = records("pmod", "<HHhHH")
        self.inst = records("inst", "<20sH")
        self.ibag = records("ibag", "<HH")
        self.igen = records("igen", "<HH")
        self.imod = records("imod", "<HHhHH")
        self.shdr = records("shdr", "<20sIIIIIBbHH")

    # ── 목록 ──
    def presets(self):
        return [(h[2], h[1], h[0].split(b"\0")[0].decode("latin-1")) for h in self.phdr[:-1]]

    @staticmethod
    def _gens(gens, a, b):
        out = {}
        for oper, amount in gens[a:b]:
            if oper in RANGES:
                out[oper] = (amount & 0xFF, amount >> 8)
            else:
                out[oper] = amount - 65536 if amount >= 32768 else amount
        return out

    def _zones(self, bags, gens, a, b, last_gen):
        """[a, b) 가방들을 (전역 영역, [영역...]) 으로. 마지막 제너레이터가 last_gen 이 아닌 첫 영역 = 전역"""
        zones = []
        glob = {}
        for i in range(a, b):
            z = self._gens(gens, bags[i][0], bags[i + 1][0])
            if last_gen in z:
                zones.append(z)
            elif i == a:
                glob = z
        return glob, zones

    @staticmethod
    def _in(z, key, vel):
        k = z.get(KEY_RANGE, (0, 127))
        v = z.get(VEL_RANGE, (0, 127))
        return k[0] <= key <= k[1] and v[0] <= vel <= v[1]

    def regions(self, preset_index, key, vel):
        """이 건반 · 세기에서 소리 나는 영역들: [(제너레이터 dict, 샘플 헤더)]"""
        h = self.phdr[preset_index]
        pglob, pzones = self._zones(self.pbag, self.pgen, h[3], self.phdr[preset_index + 1][3], INSTRUMENT)
        out = []
        for pz in pzones:
            p = dict(pglob)
            p.update(pz)
            if not self._in(p, key, vel):
                continue
            ii = p[INSTRUMENT]
            iglob, izones = self._zones(self.ibag, self.igen, self.inst[ii][1], self.inst[ii + 1][1], SAMPLE_ID)
            for iz in izones:
                g = dict(DEFAULTS)
                g.update(iglob)
                g.update(iz)
                if not self._in(g, key, vel):
                    continue
                for oper, amount in p.items():
                    if oper in INST_ONLY or oper in RANGES or oper == INSTRUMENT:
                        continue
                    g[oper] = g.get(oper, 0) + amount
                out.append((g, self.shdr[g[SAMPLE_ID]]))
        return out

    # ── 연주 ──
    def render(self, preset_index, key, vel, dur, out_sr, vel_track=1.0, tail_db=-60.0, max_tail=4.0):
        """음 하나: (왼쪽, 오른쪽) float 배열. dur 초 뒤 건반을 뗌 (릴리스).
        out_sr 는 샘플과 같은 빠르기(예: 48000)로 두고 다 섞은 뒤 한 번에 줄이는 걸 권함 (음을 올릴 때 생기는 잡음이 거의 없음).
        vel_track: 세기 → 크기 따라가는 정도 (1 = 규격 기본 (vel/127)^2, 0.75 = 원래 살라만더 SFZ 의 amp_veltrack 75%)"""
        regs = self.regions(preset_index, key, vel)
        if not regs:
            return None
        parts = []
        for g, sh in regs:
            _name, s0, s1, l0, l1, ssr, root, corr, _link, _stype = sh
            start = s0 + g.get(START_OFS, 0) + 32768 * g.get(START_COARSE, 0)
            end = s1 + g.get(END_OFS, 0) + 32768 * g.get(END_COARSE, 0)
            lstart = l0 + g.get(LOOP_START_OFS, 0) + 32768 * g.get(LOOP_START_COARSE, 0)
            lend = l1 + g.get(LOOP_END_OFS, 0) + 32768 * g.get(LOOP_END_COARSE, 0)
            mode = g.get(SAMPLE_MODES, 0) & 3
            rk = g[ROOT_KEY] if g[ROOT_KEY] >= 0 else root
            cents = (key - rk) * g[SCALE_TUNING] + g.get(COARSE_TUNE, 0) * 100 + g.get(FINE_TUNE, 0) + corr
            step = 2.0 ** (cents / 1200.0) * ssr / out_sr
            data = self.smpl[start:end]

            # 볼륨 엔벌로프 (초 / dB)
            delay = _tc(g[DELAY_VOL])
            attack = _tc(g[ATTACK_VOL])
            hold = _tc(g[HOLD_VOL] + g.get(KEY_TO_HOLD, 0) * (60 - key))
            decay = _tc(g[DECAY_VOL] + g.get(KEY_TO_DECAY, 0) * (60 - key))
            sus_db = -min(1440, max(0, g.get(SUSTAIN_VOL, 0))) / 10.0
            release = max(0.002, _tc(g[RELEASE_VOL]))
            tail = min(max_tail, release * (-tail_db) / 100.0)
            n = int((dur + tail) * out_sr)
            if n <= 0:
                continue
            t = np.arange(n) / out_sr
            ta = t - delay
            db = np.where(ta < attack + hold, 0.0,
                          np.maximum(sus_db, -100.0 * (ta - attack - hold) / max(decay, 1e-4)))
            amp_att = np.clip(ta / max(attack, 1e-4), 0.0, 1.0)
            off_i = min(n - 1, int(dur * out_sr))
            db_off = db[off_i] + 20 * math.log10(max(amp_att[off_i], 1e-5))
            rel = t >= dur
            db = np.where(rel, db_off - 100.0 * (t - dur) / release, db)
            amp = np.where(rel, 1.0, amp_att) * 10.0 ** (db / 20.0)
            amp[ta < 0] = 0.0

            # 샘플 읽기 (선형 보간, 루프는 루프 구간을 되풀이)
            pos = np.arange(n) * step
            llen = lend - lstart
            if mode in (1, 3) and llen > 4:
                ls = lstart - start
                over = pos >= ls + llen
                pos = np.where(over, ls + np.mod(pos - ls, llen), pos)
            i0 = np.floor(pos).astype(np.int64)
            frac = (pos - i0).astype(np.float32)
            valid = i0 < len(data) - 1
            i0c = np.minimum(i0, len(data) - 2)
            sig = (data[i0c].astype(np.float32) * (1 - frac) + data[i0c + 1].astype(np.float32) * frac) * (valid / 32768.0)

            # 크기: 감쇠 + 세기 (기본 모듈레이터: 세기 → 감쇠 960cB, 오목 곡선 = (vel/127)^2)
            gain = 10.0 ** (-g.get(ATTENUATION, 0) / 200.0) * ((1 - vel_track) + vel_track * (vel / 127.0) ** 2)
            pan = max(-500, min(500, g.get(PAN, 0)))
            ang = (pan + 500) / 1000.0 * math.pi / 2
            v = sig * amp * gain
            parts.append((v * math.cos(ang), v * math.sin(ang)))
        if not parts:
            return None
        n = max(len(p[0]) for p in parts)
        left = np.zeros(n, np.float32)
        right = np.zeros(n, np.float32)
        for l, r in parts:
            left[:len(l)] += l
            right[:len(r)] += r
        return left, right
