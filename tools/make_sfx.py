"""用程式合成全部音效與背景音樂，輸出到 sounds/。用法：python tools/make_sfx.py"""
import pathlib, wave
import numpy as np

SR = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / "sounds"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def sweep(f0, f1, sec, shape="sin"):
    x = t(sec)
    f = f0 * (f1 / f0) ** (x / sec)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) if shape == "sin" else np.tanh(3 * np.sin(ph))


def env(n, attack=0.004, k=5.0):
    x = np.arange(n) / n
    return np.minimum(1, np.arange(n) / max(1, SR * attack)) * np.exp(-k * x) * np.minimum(1, (1 - x) * 20)


def noise(sec, smooth=1):
    n = rng.uniform(-1, 1, int(SR * sec) + smooth)
    return np.convolve(n, np.ones(smooth) / smooth, "same")[: int(SR * sec)] * smooth ** 0.5


def mix(sec, *parts):
    out = np.zeros(int(SR * sec))
    for at, s in parts:
        i = int(at * SR)
        s = s[: len(out) - i]
        out[i : i + len(s)] += s
    return out


def save(name, s, peak=0.8):
    s = s / np.max(np.abs(s)) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((s * 32767).astype("<i2").tobytes())


def e(s, **k):
    return s * env(len(s), **k)


def note(f, sec, k=4.0):
    x = t(sec)
    return e(np.sin(2 * np.pi * f * x) + 0.4 * np.sin(4 * np.pi * f * x) + 0.15 * np.sin(6 * np.pi * f * x), k=k)


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


save("hit", mix(0.3, (0, e(sweep(900, 180, 0.22), k=5)), (0, 0.5 * e(noise(0.08, 3), k=6))))
save("bowl", mix(0.3, (0, e(sweep(1500, 700, 0.09), k=6)), (0.03, 0.7 * e(sweep(1100, 500, 0.1), k=6)), (0, 0.5 * e(noise(0.1, 2), k=7))))
save("strike", mix(1.2, *[(i * 0.045, e(noise(0.12, 2), k=7) * 0.5) for i in range(6)],
     *[(0.12 + i * 0.09, note(hz(m), 0.5)) for i, m in enumerate([72, 76, 79, 84])]))
save("portal", e(sweep(300, 1400, 0.35) * (1 + 0.5 * np.sin(2 * np.pi * 28 * t(0.35))), k=2.5), 0.5)
save("near", e(noise(0.22, 6) * np.sin(np.pi * t(0.22) / 0.22), k=1), 0.5)
save("smash", mix(0.6, (0, e(noise(0.5, 8), k=6)), (0, e(sweep(220, 50, 0.4, "sq"), k=5) * 0.8), (0.02, 0.3 * e(noise(0.2, 1), k=7))))
save("slow", mix(0.5, (0, e(sweep(180, 60, 0.4, "sq"), k=4)), (0, 0.5 * e(noise(0.25, 10), k=5))))
save("boost", mix(0.9, (0, e(noise(0.9, 5), k=3)), (0, 0.6 * e(sweep(120, 600, 0.8, "sq"), k=2.5))), 0.6)
save("jump", e(sweep(260, 1100, 0.4), k=2.5), 0.6)
save("land", mix(0.8, (0, e(sweep(140, 32, 0.7, "sq"), k=5)), (0, 0.8 * e(noise(0.5, 12), k=6))), 0.9)
save("order", mix(0.9, *[(i * 0.08, note(hz(m), 0.5)) for i, m in enumerate([76, 79, 83, 88])]), 0.7)
save("perk", mix(0.8, (0, note(hz(79), 0.4)), (0.1, note(hz(86), 0.6))), 0.7)
save("fever", mix(1.4, (0, 0.6 * e(sweep(110, 880, 0.7, "sq"), k=1)), *[(0.6, note(hz(m), 0.8, 3)) for m in (69, 73, 76, 81)]))
save("over", mix(1.3, *[(i * 0.2, note(hz(m), 0.6)) for i, m in enumerate([67, 64, 60, 55])]), 0.7)

# 可循環的聲音：頻率取整數週期，頭尾才接得起來
x = t(1.0)
save("engine", np.tanh(1.5 * (np.sin(2 * np.pi * 55 * x) + 0.6 * np.sin(2 * np.pi * 110 * x) + 0.3 * np.sin(2 * np.pi * 28 * x))), 0.5)
x = t(1.2)
ph = 2 * np.pi * np.cumsum(700 + 220 * np.sin(2 * np.pi * x / 1.2)) / SR
save("siren", np.tanh(1.6 * np.sin(ph)), 0.4)

# 背景音樂：八小節循環
BEAT = 60 / 138
total = BEAT * 32
music = np.zeros(int(SR * total))


def put(beat, s, vol):
    i = np.arange(len(s)) + int(beat * BEAT * SR)
    np.add.at(music, i % len(music), s * vol)


chords = [(48, 64, 67, 72), (43, 62, 67, 71), (45, 64, 69, 72), (41, 60, 65, 69)] * 2
melody = {0: 79, 1.5: 76, 3: 79, 4: 74, 5.5: 71, 7: 74, 8: 76, 9.5: 72, 11: 76, 12: 77, 13: 76, 14: 74, 15: 72,
          16: 84, 17.5: 79, 19: 84, 20: 83, 21.5: 79, 23: 83, 24: 81, 25: 79, 26: 76, 27: 72, 28: 77, 29: 79, 30: 81, 31: 83}
for bar, (bass, *arp) in enumerate(chords):
    for q in range(8):
        b = bar * 4 + q / 2
        put(b, e(np.tanh(2 * np.sin(2 * np.pi * hz(bass - (0 if q % 2 else 12) + 12) * t(0.2))), k=3), 0.32)
        put(b, note(hz(arp[q % 3]), 0.18, 5), 0.16)
        put(b + 0.25, e(noise(0.04, 1), k=6), 0.08)
    for q in range(4):
        put(bar * 4 + q, e(sweep(150, 45, 0.16), k=5), 0.6 if q % 2 == 0 else 0.0)
        if q % 2:
            put(bar * 4 + q, e(noise(0.12, 2), k=6), 0.22)
for b, m in melody.items():
    put(b, note(hz(m), 0.42, 3.5), 0.26)
save("music", music, 0.7)
print(sorted((p.name, p.stat().st_size // 1024) for p in OUT.glob("*.wav")))
