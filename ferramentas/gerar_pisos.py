#!/usr/bin/env python3
"""Texturas PBR dos pisos, geradas do zero e sem emenda. Uso: python3 ferramentas/gerar_pisos.py
Saída em assets/texturas/pisos/: <piso>_cor.png (RGB + altura no alfa) e
<piso>_det.png (normal X, normal Y, rugosidade, oclusão)."""
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N = 1024
SAIDA = Path(__file__).resolve().parent.parent / "assets/texturas/pisos"
Y, X = np.mgrid[0:N, 0:N] / N


def norm(a):
    lo, hi = np.percentile(a, (0.5, 99.5))
    return np.clip((a - lo) / (hi - lo), 0, 1)


def espectro(rng, beta, f0=1.0, f1=1e9, anis=(1, 1)):
    """Ruído periódico com espectro 1/f^beta entre f0 e f1 ciclos por textura."""
    fy, fx = np.meshgrid(np.fft.fftfreq(N, 1 / N), np.fft.fftfreq(N, 1 / N), indexing="ij")
    f = np.hypot(fx * anis[0], fy * anis[1])
    f[0, 0] = 1
    amp = f ** -beta * (1 - np.exp(-(f / f0) ** 4)) * np.exp(-(f / f1) ** 2)
    amp[0, 0] = 0
    z = np.fft.fft2(rng.standard_normal((N, N))) * amp
    r = np.real(np.fft.ifft2(z))
    return r / r.std()


def celulas(rng, n, k=3, torce=None):
    p = rng.random((n, 2))
    q = np.column_stack([X.ravel(), Y.ravel()])
    if torce is not None:
        q = (q + torce) % 1.0
    d, i = cKDTree(p, boxsize=1.0).query(q, k=k)
    return d.reshape(N, N, k) * math.sqrt(n), i.reshape(N, N, k)


def seixos(rng, n, rmin, rmax, forma=3.0):
    """Pedrinhas embutidas: altura 0..1, índice de cada uma e máscara."""
    p, r = rng.random((n, 2)), rmin + (rmax - rmin) * rng.random(n) ** forma
    ang, exc = rng.random(n) * np.pi, rng.uniform(0.6, 1.0, n)
    q = np.column_stack([X.ravel(), Y.ravel()])
    _, i = cKDTree(p, boxsize=1.0).query(q, k=5)
    melhor, quem = np.zeros(N * N), np.zeros(N * N, int)
    for j in range(5):
        c = i[:, j]
        d = (q - p[c] + 0.5) % 1.0 - 0.5
        u = d[:, 0] * np.cos(ang[c]) + d[:, 1] * np.sin(ang[c])
        v = (-d[:, 0] * np.sin(ang[c]) + d[:, 1] * np.cos(ang[c])) / exc[c]
        h = np.sqrt(np.clip(1 - (u * u + v * v) / r[c] ** 2, 0, 1)) * (0.4 + 0.6 * r[c] / rmax)
        m = h > melhor
        melhor[m], quem[m] = h[m], c[m]
    return melhor.reshape(N, N), quem.reshape(N, N)


def mistura(cores, t):
    cores = np.array(cores, float) / 255
    t = np.clip(t, 0, 1) * (len(cores) - 1)
    i = np.minimum(t.astype(int), len(cores) - 2)
    f = (t - i)[..., None]
    return cores[i] * (1 - f) + cores[i + 1] * f


def salvar(nome, cor, h, rug, forca, tam_m):
    h = norm(h)
    px = tam_m / N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca / (2 * px)
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca / (2 * px)
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    ao = np.ones_like(h)
    for s in (3, 9, 27):
        ao -= np.clip(gaussian_filter(h, s, mode="wrap") - h, 0, 1) * 0.95
    ao = np.clip(ao, 0.15, 1)
    SAIDA.mkdir(parents=True, exist_ok=True)
    c = np.dstack([np.clip(cor, 0, 1), h])
    d = np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, np.clip(rug, 0, 1), ao])
    for suf, a in (("cor", c), ("det", d)):
        Image.fromarray((a * 255 + 0.5).astype("u1")).save(SAIDA / f"{nome}_{suf}.png")


def terra():
    g = np.random.default_rng(1)
    grande, medio, fino = espectro(g, 1.5, 2, 30), espectro(g, 1.1, 8, 160), espectro(g, 0.35, 60, 420)
    s, q = seixos(g, 2600, 0.003, 0.017, 5)
    d, _ = celulas(g, 110, 2, np.column_stack([espectro(g, 1.6, 2, 40).ravel(), espectro(g, 1.6, 2, 40).ravel()]) * 0.012)
    racha = np.exp(-((d[..., 1] - d[..., 0]) / 0.05) ** 2) * (espectro(g, 1.4, 1, 6) > 0.35)
    torrao = np.maximum(0, medio) ** 1.4
    h = 0.55 * grande + 0.42 * torrao + 0.12 * fino + 2.0 * s - 0.9 * racha
    cor = mistura([(92, 40, 22), (134, 62, 34), (163, 84, 48), (184, 108, 68)], norm(0.6 * grande + 0.6 * medio + 0.35 * fino))
    tom = g.random(2600)[q][..., None]
    pedra = np.array([[0.52, 0.36, 0.27]]) * (0.7 + 0.6 * tom)
    m = np.clip(s * 5, 0, 1)[..., None]
    cor = cor * (1 - m) + pedra * m
    cor *= (1 - 0.45 * racha)[..., None]
    salvar("terra", cor, h, 0.88 - 0.12 * m[..., 0] + 0.04 * fino, 0.030, 2.6)


def lama():
    g = np.random.default_rng(2)
    a, b = espectro(g, 1.9, 2, 14), espectro(g, 1.6, 6, 60)
    bolo = np.abs(espectro(g, 1.7, 4, 40))
    # Barro revirado: cristas arredondadas com vales lisos.
    h = 0.8 * a + 0.55 * b - 0.6 * np.exp(-(bolo / 0.22) ** 2) + 0.10 * espectro(g, 0.7, 40, 260)
    s, _ = seixos(g, 420, 0.004, 0.014, 4)
    h = h + 0.7 * s
    cor = mistura([(44, 20, 11), (70, 32, 17), (98, 48, 27), (122, 66, 40)], norm(0.8 * h + 0.35 * espectro(g, 1.1, 5, 200)))
    salvar("lama", cor, h, 0.52 + 0.18 * norm(h) + 0.05 * espectro(g, 0.5, 40, 300), 0.060, 2.4)


def pedra():
    g = np.random.default_rng(3)
    w = np.column_stack([espectro(g, 1.7, 2, 30).ravel(), espectro(g, 1.7, 2, 30).ravel()]) * 0.02
    d, i = celulas(g, 26, 3, w)
    fresta = np.exp(-((d[..., 1] - d[..., 0]) / 0.035) ** 2)
    bloco = g.random(26)[i[..., 0]]
    med, fino = espectro(g, 1.3, 4, 120), espectro(g, 0.4, 60, 450)
    h = 0.9 * bloco + 0.5 * med + 0.10 * fino - 1.5 * fresta + 0.35 * espectro(g, 1.8, 1, 10)
    cor = mistura([(74, 68, 62), (112, 104, 94), (142, 134, 121), (171, 160, 142)], norm(0.6 * med + 0.5 * fino + 0.5 * bloco))
    sal = espectro(g, 0.0, 150, 480)
    cor = cor * (1 + 0.10 * np.clip(sal, -2, 2)[..., None])
    ferro = np.clip(espectro(g, 1.5, 2, 20) - 0.6, 0, 1)[..., None]
    cor = cor * (1 - 0.6 * ferro) + np.array([0.42, 0.22, 0.12]) * 0.6 * ferro
    cor *= (1 - 0.6 * fresta)[..., None]
    salvar("pedra", cor, h, 0.72 + 0.10 * norm(fino), 0.085, 3.0)


def asfalto():
    g = np.random.default_rng(4)
    s, q = seixos(g, 26000, 0.0022, 0.0052, 1)
    med = espectro(g, 1.2, 3, 60)
    d, _ = celulas(g, 15, 2, np.column_stack([espectro(g, 1.5, 2, 60).ravel(), espectro(g, 1.5, 2, 60).ravel()]) * 0.02)
    racha = np.exp(-((d[..., 1] - d[..., 0]) / 0.012) ** 2) * np.clip(espectro(g, 1.6, 1, 6) - 0.2, 0, 1)
    h = 1.0 * s + 0.25 * med - 2.2 * racha + 0.12 * espectro(g, 0.3, 80, 480)
    tom = g.random(26000)[q]
    v = 0.17 + 0.06 * norm(med) + s * (0.05 + 0.16 * tom)
    cor = np.dstack([v * 1.03, v, v * 0.95]) * (1 - 0.7 * racha)[..., None]
    salvar("asfalto", cor, h, 0.80 - 0.08 * norm(med), 0.011, 2.2)


def grama():
    g = np.random.default_rng(5)
    E = 2
    base = norm(espectro(g, 1.3, 4, 120))
    im = Image.fromarray((mistura([(46, 28, 16), (84, 52, 30), (104, 70, 40)], base) * 255).astype("u1")).resize((N * E, N * E))
    alt = Image.fromarray((base * 60).astype("u1")).resize((N * E, N * E))
    di, da = ImageDraw.Draw(im), ImageDraw.Draw(alt)
    cores = [(74, 88, 34), (92, 106, 42), (58, 74, 28), (122, 118, 58), (148, 126, 74), (106, 78, 44)]
    pesos = [0.31, 0.28, 0.24, 0.09, 0.05, 0.03]
    total = 21000
    for k in range(total):
        x, y, a = *g.random(2) * N * E, g.random() * math.tau
        L, w = g.uniform(28, 85) * E, g.uniform(1.6, 3.6) * E
        z = int(70 + 185 * k / total)
        c = cores[g.choice(6, p=pesos)]
        f = g.uniform(0.7, 1.15) * (0.45 + 0.6 * k / total)
        cor = tuple(int(min(255, v * f)) for v in c)
        dobra = g.uniform(-0.5, 0.5)
        pts = [(x + math.cos(a + dobra * t) * L * t, y + math.sin(a + dobra * t) * L * t) for t in (0, 0.35, 0.7, 1)]
        for ox in (-N * E, 0, N * E):
            for oy in (-N * E, 0, N * E):
                if -90 * E < x + ox < N * E + 90 * E and -90 * E < y + oy < N * E + 90 * E:
                    for j in range(3):
                        seg = [(pts[j][0] + ox, pts[j][1] + oy), (pts[j + 1][0] + ox, pts[j + 1][1] + oy)]
                        lw = max(1, int(w * (1 - j * 0.3)))
                        di.line(seg, fill=cor, width=lw)
                        da.line(seg, fill=z, width=lw)
    cor = np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255
    h = np.asarray(alt.resize((N, N), Image.LANCZOS), float) / 255
    salvar("grama", cor * (0.88 + 0.12 * espectro(g, 1.4, 1, 8))[..., None], h, 0.82 + 0.05 * base, 0.028, 2.2)


if __name__ == "__main__":
    fila = [f for f in (terra, lama, pedra, asfalto, grama) if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]]
    with ProcessPoolExecutor(3) as ex:
        for f, r in [(f, ex.submit(f)) for f in fila]:
            r.result()
            print("ok", f.__name__)
