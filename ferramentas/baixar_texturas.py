#!/usr/bin/env python3
"""Baixa texturas escaneadas do Poly Haven (CC0) e grava no formato dos shaders do jogo.
Uso: python3 ferramentas/baixar_texturas.py [nome ...]
Saída em assets/texturas/pisos/: <piso>_cor.png (RGB + altura no alfa) e
<piso>_det.png (normal X, normal Y, rugosidade, oclusão)."""
import io
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

from polyhaven import baixar as baixar_modelo

SAIDA = Path(__file__).resolve().parent.parent / "assets/texturas/pisos"
# piso: (textura, cor média desejada em sRGB): a cor é puxada para a paleta do jogo.
PISOS = {
    "terra": ("red_dirt_mud_01", (116, 63, 40)),
    "lama": ("brown_mud_03", (84, 42, 25)),
    "pedra": ("rock_face_03", (118, 104, 90)),
    "asfalto": ("asphalt_pit_lane", (66, 63, 60)),
    "grama": ("forrest_ground_01", (78, 82, 40)),
    "juta": ("hessian_230", (168, 134, 92)),
    "telha": ("clay_plaster", (176, 92, 58)),
    "casca": ("japanese_camphor_bark", (104, 86, 68)),
    # Vale do Barreiro
    "folhico": ("forest_leaves_03", (74, 58, 38)),
    "calcamento": ("mossy_cobblestone", (108, 100, 84)),
    "zinco": ("worn_corrugated_iron", (112, 108, 104)),
    "tabua": ("weathered_planks", (104, 84, 68)),
    "tijolo": ("large_red_bricks", (152, 84, 58)),
    "reboco": ("painted_plaster_wall", (200, 194, 180)),
    "palmeira": ("palm_tree_bark", (128, 116, 100)),
}
# Troncos escaneados: a textura vem dentro do modelo, com costura própria.
TRONCOS = {
    "tronco_canela": ("tree_small_02", "tree_small_02", (106, 88, 72)),
    "tronco_jacaranda": ("jacaranda_tree", "jacaranda_tree_trunk", (92, 78, 66)),
    "tronco_figueira": ("island_tree_02", "island_tree_02", (124, 116, 104)),
}
# Plantas baixas num atlas 2x2 (assets/texturas/rasteiras_*.png), com recorte no alfa.
RASTEIRAS = {
    "fern_02": (0, 0, (82, 104, 44)), "calathea_orbifolia_01": (1, 0, (74, 98, 56)),
    "anthurium_botany_01": (0, 1, (66, 92, 42)), "pachira_aquatica_01": (1, 1, (84, 108, 48)),
}


def baixar(url):
    pedido = urllib.request.Request(url, headers={"User-Agent": "baixar-texturas/1.0"})
    with urllib.request.urlopen(pedido, timeout=60) as r:
        return r.read()


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - 0.055)


def montar(item):
    piso, (nome, alvo) = item
    arq = json.loads(baixar(f"https://api.polyhaven.com/files/{nome}"))

    def mapa(tipo, modo):
        dados = np.asarray(Image.open(io.BytesIO(baixar(arq[tipo]["1k"]["jpg"]["url"]))).convert(modo), float) / 255
        return dados

    cor = linear(mapa("Diffuse", "RGB"))
    cor *= linear(np.array(alvo) / 255) / cor.mean((0, 1))
    alt = mapa("Displacement", "L")
    lo, hi = np.percentile(alt, (0.5, 99.5))
    alt = np.clip((alt - lo) / (hi - lo), 0, 1)
    arm, nor = mapa("arm", "RGB"), mapa("nor_gl", "RGB")
    juntos = {"cor": np.dstack([srgb(np.clip(cor, 0, 1)), alt]),
              "det": np.dstack([nor[..., 0], nor[..., 1], arm[..., 1], arm[..., 0]])}
    for sufixo, dados in juntos.items():
        Image.fromarray((np.clip(dados, 0, 1) * 255 + 0.5).astype("u1")).save(SAIDA / f"{piso}_{sufixo}.png", optimize=True)
    return f"{piso}: {nome}, rugosidade média {arm[..., 1].mean():.2f}"


def pintar(cor, alvo, onde=None):
    cor = linear(cor)
    media = cor.mean((0, 1)) if onde is None else cor[onde].mean(0)
    return srgb(np.clip(cor * linear(np.array(alvo) / 255) / media, 0, 1))


def montar_tronco(item):
    nome, (modelo, prefixo, alvo) = item
    pasta = baixar_modelo(modelo).parent / "textures"
    m = {k: np.asarray(Image.open(pasta / f"{prefixo}_{k}_1k.jpg").convert("RGB"), float) / 255 for k in ("diff", "nor_gl", "arm")}
    gravar(nome, pintar(m["diff"], alvo), np.ones(m["diff"].shape[:2]), m["nor_gl"], m["arm"])
    return nome


def gravar(nome, cor, alt, nor, arm):
    Image.fromarray((np.clip(np.dstack([cor, alt]), 0, 1) * 255 + 0.5).astype("u1")).save(SAIDA / f"{nome}_cor.png", optimize=True)
    det = np.dstack([nor[..., 0], nor[..., 1], arm[..., 1], arm[..., 0]])
    Image.fromarray((np.clip(det, 0, 1) * 255 + 0.5).astype("u1")).save(SAIDA / f"{nome}_det.png", optimize=True)


def montar_rasteiras():
    """Mesma ordem de UV de gerar_rasteiras.py: coluna, linha (de cima para baixo)."""
    from scipy.ndimage import distance_transform_edt
    cor, nor = np.zeros((2048, 2048, 4), "u1"), np.zeros((2048, 2048, 3), "u1")
    for modelo, (cx, cy, alvo) in RASTEIRAS.items():
        pasta = baixar_modelo(modelo).parent / "textures"
        pre = "pachira_aquatica_01_leaves" if modelo.startswith("pachira") else modelo
        a = json.loads(baixar(f"https://api.polyhaven.com/files/{modelo}"))
        a = a.get("Alpha") or a.get("leaves_alpha") or a.get("leaves_Alpha")
        c = np.asarray(Image.open(pasta / f"{pre}_diff_1k.jpg").convert("RGB"), float) / 255
        n = np.asarray(Image.open(pasta / f"{pre}_nor_gl_1k.jpg").convert("RGB"))
        alfa = np.asarray(Image.open(io.BytesIO(baixar(a["1k"]["png"]["url"]))).convert("L"), float) / 255 if a else np.ones(c.shape[:2])
        c = pintar(c, alvo, alfa > 0.6)
        i = distance_transform_edt(alfa < 0.6, return_distances=False, return_indices=True)
        c = c[i[0], i[1]]
        q = (slice(cy * 1024, cy * 1024 + 1024), slice(cx * 1024, cx * 1024 + 1024))
        cor[q] = (np.dstack([c, alfa]) * 255 + 0.5).astype("u1")
        nor[q] = n
    Image.fromarray(cor).save(SAIDA.parent / "rasteiras_cor.png", optimize=True)
    Image.fromarray(nor).save(SAIDA.parent / "rasteiras_nor.png", optimize=True)
    return "rasteiras"


if __name__ == "__main__":
    # Sem argumentos faz tudo; com nomes, só aqueles.
    so = set(sys.argv[1:])
    with ThreadPoolExecutor(4) as fila:
        tarefas = [fila.submit(montar, i) for i in PISOS.items() if not so or i[0] in so]
        tarefas += [fila.submit(montar_tronco, i) for i in TRONCOS.items() if not so or i[0] in so]
        if not so or "rasteiras" in so:
            tarefas.append(fila.submit(montar_rasteiras))
        for t in tarefas:
            print(t.result())
