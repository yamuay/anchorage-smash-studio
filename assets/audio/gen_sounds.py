"""SOUND-001: ゲームの効果音と BGM を、計算だけで作る（録音・サンプル・ほかの人の曲は使わない）。

使い方:  python assets/audio/gen_sounds.py            （assets/audio/out/*.wav を作る）
         python assets/audio/gen_sounds.py --ogg      （ffmpeg があれば .ogg も作る＝Roblox に上げる形）

・波形は全部この中の式（サイン波・三角波・ノイズ）から作る。乱数の種は固定なので、何度作っても同じ音になる。
・メロディと和音の進行（C→G→Am→F の 8 小節）はこのファイルのために書いたもの。既存の曲のメロディは使っていない。
・暴力の表現にしない: 当たりの音は「ぽこっ」「どん」という丸い音。悲鳴・骨・血を思わせる音は作らない（docs/SAFETY_MATRIX.md 暴力表現）。
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent / "out"
rng = np.random.default_rng(20261123)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(SR * seconds)) / SR


def sine(freq, t):
    return np.sin(2 * np.pi * freq * t)


def tri(freq, t):
    return 2 * np.abs(2 * ((freq * t) % 1.0) - 1) - 1


def sweep(f0: float, f1: float, t: np.ndarray, wave_fn=np.sin) -> np.ndarray:
    """f0 から f1 へなめらかに変わる音（指数）。"""
    dur = t[-1] + 1 / SR
    k = np.log(f1 / f0) / dur
    phase = 2 * np.pi * f0 * (np.exp(k * t) - 1) / k
    return wave_fn(phase)


def decay(t: np.ndarray, rate: float) -> np.ndarray:
    return np.exp(-rate * t)


def fade(x: np.ndarray, attack: float = 0.003, release: float = 0.01) -> np.ndarray:
    a, r = int(SR * attack), int(SR * release)
    env = np.ones(len(x))
    if a > 0:
        env[:a] = np.linspace(0, 1, a)
    if r > 0:
        env[-r:] *= np.linspace(1, 0, r)
    return x * env


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """1 次のローパス（scipy なし）。"""
    alpha = 1 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += alpha * (v - acc)
        y[i] = acc
    return y


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - lowpass(x, cutoff)


def normalize(x: np.ndarray, peak: float = 0.89) -> np.ndarray:
    m = np.max(np.abs(x))
    return x if m == 0 else x * (peak / m)


def place(buf: np.ndarray, x: np.ndarray, at: float, gain: float = 1.0) -> None:
    """buf の at 秒に x を足す。はみ出た分は頭へ回す（ループのつなぎ目で音が切れない）。"""
    i = int(SR * at) % len(buf)
    n = min(len(x), len(buf) - i)
    buf[i : i + n] += x[:n] * gain
    if n < len(x):
        rest = x[n:]
        buf[: len(rest)] += rest * gain


# ---- 効果音 ----


def swing() -> np.ndarray:
    """技を出したときの「ひゅっ」。"""
    t = t_axis(0.2)
    noise = rng.standard_normal(len(t))
    body = highpass(lowpass(noise, 2600), 500)
    env = np.sin(np.pi * np.clip(t / 0.2, 0, 1)) ** 2
    return normalize(fade(body * env), 0.6)


def hit_light() -> np.ndarray:
    """軽く当たった「ぽこっ」。"""
    t = t_axis(0.16)
    thump = sweep(240, 110, t) * decay(t, 30)
    tick = lowpass(rng.standard_normal(len(t)), 3500) * decay(t, 90) * 0.5
    return normalize(fade(thump + tick), 0.8)


def hit_heavy() -> np.ndarray:
    """強く当たった「どんっ」。"""
    t = t_axis(0.34)
    thump = sweep(170, 55, t) * decay(t, 13)
    body = sweep(340, 150, t, lambda p: np.sign(np.sin(p)) * 0.3) * decay(t, 28)
    tick = lowpass(rng.standard_normal(len(t)), 2800) * decay(t, 60) * 0.6
    return normalize(fade(lowpass(thump + body + tick, 4000)), 0.89)


def ringout() -> np.ndarray:
    """リングの外へ出たときの「ぴゅーん」（上がっていく笛のような音。こわくしない）。"""
    t = t_axis(0.55)
    tone = sweep(420, 1500, t) + 0.3 * sweep(840, 3000, t)
    vib = 1 + 0.08 * sine(22, t)
    env = np.minimum(1, t / 0.03) * decay(t, 3.2)
    return normalize(fade(tone * vib * env, 0.003, 0.05), 0.7)


def bell() -> np.ndarray:
    """試合のはじまりのゴング「カーン」。"""
    t = t_axis(1.5)
    partials = [(660, 1.0, 3.0), (1320, 0.5, 4.5), (1795, 0.35, 6.0), (2640, 0.2, 8.0), (3510, 0.12, 10.0)]
    x = sum(a * sine(f, t) * decay(t, d) for f, a, d in partials)
    strike = lowpass(rng.standard_normal(len(t)), 5000) * decay(t, 120) * 0.4
    return normalize(fade(x + strike, 0.001, 0.08), 0.8)


def note(freq: float, dur: float, kind: str = "pluck") -> np.ndarray:
    t = t_axis(dur)
    if kind == "pluck":
        x = (tri(freq, t) * 0.7 + sine(freq * 2, t) * 0.2) * decay(t, 7)
    elif kind == "chime":
        x = (sine(freq, t) + 0.4 * sine(freq * 2, t) + 0.15 * sine(freq * 3, t)) * decay(t, 5)
    elif kind == "bass":
        x = (tri(freq, t) * 0.8 + sine(freq, t) * 0.4) * decay(t, 4)
    else:  # pad
        x = (sine(freq, t) + 0.3 * sine(freq * 2.001, t)) * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    return fade(x, 0.004, min(0.05, dur / 4))


def hz(semitones_from_a4: float) -> float:
    return 440.0 * 2 ** (semitones_from_a4 / 12)


# ド=C4 を 0 とした半音。hz_c(0)=C4
def hz_c(semi: float) -> float:
    return hz(semi - 9)


def fanfare() -> np.ndarray:
    """試合が終わったときの短いファンファーレ（ド・ミ・ソ・高いド）。"""
    buf = np.zeros(int(SR * 1.9))
    for i, semi in enumerate([0, 4, 7, 12]):
        place_no_wrap(buf, note(hz_c(semi + 12), 0.9 if i == 3 else 0.35, "chime"), i * 0.14)
    place_no_wrap(buf, note(hz_c(16 + 12), 0.9, "chime"), 3 * 0.14, 0.6)
    return normalize(fade(buf, 0.001, 0.2), 0.75)


def clear() -> np.ndarray:
    """お題クリアの「ピロン」。"""
    buf = np.zeros(int(SR * 0.7))
    place_no_wrap(buf, note(hz_c(19), 0.3, "chime"), 0.0)
    place_no_wrap(buf, note(hz_c(24), 0.55, "chime"), 0.11)
    return normalize(fade(buf, 0.001, 0.1), 0.7)


def click() -> np.ndarray:
    """ボタンを押した「コッ」。"""
    t = t_axis(0.06)
    x = sine(880, t) * decay(t, 70) + 0.3 * sine(1760, t) * decay(t, 110)
    return normalize(fade(x, 0.001, 0.01), 0.5)


def place_no_wrap(buf: np.ndarray, x: np.ndarray, at: float, gain: float = 1.0) -> None:
    i = int(SR * at)
    n = min(len(x), len(buf) - i)
    if n > 0:
        buf[i : i + n] += x[:n] * gain


# ---- BGM（8 小節のループ） ----


def bgm() -> np.ndarray:
    bpm = 104
    beat = 60 / bpm
    bars = 8
    total = bars * 4 * beat
    buf = np.zeros(int(round(SR * total)))
    # 和音: C  G  Am F | C  G  F  G（根音・3 度・5 度。C4=0 の半音）
    chords = [(0, 4, 7), (-5, -1, 2), (-3, 0, 4), (-7, -3, 0), (0, 4, 7), (-5, -1, 2), (-7, -3, 0), (-5, -1, 2)]
    # メロディ（このファイルのために書いた。1 小節 8 つの八分音符。None は休み）
    melody = [
        [7, None, 4, 7, 12, None, 7, None],
        [2, None, 7, 11, 14, None, 11, None],
        [4, None, 9, 12, 16, None, 12, 9],
        [5, None, 9, 12, 9, None, 5, None],
        [7, None, 12, 16, 19, None, 16, None],
        [14, None, 11, 7, 11, None, 14, None],
        [12, None, 9, 5, 9, None, 12, None],
        [11, None, 14, 11, 7, None, None, None],
    ]
    kick_t = t_axis(0.18)
    kick = sweep(120, 45, kick_t) * decay(kick_t, 22)
    hat_t = t_axis(0.05)
    hat = highpass(rng.standard_normal(len(hat_t)), 6000) * decay(hat_t, 80)
    for bar in range(bars):
        t0 = bar * 4 * beat
        root, third, fifth = chords[bar]
        # やわらかい和音（小さく）
        for semi in (root, third, fifth):
            place(buf, note(hz_c(semi), 4 * beat * 0.98, "pad"), t0, 0.07)
        # ベース: 1・3 拍に根音、2 拍の裏に 5 度
        for b, semi in ((0, root - 12), (1.5, fifth - 12), (2, root - 12), (3.5, fifth - 12)):
            place(buf, note(hz_c(semi), beat * 0.9, "bass"), t0 + b * beat, 0.3)
        # 八分のアルペジオ（うしろで小さく）
        arp = (root, third, fifth, third)
        for i in range(8):
            place(buf, note(hz_c(arp[i % 4] + 12), beat * 0.45, "pluck"), t0 + i * beat / 2, 0.09)
        # メロディ
        for i, semi in enumerate(melody[bar]):
            if semi is not None:
                place(buf, note(hz_c(semi + 12), beat * 0.9, "chime"), t0 + i * beat / 2, 0.2)
        # リズム（軽い）
        for b in (0, 2):
            place(buf, kick, t0 + b * beat, 0.35)
        for i in range(8):
            place(buf, hat, t0 + i * beat / 2, 0.05 if i % 2 == 0 else 0.09)
    return normalize(lowpass(buf, 9000), 0.6)


SOUNDS = {
    "swing": swing,
    "hit_light": hit_light,
    "hit_heavy": hit_heavy,
    "ringout": ringout,
    "bell": bell,
    "fanfare": fanfare,
    "clear": clear,
    "click": click,
    "bgm_gym": bgm,
}


def write_wav(path: Path, x: np.ndarray) -> None:
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--ogg", action="store_true", help="ffmpeg で .ogg も作る")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, fn in SOUNDS.items():
        x = fn()
        wav = OUT / f"{name}.wav"
        write_wav(wav, x)
        print(f"{name}: {len(x) / SR:.2f} 秒")
        if args.ogg:
            ffmpeg = shutil.which("ffmpeg")
            if not ffmpeg:
                raise SystemExit("ffmpeg が見つかりません")
            subprocess.run(
                [ffmpeg, "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")],
                check=True,
            )


if __name__ == "__main__":
    main()
