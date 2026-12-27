#!/usr/bin/env python3
"""Peças de síntese usadas por gerar_sons.py e gerar_prologo.py."""
import json
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

FS = 32000
SAIDA = Path(__file__).resolve().parent.parent / "assets/sons"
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
