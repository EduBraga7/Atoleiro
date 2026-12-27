"""Acesso ao Poly Haven (CC0): baixa modelos glTF para ferramentas/.cache (fora do Git) e lê a malha.
Uso direto: python3 ferramentas/polyhaven.py modelo ..."""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

CACHE = Path(__file__).resolve().parent / ".cache/modelos"
TIPOS = {5121: "u1", 5123: "u2", 5125: "u4", 5126: "f4"}
PARTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def pedir(url):
    pedido = urllib.request.Request(url, headers={"User-Agent": "baixar-texturas/1.0"})
    with urllib.request.urlopen(pedido, timeout=60) as r:
        return r.read()


def baixar(nome):
    """Só baixa o que falta. Devolve o caminho do .gltf."""
    pasta = CACHE / nome
    gltf = pasta / f"{nome}.gltf"
    if gltf.exists():
        return gltf
    b = json.loads(pedir(f"https://api.polyhaven.com/files/{nome}"))["gltf"]["1k"]["gltf"]
    for rel, v in [*b["include"].items(), (f"{nome}.gltf", b)]:
        (pasta / rel).parent.mkdir(parents=True, exist_ok=True)
        (pasta / rel).write_bytes(pedir(v["url"]))
    return gltf


def ler(nome):
    """Lista de partes: nó, material, p, n, uv, f e o arquivo da cor. Coordenadas do Blender (+Z cima)."""
    g = baixar(nome)
    d = json.loads(g.read_text())
    b = np.fromfile(g.parent / d["buffers"][0]["uri"], "u1")

    def dados(i):
        a = d["accessors"][i]
        v = d["bufferViews"][a["bufferView"]]
        ini = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        t, k = np.dtype(TIPOS[a["componentType"]]), PARTES[a["type"]]
        assert v.get("byteStride", 0) in (0, k * t.itemsize)
        return b[ini:ini + a["count"] * k * t.itemsize].view(t).reshape(-1, k)

    def girar(q):
        return np.column_stack([q[:, 0], -q[:, 2], q[:, 1]]).astype("f4")

    def mapa(m, *caminho):
        for c in caminho:
            m = m.get(c, {})
        return str(g.parent / d["images"][d["textures"][m["index"]]["source"]]["uri"]) if m else ""

    partes = []
    for no in d["nodes"]:
        if "mesh" not in no:
            continue
        for p in d["meshes"][no["mesh"]]["primitives"]:
            a, m = p["attributes"], d["materials"][p["material"]]
            uv = dados(a["TEXCOORD_0"]).copy()
            uv[:, 1] = 1 - uv[:, 1]
            partes.append(dict(no=no["name"], mat=m["name"], p=girar(dados(a["POSITION"])), n=girar(dados(a["NORMAL"])),
                               lugar=girar(np.array([no.get("translation", [0, 0, 0])], "f4"))[0], uv=uv,
                               f=dados(p["indices"]).reshape(-1, 3).astype("i8"),
                               cor=mapa(m, "pbrMetallicRoughness", "baseColorTexture"), nor=mapa(m, "normalTexture"),
                               arm=mapa(m, "pbrMetallicRoughness", "metallicRoughnessTexture")))
    return partes


def pedacos(p, f):
    """Índice do pedaço solto de cada face."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, w = np.unique(np.round(p, 5), axis=0, return_inverse=True)
    g = w.ravel()[f]
    n = g.max() + 1
    m = coo_matrix((np.ones(len(g) * 2, "i1"), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 2]])), shape=(n, n))
    k, rot = connected_components(m, directed=False)
    return k, rot[g[:, 0]]


if __name__ == "__main__":
    with ThreadPoolExecutor(6) as fila:
        for g in fila.map(baixar, sys.argv[1:]):
            print(g)
