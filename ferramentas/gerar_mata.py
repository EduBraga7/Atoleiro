"""Etapa 2 da mata: monta as espécies, o atlas de folhagem e as fotos das árvores distantes.

Uso: blender -b -P ferramentas/gerar_mata.py -- cartoes   (palmeira, embaúba, bananeira: fotos das folhas)
     blender -b -P ferramentas/gerar_mata.py -- montar    (atlas + assets/modelos/mata.glb)
     blender -b -P ferramentas/gerar_mata.py -- longe     (assets/texturas/mata_longe_*.png)
Antes: assar_arvore.py nas três árvores escaneadas."""
import json
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import assar_arvore as assar  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from scipy.ndimage import distance_transform_edt  # noqa: E402

RAIZ = Path(__file__).resolve().parent.parent
CACHE = Path(__file__).resolve().parent / ".cache/mata"
ATLAS = 2048
ESPECIES = ["Canela", "Jacaranda", "Figueira", "Angico", "Embauba", "Palmeira", "Bananeira", "Eucalipto"]
# Planta de lavoura: só existe de perto, por isso não tem foto.
LAVOURA = ["Cafe"]
# linha do atlas com os quatro galhos fotografados de cada árvore escaneada
LINHA = {"tree_small_02": 0, "jacaranda_tree": 1, "island_tree_02": 2}
# x, y, largura, altura no atlas (origem embaixo)
CELULA_EMBAUBA = (0, 0, 512, 512)
CELULA_ARBUSTO = (512, 0, 512, 512)
CELULA_PALMA = (1024, 256, 1024, 256)
CELULA_BANANA = (1024, 0, 1024, 256)


# ------------------------------------------------------------------ folhas próprias
def folha_lente(base, dire, cima, comp, larg, cor, nervura=1.25, n=6, cai=0.0):
    """Folíolo: duas tiras com vinco na nervura. Devolve vértices, faces e cores."""
    lado = dire.cross(cima).normalized()
    v, f, c = [], [], []
    for i in range(n + 1):
        t = i / n
        w = larg * math.sin(math.pi * min(1, t * 0.93 + 0.07)) ** 0.75 if i < n else 0.0
        eixo = base + dire * comp * t - cima * cai * comp * t * t
        for q in (-1, 0, 1):
            v.append(eixo + lado * q * w / 2 + cima * abs(q) * w * 0.18)
            k = nervura if q == 0 else 0.9
            c.append(tuple(min(1, x * k * (0.85 + 0.25 * t)) for x in cor))
    for i in range(n):
        for q in (0, 1):
            a = i * 3 + q
            f += [(a, a + 1, a + 4), (a, a + 4, a + 3)]
    return v, f, c


def objeto_cor(pecas):
    v, f, c = [], [], []
    for pv, pf, pc in pecas:
        b = len(v)
        v += pv
        c += pc
        f += [tuple(i + b for i in t) for t in pf]
    ob = assar.para_blender("p", np.array([tuple(x) for x in v]), np.array(f))
    at = ob.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.column_stack([np.array(c), np.ones(len(c))]).astype("f4").ravel())
    return ob


def fotografar_cor(cam, ob, centro, larg, alt, nome):
    """Vista de cima (eixo z), cor vinda do vértice."""
    c = bpy.context.scene
    c.render.resolution_x, c.render.resolution_y = larg[1], alt[1]
    cam.matrix_world = Matrix.Translation((centro[0], centro[1], 50))
    cam.data.ortho_scale = max(larg[0], alt[0])
    for modo in ("cor", "nor"):
        m = assar.material("", "", "nor") if modo == "nor" else bpy.data.materials.new("c")
        if modo == "cor":
            m.use_nodes = True
            nt = m.node_tree
            nt.nodes.clear()
            sai, em, at = (nt.nodes.new(x) for x in ("ShaderNodeOutputMaterial", "ShaderNodeEmission", "ShaderNodeVertexColor"))
            at.layer_name = "Col"
            nt.links.new(at.outputs[0], em.inputs[0])
            nt.links.new(em.outputs[0], sai.inputs[0])
        ob.data.materials.clear()
        ob.data.materials.append(m)
        c.view_settings.view_transform = "Standard" if modo == "cor" else "Raw"
        c.render.filepath = str(CACHE / f"{nome}_{modo}.png")
        bpy.ops.render.render(write_still=True)


def cartoes():
    random.seed(4)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cam = assar.preparar_cena(512, 32)
    z = Vector((0, 0, 1))
    # Fronde de palmeira: ráquis e folíolos que caem.
    p = [folha_lente(Vector((0, 0, 0)), Vector((1, 0, 0)), z, 4.0, 0.05, (0.20, 0.20, 0.07), n=12)]
    for i in range(74):
        t = 0.06 + 0.93 * i / 73
        for s in (-1, 1):
            a = math.radians(random.uniform(48, 62) - 26 * t)
            comp = 0.62 * (math.sin(math.pi * min(1, 0.14 + t * 0.84)) ** 0.6) * random.uniform(0.85, 1.08)
            g = random.uniform(0.75, 1.25)
            seco = random.random() < 0.05
            cor = (0.20, 0.15, 0.05) if seco else (0.045 * g, 0.105 * g, 0.022 * g)
            p.append(folha_lente(Vector((4.0 * t, 0, random.uniform(-0.02, 0.05))), Vector((math.cos(a), s * math.sin(a), random.uniform(-0.25, 0.1))).normalized(),
                                 Vector((0, -s * 0.35, 1)).normalized(), comp, 0.045, cor, cai=0.12))
    ob = objeto_cor(p)
    fotografar_cor(cam, ob, (2.06, 0), (4.16, 1024), (1.04, 256), "palma")
    bpy.data.objects.remove(ob)
    # Embaúba: folha em mão aberta, verde fosco com nervura clara.
    p = []
    for i in range(10):
        a = math.tau * (i + 0.5) / 10.6 - math.pi / 2 + 0.3
        g = random.uniform(0.85, 1.15)
        d = Vector((math.cos(a), math.sin(a), 0.12))
        p.append(folha_lente(Vector((0, 0, random.uniform(0, 0.02))), d.normalized(), z, 0.42 * random.uniform(0.86, 1.1), 0.15, (0.075 * g, 0.135 * g, 0.045 * g), nervura=1.9, n=10, cai=0.2))
    ob = objeto_cor(p)
    fotografar_cor(cam, ob, (0, 0), (0.94, 512), (0.94, 512), "embauba")
    bpy.data.objects.remove(ob)
    # Folha de bananeira: lâmina com nervuras paralelas e rasgos de vento.
    n, m = 260, 40
    v, f, c = [], [], []
    rasgo = [random.random() for _ in range(n)]
    for i in range(n + 1):
        t = i / n
        meia = 0.30 * min(1, (math.sin(math.pi * min(1, 0.05 + 0.95 * t)) * 1.5)) ** 0.7
        for j in range(m + 1):
            u = j / m * 2 - 1
            v.append(Vector((2.6 * t + abs(u) * 0.10, u * meia, abs(u) * 0.06 + 0.012 * math.sin(t * 260) * abs(u))))
            k = (0.86 + 0.14 * math.sin(t * 330 + abs(u) * 5)) * (0.9 + 0.25 * abs(u))
            cor = (0.10 * k, 0.21 * k, 0.03 * k)
            if abs(u) < 0.06:
                cor = (0.26, 0.32, 0.09)
            if abs(u) > 0.93 or t > 0.97:
                cor = (0.24, 0.16, 0.05)
            c.append(cor)
    for i in range(n):
        for j in range(m):
            u = abs((j + 0.5) / m * 2 - 1)
            if rasgo[i] < 0.045 and u > 0.25 + rasgo[i] * 10:
                continue
            a = i * (m + 1) + j
            f += [(a, a + 1, a + m + 2), (a, a + m + 2, a + m + 1)]
    ob = objeto_cor([(v, f, c)])
    fotografar_cor(cam, ob, (1.32, 0), (2.76, 1024), (0.69, 256), "banana")
    bpy.data.objects.remove(ob)
    # Arbusto escaneado, visto de lado.
    import polyhaven
    s = polyhaven.ler("shrub_02")[0]
    ob = assar.para_blender("s", s["p"], s["f"], s["uv"])
    c0 = (s["p"].min(0) + s["p"].max(0)) / 2
    bpy.context.scene.render.resolution_x = bpy.context.scene.render.resolution_y = 512
    assar.ALCANCE_SOMBRA[0] = 0.2
    assar.fotografar(cam, c0, (1, 0, 0), (0, 0, 1), float(np.ptp(s["p"], 0).max()) * 1.03, [(ob, s["cor"], s["nor"])], str(CACHE / "arbusto"))


# ------------------------------------------------------------------ atlas
def ler_png(p):
    im = bpy.data.images.load(str(p), check_existing=False)
    im.colorspace_settings.name = "Non-Color"
    a = np.empty(im.size[0] * im.size[1] * 4, "f4")
    im.pixels.foreach_get(a)
    a = a.reshape(im.size[1], im.size[0], 4)
    bpy.data.images.remove(im)
    return a


def gravar_png(p, a):
    im = bpy.data.images.new("x", a.shape[1], a.shape[0], alpha=True)
    im.colorspace_settings.name = "Non-Color"
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(a, 0, 1).astype("f4").ravel())
    im.filepath_raw, im.file_format = str(p), "PNG"
    im.save()
    bpy.data.images.remove(im)


def sangrar(a):
    """Estende a cor da folha pelo vazio: sem isso o mipmap traz halo preto."""
    i = distance_transform_edt(a[..., 3] < 0.6, return_distances=False, return_indices=True)
    s = a.copy()
    s[..., :3] = a[i[0], i[1], :3]
    return s


def montar_atlas():
    cor, nor = np.zeros((ATLAS, ATLAS, 4), "f4"), np.zeros((ATLAS, ATLAS, 4), "f4")
    lugares = [(f"{n}_{i}", (i * 512, ATLAS - 512 * (lin + 1), 512, 512)) for n, lin in LINHA.items() for i in range(4)]
    lugares += [("embauba", CELULA_EMBAUBA), ("arbusto", CELULA_ARBUSTO), ("palma", CELULA_PALMA), ("banana", CELULA_BANANA)]
    # Cor média desejada (sRGB): as fotos vêm de plantas diferentes e precisam conviver na mesma mata.
    alvo = {"tree_small_02": (0.27, 0.36, 0.16), "jacaranda_tree": (0.27, 0.33, 0.14), "island_tree_02": (0.31, 0.36, 0.13),
            "arbusto": (0.30, 0.38, 0.17), "palma": (0.29, 0.38, 0.15), "banana": (0.36, 0.47, 0.17), "embauba": (0.35, 0.43, 0.24)}
    for nome, (x, y, w, h) in lugares:
        c, n = ler_png(CACHE / f"{nome}_cor.png"), ler_png(CACHE / f"{nome}_nor.png")
        cheio = c[..., 3] > 0.6
        chave = nome if nome in alvo else nome[:-2]
        c[..., :3] *= (np.array(alvo[chave]) / c[cheio][:, :3].mean(0)) ** 0.85
        # Moldura vazia: a célula vizinha não vaza pelo mipmap.
        for a in (c, n):
            a[:3, :, 3] = a[-3:, :, 3] = 0
            a[:, :3, 3] = a[:, -3:, 3] = 0
        c, n = sangrar(c), sangrar(np.dstack([n[..., :3], c[..., 3]]))
        cor[y:y + h, x:x + w], nor[y:y + h, x:x + w] = c, n
    gravar_png(RAIZ / "assets/texturas/mata_cor.png", cor)
    nor[..., 3] = 1
    gravar_png(RAIZ / "assets/texturas/mata_nor.png", nor)


# ------------------------------------------------------------------ malhas
class Malha:
    """Acumula tronco escaneado (0), galhos (1) e folhas (2), já no formato final."""

    def __init__(self):
        self.v, self.n, self.uv, self.cor, self.f, self.m = [], [], [], [], [], []
        self.t = 0

    def por(self, v, n, uv, cor, f, mat):
        self.v.append(np.asarray(v, "f4"))
        self.n.append(np.asarray(n, "f4"))
        self.uv.append(np.asarray(uv, "f4"))
        self.cor.append(np.asarray(cor, "f4"))
        self.f.append(np.asarray(f, "i4") + self.t)
        self.m.append(np.full(len(f), mat, "i4"))
        self.t += len(v)

    def tubo(self, pts, raios, lados, mat, uvx=1.0, uvy=1.0):
        pts = np.array([tuple(p) for p in pts], "f8")
        comp = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        d = np.gradient(pts, axis=0)
        d /= np.linalg.norm(d, axis=1)[:, None]
        a = np.cross(d, (0.3, 1, 0.1))
        a /= np.linalg.norm(a, axis=1)[:, None]
        b = np.cross(d, a)
        ang = np.linspace(0, math.tau, lados + 1)
        v, n, uv = [], [], []
        for i in range(len(pts)):
            r = np.outer(np.cos(ang), a[i]) + np.outer(np.sin(ang), b[i])
            v.append(pts[i] + r * raios[i])
            n.append(r)
            uv.append(np.column_stack([np.linspace(0, uvx, lados + 1), np.full(lados + 1, comp[i] * uvy)]))
        f = []
        for i in range(len(pts) - 1):
            for k in range(lados):
                q = i * (lados + 1) + k
                f += [(q, q + 1, q + lados + 2), (q, q + lados + 2, q + lados + 1)]
        v = np.concatenate(v)
        self.por(v, np.concatenate(n), np.concatenate(uv), np.tile((1, 0, 0, 1), (len(v), 1)), f, mat)

    def objeto(self, nome, mats):
        v, n, uv, cor = (np.concatenate(x) for x in (self.v, self.n, self.uv, self.cor))
        f, m = np.concatenate(self.f), np.concatenate(self.m)
        ob = assar.para_blender(nome, v, f, uv)
        me = ob.data
        usados = np.unique(f)
        n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
        at = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", cor[usados].astype("f4").ravel())
        nr = me.attributes.new("nrm", "FLOAT_VECTOR", "POINT")
        nr.data.foreach_set("vector", n[usados].astype("f4").ravel())
        for x in mats:
            me.materials.append(x)
        me.polygons.foreach_set("material_index", m)
        me.use_auto_smooth = True
        me.normals_split_custom_set_from_vertices([tuple(x) for x in n[usados]])
        return ob


def uv_celula(cel, u, v):
    x, y, w, h = cel
    return np.column_stack([(x + 2 + np.asarray(u) * (w - 4)) / ATLAS, (y + 2 + np.asarray(v) * (h - 4)) / ATLAS])


def por_cartoes(mal, lista, linha, copa, rng, aumento=1.0, grade=3):
    """Um cartão curvo por aglomerado de folhas. Cor do vértice: R sombra da copa, G sorte, B balanço."""
    ce = lista[:, :3]
    centro, meia = copa
    nuvem = ce
    g = np.linspace(0, 1, grade)
    uu, vv = (q.ravel() for q in np.meshgrid(g, g))
    faces = []
    for j in range(grade - 1):
        for i in range(grade - 1):
            q = j * grade + i
            faces += [(q, q + 1, q + grade + 1), (q, q + grade + 1, q + grade)]
    for i, l in enumerate(lista):
        c, ax, alc = l[:3], l[3:12].reshape(3, 3).copy(), l[12:15]
        fora = (c - centro) / meia
        nm = ax[2] * (1 if ax[2] @ fora > 0 else -1)
        # Parte dos cartões encara o lado de fora: de qualquer vista a copa fica cheia.
        nm = nm + fora / (np.linalg.norm(fora) + 1e-3) * rng.uniform(0.0, 1.1) + rng.normal(0, 0.22, 3)
        nm /= np.linalg.norm(nm)
        a = np.cross(nm, rng.normal(0, 1, 3))
        a /= np.linalg.norm(a)
        b = np.cross(nm, a)
        s = np.clip(max(alc[0], alc[1]) * 2.35, 0.7, 2.6) * aumento * rng.uniform(0.9, 1.12)
        x, y = uu - 0.5, vv - 0.5
        v = c + np.outer(x * s, a) + np.outer(y * s, b) - np.outer((x * x + y * y) * s * 0.55, nm)
        fn = (v - centro) / meia
        prof = np.linalg.norm(fn, axis=1)
        # Quanto de copa há acima deste ponto: escurece o miolo e o lado de baixo.
        acima = np.exp(-((nuvem[None, :, :2] - v[:, None, :2]) ** 2).sum(2) / (0.16 * meia[0] * meia[1])) * (nuvem[None, :, 2] > v[:, None, 2] + 0.15)
        ao = np.exp(-acima.sum(1) / len(nuvem) * 9.0) * 0.75 + 0.25 * np.clip(prof, 0, 1)
        n = fn / np.maximum(prof, 1e-3)[:, None] * 0.8 + nm * 0.35 + np.array([0, 0, 0.35])
        cor = np.column_stack([ao, np.full(len(v), rng.random()), np.clip(prof, 0, 1), np.ones(len(v))])
        cel = (rng.integers(0, 4) * 512, ATLAS - 512 * (linha + 1), 512, 512)
        u2 = uu if rng.random() < 0.5 else 1 - uu
        mal.por(v, n, uv_celula(cel, u2, vv), cor, faces, 2)


def fita(mal, pts, largura, cel, dobra, sombra, sorte, solta):
    """Folha comprida ao longo dos pontos, com vinco no meio."""
    pts = np.array([tuple(p) for p in pts], "f8")
    d = np.gradient(pts, axis=0)
    d /= np.linalg.norm(d, axis=1)[:, None]
    lado = np.cross(d, (0, 0, 1.0))
    lado /= np.maximum(np.linalg.norm(lado, axis=1), 1e-3)[:, None]
    cima = np.cross(lado, d)
    k = len(pts)
    v, n, u, w, c = [], [], [], [], []
    for i in range(k):
        for q in (-1, 0, 1):
            v.append(pts[i] + lado[i] * q * largura / 2 * math.cos(dobra) - cima[i] * abs(q) * largura / 2 * math.sin(dobra))
            n.append(cima[i] + lado[i] * q * math.sin(dobra) * 0.8 + np.array([0, 0, 0.3]))
            u.append(i / (k - 1)), w.append((q + 1) / 2)
            c.append((sombra * (0.7 + 0.3 * i / (k - 1)), sorte, solta * i / (k - 1), 1))
    f = []
    for i in range(k - 1):
        for q in (0, 1):
            a = i * 3 + q
            f += [(a, a + 1, a + 4), (a, a + 4, a + 3)]
    mal.por(v, n, uv_celula(cel, u, w), c, f, 2)


def repartir(lista, vezes, rng):
    """Troca cada aglomerado por alguns menores dentro do mesmo volume: a copa perde a cara de
    placas grandes e a silhueta fica miúda."""
    saida = []
    for l in lista:
        ax, alc = l[3:12].reshape(3, 3), l[12:15]
        for _ in range(vezes):
            q = l.copy()
            q[:3] += (rng.uniform(-0.62, 0.62, 3) * alc) @ ax
            q[12:15] = alc * vezes ** -0.42
            saida.append(q)
    return np.array(saida)


def escaneada(fonte, nivel, linha, estica=(1, 1, 1), semente=0, cheia=1.0):
    d = np.load(CACHE / f"{fonte}.npz")
    mal, est = Malha(), np.array(estica, "f4")
    for rot, mat in (("tronco", 0), ("galhos", 1)):
        v, f = d[f"{rot}{nivel}_v"].copy(), d[f"{rot}{nivel}_f"]
        v[:, :3] *= est
        v[:, 3:6] /= est
        if rot == "tronco":
            # O pé escaneado traz um pedaço do chão de origem: vai para debaixo da terra, e a raiz não sobra na ladeira.
            v[:, 2] -= 1.0 * np.clip((0.35 - v[:, 2]) / 0.35, 0, 1)
        cor = np.column_stack([np.clip(0.35 + 0.65 * np.exp(-np.maximum(v[:, 2] - 4, 0) * 0.18), 0, 1), np.zeros(len(v)), np.zeros(len(v)), np.ones(len(v))])
        mal.por(v[:, :3], v[:, 3:6], v[:, 6:8], cor, f, mat)
    ref = d["cartoes0"][:, :3] * est
    lo, hi = np.percentile(ref, 2, axis=0), np.percentile(ref, 98, axis=0)
    copa = ((lo + hi) / 2, (hi - lo) / 2 + 0.4)
    lista = d[f"cartoes{nivel}"].copy()
    lista[:, :3] *= est
    rng = np.random.default_rng(semente + nivel)
    lista = repartir(lista, (2, 3)[nivel], rng)
    por_cartoes(mal, lista, linha, copa, rng, (1.0, 1.12)[nivel] * cheia, (3, 2)[nivel])
    return mal


def palmeira(nivel):
    random.seed(8)
    mal, h = Malha(), 8.6
    pts = [Vector((0.35 * (t ** 2), 0.12 * math.sin(t * 3), -0.3 + (h + 0.3) * t)) for t in np.linspace(0, 1, (9, 4)[nivel])]
    r = np.interp(np.linspace(0, 1, len(pts)), (0, 0.05, 0.2, 0.9, 1), (0.21, 0.165, 0.135, 0.115, 0.10))
    mal.tubo(pts, r, (12, 6)[nivel], 0, 1.0, 0.9)
    topo = pts[-1]
    # Palmito: o cilindro verde de onde saem as folhas.
    mal.tubo([topo, topo + Vector((0.02, 0, 0.5)), topo + Vector((0.03, 0, 1.0))], (0.105, 0.10, 0.04), (10, 5)[nivel], 1, 1.0, 1.0)
    topo = topo + Vector((0.02, 0, 0.8))
    q = (17, 11)[nivel]
    for i in range(q):
        a = i * 2.39996
        idade = i / (q - 1)
        sobe, comp = math.radians(78 - 92 * idade), 3.5 * random.uniform(0.9, 1.08)
        p, ps = topo.copy(), [topo.copy()]
        m = (8, 4)[nivel]
        for k in range(m):
            e = sobe - math.radians(62) * ((k + 0.5) / m) ** 1.3
            p = p + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * comp / m
            ps.append(p.copy())
        fita(mal, ps, 1.0 * random.uniform(0.95, 1.15), CELULA_PALMA, 0.42 + 0.3 * idade, 1.0 - 0.4 * idade, random.random(), 1.0)
    return mal


def embauba(nivel):
    random.seed(15)
    mal, h = Malha(), 9.0
    pts = [Vector((0.25 * math.sin(t * 2.2), 0.2 * t * t, -0.3 + (h + 0.3) * t)) for t in np.linspace(0, 1, (8, 4)[nivel])]
    mal.tubo(pts, np.linspace(0.16, 0.07, len(pts)), (10, 5)[nivel], 0, 1.0, 0.5)
    pontas = [(pts[-1], Vector((0, 0, 1)))]
    for i in range(7):
        t = 0.55 + 0.42 * i / 6
        p = pts[-1] * t + pts[0] * (1 - t)
        a = i * 2.4 + 0.4
        q = [p]
        L = 2.3 * (1.25 - t) + 0.9
        for k in range(4):
            e = math.radians(18 + 17 * k)
            q.append(q[-1] + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * L / 4)
        q = q if nivel == 0 else [q[0], q[2], q[4]]
        mal.tubo(q, np.linspace(0.06, 0.035, len(q)), (7, 4)[nivel], 0, 1.0, 0.5)
        pontas.append((q[-1], (q[-1] - q[-2]).normalized()))
    rng = np.random.default_rng(3)
    for p, d in pontas:
        folhas = (11, 6)[nivel]
        for i in range(folhas):
            a = i * 2.39996 + rng.random()
            baixo = i / folhas
            haste = Vector((math.cos(a), math.sin(a), 0.75 - 1.2 * baixo)).normalized()
            c = np.array(p + haste * 0.42)
            nm = np.array((Vector((0, 0, 1)) + haste * 0.65).normalized())
            u = np.cross(nm, np.array(haste))
            u /= np.linalg.norm(u)
            w = np.cross(nm, u)
            s = rng.uniform(0.85, 1.1) * (1.0, 1.35)[nivel]
            gr = (3, 2)[nivel]
            uu, vv = (x.ravel() for x in np.meshgrid(np.linspace(0, 1, gr), np.linspace(0, 1, gr)))
            x, y = uu - 0.5, vv - 0.5
            v = c + np.outer(x * s, u) + np.outer(y * s, w) - np.outer((x * x + y * y) * s * 0.6, nm)
            f = [t for j in range(gr - 1) for k in range(gr - 1) for t in ((j * gr + k, j * gr + k + 1, (j + 1) * gr + k + 1), (j * gr + k, (j + 1) * gr + k + 1, (j + 1) * gr + k))]
            cor = np.tile((1.0 - 0.45 * baixo, rng.random(), 0.8, 1), (len(v), 1))
            mal.por(v, np.tile(nm, (len(v), 1)) + (v - np.array(p)) * 0.4, uv_celula(CELULA_EMBAUBA, uu, vv), cor, f, 2)
    return mal


def bananeira(nivel):
    random.seed(21)
    mal = Malha()
    for x, y, h in ((0, 0, 2.1), (0.75, 0.35, 1.7), (-0.35, 0.8, 1.3))[:(3, 3)[nivel]]:
        base = Vector((x, y, -0.1))
        topo = base + Vector((x * 0.12, y * 0.12, h))
        mal.tubo([base, base.lerp(topo, 0.5), topo], (0.13, 0.11, 0.075), (9, 5)[nivel], 1, 1.0, 0.8)
        q = (9, 6)[nivel]
        for i in range(q):
            a = i * 2.39996 + x * 3
            idade = i / (q - 1)
            sobe, comp = math.radians(84 - 58 * idade), 2.2 * random.uniform(0.85, 1.1) * (0.7 + 0.3 * h / 2.1)
            p, ps, m = topo.copy(), [topo.copy()], (8, 4)[nivel]
            for k in range(m):
                e = sobe - math.radians(105) * ((k + 0.5) / m) ** 1.5
                p = p + Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * comp / m
                ps.append(p.copy())
            fita(mal, ps, 0.58 * random.uniform(0.9, 1.1), CELULA_BANANA, 0.25 + 0.35 * idade, 1.0 - 0.35 * idade, random.random(), 1.0)
    return mal


def aglomerados(centros, alc, rng):
    """Lista no formato dos cartões das árvores escaneadas, para copas montadas à mão."""
    saida = []
    for c in centros:
        q, _ = np.linalg.qr(rng.normal(0, 1, (3, 3)))
        saida.append(np.r_[c, q.ravel(), np.full(3, alc) * rng.uniform(0.85, 1.2)])
    return np.array(saida, "f4")


def eucalipto(nivel):
    """Reto e pelado até dois terços da altura, com a copa rala no alto: é o talhão da serraria."""
    rng = np.random.default_rng(51)
    mal, h = Malha(), 19.0
    t = np.linspace(0, 1, (10, 4)[nivel])
    pts = [Vector((0.25 * math.sin(k * 2.6), 0.18 * k * k, -0.3 + (h + 0.3) * k)) for k in t]
    mal.tubo(pts, np.interp(t, (0, 0.04, 0.5, 1), (0.21, 0.165, 0.115, 0.03)), (11, 6)[nivel], 0, 1.0, 0.9)
    centros = []
    for i in range(24):
        k = 0.56 + 0.43 * i / 23
        p = pts[-1] * k + pts[0] * (1 - k)
        a, L = i * 2.39996, 2.3 * (1.12 - k) * 2.0 + 0.35
        e = math.radians(38)
        d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
        fim = p + d * L
        if nivel == 0 or i % 3 == 0:
            mal.tubo([p, p + d * L * 0.55 + Vector((0, 0, 0.08)), fim], (0.035, 0.022, 0.01), (5, 3)[nivel], 1, 1.0, 0.7)
        centros += [np.array(p + d * L * q) + rng.normal(0, 0.18, 3) for q in (0.55, 0.85, 1.05)]
    centros.append(np.array(pts[-1]))
    lista = aglomerados(centros, 0.52, rng)
    if nivel:
        lista = lista[::2]
    c = np.array(centros)
    por_cartoes(mal, lista, 1, ((c.min(0) + c.max(0)) / 2, (c.max(0) - c.min(0)) / 2 + 0.3), rng, (1.0, 1.4)[nivel], (3, 2)[nivel])
    return mal


def cafe(nivel):
    """Pé de café podado: saia cheia até o chão, da altura do para-choque ao espelho."""
    rng = np.random.default_rng(61)
    mal = Malha()
    mal.tubo([Vector((0, 0, -0.1)), Vector((0.02, 0, 0.9)), Vector((0, 0.03, 1.6))], (0.04, 0.03, 0.012), (6, 3)[nivel], 1, 1.0, 0.6)
    centros = []
    for i in range((34, 13)[nivel]):
        k = (i + 0.5) / (34, 13)[nivel]
        a, z = i * 2.39996, 0.28 + 1.45 * k
        r = 0.62 * math.sin(math.pi * min(1, 0.22 + 0.72 * k)) * rng.uniform(0.7, 1.0)
        centros.append((r * math.cos(a), r * math.sin(a), z))
    por_cartoes(mal, aglomerados(centros, (0.22, 0.34)[nivel], rng), 0, (np.array((0, 0, 0.95)), np.array((0.8, 0.8, 0.95))), rng, (0.75, 1.0)[nivel], (3, 2)[nivel])
    return mal


def especie(nome, nivel):
    if nome == "Canela":
        return escaneada("tree_small_02", nivel, 0, semente=10)
    if nome == "Jacaranda":
        return escaneada("jacaranda_tree", nivel, 1, semente=20)
    if nome == "Figueira":
        return escaneada("island_tree_02", nivel, 2, semente=30, cheia=1.12)
    if nome == "Angico":
        # Mesma ossatura, mais alta e estreita, com folha miúda: a emergente que fura o dossel.
        return escaneada("tree_small_02", nivel, 1, (0.92, 0.92, 1.42), semente=40, cheia=1.3)
    return {"Embauba": embauba, "Palmeira": palmeira, "Bananeira": bananeira, "Eucalipto": eucalipto, "Cafe": cafe}[nome](nivel)


def montar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    montar_atlas()
    folha = bpy.data.materials.new("Folha")
    medidas = {}
    for nome in ESPECIES + LAVOURA:
        mats = [bpy.data.materials.new(f"Tronco{nome}"), bpy.data.materials.new("PalmitoVerde" if nome in ("Palmeira", "Bananeira") else "Galho"), folha]
        for nivel in range(2):
            mal = especie(nome, nivel)
            ob = mal.objeto(f"{nome}_{nivel}", mats)
            print("MALHA", nome, nivel, "triângulos", len(ob.data.polygons), "tamanho", [round(x, 1) for x in ob.dimensions])
            if nivel == 0 and nome in ESPECIES:
                v = np.concatenate(mal.v)
                medidas[nome] = dict(raio=round(float(np.percentile(np.hypot(v[:, 0], v[:, 1]), 99.5)), 3), altura=round(float(v[:, 2].max()), 3))
    # "quadro" é escrito por longe(): sem refazer as fotos, vale o que já estava lá.
    antigo = RAIZ / "assets/modelos/mata.json"
    if antigo.exists():
        for nome, m in json.loads(antigo.read_text())["medidas"].items():
            if nome in medidas and "quadro" in m:
                medidas[nome]["quadro"] = m["quadro"]
    (RAIZ / "assets/modelos/mata.json").write_text(json.dumps(dict(especies=ESPECIES, medidas=medidas)))
    bpy.ops.wm.save_as_mainfile(filepath=str(CACHE / "mata.blend"))
    for ob in bpy.data.objects:
        if "nrm" in ob.data.attributes:
            ob.data.attributes.remove(ob.data.attributes["nrm"])
    bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/mata.glb"), export_yup=True)


# ------------------------------------------------------------------ fotos para longe
def longe():
    """Cada espécie de 8 lados, cor e normal: a árvore distante é uma placa que escolhe o lado certo."""
    bpy.ops.wm.open_mainfile(filepath=str(CACHE / "mata.blend"))
    med = json.loads((RAIZ / "assets/modelos/mata.json").read_text())["medidas"]
    lado = 256
    cor, nor = np.zeros((2048, 2048, 4), "f4"), np.zeros((2048, 2048, 4), "f4")
    cam = assar.preparar_cena(lado, 32)
    tex = {}
    for x in ("cor",):
        tex[x] = bpy.data.images.load(str(RAIZ / f"assets/texturas/mata_{x}.png"))
        tex[x].alpha_mode = "CHANNEL_PACKED"
    casca = {"Canela": (0.16, 0.12, 0.09), "Jacaranda": (0.11, 0.08, 0.06), "Figueira": (0.24, 0.22, 0.19), "Angico": (0.17, 0.13, 0.10),
             "Embauba": (0.36, 0.34, 0.29), "Palmeira": (0.25, 0.22, 0.18), "Bananeira": (0.20, 0.22, 0.08), "Eucalipto": (0.42, 0.37, 0.30)}

    def mat(modo, folha, nome):
        m = bpy.data.materials.new("m")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        novo, liga = nt.nodes.new, nt.links.new
        sai, em = novo("ShaderNodeOutputMaterial"), novo("ShaderNodeEmission")
        if modo == "cor":
            mi, at, sep = novo("ShaderNodeMixRGB"), novo("ShaderNodeVertexColor"), novo("ShaderNodeSeparateColor")
            at.layer_name, mi.blend_type, mi.inputs[0].default_value = "Col", "MULTIPLY", 0.8
            mi.inputs[1].default_value = (*casca[nome], 1)
            liga(at.outputs[0], sep.inputs[0])
            liga(sep.outputs[0], mi.inputs[2])
            liga(mi.outputs[0], em.inputs[0])
        else:
            at, tr, mu = novo("ShaderNodeAttribute"), novo("ShaderNodeVectorTransform"), novo("ShaderNodeVectorMath")
            at.attribute_name = "nrm"
            tr.vector_type, tr.convert_from, tr.convert_to = "NORMAL", "WORLD", "CAMERA"
            mu.operation = "MULTIPLY_ADD"
            mu.inputs[1].default_value, mu.inputs[2].default_value = (0.5, 0.5, -0.5), (0.5, 0.5, 0.5)
            liga(at.outputs["Vector"], tr.inputs[0])
            liga(tr.outputs[0], mu.inputs[0])
            liga(mu.outputs[0], em.inputs[0])
        if folha:
            t, vz, j, c = novo("ShaderNodeTexImage"), novo("ShaderNodeBsdfTransparent"), novo("ShaderNodeMixShader"), novo("ShaderNodeMath")
            t.image = tex["cor"]
            c.operation, c.inputs[1].default_value = "GREATER_THAN", 0.4
            liga(t.outputs[1], c.inputs[0])
            if modo == "cor":
                liga(t.outputs[0], mi.inputs[1])
            liga(c.outputs[0], j.inputs[0])
            liga(vz.outputs[0], j.inputs[1])
            liga(em.outputs[0], j.inputs[2])
            liga(j.outputs[0], sai.inputs[0])
        else:
            liga(em.outputs[0], sai.inputs[0])
        return m

    c = bpy.context.scene
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            ob.hide_render = True
    for li, nome in enumerate(ESPECIES):
        ob = bpy.data.objects[f"{nome}_0"]
        ob.hide_render = False
        quadro = max(med[nome]["raio"] * 2, med[nome]["altura"]) * 1.02
        med[nome]["quadro"] = round(quadro, 3)
        for modo, alvo in (("cor", cor), ("nor", nor)):
            for k in range(3):
                ob.data.materials[k] = mat(modo, k == 2, nome)
            c.view_settings.view_transform = "Standard" if modo == "cor" else "Raw"
            cam.data.ortho_scale = quadro
            for i in range(8):
                a = math.tau * i / 8
                cam.location = (math.sin(a) * 60, -math.cos(a) * 60, quadro / 2)
                cam.rotation_euler = (math.pi / 2, 0, a)
                c.render.filepath = str(CACHE / f"_l_{nome}.png")
                bpy.ops.render.render(write_still=True)
                p = ler_png(c.render.filepath)
                p[:2, :, 3] = p[-2:, :, 3] = 0
                p[:, :2, 3] = p[:, -2:, 3] = 0
                y = 2048 - lado * (li + 1)
                alvo[y:y + lado, i * lado:(i + 1) * lado] = p
        ob.hide_render = True
    mascara = cor[..., 3].copy()
    nor[..., 3] = mascara
    cor, nor = sangrar(cor), sangrar(nor)
    nor[..., 3] = 1
    gravar_png(RAIZ / "assets/texturas/mata_longe_cor.png", cor)
    gravar_png(RAIZ / "assets/texturas/mata_longe_nor.png", nor)
    d = json.loads((RAIZ / "assets/modelos/mata.json").read_text())
    d["medidas"] = med
    (RAIZ / "assets/modelos/mata.json").write_text(json.dumps(d))


if __name__ == "__main__":
    {"cartoes": cartoes, "montar": montar, "longe": longe}[sys.argv[sys.argv.index("--") + 1]]()
