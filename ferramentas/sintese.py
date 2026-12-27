#!/usr/bin/env python3
"""Peças de síntese usadas por gerar_sons.py, gerar_prologo.py e montar_trailer.py."""
import json
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, resample_poly, sosfilt

FS = 32000
SAIDA = Path(__file__).resolve().parent.parent / "assets/sons"
VOZ = Path(__file__).resolve().parent / "voz"
SAIDA.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(3)


def gravar(nome, x, pico=0.85):
    x = np.asarray(x, float)
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * pico
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(FS)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def banda(x, a, b, ordem=2):
    if a <= 0:
        s = butter(ordem, b, "low", fs=FS, output="sos")
    elif b >= FS / 2:
        s = butter(ordem, a, "high", fs=FS, output="sos")
    else:
        s = butter(ordem, (a, b), "band", fs=FS, output="sos")
    return sosfilt(s, x)


def laco(x, cruz=0.25):
    """Emenda o fim no começo com potência constante."""
    n = int(cruz * FS)
    r = np.sqrt(np.linspace(0, 1, n))
    y = x[:-n].copy()
    y[:n] = y[:n] * r + x[-n:] * r[::-1]
    return y


def ressoa(f, q, dur):
    t = np.arange(int(dur * FS)) / FS
    return np.sin(2 * np.pi * f * t) * np.exp(-np.pi * f / q * t)


def ruido(d):
    return rng.standard_normal(int(d * FS))


def batida(f, q, d, sujo=0.3):
    y = sum(a * np.pad(ressoa(f * m, q, d), (0, 0)) for m, a in ((1, 1), (1.7, 0.5), (2.9, 0.25)))
    m = int(0.012 * FS)
    y[:m] += sujo * ruido(0.012)[:m] * np.linspace(1, 0, m)
    return y


def abrir(nome):
    with wave.open(str(SAIDA / f"{nome}.wav")) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0


def corda(f, dur, brilho=0.5, dedo=0.17):
    """Corda dedilhada (Karplus-Strong): ruído que gira numa linha de atraso e vai ficando macio."""
    n, p = int(dur * FS), FS / f
    m = int(p)
    x = np.zeros(n)
    x[:m] = rng.uniform(-1, 1, m)
    k = max(1, int(dedo * m))  # beliscada longe do cavalete: corta parte dos harmônicos
    x[k:m + k] -= 0.8 * x[:m]
    frac = p - m
    # Laço: atraso fracionário + média de vizinhos = um filtro recursivo só.
    a = np.zeros(m + 3)
    a[0] = 1.0
    g = 0.5 ** (1.0 / (f * 1.5 * (220 / f) ** 0.4))
    b0, b1 = 0.5 + 0.5 * brilho, 0.5 - 0.5 * brilho
    for d, c in ((m, (1 - frac) * b0), (m + 1, frac * b0 + (1 - frac) * b1), (m + 2, frac * b1)):
        a[d] -= g * c
    y = lfilter([1.0], a, x)
    return y * np.minimum(1, np.arange(n) / 40.0) * np.interp(np.arange(n), [0, n * 0.8, n], [1, 1, 0])


def viola(notas, dur):
    """Viola caipira: cada ordem é um par, em uníssono nas agudas e em oitava nas graves."""
    y = np.zeros((int(dur * FS), 2))
    for ini, f, vol in notas:
        for fator, v, lado, atraso in ((1.0, 1.0, 0.42, 0.0), (2.004 if f < 200 else 1.0025, 0.55 if f < 200 else 0.8, 0.60, 0.011)):
            c = corda(f * fator, dur - ini - atraso) * vol * v
            j = int((ini + atraso) * FS)
            c = c[:len(y) - j]
            y[j:j + len(c)] += np.outer(c, (np.cos(lado * np.pi / 2), np.sin(lado * np.pi / 2)))
    return y


def roteiro():
    """Tempos e falas de config/prologo.cfg: {"cortes": {nome: s}, "falas": {nome: [s, legenda, falado]}}."""
    d, secao = {}, ""
    for linha in (SAIDA.parent.parent / "config/prologo.cfg").read_text(encoding="utf-8").splitlines():
        linha = linha.strip()
        if linha.startswith("["):
            secao = linha.strip("[]")
            d[secao] = {}
        elif linha and not linha.startswith(";"):
            nome, valor = linha.split("=", 1)
            d[secao][nome] = json.loads(valor)
    return d


# ---------------------------------------------------------------- instrumentos das trilhas (prólogo e trailer)

NOTAS = {n: i for i, n in enumerate(("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "Bb", "B"))}


def hz(nome):
    return 440.0 * 2 ** ((NOTAS[nome[:-1]] - 9) / 12 + int(nome[-1]) - 4)


def somar(pista, x, ini, vol=1.0, lado=0.5):
    """Soma um som mono na pista estéreo, a `ini` segundos; lado 0 = esquerda, 1 = direita."""
    j = int(ini * FS)
    x = x[:max(0, len(pista) - j)] * vol
    pista[j:j + len(x)] += np.outer(x, (np.cos(lado * np.pi / 2), np.sin(lado * np.pi / 2))) * 1.4142


def pancada(pista, ini, vol, f=44.0):
    """Baque grave de corte."""
    tt = np.arange(int(3.2 * FS)) / FS
    x = np.sin(2 * np.pi * (f * tt + 1.8 * (1 - np.exp(-tt * 15)))) * np.exp(-tt * 1.9) * np.minimum(1, tt / 0.004)
    x += banda(ruido(3.2), 60, 700)[:len(tt)] * np.exp(-tt * 7) * 0.9
    somar(pista, x, ini, vol)


def fole(pista, notas, ini, dur, vol, sobe=0.4, brilho=1.0):
    """Palheta de sanfona: harmônicos ímpares fortes e duas afinações que batem."""
    tt = np.arange(int((dur + 0.5) * FS)) / FS
    env = np.minimum(1, tt / sobe) * np.clip((dur + 0.5 - tt) / 0.5, 0, 1)
    for i, n in enumerate(notas):
        for d, lado in ((0.9985, 0.25), (1.0022, 0.75)):
            w = 2 * np.pi * hz(n) * d * tt + rng.uniform(0, 6)
            x = sum(np.sin(h * w) * a for h, a in ((1, 1), (2, 0.45 * brilho), (3, 0.4 * brilho), (4, 0.14 * brilho), (5, 0.16 * brilho), (7, 0.06 * brilho)))
            somar(pista, x * env * (1 + 0.05 * np.sin(2 * np.pi * 5.2 * tt)), ini, vol / len(notas), lado)


def dedilha(pista, nome, ini, vol, dur=2.6):
    """Par de cordas da viola caipira: uníssono nas agudas, oitava nas graves."""
    f = hz(nome)
    somar(pista, corda(f, dur), ini, vol, 0.40)
    dobra = 2.004 if f < 200 else 1.0025
    somar(pista, corda(f * dobra, dur), ini + 0.011, vol * (0.55 if f < 200 else 0.8), 0.62)


def ler_voz(nome):
    """Fala gravada por gerar_voz.py, na taxa do projeto."""
    with wave.open(str(VOZ / f"{nome}.wav")) as w:
        fs = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1) / 32768.0
    return resample_poly(x, FS, fs)
