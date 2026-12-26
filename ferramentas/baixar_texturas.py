#!/usr/bin/env python3
"""Baixa texturas escaneadas do Poly Haven (CC0) e grava no formato dos shaders do jogo.
Uso: python3 ferramentas/baixar_texturas.py
Saída em assets/texturas/pisos/: <piso>_cor.png (RGB + altura no alfa) e
<piso>_det.png (normal X, normal Y, rugosidade, oclusão)."""
import io
import json
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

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


if __name__ == "__main__":
    with ThreadPoolExecutor(6) as fila:
        for linha in fila.map(montar, PISOS.items()):
            print(linha)
