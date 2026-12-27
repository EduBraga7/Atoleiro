"""Desenha o mapa de papel da serra (assets/texturas/mapa_serra.webp) a partir do relevo do jogo.

    python3 ferramentas/gerar_mapa.py

Rode depois de gerar_serra.py. Os nomes, a neblina e a rota escolhida são escritos pelo jogo
(scripts/interface/mapa_papel.gd), por cima desta imagem.
"""
import json
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

RAIZ = Path(__file__).resolve().parent.parent
MAPA = RAIZ / "assets/terreno/serra"
PX = 3072  # um pixel e meio por metro
SUPER = 2  # traços desenhados no dobro e reduzidos: borda lisa

dados = json.loads((MAPA / "pista.json").read_text())
lado, celula = dados["lado"], dados["celula"]
METROS = lado * celula
METADE = METROS / 2
alt = np.frombuffer(zlib.decompress((MAPA / "altura.r32z").read_bytes()), "<f4").reshape(lado, lado)
extra = np.frombuffer(zlib.decompress((MAPA / "extra.rgbaz").read_bytes()), "u1").reshape(lado // 2, lado // 2, 4)
sorte = np.random.default_rng(1400)


def tamanho(m):
    return zoom(m, PX / m.shape[0], order=1)


def misturar(img, cor, peso):
    return img + (np.array(cor) / 255.0 - img) * np.clip(peso, 0, 1)[..., None]


a = tamanho(gaussian_filter(alt, 3)[::2, ::2])
mata = np.clip(tamanho(gaussian_filter(extra[::2, ::2, 0] / np.float32(255), 3)), 0, 1)

# Papel: fibra fina, manchas largas de uso e as dobras de quem carrega no porta-luvas.
fibra = gaussian_filter(sorte.normal(size=(PX, PX)), 0.8) * 0.9 + gaussian_filter(sorte.normal(size=(PX, PX)), 5) * 3
mancha = gaussian_filter(sorte.normal(size=(PX // 8, PX // 8)), 20)
mancha = tamanho(mancha / np.abs(mancha).max())
img = np.ones((PX, PX, 3)) * np.array([233, 219, 184]) / 255.0
img *= (1 + fibra * 0.022 + mancha * 0.05)[..., None]

img = misturar(img, (150, 160, 104), mata * 0.50)
gz, gx = np.gradient(a, METROS / PX)
img *= np.clip(1 - (gx * 0.6 + gz * 0.8) * 0.34, 0.78, 1.14)[..., None]

# Curvas de nível: finas a cada 5 m, mestras a cada 25 m.
inclina = np.hypot(gx, gz) * METROS / PX + 1e-4
for passo, larg, forca in ((5, 0.55, 0.30), (25, 1.1, 0.5)):
    d = np.abs((a / passo + 0.5) % 1 - 0.5) * passo / inclina
    img = misturar(img, (139, 84, 48), np.clip(larg + 0.5 - d, 0, 1) * forca * (inclina > 0.012))

nivel = np.full((PX, PX), dados["nivel_agua"])
for l in dados["lagos"]:
    x0, x1, z0, z1 = (int((l[k] + METADE) * PX / METROS) for k in ("x0", "x1", "z0", "z1"))
    nivel[max(0, z0):z1, max(0, x0):x1] = l["nivel"]
agua = np.clip((nivel - a) / 0.35 + 0.3, 0, 1)
img = misturar(img, (92, 132, 140), agua * 0.85)
borda = np.clip(1 - np.abs(agua - 0.4) * 3, 0, 1)
img = misturar(img, (48, 82, 92), borda * 0.7)

folha = Image.new("RGBA", (PX * SUPER, PX * SUPER), (0, 0, 0, 0))
lapis = ImageDraw.Draw(folha)
esc = PX * SUPER / METROS


def no_papel(x, z):
    return ((x + METADE) * esc, (z + METADE) * esc)


# Copinhas de nanquim no lugar das árvores de verdade.
for arv in dados["arvores"]:
    x, y = no_papel(arv[0], arv[2])
    if arv[5] != 8 and sorte.random() < 0.12:
        r = sorte.uniform(3.0, 4.8) * SUPER
        lapis.arc((x - r, y - r, x + r, y + r), 150, 395, fill=(74, 88, 44, 150), width=2)
# Brejo: tufos de capim-taboa e risquinhos d'água, como nas cartas antigas.
brejo = extra[..., 3]
for _ in range(120000):
    x, z = sorte.uniform(-METADE + 6, METADE - 6, 2)
    if brejo[int(z + METADE), int(x + METADE)] > 128 and sorte.random() < 0.10:
        px, pz = no_papel(x, z)
        u = 5.5 * SUPER
        lapis.line((px - u, pz, px + u, pz), fill=(58, 98, 108, 190), width=3)
        for k in (-0.5, 0, 0.5):
            lapis.line((px + k * u * 0.7, pz - 2, px + k * u * 1.5, pz - u * (1.0 - abs(k) * 0.6)), fill=(70, 88, 44, 200), width=3)
rotas, tipos = dados["rotas"], dados["tipos_via"]


def emendar(nome):
    """As rotas exportadas param antes do encontro: leva a ponta até a estrada vizinha."""
    pts = [tuple(p) for p in rotas[nome]]
    outros = np.array([p for n, r in rotas.items() if n != nome for p in r])
    for ponta, em in ((pts[0], 0), (pts[-1], len(pts) + 1)):
        d = np.hypot(*(outros - ponta).T)
        if 1 < d.min() < 14:
            pts.insert(em, tuple(outros[d.argmin()]))
    return pts


# Casario: retângulos de telha, com a medida aproximada de cada construção.
MEDIDAS = {"galpao": (13, 6), "vereda": (8, 7), "oficina": (9, 5.5), "bomba": (3, 2.4), "matriz": (6, 12), "casarao": (11, 7), "serraria": (15, 7), "olaria": (13, 8),
           "britador": (8, 5), "estacao": (13, 5), "silo": (4.5, 4.5), "vertedouro": (7, 6), "pier": (2, 9), "posto": (6, 4), "capela": (4, 6), "curral": (9, 7)}
for c in dados["construcoes"]:
    if c["tipo"] in ("placa", "porteira", "ponte", "ponte_nova", "ponte_quebrada", "cavalete", "barreira", "caixa_dagua", "abrigo", "cruzeiro", "mirante", "torre_radio", "tapera"):
        continue
    m = [v * 1.15 for v in MEDIDAS.get(c["tipo"], (4.5, 3.8))]
    r = np.radians(c["rumo"])
    canto = [(c["x"] + u * m[0] * np.cos(r) + v * m[1] * np.sin(r), c["z"] - u * m[0] * np.sin(r) + v * m[1] * np.cos(r))
             for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    lapis.polygon([no_papel(*p) for p in canto], fill=(132, 58, 36, 255), outline=(70, 34, 24, 255), width=3)
# Cada tipo de estrada tem o seu traço: trilha é tracejada, estrada ruim é mais fina e escura.
TRACO = {"trilha": (2.6, 0, (110, 62, 34), None), "ruim": (4.6, 1.8, (92, 50, 28), (184, 122, 78)), "terra": (5.6, 2.0, (92, 50, 28), (226, 172, 122)),
         "rua": (6.0, 1.8, (70, 60, 52), (232, 218, 188)), "asfalto": (7.6, 2.4, (60, 52, 46), (240, 228, 198))}
for fora in (True, False):
    for tipo in ("trilha", "ruim", "terra", "rua", "asfalto"):
        larg, borda, cor_fora, cor_dentro = TRACO[tipo]
        for nome in (n for n in rotas if tipos[n] == tipo):
            pts = emendar(nome)
            if tipo == "trilha":
                if fora:
                    s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(np.array(pts), axis=0).T))]
                    for d in np.arange(0, s_[-1], 9.0):
                        par = [(np.interp(q, s_, [p[0] for p in pts]), np.interp(q, s_, [p[1] for p in pts])) for q in (d, min(d + 5.4, s_[-1]))]
                        lapis.line([no_papel(*p) for p in par], fill=(*cor_fora, 255), width=int(larg * SUPER))
                continue
            l = larg + (borda if fora else 0)
            lapis.line([no_papel(*p) for p in pts], fill=(*(cor_fora if fora else cor_dentro), 255), width=int(l * SUPER), joint="curve")
folha = np.asarray(folha.resize((PX, PX), Image.LANCZOS)) / 255.0
img = img * (1 - folha[..., 3:]) + folha[..., :3] * folha[..., 3:]

y, x = np.mgrid[0:PX, 0:PX] / PX
for d in (np.abs(x - 1 / 4), np.abs(x - 1 / 2), np.abs(x - 3 / 4), np.abs(y - 1 / 3), np.abs(y - 2 / 3)):
    img *= (1 - 0.10 * np.exp(-(d * PX / 2.2) ** 2) - 0.035 * np.exp(-(d * PX / 16) ** 2))[..., None]
beira = np.minimum.reduce([x, y, 1 - x, 1 - y]) * PX
img *= (1 - 0.20 * np.exp(-beira / 26))[..., None]
destino = RAIZ / "assets/texturas/mapa_serra.webp"
Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype("u1")).save(destino, quality=90, method=5)
print(destino, destino.stat().st_size // 1024, "KB")

# Papel de nota, que emenda dos quatro lados: fundo das telas da cooperativa.
N = 512
fibra = gaussian_filter(sorte.normal(size=(N, N)), 0.8, mode="wrap") * 0.9 + gaussian_filter(sorte.normal(size=(N, N)), 6, mode="wrap") * 3
mancha = gaussian_filter(sorte.normal(size=(N, N)), 60, mode="wrap")
papel = np.ones((N, N, 3)) * np.array([236, 224, 194]) / 255.0
papel *= (1 + fibra * 0.02 + mancha / np.abs(mancha).max() * 0.03)[..., None]
Image.fromarray((np.clip(papel, 0, 1) * 255 + 0.5).astype("u1")).save(RAIZ / "assets/texturas/papel.png", optimize=True)
