#!/usr/bin/env python3
"""Nome do autor em relevo para a abertura. Uso: python3 ferramentas/gerar_intro.py ["OUTRO NOME"]
Saída: assets/texturas/intro/nome.png. R = letra (borda macia vira parede no barro); G = chapa lisa em volta dela.
Cobre 3,2 x 0,4 m do chão (LADO_NOME no shader intro_barro)."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, maximum_filter1d

RAIZ = Path(__file__).resolve().parent.parent
LARG, ALT, PASSO = 4096, 512, 4096 / 3.2
NOME = sys.argv[1] if len(sys.argv) > 1 else "EDUARDO BRAGA"

fonte = ImageFont.truetype(str(RAIZ / "assets/fontes/alfa_slab_one.woff2"), 100)
corrido = sum(fonte.getlength(c) for c in NOME) + 6 * (len(NOME) - 1)
fonte = ImageFont.truetype(str(RAIZ / "assets/fontes/alfa_slab_one.woff2"), int(100 * 2.76 * PASSO / corrido))
folga = 0.06 * fonte.size  # letra afastada: no barro as paredes comem o vão
total = sum(fonte.getlength(c) for c in NOME) + folga * (len(NOME) - 1)
im = Image.new("L", (LARG, ALT), 0)
d, x = ImageDraw.Draw(im), (LARG - total) / 2
topo, base = d.textbbox((0, 0), "E", font=fonte)[1::2]
for c in NOME:
    d.text((x, (ALT - base - topo) / 2), c, 255, font=fonte)
    x += fonte.getlength(c) + folga
a = np.asarray(im, "f4") / 255
letra = gaussian_filter(a, 7)
chapa = gaussian_filter(maximum_filter1d(maximum_filter1d(a, 61, 0), 61, 1), 14)
sai = np.zeros((ALT, LARG, 3), "u1")
sai[..., 0], sai[..., 1] = letra * 255 + 0.5, chapa * 255 + 0.5
(RAIZ / "assets/texturas/intro").mkdir(exist_ok=True)
Image.fromarray(sai).save(RAIZ / "assets/texturas/intro/nome.png", optimize=True)
print("nome", NOME, "corpo", fonte.size, "altura da letra %.3f m" % ((base - topo) / PASSO), "largura %.2f m" % (total / PASSO))
