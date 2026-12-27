"""Modela o Cascudo 2200 (caçamba 6x4 fictícia) e exporta assets/modelos/cascudo.glb.

Uso: blender -b -P ferramentas/gerar_cascudo.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/cascudo.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

DIANT, TRAS1, TRAS2, RAIO = 2.62, -1.30, -2.60, 0.56
FR, TR = 2.12, 0.74
FUNDO, BORDA, C0, C1, MEIA = 1.42, 2.28, 0.52, -3.98, 1.25
PERFIL = [
    (1.02, 1.04, FR - 0.02, TR + 0.02, 0.05), (1.10, 1.08, FR, TR, 0.07), (1.75, 1.10, FR, TR, 0.07),
    (1.84, 1.095, FR - 0.01, TR, 0.07), (1.90, 1.08, FR - 0.03, TR, 0.07), (2.58, 1.02, FR - 0.24, TR + 0.02, 0.08),
    (2.66, 1.00, FR - 0.27, TR + 0.03, 0.09), (2.71, 0.96, FR - 0.32, TR + 0.07, 0.11), (2.735, 0.86, FR - 0.44, TR + 0.18, 0.12)]


def cabine():
    cab = Cabine(PERFIL, [(1.24, *PERFIL[1][1:]), *PERFIL[2:7], (2.69, 0.90, FR - 0.40, TR + 0.14, 0.12)], 2.57)
    obs, lado_x, frente_y = cab.obs, cab.lado_x, cab.frente_y
    zb, zt = 1.96, 2.54
    cab.parabrisa(zb, zt, 1.86, 1, aperta=0.05)
    cab.vigia(2.24, 1.20, 0.40)
    for s in (-1, 1):
        cab.lateral(s, zb, zt, 1.38, 0.88, 0.15)
        cab.fresta(s, 1.40, 1.84, 1.06, 1.42, 0.07, 0.09)
        obs.append(tubo([(s * (lado_x(z) - 0.008), 1.60, z) for z in (zb, 2.25, zt)], 0.011, "Borracha"))
        obs.append(caixa((0.03, 0.15, 0.030), (s * 1.108, 1.02, 1.80), "Aco", 0.012))
        for z in (1.40, 2.10):
            obs.append(cilindro(0.017, 0.09, (s * (lado_x(z) + 0.004), 1.955, z), "Pintura", "Z"))
        # Faixa creme estampada na porta
        obs.append(caixa((0.012, 1.32, 0.10), (s * 1.092, FR - 0.69, 1.58), "Creme", 0.004))
        obs.append(tubo([(s * 1.09, TR + 0.03, 1.30), (s * 1.16, TR + 0.04, 1.36), (s * 1.16, TR + 0.04, 2.18), (s * 1.07, TR + 0.04, 2.24)], 0.013, "Cromo"))
        # Estribo de dois degraus com tanque atrás
        for z, x in ((0.62, 1.10), (0.90, 1.06)):
            obs.append(caixa((0.28, 0.62, 0.030), (s * x, 1.48, z), "Aco", 0.008))
            for i in range(6):
                obs.append(caixa((0.24, 0.016, 0.012), (s * x, 1.24 + i * 0.095, z + 0.020), "Aco", 0.003))
        for y in (1.20, 1.76):
            obs.append(chapa([(0.60, 0.60), (1.22, 0.60), (1.18, 0.92), (0.60, 0.98)] if s > 0 else [(-0.60, 0.60), (-0.60, 0.98), (-1.18, 0.92), (-1.22, 0.60)], 0.02, "Aco", "Y", y, chanfro=0.004))
        # Espelhão
        obs.append(tubo([(s * 1.04, 1.86, 2.46), (s * 1.28, 1.96, 2.50), (s * 1.34, 1.97, 2.42), (s * 1.34, 1.97, 1.98), (s * 1.26, 1.96, 1.90), (s * 1.09, 1.90, 1.94)], 0.013, "Aco"))
        obs.append(caixa((0.21, 0.05, 0.40), (s * 1.35, 1.985, 2.20), "Aco", 0.02, 3))
        obs.append(caixa((0.18, 0.006, 0.36), (s * 1.35, 1.957, 2.20), "Espelho", 0.002))
        f = lambda x, z, d: (x, frente_y(z) + d, z)
        obs.append(tubo([f(s * 0.45 + 0.1, 1.945, 0.012), f(s * 0.45 - 0.05, 1.99, 0.030), f(s * 0.45 - 0.18, 2.03, 0.022)], 0.007, "Aco", suave=False))
        obs.append(tubo([f(s * 0.45 + 0.12, 1.985, 0.012), f(s * 0.45 - 0.42, 2.06, 0.012)], 0.008, "Borracha", suave=False))
    cab.pintar_teto()
    # Quebra-sol de chapa preta e as cinco luzes
    secs = []
    for x in (-1.0, -0.94, -0.4, 0.4, 0.94, 1.0):
        cai = 0.03 * (abs(x) / 1.0) ** 4
        secs.append([(x, 1.84, 2.625 - cai), (x, 2.10 - cai, 2.530 - cai), (x, 2.11 - cai, 2.545 - cai), (x, 1.86, 2.655 - cai)])
    obs.append(loft(secs, "Aco", chanfro=0.004, angulo=40))
    for x in (-0.72, -0.36, 0, 0.36, 0.72):
        obs.append(caixa((0.11, 0.06, 0.040), (x, 1.66, 2.750), "Pisca", 0.016, 3))
    return obs


def nariz():
    obs = []
    # Capô quadrado e caído de caminhão de obra, uma peça só com os para-lamas chatos
    est = [(FR - 0.03, 0.92, 1.90), (2.40, 0.87, 1.865), (3.10, 0.80, 1.765), (3.50, 0.765, 1.700), (3.585, 0.75, 1.650)]
    secs = []
    for y, b, t in est:
        meio = [(b, 1.02), (b, t - 0.16), (b * 0.985, t - 0.06), (b * 0.93, t - 0.014), (b * 0.55, t + 0.004), (b * 0.18, t + 0.008)]
        secs.append([(x, y, z) for x, z in meio] + [(-x, y, z) for x, z in reversed(meio)])
    obs.append(loft(secs, "Pintura", nome="capo", angulo=32))
    obs.append(loft([[(x, y, z + d) for x, d in ((0.30, -0.02), (0.27, 0.030), (-0.27, 0.030), (-0.30, -0.02))] for y, z in ((2.30, 1.882), (2.40, 1.872), (3.40, 1.722), (3.48, 1.706))], "Pintura", chanfro=0.010, seg=3, angulo=50))
    for s in (-1, 1):
        for i in range(9):
            obs.append(caixa((0.018, 0.030, 0.22), (s * (0.868 - i * 0.0072), 2.42 + i * 0.075, 1.56 - i * 0.008), "Pintura", 0.010, 3, rot=(0, 0, s * 0.38)))
        obs.append(caixa((0.03, 0.12, 0.04), (s * 0.79, 3.30, 1.55), "Borracha", 0.012))
        # Para-lama: caixa chanfrada, reta em cima
        sec = [[(s * x, y, z) for x, z in ((0.70, 0.86), (1.20, 0.86), (1.225, 0.94), (1.225, t - 0.10), (1.20, t - 0.030), (1.14, t), (0.70, t + 0.03))]
               for y, t in ((1.83, 1.20), (1.95, 1.30), (2.12, 1.385), (3.05, 1.385), (3.40, 1.330), (3.56, 1.270), (3.60, 1.22))]
        p = loft(sec, "Pintura", nome="paralama", angulo=40)
        cortar(p, cilindro(0.70, 1.4, (s * 1.15, DIANT, 0.62), None, "X", 56, 0))
        p.data.materials.clear()
        finalizar(p, "Pintura", 0.008, 2, 40)
        obs.append(p)
        obs.append(arco(s, DIANT, 0.98, 1.265, 0.695, 0.62, "Borracha", 0.030, 14, 168))
        obs.append(caixa((0.40, 0.012, 0.34), (s * 1.05, 1.86, 0.70), "Borracha", 0.004))
        # Farol quadrado de caçamba: moldura, dois redondos deitados
        obs.append(caixa((0.42, 0.05, 0.24), (s * 0.985, 3.600, 1.09), "Aco", 0.030, 4))
        for d in (-0.095, 0.095):
            obs += farol(s * 0.985 + d, 3.622, 1.09, 0.080)
        obs.append(caixa((0.30, 0.045, 0.065), (s * 0.985, 3.600, 0.925), "Pisca", 0.018, 3))
    # Grade: barras pretas deitadas numa boca creme de cantos vivos
    ext = [(u, 3.580, 1.350 + w) for u, w in ret_redondo(1.40, 0.62, 0.06, 6)]
    fr = [(u, 3.640, 1.350 + w) for u, w in ret_redondo(1.36, 0.58, 0.05, 6)]
    mol = [(u, 3.632, 1.350 + w) for u, w in ret_redondo(1.20, 0.44, 0.04, 6)]
    fd = [(u, 3.590, 1.350 + w) for u, w in ret_redondo(1.18, 0.42, 0.04, 6)]
    obs.append(loft([ext, fr, mol, fd], "Creme", tampas=(False, False), nome="moldura", angulo=50))
    obs.append(malha("fundo", fd, [tuple(range(len(fd)))], "Interior", suave=False))
    for i in range(6):
        obs.append(caixa((1.19, 0.030, 0.036), (0, 3.618, 1.175 + i * 0.070), "Aco", 0.010, 3))
    obs.append(caixa((0.60, 0.030, 0.12), (0, 3.640, 1.350), "Creme", 0.012, 3))
    obs.append(texto("CASCUDO", 0.098, (0, 3.660, 1.350), "Pintura", (math.pi / 2, 0, math.pi), 0.006))
    # Para-choque de viga com zebrado, guincho no meio
    pts = [(-0.16, 0.0), (-0.16, 0.12), (0.10, 0.12), (0.16, 0.06), (0.16, 0.0)]
    obs.append(loft([[(x, 3.74 - 0.14 * max(0, abs(x) - 0.92) / 0.33 + d, 0.70 + z) for z, d in pts] for x in (-1.25, -1.10, -0.92, 0, 0.92, 1.10, 1.25)], "Amarelo", chanfro=0.010, angulo=40, nome="viga"))
    for s in (-1, 1):
        for i in range(3):
            x = 0.46 + i * 0.19
            faixa = [(s * x, 0.545), (s * (x + 0.085), 0.545), (s * (x + 0.165), 0.795), (s * (x + 0.080), 0.795)]
            obs.append(chapa(faixa if s > 0 else faixa[::-1], 0.010, "Aco", "Y", 3.862, chanfro=0.002))
        obs.append(caixa((0.12, 0.34, 0.18), (s * 0.40, 3.62, 0.72), "Aco", 0.010))
        obs.append(tubo([(s * 0.34, 3.86, 0.64), (s * 0.34, 3.96, 0.64), (s * 0.34, 3.96, 0.76), (s * 0.34, 3.86, 0.76)], 0.022, "Lanterna"))
    obs.append(caixa((0.50, 0.030, 0.22), (0, 3.866, 0.70), "Aco", 0.012))
    for z in (0.645, 0.755):
        obs.append(cilindro(0.026, 0.30, (0, 3.905, z), "Cromo", "X", 20))
    obs.append(caixa((0.40, 0.012, 0.125), (0, 3.862, 0.475), "Placa", 0.004))
    obs.append(caixa((0.44, 0.02, 0.10), (0, 3.850, 0.52), "Aco", 0.006))
    obs.append(texto("CSC-2200", 0.092, (0, 3.870, 0.470), "Aco", (math.pi / 2, 0, math.pi), 0.001))
    # Motor e câmbio por baixo
    obs.append(caixa((0.62, 1.40, 0.50), (0, 2.75, 1.02), "Aco", 0.07, 3))
    return obs


def chassi():
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.09, 7.35, 0.28), (s * 0.42, -0.10, 1.00), "Aco", 0.010))
        obs += feixe(s * 0.54, DIANT, 0.70, 0.60, 5)
        # Tandem: feixe grosso apoiado no meio, por cima dos dois eixos
        obs += feixe(s * 0.54, (TRAS1 + TRAS2) / 2, 0.80, 0.66, 9, 0.045, 0.014, -0.10, 0.08)
        obs.append(cilindro(0.09, 0.20, (s * 0.50, (TRAS1 + TRAS2) / 2, 0.76), "Aco", "X", 28, 0.012))
        obs.append(tubo([(s * 0.33, TRAS1, 0.50), (s * 0.33, (TRAS1 + TRAS2) / 2, 0.70), (s * 0.33, TRAS2, 0.50)], 0.028, "Aco", suave=False))
        obs.append(caixa((0.66, 0.012, 0.50), (s * 0.94, -3.36, 0.66), "Borracha", 0.004))
        obs.append(caixa((0.66, 0.012, 0.44), (s * 0.94, -0.52, 0.76), "Borracha", 0.004))
    for y in (3.3, 1.5, 0.4, -0.7, -1.95, -3.2, -3.7):
        obs.append(caixa((0.84, 0.10, 0.20), (0, y, 1.00), "Aco", 0.012))
    obs.append(caixa((0.40, 0.95, 0.40), (0, 1.55, 0.94), "Aco", 0.07, 3))
    for y0, z0, y1, z1 in ((1.05, 0.88, 0.0, 0.78), (0.0, 0.78, TRAS1 + 0.28, 0.60), (TRAS1 - 0.22, 0.60, TRAS2 + 0.28, 0.60)):
        obs.append(tubo([(0, y0, z0), (0, y1, z1)], 0.050, "Aco", suave=False, res=16))
    # Tanque quadrado de um lado; ar e bateria do outro
    obs.append(caixa((0.50, 0.92, 0.52), (0.88, 0.50, 0.86), "Aco", 0.07, 5))
    for y in (0.24, 0.76):
        obs.append(caixa((0.515, 0.05, 0.535), (0.88, y, 0.86), "Cromo", 0.074, 5))
    obs.append(cilindro(0.055, 0.05, (0.90, 0.62, 1.14), "Cromo", "Z", 20))
    obs.append(caixa((0.44, 0.44, 0.40), (-0.88, 0.76, 0.88), "Aco", 0.02))
    for z in (0.72, 0.98):
        obs.append(cilindro(0.115, 0.62, (-0.90, 0.16, z), "Aco", "Y", 28, 0.03))
    # Escapamento em pé atrás da cabine, com tela
    obs.append(tubo([(-0.35, 1.95, 0.80), (-0.70, 1.2, 0.78), (-0.98, 0.64, 1.05), (-0.98, 0.62, 1.4)], 0.055, "Aco", res=16))
    obs.append(cilindro(0.085, 0.95, (-0.98, 0.62, 1.90), "Aco", "Z", 32, 0.02))
    for i in range(12):
        obs.append(cilindro(0.094, 0.014, (-0.98, 0.62, 1.47 + i * 0.078), "Cromo", "Z", 24, 0.003))
    obs.append(tubo([(-0.98, 0.62, 2.36), (-0.98, 0.62, 2.80), (-0.98, 0.58, 2.93), (-0.98, 0.50, 2.98)], 0.050, "Cromo", res=16))
    obs.append(cilindro(0.050, 1.6, (0.98, 0.62, 1.95), "Aco", "Z", 24))
    obs.append(cilindro(0.125, 0.24, (0.98, 0.62, 2.84), "Aco", "Z", 32, 0.024))
    # Travessa de trás
    obs.append(caixa((1.90, 0.09, 0.20), (0, -3.76, 0.86), "Aco", 0.012))
    for s in (-1, 1):
        for i, m in enumerate(("Lanterna", "Pisca", "Re")):
            obs.append(cilindro(0.060, 0.03, (s * (0.84 - i * 0.16), -3.815, 0.86), m, "Y", 28, 0.010))
    obs.append(caixa((0.40, 0.012, 0.125), (0, -3.812, 0.86), "Placa", 0.004))
    obs.append(texto("CSC-2200", 0.092, (0, -3.820, 0.86), "Aco", (math.pi / 2, 0, 0), 0.001))
    obs.append(tubo([(-0.10, -3.80, 0.70), (-0.10, -3.92, 0.70), (0.10, -3.92, 0.70), (0.10, -3.80, 0.70)], 0.026, "Lanterna"))
    return obs


def cacamba():
    """Caçamba de brita: chapa com costela, frente que cobre a cabine e tampa de dobradiça em cima."""
    obs = []
    ym, comp = (C0 + C1) / 2, C0 - C1
    obs.append(caixa((MEIA * 2 - 0.10, comp, 0.07), (0, ym, FUNDO - 0.035), "Aco", 0.010))
    for i in range(10):  # travessas do fundo
        obs.append(caixa((2.30, 0.08, 0.13), (0, C0 - 0.22 - i * (comp - 0.44) / 9, FUNDO - 0.13), "Aco", 0.010))
    for s in (-1, 1):
        obs.append(caixa((0.10, comp - 0.2, 0.13), (s * 0.42, ym, FUNDO - 0.22), "Aco", 0.010))
        sec = [(1.17, FUNDO - 0.06), (1.205, FUNDO - 0.06), (1.205, BORDA), (1.17, BORDA)]
        obs.append(loft([[(s * x, y, z) for x, z in sec] for y in (C0, C1)], "Pintura", chanfro=0.006, angulo=40))
        # Costelas de perfil e a viga da borda, com o topo gasto
        for i in range(8):
            y = C0 - 0.10 - i * (comp - 0.20) / 7
            pts = [(s * 1.20, FUNDO - 0.04), (s * 1.262, FUNDO + 0.04), (s * 1.262, BORDA - 0.10), (s * 1.20, BORDA - 0.02)]
            obs.append(chapa(pts if s > 0 else pts[::-1], 0.095, "Pintura", "Y", y, chanfro=0.010))
        obs.append(caixa((0.125, comp + 0.02, 0.085), (s * 1.205, ym, BORDA + 0.01), "Pintura", 0.016, 3))
        obs.append(caixa((0.060, comp, 0.012), (s * 1.205, ym, BORDA + 0.056), "Aco", 0.004))
        obs.append(caixa((0.09, comp, 0.10), (s * 1.215, ym, FUNDO - 0.03), "Pintura", 0.014, 3))
        for i in range(6):
            y = C0 - 0.42 - i * 0.643
            obs.append(tubo([(s * 1.225, y - 0.05, FUNDO + 0.02), (s * 1.285, y - 0.03, FUNDO - 0.03), (s * 1.285, y + 0.03, FUNDO - 0.03), (s * 1.225, y + 0.05, FUNDO + 0.02)], 0.009, "Aco"))
        # Pistão de lado da caçamba
        obs.append(tubo([(s * 0.52, 0.30, 0.98), (s * 0.52, -0.55, 1.26)], 0.055, "Aco", suave=False, res=18))
        obs.append(tubo([(s * 0.52, -0.55, 1.26), (s * 0.52, -0.80, 1.34)], 0.036, "Cromo", suave=False, res=18))
    # Frente alta com aba sobre a cabine
    obs.append(caixa((MEIA * 2 - 0.08, 0.05, BORDA - FUNDO + 0.62), (0, C0 - 0.01, (FUNDO + BORDA + 0.62) / 2), "Pintura", 0.010))
    for x in (-0.90, -0.45, 0, 0.45, 0.90):
        obs.append(caixa((0.08, 0.06, 1.38), (x, C0 + 0.035, 2.12), "Pintura", 0.012, 3))
    aba = [[(x, y, z) for y, z in ((C0 - 0.03, 2.86), (C0 + 0.05, 2.88), (1.40, 2.98), (1.46, 2.95), (1.46, 3.03), (1.40, 3.055), (C0 + 0.02, 2.96), (C0 - 0.03, 2.94))] for x in (-1.12, 1.12)]
    obs.append(loft(aba, "Pintura", nome="aba", chanfro=0.010, seg=3, angulo=40))
    for x in (-0.80, 0, 0.80):
        obs.append(chapa([(C0, 2.60), (C0, 2.87), (1.30, 2.965), (1.30, 2.935)], 0.05, "Pintura", "X", x, chanfro=0.008))
    # Tampa pendurada em cima, com travas embaixo
    obs.append(caixa((MEIA * 2 - 0.16, 0.05, BORDA - FUNDO + 0.02), (0, C1 - 0.02, (FUNDO + BORDA) / 2), "Pintura", 0.010))
    for x in (-0.95, -0.48, 0.48, 0.95):
        obs.append(caixa((0.09, 0.055, 0.80), (x, C1 - 0.060, (FUNDO + BORDA) / 2), "Pintura", 0.012, 3))
    obs.append(caixa((2.30, 0.07, 0.09), (0, C1 - 0.062, BORDA - 0.03), "Pintura", 0.012, 3))
    obs.append(caixa((2.30, 0.07, 0.09), (0, C1 - 0.062, FUNDO + 0.02), "Pintura", 0.012, 3))
    for s in (-1, 1):
        obs.append(cilindro(0.045, 0.20, (s * 1.18, C1 - 0.03, BORDA + 0.06), "Cromo", "X", 24))
        obs.append(chapa([(C1 + 0.10, BORDA), (C1 - 0.08, BORDA), (C1 - 0.08, BORDA + 0.11), (C1 + 0.02, BORDA + 0.13)], 0.05, "Aco", "X", s * 1.23, chanfro=0.008))
        obs.append(tubo([(s * 1.19, C1 + 0.02, FUNDO - 0.02), (s * 1.19, C1 - 0.09, FUNDO - 0.03), (s * 1.19, C1 - 0.10, FUNDO + 0.06)], 0.020, "Aco", res=14))
    obs.append(texto("CARGA DE RESPEITO", 0.078, (0, C1 - 0.049, 1.88), "Creme", (math.pi / 2, 0, 0), 0.004))
    return obs


def letreiros():
    h = math.pi / 2
    return [texto("CASCUDO 2200", 0.085, (s * 1.100, FR - 0.70, 1.58), "Pintura", (h, 0, s * h), 0.002) for s in (-1, 1)]


corpo = juntar("Corpo", cabine() + nariz() + chassi() + cacamba() + letreiros())
pecas = [corpo, interior(-0.46, 1.02, 0.96, 1.735, 1.830), volante((-0.442, 1.51, 1.735), 48, 1.02),
         *rodas(RAIO, 0.32, 0.29, 0.175), eixo_rigido("EixoDianteiro", 0.0, 1.10), eixo_rigido("EixoTraseiro", 0.0, 1.10)]
exportar("cascudo.glb", pecas, [(DIANT, 1.00), (TRAS1, 0.93), (TRAS2, 0.93)], RAIO, {
    "frente": ((6.2, 8.8, 2.6), (0, 0.4, 1.35), 38), "tras": ((-6.0, -9.2, 3.6), (0, -0.4, 1.3), 38),
    "lado": ((12.0, 0, 1.9), (0, -0.1, 1.5), 38), "cabine": ((-0.44, 1.10, 2.22), (-0.3, 4, 1.7), 20), "nariz": ((2.2, 7.0, 1.9), (0, 3.0, 1.4), 38)})
