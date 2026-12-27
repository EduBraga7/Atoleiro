"""Modela o Tropeiro 1400 (caminhão fictício) e exporta assets/modelos/caminhao.glb.

Uso: blender -b -P ferramentas/gerar_caminhao.py [-- previa.png [cam]]
Eixos no Blender: +Y frente, +X direita, +Z cima. O glTF converte para a frente -Z do Godot.
Os nomes dos materiais são contrato com scripts/caminhao/visual_caminhao.gd.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403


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


def cabine():
    cab = Cabine(PERFIL_CAB, [(1.10, *PERFIL_CAB[1][1:])] + PERFIL_CAB[2:8] + [(2.655, 0.74, 0.84, CAB_TRAS + 0.25, 0.22)], 2.47)
    obs, lado_x, frente_y = cab.obs, cab.lado_x, cab.frente_y
    zb, zt = 1.90, 2.46
    cab.parabrisa(zb, zt, 0.80)
    # Portas
    for s in (-1, 1):
        cab.lateral(s, zb, zt, 0.70, 0.86)
        # Quebra-vento
        obs.append(tubo([(s * (lado_x(z) - 0.008), 0.86, z) for z in (zb, 2.18, zt)], 0.011, "Borracha"))
        cab.fresta(s, 0.68, 1.79, 1.0, 1.44)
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
    cab.vigia(2.18, 1.05, 0.40)
    cab.pintar_teto()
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
corpo = juntar("Corpo", cabine() + capo() + chassi() + carroceria(-0.26, -3.82, 1.233, 1.235) + letreiros())
pecas = [corpo, interior(), volante((-0.42, 0.70, 1.757)), *rodas(), eixo_rigido("EixoDianteiro", 0.18), eixo_rigido("EixoTraseiro", 0.0)]
exportar("caminhao.glb", pecas, [(2.0, 0.98), (-2.0, 0.92)], 0.52, {
    "frente": ((5.2, 7.2, 2.3), (0, 0.4, 1.25), 38), "tras": ((-5.0, -7.6, 2.8), (0, -0.4, 1.2), 38),
    "lado": ((10.5, 0, 1.7), (0, 0, 1.3), 42), "cabine": ((-0.42, 0.18, 2.13), (-0.30, 3, 1.75), 20),
    "pneus": ((-4.2, 3.6, 1.0), (-0.9, 0.6, 0.6), 40), "nariz": ((1.6, 5.2, 1.6), (0, 2.6, 1.3), 40)})
