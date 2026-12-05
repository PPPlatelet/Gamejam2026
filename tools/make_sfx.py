#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""合成战斗音效（无版权依赖，全部用 numpy 现场生成）。

产出（写入 audio/sfx/）：
    cannon_1..3.wav        炮船 / 火炮兵开炮：炮口爆响 + 低频炮身 + 海面回响
    rocket_1..3.wav        火箭船 / 火箭兵放火矢：弓弦释放 + 引信嘶响 + 箭羽破风
    bow_1..2.wav           敌方弓手：纯弓弦，不带火
    enemy_cannon_1..2.wav  敌方炸弹船抛弹：木头闷响 + 低音炮身 + 抛射破空（比自家炮更闷更低）

用法：
    python tools/make_sfx.py              # 生成全部
    python tools/make_sfx.py --preview    # 顺便出一张波形/频谱预览图
"""

import argparse
import os
import wave

import numpy as np

FS = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "audio", "sfx")


# --------------------------------------------------------------------------
# 基础工具
# --------------------------------------------------------------------------

def one_pole_lp(x, cutoff, fs=FS):
    """一阶低通，cutoff 可以是标量或逐采样数组。"""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = np.exp(-2.0 * np.pi * cutoff / fs)
    y = np.empty(x.shape[0], dtype=np.float64)
    acc = 0.0
    for i in range(x.shape[0]):
        acc = (1.0 - a[i]) * x[i] + a[i] * acc
        y[i] = acc
    return y


def one_pole_hp(x, cutoff, fs=FS):
    """一阶高通。"""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = np.exp(-2.0 * np.pi * cutoff / fs)
    y = np.empty(x.shape[0], dtype=np.float64)
    prev_x = 0.0
    prev_y = 0.0
    for i in range(x.shape[0]):
        y[i] = a[i] * (prev_y + x[i] - prev_x)
        prev_x = x[i]
        prev_y = y[i]
    return y


def band(x, lo, hi, fs=FS):
    return one_pole_lp(one_pole_hp(x, lo, fs), hi, fs)


def sweep_band(x, lo_curve, hi_curve, fs=FS):
    return one_pole_lp(one_pole_hp(x, lo_curve, fs), hi_curve, fs)


def env(n, tau, attack=0.002, fs=FS):
    t = np.arange(n) / fs
    return (1.0 - np.exp(-t / max(attack, 1e-5))) * np.exp(-t / tau)


def noise(n, rng):
    return rng.standard_normal(n)


def brown(n, rng):
    """布朗噪声（6dB/oct 下滑），低频更厚。"""
    steps = np.cumsum(rng.standard_normal(n))
    steps -= np.linspace(steps[0], steps[-1], n)  # 去掉整体漂移
    return steps / max(1e-9, np.max(np.abs(steps)))


def make_ir(rt=0.9, rng=None, fs=FS, dark=3200.0):
    """合成一段混响脉冲响应：指数衰减噪声 + 几个早反射。"""
    rng = rng or np.random.default_rng(1)
    n = int(rt * fs)
    t = np.arange(n) / fs
    ir = rng.standard_normal(n) * np.exp(-t / (rt / 4.5))
    ir = one_pole_lp(ir, dark, fs)
    ir = one_pole_hp(ir, 110.0, fs)  # 尾巴别抢低频炮身
    for delay, amp in ((0.007, 0.55), (0.013, 0.35), (0.021, 0.22), (0.034, 0.14)):
        idx = int(delay * fs)
        if idx < n:
            ir[idx] += amp
    ir /= max(1e-9, np.max(np.abs(ir)))
    return ir


def convolve(x, ir):
    """FFT 卷积（线性卷积，长度对齐）。"""
    n = len(x) + len(ir) - 1
    size = 1 << (n - 1).bit_length()
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:n]
    return y


def reverb(x, wet=0.2, rt=0.9, rng=None, dark=3200.0):
    ir = make_ir(rt=rt, rng=rng, dark=dark)
    w = convolve(x, ir)
    w /= max(1e-9, np.max(np.abs(w)))
    out = np.zeros(len(w), dtype=np.float64)
    out[: len(x)] += x
    return out + wet * w


def fade(x, fade_in=0.0015, fade_out=0.03, fs=FS):
    x = np.asarray(x, dtype=np.float64).copy()
    n = len(x)
    fi = min(int(fade_in * fs), n // 2)
    fo = min(int(fade_out * fs), n // 2)
    if fi > 0:
        x[:fi] *= np.linspace(0.0, 1.0, fi) ** 0.5
    if fo > 0:
        x[-fo:] *= np.linspace(1.0, 0.0, fo) ** 1.5
    return x


def trim(x, rel_db=-48.0, keep_tail=0.04, max_dur=None, fs=FS):
    """掐掉听不见的尾巴：找最后一个超过 rel_db 的 10ms 窗。"""
    x = np.asarray(x, dtype=np.float64)
    win = int(0.01 * fs)
    if len(x) <= win:
        return x
    frames = len(x) // win
    rms = np.sqrt(np.mean(x[: frames * win].reshape(frames, win) ** 2, axis=1))
    peak = float(np.max(rms)) or 1.0
    audible = np.where(20.0 * np.log10(rms / peak + 1e-12) > rel_db)[0]
    end = len(x) if len(audible) == 0 else int((audible[-1] + 1) * win + keep_tail * fs)
    end = min(end, len(x))
    if max_dur is not None:
        end = min(end, int(max_dur * fs))
    return x[:end].copy()


def normalize(x, peak_db=-1.0):
    x = x - np.mean(x)
    peak = float(np.max(np.abs(x))) or 1.0
    return x / peak * (10.0 ** (peak_db / 20.0))


def write_wav(path, x):
    pcm = np.clip(np.round(normalize(x) * 32767.0), -32768, 32767).astype("<i2")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes(pcm.tobytes())


# --------------------------------------------------------------------------
# 炮声：炮口爆响 + 低频炮身 + 海面回响
# --------------------------------------------------------------------------

def cannon(seed=0):
    rng = np.random.default_rng(seed)
    dur = 1.62 + rng.uniform(-0.06, 0.10)
    n = int(dur * FS)
    t = np.arange(n) / FS

    # 1) 炮口爆响：极短、极亮，决定「开炮」那一下的冲击感
    crack = one_pole_hp(noise(n, rng), 1600.0)
    crack *= env(n, 0.0045, attack=0.0004)
    crack *= 0.85 + 0.3 * rng.random()

    # 2) 火药气团：宽频，衰减略慢一点，给爆响一层「肉」
    blast = band(noise(n, rng), 220.0, 2600.0)
    blast *= env(n, 0.045, attack=0.0006)
    blast *= 0.55

    # 3) 炮身低频：音高从 ~95Hz 快速掉到 ~42Hz，是「轰」而不是「啪」
    f_hi = 88.0 + rng.uniform(-10, 14)
    f_lo = 39.0 + rng.uniform(-3, 5)
    freq = f_lo + (f_hi - f_lo) * np.exp(-t / 0.085)
    phase = 2.0 * np.pi * np.cumsum(freq) / FS
    body = np.sin(phase) * env(n, 0.30 + rng.uniform(-0.04, 0.06), attack=0.003)
    body += 0.32 * np.sin(2.0 * phase) * env(n, 0.14)
    body += 0.12 * np.sin(3.0 * phase) * env(n, 0.07)
    body = np.tanh(body * 1.7) * 0.52

    # 4) 中频冲击：120~600Hz 的短噪声，贴着爆响
    mid = band(noise(n, rng), 120.0, 700.0)
    mid *= env(n, 0.16, attack=0.001)
    mid *= 0.42

    # 5) 水面轰隆：压到 150Hz 以下的噪声，慢慢散开
    #    注意别用整段布朗噪声——它能量几乎全在 2Hz 以下，只剩没用的次声
    rumble = band(noise(n, rng), 36.0, 155.0)
    rumble += 0.5 * one_pole_hp(one_pole_lp(brown(n, rng), 190.0), 40.0)
    rumble *= (1.0 - np.exp(-t / 0.06)) * np.exp(-t / 0.42) * 0.60

    # 6) 海面回响：两次更暗、更远的反射，制造开阔水域的距离感
    d1 = int((0.15 + rng.uniform(-0.02, 0.03)) * FS)
    d2 = int((0.37 + rng.uniform(-0.04, 0.05)) * FS)
    echo = np.zeros(n, dtype=np.float64)
    if d1 < n:
        echo[d1:] += one_pole_lp(blast, 900.0)[: n - d1] * 0.30
    if d2 < n:
        echo[d2:] += one_pole_lp(blast, 420.0)[: n - d2] * 0.16

    dry = crack + blast + body + mid + rumble + echo
    # 炮声混响给得少：水面反射为主，室内感会脏
    out = reverb(dry, wet=0.13, rt=0.85, rng=rng, dark=1600.0)
    out = one_pole_hp(trim(out, rel_db=-42.0, keep_tail=0.05, max_dur=1.75), 32.0)
    return fade(out, fade_in=0.0008, fade_out=0.06)


# --------------------------------------------------------------------------
# 弓弦 + 破风：火箭船 / 火箭兵放火矢
# --------------------------------------------------------------------------

def bow(seed=0, rocket=False):
    rng = np.random.default_rng(seed)
    dur = 0.62 if rocket else 0.50
    n = int(dur * FS)
    t = np.arange(n) / FS

    # 1) 弓弦释放：基频快速下滑 + 谐波组，像绷紧的弦被弹开
    f0_start = 205.0 + rng.uniform(-18, 22)
    glide = 0.93
    freq = f0_start * (1.0 - (1.0 - glide) * (1.0 - np.exp(-t / 0.035)))
    phase = 2.0 * np.pi * np.cumsum(freq) / FS
    string = np.zeros(n, dtype=np.float64)
    for k, (gain, tau) in enumerate(
            ((1.00, 0.085), (0.55, 0.055), (0.34, 0.036), (0.22, 0.024),
             (0.14, 0.017), (0.09, 0.012)), start=1):
        string += gain * np.sin(k * phase) * env(n, tau, attack=0.0008)
    string = np.tanh(string * 1.35) * 0.55

    # 2) 弓臂回弹：木头/筋的低中频闷响
    limb = band(noise(n, rng), 240.0, 950.0)
    limb *= env(n, 0.030, attack=0.0006) * 0.34

    # 3) 弦响的尖头
    snap = one_pole_hp(noise(n, rng), 2400.0)
    snap *= env(n, 0.0025, attack=0.0002) * 0.40

    # 4) 箭羽破风：中心频率从 900Hz 扫到 2500Hz，带一点羽片颤音
    lo = 700.0 + 900.0 * (1.0 - np.exp(-t / 0.10))
    hi = 1800.0 + 1400.0 * (1.0 - np.exp(-t / 0.10))
    whoosh = sweep_band(noise(n, rng), lo, hi)
    whoosh *= env(n, 0.115, attack=0.022) * 0.40
    flutter = 1.0 + 0.22 * np.sin(2.0 * np.pi * (36.0 + rng.uniform(-4, 6)) * t)
    whoosh *= flutter

    dry = string + limb + snap + whoosh

    if rocket:
        # 引信：高频嘶嘶 + 断续爆豆，火矢一离弦就在烧
        hiss = one_pole_hp(noise(n, rng), 3400.0)
        hiss *= (1.0 - np.exp(-t / 0.012)) * np.exp(-t / 0.34) * 0.20
        sparks = np.zeros(n, dtype=np.float64)
        for _ in range(int(26 * dur)):
            idx = int(rng.uniform(0.006, dur * 0.85) * FS)
            if idx < n - 200:
                sparks[idx: idx + 200] += (rng.uniform(0.3, 1.0)
                                           * env(200, 0.0016, attack=0.0002))
        sparks = one_pole_hp(sparks, 2600.0) * 0.18
        # 一点推进的闷响，避免火矢听起来只有「弓」
        fwoomp_f = 150.0 * np.exp(-t / 0.09) + 62.0
        fwoomp = np.sin(2.0 * np.pi * np.cumsum(fwoomp_f) / FS)
        fwoomp *= env(n, 0.12, attack=0.004) * 0.30
        dry = dry + hiss + sparks + fwoomp

    out = reverb(dry, wet=0.14, rt=0.45, rng=rng, dark=4200.0)
    out = one_pole_hp(trim(out, rel_db=-45.0, keep_tail=0.04,
                           max_dur=0.80 if rocket else 0.66), 110.0)
    return fade(out, fade_in=0.0008, fade_out=0.05)


# --------------------------------------------------------------------------
# 敌方抛弹：木头闷响 + 低音炮身 + 抛射破空
# 比自家的炮闷、低、短——听得出是「对面」在打，而且不是一样的炮。
# --------------------------------------------------------------------------

def enemy_cannon(seed=0):
    rng = np.random.default_rng(seed)
    dur = 1.10 + rng.uniform(-0.05, 0.10)
    n = int(dur * FS)
    t = np.arange(n) / FS

    # 1) 木架/桨架被后坐力撞一下：中低频短促闷响，没有炮口那种尖响
    clack = band(noise(n, rng), 320.0, 1200.0)
    clack *= env(n, 0.020, attack=0.0005) * 0.55

    # 2) 炮身：从 ~70Hz 掉到 ~32Hz，比自家炮更低更钝
    f_hi = 70.0 + rng.uniform(-6, 9)
    f_lo = 32.0 + rng.uniform(-2, 4)
    freq = f_lo + (f_hi - f_lo) * np.exp(-t / 0.10)
    phase = 2.0 * np.pi * np.cumsum(freq) / FS
    body = np.sin(phase) * env(n, 0.24, attack=0.004)
    body += 0.28 * np.sin(2.0 * phase) * env(n, 0.11)
    body = np.tanh(body * 1.9) * 0.55

    # 3) 火药气团：压得很低，只有「嘭」没有「啪」
    blast = one_pole_lp(noise(n, rng), 900.0)
    blast *= env(n, 0.075, attack=0.001) * 0.42

    # 4) 弹丸离船：一段上行的破空声，把「抛出去」这件事说明白
    lo = 300.0 + 260.0 * (1.0 - np.exp(-t / 0.12))
    hi = 900.0 + 700.0 * (1.0 - np.exp(-t / 0.12))
    whoosh = sweep_band(noise(n, rng), lo, hi)
    whoosh *= env(n, 0.26, attack=0.05) * 0.34

    # 5) 一点余震
    rumble = band(noise(n, rng), 30.0, 110.0)
    rumble *= (1.0 - np.exp(-t / 0.05)) * np.exp(-t / 0.30) * 0.45

    dry = clack + body + blast + whoosh + rumble
    out = reverb(dry, wet=0.12, rt=0.75, rng=rng, dark=1400.0)
    out = one_pole_hp(trim(out, rel_db=-42.0, keep_tail=0.05, max_dur=1.35), 30.0)
    return fade(out, fade_in=0.0008, fade_out=0.06)


# --------------------------------------------------------------------------
# 预览图：波形 + 对数频谱，方便肉眼检查有没有削波/空洞
# --------------------------------------------------------------------------

def preview(items, path):
    from PIL import Image, ImageDraw

    cell_w, wave_h, spec_h = 620, 90, 200
    rows = len(items)
    img = Image.new("RGB", (cell_w, rows * (wave_h + spec_h + 22)), (18, 18, 20))
    draw = ImageDraw.Draw(img)

    for row, (name, x) in enumerate(items):
        top = row * (wave_h + spec_h + 22)
        draw.text((6, top + 3), name, fill=(220, 220, 210))

        # 包络（dB 刻度，看得到衰减形状）
        y0 = top + 18
        step = max(1, len(x) // cell_w)
        peak_all = float(np.max(np.abs(x))) or 1.0
        for px in range(cell_w):
            seg = x[px * step: (px + 1) * step]
            if len(seg) == 0:
                continue
            p = float(np.max(np.abs(seg))) / peak_all
            level = np.clip((20 * np.log10(p + 1e-6) + 60.0) / 60.0, 0.0, 1.0)
            half = level * (wave_h / 2 - 2)
            draw.line([(px, y0 + wave_h / 2 - half),
                       (px, y0 + wave_h / 2 + half)],
                      fill=(110, 205, 165))

        # 频谱
        frame, hop = 1024, 256
        frames = max(1, (len(x) - frame) // hop + 1)
        spec = np.zeros((frame // 2 + 1, frames))
        win = np.hanning(frame)
        for i in range(frames):
            seg = x[i * hop: i * hop + frame] * win
            spec[:, i] = np.abs(np.fft.rfft(seg))
        spec = 20 * np.log10(spec + 1e-9)
        spec = np.clip((spec - spec.max() + 70.0) / 70.0, 0.0, 1.0)
        spec = spec[::-1]  # 低频放下面
        ys = (np.linspace(0, spec.shape[0] - 1, spec_h)).astype(int)
        xs = (np.linspace(0, spec.shape[1] - 1, cell_w)).astype(int)
        small = spec[np.ix_(ys, xs)]
        rgb = (np.stack([small ** 1.3, small ** 0.8, small ** 2.0], axis=-1) * 255)
        img.paste(Image.fromarray(rgb.astype(np.uint8)), (0, y0 + wave_h))

    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", action="store_true")
    args = ap.parse_args()

    jobs = []
    for i in range(1, 4):
        jobs.append((f"cannon_{i}.wav", cannon(seed=100 + i)))
    for i in range(1, 4):
        jobs.append((f"rocket_{i}.wav", bow(seed=200 + i, rocket=True)))
    for i in range(1, 3):
        jobs.append((f"bow_{i}.wav", bow(seed=300 + i, rocket=False)))
    for i in range(1, 3):
        jobs.append((f"enemy_cannon_{i}.wav", enemy_cannon(seed=400 + i)))

    built = []
    for name, x in jobs:
        path = os.path.join(OUT_DIR, name)
        write_wav(path, x)
        dur = len(x) / FS
        peak = float(np.max(np.abs(normalize(x))))
        rms = float(np.sqrt(np.mean(normalize(x) ** 2)))
        print(f"{name:14s} {dur:5.2f}s  peak {20*np.log10(peak):6.2f} dBFS  "
              f"rms {20*np.log10(rms):6.2f} dBFS")
        built.append((name, normalize(x)))

    if args.preview:
        path = preview(built, os.path.join(ROOT, "tools", "_sfx_preview.png"))
        print("preview:", path)


if __name__ == "__main__":
    main()
