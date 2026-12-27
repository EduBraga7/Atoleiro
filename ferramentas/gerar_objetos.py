"""Modela cargas, ancoragem e gancho do guincho e exporta assets/modelos/objetos.glb.

Uso: blender -b -P ferramentas/gerar_objetos.py
Origem de cada carga no centro da caixa; as medidas têm de bater com config/cargas.cfg."""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
from malhas import *  # noqa: E402,F403

SAIDA = Path(__file__).resolve().parent.parent / "assets/modelos/objetos.glb"
random.seed(5)


def saca(pos, giro, semente):
    """Saca de juta cheia: caixa arredondada, bojuda no meio e com orelhas nos cantos."""
    bpy.ops.mesh.primitive_cube_add(size=2)
    ob = bpy.context.object
    m = ob.modifiers.new("s", "SUBSURF")
    m.subdivision_type, m.levels = "SIMPLE", 4
    aplicar(ob)
    o = Vector((semente * 3.1, semente * 7.7, 0))
    for v in ob.data.vertices:
        p = v.co
        k = (abs(p.x) ** 4 + abs(p.y) ** 4 + abs(p.z) ** 4) ** 0.25
        d = p / k
        ponta = abs(d.y) ** 6
        orelha = ponta * abs(d.x) ** 4
        alt = 0.145 * (1 - 0.55 * ponta) * (1 - 0.18 * abs(d.x) ** 3)
        c = Vector((d.x * (0.26 - 0.02 * ponta + 0.02 * orelha), d.y * (0.455 + 0.035 * orelha), d.z * alt))
        n = noise.fractal(d * 1.7 + o, 0.9, 2.0, 3)
        ruga = noise.noise(Vector((d.x * 9, d.y * 2.5, semente))) * (0.35 + ponta)
        v.co = c * (1 + 0.05 * n) + Vector((0, 0, 0.006 * ruga))
    finalizar(ob, "Juta", angulo=80)
    obs = [ob]
    for s in (-1, 1):  # costura da boca
        obs.append(tubo([(x, s * (0.462 + 0.02 * abs(x) / 0.22), 0.012 * math.sin(x * 40)) for x in (-0.22, -0.11, 0, 0.11, 0.22)], 0.007, "Miolo"))
    for q in obs:
        aplicar(q)
        q.data.transform(q.matrix_world)
        q.matrix_world = Matrix.Identity(4)
        q.rotation_euler = (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), giro + random.uniform(-0.05, 0.05))
        q.location = pos
    return obs


def sacas():
    obs = []
    for k in range(2):
        obs += saca((-0.265 + 0.53 * k, 0, -0.125), 0, k)
        obs += saca((0, -0.265 + 0.53 * k, 0.125), math.pi / 2, k + 4)
    return juntar("Sacas", obs)


def telhas():
    """Palete de telha capa-canal: fileiras em pé, encaixadas, com estrado, travas e fita de aço."""
    lx, ly, lz = 1.05, 1.40, 0.95
    obs = []
    z0 = -lz / 2
    for x in (-0.45, 0, 0.45):
        obs.append(caixa((0.09, ly, 0.08), (x, 0, z0 + 0.04), "Madeira", 0.006))
    for i in range(7):
        obs.append(caixa((lx, 0.14, 0.022), (0, -0.62 + i * 0.2066, z0 + 0.091), "Madeira", 0.004))
    v, f = [], []
    n = 7
    for camada in range(2):
        for fila in range(5):
            for i in range(31):
                cx = -0.41 + fila * 0.205
                y = -0.62 + i * 0.0395 + random.uniform(-0.004, 0.004)
                base = z0 + 0.104 + camada * 0.405
                if camada == 1 and random.random() < 0.02:
                    continue
                b = len(v)
                for h, r in ((0.0, 0.088), (0.40, 0.099)):
                    for esp in (0.0, 0.013):
                        for k in range(n):
                            a = math.pi * (0.08 + 0.84 * k / (n - 1))
                            rr = r - esp
                            v.append((cx + rr * math.cos(a), y + rr * math.sin(a) * 0.85, base + h))
                for k in range(n - 1):
                    f += [(b + k, b + k + 1, b + 2 * n + k + 1, b + 2 * n + k),
                          (b + n + k + 1, b + n + k, b + 3 * n + k, b + 3 * n + k + 1),
                          (b + 2 * n + k, b + 2 * n + k + 1, b + 3 * n + k + 1, b + 3 * n + k),
                          (b + k + 1, b + k, b + n + k, b + n + k + 1)]
                for k, s in ((0, 1), (n - 1, -1)):
                    f.append((b + k, b + 2 * n + k, b + 3 * n + k, b + n + k)[::s])
    me = bpy.data.meshes.new("t")
    me.from_pydata(v, [], f)
    ob = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(ob)
    obs.append(finalizar(ob, "Telha", angulo=45))
    for sx in (-1, 1):
        for y in (-0.67, 0.67):
            obs.append(caixa((0.06, 0.05, 0.85), (sx * 0.50, y, 0.045), "Madeira", 0.006))
        for z in (-0.12, 0.40):
            obs.append(caixa((0.022, ly, 0.09), (sx * 0.514, 0, z), "Madeira", 0.004))
    for y in (-0.69, 0.69):
        for z in (-0.12, 0.40):
            obs.append(caixa((lx, 0.02, 0.09), (0, y, z), "Madeira", 0.004))
    for y in (-0.33, 0.33):
        obs.append(caixa((lx + 0.004, 0.02, 0.003), (0, y, lz / 2 + 0.004), "Aco", 0.001))
        for sx in (-1, 1):
            obs.append(caixa((0.003, 0.02, 0.86), (sx * 0.528, y, 0.045), "Aco", 0.001))
    return juntar("Telhas", obs)


def tora():
    comp, n, m = 3.30, 36, 40
    v, f, mat = [], [], []
    for j in range(m + 1):
        y = -comp / 2 + comp * j / m
        for i in range(n):
            a = 2 * math.pi * i / n
            r = 0.215 + 0.010 * (y / comp)
            r += 0.012 * noise.fractal(Vector((math.cos(a) * 1.2, y * 0.7, math.sin(a) * 1.2)), 0.8, 2, 3)
            r += 0.006 * noise.noise(Vector((math.cos(a) * 9, y * 1.4, math.sin(a) * 9)))
            v.append((r * math.cos(a), y, r * math.sin(a)))
    for j in range(m):
        for i in range(n):
            f.append((j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))
            mat.append(0)
    f += [tuple(range(n)), tuple(range(m * n, (m + 1) * n))[::-1]]
    mat += [1, 1]
    ob = malha("tora", v, f, "Casca", angulo=40)
    ob.data.materials.append(MAT["Miolo"])
    for p, k in zip(ob.data.polygons, mat):
        p.material_index = k
    obs = [ob]
    for y, a in ((-0.9, 0.7), (0.5, 2.3), (1.1, 4.4)):  # nós de galho serrado
        c = cilindro(0.045, 0.06, (math.cos(a) * 0.205, y, math.sin(a) * 0.205), "Casca", "X", 14, 0.01)
        c.rotation_euler = (0, -a, 0)
        obs.append(c)
    return juntar("Tora", obs)


def gerador():
    lx, ly, lz = 1.50, 2.70, 1.55
    z0 = -lz / 2
    obs = []
    for s in (-1, 1):  # patins
        obs.append(caixa((0.12, ly, 0.16), (s * 0.52, 0, z0 + 0.08), "Aco", 0.012))
        for y in (-0.8, 0.8):
            obs.append(caixa((0.13, 0.22, 0.09), (s * 0.525, y, z0 + 0.08), "Borracha", 0.004))
    for y in (-1.25, 0, 1.25):
        obs.append(caixa((0.95, 0.10, 0.12), (0, y, z0 + 0.09), "Aco", 0.01))
    obs.append(caixa((1.36, ly - 0.10, 0.10), (0, 0, z0 + 0.21), "Aco", 0.012))
    # Cabine acústica: canto chanfrado e teto com caimento
    sec = [(-0.68, 0.0), (-0.68, 1.02), (-0.60, 1.16), (0.60, 1.16), (0.68, 1.02), (0.68, 0.0)]
    zb = z0 + 0.26
    corpo = loft([[(x, y, zb + z) for x, z in sec] for y in (-1.27, 1.27)], "Amarelo", chanfro=0.018, seg=3, angulo=30)
    obs.append(corpo)
    for s in (-1, 1):
        for k, y in enumerate((-0.80, 0.0, 0.80)):  # portas
            obs.append(caixa((0.018, 0.74, 0.88), (s * 0.688, y, zb + 0.50), "Amarelo", 0.008, 3))
            obs.append(caixa((0.022, 0.12, 0.05), (s * 0.704, y + 0.26, zb + 0.55), "Borracha", 0.008))
            for z in (0.18, 0.82):
                obs.append(cilindro(0.014, 0.10, (s * 0.700, y - 0.35, zb + z), "Aco", "Z", 12, 0.003))
            if k != 1:
                for i in range(9):  # venezianas
                    obs.append(caixa((0.030, 0.56, 0.012), (s * 0.706, y, zb + 0.16 + i * 0.040), "Aco", 0.003, 1, rot=(0, s * 0.6, 0)))
    obs.append(caixa((0.90, 0.02, 0.70), (0, 1.275, zb + 0.52), "Aco", 0.006))
    for i in range(13):
        obs.append(caixa((0.86, 0.034, 0.012), (0, 1.292, zb + 0.22 + i * 0.050), "Aco", 0.003, 1, rot=(0.6, 0, 0)))
    # Painel atrás do visor, botão de emergência, tomadas
    obs.append(caixa((0.56, 0.02, 0.42), (-0.25, -1.275, zb + 0.72), "Borracha", 0.01))
    obs.append(caixa((0.48, 0.012, 0.34), (-0.25, -1.288, zb + 0.72), "Vidro", 0.006))
    obs.append(cilindro(0.035, 0.05, (0.22, -1.295, zb + 0.80), "Lanterna", "Y", 24, 0.008))
    for i in range(3):
        obs.append(cilindro(0.045, 0.06, (0.18 + i * 0.13, -1.295, zb + 0.42), "Aco", "Y", 20, 0.008))
    # Escape, tampa do radiador e olhais de içamento
    obs.append(tubo([(0.32, 0.75, zb + 1.14), (0.32, 0.75, zb + 1.24), (0.32, 0.66, zb + 1.27), (0.32, 0.52, zb + 1.27)], 0.045, "Aco", suave=False, res=16))
    obs.append(cilindro(0.06, 0.03, (-0.3, 0.9, zb + 1.17), "Cromo", "Z", 24))
    for y in (-0.7, 0.7):
        obs.append(tubo([(-0.06, y, zb + 1.15), (-0.05, y, zb + 1.23), (0.05, y, zb + 1.23), (0.06, y, zb + 1.15)], 0.016, "Aco"))
    return juntar("Gerador", obs)


def caixote():
    """Caixa K de feira, de ripa, cheia de tomate. A ripa de cima fica acima da fruta: empilha sem amassar."""
    lx, ly, lz = 0.62, 0.48, 0.42
    z0 = -lz / 2
    obs = []
    torto = lambda k: (random.uniform(-k, k), random.uniform(-k, k), random.uniform(-k, k))
    for sx in (-1, 1):
        for sy in (-1, 1):  # cantoneiras por dentro
            obs.append(caixa((0.030, 0.030, lz - 0.008), (sx * (lx / 2 - 0.026), sy * (ly / 2 - 0.026), 0), "Madeira", 0.003))
    for k, z in enumerate((0.050, 0.150, 0.250, 0.350)):
        for s in (-1, 1):
            obs.append(caixa((lx - 0.004, 0.009, 0.078), (0, s * (ly / 2 - 0.006), z0 + z + random.uniform(-0.004, 0.004)), "Madeira", 0.002, 1, rot=torto(0.012)))
            obs.append(caixa((0.011, ly - 0.024, 0.078), (s * (lx / 2 - 0.007), 0, z0 + z + 0.012), "Madeira", 0.002, 1, rot=torto(0.012)))
            for x in (-1, 1):  # cabeça de prego
                obs.append(cilindro(0.0035, 0.004, (x * (lx / 2 - 0.026), s * (ly / 2 + 0.0005), z0 + z), "Aco", "Y", 8, 0))
    for i in range(5):
        obs.append(caixa((lx - 0.02, 0.080, 0.009), (0, -0.19 + i * 0.095, z0 + 0.010), "Madeira", 0.002, 1))
    # Só as duas camadas de cima e o que se vê pelas frestas; o miolo é uma caixa vermelha escura.
    obs.append(caixa((lx - 0.09, ly - 0.08, 0.20), (0, 0, z0 + 0.13), "Tomate", 0.03))
    for camada, z in enumerate((0.075, 0.155, 0.235, 0.305)):
        for i in range(8):
            for j in range(6):
                borda = i in (0, 7) or j in (0, 5)
                if camada < 3 and not borda:
                    continue
                r = random.uniform(0.032, 0.039)
                desloca = 0.018 * (camada % 2)
                p = (-0.252 + i * 0.072 + desloca * 0.5 + random.uniform(-0.006, 0.006), -0.180 + j * 0.072 + random.uniform(-0.006, 0.006),
                     z0 + z + random.uniform(-0.008, 0.012))
                bpy.ops.mesh.primitive_uv_sphere_add(segments=18 if camada == 3 else 12, ring_count=11 if camada == 3 else 8, radius=r)
                t = bpy.context.object
                for v in t.data.vertices:  # achatado, com gomos e a covinha do cabo
                    a = math.atan2(v.co.y, v.co.x)
                    d = math.hypot(v.co.x, v.co.y) / r
                    v.co.x *= 1 + 0.035 * math.cos(5 * a) * d
                    v.co.y *= 1 + 0.035 * math.cos(5 * a) * d
                    v.co.z = v.co.z * 0.86 - (0.20 * r * math.exp(-(d * 4) ** 2) if v.co.z > 0 else 0)
                finalizar(t, "Tomate", angulo=80)
                giro = (random.uniform(-0.7, 0.7), random.uniform(-0.7, 0.7), random.uniform(0, 6))
                t.rotation_euler, t.location = giro, p
                obs.append(t)
                if camada == 3:  # cabinho em estrela
                    vs, fs = [(0, 0, 0.72 * r)], []
                    for k in range(5):
                        a = 2 * math.pi * k / 5
                        vs += [(math.cos(a - 0.35) * r * 0.22, math.sin(a - 0.35) * r * 0.22, 0.78 * r), (math.cos(a) * r * 0.62, math.sin(a) * r * 0.62, 0.80 * r),
                               (math.cos(a + 0.35) * r * 0.22, math.sin(a + 0.35) * r * 0.22, 0.78 * r)]
                        fs += [(0, 1 + 3 * k, 2 + 3 * k), (0, 2 + 3 * k, 3 + 3 * k)]
                    c = malha("cabo", vs, fs, "Folha", angulo=80)
                    c.rotation_euler, c.location = giro, p
                    obs.append(c)
    return juntar("Caixote", obs)


def ancora():
    """Morto de ancoragem: bloco de concreto enterrado, poste de aço e argola. Origem no chão."""
    obs = [loft([[(x, y, z) for x, y in ret_redondo(l, l, 0.06, 3)] for z, l in ((-0.6, 0.95), (0.16, 0.92), (0.20, 0.84))], "Concreto", chanfro=0.01)]
    obs.append(caixa((0.40, 0.40, 0.022), (0, 0, 0.21), "Aco", 0.006))
    for x in (-0.15, 0.15):
        for y in (-0.15, 0.15):
            obs.append(cilindro(0.018, 0.05, (x, y, 0.235), "Aco", "Z", 6, 0.003))
    obs.append(cilindro(0.085, 0.80, (0, 0, 0.60), "Amarelo", "Z", 36, 0.012))
    for z in (0.44, 0.94):
        obs.append(cilindro(0.0865, 0.09, (0, 0, z), "Borracha", "Z", 36, 0.002))
    obs.append(cilindro(0.10, 0.03, (0, 0, 1.01), "Aco", "Z", 36, 0.008))
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        obs.append(malha("nervura", [(math.cos(a) * r + math.sin(a) * e, math.sin(a) * r - math.cos(a) * e, z) for e in (-0.006, 0.006)
                                     for r, z in ((0.08, 0.22), (0.18, 0.22), (0.08, 0.40))],
                         [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "Aco"))
    argola = [(0.085 * math.cos(t) * 1.0, -0.15 + 0.085 * math.sin(t), 0.75) for t in [2 * math.pi * i / 24 for i in range(24)]]
    obs.append(tubo(argola, 0.017, "Aco", fechado=True, res=12))
    obs.append(caixa((0.05, 0.07, 0.10), (0, -0.09, 0.75), "Aco", 0.01))
    return juntar("Ancora", obs)


def gancho():
    """Gancho com manilha. Origem na ponta do cabo; o bico aponta para +Y (alvo)."""
    pts = [(0, 0.03, 0), (0, 0.08, 0), (0.012, 0.12, 0), (0.045, 0.15, 0), (0.05, 0.20, 0), (0.018, 0.235, 0), (-0.028, 0.22, 0), (-0.045, 0.18, 0)]
    obs = [tubo(pts, 0.016, "Aco", res=12), cilindro(0.022, 0.07, (0, 0.03, 0), "Cromo", "Y", 20, 0.005)]
    obs.append(caixa((0.008, 0.07, 0.02), (-0.028, 0.165, 0), "Cromo", 0.003, rot=(0, 0, 0.35)))
    return juntar("Gancho", obs)


def baliza():
    """Estaca de descarga: caibro lascado, pano vermelho amarrado e lampião. Origem no chão, pano para +X."""
    obs = [loft([[(x + 0.02 * z, y, z) for x, y in ret_redondo(l, l, 0.008, 2)] for z, l in ((-0.4, 0.062), (0.7, 0.060), (1.42, 0.056), (1.50, 0.040))], "Madeira", chanfro=0.003)]
    nx, nz = 14, 9
    v, f = [], []
    for lado in (-0.002, 0.002):
        for i in range(nx + 1):
            for j in range(nz + 1):
                u, w = i / nx, j / nz
                x = 0.05 + u * 0.46
                onda = 0.045 * math.sin(u * 7.5 + w * 1.6) * u + 0.02 * math.sin(u * 15 + w * 4) * u
                z = 1.38 - w * 0.30 * (1 - 0.12 * u) - 0.13 * u ** 1.6
                v.append((x, onda + lado, z))
    n = (nx + 1) * (nz + 1)
    for i in range(nx):
        for j in range(nz):
            a, b, c, d = i * (nz + 1) + j, (i + 1) * (nz + 1) + j, (i + 1) * (nz + 1) + j + 1, i * (nz + 1) + j + 1
            f += [(a, d, c, b), (n + a, n + b, n + c, n + d)]
    obs.append(malha("pano", v, f, "Pano", angulo=80))
    for z in (1.36, 1.10):
        obs.append(tubo([(0.031 + 0.041 * math.cos(t), 0.041 * math.sin(t), z + 0.004 * math.sin(3 * t)) for t in [2 * math.pi * i / 16 for i in range(16)]], 0.006, "Pano", fechado=True, res=6))
    # Lampião de querosene pendurado num prego, do lado oposto ao pano.
    obs.append(cilindro(0.006, 0.16, (-0.06, 0, 1.20), "Aco", "X", 8, 0.001))
    c = -0.125
    obs.append(tubo([(c + 0.055 * math.cos(t), 0, 1.055 + 0.15 * math.sin(t)) for t in [math.pi * i / 12 for i in range(13)]], 0.003, "Aco", res=6))
    obs.append(cilindro(0.058, 0.055, (c, 0, 0.90), "Amarelo", "Z", 24, 0.012))
    obs.append(cilindro(0.040, 0.14, (c, 0, 0.995), "Chama", "Z", 20, 0.018))
    obs.append(cilindro(0.046, 0.022, (c, 0, 1.073), "Amarelo", "Z", 24, 0.006))
    obs.append(cilindro(0.024, 0.035, (c, 0, 1.10), "Aco", "Z", 16, 0.006))
    for a in range(4):
        t = math.pi / 4 + a * math.pi / 2
        obs.append(cilindro(0.0028, 0.16, (c + 0.046 * math.cos(t), 0.046 * math.sin(t), 1.0), "Aco", "Z", 6, 0))
    return juntar("Baliza", obs)


for faz in (sacas, telhas, tora, gerador, caixote, ancora, gancho, baliza):
    ob = faz()
    print(ob.name, [round(d, 2) for d in ob.dimensions], len(ob.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(SAIDA), export_apply=True, export_yup=True)
