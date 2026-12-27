"""Motorista sentado ao volante, com esqueleto: assets/modelos/motorista.glb e assets/texturas/motorista/*.png.
   blender -b -P ferramentas/gerar_motorista.py [-- previa.png [frente|lado|rosto|mao ...]]

O corpo é descrito por volumes suaves (distância com sinal) e vira malha por surface nets: sem emenda nem faceta.
Origem no quadril, +Y frente, +Z cima. scripts/caminhao/motorista.gd leva braços e pernas ao volante e aos pedais de cada
veículo a partir desta pose; os nomes de osso e de malha são contrato com ele."""
import math
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from malhas import *  # noqa: E402,F403
from PIL import Image, ImageDraw, ImageFilter, ImageFont  # noqa: E402

RAIZ = Path(__file__).resolve().parent.parent
TEX = RAIZ / "assets/texturas/motorista"
A = np.array

# ------------------------------------------------------------------ esqueleto (metros, sentado ao volante)
VOLANTE, TOMBO, ARO = A((0, 0.475, 0.175)), math.radians(52), 0.215
VX, VY, VZ = A((1.0, 0, 0)), A((0, math.cos(TOMBO), math.sin(TOMBO))), A((0, -math.sin(TOMBO), math.cos(TOMBO)))
PEGA = math.radians(14)                 # mãos um pouco acima do meio do aro
PUNHO = A((0.050, -0.022, 0.082))       # do centro da pega ao punho: para fora, ao longo do aro, para o motorista
BRACO, ANTEBRACO = 0.285, 0.262
COXA, CANELA = 0.435, 0.430
CABECA, PESCOCO = A((0, -0.024, 0.646)), A((0, -0.068, 0.492))
TRONCO = A((0, -0.02, 0.05))


def unit(v):
    return v / np.linalg.norm(v)


def dobrar(a, b, l1, l2, polo):
    """Onde fica o cotovelo (ou joelho) entre `a` e `b`."""
    d = b - a
    c = min(np.linalg.norm(d), (l1 + l2) * 0.999)
    n = unit(d)
    x = (l1 * l1 - l2 * l2 + c * c) / (2 * c)
    lado = unit(polo - n * polo.dot(n))
    return a + n * x + lado * math.sqrt(max(l1 * l1 - x * x, 0))


def mao_base(s):
    """Eixos da mão no aro: para fora, ao longo do aro, para o motorista."""
    r = VX * math.cos(PEGA) * s + VY * math.sin(PEGA)
    t = VY * math.cos(PEGA) - VX * math.sin(PEGA) * s
    return VOLANTE + r * ARO, r, t, VZ


OSSOS = {"Quadril": (A((0, 0, -0.06)), TRONCO, None), "Tronco": (TRONCO, PESCOCO, "Quadril"), "Cabeca": (PESCOCO, CABECA, "Tronco")}
for s, l in ((-1, "E"), (1, "D")):
    ombro = A((s * 0.190, -0.055, 0.430))
    g, r, t, n = mao_base(s)
    punho = g + r * PUNHO[0] + t * PUNHO[1] + n * PUNHO[2]
    cotovelo = dobrar(ombro, punho, BRACO, ANTEBRACO, A((s * 0.55, -0.15, -1.0)))
    quadril, tornozelo = A((s * 0.095, 0, 0)), A((s * 0.125, 0.665, -0.345))
    joelho = dobrar(quadril, tornozelo, COXA, CANELA, A((s * 0.22, 0.4, 1.0)))
    OSSOS |= {"Braco" + l: (ombro, cotovelo, "Tronco"), "Antebraco" + l: (cotovelo, punho, "Braco" + l),
              "Mao" + l: (punho, g, "Antebraco" + l), "Coxa" + l: (quadril, joelho, "Quadril"),
              "Canela" + l: (joelho, tornozelo, "Coxa" + l), "Pe" + l: (tornozelo, tornozelo + A((0, 0.17, 0.035)), "Canela" + l)}


# ------------------------------------------------------------------ volumes
def comp(v):
    return np.sqrt((v * v).sum(-1))


def elip(p, c, r, eixos=None):
    q = p - A(c)
    if eixos is not None:
        q = q @ np.stack(eixos, 1)
    r = A(r)
    k0, k1 = comp(q / r), comp(q / (r * r))
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def cone(p, a, b, ra, rb):
    """Bastão de pontas redondas, com raio que muda ao longo dele."""
    a, b = A(a), A(b)
    ab = b - a
    t = np.clip(((p - a) @ ab) / ab.dot(ab), 0, 1)
    return comp(p - a - t[..., None] * ab) - (ra + (rb - ra) * t)


def bloco(p, c, meia, r, eixos=None):
    q = p - A(c)
    if eixos is not None:
        q = q @ np.stack(eixos, 1)
    q = np.abs(q) - (A(meia) - r)
    return comp(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r


def une(k, *ds):
    d = ds[0]
    for e in ds[1:]:
        h = np.maximum(k - np.abs(d - e), 0) / k
        d = np.minimum(d, e) - h * h * k * 0.25
    return d


def tira(d, e, k):
    """d menos e, com a quina arredondada."""
    return -une(k, -d, e)


def rampa(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ondas(p, f, semente=0.0):
    """Ruído suave barato, de -1 a 1."""
    x, y, z = p[..., 0] * f + semente, p[..., 1] * f + semente * 1.7, p[..., 2] * f - semente
    return (np.sin(x + 1.7 * np.sin(y * 0.9)) * np.sin(y * 1.1 + 1.3 * np.sin(z)) + np.sin(z * 1.2 + 1.5 * np.sin(x * 0.8))) * 0.5


def prega(fase):
    """Vinco de pano: crista fina, vale largo."""
    return (1 - np.abs(np.sin(fase))) ** 2


def em_volta(p, a, b):
    """Ao longo do bastão a-b: (metros desde a, distância do eixo, ângulo)."""
    e = unit(b - a)
    u = unit(np.cross(e, A((0.0, 0, 1)) if abs(e[2]) < 0.9 else A((0, 1.0, 0))))
    w = np.cross(e, u)
    q = p - a
    return q @ e, comp(q - (q @ e)[..., None] * e), np.arctan2(q @ w, q @ u)


# ---- roupa
FATIAS = A([  # altura, recuo do centro (y), meia largura, meia espessura
    (-0.115, 0.020, 0.172, 0.120), (-0.03, 0.030, 0.186, 0.146), (0.06, 0.042, 0.191, 0.163), (0.14, 0.031, 0.187, 0.155),
    (0.23, 0.004, 0.181, 0.134), (0.32, -0.028, 0.183, 0.119), (0.40, -0.050, 0.172, 0.104), (0.455, -0.062, 0.130, 0.084),
    (0.50, -0.070, 0.075, 0.066), (0.54, -0.072, 0.050, 0.05)])


def tronco(p):
    z = np.clip(p[..., 2], FATIAS[0, 0], FATIAS[-1, 0])
    f = FATIAS
    cy, rx, ry = (np.interp(z, f[:, 0], f[:, i]) for i in (1, 2, 3))
    x, y = p[..., 0] / rx, (p[..., 1] - cy) / ry
    k = (np.abs(x) ** 2.35 + np.abs(y) ** 2.35 + 1e-9) ** (1 / 2.35)
    d = (k - 1) * np.minimum(rx, ry) * 0.92
    fora = np.maximum(f[0, 0] - p[..., 2], p[..., 2] - f[-1, 0])
    return np.maximum(d, fora)


def camisa(p, justa=False):
    d = tronco(p)
    for s, l in ((-1, "E"), (1, "D")):
        o, c, _ = OSSOS["Braco" + l]
        _, pu, _ = OSSOS["Antebraco" + l]
        d = une(0.055, d, cone(p, A((s * 0.09, -0.066, 0.452)), o, 0.046, 0.066))
        manga = une(0.020, cone(p, o, c, 0.067, 0.054), cone(p, c, c + unit(pu - c) * 0.055, 0.054, 0.051))
        d = une(0.030, d, manga)
    if justa:
        return d
    # Pregas: barriga dobrada pelo banco, axila, cotovelo e ombro puxado para a frente.
    n = ondas(p, 17, 2.0)
    z = p[..., 2]
    cintura = np.exp(-((z - 0.045) / 0.075) ** 2) * (0.35 + 0.65 * rampa(0.05, 0.16, np.abs(p[..., 0])))
    d = d - 0.0075 * cintura * prega(z * 62 + 2.2 * n + np.abs(p[..., 0]) * 9)
    peito = np.exp(-((z - 0.30) / 0.11) ** 2) * rampa(0.03, 0.15, np.abs(p[..., 0]))
    d = d - 0.0055 * peito * prega((z - np.abs(p[..., 0]) * 1.1) * 48 + 1.8 * n)
    for l in "ED":
        o, c, _ = OSSOS["Braco" + l]
        t, r, a = em_volta(p, o, c)
        perto = rampa(0.115, 0.085, r)
        d = d - 0.0065 * perto * np.exp(-((t - BRACO) / 0.075) ** 2) * prega(t * 78 + 1.9 * n + 1.1 * np.cos(a))
        d = d - 0.0055 * perto * np.exp(-((t - 0.035) / 0.07) ** 2) * prega(t * 60 + 1.6 * np.sin(a) + 1.7 * n)
        d = d - 0.0030 * perto * rampa(0.05, 0.10, t) * prega(t * 34 + a * 1.0 + 2.2 * n)
        # Manga arregaçada: rolo de pano abaixo do cotovelo.
        _, pu, _ = OSSOS["Antebraco" + l]
        e = unit(pu - c)
        t, r, a = em_volta(p, c, pu)
        for k, (onde, raio) in enumerate(((0.052, 0.0535), (0.073, 0.0520))):
            rolo = np.sqrt((r - raio) ** 2 + ((t - onde - 0.004 * np.sin(a * 2 + k)) * 0.55) ** 2) - 0.0072 - 0.0012 * np.sin(a * 7 + 3 * k)
            d = une(0.006, d, np.maximum(rolo, np.abs(t - onde) - 0.02))
    d = d - 0.0016 * ondas(p, 38, 5.0)
    # Vista dos botões e decote aberto em V.
    x = np.abs(p[..., 0])
    frente = rampa(0.02, 0.05, p[..., 1] - np.interp(z, FATIAS[:, 0], FATIAS[:, 1]))
    d = d - 0.0022 * frente * rampa(0.0185, 0.0160, x) * rampa(0.46, 0.44, z)
    d = d + 0.0016 * frente * np.exp(-((x - 0.0195) / 0.0016) ** 2)
    v = np.maximum(np.maximum(x - (z - 0.385) * 0.36, 0.385 - z), 0.02 - p[..., 1] - 0.03)
    d = tira(d, np.maximum(v, tronco(p) * -1 - 0.012), 0.004)
    # Costura do ombro e barra solta por cima da calça, mais comprida atrás.
    d = d + 0.0016 * np.exp(-((x - 0.172) / 0.0022) ** 2) * rampa(0.30, 0.36, z)
    return np.maximum(d, -0.052 - 0.020 * rampa(0.05, -0.08, p[..., 1]) - z)


def gola(p):
    """Colarinho aberto, com as duas pontas caídas no peito."""
    g = p - A((0, -0.064, 0.495))
    r = np.hypot(g[..., 0], g[..., 1] * 0.97)
    ang = np.abs(np.arctan2(g[..., 0], g[..., 1]))
    ponta = rampa(1.25, 0.50, ang)
    topo = 0.034 - 0.024 * rampa(1.6, 0.35, ang)
    desce = 0.034 + 0.034 * ponta
    t = (topo - g[..., 2]) / desce
    k = np.clip(t, 0, 1)
    raio = 0.0665 + 0.029 * k ** 0.8 + 0.007 * ponta * k
    folha = np.abs(r - raio) * 0.80 - 0.0027
    d = np.maximum(folha, np.maximum(t - 1, -t) * desce)
    d = np.maximum(d, (0.34 + 0.10 * (1 - k) - ang) * 0.08)
    dentro = np.maximum(np.abs(r - 0.0650) - 0.0030, np.abs(g[..., 2] - topo + 0.020) - 0.020)
    dentro = np.maximum(dentro, (0.42 - ang) * 0.07)
    return une(0.003, d, dentro)


def camiseta(p):
    """O branco que aparece no decote."""
    return np.maximum(tronco(p) + 0.006, 0.33 - p[..., 2])


def calca(p):
    d = une(0.07, elip(p, (0, 0.022, -0.015), (0.178, 0.132, 0.100)), elip(p, (0, 0.05, -0.02), (0.15, 0.10, 0.082)))
    n = ondas(p, 15, 7.0)
    for l in "ED":
        q, j, _ = OSSOS["Coxa" + l]
        _, t_, _ = OSSOS["Canela" + l]
        perna = une(0.030, cone(p, q + (j - q) * 0.08, j, 0.090, 0.063), cone(p, j, t_ + (j - t_) * 0.05, 0.061, 0.056))
        t, r, a = em_volta(p, q, j)
        perto = rampa(0.13, 0.09, r)
        perna = perna - 0.0070 * perto * np.exp(-((t - 0.09) / 0.07) ** 2) * prega(t * 52 + 1.4 * np.cos(a) + 1.8 * n)
        perna = perna - 0.0060 * perto * np.exp(-((t - COXA) / 0.075) ** 2) * prega(t * 66 + 1.2 * np.cos(a) + 1.8 * n)
        perna = perna - 0.0028 * perto * prega(t * 27 + a + 2 * n)
        t, r, a = em_volta(p, j, t_)
        perna = perna - 0.0075 * rampa(0.11, 0.075, r) * np.exp(-((t - CANELA + 0.03) / 0.075) ** 2) * prega(t * 56 + 2 * n + 0.8 * np.sin(a))
        # Barra dobrada para dentro: a boca da calça termina reta.
        perna = np.maximum(perna, t - CANELA - 0.012)
        d = une(0.035, d, perna)
    return d - 0.0012 * ondas(p, 42, 1.0)


def bota(p):
    d = np.full(p.shape[:-1], 9.0)
    for l in "ED":
        t_, ponta, _ = OSSOS["Pe" + l]
        f = unit(ponta - t_)
        lado = A((1.0, 0, 0))
        c = np.cross(lado, f)
        pe = une(0.030, cone(p, t_ + c * 0.03, t_ - c * 0.045 - f * 0.012, 0.046, 0.043),
                 cone(p, t_ - c * 0.050, t_ + f * 0.135 - c * 0.058, 0.040, 0.041), elip(p, t_ + f * 0.150 - c * 0.056, (0.047, 0.058, 0.036), (lado, f, c)))
        # Sola: o contorno do pé, um pouco maior, com salto e frisos.
        h = (p - t_) @ c
        ao = (p - t_) @ f
        sombra_pe = p + (-0.058 - h)[..., None] * c
        planta = une(0.030, cone(sombra_pe, t_ - c * 0.045 - f * 0.012, t_ + f * 0.10 - c * 0.058, 0.040, 0.043), elip(sombra_pe, t_ + f * 0.150 - c * 0.056, (0.047, 0.058, 0.036), (lado, f, c)))
        friso = 0.0012 * (np.sin(ao * 520) > 0.2)
        fundo = np.where(ao < 0.022, 0.119, 0.107)
        sola = np.maximum(planta - 0.0045 + friso * (h < -0.092), np.maximum(-h - fundo, h + 0.086))
        costura = np.exp(-((np.abs(ao - 0.075 - 0.10 * (h + 0.05))) / 0.0018) ** 2) * (h > -0.08)
        pe = pe + 0.0014 * costura - 0.0010 * prega(ao * 95 + 1.5 * ondas(p, 25, 2)) * np.exp(-((ao - 0.055) / 0.03) ** 2) * (h > -0.055)
        pe = np.maximum(pe, -((p - t_) @ c) - 0.092)
        d = np.minimum(d, np.minimum(pe, sola))
    return d


# ---- pele
def mao(p, s):
    """Fechada no aro. Trabalha nos eixos da mão: r para fora, t ao longo do aro, n para o motorista."""
    g, r, t, n = mao_base(s)
    q = (p - g) @ np.stack((r, t, n), 1)
    dedos = []
    for i, (z, comp_, raio) in enumerate(((0.032, 1.0, 0.0092), (0.0115, 1.06, 0.0096), (-0.009, 1.0, 0.0092), (-0.0285, 0.86, 0.0080))):
        a, b = A((0.041, z * 0.93, -0.004)), A((0.022, z, -0.0315 * comp_ ** 0.5))
        c, e = A((-0.013, z * 1.0, -0.0275)), A((-0.0265, z * 0.98, -0.004))
        dedo = une(0.005, cone(q, a, b, raio + 0.0018, raio + 0.0006), cone(q, b, c, raio + 0.0004, raio), cone(q, c, e, raio, raio - 0.0010))
        dedos.append(dedo)
    d = dedos[0]
    for e in dedos[1:]:
        d = une(0.0035, d, e)
    palma = une(0.022, cone(q, A((0.043, 0.026, 0.000)), A((0.046, 0.004, 0.060)), 0.0140, 0.0170),
                cone(q, A((0.043, -0.026, 0.000)), A((0.048, -0.022, 0.060)), 0.0130, 0.0165),
                cone(q, A((0.044, 0.0, 0.004)), PUNHO, 0.0150, 0.0225))
    nos = np.minimum.reduce([comp(q - A((0.048, z * 0.93, -0.008))) - 0.0098 for z in (0.032, 0.0115, -0.009, -0.0285)])
    dedao = une(0.007, cone(q, A((0.042, 0.006, 0.050)), A((0.026, 0.040, 0.032)), 0.0165, 0.0120),
                cone(q, A((0.026, 0.040, 0.032)), A((0.006, 0.058, 0.021)), 0.0112, 0.0098), cone(q, A((0.006, 0.058, 0.021)), A((-0.012, 0.064, 0.008)), 0.0098, 0.0082))
    return une(0.008, une(0.012, palma, d, nos), dedao)


def braco(p):
    d = np.full(p.shape[:-1], 9.0)
    for s, l in ((-1, "E"), (1, "D")):
        c, pu, _ = OSSOS["Antebraco" + l]
        e = pu - c
        ante = une(0.02, cone(p, c, c + e * 0.32, 0.036, 0.0425), cone(p, c + e * 0.32, pu, 0.0425, 0.0262))
        d = np.minimum(d, une(0.022, ante, mao(p, s)))
    return d


# ---- cabeça: medidas a partir do meio dela
OLHO = A((0.0325, 0.0800, 0.0100))
R_OLHO = 0.0122


def crania(q):
    x = np.abs(q[..., 0])
    m = np.stack((x, q[..., 1], q[..., 2]), -1)   # rosto simétrico
    d = une(0.050, elip(m, (0, -0.012, 0.040), (0.0765, 0.0965, 0.0830)), elip(m, (0, 0.032, -0.040), (0.0600, 0.0610, 0.0720)))
    d = une(0.028, d, cone(m, (0.050, 0.012, -0.066), (0.012, 0.074, -0.094), 0.0200, 0.0190))       # maxilar
    d = une(0.016, d, elip(m, (0, 0.0840, -0.0930), (0.021, 0.0150, 0.0150)))                       # queixo
    d = une(0.026, d, elip(m, (0.0445, 0.0600, -0.0200), (0.0210, 0.0210, 0.0190)))                 # maçã do rosto
    d = une(0.018, d, cone(m, (0.004, 0.0880, 0.0290), (0.0440, 0.0720, 0.0300), 0.0100, 0.0085))   # sobrancelha
    d = tira(d, elip(m, (0.0325, 0.0985, 0.0090), (0.0190, 0.0160, 0.0120)), 0.016)                 # órbita
    nariz = une(0.012, cone(m, (0, 0.0880, 0.0240), (0, 0.1085, -0.0170), 0.0072, 0.0100), elip(m, (0, 0.1105, -0.0215), (0.0118, 0.0112, 0.0102)),
                elip(m, (0.0118, 0.1000, -0.0245), (0.0082, 0.0102, 0.0080)))
    d = une(0.010, d, nariz)
    d = tira(d, elip(m, (0.0066, 0.1035, -0.0330), (0.0036, 0.0052, 0.0040)), 0.003)
    d = une(0.018, d, elip(m, (0, 0.0850, -0.0540), (0.0250, 0.0130, 0.0190)))                      # boca por dentro
    d = une(0.006, d, elip(m, (0, 0.0935, -0.0500), (0.0225, 0.0068, 0.0052)), elip(m, (0, 0.0935, -0.0610), (0.0200, 0.0070, 0.0056)))
    d = d + 0.0026 * np.exp(-((q[..., 2] + 0.0556) / 0.0016) ** 2) * rampa(0.027, 0.020, x) * rampa(0.07, 0.085, q[..., 1])
    # Vinco do nariz à boca, pés de galinha e testa: rosto de quem trabalha no sol.
    a, b = A((0.0180, 0.0980, -0.0240)), A((0.0320, 0.0800, -0.0600))
    d = d + 0.0021 * np.exp(-(cone(m, a, b, 0, 0) / 0.0026) ** 2)
    for z0, z1 in ((0.0125, 0.0190), (0.0085, 0.0085), (0.0045, -0.0010)):
        d = d + 0.0008 * np.exp(-(cone(m, (0.0500, 0.0690, z0), (0.0600, 0.0560, z1), 0, 0) / 0.0012) ** 2)
    # Pálpebras: casca em volta do olho com a fresta aberta.
    o = m - OLHO
    casca = comp(o) - R_OLHO - 0.0027
    h = o[..., 2] - 0.0012 + 0.10 * (o[..., 0]) + 14.0 * o[..., 0] ** 2
    baixo = o[..., 2] + 0.0046 - 16.0 * o[..., 0] ** 2
    fresta = np.maximum(np.maximum(h - 0.0012, -baixo), -o[..., 1])
    d = une(0.0050, d, casca)
    d = tira(d, np.maximum(fresta, comp(o) - R_OLHO - 0.02), 0.0012)
    d = np.maximum(d, -(comp(o) - R_OLHO + 0.0008))
    # Orelhas
    e = unit(A((0.28, -1.0, 0.0)))
    cima = unit(A((0.0, -0.18, 1.0)))
    lado = unit(np.cross(cima, e))
    cima = np.cross(e, lado)
    c = A((0.0790, -0.0060, -0.0020))
    orelha = elip(m, c, (0.0160, 0.0270, 0.0050), (e, cima, lado))
    concha = elip(m, c + lado * 0.0056 - e * 0.003 + cima * 0.002, (0.0105, 0.0190, 0.0066), (e, cima, lado))
    orelha = tira(orelha, concha, 0.003)
    orelha = une(0.004, orelha, cone(m, c + cima * 0.013 + lado * 0.0012, c - cima * 0.010 + e * 0.004 + lado * 0.0012, 0.0022, 0.0026))
    orelha = une(0.006, orelha, elip(m, c - cima * 0.0230 - e * 0.004, (0.0072, 0.0080, 0.0044), (e, cima, lado)))
    return une(0.007, d, orelha)


def pescoco(p):
    d = cone(p, CABECA + A((0, -0.022, -0.050)), PESCOCO + A((0, 0.004, -0.050)), 0.0530, 0.0600)
    d = une(0.010, d, cone(p, CABECA + A((0, 0.030, -0.118)), CABECA + A((0, 0.012, -0.142)), 0.009, 0.007))   # pomo
    x = np.abs(p[..., 0])
    m = np.stack((x, p[..., 1], p[..., 2]), -1)
    return une(0.014, d, cone(m, CABECA + A((0.060, -0.026, -0.052)), PESCOCO + A((0.014, 0.050, -0.030)), 0.0080, 0.0090))


def cabeca(p):
    return une(0.030, crania(p - CABECA), pescoco(p))


def cabelo(p):
    q = p - CABECA
    x = np.abs(q[..., 0])
    m = np.stack((x, q[..., 1], q[..., 2]), -1)
    pele = crania(q)
    # Curto na nuca e nas têmporas, com costeleta.
    nuca = np.maximum(pele - 0.0055, elip(m, (0, -0.012, 0.040), (0.0765, 0.0965, 0.0830)) - 0.0065)
    linha = np.maximum(q[..., 1] - np.interp(q[..., 2], (-0.03, 0.0, 0.03, 0.07), (0.018, 0.026, 0.034, 0.060)), -0.052 - q[..., 2])
    atras = (q[..., 1] + 0.030) * 1.0
    linha = np.maximum(linha, np.where(atras > 0, -0.024 - q[..., 2] + 0 * x, -9))
    longe_orelha = -(elip(m, (0.0790, -0.0020, -0.0040), (0.03, 0.0235, 0.0330)))
    d = np.maximum(np.maximum(nuca, linha), longe_orelha)
    d = np.maximum(d, q[..., 2] - 0.075)
    # Bigode
    arco = -0.0385 - 5.5 * x ** 2 - 30 * np.maximum(x - 0.022, 0) ** 2
    big = np.sqrt(((q[..., 2] - arco) / 0.0074) ** 2 + ((q[..., 1] - 0.0980 + 7.5 * x ** 2) / 0.0080) ** 2 + (x / 0.0370) ** 6)
    bigode = (big - 1) * 0.0060
    # Sobrancelhas
    a, b, c = (0.0130, 0.0965, 0.0275), (0.0310, 0.0930, 0.0335), (0.0510, 0.0745, 0.0285)
    sob = une(0.003, cone(m, a, b, 0.0036, 0.0042), cone(m, b, c, 0.0042, 0.0022))
    sob = np.maximum(sob, pele - 0.0032)
    return np.minimum(d, np.minimum(bigode, sob)) - 0.0005 * ondas(q, 160, 3)


INCLINA = math.radians(7)


def no_bone(p):
    q = p - CABECA - A((0, -0.010, 0.046))
    c, s = math.cos(INCLINA), math.sin(INCLINA)
    return np.stack((q[..., 0], q[..., 1] * c + q[..., 2] * s, -q[..., 1] * s + q[..., 2] * c), -1)


def bone(p):
    """Boné de caminhoneiro: frente alta, costura dos gomos, aba curva."""
    q = no_bone(p)
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    alto = 0.086 + 0.016 * rampa(-0.02, 0.07, y)
    k = np.sqrt((x / 0.0845) ** 2 + (y / 0.1045) ** 2 + (np.maximum(z, 0) / alto) ** 2.5)
    fora = (k - 1) * 0.084
    a = np.arctan2(x, y)
    for g in (-math.pi / 2, math.pi / 2, math.pi * 0.83, -math.pi * 0.83, math.pi * 0.27, -math.pi * 0.27):
        da = np.arctan2(np.sin(a - g), np.cos(a - g)) * np.hypot(x, y)
        fora = fora + 0.0011 * np.exp(-(da / 0.0013) ** 2)
    fora = fora - 0.0010 * ondas(q, 45, 3.0)
    # Cheio por dentro: a cabeça tampa, e casca fina furaria ao simplificar a malha.
    casco = np.maximum(fora - 0.0016, -z - 0.006)
    fita = np.maximum(fora - 0.0024, np.abs(z + 0.0005) - 0.0075)
    # Aba: lâmina que cai dos lados.
    r = np.sqrt((x / 0.0835) ** 2 + ((y - 0.070) / 0.103) ** 2)
    zc = -0.0015 - 4.2 * x ** 2 - 0.10 * np.maximum(y - 0.09, 0)
    aba = np.maximum(np.abs(z - zc) - 0.0021, (r - 1) * 0.085)
    aba = np.maximum(aba, -fora - 0.0005)
    aba = aba - 0.0004 * np.cos((r - 1) * 0.085 * 900) * rampa(-0.045, -0.035, (r - 1) * 0.085) * rampa(-0.002, -0.006, (r - 1) * 0.085)
    botao = elip(q, (0, 0.012, 0.0985), (0.0085, 0.0085, 0.0050))
    return np.minimum(np.minimum(une(0.002, casco, fita), une(0.003, aba, casco)), botao)


# ------------------------------------------------------------------ de volume para malha
EQUIPE = ThreadPoolExecutor(4)


def em_fatias(f, p):
    s = p.reshape(-1, 3)
    return np.concatenate(list(EQUIPE.map(f, [s[i:i + 60000] for i in range(0, len(s), 60000)]))).reshape(p.shape[:-1])


def amostrar(f, eixo, passo):
    """Volume inteiro numa grade grossa; só perto da superfície a conta fina."""
    k = 4
    grosso = [np.append(e[::k], e[::k][-1] + k * passo) for e in eixo]
    g = em_fatias(f, np.stack(np.meshgrid(*grosso, indexing="ij"), -1))
    d = g
    for i in range(3):
        d = np.repeat(d, k, i)
    d = d[tuple(slice(0, len(e)) for e in eixo)].copy()
    perto = np.argwhere(np.abs(d) < passo * k * 2.2 + 0.010)
    d[tuple(perto.T)] = em_fatias(f, np.stack([eixo[i][perto[:, i]] for i in range(3)], 1))
    return d


def gradiente(f, p, e=0.0006):
    k = [(1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)]
    g = sum(A(d)[None] * em_fatias(f, p + A(d) * e)[:, None] for d in k)
    return g / (4 * e)


def esculpir(f, lo, hi, passo):
    """Surface nets: um vértice por célula cortada pela superfície, levado depois até ela."""
    lo, hi = A(lo, float), A(hi, float)
    n = np.ceil((hi - lo) / passo).astype(int) + 1
    eixo = [lo[i] + np.arange(n[i]) * passo for i in range(3)]
    d = amostrar(f, eixo, passo)
    soma = np.zeros((*(n - 1), 3))
    conta = np.zeros(n - 1)
    cantos = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    fatia = lambda c: tuple(slice(c[i], n[i] - 1 + c[i]) for i in range(3))
    for a in cantos:
        for ax in range(3):
            if a[ax] == 1:
                continue
            b = tuple(1 if i == ax else a[i] for i in range(3))
            da, db = d[fatia(a)], d[fatia(b)]
            corta = (da < 0) != (db < 0)
            t = np.where(corta, da / np.where(corta, da - db, 1), 0)
            for i in range(3):
                soma[..., i] += np.where(corta, a[i] + (t if i == ax else 0), 0)
            conta += corta
    tem = conta > 0
    idx = np.full(tem.shape, -1)
    idx[tem] = np.arange(tem.sum())
    v = (np.argwhere(tem) + soma[tem] / conta[tem][:, None]) * passo + lo
    faces = []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        s0, s1 = [slice(None)] * 3, [slice(None)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        muda = (d[tuple(s0)] < 0) != (d[tuple(s1)] < 0)
        for c in (u, w):
            corte = [slice(None)] * 3
            corte[c] = slice(1, -1)
            muda = muda[tuple(corte)]
        o = np.argwhere(muda)
        o[:, u] += 1
        o[:, w] += 1
        def viz(du, dw):
            q = o.copy()
            q[:, u] -= du
            q[:, w] -= dw
            return idx[q[:, 0], q[:, 1], q[:, 2]]
        q = np.stack((viz(1, 1), viz(0, 1), viz(0, 0), viz(1, 0)), 1)
        dentro = d[o[:, 0], o[:, 1], o[:, 2]] < 0
        q[~dentro] = q[~dentro][:, ::-1]
        faces.append(q)
    faces = np.concatenate(faces)
    faces = faces[(faces >= 0).all(1)]
    for _ in range(3):
        g = gradiente(f, v)
        passo_ = (em_fatias(f, v) / np.maximum((g * g).sum(1), 0.25))[:, None] * g
        v -= np.clip(passo_, -passo * 0.6, passo * 0.6)
    return v, faces


def peca(nome, f, lo, hi, passo, mat, tris):
    v, q = esculpir(f, lo, hi, passo)
    me = bpy.data.meshes.new(nome)
    me.from_pydata(v.tolist(), [], q.tolist())
    me.materials.append(MAT[mat])
    ob = bpy.data.objects.new(nome, me)
    bpy.context.collection.objects.link(ob)
    # Só a casca maior: pedaço solto de menos de 30 faces é sobra da conta.
    cheio = len(q) * 2
    if cheio > tris:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio, m.use_collapse_triangulate = tris / cheio, True
        aplicar(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob["volume"] = nome
    print(f"{nome}: {cheio} -> {len(ob.data.polygons)} triângulos")
    return ob


def pontos_de(ob):
    v = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", v)
    return v.reshape(-1, 3)


def normais_de(ob, f=None):
    if f is not None:
        g = gradiente(f, pontos_de(ob), 0.0010)
        return g / np.maximum(comp(g)[:, None], 1e-9)
    v = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("normal", v)
    return v.reshape(-1, 3)


def colorir(ob, cor):
    """Cor por vértice (linear): multiplica a textura do material."""
    at = ob.data.color_attributes.new("Cor", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.concatenate((np.clip(cor, 0, 1), np.ones((len(cor), 1))), 1).astype(np.float32).ravel())


def sombra(p, n, tudo):
    """Oclusão pelos próprios volumes: quanto o corpo fecha o céu daquele ponto."""
    o = np.zeros(len(p))
    for h, w in ((0.006, 0.9), (0.014, 0.8), (0.030, 0.6), (0.060, 0.4), (0.110, 0.25)):
        o += w * np.clip((h - em_fatias(tudo, p + n * h)) / h, 0, 1.2)
    return np.clip(1 - o / 2.95 * 1.15, 0.22, 1)


def por_uv(ob, f):
    """UV por canto de face: `f(pontos, centro da face)`, para a costura cair entre faces e não no meio delas."""
    me = ob.data
    n = len(me.loops)
    vi = np.empty(n, int)
    me.loops.foreach_get("vertex_index", vi)
    c = np.empty(len(me.polygons) * 3)
    me.polygons.foreach_get("center", c)
    total = np.empty(len(me.polygons), int)
    me.polygons.foreach_get("loop_total", total)
    uv = f(pontos_de(ob)[vi], np.repeat(c.reshape(-1, 3), total, 0))
    camada = me.uv_layers.new(name="UV")
    camada.data.foreach_set("uv", uv.astype(np.float32).ravel())


def enrolar(p, c, a, b, raio):
    """UV de pano em volta de um eixo, em metros."""
    t, _, ang = em_volta(p, a, b)
    _, _, ac = em_volta(c, a, b)
    ang = ac + np.arctan2(np.sin(ang - ac), np.cos(ang - ac))
    return np.stack((ang * raio, t), 1)


def pesos(ob, nomes, raios, dureza=5.0):
    """Cada vértice segue o osso mais perto, com passagem suave nas juntas."""
    p = pontos_de(ob)
    w = np.stack([np.exp(-dureza * (np.maximum(cone(p, OSSOS[n][0], OSSOS[n][1], 0, 0), 0) / r) ** 2) for n, r in zip(nomes, raios)], 1) + 1e-30
    w /= w.sum(1, keepdims=True)
    w[w < 0.02] = 0
    w /= w.sum(1, keepdims=True)
    for i, n in enumerate(nomes):
        g = ob.vertex_groups.new(name=n)
        for j in np.nonzero(w[:, i])[0]:
            g.add([int(j)], float(w[j, i]), "REPLACE")
    return w


# ------------------------------------------------------------------ texturas
def ruido(n, f, semente):
    """Ruído que se repete nas bordas, de 0 a 1."""
    g = np.random.default_rng(semente)
    esp = np.fft.rfft2(g.standard_normal((n, n)))
    k = np.hypot(np.fft.fftfreq(n)[:, None] * n, np.fft.rfftfreq(n)[None] * n)
    r = np.fft.irfft2(esp * np.exp(-((k - f) / (f * 0.5)) ** 2), (n, n))
    return np.clip(0.5 + r / (r.std() * 5), 0, 1)


def gravar(nome, cor, alt, rug, forca):
    """Cor sRGB, normal a partir do relevo e rugosidade."""
    TEX.mkdir(parents=True, exist_ok=True)
    gx = (np.roll(alt, -1, 1) - np.roll(alt, 1, 1)) * forca
    gy = (np.roll(alt, -1, 0) - np.roll(alt, 1, 0)) * forca
    n = np.stack((-gx, gy, np.ones_like(gx)), -1)
    n /= comp(n)[..., None]
    for sufixo, im in (("cor", cor), ("nor", n * 0.5 + 0.5), ("rug", np.repeat(rug[..., None], 3, 2))):
        Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8)).save(TEX / f"{nome}_{sufixo}.png", optimize=True)


def hexa(h):
    return A([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def tecidos():
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    # Xadrez de flanela: urdume e trama com as mesmas listras, e o cruzamento mistura as duas.
    terra, creme, azul, escuro = hexa("8f3f22"), hexa("e0d2ad"), hexa("1b3f50"), hexa("4a1f12")
    def listra(t):
        c = np.broadcast_to(terra, (*t.shape, 3)).copy()
        for a, b, k in ((0.30, 0.70, azul), (0.37, 0.395, creme), (0.605, 0.63, creme), (0.46, 0.54, escuro), (0.985, 1.0, creme), (0.0, 0.015, creme)):
            m = (t >= a) & (t < b)
            c[m] = k
        return c
    fio = 128
    sarja = (np.floor(x * fio) + np.floor(y * fio)).astype(int) % 4 < 2
    cor = np.where(sarja[..., None], listra(x), listra(y))
    liso = 0.5 * (listra(x) + listra(y))
    cor = cor * 0.45 + liso * 0.55
    corda = 0.5 + 0.5 * np.where(sarja, np.sin(x * fio * math.tau), np.sin(y * fio * math.tau))
    velho = ruido(n, 6, 1)
    cor = cor * (0.86 + 0.14 * corda[..., None]) * (0.92 + 0.16 * velho[..., None])
    gravar("camisa", cor, corda + 0.6 * ruido(n, 60, 2), 0.86 + 0.08 * velho, 0.5)
    # Jeans: sarja diagonal azul com fio branco, gasto em nuvem.
    d = (x * 96 + y * 96) % 1
    fiapo = ruido(n, 190, 3)
    base = hexa("34485c") * (0.72 + 0.55 * rampa(0.35, 0.65, d) * fiapo)[..., None] + (0.16 * fiapo * rampa(0.45, 0.75, d))[..., None]
    gravar("jeans", base * (0.95 + 0.1 * ruido(n, 4, 5))[..., None], d * 0.8 + fiapo * 0.6, 0.84 + 0.1 * fiapo, 0.45)
    # Boné: brim liso; a frente creme leva o bordado da cooperativa.
    trama = 0.5 + 0.25 * np.sin(x * 170 * math.tau) + 0.25 * np.sin(y * 170 * math.tau)
    gravar("bone", np.broadcast_to((0.93 + 0.10 * trama * (0.6 + 0.4 * velho))[..., None], (n, n, 3)), trama, 0.82 + 0.1 * velho, 0.5)
    # Bordado: serra, sol e o nome do vale. Quatro vezes maior e reduzido, para a borda sair lisa.
    k = 2048
    im = Image.new("RGB", (k, k), "#e6dab8")
    g = ImageDraw.Draw(im)
    c1, c2, c3 = ("#1f4e63", "#8a4024", "#c98a1e")
    g.rounded_rectangle((250, 350, 1798, 1700), 190, fill=c1)
    g.rounded_rectangle((288, 388, 1760, 1662), 160, fill="#e0d2ad")
    g.pieslice((770, 560, 1278, 1068), 180, 360, fill=c3)
    g.polygon([(420, 1090), (720, 740), (850, 890), (1060, 640), (1330, 940), (1430, 850), (1630, 1090)], fill=c2)
    g.polygon([(420, 1096), (1630, 1096), (1630, 1130), (420, 1130)], fill=c1)
    f = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf", 262)
    g.text((k / 2, 1290), "DO VALE", font=f, fill=c1, anchor="mm")
    f = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf", 120)
    g.text((k / 2, 1520), "COOPERATIVA", font=f, fill=c2, anchor="mm")
    m = Image.new("RGB", (k, k), "#e6dab8")
    m.paste(im.crop((230, 330, 1818, 1720)).resize((1010, 884), Image.LANCZOS), (519, 660))
    im = m
    liso = np.asarray(im.resize((n, n), Image.LANCZOS)) / 255
    fora = np.asarray(im.resize((n, n), Image.LANCZOS).convert("L").filter(ImageFilter.GaussianBlur(1.2))) / 255
    dentro = np.abs(liso - hexa("e6dab8")).sum(-1) > 0.03
    ponto = 0.5 + 0.5 * np.sin((x * 1.6 + y) * 150 * math.tau * 0.6)
    cor = np.where(dentro[..., None], liso * (0.84 + 0.2 * ponto[..., None]), liso) * (0.95 + 0.06 * trama[..., None])
    gravar("bordado", cor, np.where(dentro, 1.4 + ponto * 0.6 + fora * 0.4, trama * 0.6), np.where(dentro, 0.55, 0.85), 0.6)

    # Cabelo: fios em pé, cada um com seu tom.
    fio = np.zeros((n, n))
    for i, f in enumerate((140, 70, 220)):
        torto = x + 0.010 * np.sin(y * math.tau * (1 + i) + i)
        linha = ruido(n, f, 20 + i)[0]
        fio += np.interp(torto % 1, np.arange(n + 1) / n, np.append(linha, linha[0])) / 3
    fio = np.clip((fio - 0.5) * 2.4 + 0.5, 0, 1)
    gravar("cabelo", np.repeat((0.45 + 0.55 * fio)[..., None], 3, 2), fio, 0.5 + 0.25 * fio, 1.6)


# ------------------------------------------------------------------ montagem
for nome, cor, rug in (("Camisa", (0.5, 0.2, 0.12), 0.9), ("Camiseta", (0.6, 0.6, 0.57), 0.9), ("Jeans", (0.12, 0.2, 0.3), 0.9), ("Bota", (0.10, 0.055, 0.03), 0.55),
                       ("Pele", (1, 1, 1), 0.55), ("Cabelo", (1, 1, 1), 0.7), ("Olho", (1, 1, 1), 0.08), ("BoneBrim", (0.03, 0.10, 0.14), 0.85),
                       ("BoneFrente", (0.74, 0.65, 0.42), 0.85), ("Botao", (0.75, 0.70, 0.58), 0.3)):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rug
    ca = m.node_tree.nodes.new("ShaderNodeVertexColor")
    ca.layer_name = "Cor"
    mix = m.node_tree.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    mix.inputs[6].default_value = (*cor, 1)
    m.node_tree.links.new(ca.outputs[0], mix.inputs[7])
    m.node_tree.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    MAT[nome] = m

tecidos()


def tudo(p):
    return np.minimum.reduce([camisa(p, True), calca(p), cabeca(p), braco(p), bone(p), bota(p)])


corpo, cabeca_ = [], []
c = peca("Camisa", camisa, (-0.36, -0.24, -0.13), (0.36, 0.46, 0.56), 0.0042, "Camisa", 15000)
bz = [i for i in "ED"]


def uv_camisa(p, c):
    uv = enrolar(p, c, A((0, -0.02, 0.0)), A((0, -0.02, 1.0)), 0.155)
    # No alto do ombro o pano deita: o comprimento segue para dentro, não só para cima.
    uv[:, 1] += np.maximum(0.165 - np.hypot(p[:, 0], (p[:, 1] + 0.05) * 1.4), 0) * 0.9 * rampa(0.36, 0.44, p[:, 2])
    for l in bz:
        o, co, _ = OSSOS["Braco" + l]
        _, pu, _ = OSSOS["Antebraco" + l]
        t, r, _ = em_volta(c, o, co)
        no = (t > -0.09) & (r < 0.12) & ((np.abs(c[:, 0]) > 0.172) | (c[:, 1] > 0.12)) & (c[:, 0] * o[0] > 0) & (np.abs(c[:, 0]) > 0.13)
        uv[no] = enrolar(p[no], c[no], o, co, 0.060)
        t, r, _ = em_volta(c, co, pu)
        no = (t > 0.0) & (r < 0.085)
        uv[no] = enrolar(p[no], c[no], co, pu, 0.056) + A((0.03, BRACO))
    return uv / 0.13


por_uv(c, uv_camisa)
p, n = pontos_de(c), normais_de(c, camisa)
colorir(c, np.repeat(sombra(p, n, tudo)[:, None], 3, 1) * (1 - 0.18 * rampa(0.2, 0.9, ondas(p, 12, 9)))[:, None])
nomes = ["Quadril", "Tronco", "BracoE", "AntebracoE", "BracoD", "AntebracoD"]
pesos(c, nomes, [0.115, 0.150, 0.075, 0.060, 0.075, 0.060])
corpo.append(c)

go = peca("Gola", gola, (-0.115, -0.18, 0.41), (0.115, 0.06, 0.545), 0.0024, "Camisa", 4200)
por_uv(go, lambda p, c: enrolar(p, c, A((0, -0.064, 0.0)), A((0, -0.064, 1.0)), 0.085) / 0.13 + A((0.21, 0.07)))
colorir(go, np.repeat(sombra(pontos_de(go), normais_de(go, gola), tudo)[:, None], 3, 1))
pesos(go, ["Tronco"], [0.150])
corpo.append(go)

b = []
for z in (0.02, 0.105, 0.19, 0.275, 0.355):  # botões na vista
    y = 0.25
    for _ in range(60):
        y -= camisa(A([[0, y, z]]))[0] * 0.8
    nn = unit(gradiente(camisa, A([[0.0, y, z]]), 0.004)[0])
    t = torno([(0.0, 0.0), (0.0016, 0.0), (0.0013, 0.0034), (0.0026, 0.0044), (0.0022, 0.0056), (0.0, 0.0058)], None, 20)
    t.data.materials.append(MAT["Botao"])
    t.matrix_world = Matrix.Translation(A((0, y, z))) @ Vector((1, 0, 0)).rotation_difference(Vector(nn)).to_matrix().to_4x4()
    b.append(t)
b = juntar("Botoes", b)
colorir(b, np.ones((len(b.data.vertices), 3)) * 0.9)
pesos(b, ["Quadril", "Tronco"], [0.115, 0.150])
corpo.append(b)

t = peca("Camiseta", camiseta, (-0.11, -0.16, 0.32), (0.11, 0.09, 0.53), 0.005, "Camiseta", 900)
colorir(t, np.repeat(sombra(pontos_de(t), normais_de(t, camiseta), tudo)[:, None], 3, 1))
pesos(t, ["Quadril", "Tronco"], [0.115, 0.150])
corpo.append(t)

j = peca("Jeans", calca, (-0.30, -0.18, -0.46), (0.30, 0.82, 0.24), 0.0052, "Jeans", 9000)


def uv_calca(p, c):
    uv = enrolar(p, c, A((0, 0.0, -0.2)), A((0, 0.0, 0.8)), 0.15)
    for l in bz:
        q, jo, _ = OSSOS["Coxa" + l]
        _, to, _ = OSSOS["Canela" + l]
        no = (cone(c, q, jo, 0, 0) < 0.11) & (c[:, 1] > 0.09)
        uv[no] = enrolar(p[no], c[no], q, jo, 0.076)
        t, _, _ = em_volta(c, jo, to)
        no = (t > 0) & (cone(c, jo, to, 0, 0) < 0.10) & (c[:, 1] > 0.3)
        uv[no] = enrolar(p[no], c[no], jo, to, 0.060) + A((0.0, COXA))
    return uv / 0.12


por_uv(j, uv_calca)
p, n = pontos_de(j), normais_de(j, calca)
gasto = np.zeros(len(p))
for l in bz:  # coxa e joelho desbotados; terra vermelha na barra
    q, jo, _ = OSSOS["Coxa" + l]
    gasto = np.maximum(gasto, np.exp(-(cone(p, q + (jo - q) * 0.35, jo, 0, 0) / 0.085) ** 2) * np.clip(n[:, 2], 0, 1))
barra = rampa(-0.10, -0.36, p[:, 2]) * (0.55 + 0.45 * ondas(p, 30, 4))
cor = np.repeat((0.62 + 0.34 * gasto)[:, None], 3, 1)
cor = cor * (1 - barra[:, None] * 0.7) + A((0.62, 0.36, 0.22)) * barra[:, None] * 0.7
colorir(j, cor * sombra(p, n, tudo)[:, None])
pesos(j, ["Quadril", "CoxaE", "CanelaE", "CoxaD", "CanelaD"], [0.105, 0.085, 0.070, 0.085, 0.070])
corpo.append(j)

bo = peca("Bota", bota, (-0.21, 0.58, -0.50), (0.21, 0.90, -0.27), 0.0040, "Bota", 4000)
p, n = pontos_de(bo), normais_de(bo, bota)
barro = np.clip(rampa(-0.40, -0.46, p[:, 2]) * 0.8 + 0.35 * ondas(p, 60, 2) * rampa(-0.36, -0.44, p[:, 2]), 0, 1)[:, None]
colorir(bo, (A((0.80, 0.72, 0.66)) * (1 - barro) + A((1.0, 0.75, 0.55)) * barro) * sombra(p, n, tudo)[:, None])
pesos(bo, ["PeE", "PeD"], [0.06, 0.06])
corpo.append(bo)

m = peca("Bracos", braco, (-0.36, 0.05, 0.0), (0.36, 0.62, 0.42), 0.0026, "Pele", 9500)
p, n = pontos_de(m), normais_de(m, braco)
SOL = A((0.392, 0.205, 0.125))
cor = np.repeat(SOL[None], len(p), 0) * (0.94 + 0.10 * ondas(p, 55, 3))[:, None]
for s in (-1, 1):  # nós dos dedos e unhas mais claros ou vermelhos
    g, r, t_, nn = mao_base(s)
    q = (p - g) @ np.stack((r, t_, nn), 1)
    no = np.exp(-(((q[:, 0] - 0.050) / 0.012) ** 2 + ((q[:, 2] + 0.012) / 0.012) ** 2)) * (np.abs(q[:, 1]) < 0.05)
    cor = cor * (1 + no[:, None] * A((0.10, -0.10, -0.12)))
colorir(m, cor * sombra(p, n, tudo)[:, None])
pesos(m, ["AntebracoE", "MaoE", "AntebracoD", "MaoD"], [0.045, 0.045, 0.045, 0.045])
corpo.append(m)

# Cabeça
C = CABECA
h = peca("Cabeca", cabeca, C + A((-0.105, -0.125, -0.215)), C + A((0.105, 0.130, 0.130)), 0.0018, "Pele", 13000)
p, n = pontos_de(h), normais_de(h, cabeca)
q = p - C
x = np.abs(q[:, 0])
cor = np.repeat(SOL[None], len(p), 0) * (0.96 + 0.07 * ondas(q, 70, 1))[:, None]
quente = np.exp(-(((x - 0.043) / 0.022) ** 2 + ((q[:, 2] + 0.018) / 0.022) ** 2)) * (q[:, 1] > 0.02)
quente = np.maximum(quente, np.exp(-((comp(q - A((0, 0.112, -0.020))) / 0.020) ** 2)))
quente = np.maximum(quente, 0.8 * (x > 0.074) * (np.abs(q[:, 2]) < 0.05))
cor = cor * (1 + quente[:, None] * A((0.16, -0.10, -0.12)))
barba = rampa(-0.022, -0.050, q[:, 2] - 0.35 * np.maximum(0.03 - q[:, 1], 0)) * rampa(-0.150, -0.105, q[:, 2]) * rampa(-0.005, 0.03, q[:, 1])
barba = np.clip(barba * (0.80 + 0.35 * ondas(q, 300, 2)), 0, 1)
labio = np.exp(-(((q[:, 2] + 0.0600) / 0.0068) ** 2 + (x / 0.0215) ** 4)) * (q[:, 1] > 0.085)
cor = cor * (1 - 0.50 * (barba * (1 - labio))[:, None] * A((0.95, 0.88, 0.75)))
cor = cor * (1 + labio[:, None] * A((0.02, -0.30, -0.24)))
olheira = np.exp(-(((x - 0.032) / 0.016) ** 2 + ((q[:, 2] + 0.004) / 0.008) ** 2)) * (q[:, 1] > 0.05)
cor = cor * (1 - 0.16 * olheira[:, None])
colorir(h, cor * sombra(p, n, tudo)[:, None])
pesos(h, ["Tronco", "Cabeca"], [0.10, 0.10], 3.0)
cabeca_.append(h)

k = peca("Cabelo", cabelo, C + A((-0.100, -0.125, -0.070)), C + A((0.100, 0.125, 0.090)), 0.0021, "Cabelo", 5500)
p, n = pontos_de(k), normais_de(k, cabelo)
q = p - C
cinza = np.clip(0.30 + 0.5 * ondas(q, 330, 6) + 0.35 * rampa(0.02, -0.03, q[:, 2]) * (np.abs(q[:, 0]) > 0.05), 0, 1)[:, None]
colorir(k, (A((0.030, 0.021, 0.016)) * (1 - cinza) + A((0.17, 0.15, 0.135)) * cinza) * sombra(p, n, tudo)[:, None])


def uv_cabelo(p, c):
    uv = enrolar(p, c, C, C + A((0, 0, 1.0)), 0.085)
    f = c[:, 1] - C[1] > 0.066
    q = p[f] - C
    # Bigode e sobrancelha penteados para fora.
    uv[f] = np.stack((q[:, 0] - np.sign(c[f][:, 0]) * q[:, 2] * 0.5, q[:, 2]), 1)
    return uv / 0.06


por_uv(k, uv_cabelo)
pesos(k, ["Cabeca"], [0.1])
cabeca_.append(k)


def frente_do_bone(q):
    return (q[:, 1] > 0.0) & (np.abs(np.arctan2(q[:, 0], q[:, 1])) < math.pi * 0.27) & (q[:, 2] > 0.0085)


bn = peca("Bone", bone, C + A((-0.110, -0.130, 0.010)), C + A((0.110, 0.200, 0.165)), 0.0019, "BoneBrim", 9000)
bn.data.materials.append(MAT["BoneFrente"])
ce = np.empty(len(bn.data.polygons) * 3)
bn.data.polygons.foreach_get("center", ce)
ce = ce.reshape(-1, 3)
qc = no_bone(ce)
na_frente = frente_do_bone(qc) & ((qc[:, 1] < 0.0715) | (qc[:, 2] > 0.010))
bn.data.polygons.foreach_set("material_index", na_frente.astype(np.int32))


def uv_bone(p, c):
    q, qc = no_bone(p), no_bone(c)
    a, ac = np.arctan2(q[:, 0], q[:, 1]), np.arctan2(qc[:, 0], qc[:, 1])
    a = ac + np.arctan2(np.sin(a - ac), np.cos(a - ac))
    uv = np.stack((a * 0.092 / 0.10, q[:, 2] / 0.10), 1)
    topo = qc[:, 2] > 0.075
    uv[topo] = q[topo][:, :2] / 0.10
    fr = frente_do_bone(qc)
    uv[fr] = np.stack((0.5 - a[fr] * 0.092 / 0.165, (q[fr][:, 2] + 0.036) / 0.165), 1)
    return uv


por_uv(bn, uv_bone)
p, n = pontos_de(bn), normais_de(bn, bone)
q = no_bone(p)
suor = rampa(0.026, 0.004, q[:, 2]) * 0.22
colorir(bn, np.repeat((sombra(p, n, tudo) * (1 - suor) * (0.93 + 0.08 * ondas(q, 35, 8)))[:, None], 3, 1))
pesos(bn, ["Cabeca"], [0.1])
cabeca_.append(bn)

for s in (-1, 1):  # olhos: íris e pupila em anéis da própria esfera, olhando para a estrada
    aneis = [0, 0.13, 0.17, 0.27, 0.38, 0.45, 0.50, 0.8, 1.2, 1.7, 2.3, math.pi]
    t = torno([(R_OLHO * math.cos(a) + (0.0006 if a < 0.4 else 0), R_OLHO * math.sin(a)) for a in aneis], None, 32, angulo=180)
    t.data.materials.append(MAT["Olho"])
    t.matrix_world = Matrix.Translation(C + OLHO * A((s, 1, 1))) @ Matrix.Rotation(math.pi / 2, 4, "Z")
    juntar(f"Olho{s}", [t])
    d = comp(pontos_de(t) - (C + OLHO * A((s, 1, 1)) + A((0, R_OLHO, 0))))
    a = 2 * np.arcsin(np.clip(d / (2 * R_OLHO), 0, 1))
    cor = np.where((a < 0.15)[:, None], A((0.004, 0.003, 0.003)), np.where((a < 0.42)[:, None], A((0.085, 0.036, 0.014)),
          np.where((a < 0.47)[:, None], A((0.012, 0.008, 0.006)), A((0.58, 0.54, 0.50)))))
    sombra_palpebra = 0.62 + 0.38 * rampa(0.006, -0.002, pontos_de(t)[:, 2] - C[2] - OLHO[2])
    colorir(t, cor * sombra_palpebra[:, None])
    pesos(t, ["Cabeca"], [0.1])
    cabeca_.append(t)

# Esqueleto: a mão tem um osso a mais, a pega, com os eixos do aro (X para fora na direita, Y ao longo, Z para o motorista).
arm = bpy.data.objects.new("Esqueleto", bpy.data.armatures.new("Esqueleto"))
bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
eb = arm.data.edit_bones
for nome, (a, b_, pai) in OSSOS.items():
    e = eb.new(nome)
    e.head, e.tail = a, b_
    if pai:
        e.parent = eb[pai]
for s, l in ((-1, "E"), (1, "D")):
    g, r, t, nn = mao_base(s)
    e = eb.new("Pega" + l)
    e.head, e.tail = g, g + t * 0.05
    e.align_roll(Vector(nn))
    e.parent = eb["Mao" + l]
bpy.ops.object.mode_set(mode="OBJECT")


def fechar(nome, obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
        o.data.use_auto_smooth = False
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UV")
        o.data.uv_layers[0].name = "UV"
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = ob.data.name = nome
    ob.data.color_attributes.active_color_name = "Cor"
    ob.parent = arm
    ob.modifiers.new("a", "ARMATURE").object = arm
    ob.data.calc_loop_triangles()
    print(f"{nome}: {len(ob.data.loop_triangles)} triângulos")
    return ob


fechar("Corpo", corpo)
fechar("CabecaMalha", cabeca_)
bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/motorista.glb"), export_yup=True, export_tangents=False, export_animations=False,
                          export_skins=True, export_all_influences=False, export_materials="EXPORT")

# ------------------------------------------------------------------ prévia
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if args:
    for nome, tex, esc in (("Camisa", "camisa", 1), ("Jeans", "jeans", 1), ("BoneFrente", "bordado", 1), ("Cabelo", "cabelo", 1)):
        nt = MAT[nome].node_tree
        im = nt.nodes.new("ShaderNodeTexImage")
        im.image = bpy.data.images.load(str(TEX / f"{tex}_cor.png"))
        mix = next(x for x in nt.nodes if x.type == "MIX")
        nt.links.new(im.outputs[0], mix.inputs[6])
    aro = tubo([VOLANTE + ARO * (VX * math.cos(a) + VY * math.sin(a)) for a in [i * math.tau / 48 for i in range(48)]], 0.0145, "Borracha", fechado=True, res=12)
    cena = bpy.context.scene
    cena.world = bpy.data.worlds.new("w")
    cena.world.use_nodes = True
    cena.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.7, 1)
    cena.world.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN"))
    sol.data.energy, sol.data.angle = 3.0, 0.05
    sol.rotation_euler = (math.radians(50), 0, math.radians(150))
    bpy.context.collection.objects.link(sol)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cena.camera = cam
    cam.data.clip_start = 0.01
    cena.render.engine = "CYCLES"
    cena.cycles.samples, cena.cycles.use_denoising = 20, False
    cena.view_settings.view_transform = "AgX"
    cena.render.resolution_x, cena.render.resolution_y = 720, 720
    vistas = {"frente": ((1.1, 2.0, 0.75), (0, 0.18, 0.20), 45), "lado": ((2.4, 0.25, 0.35), (0, 0.25, 0.12), 45), "rosto": ((0.28, 0.62, 0.70), (0, 0.0, 0.66), 50),
              "perfil": ((0.75, 0.10, 0.70), (0, -0.01, 0.66), 50), "mao": ((-0.10, 0.10, 0.62), (0.18, 0.48, 0.22), 50), "motorista": ((0.0, 0.03, 0.70), (0, 0.45, 0.10), 20),
              "costas": ((-1.0, -1.7, 0.9), (0, 0, 0.35), 50)}
    for nome in args[1:] or ["frente", "rosto"]:
        p, alvo, lente = vistas[nome]
        cam.location, cam.data.lens = p, lente
        cam.rotation_euler = (Vector(alvo) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cena.render.filepath = args[0].replace(".png", f"_{nome}.png")
        bpy.ops.render.render(write_still=True)
