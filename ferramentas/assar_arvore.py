"""Etapa 1 da mata: transforma uma árvore escaneada (milhões de faces) em peças de jogo.

Uso: blender -b -P ferramentas/assar_arvore.py -- tree_small_02|jacaranda_tree|island_tree_02 [--sem-fotos]
Precisa de scipy no Python do Blender: pip install --target ferramentas/.cache/py312 --python-version 3.12
  --only-binary=:all: --no-deps scipy==1.13.1
Saída em ferramentas/.cache/mata/: <nome>.npz (tronco em dois níveis e lista de cartões) e
<nome>_<i>_{cor,nor}.png (galhos reais fotografados de frente). gerar_mata.py junta tudo."""
import math
import sys
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parent / ".cache/py312"))  # scipy, se faltar no Python do Blender
import bpy
import numpy as np
from mathutils import Matrix, Vector
from scipy.cluster.vq import kmeans2

sys.path.insert(0, str(Path(__file__).resolve().parent))
import polyhaven

SAIDA = Path(__file__).resolve().parent / ".cache/mata"
LADO = 512
ALCANCE_SOMBRA = [0.1]
# escala no jogo, raio do galho fotografado (m no original), cartões perto/longe, faces do tronco e dos
# galhos, menor galho mantido (m no original); ralo = parte das folhas que entra na foto
RECEITA = {
    "tree_small_02": dict(escala=3.0, raio=0.52, ralo=0.62, cartoes=(250, 80), tronco=(2200, 420), galhos=(1900, 200), minimo=0.30),
    "jacaranda_tree": dict(escala=0.68, raio=1.0, fatia=0.22, ralo=0.12, gravetos=0.4, solda=(0.10, 0.40), cartoes=(330, 100), tronco=(2200, 450), galhos=(2200, 300), minimo=2.0),
    "island_tree_02": dict(escala=2.1, raio=0.42, cartoes=(230, 75), tronco=(2400, 450), galhos=(1700, 200), minimo=0.45),
}


def para_blender(nome, p, f, uv=None, soldar=0.0):
    me = bpy.data.meshes.new(nome)
    usados, f2 = np.unique(f, return_inverse=True)
    f2 = f2.reshape(-1, 3)
    me.vertices.add(len(usados))
    me.vertices.foreach_set("co", p[usados].astype("f4").ravel())
    me.loops.add(len(f2) * 3)
    me.loops.foreach_set("vertex_index", f2.ravel().astype("i4"))
    me.polygons.add(len(f2))
    me.polygons.foreach_set("loop_start", np.arange(0, len(f2) * 3, 3, "i4"))
    me.polygons.foreach_set("use_smooth", np.ones(len(f2), bool))
    if uv is not None:
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv[f].astype("f4").ravel())
    me.update(calc_edges=True)
    ob = bpy.data.objects.new(nome, me)
    bpy.context.collection.objects.link(ob)
    if soldar:
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=soldar)
        bm.to_mesh(me)
        bm.free()
    return ob


def simplificar(ob, faces):
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, faces / max(1, len(ob.data.polygons)))
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    me.calc_loop_triangles()
    v = np.empty(len(me.vertices) * 3, "f4")
    me.vertices.foreach_get("co", v)
    n = np.empty(len(me.vertices) * 3, "f4")
    me.vertices.foreach_get("normal", n)
    uv = np.empty(len(me.loops) * 2, "f4")
    me.uv_layers[0].data.foreach_get("uv", uv)
    tl = np.empty(len(me.loop_triangles) * 3, "i4")
    me.loop_triangles.foreach_get("loops", tl)
    lv = np.empty(len(me.loops), "i4")
    me.loops.foreach_get("vertex_index", lv)
    # Um vértice por canto e depois junta os iguais: preserva a costura da textura.
    canto = np.column_stack([v.reshape(-1, 3)[lv[tl]], n.reshape(-1, 3)[lv[tl]], uv.reshape(-1, 2)[tl]])
    unico, f = np.unique(np.round(canto, 5), axis=0, return_inverse=True)
    return unico, f.reshape(-1, 3)


def material(cor, nor, modo):
    m = bpy.data.materials.new(modo)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    sai = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], sai.inputs[0])
    if modo == "cor":
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(cor, check_existing=True)
        # Sombra curta entre folhas: sem ela o cartão fica chapado sob luz difusa.
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = ALCANCE_SOMBRA[0]
        mi = nt.nodes.new("ShaderNodeMixRGB")
        mi.blend_type, mi.inputs[0].default_value = "MULTIPLY", 0.72
        nt.links.new(t.outputs[0], mi.inputs[1])
        nt.links.new(ao.outputs["AO"], mi.inputs[2])
        nt.links.new(mi.outputs[0], em.inputs[0])
    else:
        # Normal no eixo da câmera, virada para quem olha: x direita, y cima, z para a lente.
        g = nt.nodes.new("ShaderNodeNewGeometry")
        tr = nt.nodes.new("ShaderNodeVectorTransform")
        tr.vector_type, tr.convert_from, tr.convert_to = "NORMAL", "WORLD", "CAMERA"
        nt.links.new(g.outputs["Normal"], tr.inputs[0])
        mu = nt.nodes.new("ShaderNodeVectorMath")
        mu.operation = "MULTIPLY_ADD"
        mu.inputs[1].default_value, mu.inputs[2].default_value = (0.5, 0.5, -0.5), (0.5, 0.5, 0.5)
        nt.links.new(tr.outputs[0], mu.inputs[0])
        nt.links.new(mu.outputs[0], em.inputs[0])
    if "leaves" in cor:
        # Algumas árvores trazem o recorte da folha pintado de preto na cor, sem canal alfa.
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(cor, check_existing=True)
        claro = nt.nodes.new("ShaderNodeMath")
        claro.operation, claro.inputs[1].default_value = "GREATER_THAN", 0.006
        nt.links.new(t.outputs[0], claro.inputs[0])
        vazio, junta = nt.nodes.new("ShaderNodeBsdfTransparent"), nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(claro.outputs[0], junta.inputs[0])
        nt.links.new(vazio.outputs[0], junta.inputs[1])
        nt.links.new(em.outputs[0], junta.inputs[2])
        nt.links.new(junta.outputs[0], sai.inputs[0])
    return m


def preparar_cena(lado, amostras):
    c = bpy.context.scene
    c.render.engine = "CYCLES"
    c.cycles.samples, c.cycles.use_denoising, c.cycles.max_bounces = amostras, False, 32
    c.cycles.transparent_max_bounces = 64
    c.render.film_transparent = True
    c.render.resolution_x = c.render.resolution_y = lado
    c.render.image_settings.color_mode = "RGBA"
    c.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.clip_end = "ORTHO", 500
    c.collection.objects.link(cam)
    c.camera = cam
    return cam


def fotografar(cam, centro, u, v, tam, objetos, arquivo):
    """Vista ortogonal com `u` para a direita e `v` para cima. objetos = [(ob, cor, nor)]."""
    w = Vector(u).cross(Vector(v)).normalized()
    m = Matrix((Vector(u), Vector(v), w)).transposed().to_4x4()
    cam.matrix_world = Matrix.Translation(Vector(centro) + w * 100) @ m
    cam.data.ortho_scale = tam
    for modo in ("cor", "nor"):
        for ob, cor, nor in objetos:
            ob.data.materials.clear()
            ob.data.materials.append(material(cor, nor, modo))
        bpy.context.scene.view_settings.view_transform = "Standard" if modo == "cor" else "Raw"
        bpy.context.scene.render.filepath = f"{arquivo}_{modo}.png"
        bpy.ops.render.render(write_still=True)


def eixos(q):
    """Direções de maior espalhamento dos pontos."""
    _, _, vt = np.linalg.svd(q - q.mean(0), full_matrices=False)
    return vt


def tubos(p, f, rot, tam, r, verbas):
    """Galhos soltos viram tubos ao longo do próprio eixo; os ramificados são simplificados."""
    faces = np.bincount(rot)
    grandes = np.where((faces > 3000) & (tam > r["minimo"]))[0]
    finos = [i for i in np.argsort(-tam) if faces[i] <= 3000 and tam[i] > r["minimo"]]
    niveis = []
    # Sem costura própria: a casca entra projetada, e ninguém nota num galho.
    uv_g = np.column_stack([(p[:, 0] + p[:, 1]) * 0.9, p[:, 2] * 0.6])
    ordem = np.argsort(rot, kind="stable")
    inicio = np.searchsorted(rot[ordem], np.arange(len(faces) + 1))
    for verba, (aneis, lados), solda in zip(verbas, ((5, 5), (3, 3)), r.get("solda", (1e-4, 1e-4))):
        vs, fs, base = [], [], 0
        if len(grandes):
            ob = para_blender("g", p, f[np.isin(rot, grandes)], uv_g, soldar=solda)
            v, g = simplificar(ob, verba * 0.6)
            vs.append(v), fs.append(g)
            base = len(v)
        resta = verba - sum(map(len, fs))
        for i in finos[:max(0, resta // ((aneis - 1) * lados * 2))]:
            q = p[np.unique(f[ordem[inicio[i]:inicio[i + 1]]])]
            ax = eixos(q)[0]
            s = (q - q.mean(0)) @ ax
            corte = np.quantile(s, np.linspace(0, 1, aneis + 1))
            meio = np.array([q[(s >= a) & (s <= b)].mean(0) for a, b in zip(corte, corte[1:])])
            grosso = np.array([np.median(np.linalg.norm((q[(s >= a) & (s <= b)] - m) - np.outer((q[(s >= a) & (s <= b)] - m) @ ax, ax), axis=1))
                               for a, b, m in zip(corte, corte[1:], meio)])
            meio[0], meio[-1] = meio[0] + ax * (s.min() - (meio[0] - q.mean(0)) @ ax), meio[-1] + ax * (s.max() - (meio[-1] - q.mean(0)) @ ax)
            u = np.cross(ax, (0.31, 0.2, 0.93))
            u /= np.linalg.norm(u)
            w = np.cross(ax, u)
            ang = np.linspace(0, math.tau, lados + 1)
            dirs = np.outer(np.cos(ang), u) + np.outer(np.sin(ang), w)
            comp = np.r_[0, np.cumsum(np.linalg.norm(np.diff(meio, axis=0), axis=1))]
            for k in range(aneis):
                vs.append(np.column_stack([meio[k] + dirs * grosso[k], dirs, np.linspace(0, 1, lados + 1), np.full(lados + 1, comp[k])]))
            for k in range(aneis - 1):
                for j in range(lados):
                    a = base + k * (lados + 1) + j
                    fs.append(np.array([[a, a + 1, a + lados + 2], [a, a + lados + 2, a + lados + 1]]))
            base += aneis * (lados + 1)
        niveis.append((np.concatenate(vs), np.concatenate(fs)))
    return niveis


def principal(nome):
    r = RECEITA[nome]
    rng = np.random.default_rng(1)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    partes = {("folha" if "leaves" in s["mat"] else "galho" if "branches" in s["mat"] else "tronco"): s for s in polyhaven.ler(nome)}
    folha, galho, tronco = partes["folha"], partes["galho"], partes["tronco"]
    saida = {}

    k, rot = polyhaven.pedacos(folha["p"], folha["f"])
    meio = folha["p"][folha["f"]].mean(1)
    peso = np.bincount(rot, minlength=k)
    folhas = np.column_stack([np.bincount(rot, meio[:, i], k) / peso for i in range(3)])
    kg, rg = polyhaven.pedacos(galho["p"], galho["f"])
    mg = galho["p"][galho["f"]].mean(1)
    ini = np.full((kg, 3), 1e9)
    fim = -ini
    for i in range(3):
        np.minimum.at(ini[:, i], rg, mg[:, i])
        np.maximum.at(fim[:, i], rg, mg[:, i])
    tam_g = np.linalg.norm(fim - ini, axis=1)

    # Galhos-modelo: os aglomerados mais cheios, para o cartão render bem.
    n = max(8, int(len(folhas) and np.prod(np.ptp(folhas, 0)) / (4.2 * r["raio"] ** 3) * 0.5))
    centros, dono = kmeans2(folhas, folhas[rng.choice(len(folhas), n, False)], minit="matrix", iter=12, seed=1)
    cheio = np.array([np.sum(np.linalg.norm(folhas - c, axis=1) < r["raio"]) for c in centros])
    cam = preparar_cena(LADO, 24)
    escolhidos = []
    for i in np.argsort(-cheio):
        if all(np.linalg.norm(centros[i] - centros[j]) > r["raio"] * 1.6 for j in escolhidos):
            escolhidos.append(i)
        if len(escolhidos) == 4:
            break
    ALCANCE_SOMBRA[0] = r["raio"] * 0.25
    for j, i in enumerate([] if "--sem-fotos" in sys.argv else escolhidos):
        c = centros[i]
        # Fatia fina e recorte irregular: esfera cheia viraria uma bola chapada.
        ax = eixos(folhas[np.linalg.norm(folhas - c, axis=1) < r["raio"]])
        rel = (folhas - c) @ ax.T
        borda = 1 + 0.22 * np.sin(np.arctan2(rel[:, 1], rel[:, 0]) * 3 + j) + 0.10 * np.sin(np.arctan2(rel[:, 1], rel[:, 0]) * 7)
        perto = (np.hypot(rel[:, 0], rel[:, 1]) < r["raio"] * 0.86 * borda) & (np.abs(rel[:, 2]) < r["raio"] * r.get("fatia", 0.55))
        # Copa fechada vira placa maciça no cartão: tira folhas até aparecer céu entre os ramos.
        perto &= np.random.default_rng(50 + j).random(len(perto)) < r.get("ralo", 1.0)
        f1 = folha["f"][perto[rot]]
        relg = (mg - c) @ ax.T
        f2 = galho["f"][(np.hypot(relg[:, 0], relg[:, 1]) < r["raio"] * 0.72) & (np.abs(relg[:, 2]) < r["raio"] * 0.5)
                         & (np.random.default_rng(70 + j).random(kg) < r.get("gravetos", 1.0))[rg]]
        # Enquadra o que existe de fato, senão a borda corta folhas ao meio.
        q = (folha["p"][np.unique(f1)] - c) @ ax.T
        meio2, tam = (q.min(0) + q.max(0)) / 2, float(np.ptp(q[:, :2], 0).max()) * 1.03
        c = c + ax[0] * meio2[0] + ax[1] * meio2[1]
        obs = [(para_blender("f", folha["p"], f1, folha["uv"]), folha["cor"], folha["nor"])]
        if len(f2):
            obs.append((para_blender("g", galho["p"], f2, galho["uv"]), galho["cor"], galho["nor"]))
        fotografar(cam, c, ax[0], ax[1], tam, obs, str(SAIDA / f"{nome}_{j}"))
        for o, *_ in obs:
            bpy.data.objects.remove(o)

    # Cartões seguem a nuvem de folhas de verdade: a silhueta da árvore escaneada sobrevive.
    e = r["escala"]
    for nivel, q in enumerate(r["cartoes"]):
        ce, dono = kmeans2(folhas, folhas[rng.choice(len(folhas), q, False)], minit="matrix", iter=15, seed=2)
        lista = []
        for i in range(q):
            g = folhas[dono == i]
            if len(g) < 6:
                continue
            ax = eixos(g)
            alc = np.percentile(np.abs((g - ce[i]) @ ax.T), 92, axis=0)
            lista.append(np.r_[ce[i] * e, ax[0], ax[1], ax[2], alc * e, len(g)])
        saida[f"cartoes{nivel}"] = np.array(lista, "f4")

    ot = para_blender("tronco", tronco["p"], tronco["f"], tronco["uv"], soldar=1e-4)
    galhos = tubos(galho["p"], galho["f"], rg, tam_g, r, r["galhos"])
    for nivel in range(2):
        for rotulo, (v, f) in (("tronco", simplificar(ot, r["tronco"][nivel])), ("galhos", galhos[nivel])):
            v = v.copy()
            v[:, :3] *= e
            saida[f"{rotulo}{nivel}_v"], saida[f"{rotulo}{nivel}_f"] = v.astype("f4"), f.astype("i4")
            print("PECA", rotulo, nivel, len(f))
    np.savez_compressed(SAIDA / f"{nome}.npz", texturas=[tronco["cor"], tronco["nor"], tronco["arm"]], **saida)
    print("PRONTO", nome)


if __name__ == "__main__":
    SAIDA.mkdir(parents=True, exist_ok=True)
    principal(sys.argv[sys.argv.index("--") + 1])
