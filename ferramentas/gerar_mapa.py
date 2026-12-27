"""Desenha o mapa de papel do Vale do Barreiro (assets/texturas/mapa_vale.png) a partir do relevo do jogo.

    python3 ferramentas/gerar_mapa.py

Rode depois de gerar_vale.py. Os nomes e a rota escolhida são escritos pelo jogo
(scripts/interface/mapa_vale.gd), por cima desta imagem.
"""
import json
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

RAIZ = Path(__file__).resolve().parent.parent
VALE = RAIZ / "assets/terreno/vale"
PX = 1536  # três pixels por metro
SUPER = 2  # traços desenhados no dobro e reduzidos: borda lisa

dados = json.loads((VALE / "pista.json").read_text())
lado, celula = dados["lado"], dados["celula"]
alt = np.frombuffer(zlib.decompress((VALE / "altura.r32z").read_bytes()), "<f4").reshape(lado, lado)
extra = np.frombuffer(zlib.decompress((VALE / "extra.rgbaz").read_bytes()), "u1").reshape(lado // 2, lado // 2, 4) / 255.0
sorte = np.random.default_rng(1400)


def tamanho(m):
    return zoom(m, PX / m.shape[0], order=1)


def misturar(img, cor, peso):
    return img + (np.array(cor) / 255.0 - img) * np.clip(peso, 0, 1)[..., None]


a = tamanho(gaussian_filter(alt, 5))
mata = np.clip(tamanho(gaussian_filter(extra[..., 0], 5)), 0, 1)

# Papel: fibra fina, manchas largas de uso e as dobras de quem carrega no porta-luvas.
fibra = gaussian_filter(sorte.normal(size=(PX, PX)), 0.8) * 0.9 + gaussian_filter(sorte.normal(size=(PX, PX)), 5) * 3
mancha = gaussian_filter(sorte.normal(size=(PX // 8, PX // 8)), 14)
mancha = tamanho(mancha / np.abs(mancha).max())
img = np.ones((PX, PX, 3)) * np.array([233, 219, 184]) / 255.0
img *= (1 + fibra * 0.022 + mancha * 0.05)[..., None]

img = misturar(img, (150, 160, 104), mata * 0.50)
gz, gx = np.gradient(a, 512 / PX)
img *= np.clip(1 - (gx * 0.6 + gz * 0.8) * 0.34, 0.78, 1.14)[..., None]

# Curvas de nível: finas a cada 4 m, mestras a cada 20 m.
inclina = np.hypot(gx, gz) * 512 / PX + 1e-4
for passo, larg, forca in ((4, 0.75, 0.33), (20, 1.3, 0.5)):
    d = np.abs((a / passo + 0.5) % 1 - 0.5) * passo / inclina
    img = misturar(img, (139, 84, 48), np.clip(larg + 0.5 - d, 0, 1) * forca * (inclina > 0.012))

agua = np.clip((dados["nivel_agua"] - a) / 0.25 + 0.3, 0, 1)
img = misturar(img, (92, 132, 140), agua * 0.85)
borda = np.clip(1 - np.abs(agua - 0.4) * 3, 0, 1)
img = misturar(img, (48, 82, 92), borda * 0.7)

folha = Image.new("RGBA", (PX * SUPER, PX * SUPER), (0, 0, 0, 0))
lapis = ImageDraw.Draw(folha)
esc = PX * SUPER / 512.0


def no_papel(x, z):
    return ((x + 256) * esc, (z + 256) * esc)


# Copinhas de nanquim no lugar das árvores de verdade.
for arv in dados["arvores"]:
    x, y = no_papel(arv[0], arv[2])
    if sorte.random() < 0.34:
        r = sorte.uniform(3.4, 5.6) * SUPER
        lapis.arc((x - r, y - r, x + r, y + r), 150, 395, fill=(74, 88, 44, 150), width=2)
# Brejo: tufos de capim-taboa e risquinhos d'água, como nas cartas antigas.
brejo = extra[..., 3]
for _ in range(9000):
    x, z = sorte.uniform(-250, 250, 2)
    if brejo[int((z + 256) * 2), int((x + 256) * 2)] > 0.5 and sorte.random() < 0.16:
        px, pz = no_papel(x, z)
        u = 5.5 * SUPER
        lapis.line((px - u, pz, px + u, pz), fill=(58, 98, 108, 190), width=3)
        for k in (-0.5, 0, 0.5):
            lapis.line((px + k * u * 0.7, pz - 2, px + k * u * 1.5, pz - u * (1.0 - abs(k) * 0.6)), fill=(70, 88, 44, 200), width=3)
asfalto = [(-256, 168), (-226, 172), (-208, 175), (-190, 176), (-172, 173), (-158, 168), (-146, 160), (-137, 150), (-130, 139), (-128.7, 137)]
rotas = dados["rotas"]


def emendar(nome):
    """As rotas exportadas param antes do encontro: leva a ponta até a estrada vizinha."""
    pts = [tuple(p) for p in rotas[nome]]
    outros = np.array([p for n, r in rotas.items() if n != nome for p in r])
    for ponta, em in ((pts[0], 0), (pts[-1], len(pts) + 1)):
        d = np.hypot(*(outros - ponta).T)
        if 1 < d.min() < 14:
            pts.insert(em, tuple(outros[d.argmin()]))
    return pts


for nome, larg in (("longa", 4.6), ("curta", 4.0), ("subida", 3.6), ("posto", 3.6), ("atalho", 3.0)):
    pts = [no_papel(*p) for p in emendar(nome)]
    for cor, l in (((92, 50, 28, 255), larg + 1.7), ((214, 160, 112, 255), larg)):
        lapis.line(pts, fill=cor, width=int(l * SUPER * 1.5), joint="curve")
for cor, l in (((60, 52, 46, 255), 7.0), ((238, 226, 196, 255), 4.4)):
    lapis.line([no_papel(*p) for p in asfalto], fill=cor, width=int(l * SUPER * 1.5), joint="curve")
for c in dados["construcoes"]:
    if c["tipo"] in ("placa", "porteira", "ponte", "caixa_dagua"):
        continue
    m = {"galpao": (11, 5), "venda": (5, 3.4), "posto": (6, 4), "capela": (3, 5), "vereda": (7, 6), "oficina": (8.5, 5), "bomba": (2.2, 1.8)}.get(c["tipo"], (4, 3))
    r = np.radians(c["rumo"])
    canto = [(c["x"] + u * m[0] * np.cos(r) + v * m[1] * np.sin(r), c["z"] - u * m[0] * np.sin(r) + v * m[1] * np.cos(r))
             for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    lapis.polygon([no_papel(*p) for p in canto], fill=(70, 34, 24, 255))
folha = np.asarray(folha.resize((PX, PX), Image.LANCZOS)) / 255.0
img = img * (1 - folha[..., 3:]) + folha[..., :3] * folha[..., 3:]

y, x = np.mgrid[0:PX, 0:PX] / PX
for d in (np.abs(x - 1 / 3), np.abs(x - 2 / 3), np.abs(y - 0.5)):
    img *= (1 - 0.10 * np.exp(-(d * PX / 2.2) ** 2) - 0.035 * np.exp(-(d * PX / 16) ** 2))[..., None]
beira = np.minimum.reduce([x, y, 1 - x, 1 - y]) * PX
img *= (1 - 0.20 * np.exp(-beira / 26))[..., None]
destino = RAIZ / "assets/texturas/mapa_vale.png"
Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype("u1")).save(destino, optimize=True)
print(destino, destino.stat().st_size // 1024, "KB")

# Papel de nota, que emenda dos quatro lados: fundo das telas da cooperativa.
N = 512
fibra = gaussian_filter(sorte.normal(size=(N, N)), 0.8, mode="wrap") * 0.9 + gaussian_filter(sorte.normal(size=(N, N)), 6, mode="wrap") * 3
mancha = gaussian_filter(sorte.normal(size=(N, N)), 60, mode="wrap")
papel = np.ones((N, N, 3)) * np.array([236, 224, 194]) / 255.0
papel *= (1 + fibra * 0.02 + mancha / np.abs(mancha).max() * 0.03)[..., None]
Image.fromarray((np.clip(papel, 0, 1) * 255 + 0.5).astype("u1")).save(RAIZ / "assets/texturas/papel.png", optimize=True)
