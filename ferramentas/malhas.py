"""Peças básicas de modelagem no Blender, usadas pelos geradores de modelo.

Importar este módulo esvazia a cena e cria os materiais. +Y é a frente, +Z é cima."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
CORES = {
    "Pano": (0.45, 0.03, 0.01, 0.85, 0), "Chama": (1.0, 0.6, 0.2, 0.3, 0),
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
    # Cargas e ancoragem (scripts/mundo/objetos.gd)
    "Juta": (0.40, 0.27, 0.13, 0.95, 0.0), "Telha": (0.42, 0.10, 0.04, 0.85, 0.0),
    "Casca": (0.14, 0.09, 0.06, 0.95, 0.0), "Miolo": (0.55, 0.36, 0.18, 0.8, 0.0),
    "Amarelo": (0.62, 0.30, 0.03, 0.4, 0.0), "Concreto": (0.35, 0.33, 0.30, 0.9, 0.0),
    "Saco": (0.62, 0.60, 0.52, 0.8, 0.0), "Kraft": (0.36, 0.25, 0.14, 0.85, 0.0), "Tijolo": (0.42, 0.13, 0.06, 0.9, 0.0),
    "Brita": (0.26, 0.25, 0.24, 0.95, 0.0), "Isopor": (0.72, 0.73, 0.72, 0.6, 0.0), "Bronze": (0.42, 0.24, 0.08, 0.32, 1.0),
    "Verde": (0.05, 0.13, 0.08, 0.35, 0.0), "Lona": (0.09, 0.11, 0.07, 0.85, 0.0), "Azul": (0.03, 0.12, 0.25, 0.35, 0.0),
    "Tomate": (0.50, 0.03, 0.012, 0.25, 0.0), "Folha": (0.09, 0.20, 0.03, 0.6, 0.0),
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


def aplicar_todos(obs):
    """O mesmo que aplicar() em cada um, com uma só atualização da cena: centenas de peças em segundos."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    novas = [bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg) for o in obs]
    matrizes = [o.matrix_world.copy() for o in obs]
    for o, me in zip(obs, novas):
        o.modifiers.clear()
        o.data = me
    return matrizes


def cortar(ob, cortador, op="DIFFERENCE"):
    m = ob.modifiers.new("b", "BOOLEAN")
    m.object, m.operation, m.solver = cortador, op, "EXACT"
    aplicar(ob)
    bpy.data.objects.remove(cortador)
    return ob


def juntar(nome, obs, origem=(0, 0, 0)):
    for o, m in zip(obs, aplicar_todos(obs)):
        o.data.transform(m)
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
