#!/usr/bin/env python3
"""Som do prólogo: locutor no rádio e trilha -> assets/sons/prologo.ogg. Uso: python3 ferramentas/gerar_prologo.py
Os tempos vêm de config/prologo.cfg; a voz, de ferramentas/voz/ (gerar_voz.py). Precisa do ffmpeg."""
import subprocess
import wave
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve, resample_poly

from sintese import FS, SAIDA, banda, batida, corda, rng, roteiro, ruido

R = roteiro()
C, FALAS = R["cortes"], R["falas"]
DUR = C["fim"] + 5.5
N = int(DUR * FS)
t = np.arange(N) / FS
VOZ = Path(__file__).resolve().parent / "voz"
NOTAS = {n: i for i, n in enumerate(("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "Bb", "B"))}


def hz(nome):
    return 440.0 * 2 ** ((NOTAS[nome[:-1]] - 9) / 12 + int(nome[-1]) - 4)


def somar(pista, x, ini, vol=1.0, lado=0.5):
    j = int(ini * FS)
    x = x[:max(0, N - j)] * vol
    pista[j:j + len(x)] += np.outer(x, (np.cos(lado * np.pi / 2), np.sin(lado * np.pi / 2))) * 1.4142


def curva(*pontos):
    return np.interp(t, [p[0] for p in pontos], [p[1] for p in pontos])


# ---------------------------------------------------------------- locutor

def ler(nome):
    with wave.open(str(VOZ / f"{nome}.wav")) as w:
        fs = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1) / 32768.0
    return resample_poly(x, FS, fs)


seca = np.zeros(N)
fala = np.zeros(N)
for nome, (ini, _, _) in FALAS.items():
    x = ler(nome)
    j = int(ini * FS)
    seca[j:j + len(x)] += x
    fala[j:j + len(x)] = 1.0
janela = np.hanning(int(0.35 * FS))
fala = fftconvolve(fala, janela / janela.sum(), "same")
# Rádio AM: sem grave nem agudo, apertado, e com o chiado que sobe quando ninguém fala.
am = np.tanh(banda(seca, 320, 3300, 3) * 7.0) * 0.5
chiado = banda(ruido(DUR), 500, 5200)
chiado = chiado[:N] / np.abs(chiado).max()
no_ar = curva((0, 0), (0.15, 1), (C["roda"], 1), (C["roda"] + 1.2, 0))
estalos = np.zeros(N)
for ini in rng.uniform(0, C["roda"], 90):
    e = batida(rng.uniform(900, 2600), 2, 0.03, 1.0) * rng.uniform(0.1, 0.7)
    estalos[int(ini * FS):int(ini * FS) + len(e)] += e[:N - int(ini * FS)]
# Procurando a estação: apito que desce enquanto o chiado abre.
apito = np.sin(2 * np.pi * np.cumsum(curva((0, 2600), (0.5, 900), (0.9, 1700), (1.5, 420), (1.9, 1000))) / FS)
apito *= curva((0, 0), (0.2, 0.5), (0.55, 0.1), (0.9, 0.45), (1.5, 0.25), (1.9, 0)) * 0.10
busca = curva((0, 0.55), (1.7, 0.45), (2.2, 0.10))
radio = am + (chiado * busca * (1.0 - 0.55 * fala) + estalos * 0.05 + apito) * no_ar
# Vinheta da rádio: três notas antes da primeira fala.
for k, n in enumerate(("D5", "F#5", "A5")):
    v = batida(hz(n), 60, 0.7, 0.0) * 0.14
    j = int((1.72 + k * 0.17) * FS)
    radio[j:j + len(v)] += banda(v, 320, 3300)
# A última frase já não sai do rádio: é o jogo falando.
f = curva((C["chegada"], 0), (C["chegada"] + 0.5, 1))
perto = np.tanh(banda(seca, 75, 9000) * 2.2) * 0.85
voz = radio * (1 - f) + perto * f

# ---------------------------------------------------------------- trilha

grave, pads, viola, bate = (np.zeros((N, 2)) for _ in range(4))


def pancada(ini, vol, f=44.0):
    tt = np.arange(int(3.2 * FS)) / FS
    x = np.sin(2 * np.pi * (f * tt + 1.8 * (1 - np.exp(-tt * 15)))) * np.exp(-tt * 1.9) * np.minimum(1, tt / 0.004)
    x += banda(ruido(3.2), 60, 700)[:len(tt)] * np.exp(-tt * 7) * 0.9
    somar(grave, x, ini, vol)


def fole(notas, ini, dur, vol, sobe=0.4, brilho=1.0):
    """Palheta de sanfona: harmônicos ímpares fortes e duas afinações que batem."""
    tt = np.arange(int((dur + 0.5) * FS)) / FS
    env = np.minimum(1, tt / sobe) * np.clip((dur + 0.5 - tt) / 0.5, 0, 1)
    for i, n in enumerate(notas):
        for d, lado in ((0.9985, 0.25), (1.0022, 0.75)):
            w = 2 * np.pi * hz(n) * d * tt + rng.uniform(0, 6)
            x = sum(np.sin(h * w) * a for h, a in ((1, 1), (2, 0.45 * brilho), (3, 0.4 * brilho), (4, 0.14 * brilho), (5, 0.16 * brilho), (7, 0.06 * brilho)))
            somar(pads, x * env * (1 + 0.05 * np.sin(2 * np.pi * 5.2 * tt)), ini, vol / len(notas), lado)


def dedilha(nome, ini, vol, dur=2.6):
    """Par de cordas da viola caipira: uníssono nas agudas, oitava nas graves."""
    f = hz(nome)
    somar(viola, corda(f, dur), ini, vol, 0.40)
    dobra = 2.004 if f < 200 else 1.0025
    somar(viola, corda(f * dobra, dur), ini + 0.011, vol * (0.55 if f < 200 else 0.8), 0.62)


# 1. A serra debaixo d'água: bordão em ré menor, um baque em cada corte e a viola pingando.
bordao = sum(np.sin(2 * np.pi * hz(n) * t * d + p) * a for n, d, p, a in
             (("D2", 1.0, 0, 1.0), ("D2", 1.004, 1, 0.8), ("A2", 1.0, 2, 0.45), ("D3", 0.997, 3, 0.35), ("F3", 1.002, 4, 0.16)))
bordao *= curva((0, 0), (3, 0.5), (C["cidade"], 0.9), (C["cabine"], 0.5), (C["vau"], 0)) * (0.8 + 0.2 * np.sin(2 * np.pi * 0.11 * t)) * 0.16
grave += bordao[:, None]
for nome, vol in (("torre", 0.35), ("ponte", 0.7), ("barreira", 0.75), ("brejao", 0.85), ("cidade", 0.4)):
    pancada(C[nome], vol)
for corte, notas in (("torre", ("D4", "A4", "F4")), ("ponte", ("Bb3", "F4", "D5")), ("barreira", ("G3", "D4", "Bb4")),
                     ("brejao", ("A3", "E4", "C#5")), ("cidade", ("D4", "F4", "A4", "D5"))):
    for k, n in enumerate(notas):
        dedilha(n, C[corte] + 0.05 + k * 0.19, 0.42 - 0.05 * k, 3.6)
fole(("D3", "A3", "F4"), C["cidade"], C["cabine"] - C["cidade"], 0.10, 2.2, 0.6)

# 2. O caminhão entra e a toada anda: baião a 80, um compasso de dois tempos a cada 1,5 s. Os cortes caem no compasso.
COMPASSO, SEMI = 1.5, 1.5 / 8
ACORDES = {"Dm": ("D3", "A3", "D4", "F4", "A4"), "F": ("F3", "A3", "C4", "F4", "A4"), "C": ("C3", "G3", "C4", "E4", "G4"),
           "G": ("G2", "G3", "B3", "D4", "G4"), "Bb": ("Bb2", "F3", "Bb3", "D4", "F4"), "A": ("A2", "E3", "A3", "C#4", "E4"),
           "D": ("D3", "A3", "D4", "F#4", "A4"), "Bm": ("B2", "F#3", "B3", "D4", "F#4")}
HARMONIA = (["Dm", "Dm", "Bb", "C", "Dm"] + ["Dm", "F", "C", "G"] + ["Bb", "C", "Dm", "A"] + ["D", "D", "G", "A", "Bm", "A"])
assert abs(C["cabine"] + len(HARMONIA) * COMPASSO - C["titulo"]) < 0.01, "a trilha tem de fechar no título"
for i, nome in enumerate(HARMONIA):
    ini = C["cabine"] + i * COMPASSO
    ac = ACORDES[nome]
    forca = (0.55 if i < 5 else 0.8 if i < 9 else 1.0)
    for k, q in enumerate((1, 3, 2, 4, 3, 2, 4, 3)):
        dedilha(ac[q], ini + k * SEMI + rng.normal(0, 0.004), forca * (0.40 if k in (0, 3, 6) else 0.27), 1.5)
    baixo = hz(ac[0]) / 2
    for k, v in ((0, 1.0), (3, 0.7), (6, 0.55)):
        tt = np.arange(int(0.7 * FS)) / FS
        x = (np.sin(2 * np.pi * baixo * tt) + 0.35 * np.sin(4 * np.pi * baixo * tt)) * np.exp(-tt * 4.5) * np.minimum(1, tt / 0.006)
        somar(grave, x, ini + k * SEMI, 0.30 * forca * v)
    if i >= 5:  # zabumba e bacalhau
        for k, v in ((0, 0.8), (3, 0.65)):
            somar(bate, batida(62, 5, 0.4, 0.7), ini + k * SEMI, 0.42 * forca * v)
        somar(bate, banda(ruido(0.09), 900, 5000) * np.linspace(1, 0, int(0.09 * FS)) ** 2, ini + 6 * SEMI, 0.30 * forca, 0.45)
    if i >= 9:  # triângulo
        for k in range(8):
            aberto = k % 4 == 2
            x = batida(3900, 260 if aberto else 40, 0.5 if aberto else 0.08, 0.1)
            somar(bate, x, ini + k * SEMI, 0.060 if aberto else 0.032, 0.7)
    fole(ac[1:4], ini, COMPASSO, (0.05 if i < 5 else 0.09 if i < 13 else 0.20), 0.12)
pancada(C["vau"], 0.6)
pancada(C["roda"], 0.75)
pancada(C["chegada"], 0.9)
# 3. O sol abre: a sanfona canta em ré maior.
A = C["chegada"]
MELODIA = [(0, "A4", 2), (2, "D5", 2), (4, "F#5", 3), (7, "E5", 1), (8, "D5", 2), (10, "A4", 6),
           (16, "B4", 2), (18, "D5", 2), (20, "G5", 3), (23, "F#5", 1), (24, "E5", 4), (28, "C#5", 4),
           (32, "D5", 2), (34, "F#5", 2), (36, "B5", 4), (40, "A5", 3), (43, "G5", 1), (44, "E5", 4)]
for pos, n, dur in MELODIA:
    fole((n,), A + pos * SEMI, dur * SEMI - 0.05, 0.16, 0.05, 1.2)
    dedilha(n, A + pos * SEMI, 0.45, 2.4)
# 4. O nome na tela.
T = C["titulo"]
pancada(T, 1.5, 36.7)
for k, n in enumerate(("D3", "A3", "D4", "F#4", "A4", "D5")):
    dedilha(n, T + k * 0.045, 0.8, 6.5)
fole(("D3", "A3", "D4", "F#4"), T, 3.6, 0.22, 0.03)
for k, n in enumerate(("A4", "F#4", "E4", "D4")):
    dedilha(n, C["fim"] + k * 0.42, 0.34, 4.0)
dedilha("D3", C["fim"] + 1.68, 0.5, 4.0)

sala = np.random.default_rng(9).standard_normal((int(2.4 * FS), 2)) * np.exp(-np.arange(int(2.4 * FS)) / FS * 2.8)[:, None]
trilha = viola * 0.9 + pads + bate + grave
for canal in range(2):
    molhado = fftconvolve(viola[:, canal] + pads[:, canal] * 0.7 + bate[:, canal] * 0.4, banda(sala[:, canal], 200, 5200))[:N]
    trilha[:, canal] += molhado / (np.abs(molhado).max() + 1e-9) * 0.30
# A música abaixa para o locutor, e mais ainda na última frase, que cai no trecho mais cheio.
trilha *= (1.0 - (0.60 + 0.22 * f) * fala)[:, None]
mix = trilha * 0.62 + voz[:, None] * 0.74
mix *= curva((0, 1), (DUR - 2.0, 1), (DUR, 0))[:, None]
mix = np.tanh(mix * 1.15)
mix = mix / np.abs(mix).max() * 0.88
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(FS), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "6",
                "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(SAIDA / "prologo.ogg")],
               input=mix.astype("<f4").tobytes(), check=True)
for nome, ini in C.items():
    k = slice(int(ini * FS), int((ini + 4) * FS))
    db = [20 * np.log10(np.sqrt((x[k] ** 2).mean()) + 1e-9) for x in (mix, trilha * 0.62, voz[:, None] * 0.74)]
    print(f"{nome:9s} {ini:5.1f} s  mistura {db[0]:5.1f} dB  trilha {db[1]:5.1f}  voz {db[2]:5.1f}")
print(f"{DUR:.1f} s, {(SAIDA / 'prologo.ogg').stat().st_size // 1024} KB")
