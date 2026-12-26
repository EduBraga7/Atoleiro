#!/usr/bin/env python3
"""Pinturas próprias: filete da carroceria, nuvem de partícula, capim/folhas e ícone.
Uso: python3 ferramentas/gerar_pinturas.py"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy.ndimage import gaussian_filter, zoom

RAIZ = Path(__file__).resolve().parent.parent / "assets"
TEX = RAIZ / "texturas"
TEX.mkdir(exist_ok=True)
rng = np.random.default_rng(11)

CREME, AZUL, VERM, AMAR, VERDE, PRETO = (222, 205, 160), (28, 74, 98), (158, 38, 26), (222, 160, 48), (62, 104, 62), (34, 28, 24)


def ruido(w, h, cel, oit=4):
    t, a = np.zeros((h, w)), 1.0
    for _ in range(oit):
        g = rng.standard_normal((h // cel + 4, w // cel + 4))
        t += a * zoom(g, cel, order=1)[:h, :w]
        a, cel = a * 0.55, max(1, cel // 2)
    return t


def traco(d, pts, larg, cor):
    """Pincelada de filetador: começa e termina em ponta."""
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        r = larg * math.sin(math.pi * min(1, (i + 0.5) / n)) ** 0.7
        d.ellipse((x - r, y - r, x + r, y + r), fill=cor)


def voluta(cx, cy, esc, s, inv=1, voltas=1.35, n=220):
    pts = []
    for i in range(n):
        t = i / n
        a = t * voltas * 2 * math.pi
        r = esc * (1 - t) ** 0.85
        pts.append((cx + s * (r * math.cos(a) - esc), cy + inv * r * math.sin(a) * 0.62))
    return pts


def filete():
    W, H, E = 2048, 1024, 2
    im = Image.new("RGB", (W * E, H * E), CREME)
    d = ImageDraw.Draw(im)
    fh = H * E // 4
    # v = 0 embaixo no glTF invertido: a faixa k do gerador do caminhão ocupa [k/4, (k+1)/4].
    fundos = [AZUL, VERM, AZUL, VERM]
    for k in range(4):
        y0 = k * fh
        d.rectangle((0, y0, W * E, y0 + fh), fill=fundos[k])
        for off, esp, cor in ((22, 9, CREME), (44, 4, AMAR)):
            d.rectangle((0, y0 + off * E, W * E, y0 + (off + esp) * E), fill=cor)
            d.rectangle((0, y0 + fh - (off + esp) * E, W * E, y0 + fh - off * E), fill=cor)
        cy = y0 + fh / 2
        passo = W * E // 4
        for i in range(-1, 5):
            cx = passo * (i + 0.5)
            for s in (-1, 1):
                for inv, esc, cor, lg in ((1, 82, AMAR, 9), (-1, 82, AMAR, 9), (1, 60, CREME, 5), (-1, 60, CREME, 5)):
                    traco(d, [(x + s * (96 if esc > 70 else 92) * E, y) for x, y in
                              voluta(cx + s * esc * E, cy, esc * E * 0.62, s, inv)], lg * E, cor)
                for m, (dx, dy) in enumerate(((150, 0), (186, -14), (186, 14))):  # folhas
                    p = [(cx + s * (dx + j * 0.9) * E, cy + dy * E + math.sin(j / 40 * math.pi) * (6 if m != 2 else -6) * E) for j in range(40)]
                    traco(d, p, 7 * E, VERDE if m == 0 else CREME)
            if k % 2:  # losango
                r = 34 * E
                d.polygon([(cx - r * 1.5, cy), (cx, cy - r), (cx + r * 1.5, cy), (cx, cy + r)], fill=CREME)
                r = 23 * E
                d.polygon([(cx - r * 1.5, cy), (cx, cy - r), (cx + r * 1.5, cy), (cx, cy + r)], fill=AZUL)
                d.ellipse((cx - 8 * E, cy - 8 * E, cx + 8 * E, cy + 8 * E), fill=AMAR)
            else:  # flor
                for j in range(8):
                    a = j * math.pi / 4
                    px, py, r = cx + math.cos(a) * 24 * E, cy + math.sin(a) * 24 * E, 13 * E
                    d.ellipse((px - r, py - r, px + r, py + r), fill=CREME if j % 2 else VERM)
                d.ellipse((cx - 13 * E, cy - 13 * E, cx + 13 * E, cy + 13 * E), fill=AMAR)
    im = im.resize((W, H), Image.LANCZOS)
    a = np.asarray(im, float) / 255
    # Tinta sobre madeira: veio aparecendo, lascas e desbotado.
    veio = gaussian_filter(rng.standard_normal((H, W)), (0.8, 60))
    veio /= veio.std()
    a *= (1 + 0.045 * veio)[..., None]
    gasto = ruido(W, H, 64) + 0.55 * veio
    casca = np.clip((gasto - 2.35) * 3, 0, 1)[..., None]
    madeira = np.array([0.42, 0.29, 0.19]) * (1 + 0.12 * veio)[..., None]
    a = a * (1 - casca) + madeira * casca
    a *= (0.93 + 0.05 * ruido(W, H, 128))[..., None]
    # PIL escreve de cima para baixo; o glTF também tem v=0 no topo, então inverte as faixas.
    a = np.concatenate([a[(3 - k) * H // 4:(4 - k) * H // 4] for k in range(4)])
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(TEX / "filete.png", optimize=True)


def ruido_global():
    """4 ruídos periódicos (RGBA), 8 células de base: substituem ruído calculado nos shaders."""
    n = 512
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(n, 1 / n), np.fft.fftfreq(n, 1 / n)))
    f[0, 0] = 1
    canais = []
    for _ in range(4):
        z = np.fft.fft2(rng.standard_normal((n, n))) * f ** -1.75 * (1 - np.exp(-(f / 5) ** 4)) * np.exp(-(f / 150) ** 2)
        z[0, 0] = 0
        r = np.real(np.fft.ifft2(z))
        canais.append(0.47 + 0.135 * r / r.std())
    Image.fromarray((np.clip(np.dstack(canais), 0, 1) * 255 + 0.5).astype("u1")).save(TEX / "ruido.png", optimize=True)


def nuvem():
    n = 256
    y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    r = np.hypot(x, y)
    f = np.clip(1 - r, 0, 1) ** 1.3 * np.clip(0.75 + 0.28 * ruido(n, n, 48), 0, 1.3)
    f = np.clip(f * 1.2, 0, 1) * np.clip((1 - r) * 6, 0, 1)
    im = np.dstack([np.ones((n, n, 3)), f])
    Image.fromarray((im * 255).astype("u1")).save(TEX / "nuvem.png", optimize=True)


def folhas():
    """Ramo de mata com folhas miúdas (alfa) para as copas: 1024x1024."""
    n, E = 1024, 2
    im = Image.new("RGBA", (n * E, n * E), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def folha(x, y, a, c, cor):
        meio, l1, l2 = [], [], []
        dobra = rng.uniform(0.6, 1.0)  # folha vista de lado fica mais estreita
        for i in range(11):
            t = i / 10
            w = c * 0.25 * dobra * math.sin(math.pi * t ** 0.75) * (1 - 0.2 * t)
            px, py = x + math.cos(a) * c * t, y + math.sin(a) * c * t + 0.16 * c * t * t
            meio.append((px, py))
            l1.append((px - math.sin(a) * w, py + math.cos(a) * w))
            l2.append((px + math.sin(a) * w, py - math.cos(a) * w))
        d.polygon(l1 + l2[::-1], fill=(*cor, 255))
        d.polygon(l1 + meio[::-1], fill=(*(int(v * 0.88) for v in cor), 255))
        d.line(meio[:-1], fill=(*(min(255, int(v * 1.12)) for v in cor), 255), width=E)

    itens = []

    def galho(x, y, a, L, nivel):
        """Galho que se curva; os de nível 0 soltam raminhos, os de nível 1 carregam folhas."""
        passos, px, py = 14, x, y
        curva = rng.uniform(-0.03, 0.03)
        for k in range(passos):
            a += curva + rng.normal(0, 0.05)
            qx, qy = px + math.cos(a) * L / passos, py + math.sin(a) * L / passos
            d.line([(px, py), (qx, qy)], fill=(58, 44, 30, 255), width=max(2, int((7 if nivel == 0 else 3) * E * (1 - k / passos))))
            px, py = qx, qy
            s = 1 if k % 2 else -1
            if nivel == 0 and k > 1:
                galho(px, py, a + s * rng.uniform(0.5, 1.0), L * rng.uniform(0.34, 0.5) * (1.15 - 0.6 * k / passos), 1)
            if nivel == 1 or k > passos * 0.6:
                for s2 in (-1, 1):
                    if rng.random() < 0.85:
                        itens.append((px, py, a + s2 * rng.uniform(0.35, 1.15), rng.uniform(34, 56) * E))
        itens.append((px, py, a, 50 * E))

    b = n * E
    for a, L in ((-1.57, 0.72), (-2.25, 0.60), (-0.89, 0.60), (-2.85, 0.42), (-0.29, 0.42)):
        galho(b * 0.5, b * 0.94, a + rng.uniform(-0.1, 0.1), b * L, 0)
    rng.shuffle(itens)
    for k, (x, y, a, c) in enumerate(itens):
        # Folha de baixo mais escura: dá profundidade ao cartão plano.
        fundo = 0.58 + 0.42 * k / len(itens)
        v = fundo * rng.uniform(0.85, 1.12)
        quente = rng.uniform(-6, 12)
        folha(x, y, a, c, (int((72 + quente) * v), int(98 * v), int(44 * v)))
    im = im.resize((n, n), Image.LANCZOS)
    # Sangra a cor para fora do alfa: evita borda escura nos mipmaps.
    a = np.asarray(im, float)
    al = a[..., 3:] / 255
    media = (a[..., :3] * al).sum((0, 1)) / al.sum()
    cor = a[..., :3]
    for s in (24, 6, 2):
        g = gaussian_filter(a[..., :3] * al, (s, s, 0)) / np.maximum(gaussian_filter(al, (s, s, 0)), 1e-3)
        fundo = g if s == 24 else np.where(gaussian_filter(al, (s, s, 0)) > 0.05, g, fundo)
    fundo = np.where(fundo.sum(2, keepdims=True) < 30, media, fundo)
    cor = cor * al + fundo * (1 - al)
    Image.fromarray(np.dstack([np.clip(cor, 0, 255), a[..., 3]]).astype("u1")).save(TEX / "folhas.png", optimize=True)
    print("folhas: cobertura %.2f, %d folhas" % (al.mean(), len(itens)))


def icone():
    n = 512
    im = Image.new("RGB", (n, n), (94, 40, 22))
    d = ImageDraw.Draw(im)
    for i in range(3):
        d.rectangle((0, 330 + i * 60, n, 352 + i * 60), fill=(62, 26, 14))
    c, r = (256, 236), 176
    for i in range(20):
        a = i * math.tau / 20
        p = [(c[0] + math.cos(a + o) * q, c[1] + math.sin(a + o) * q) for o, q in ((-0.10, r - 8), (-0.07, r + 24), (0.07, r + 24), (0.10, r - 8))]
        d.polygon(p, fill=(24, 20, 18))
    d.ellipse((c[0] - r, c[1] - r, c[0] + r, c[1] + r), fill=(24, 20, 18))
    d.ellipse((c[0] - 96, c[1] - 96, c[0] + 96, c[1] + 96), fill=(222, 205, 160))
    d.ellipse((c[0] - 34, c[1] - 34, c[0] + 34, c[1] + 34), fill=(31, 78, 99))
    for i in range(8):
        a = i * math.tau / 8
        x, y = c[0] + math.cos(a) * 66, c[1] + math.sin(a) * 66
        d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(94, 40, 22))
    d.rectangle((0, 392, n, n), fill=(62, 26, 14))
    d.ellipse((40, 356, 472, 470), fill=(74, 32, 17))
    im.resize((256, 256), Image.LANCZOS).save(RAIZ / "icone.png")


if __name__ == "__main__":
    filete(), nuvem(), folhas(), icone(), ruido_global()
