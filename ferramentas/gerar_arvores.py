"""Três árvores de mata: tronco torcido, galhos e copa de ramos em cartões curvos.
Uso: blender -b -P ferramentas/gerar_arvores.py"""
import math
import random
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

RAIZ = Path(__file__).resolve().parent.parent
bpy.ops.wm.read_factory_settings(use_empty=True)
CASCA, FOLHA = bpy.data.materials.new("Casca"), bpy.data.materials.new("Folha")

# altura do tronco, abertura, nº de galhos, raio da copa (x/y, z), cartões, tamanho do cartão
TIPOS = [(6.2, 0.55, 9, (2.7, 1.7), 190, 1.45), (8.4, 0.40, 10, (2.3, 1.5), 175, 1.4), (4.0, 0.75, 8, (2.2, 1.6), 150, 1.3)]


def tubo(pts, raios, v, f, uv, n=9):
    base = len(v)
    comp = 0.0
    for i, (p, r) in enumerate(zip(pts, raios)):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0.3, 1, 0.1))).normalized()
        b = t.cross(a)
        if i:
            comp += (p - pts[i - 1]).length
        for k in range(n):
            w = math.tau * k / n
            v.append(p + (a * math.cos(w) + b * math.sin(w)) * r)
            uv.append((k / n * 2, comp / 1.2))
    for i in range(len(pts) - 1):
        for k in range(n):
            f.append((base + i * n + k, base + i * n + (k + 1) % n, base + (i + 1) * n + (k + 1) % n, base + (i + 1) * n + k))


for tipo, (alt, abre, ng, (rx, rz), nc, tam) in enumerate(TIPOS):
    random.seed(tipo * 17 + 5)
    v, f, uv = [], [], []
    pts, d = [Vector((0, 0, -0.3))], Vector((0, 0, 1))
    for i in range(9):
        d = (d + Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)) * 0.13).normalized()
        pts.append(pts[-1] + d * (alt + 0.3) / 9)
    r0 = 0.055 * alt ** 0.75 + 0.04
    raios = [r0 * (1.75 if i == 0 else 1.25 if i == 1 else 1.0 - 0.065 * i) for i in range(10)]
    tubo(pts, raios, v, f, uv, 11)
    pontas = [pts[-1]]
    for g in range(ng):
        t = random.uniform(0.55, 0.98)
        p = pts[int(t * 9)].copy()
        a = math.tau * (g + random.random() * 0.6) / ng
        d = Vector((math.cos(a), math.sin(a), random.uniform(0.35, 0.9))).normalized()
        L = rx * random.uniform(0.65, 0.95)
        q = [p]
        for i in range(5):
            d = (d + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0, 0.8))) * 0.22).normalized()
            q.append(q[-1] + d * L / 5)
        tubo(q, [r0 * 0.42 * (1 - 0.17 * i) for i in range(6)], v, f, uv, 6)
        pontas += [q[-1], q[-2], q[3]]
    n_tronco = len(f)
    centro = pts[-1] + Vector((0, 0, rz * 0.35))
    cores, normais = [1.0] * len(v), {}
    for c in range(nc):
        # Aglomera nas pontas dos galhos: a copa ganha volumes e buracos, não vira bola.
        if c < nc * 0.75:
            p = random.choice(pontas) + Vector([random.gauss(0, 0.42) for _ in range(3)])
        else:
            u = Vector([random.gauss(0, 1) for _ in range(3)]).normalized() * random.uniform(0.6, 1.0)
            p = centro + Vector((u.x * rx, u.y * rx, u.z * rz))
        fora = p - centro
        fn = Vector((fora.x / rx, fora.y / rx, fora.z / rz))
        prof = min(1.0, fn.length)
        fora = (fora.normalized() + Vector((0, 0, 0.25)) + Vector([random.gauss(0, 0.35) for _ in range(3)])).normalized()
        cima = (fora * 0.8 + Vector((0, 0, 0.55 - 0.9 * random.random()))).normalized()
        lado = cima.cross(Vector([random.gauss(0, 1) for _ in range(3)])).normalized()
        nm = lado.cross(cima)
        s = tam * random.uniform(0.75, 1.2)
        b = len(v)
        for j in range(3):
            for i in range(3):
                x, y = i / 2 - 0.5, j / 2
                curva = nm * (-(x * x) * 0.55 - y * y * 0.28) * s
                v.append(p + lado * x * s + cima * (y - 0.35) * s + curva)
                uv.append((i / 2, j / 2))
                k = min(1.0, max(0.0, prof * 0.85 + 0.15 * fn.z + 0.12 * y))
                cores.append(k)
                normais[len(v) - 1] = (fn.normalized() * 0.75 + nm * 0.07 + (v[-1] - p).normalized() * 0.28 + Vector((0, 0, 0.35))).normalized()
        for j in range(2):
            for i in range(2):
                q = b + j * 3 + i
                f.append((q, q + 1, q + 4, q + 3))
    me = bpy.data.meshes.new(f"Arvore{tipo}")
    me.from_pydata([tuple(p) for p in v], [], f)
    me.materials.append(CASCA), me.materials.append(FOLHA)
    camada = me.uv_layers.new(name="UVMap")
    for lp in me.loops:
        camada.data[lp.index].uv = uv[lp.vertex_index]
    cor = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, k in enumerate(cores):
        cor.data[i].color = (k, k, k, 1)
    for i, p in enumerate(me.polygons):
        p.use_smooth = True
        p.material_index = 0 if i < n_tronco else 1
    me.use_auto_smooth = True
    me.update()
    me.normals_split_custom_set_from_vertices([tuple(normais.get(i, me.vertices[i].normal)) for i in range(len(v))])
    ob = bpy.data.objects.new(f"Arvore{tipo}", me)
    bpy.context.collection.objects.link(ob)
    print("ARVORE", tipo, len(f) * 2, "triângulos")
bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/arvores.glb"), export_yup=True)
