"""Plantas do chão da mata, escaneadas (Poly Haven, CC0) e simplificadas para MultiMesh.
Uso: blender -b -P ferramentas/gerar_rasteiras.py   Saída: assets/modelos/rasteiras.glb
A textura é o atlas de baixar_texturas.py (rasteiras_cor.png / rasteiras_nor.png)."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assar_arvore as assar  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import polyhaven  # noqa: E402

RAIZ = Path(__file__).resolve().parent.parent
# nome no jogo: (modelo, nós, coluna, linha no atlas, faces, altura final em m)
PLANTAS = {
    "Samambaia": ("fern_02", ["fern_02_b"], 0, 0, 1100, 0.62),
    "SamambaiaBaixa": ("fern_02", ["fern_02_c"], 0, 0, 900, 0.42),
    "Caete": ("calathea_orbifolia_01", ["calathea_orbifolia_01_a"], 1, 0, 700, 0.85),
    "Anturio": ("anthurium_botany_01", ["anthurium_botany_01_a"], 0, 1, 900, 0.80),
    "Muda": ("pachira_aquatica_01", ["pachira_aquatica_01_leaves_d"], 1, 1, 1100, 2.1),
}
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("Rasteira")
for nome, (modelo, nos, cx, cy, faces, alt) in PLANTAS.items():
    s = next(x for x in polyhaven.ler(modelo) if x["no"] in nos)
    ob = assar.para_blender("t", s["p"], s["f"], s["uv"], soldar=1e-4)
    v, f = assar.simplificar(ob, faces)
    bpy.data.objects.remove(ob)
    p = v[:, :3]
    esc = alt / (p[:, 2].max() - max(0, p[:, 2].min()))
    p = p * esc
    uv = np.column_stack([(cx + v[:, 6] % 1.0001) / 2, (1 - cy + v[:, 7] % 1.0001) / 2])
    ob = assar.para_blender(nome, p, f, uv)
    me = ob.data
    # Normal para fora e para cima: planta baixa recebe luz como volume, não como lâminas.
    raio = np.percentile(np.hypot(p[:, 0], p[:, 1]), 95)
    n = np.column_stack([p[:, 0] / raio * 0.8, p[:, 1] / raio * 0.8, np.full(len(p), 0.7)]) + v[:, 3:6] * np.sign(v[:, 5:6] + 1e-3) * 0.5
    n /= np.linalg.norm(n, axis=1)[:, None]
    k = np.clip(0.35 + 0.65 * (p[:, 2] / alt) * 0.6 + 0.4 * np.hypot(p[:, 0], p[:, 1]) / raio, 0, 1)
    at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.column_stack([k, np.clip(p[:, 2] / alt, 0, 1), k * 0, k * 0 + 1]).astype("f4").ravel())
    me.materials.append(mat)
    me.use_auto_smooth = True
    me.normals_split_custom_set_from_vertices([tuple(x) for x in n])
    print("PLANTA", nome, len(f), "raio", round(float(raio), 2))
bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/rasteiras.glb"), export_yup=True)
