"""Modela cargas, ancoragem e gancho do guincho e exporta assets/modelos/objetos.glb.

Uso: blender -b -P ferramentas/gerar_objetos.py
Origem de cada carga no centro da caixa; as medidas têm de bater com config/cargas.cfg."""
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, noise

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


def estrado(lx, ly, z0, obs):
    """Palete de madeira; devolve a altura de cima."""
    for x in (-lx / 2 + 0.05, 0, lx / 2 - 0.05):
        obs.append(caixa((0.09, ly, 0.075), (x, 0, z0 + 0.0375), "Madeira", 0.006))
    n = max(4, round(ly / 0.17))
    for i in range(n):
        obs.append(caixa((lx, 0.105, 0.020), (0, -ly / 2 + 0.055 + i * (ly - 0.11) / (n - 1), z0 + 0.085), "Madeira", 0.004))
    return z0 + 0.095


def fita(lx, z0, z1, y, obs, larg=0.018):
    obs.append(caixa((lx + 0.004, larg, 0.003), (0, y, z1 + 0.002), "Aco", 0.001))
    for sx in (-1, 1):
        obs.append(caixa((0.003, larg, z1 - z0), (sx * (lx / 2 + 0.002), y, (z0 + z1) / 2), "Aco", 0.001))


def remedio():
    """Caixa térmica de vacina, com alça, fecho, cinta e a cruz."""
    lx, ly, lz = 0.62, 0.80, 0.46
    z0 = -lz / 2
    obs = [caixa((lx - 0.03, ly - 0.03, 0.32), (0, 0, z0 + 0.165), "Isopor", 0.03, 4), caixa((lx, ly, 0.115), (0, 0, z0 + 0.385), "Azul", 0.03, 4),
           caixa((lx - 0.10, ly - 0.10, 0.02), (0, 0, z0 + 0.445), "Azul", 0.008)]
    for s in (-1, 1):
        obs.append(tubo([(s * (lx / 2 - 0.02), y, z) for y, z in ((-0.13, z0 + 0.30), (-0.12, z0 + 0.22), (0.12, z0 + 0.22), (0.13, z0 + 0.30))], 0.011, "Borracha"))
        for y in (-0.22, 0.22):
            obs.append(caixa((0.02, 0.05, 0.10), (s * (lx / 2 - 0.006), y, z0 + 0.32), "Cromo", 0.004))
        obs.append(caixa((0.15, 0.004, 0.05), (0, s * (ly / 2 - 0.014), z0 + 0.18), "Pano", 0.001))
        obs.append(caixa((0.05, 0.004, 0.15), (0, s * (ly / 2 - 0.0135), z0 + 0.18), "Pano", 0.001))
    obs.append(caixa((0.30, 0.09, 0.003), (0, 0, z0 + 0.456), "Pano", 0.001))
    obs.append(caixa((0.09, 0.30, 0.003), (0, 0, z0 + 0.4565), "Pano", 0.001))
    return juntar("Remedio", obs)


def racao():
    """O mesmo arranjo das sacas de café, em ráfia branca de tarja verde."""
    obs = []
    for k in range(2):
        obs += saca((-0.265 + 0.53 * k, 0, -0.125), 0, k + 11)
        obs += saca((0, -0.265 + 0.53 * k, 0.125), math.pi / 2, k + 17)
    for o in obs:
        if o.data.materials[0].name == "Juta":
            o.data.materials[0] = MAT["Saco"]
            o.data.materials.append(MAT["Verde"])
            for p in o.data.polygons:
                if abs(p.center.y - 0.0) < 0.10 and abs(p.center.x) < 0.24:
                    p.material_index = 1
    return juntar("Racao", obs)


def radio():
    """Transmissor em gabinete de rack, com botões, ventilação e pés de borracha."""
    lx, ly, lz = 0.66, 0.62, 0.92
    z0 = -lz / 2
    obs = [caixa((lx - 0.06, ly - 0.08, lz - 0.08), (0, 0, 0.02), "Verde", 0.012)]
    for x in (-1, 1):
        for y in (-1, 1):
            obs.append(caixa((0.045, 0.045, lz - 0.03), (x * (lx / 2 - 0.0225), y * (ly / 2 - 0.0225), 0.015), "Aco", 0.006))
            obs.append(cilindro(0.03, 0.03, (x * (lx / 2 - 0.05), y * (ly / 2 - 0.05), z0 + 0.015), "Borracha", "Z", 14, 0.004))
    for k, (z, h) in enumerate(((0.30, 0.18), (0.10, 0.16), (-0.10, 0.18), (-0.30, 0.16))):
        for s in (-1, 1):
            y = s * (ly / 2 - 0.036)
            obs.append(caixa((lx - 0.10, 0.012, h), (0, y, z), "Creme" if k in (0, 2) else "Aco", 0.004))
            if k == 0:
                for x in (-0.14, 0.02):
                    obs.append(cilindro(0.052, 0.012, (x, y + s * 0.008, z), "Mostrador", "Y", 28, 0.002))
                    obs.append(caixa((0.004, 0.002, 0.042), (x, y + s * 0.0155, z + 0.012), "Pano", 0.0005, rot=(0, 0.5, 0)))
            elif k == 2:
                for i in range(6):
                    obs.append(cilindro(0.017, 0.022, (-0.2 + i * 0.08, y + s * 0.012, z), "Borracha", "Y", 16, 0.003))
            else:
                for i in range(6):
                    obs.append(caixa((lx - 0.2, 0.006, 0.010), (0, y + s * 0.007, z - 0.05 + i * 0.02), "Borracha", 0.002))
            for x in (-1, 1):
                obs.append(tubo([(x * 0.255, y, z - 0.05), (x * 0.255, y + s * 0.035, z - 0.05), (x * 0.255, y + s * 0.035, z + 0.05), (x * 0.255, y, z + 0.05)], 0.006, "Cromo"))
    return juntar("Radio", obs)


def compressor():
    """Compressor de rompedor sobre esquis, com mangueira, brocas e pás amarradas por cima."""
    lx, ly, lz = 1.10, 1.42, 1.02
    z0 = -lz / 2
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.10, ly, 0.10), (s * 0.42, 0, z0 + 0.05), "Aco", 0.012))
    sec = lambda y, k: [(x * k, y, z) for x, z in ret_redondo(0.98, 0.56, 0.12, 5)]
    corpo = loft([sec(-0.66, 0.92), sec(-0.60, 1.0), sec(0.60, 1.0), sec(0.66, 0.92)], "Amarelo", chanfro=0.008)
    corpo.location = (0, 0, z0 + 0.40)
    obs.append(corpo)
    for s in (-1, 1):
        for i in range(9):
            obs.append(caixa((0.008, 0.05, 0.26), (s * 0.492, -0.42 + i * 0.075, z0 + 0.40), "Borracha", 0.002))
        obs.append(caixa((0.010, 0.34, 0.30), (s * 0.492, 0.42, z0 + 0.40), "Creme", 0.006))
    obs.append(cilindro(0.045, 0.16, (0.28, 0.45, z0 + 0.74), "Aco", "Z", 20, 0.006))
    for k in range(4):  # mangueira enrolada
        r = 0.27 - 0.012 * k
        obs.append(tubo([(-0.12 + r * math.cos(t), -0.30 + r * math.sin(t), z0 + 0.71 + 0.033 * k) for t in [2 * math.pi * i / 36 for i in range(36)]], 0.018, "Borracha", fechado=True, res=8))
    for i, x in enumerate((0.20, 0.27, 0.34)):  # brocas
        obs.append(cilindro(0.016, 1.15, (x, -0.02, z0 + 0.705 + 0.012 * i), "Aco", "Y", 6, 0.002))
    for i, x in enumerate((-0.40, -0.32)):  # pás
        obs.append(cilindro(0.017, 1.0, (x, 0.10, z0 + 0.80 + 0.03 * i), "Madeira", "Y", 12, 0.003))
        obs.append(caixa((0.20, 0.26, 0.012), (x + 0.03, 0.56, z0 + 0.80 + 0.03 * i), "Aco", 0.005, rot=(0.12, 0.06, 0)))
    obs.append(caixa((0.05, 0.10, 0.20), (0, 0.66, z0 + 0.20), "Aco", 0.01))
    return juntar("Compressor", obs)


def viga():
    """Viga falquejada: quinas gastas, marcas de enxó e topo rachado."""
    l, comp = 0.29, 4.18
    secs = []
    for j in range(43):
        y = -comp / 2 + comp * j / 42
        sec = []
        for x, z in ret_redondo(l, l, 0.022, 3):
            n = noise.noise(Vector((x * 4, y * 2.2, z * 4))) * 0.006 + noise.noise(Vector((x * 14, y * 7, z * 14))) * 0.002
            sec.append((x * (1 + n * 5), y, z * (1 + n * 5)))
        secs.append(sec)
    obs = [loft(secs, "Madeira", angulo=40)]
    for s in (-1, 1):
        obs.append(caixa((0.26, 0.006, 0.26), (0, s * comp / 2, 0), "Miolo", 0.002))
    return juntar("Viga", obs)


def tijolos():
    lx = ly = 1.02
    z0 = -0.43
    obs = []
    topo = estrado(lx, ly, z0, obs)
    b = (0.196, 0.094, 0.054)
    for c in range(13):  # amarrados em cruz, uma fiada para cada lado; o miolo não se vê
        for i in range(5):
            for j in range(10):
                if 0 < i < 4 and 0 < j < 9 and c < 12:
                    continue
                p = (-0.40 + i * 0.20, -0.4545 + j * 0.101)
                if c % 2:
                    p = p[::-1]
                t = (random.uniform(-0.003, 0.003), random.uniform(-0.003, 0.003), random.uniform(-0.02, 0.02) + (math.pi / 2 if c % 2 else 0))
                obs.append(caixa(b, (p[0], p[1], topo + 0.029 + c * 0.0575), "Tijolo", 0.004, 1, rot=t))
    for y in (-0.28, 0.28):
        fita(lx, topo, topo + 0.752, y, obs)
    return juntar("Tijolos", obs)


def pedras(topo, meia_x, meia_y, tam, n, obs, altura):
    """Brita aparente: pedrinhas facetadas em cima de um monte."""
    base = []
    for k in range(5):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
        o = bpy.context.object
        for v in o.data.vertices:
            v.co *= 0.75 + 0.5 * random.random()
        base.append(([v.co.copy() for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons]))
        bpy.data.objects.remove(o)
    vs, fs = [], []
    for _ in range(n):
        x, y = random.uniform(-meia_x, meia_x), random.uniform(-meia_y, meia_y)
        pv, pf = random.choice(base)
        r = tam * random.uniform(0.6, 1.3)
        giro = Matrix.Rotation(random.uniform(0, 6.3), 3, Vector((random.random() - 0.5, random.random() - 0.5, random.random() - 0.5)).normalized())
        b = len(vs)
        vs += [giro @ (q * r) + Vector((x, y, topo + altura(x, y) + r * 0.25)) for q in pv]
        fs += [tuple(b + i for i in f) for f in pf]
    me = bpy.data.meshes.new("brita")
    me.from_pydata(vs, [], fs)
    ob = bpy.data.objects.new("brita", me)
    bpy.context.collection.objects.link(ob)
    obs.append(finalizar(ob, "Brita", suave=False))


def bolsao():
    """Bolsão de ráfia de uma tonelada, barrigudo, com quatro alças e brita na boca."""
    obs = []
    secs = []
    for z, l, r in ((-0.50, 0.80, 0.16), (-0.46, 0.90, 0.20), (-0.25, 0.985, 0.30), (0.0, 1.0, 0.32), (0.22, 0.97, 0.28), (0.34, 0.92, 0.22), (0.38, 0.90, 0.20), (0.36, 0.84, 0.18), (0.27, 0.82, 0.18)):
        sec = []
        for x, y in ret_redondo(l, l, r, 7):
            n = noise.noise(Vector((x * 3, y * 3, z * 5))) * 0.030 + noise.noise(Vector((x * 11, y * 11, z * 3))) * 0.008
            k = min(1.0, 0.5 / max(abs(x), abs(y)) if max(abs(x), abs(y)) * (1 + n) > 0.5 else 1 + n)
            sec.append((x * k, y * k, z + n * 0.4))
        secs.append(sec)
    obs.append(loft(secs, "Saco", tampas=(True, False), angulo=80))
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = (sx * 0.40, sy * 0.40)
            obs.append(tubo([(c[0] - sx * 0.14, c[1] + sy * 0.05, 0.20), (c[0] - sx * 0.08, c[1] + sy * 0.03, 0.44), (c[0], c[1], 0.485), (c[0] + sx * 0.03, c[1] - sy * 0.08, 0.44), (c[0] + sx * 0.05, c[1] - sy * 0.14, 0.20)], 0.013, "Azul"))
    monte = lambda x, y: 0.10 * (1 - (x * x + y * y) / 0.34)
    n = 12
    v = [(-0.41 + 0.82 * i / n, -0.41 + 0.82 * j / n, 0.27 + monte(-0.41 + 0.82 * i / n, -0.41 + 0.82 * j / n)) for i in range(n + 1) for j in range(n + 1)]
    f = [(i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1) for i in range(n) for j in range(n)]
    obs.append(malha("m", v, f, "Brita", angulo=80))
    pedras(0.27, 0.39, 0.39, 0.022, 700, obs, monte)
    return juntar("Bolsao", obs)


def cascalho():
    """Monte de brita da caçamba do Cascudo: enche os cantos e coroa no meio."""
    lx, ly, lz = 2.20, 4.20, 1.00
    crista = lambda x, y: (0.38 * max(0.0, 1 - (abs(x) / 1.12) ** 1.7) * max(0.0, 1 - (abs(y) / 2.12) ** 2.2)
                           + 0.035 * noise.fractal(Vector((x * 1.6, y * 1.6, 4)), 0.8, 2, 3))
    nx, ny = 28, 50
    v = [(-lx / 2 + lx * i / nx, -ly / 2 + ly * j / ny, 0.10 + crista(-lx / 2 + lx * i / nx, -ly / 2 + ly * j / ny)) for i in range(nx + 1) for j in range(ny + 1)]
    f = [(i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1) for i in range(nx) for j in range(ny)]
    obs = [malha("m", v, f, "Brita", angulo=80), caixa((lx - 0.02, ly - 0.02, 0.54), (0, 0, -0.19), "Brita", 0.05)]
    pedras(0.10, lx / 2 - 0.03, ly / 2 - 0.03, 0.036, 4200, obs, crista)
    return juntar("Cascalho", obs)


def cimento():
    lx = ly = 1.06
    z0 = -0.37
    obs = []
    topo = estrado(lx, ly, z0, obs)
    k = 0
    for c in range(5):
        for i in range(2):
            for j in range(3):
                p, giro = ((-0.265 + i * 0.53, -0.35 + j * 0.35), 0) if c % 2 == 0 else ((-0.35 + j * 0.35, -0.265 + i * 0.53), math.pi / 2)
                k += 1
                secs = []
                for x, a in ((-0.262, 0.4), (-0.25, 0.75), (-0.18, 1.0), (0.0, 1.05), (0.18, 1.0), (0.25, 0.75), (0.262, 0.4)):
                    secs.append([(x + 0.004 * noise.noise(Vector((y * 9, z * 9, k))), y, z * a + 0.004 * noise.noise(Vector((x * 12, y * 12, k)))) for y, z in ret_redondo(0.338, 0.112, 0.045, 4)])
                s = loft(secs, "Kraft", angulo=80)
                s.location, s.rotation_euler = (*p, topo + 0.058 + c * 0.112), (0, 0, giro + random.uniform(-0.03, 0.03))
                obs.append(s)
                t = caixa((0.18, 0.342, 0.004), (0, 0, 0), "Azul", 0.001)
                t.location, t.rotation_euler = (*p, topo + 0.1165 + c * 0.112), s.rotation_euler
                obs.append(t)
    return juntar("Cimento", obs)


def sino():
    """Sino de bronze pendurado num cavalete de madeira de lei, travado com cunhas."""
    lx = ly = 1.62
    z0 = -0.93
    obs = [caixa((0.16, ly, 0.16), (s * 0.70, 0, z0 + 0.08), "Madeira", 0.012) for s in (-1, 1)]
    obs += [caixa((lx, 0.16, 0.14), (0, s * 0.66, z0 + 0.23), "Madeira", 0.012) for s in (-1, 1)]
    for sx in (-1, 1):
        obs.append(caixa((0.15, 0.15, 1.46), (sx * 0.70, 0, z0 + 0.89), "Madeira", 0.012))
        for sy in (-1, 1):
            obs.append(caixa((0.10, 0.10, 1.25), (sx * 0.70, sy * 0.36, z0 + 0.72), "Madeira", 0.010, rot=(sy * 0.50, 0, 0)))
        obs.append(caixa((0.02, 0.24, 0.24), (sx * 0.785, 0, z0 + 1.55), "Aco", 0.004))
    obs.append(caixa((lx, 0.20, 0.20), (0, 0, z0 + 1.72), "Madeira", 0.016))
    perfil = [(0.02, 0.0), (0.0, 0.16), (-0.03, 0.27), (-0.10, 0.315), (-0.30, 0.335), (-0.55, 0.37), (-0.78, 0.44), (-0.92, 0.54), (-1.00, 0.60), (-1.03, 0.615), (-1.045, 0.60), (-1.02, 0.56), (-0.80, 0.41), (-0.40, 0.31), (-0.10, 0.26), (-0.06, 0.0)]
    s = torno(perfil, "Bronze", 72)
    s.rotation_euler = (0, -math.pi / 2, 0)
    s.location = (0, 0, z0 + 1.50)
    obs.append(s)
    for z, r in ((-0.14, 0.322), (-0.17, 0.324), (-0.62, 0.392), (-0.66, 0.402), (-0.90, 0.527)):
        obs.append(tubo([(r * math.cos(t), r * math.sin(t), z0 + 1.50 + z) for t in [2 * math.pi * i / 64 for i in range(64)]], 0.009, "Bronze", fechado=True, res=8))
    for x in (-0.10, 0.10):
        obs.append(tubo([(x, -0.10, z0 + 1.50), (x, -0.12, z0 + 1.60), (x, 0.12, z0 + 1.60), (x, 0.10, z0 + 1.50)], 0.028, "Bronze"))
    obs.append(cilindro(0.045, 0.70, (0, 0, z0 + 0.85), "Aco", "Z", 16, 0.01))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=0.10, location=(0, 0, z0 + 0.48))
    obs.append(finalizar(bpy.context.object, "Aco"))
    for a in range(4):  # cunhas que não deixam tocar
        t = math.pi / 4 + a * math.pi / 2
        obs.append(caixa((0.22, 0.10, 0.14), (0.62 * math.cos(t), 0.62 * math.sin(t), z0 + 0.38), "Madeira", 0.01, rot=(0, 0, t)))
    return juntar("Sino", obs)


def turbina():
    """Turbina Francis: caracol de aço, eixo, rotor à mostra e berço de vigas."""
    lx, ly, lz = 2.10, 3.10, 1.92
    z0 = -lz / 2
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.18, ly, 0.20), (s * 0.72, 0, z0 + 0.10), "Aco", 0.014))
    for y in (-1.35, -0.45, 0.45, 1.35):
        obs.append(caixa((lx - 0.1, 0.18, 0.18), (0, y, z0 + 0.29), "Madeira", 0.012))
    # Caracol deitado de lado: o tubo afina enquanto dá a volta.
    n, m = 56, 20
    secs = []
    for i in range(n + 1):
        a = -math.pi * 0.5 + i / n * math.pi * 1.86
        r = 0.36 - 0.235 * i / n
        raio = 0.46 + r * 0.72
        c = Vector((0, 0.10 + raio * math.cos(a), z0 + 1.10 + raio * math.sin(a)))
        fora = Vector((0, math.cos(a), math.sin(a)))
        secs.append([tuple(c + fora * (r * math.cos(t)) + Vector((r * math.sin(t), 0, 0))) for t in [2 * math.pi * k / m for k in range(m)]])
    entrada = [tuple(Vector(p) + Vector((0, -0.62, 0))) for p in secs[0]]
    obs.append(loft([entrada] + secs, "Verde", angulo=50))
    c0 = (0, 0.10 - 0.62, z0 + 1.10 - (0.46 + 0.36 * 0.72))
    obs.append(cilindro(0.45, 0.06, (0, c0[1] - 0.02, c0[2]), "Aco", "Y", 48, 0.008))
    for k in range(12):
        t = 2 * math.pi * k / 12
        obs.append(cilindro(0.020, 0.09, (0.405 * math.cos(t), c0[1] - 0.02, c0[2] + 0.405 * math.sin(t)), "Cromo", "Y", 6, 0.003))
    for i in range(0, n, 8):  # nervuras soldadas
        q = [Vector(p) for p in secs[i]]
        meio = sum(q, Vector()) / m
        obs.append(tubo([tuple(meio + (p - meio) * 1.02) for p in q], 0.014, "Verde", fechado=True, res=6))
    for x, r, e in ((-0.16, 0.52, 0.05), (0.16, 0.52, 0.05), (0.0, 0.44, 0.36)):
        obs.append(cilindro(r, e, (x, 0.10, z0 + 1.10), "Verde" if e < 0.1 else "Aco", "X", 56, 0.008))
    for s in (-1, 1):
        for k in range(16):
            t = 2 * math.pi * k / 16
            obs.append(cilindro(0.018, 0.05, (s * 0.20, 0.10 + 0.475 * math.cos(t), z0 + 1.10 + 0.475 * math.sin(t)), "Cromo", "X", 6, 0.003))
    obs.append(cilindro(0.085, 0.98, (0.50, 0.10, z0 + 1.10), "Cromo", "X", 32, 0.01))
    obs.append(cilindro(0.19, 0.24, (0.52, 0.10, z0 + 1.10), "Aco", "X", 32, 0.014))
    obs.append(cilindro(0.27, 0.05, (0.92, 0.10, z0 + 1.10), "Aco", "X", 40, 0.008))
    obs.append(cilindro(0.30, 0.10, (-0.24, 0.10, z0 + 1.10), "Bronze", "X", 40, 0.01))
    for k in range(13):  # pás do rotor
        t = 2 * math.pi * k / 13
        obs.append(caixa((0.16, 0.012, 0.19), (-0.30, 0.10 + 0.19 * math.cos(t), z0 + 1.10 + 0.19 * math.sin(t)), "Bronze", 0.004, rot=(t + 0.9, 0.5, 0)))
    # Caixa de comando e lona dobrada na ponta do berço.
    obs.append(caixa((0.62, 0.42, 0.78), (0.45, 1.24, z0 + 0.77), "Creme", 0.02))
    obs.append(caixa((0.50, 0.012, 0.44), (0.45, 1.028, z0 + 0.82), "Aco", 0.006))
    obs.append(caixa((0.66, 0.40, 0.24), (-0.50, 1.26, z0 + 0.50), "Lona", 0.09, 5))
    for sy in (-0.55, 0.75):  # tirantes
        for sx in (-1, 1):
            obs.append(tubo([(sx * 0.80, 0.10 + sy, z0 + 0.20), (sx * 0.25, 0.10 + sy * 0.55, z0 + 1.45)], 0.012, "Aco", suave=False))
    return juntar("Turbina", obs)


def tambores():
    lx = ly = 1.16
    z0 = -0.49
    obs = []
    topo = estrado(lx, ly, z0, obs)
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        x, y = sx * 0.288, sy * 0.288
        a = 0.875
        perfil = [(0.0, 0.0), (0.012, 0.262), (0.0, 0.268), (0.0, 0.284), (0.02, 0.285)]
        for z in (0.30, 0.58):
            perfil += [(z - 0.02, 0.280), (z, 0.288), (z + 0.02, 0.280)]
        perfil += [(a - 0.02, 0.285), (a, 0.284), (a, 0.268), (a - 0.018, 0.262), (a - 0.018, 0.0)]
        t = torno(perfil, ("Azul", "Pano", "Azul", "Verde")[i], 48)
        t.rotation_euler, t.location = (0, -math.pi / 2, 0), (x, y, topo)
        obs.append(t)
        for r, k in ((0.034, 0.19), (0.020, -0.19)):
            g = i * 1.3
            obs.append(cilindro(r, 0.022, (x + k * math.cos(g), y + k * math.sin(g), topo + a - 0.010), "Aco", "Z", 16, 0.004))
    for z in (0.44, 0.72):
        obs.append(tubo([(px, py, topo + z) for px, py in ret_redondo(1.150, 1.150, 0.285, 8)], 0.008, "Amarelo", fechado=True, res=6))
    return juntar("Tambores", obs)


for faz in (sacas, telhas, tora, gerador, caixote, ancora, gancho, baliza, remedio, racao, radio, compressor, viga, tijolos, bolsao, cascalho, cimento, sino, turbina, tambores):
    ob = faz()
    print(ob.name, [round(d, 2) for d in ob.dimensions], len(ob.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(SAIDA), export_apply=True, export_yup=True)
