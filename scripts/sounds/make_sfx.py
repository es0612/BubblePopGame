#!/usr/bin/env python3
"""シャボン玉の効果音を合成して WAV に書き出す（#87）。

素材は使わず、すべてこのスクリプトの計算だけで作る（ライセンスの確認が要らない）。
乱数の種は固定してあるので、何度流しても同じ音になる。

使い方: python3 scripts/sounds/make_sfx.py app/BubblePopGame/Sfx    （numpy が要る）
割れる音の案を変えるときは CHOSEN_POP を書き換えて流し直す。
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100


def t(sec):
    return np.arange(int(SR * sec)) / SR


def chirp(f0, f1, sec, decay, curve=1.0, attack=0.0015):
    """f0 から f1 へ高さが動き、decay 秒で 1/e に消える音。水滴や泡の「ぽこっ」の芯。"""
    x = t(sec)
    f = f0 + (f1 - f0) * (x / sec) ** curve
    phase = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(phase) * np.exp(-x / decay) * np.minimum(1, x / attack)


def noise(sec, decay, low, high, rng, attack=0.0004):
    """low〜high Hz だけを残した短い雑音。膜がはじける「ぷちっ」の部分。"""
    x = t(sec)
    n = rng.standard_normal(len(x))
    spec = np.fft.rfft(n)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    y = np.fft.irfft(spec, len(x))
    y /= np.abs(y).max()
    return y * np.exp(-x / decay) * np.minimum(1, x / attack)


def bell(freq, sec, decay):
    """オルゴールより丸い、泡の色の音。"""
    x = t(sec)
    y = np.sin(2 * np.pi * freq * x) + 0.25 * np.sin(2 * np.pi * 2 * freq * x) * np.exp(-x / (decay * 0.4))
    return y * np.exp(-x / decay) * np.minimum(1, x / 0.004)


def mix(*parts):
    """(開始秒, 大きさ, 音) を重ねる。"""
    n = max(int(at * SR) + len(y) for at, _, y in parts)
    out = np.zeros(n)
    for at, gain, y in parts:
        i = int(at * SR)
        out[i:i + len(y)] += gain * y
    return out


# --- 割れる音の 3 案。p は高さの倍率（4 種類を順に使い分けて、連打でも単調にしない） ---

def pop_petit(p, rng):      # A: ぷちっ。本物のシャボン玉に近い、軽く乾いた音
    return mix((0, 1.0, noise(0.07, 0.007, 1500 * p, 7000, rng)),
               (0, 0.55, chirp(1500 * p, 2300 * p, 0.07, 0.012)))


def pop_poko(p, rng):       # B: ぽこっ。水の中の泡のような、丸い音
    return mix((0, 0.18, noise(0.03, 0.003, 1500, 6000, rng)),
               (0, 1.0, chirp(640 * p, 1500 * p, 0.13, 0.030, curve=0.8)))


def pop_pon(p, rng):        # C: ぽんっ+きらっ。割れたあとに小さなしずくが散る音
    return mix((0, 0.45, noise(0.05, 0.005, 1200, 7000, rng)),
               (0, 1.0, chirp(900 * p, 620 * p, 0.09, 0.022)),
               (0.045, 0.28, chirp(1700 * p, 2300 * p, 0.09, 0.022)),
               (0.085, 0.18, chirp(2300 * p, 3000 * p, 0.09, 0.022)))


POPS = {"a": (pop_petit, -1), "b": (pop_poko, -5), "c": (pop_pon, -4)}   # 2 つ目はピーク値。聞こえる大きさが近くなるようにそろえる
CHOSEN_POP = "b"
PITCHES = [1.0, 1.12, 0.89, 1.26]


def button():               # ボタン: 割れる音より小さく短い「ぽっ」
    return chirp(700, 980, 0.07, 0.016)


def wrong():                # 数字のまちがい: 責めない、低めの「ぽよん」
    return mix((0, 1.0, chirp(620, 430, 0.16, 0.05)), (0.12, 0.8, chirp(520, 350, 0.2, 0.06)))


def level_up():             # レベルアップ: 泡がのぼる「ぽこぽこぽこ」+ 余韻
    notes = [784, 988, 1175, 1568]
    return mix(*[(i * 0.085, 0.8, chirp(f * 0.8, f * 1.05, 0.12, 0.04, curve=0.5)) for i, f in enumerate(notes)],
               (0.255, 0.4, bell(1568, 0.5, 0.14)))


def finish():               # おしまい: 明るく落ち着く 4 音（ソ・ミ・ソ・ド）+ 小さな泡
    seq = [(0, 784), (0.14, 659), (0.28, 784), (0.42, 1047)]
    return mix(*[(at, 0.6, bell(f, 0.9 if at > 0.4 else 0.4, 0.28 if at > 0.4 else 0.14)) for at, f in seq],
               (0.42, 0.3, bell(1319, 0.9, 0.24)),
               (0.62, 0.22, chirp(1100, 1900, 0.09, 0.025)),
               (0.72, 0.16, chirp(1400, 2300, 0.09, 0.025)))


# 大きさのそろえ方: ピーク値（dBFS）。連打する音・ボタンは控えめにする
def save(path, y, peak_db):
    y = y / np.abs(y).max() * 10 ** (peak_db / 20)
    fade = min(len(y), int(SR * 0.004))
    y[-fade:] *= np.linspace(1, 0, fade)    # 終わりの「プツッ」を防ぐ
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype("<i2").tobytes())


def main(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    make, peak = POPS[CHOSEN_POP]
    for i, p in enumerate(PITCHES, 1):
        save(out / f"sfx_pop_{i}.wav", make(p, np.random.default_rng(i)), peak)
    save(out / "sfx_button.wav", button(), -9)
    save(out / "sfx_wrong.wav", wrong(), -5)
    save(out / "sfx_level_up.wav", level_up(), -4)
    save(out / "sfx_finish.wav", finish(), -4)


if __name__ == "__main__":
    main(sys.argv[1])
