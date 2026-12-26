"""Modela o Tropeiro 1400 (caminhão fictício) e exporta assets/modelos/caminhao.glb.

Uso: blender -b -P ferramentas/gerar_caminhao.py [-- previa.png [cam]]
Eixos no Blender: +Y frente, +X direita, +Z cima. O glTF converte para a frente -Z do Godot.
Os nomes dos materiais são contrato com scripts/caminhao/visual_caminhao.gd.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

RAIZ = Path(__file__).resolve().parent.parent
bpy.ops.wm.read_factory_settings(use_empty=True)
CORES = {
    "Pintura": (0.012, 0.075, 0.115, 0.25, 0.0), "Creme": (0.72, 0.62, 0.40, 0.3, 0.0),
    "Borracha": (0.018, 0.017, 0.016, 0.85, 0.0), "Pneu": (0.02, 0.019, 0.018, 0.9, 0.0),
    "Aco": (0.05, 0.05, 0.052, 0.5, 0.6), "Cromo": (0.75, 0.75, 0.75, 0.12, 1.0),
    "Madeira": (0.28, 0.13, 0.05, 0.6, 0.0), "Filete": (0.5, 0.1, 0.05, 0.4, 0.0),
    "Vidro": (0.02, 0.03, 0.03, 0.03, 0.0), "Farol": (0.9, 0.9, 0.85, 0.05, 0.0),
    "Lanterna": (0.45, 0.01, 0.01, 0.15, 0.0), "Pisca": (0.8, 0.25, 0.01, 0.15, 0.0),
    "Re": (0.8, 0.8, 0.8, 0.15, 0.0), "Interior": (0.09, 0.055, 0.035, 0.7, 0.0),
    "Banco": (0.16, 0.06, 0.03, 0.6, 0.0), "Placa": (0.6, 0.6, 0.58, 0.4, 0.0),
    "Espelho": (0.3, 0.32, 0.33, 0.02, 1.0),
    "Mostrador": (0.8, 0.75, 0.6, 0.4, 0.0),
}
MAT = {}
for nome, (r, g, b, rug, met) in CORES.items():
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (r, g, b, 1)
    p.inputs["Roughness"].default_value = rug
    p.inputs["Metallic"].default_value = met
    MAT[nome] = m


# ------------------------------------------------------------------ utilidades
def finalizar(ob, mat, chanfro=0.0, seg=2, angulo=35, suave=True):
    if mat and not ob.data.materials:
        ob.data.materials.append(MAT[mat])
    if chanfro > 0:
        m = ob.modifiers.new("ch", "BEVEL")
        m.width, m.segments, m.limit_method = chanfro, seg, "ANGLE"
        m.angle_limit = math.radians(angulo)
        m.harden_normals = True
    if suave:
        for f in ob.data.polygons:
            f.use_smooth = True
        ob.data.use_auto_smooth = True
        ob.data.auto_smooth_angle = math.radians(angulo)
    return ob


def malha(nome, verts, faces, mat=None, **k):
    me = bpy.data.meshes.new(nome)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return finalizar(ob, mat, **k)


def caixa(tam, pos, mat, ch=0.012, seg=2, rot=(0, 0, 0), nome="cx"):
    x, y, z = (t / 2 for t in tam)
    v = [(a, b, c) for a in (-x, x) for b in (-y, y) for c in (-z, z)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    ob = malha(nome, v, f, mat, chanfro=min(ch, min(tam) * 0.45), seg=seg)
    ob.location, ob.rotation_euler = pos, rot
    return ob


def cilindro(r, comp, pos, mat, eixo="X", n=32, ch=0.006, r2=None, nome="cil"):
    r2 = r if r2 is None else r2
    v, f = [], []
    for lado, raio in ((-1, r), (1, r2)):
        for i in range(n):
            a = 2 * math.pi * i / n
            v.append((lado * comp / 2, raio * math.cos(a), raio * math.sin(a)))
    f.append(tuple(range(n))[::-1])
    f.append(tuple(range(n, 2 * n)))
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    ob = malha(nome, v, f, mat, chanfro=ch, seg=2)
    ob.rotation_euler = {"X": (0, 0, 0), "Y": (0, 0, math.pi / 2), "Z": (0, -math.pi / 2, 0)}[eixo]
    ob.location = pos
    return ob


def tubo(pontos, r, mat, fechado=False, suave=True, nome="tubo", res=8):
    cu = bpy.data.curves.new(nome, "CURVE")
    cu.dimensions, cu.bevel_depth, cu.bevel_resolution = "3D", r, max(1, res // 4)
    cu.use_fill_caps = True
    s = cu.splines.new("NURBS" if suave and not fechado else "POLY")
    s.points.add(len(pontos) - 1)
    for p, c in zip(s.points, pontos):
        p.co = (*c, 1)
    s.use_cyclic_u = fechado
    if s.type == "NURBS":
        s.order_u, s.use_endpoint_u, s.resolution_u = 3, True, 6
    ob = bpy.data.objects.new(nome, cu)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    novo = bpy.data.objects.new(nome, me)
    bpy.context.collection.objects.link(novo)
    me.materials.clear()
    return finalizar(novo, mat, angulo=50)


def torno(perfil, mat, n=48, nome="torno", angulo=30):
    """Gira o perfil [(x, raio)] em volta do eixo X. `mat` pode ser lista, um por segmento."""
    k = len(perfil)
    v = [(x, r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n))
         for i in range(n) for x, r in perfil]
    f, idx = [], []
    for i in range(n):
        for j in range(k - 1):
            f.append((i * k + j, i * k + j + 1, ((i + 1) % n) * k + j + 1, ((i + 1) % n) * k + j))
            idx.append(j)
    ob = malha(nome, v, f, mat, suave=True, angulo=angulo)
    return ob


def loft(secoes, mat, tampas=(True, True), nome="loft", **k):
    n = len(secoes[0])
    v = [p for s in secoes for p in s]
    f = []
    for i in range(len(secoes) - 1):
        for j in range(n):
            f.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    if tampas[0]:
        f.append(tuple(range(n))[::-1])
    if tampas[1]:
        f.append(tuple(range((len(secoes) - 1) * n, len(secoes) * n)))
    return malha(nome, v, f, mat, **k)


def ret_redondo(l, a, r, n=6):
    """Contorno 2D de um retângulo l x a com cantos de raio r, centrado."""
    pts = []
    for cx, cy, a0 in ((l / 2 - r, a / 2 - r, 0), (-l / 2 + r, a / 2 - r, 90),
                       (-l / 2 + r, -a / 2 + r, 180), (l / 2 - r, -a / 2 + r, 270)):
        for i in range(n + 1):
            t = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return pts


def aplicar(ob):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    ob.modifiers.clear()
    ob.data = me
    return ob


def cortar(ob, cortador, op="DIFFERENCE"):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.object, m.operation, m.solver = cortador, op, "EXACT"
    aplicar(ob)
    bpy.data.objects.remove(cortador)
    return ob


def juntar(nome, obs, origem=(0, 0, 0)):
    for o in obs:
        aplicar(o)
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
    # join() perde o auto_smooth dos que entram; fixa as normais antes.
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.data.use_auto_smooth = True
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = nome
    ob.data.transform(Matrix.Translation(-Vector(origem)))
    ob.location = origem
    return ob


def espelhar(faz):
    return [o for s in (-1, 1) for o in faz(s)]


def interp(tab, x):
    for (x0, y0), (x1, y1) in zip(tab, tab[1:]):
        if x <= x1:
            t = max(0, (x - x0) / (x1 - x0))
            return y0 + (y1 - y0) * t
    return tab[-1][1]


# ------------------------------------------------------------------ cabine
CAB_TRAS, CAB_FRENTE = -0.13, 1.36
# altura -> (meia largura, frente, trás, raio do canto)
PERFIL_CAB = [
    (1.02, 0.97, CAB_FRENTE - 0.02, CAB_TRAS + 0.02, 0.12),
    (1.10, 1.03, CAB_FRENTE, CAB_TRAS, 0.15),
    (1.45, 1.055, CAB_FRENTE, CAB_TRAS, 0.17),
    (1.80, 1.05, CAB_FRENTE, CAB_TRAS, 0.18),
    (1.86, 1.035, CAB_FRENTE - 0.015, CAB_TRAS, 0.18),
    (2.50, 0.945, 1.10, CAB_TRAS + 0.05, 0.18),
    (2.58, 0.92, 1.05, CAB_TRAS + 0.07, 0.19),
    (2.645, 0.86, 0.97, CAB_TRAS + 0.13, 0.20),
    (2.69, 0.74, 0.84, CAB_TRAS + 0.25, 0.22),
    (2.715, 0.50, 0.60, CAB_TRAS + 0.46, 0.2),
]


def lado_x(z):
    return interp([(p[0], p[1]) for p in PERFIL_CAB], z)


def frente_y(z):
    return interp([(p[0], p[2]) for p in PERFIL_CAB], z)


def secao_cab(p, folga=0.0):
    z, mx, yf, yt, r = p
    l, a = 2 * (mx - folga), (yf - yt) - 2 * folga
    return [(x, y + (yf + yt) / 2, z) for x, y in ret_redondo(l, a, max(r - folga, 0.03), 7)]


def cabine():
    casca = loft([secao_cab(p) for p in PERFIL_CAB], None, nome="casca", angulo=28)
    casca.data.materials.append(MAT["Pintura"])
    casca.data.materials.append(MAT["Creme"])
    casca.data.materials.append(MAT["Interior"])
    dentro = [(1.10, *PERFIL_CAB[1][1:])] + PERFIL_CAB[2:8] + [(2.655, 0.74, 0.84, CAB_TRAS + 0.25, 0.22)]
    miolo = loft([secao_cab(p, 0.045) for p in dentro], None, nome="miolo")
    miolo.data.materials.append(MAT["Interior"])
    cortar(casca, miolo)

    obs = [casca]
    # Janelas: recorte, borracha e vidro no plano inclinado de cada lado.
    zb, zt = 1.90, 2.46

    def moldura(pts, vidro=True):
        c = sum((Vector(p) for p in pts), Vector()) / len(pts)
        obs.append(tubo(pts, 0.016, "Borracha", fechado=True, nome="borracha"))
        if vidro:
            v = malha("vidro", pts, [tuple(range(len(pts)))], "Vidro", suave=False)
            obs.append(v)
        return c

    def prisma(pts, d, mat=None):
        d = Vector(d)
        return loft([[Vector(p) - d for p in pts], [Vector(p) + d for p in pts]], mat, suave=False)

    # Para-brisa em duas folhas
    for s in (-1, 1):
        pts = []
        for u, w in ret_redondo(0.80, zt - zb, 0.09, 5):
            z = (zb + zt) / 2 + w
            aperto = 1 - 0.09 * (z - zb) / (zt - zb)
            pts.append((s * 0.425 + u * aperto - s * 0.012 * (z - zb), frente_y(z) - 0.012, z))
        cortar(casca, prisma(pts, (0, 0.12, 0)))
        moldura(pts)
    # Portas
    for s in (-1, 1):
        pts = []
        for u, w in ret_redondo(0.86, zt - zb, 0.09, 5):
            z = (zb + zt) / 2 + w
            y = 0.70 + u
            y = min(y, frente_y(z) - 0.17)
            pts.append((s * (lado_x(z) - 0.010), y, z))
        cortar(casca, prisma(pts, (0.12, 0, 0)))
        moldura(pts)
        # Quebra-vento
        obs.append(tubo([(s * (lado_x(z) - 0.008), 0.86, z) for z in (zb, 2.18, zt)], 0.011, "Borracha"))
        # Fresta da porta
        porta = []
        for u, w in ret_redondo(1.0, 1.44, 0.10, 6):
            z = 1.79 + w
            porta.append((s * (lado_x(z) - 0.0035), min(0.68 + u, frente_y(z) - 0.10), z))
        # Tubo escuro quase todo embutido: lê como fresta e não depende de booleano.
        obs.append(tubo(porta, 0.0055, "Borracha", fechado=True))
        obs.append(caixa((0.03, 0.15, 0.028), (s * 1.082, 0.29, 1.74), "Cromo", 0.012))
        obs.append(cilindro(0.017, 0.03, (s * 1.062, 0.36, 1.68), "Cromo", ch=0.004))
        for z in (1.36, 2.02):
            obs.append(cilindro(0.017, 0.09, (s * (lado_x(z) + 0.004), 1.205, z), "Pintura", "Z"))
        # Friso
        obs.append(caixa((0.014, 1.30, 0.022), (s * 1.056, 0.60, 1.60), "Cromo", 0.006))
        # Estribo
        obs.append(caixa((0.30, 0.86, 0.035), (s * 0.97, 0.66, 0.80), "Aco", 0.010))
        for y in (0.32, 1.0):
            obs.append(caixa((0.22, 0.04, 0.22), (s * 0.90, y, 0.91), "Aco", 0.008))
        for y in [0.30 + i * 0.09 for i in range(9)]:
            obs.append(caixa((0.25, 0.022, 0.012), (s * 0.97, y, 0.822), "Aco", 0.004))
        # Espelho
        obs.append(tubo([(s * 1.03, 1.10, 2.36), (s * 1.24, 1.20, 2.38), (s * 1.30, 1.21, 2.30),
                         (s * 1.30, 1.21, 1.98), (s * 1.22, 1.20, 1.90), (s * 1.04, 1.12, 1.93)], 0.011, "Aco"))
        obs.append(caixa((0.20, 0.045, 0.36), (s * 1.31, 1.225, 2.14), "Aco", 0.02, 3))
        obs.append(caixa((0.17, 0.006, 0.32), (s * 1.31, 1.200, 2.14), "Espelho", 0.002))
    # Vigia traseira
    pts = [(u, interp([(p[0], p[3]) for p in PERFIL_CAB], 2.18 + w) + 0.012, 2.18 + w)
           for u, w in ret_redondo(1.05, 0.40, 0.08, 5)]
    cortar(casca, prisma(pts, (0, 0.12, 0)))
    moldura(pts)
    # Teto creme, em dois tons como nos caminhões antigos
    for f in casca.data.polygons:
        if f.material_index == 0 and f.center.z > 2.47 and f.normal.z > -0.2:
            f.material_index = 1
    # Quebra-sol externo
    for sinal in (-1, 1):
        a = [(sinal * x, frente_y(2.52) + dy, 2.52 + dz) for x, dy, dz in
             ((0.02, 0.02, 0.03), (0.82, 0.00, 0.02), (0.80, 0.20, -0.06), (0.02, 0.24, -0.05))]
        q = malha("sol", a, [(0, 1, 2, 3)], "Creme")
        q.modifiers.new("s", "SOLIDIFY").thickness = 0.014
        obs.append(q)
    for x in (-0.62, -0.31, 0, 0.31, 0.62):
        obs.append(caixa((0.10, 0.055, 0.035), (x, 0.90, 2.672), "Pisca", 0.015, 3))
    for x in (-0.23, 0.23):  # cornetas
        t = torno([(-0.16, 0.012), (-0.05, 0.016), (0.10, 0.03), (0.17, 0.062), (0.175, 0.058), (0.10, 0.02)], "Cromo", 20)
        t.rotation_euler, t.location = (0, 0, math.pi / 2), (x, 0.62, 2.80)
        obs += [t, caixa((0.03, 0.05, 0.09), (x, 0.60, 2.75), "Aco", 0.006)]
    # Limpadores
    for s in (-1, 1):
        # Em repouso, deitados no pé do vidro: não atrapalham a vista da cabine.
        f = lambda x, z, dy: (s * x, frente_y(z) + dy, z)
        obs.append(tubo([f(0.74, 1.885, 0.01), f(0.52, 1.915, 0.026), f(0.32, 1.945, 0.020)], 0.006, "Aco", suave=False))
        obs.append(tubo([f(0.56, 1.932, 0.010), f(0.10, 1.965, 0.010)], 0.007, "Borracha", suave=False))
    # Snorkel e escapamento vertical
    obs.append(tubo([(1.0, 1.52, 1.62), (1.08, 1.45, 1.75), (1.09, 1.33, 1.95), (1.04, 1.14, 2.42), (1.03, 1.12, 2.62)], 0.042, "Aco", res=16))
    obs.append(cilindro(0.085, 0.15, (1.03, 1.12, 2.68), "Aco", "Z"))
    obs.append(tubo([(-0.55, -0.20, 0.78), (-0.92, -0.235, 0.80), (-0.98, -0.235, 1.0), (-0.98, -0.235, 1.3)], 0.045, "Aco", res=16))
    obs.append(cilindro(0.082, 0.95, (-0.98, -0.235, 1.78), "Aco", "Z"))
    for i in range(12):  # protetor furado, sugerido por anéis
        obs.append(cilindro(0.090, 0.014, (-0.98, -0.235, 1.36 + i * 0.076), "Cromo", "Z", 24, 0.003))
    obs.append(tubo([(-0.98, -0.235, 2.2), (-0.98, -0.235, 2.72), (-0.98, -0.30, 2.84), (-0.98, -0.37, 2.88)], 0.043, "Cromo", res=16))
    return obs


def interior():
    obs = [caixa((1.92, 1.30, 0.05), (0, 0.62, 1.13), "Interior", 0.01)]
    # Painel: chapa curva com capelinha
    sec = [(1.235, 1.93), (1.02, 1.90), (0.965, 1.86), (0.955, 1.72), (1.0, 1.58), (1.235, 1.56)]
    obs.append(loft([[(x, y, z) for y, z in sec] for x in (-0.95, 0.95)], "Pintura", chanfro=0.02, seg=3))
    obs.append(loft([[(-0.42 + u, y, 1.80 + w * k) for u, w in ret_redondo(0.52, 0.24, 0.1, 6)]
                     for y, k in ((1.0, 1.0), (0.92, 1.0))], "Interior", chanfro=0.008))
    for x, r in ((-0.53, 0.088), (-0.31, 0.088)):
        obs.append(cilindro(r, 0.012, (x, 0.916, 1.80), "Mostrador", "Y", 32, 0.002))
        t = torno([(-0.012, r - 0.004), (-0.012, r + 0.008), (0.008, r + 0.008)], "Cromo", 32)
        t.rotation_euler, t.location = (0, 0, math.pi / 2), (x, 0.912, 1.80)
        obs.append(t)
    obs.append(caixa((0.42, 0.02, 0.15), (0.45, 0.953, 1.72), "Interior", 0.01))
    obs.append(caixa((0.10, 0.02, 0.02), (0.45, 0.942, 1.76), "Cromo", 0.006))
    obs.append(caixa((0.20, 0.02, 0.07), (0.0, 0.95, 1.78), "Aco", 0.008))
    for x in (-0.05, 0.05):
        obs.append(cilindro(0.014, 0.03, (x, 0.935, 1.78), "Cromo", "Y", 16, 0.003))
    # Banco inteiriço com gomos
    for i in range(7):
        x = -0.78 + i * 0.26
        obs.append(caixa((0.262, 0.52, 0.15), (x, 0.30, 1.44), "Banco", 0.05, 4))
        obs.append(caixa((0.262, 0.13, 0.58), (x, 0.045, 1.76), "Banco", 0.05, 4, rot=(0.16, 0, 0)))
    obs.append(caixa((1.84, 0.46, 0.22), (0, 0.29, 1.25), "Interior", 0.02))
    # Alavancas e pedais
    for x, y, h in ((0.02, 0.72, 0.52), (0.15, 0.70, 0.34)):
        obs.append(tubo([(x, y, 1.15), (x, y - 0.02, 1.15 + h * 0.6), (x - 0.02, y - 0.09, 1.15 + h)], 0.010, "Cromo"))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.028, segments=16, ring_count=10, location=(x - 0.02, y - 0.09, 1.16 + h))
        obs.append(finalizar(bpy.context.object, "Borracha"))
    for x in (-0.62, -0.44, -0.28):
        obs.append(caixa((0.08, 0.02, 0.10), (x, 1.02, 1.30), "Borracha", 0.006, rot=(0.5, 0, 0)))
    obs.append(caixa((0.24, 0.03, 0.07), (0, 1.02, 2.42), "Aco", 0.012))
    # Coluna de direção
    obs.append(tubo([(-0.42, 1.02, 1.55), (-0.42, 0.72, 1.745)], 0.026, "Interior", suave=False))
    return obs


def volante():
    t = 0.43
    obs = []
    anel = [(math.cos(a) * 0.215, math.sin(a) * 0.215, 0) for a in [i * math.tau / 48 for i in range(48)]]
    obs.append(tubo(anel, 0.0145, "Borracha", fechado=True, res=12))
    for a in (90, 210, 330):
        a = math.radians(a)
        obs.append(tubo([(0, 0, -0.02), (math.cos(a) * 0.21, math.sin(a) * 0.21, 0)], 0.009, "Cromo", suave=False))
    obs.append(cilindro(0.045, 0.04, (0, 0, -0.012), "Creme", "Z", 24, 0.01))
    return juntar("Volante", obs)


# ------------------------------------------------------------------ dianteira
def capo():
    obs = []
    # y, meia largura embaixo, meia largura em cima, topo, base
    est = [(1.34, 0.70, 0.62, 1.83, 1.12), (1.60, 0.67, 0.58, 1.815, 1.12), (2.00, 0.61, 0.51, 1.775, 1.12),
           (2.40, 0.555, 0.45, 1.725, 1.12), (2.75, 0.51, 0.405, 1.665, 1.12), (2.92, 0.49, 0.375, 1.62, 1.12),
           (2.985, 0.475, 0.34, 1.57, 1.12)]
    secs = []
    for y, b, c, t, z0 in est:
        meio = [(b, z0), (b, z0 + 0.20), (b - 0.004, z0 + 0.34), (b * 0.985, t - 0.20), (b * 0.95, t - 0.12),
                (c + (b - c) * 0.55, t - 0.055), (c * 0.86, t - 0.020), (c * 0.55, t - 0.003), (c * 0.2, t + 0.007)]
        secs.append([(x, y, z) for x, z in meio] + [(-x, y, z) for x, z in reversed(meio)])
    c = loft(secs, "Pintura", nome="capo", angulo=40)
    obs.append(c)
    # Vinco central e emblema
    obs.append(tubo([(0, 1.36, 1.843), (0, 2.0, 1.787), (0, 2.75, 1.677), (0, 2.96, 1.61)], 0.012, "Cromo"))
    obs.append(caixa((0.035, 0.20, 0.06), (0, 2.88, 1.665), "Cromo", 0.016, 3, rot=(-0.2, 0, 0)))
    for s in (-1, 1):
        for i in range(7):  # aletas
            y = 1.60 + i * 0.105
            x = interp([(e[0], e[1]) for e in est], y)
            obs.append(caixa((0.024, 0.030, 0.24), (s * (x + 0.002), y, 1.46), "Pintura", 0.011, 3, rot=(0, 0, s * 0.35)))
        obs.append(caixa((0.02, 0.11, 0.025), (s * 0.545, 2.44, 1.40), "Cromo", 0.007))
    # Grade: moldura creme e barras cromadas
    mold = [(u, 2.985, 1.335 + w) for u, w in ret_redondo(0.90, 0.46, 0.13, 8)]
    ext = [(u, 2.965, 1.335 + w) for u, w in ret_redondo(1.00, 0.56, 0.16, 8)]
    fr = [(u, 3.02, 1.335 + w) for u, w in ret_redondo(0.94, 0.50, 0.145, 8)]
    fd = [(u, 2.955, 1.335 + w) for u, w in ret_redondo(0.86, 0.42, 0.12, 8)]
    obs.append(loft([ext, fr, mold, fd], "Creme", tampas=(False, False), nome="moldura", angulo=50))
    obs.append(malha("fundo", fd, [tuple(range(len(fd)))], "Interior", suave=False))
    for i in range(6):
        w = 1.165 + i * 0.068
        larg = 0.88 if 0 < i < 5 else 0.78
        obs.append(caixa((larg, 0.03, 0.026), (0, 2.985, w), "Cromo", 0.010, 3))
    obs.append(caixa((0.035, 0.03, 0.42), (0, 2.99, 1.335), "Cromo", 0.010, 3))
    # Para-lamas: casca varrida ao redor da roda
    def paralama(s):
        ang = [(-28 + 8 * i) for i in range(28)]
        secs = []
        for a in ang:
            t = math.radians(a)
            # Mais baixo e comprido atrás, onde vira estribo.
            ry = 0.70 + 0.16 * max(0, math.cos(t)) * 0 + 0.10 * max(0, -math.cos(t))
            rz = 0.66
            cy, cz = 2.0 + math.cos(t) * ry, 0.60 + math.sin(t) * rz
            if a < 0:
                cz = 0.60 + math.sin(t) * 0.55
            ny, nz = math.cos(t), math.sin(t)
            # x a partir do cofre até a borda; altura relativa à curva
            perfil = [(0.50, 0.0), (0.62, 0.045), (0.80, 0.075), (0.98, 0.070), (1.09, 0.045), (1.15, 0.0),
                      (1.168, -0.05), (1.162, -0.085), (1.145, -0.085), (1.150, -0.05), (1.13, -0.012),
                      (1.07, 0.02), (0.96, 0.045), (0.80, 0.05), (0.62, 0.02), (0.50, -0.025)]
            secs.append([(s * x, cy + ny * h, cz + nz * h) for x, h in perfil])
        p = [loft(secs, "Pintura", nome="paralama", angulo=60)]
        # Saia que fecha o vão entre para-lama e cofre
        p.append(caixa((0.03, 1.55, 0.40), (s * 0.505, 2.12, 1.18), "Aco", 0.01))
        # Farol
        f = torno([(-0.16, 0.05), (-0.13, 0.10), (-0.05, 0.135), (0.03, 0.142), (0.05, 0.138)], "Pintura", 36)
        ar = torno([(0.028, 0.150), (0.055, 0.146), (0.062, 0.128), (0.05, 0.118), (0.02, 0.118)], "Cromo", 36)
        l = torno([(0.03, 0.122), (0.055, 0.09), (0.068, 0.045), (0.071, 0.001)], "Farol", 36)
        re = torno([(0.028, 0.120), (-0.01, 0.09), (-0.05, 0.03), (-0.05, 0.001)], "Cromo", 28)
        for o in (f, ar, l, re):
            o.rotation_euler, o.location = (0, 0, math.pi / 2), (s * 0.78, 2.80, 1.23)
            p.append(o)
        p.append(caixa((0.075, 0.11, 0.05), (s * 0.99, 2.60, 1.235), "Pisca", 0.02, 3, rot=(-0.55, 0, 0)))
        # Barrento
        p.append(caixa((0.44, 0.012, 0.30), (s * 0.93, 1.17, 0.62), "Borracha", 0.004))
        return p
    obs += espelhar(paralama)
    # Para-choque de viga com guincho
    perfil = [(-0.16, 0.0), (-0.16, 0.05), (0.16, 0.05), (0.16, 0.0), (0.13, 0.0), (0.13, 0.03), (-0.13, 0.03), (-0.13, 0.0)]
    def viga(x):
        recuo = 0.13 * max(0, (abs(x) - 0.62) / 0.5) ** 1.6
        return [(x, 3.16 - recuo + d, 0.83 + z) for z, d in perfil]
    obs.append(loft([viga(x) for x in (-1.12, -1.0, -0.88, -0.75, -0.62, 0, 0.62, 0.75, 0.88, 1.0, 1.12)], "Creme", chanfro=0.008, angulo=40, nome="viga"))
    for s in (-1, 1):
        obs.append(caixa((0.09, 0.42, 0.14), (s * 0.40, 3.0, 0.83), "Aco", 0.01))
        obs.append(tubo([(s * 0.62, 3.20, 0.80), (s * 0.62, 3.29, 0.80), (s * 0.62, 3.29, 0.88), (s * 0.62, 3.20, 0.88)], 0.018, "Aco"))
        obs.append(cilindro(0.075, 0.03, (s * 0.88, 3.225, 0.87), "Farol", "Y", 28, 0.008))
        obs.append(cilindro(0.085, 0.05, (s * 0.88, 3.20, 0.87), "Aco", "Y", 28, 0.008))
    obs.append(caixa((0.72, 0.30, 0.035), (0, 3.19, 1.005), "Aco", 0.008))
    for x in (-0.27, 0.27):
        obs.append(caixa((0.045, 0.22, 0.20), (x, 3.18, 1.10), "Aco", 0.012))
    obs.append(cilindro(0.07, 0.50, (0, 3.18, 1.10), "Aco", "X", 32))
    for i in range(16):  # cabo enrolado
        a = torno([(-0.012, 0.074), (-0.006, 0.084), (0.006, 0.084), (0.012, 0.074)], "Aco", 24)
        a.location = (-0.21 + i * 0.028, 3.18, 1.10)
        obs.append(a)
    obs.append(cilindro(0.085, 0.14, (0.37, 3.18, 1.10), "Aco", "X", 28, 0.012))
    obs.append(caixa((0.34, 0.03, 0.075), (0, 3.325, 0.93), "Aco", 0.01))
    obs.append(caixa((0.42, 0.012, 0.13), (0, 3.222, 0.80), "Placa", 0.004))
    # Fundo do cofre: fecha a vista por baixo e segura o motor
    obs.append(caixa((0.62, 0.95, 0.42), (0, 2.05, 0.98), "Aco", 0.06, 3))
    obs.append(cilindro(0.24, 0.05, (0, 2.80, 1.28), "Aco", "Y", 24))
    return obs


# ------------------------------------------------------------------ chassi e carroceria
def chassi():
    obs = []
    for s in (-1, 1):
        x = s * 0.40
        obs.append(caixa((0.07, 6.35, 0.20), (x, -0.28, 0.87), "Aco", 0.008))
        for y in (2.0, -2.0):  # feixe de molas
            n = 7 if y < 0 else 5
            for i in range(n):
                c = 0.62 - i * 0.075
                p = [(s * 0.52, y + t * c, 0.66 - 0.014 * i + 0.10 * t * t * (c / 0.62) ** 2) for t in (-1, -0.6, -0.2, 0.2, 0.6, 1)]
                v, f = [], []
                for q in p:
                    v += [(q[0] - 0.035, q[1], q[2]), (q[0] + 0.035, q[1], q[2]), (q[0] + 0.035, q[1], q[2] + 0.011), (q[0] - 0.035, q[1], q[2] + 0.011)]
                for j in range(5):
                    a = j * 4
                    f += [(a + k, a + (k + 1) % 4, a + 4 + (k + 1) % 4, a + 4 + k) for k in range(4)]
                f += [(0, 1, 2, 3), (20, 21, 22, 23)]
                obs.append(malha("mola", v, f, "Aco", chanfro=0.002, seg=1))
            for e in (-0.62, 0.62):
                obs.append(cilindro(0.03, 0.10, (s * 0.52, y + e, 0.77), "Aco", "X", 16))
                obs.append(caixa((0.05, 0.07, 0.13), (s * 0.49, y + e, 0.82), "Aco", 0.01))
        # Amortecedor dianteiro
        obs.append(cilindro(0.035, 0.36, (s * 0.60, 1.78, 0.80), "Aco", "Z", 20))
    for y in (2.9, 1.2, 0.1, -1.0, -2.0, -3.35):
        obs.append(caixa((0.80, 0.09, 0.14), (0, y, 0.87), "Aco", 0.01))
    # Câmbio, caixa de transferência e cardãs
    obs.append(caixa((0.36, 0.70, 0.36), (0, 1.25, 0.88), "Aco", 0.07, 3))
    obs.append(caixa((0.44, 0.34, 0.34), (0.03, 0.25, 0.76), "Aco", 0.06, 3))
    for y0, y1 in ((0.08, -1.72), (0.42, 1.75)):
        obs.append(tubo([(0.03, y0, 0.70), (0.0, y1, 0.56)], 0.038, "Aco", suave=False, res=16))
    # Tanque cromado, caixa de ferramentas e bateria
    obs.append(cilindro(0.27, 0.92, (0.80, -0.62, 0.80), "Aco", "Y", 40, 0.03))
    for y in (-0.92, -0.32):
        obs.append(cilindro(0.278, 0.05, (0.80, y, 0.80), "Cromo", "Y", 40, 0.004))
    obs.append(cilindro(0.05, 0.05, (0.80, -0.40, 1.08), "Cromo", "Z", 20))
    obs.append(caixa((0.42, 0.80, 0.40), (-0.82, -0.72, 0.84), "Aco", 0.02))
    obs.append(caixa((0.02, 0.10, 0.03), (-1.035, -0.72, 0.92), "Cromo", 0.006))
    # Para-lamas traseiros e barrentos
    for s in (-1, 1):
        secs = []
        for i in range(13):
            t = math.radians(20 + i * 11.7)
            cy, cz = -2.0 + math.cos(t) * 0.68, 0.545 + math.sin(t) * 0.60
            secs.append([(s * x, cy + math.cos(t) * h, cz + math.sin(t) * h) for x, h in
                         ((0.56, 0), (1.22, 0), (1.235, -0.03), (1.225, -0.03), (1.21, -0.012), (0.56, -0.012))])
        obs.append(loft(secs, "Aco", angulo=50))
        obs.append(caixa((0.60, 0.012, 0.52), (s * 0.92, -2.70, 0.58), "Borracha", 0.004))
    # Travessa traseira, lanternas e placa
    obs.append(caixa((2.30, 0.09, 0.20), (0, -3.70, 0.86), "Creme", 0.012))
    for s in (-1, 1):
        for i, m in enumerate(("Lanterna", "Pisca", "Re")):
            x = s * (0.98 - i * 0.17)
            obs.append(cilindro(0.062, 0.03, (x, -3.755, 0.86), m, "Y", 28, 0.010))
            obs.append(cilindro(0.070, 0.02, (x, -3.747, 0.86), "Cromo", "Y", 28, 0.004))
        obs.append(caixa((0.07, 0.30, 0.10), (s * 0.40, -3.55, 0.87), "Aco", 0.008))
    obs.append(caixa((0.42, 0.012, 0.13), (0, -3.752, 0.86), "Placa", 0.004))
    # Cavalete/ganchos de amarração
    for s in (-1, 1):
        for y in [-0.55 - i * 0.62 for i in range(6)]:
            obs.append(tubo([(s * 1.19, y - 0.04, 1.17), (s * 1.24, y - 0.03, 1.12), (s * 1.24, y + 0.03, 1.12), (s * 1.19, y + 0.04, 1.17)], 0.008, "Aco"))
    return obs


def carroceria():
    """Carroceria de madeira com fueiros, no jeito das oficinas do interior."""
    obs = []
    y0, y1 = -0.26, -3.82
    comp = y0 - y1
    ym = (y0 + y1) / 2
    for s in (-1, 1):  # vigas longitudinais
        obs.append(caixa((0.12, comp - 0.26, 0.13), (s * 0.40, ym + 0.12, 1.04), "Madeira", 0.010))
    for i in range(8):
        obs.append(caixa((2.36, 0.09, 0.09), (0, y0 - 0.12 - i * (comp - 0.24) / 7, 1.15), "Madeira", 0.008))
    for i in range(12):  # assoalho
        x = -1.10 + i * 0.20
        obs.append(caixa((0.192, comp, 0.036), (x, ym, 1.215), "Madeira", 0.005))
    for s in (-1, 1):
        obs.append(caixa((0.05, comp + 0.02, 0.10), (s * 1.215, ym, 1.20), "Aco", 0.010))
    alturas = [(1.335, 0.20), (1.555, 0.20), (1.775, 0.20), (1.965, 0.14)]

    def tabua(tam, pos, eixo_y, faixa):
        t = caixa(tam, pos, "Filete", 0.008)
        aplicar(t)
        uv = t.data.uv_layers.new(name="UVMap")
        larg = tam[1] if eixo_y else tam[0]
        for lp in t.data.loops:
            c = t.data.vertices[lp.vertex_index].co
            # u em metros (a textura repete a cada 1,2 m); v escolhe a faixa pintada.
            u = (c.y if eixo_y else c.x) / 1.2 + 0.5
            v = (faixa + min(max(c.z / tam[2] + 0.5, 0.01), 0.99)) / 4
            uv.data[lp.index].uv = (u, v)
        return t
    for k, (z, h) in enumerate(alturas):
        for s in (-1, 1):
            obs.append(tabua((0.032, comp - 0.02, h), (s * 1.185, ym, z), True, k))
        obs.append(tabua((2.33, 0.032, h), (0, y1 + 0.018, z), False, k))
        obs.append(tabua((2.33, 0.032, h), (0, y0 - 0.018, z), False, k))
    for s in (-1, 1):
        for i in range(7):  # fueiros
            y = y0 - 0.10 - i * (comp - 0.20) / 6
            obs.append(caixa((0.035, 0.075, 0.92), (s * 1.222, y, 1.60), "Creme", 0.008))
            for z in (1.335, 1.555, 1.775, 1.965):
                obs.append(cilindro(0.013, 0.016, (s * 1.245, y, z), "Aco", "X", 12, 0.004))
        for y in (y0 - 0.02, y1 + 0.02):
            obs.append(caixa((0.06, 0.06, 0.95), (s * 1.19, y, 1.60), "Aco", 0.008))
    for x in (-0.6, 0, 0.6):
        obs.append(caixa((0.075, 0.035, 0.86), (x, y1 - 0.012, 1.60), "Creme", 0.008))
    # Malhal: grade que protege a cabine
    for x in (-1.10, -0.55, 0, 0.55, 1.10):
        obs.append(caixa((0.06, 0.05, 0.62), (x, y0 + 0.03, 2.32), "Aco", 0.008))
    for z in (2.18, 2.40, 2.62):
        obs.append(caixa((2.30, 0.045, 0.06), (0, y0 + 0.03, z), "Aco", 0.010))
    return obs


# ------------------------------------------------------------------ rodas e eixos
def pneu(x, larg):
    r, m = 0.52, larg / 2
    perfil = [(-m + 0.035, 0.265), (-m + 0.012, 0.285), (-m - 0.004, 0.34), (-m - 0.006, 0.40), (-m + 0.004, 0.445),
              (-m + 0.022, 0.478), (-m + 0.05, 0.492), (0, 0.497), (m - 0.05, 0.492), (m - 0.022, 0.478),
              (m - 0.004, 0.445), (m + 0.006, 0.40), (m + 0.004, 0.34), (m - 0.012, 0.285), (m - 0.035, 0.265)]
    obs = [torno(perfil, "Pneu", 64, angulo=50)]
    for rr in (0.318, 0.425):  # frisos na lateral
        for s in (-1, 1):
            obs.append(torno([(s * (m + 0.001), rr - 0.006), (s * (m + 0.0085), rr), (s * (m + 0.001), rr + 0.006)], "Pneu", 64))
    N = 22
    for i in range(N):  # garras em espinha de peixe
        for s in (-1, 1):
            a = math.tau * (i + (0.5 if s > 0 else 0)) / N
            comp = m + 0.012
            v, f = [], []
            passos = 4
            for j in range(passos + 1):
                t = j / passos
                xx = s * (0.012 + t * comp)
                aa = a + 0.105 * (t ** 0.8)
                teto = r - 0.004 * t if t < 0.99 else r - 0.016
                base = 0.47 if t < 0.99 else 0.40
                meia = 0.036 + 0.010 * t
                for da, rr in ((-meia, base), (meia, base), (meia * 0.80, teto), (-meia * 0.80, teto)):
                    v.append((xx, rr * math.cos(aa + da), rr * math.sin(aa + da)))
            for j in range(passos):
                b = j * 4
                f += [(b + k, b + (k + 1) % 4, b + 4 + (k + 1) % 4, b + 4 + k) for k in range(4)]
            f += [(0, 1, 2, 3), tuple(passos * 4 + k for k in range(4))]
            obs.append(malha("garra", v, f, "Pneu", chanfro=0.006, seg=1, angulo=40))
    for o in obs:
        o.location.x = x
    return obs


def aro(x, s, larg, fundo):
    """`s` = lado de fora; `fundo` = quanto o disco entra (roda traseira) ou sai (dianteira)."""
    m = larg / 2
    obs = [torno([(-m + 0.03, 0.272), (-m + 0.025, 0.285), (-m + 0.018, 0.275), (-m + 0.03, 0.255), (-0.03, 0.235),
                  (0.03, 0.235), (m - 0.03, 0.255), (m - 0.018, 0.275), (m - 0.025, 0.285), (m - 0.03, 0.272)], "Creme", 48, angulo=40)]
    d = fundo * s
    disco = torno([(d * 0.2 - 0.006, 0.236), (d * 0.6 - 0.006, 0.205), (d - 0.006, 0.165), (d - 0.006, 0.07),
                   (d + 0.006, 0.07), (d + 0.006, 0.165), (d * 0.6 + 0.006, 0.205), (d * 0.2 + 0.006, 0.236)], "Creme", 48, angulo=40)
    for i in range(8):
        a = math.tau * i / 8
        cortar(disco, cilindro(0.027, 0.3, (d * 0.7, 0.193 * math.cos(a), 0.193 * math.sin(a)), None, "X", 16, 0))
    disco.data.materials.clear()
    disco.data.materials.append(MAT["Creme"])
    finalizar(disco, "Creme", angulo=40)
    obs.append(disco)
    for o in obs:
        o.location.x = x
    return obs


def cubo(x, s):
    obs = [torno([(x, 0.10), (x + s * 0.03, 0.10), (x + s * 0.045, 0.085), (x + s * 0.12, 0.075), (x + s * 0.135, 0.06),
                  (x + s * 0.14, 0.001)], "Aco", 28)]
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        obs.append(cilindro(0.014, 0.035, (x + s * 0.015, 0.125 * math.cos(a), 0.125 * math.sin(a)), "Cromo", "X", 6, 0.003))
    return obs


def rodas():
    # Rodas olhando para a direita (+X fora); o Godot gira 180° para o lado esquerdo.
    d = juntar("RodaDianteira", pneu(0, 0.30) + aro(0, 1, 0.30, 0.10) + cubo(0.10, 1)
               + [cilindro(0.19, 0.12, (-0.07, 0, 0), "Aco", "X", 28)])
    t = juntar("RodaTraseira", pneu(0.165, 0.27) + pneu(-0.165, 0.27) + aro(0.165, 1, 0.27, -0.12) + aro(-0.165, -1, 0.27, -0.12)
               + cubo(0.045, 1) + [cilindro(0.19, 0.10, (-0.20, 0, 0), "Aco", "X", 28)])
    return d, t


def eixo_rigido(nome, dx):
    # Centro na altura do cubo; comprimento cobre a distância entre as rodas.
    obs = [cilindro(0.062, 1.62, (0, 0, 0), "Aco", "X", 24)]
    dif = torno([(-0.13, 0.05), (-0.115, 0.13), (-0.05, 0.185), (0.05, 0.185), (0.115, 0.13), (0.13, 0.05)], "Aco", 32, angulo=50)
    dif.location.x = dx
    obs.append(dif)
    obs.append(cilindro(0.07, 0.22, (dx, 0.20 if nome == "EixoTraseiro" else -0.20, 0.01), "Aco", "Y", 20, 0.01))
    for i in range(10):
        a = math.tau * i / 10
        obs.append(cilindro(0.011, 0.02, (dx + 0.12 * math.cos(a), (-0.165 if nome == "EixoTraseiro" else 0.165), 0.12 * math.sin(a)), "Aco", "Y", 6, 0.002))
    for s in (-1, 1):
        obs.append(caixa((0.10, 0.13, 0.12), (s * 0.52, 0, 0.05), "Aco", 0.012))
    return juntar(nome, obs)


def texto(frase, tam, pos, mat, rot, extr=0.006):
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body, cu.size, cu.extrude, cu.align_x, cu.align_y = frase, tam, extr, "CENTER", "CENTER"
    cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = 0.0012, 1, 3
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.collection.objects.link(ob)
    ob.location, ob.rotation_euler = pos, rot
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    novo = bpy.data.objects.new("txt", me)
    novo.matrix_world = ob.matrix_world.copy()
    bpy.context.collection.objects.link(novo)
    bpy.data.objects.remove(ob)
    me.materials.clear()
    return finalizar(novo, mat, angulo=30)


def letreiros():
    h = math.pi / 2
    obs = [texto("DEVAGAR EU CHEGO  ·  COM PRESSA EU ATOLO", 0.082, (0, -3.752, 0.985), "Pintura", (h, 0, 0), 0.002)]
    obs.append(caixa((2.30, 0.02, 0.13), (0, -3.738, 0.985), "Creme", 0.006))
    for s in (-1, 1):
        obs.append(texto("TROPEIRO", 0.085, (s * 0.603, 2.12, 1.655), "Cromo", (h, 0, s * h + s * 0.14)))
        obs.append(texto("ATL-1400", 0.10, (0, 3.230 if s > 0 else -3.760, 0.80 if s > 0 else 0.86), "Aco",
                         (h, 0, math.pi if s > 0 else 0), 0.001))
    return obs


# ------------------------------------------------------------------ montagem
corpo = juntar("Corpo", cabine() + capo() + chassi() + carroceria() + letreiros())
inter = juntar("Interior", interior())
vol = volante()
rd, rt = rodas()
ed, et = eixo_rigido("EixoDianteiro", 0.18), eixo_rigido("EixoTraseiro", 0.0)
# Volante: inclinado, com o eixo de giro no Z local.
vol.location, vol.rotation_euler = (-0.42, 0.70, 1.757), (math.radians(57), 0, 0)

total = 0
for o in (corpo, inter, vol, rd, rt, ed, et):
    o.data.calc_loop_triangles()
    print(f"{o.name}: {len(o.data.loop_triangles)} triângulos")
bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/caminhao.glb"), export_apply=True,
                          export_yup=True, export_tangents=False, export_materials="EXPORT")

# ------------------------------------------------------------------ prévia opcional
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if args:
    for x, y, src in ((-0.98, 2, rd), (0.98, 2, rd), (-0.92, -2, rt), (0.92, -2, rt)):
        c = src.copy()
        c.location, c.rotation_euler = (x, y, 0.52), (0, 0, math.pi if x < 0 else 0)
        bpy.context.collection.objects.link(c)
    rd.hide_render = rt.hide_render = True
    ed.location, et.location = (0, 2, 0.52), (0, -2, 0.52)
    bpy.ops.mesh.primitive_plane_add(size=60)
    bpy.context.object.data.materials.append(MAT["Interior"])
    cena = bpy.context.scene
    w = bpy.data.worlds.new("w")
    cena.world = w
    w.use_nodes = True
    ceu = w.node_tree.nodes.new("ShaderNodeTexSky")
    ceu.sun_elevation, ceu.sun_rotation = math.radians(35), math.radians(200)
    w.node_tree.links.new(ceu.outputs[0], w.node_tree.nodes["Background"].inputs[0])
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.12
    cams = {"frente": ((5.2, 7.2, 2.3), (0, 0.4, 1.25), 38), "tras": ((-5.0, -7.6, 2.8), (0, -0.4, 1.2), 38),
            "lado": ((10.5, 0, 1.7), (0, 0, 1.3), 42), "cabine": ((-0.42, 0.18, 2.13), (-0.30, 3, 1.75), 20),
            "nariz": ((1.6, 5.2, 1.6), (0, 2.6, 1.3), 40)}
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cena.camera = cam
    cena.render.engine = "CYCLES"
    cena.cycles.samples, cena.cycles.use_denoising = 24, False
    cena.view_settings.view_transform = "AgX"
    cena.render.resolution_x, cena.render.resolution_y = 900, 560
    for nome in (args[1:] or ["frente", "tras"]):
        p, alvo, lente = cams[nome]
        cam.location, cam.data.lens = p, lente
        cam.rotation_euler = (Vector(alvo) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cena.render.filepath = args[0].replace(".png", f"_{nome}.png")
        bpy.ops.render.render(write_still=True)
