"""Modela o Carcará (8x8 de patrulha aposentado, fictício) e exporta assets/modelos/carcara.glb.

Uso: blender -b -P ferramentas/gerar_carcara.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/carcara.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

EIXOS, RAIO, BITOLA = (3.10, 1.60, -1.50, -3.00), 0.66, 1.05
FR, TR = 4.42, 2.52
PISO, BORDA, C0, C1, MEIA = 1.70, 2.38, 1.48, -4.52, 1.34
PERFIL = [
    (1.24, 1.17, FR - 0.10, TR + 0.02, 0.04), (1.32, 1.24, FR - 0.04, TR, 0.05), (1.60, 1.29, FR, TR, 0.05),
    (2.08, 1.30, FR - 0.03, TR, 0.05), (2.14, 1.295, FR - 0.05, TR, 0.05), (2.86, 1.13, FR - 0.25, TR + 0.05, 0.06),
    (2.93, 1.11, FR - 0.28, TR + 0.06, 0.07), (3.00, 1.05, FR - 0.40, TR + 0.12, 0.09), (3.03, 0.90, FR - 0.60, TR + 0.28, 0.10)]


def cabine():
    cab = Cabine(PERFIL, [(1.62, *PERFIL[2][1:]), *PERFIL[3:7], (2.965, 1.00, FR - 0.45, TR + 0.17, 0.09)], 9.0)
    obs, lado_x, frente_y = cab.obs, cab.lado_x, cab.frente_y
    for s in (-1, 1):
        cortar(cab.casca, cilindro(0.86, 0.66, (s * 1.12, EIXOS[0], 0.74), None, "X", 56, 0))
    zb, zt = 2.21, 2.79
    cab.parabrisa(zb, zt, 1.00, 2, 0.12, 0.07)
    cab.vigia(2.50, 0.90, 0.34)
    for s in (-1, 1):
        cab.lateral(s, zb, zt, 3.42, 0.94, 0.17)
        cab.fresta(s, 3.44, 2.24, 1.10, 1.24, 0.07, 0.10)
        obs.append(tubo([(s * (lado_x(z) - 0.008), 3.70, z) for z in (zb, 2.50, zt)], 0.012, "Borracha"))
        obs.append(caixa((0.035, 0.16, 0.035), (s * 1.312, 3.02, 1.96), "Aco", 0.012))
        for z in (1.82, 2.40, 2.76):
            obs.append(cilindro(0.021, 0.11, (s * (lado_x(z) + 0.006), 3.995, z), "Pintura", "Z"))
        # Reforço estampado na porta
        obs.append(tubo([(s * 1.299, 3.08, 1.74), (s * 1.299, 3.86, 1.74), (s * 1.300, 3.86, 2.02), (s * 1.300, 3.08, 2.02)], 0.014, "Pintura", fechado=True, suave=False))
        obs.append(tubo([(s * 1.29, 2.66, 1.62), (s * 1.37, 2.67, 1.68), (s * 1.33, 2.67, 2.46), (s * 1.22, 2.67, 2.54)], 0.015, "Aco"))
        # Aba reta do para-lama
        secs = []
        for y, z in ((2.18, 1.10), (2.42, 1.48), (2.66, 1.62), (3.54, 1.62), (3.78, 1.48), (3.98, 1.14)):
            secs.append([(s * x, y, z + d) for x, d in ((1.12, 0.0), (1.355, 0.0), (1.375, -0.018), (1.375, -0.050), (1.35, -0.050), (1.335, -0.026), (1.12, -0.026))])
        obs.append(loft(secs, "Pintura", nome="aba", angulo=30))
        obs.append(caixa((0.40, 0.014, 0.40), (s * 1.12, 2.25, 0.92), "Borracha", 0.004))
        # Espelho quadrado de braço reto
        obs.append(tubo([(s * 1.22, 4.14, 2.66), (s * 1.50, 4.22, 2.70), (s * 1.50, 4.22, 2.20), (s * 1.27, 4.16, 2.24)], 0.014, "Aco", suave=False))
        obs.append(caixa((0.22, 0.05, 0.42), (s * 1.51, 4.24, 2.45), "Aco", 0.018, 3))
        obs.append(caixa((0.19, 0.006, 0.38), (s * 1.51, 4.212, 2.45), "Espelho", 0.002))
        f = lambda x, z, d: (x, frente_y(z) + d, z)
        obs.append(tubo([f(s * 0.62, 2.80, 0.03), f(s * 0.56, 2.62, 0.028), f(s * 0.50, 2.46, 0.016)], 0.007, "Aco", suave=False))
        obs.append(tubo([f(s * 0.62, 2.60, 0.012), f(s * 0.40, 2.34, 0.012)], 0.009, "Borracha", suave=False))
        # Tela de ferro dobrável, erguida acima do vidro
        obs.append(tubo([f(s * 0.06, 2.875, 0.02), f(s * 1.02, 2.875, 0.02)], 0.012, "Aco", suave=False))
        for x in (0.14, 0.94):
            obs.append(caixa((0.07, 0.05, 0.05), (s * x, frente_y(2.865) + 0.01, 2.862), "Aco", 0.010))
    # Teto: escotilha, luzes e farol de busca
    obs.append(cilindro(0.33, 0.05, (0.42, 3.32, 3.045), "Pintura", "Z", 48, 0.012))
    obs.append(cilindro(0.28, 0.045, (0.42, 3.32, 3.085), "Pintura", "Z", 48, 0.016))
    obs.append(tubo([(0.36, 3.46, 3.10), (0.36, 3.46, 3.145), (0.48, 3.46, 3.145), (0.48, 3.46, 3.10)], 0.012, "Aco"))
    for x in (-0.66, -0.33, 0.0, 0.33, 0.66):
        obs.append(caixa((0.11, 0.07, 0.045), (x, 4.02, 3.020), "Pisca", 0.016, 3))
    obs += farol(-0.62, 3.84, 3.17, 0.095, "Aco", 0.13)
    obs.append(caixa((0.04, 0.05, 0.14), (-0.62, 3.77, 3.07), "Aco", 0.010))
    obs.append(tubo([(-0.95, 2.78, 2.95), (-0.95, 2.76, 3.40), (-0.96, 2.62, 4.15)], 0.006, "Borracha"))
    obs.append(cilindro(0.024, 0.10, (-0.95, 2.78, 3.03), "Aco", "Z", 20))
    return obs


def cara():
    obs, y = [], FR + 0.005
    # Grade: rasgos em pé numa chapa grossa da cor do caminhão
    m = loft([[(u, d, 1.72 + w) for u, w in ret_redondo(1.42, 0.44, 0.05, 6)] for d in (y - 0.02, y + 0.045)], "Pintura", nome="chapagrade")
    for i in range(13):
        x = (i - 6) * 0.100
        cortar(m, loft([[(x + u, d, 1.72 + w) for u, w in ret_redondo(0.054, 0.32, 0.022, 4)] for d in (y - 0.1, y + 0.1)], None, suave=False))
    m.data.materials.clear()
    obs.append(finalizar(m, "Pintura", 0.007, 2, 40))
    obs.append(caixa((1.36, 0.012, 0.38), (0, y - 0.010, 1.72), "Interior", 0.003))
    obs.append(texto("CARCARÁ", 0.125, (0, FR - 0.030, 2.045), "Creme", (math.pi / 2, 0, math.pi), 0.006))
    for s in (-1, 1):
        # Farol afundado com proteção de barra
        obs.append(caixa((0.34, 0.06, 0.34), (s * 0.95, y - 0.005, 1.70), "Aco", 0.030, 4))
        obs += farol(s * 0.95, y + 0.028, 1.70, 0.115, "Aco")
        for d in (-0.075, 0.0, 0.075):
            obs.append(tubo([(s * 0.95 + d, y + 0.03, 1.86), (s * 0.95 + d, y + 0.11, 1.83), (s * 0.95 + d, y + 0.11, 1.57), (s * 0.95 + d, y + 0.03, 1.54)], 0.008, "Aco"))
        obs.append(caixa((0.20, 0.05, 0.065), (s * 0.95, y - 0.02, 1.455), "Pisca", 0.018, 3))
    # Para-choque de chapa dobrada com furos, guincho dentro
    pts = [(-0.20, -0.10), (-0.12, 0.10), (0.16, 0.14), (0.20, 0.10), (0.20, -0.02), (-0.16, -0.12)]
    obs.append(loft([[(x, FR + 0.13 - 0.22 * max(0, abs(x) - 0.90) / 0.45 + d, 1.10 + z) for z, d in pts] for x in (-1.35, -1.18, -0.90, 0, 0.90, 1.18, 1.35)], "Aco", chanfro=0.012, angulo=35, nome="viga"))
    obs.append(caixa((0.72, 0.040, 0.27), (0, FR + 0.262, 1.10), "Aco", 0.014))
    for z in (1.04, 1.16):
        obs.append(cilindro(0.031, 0.42, (0, FR + 0.310, z), "Cromo", "X", 20))
    for x in (-0.23, 0.23):
        obs.append(cilindro(0.031, 0.18, (x, FR + 0.310, 1.10), "Cromo", "Z", 20))
        obs.append(caixa((0.055, 0.08, 0.24), (x * 1.24, FR + 0.290, 1.10), "Aco", 0.010))
    for s in (-1, 1):
        obs.append(tubo([(s * 0.58, FR + 0.25, 1.04), (s * 0.58, FR + 0.38, 1.04), (s * 0.58, FR + 0.38, 1.17), (s * 0.58, FR + 0.25, 1.17)], 0.028, "Lanterna"))
        obs.append(tubo([(s * 0.86, FR + 0.12, 0.92), (s * 0.86, FR + 0.10, 0.62), (s * 1.16, FR + 0.04, 0.62), (s * 1.16, FR + 0.04, 0.92)], 0.020, "Aco", suave=False))
        obs.append(caixa((0.32, 0.14, 0.03), (s * 1.01, FR + 0.06, 0.62), "Aco", 0.008))
    obs.append(caixa((0.42, 0.012, 0.13), (0, FR + 0.235, 0.845), "Placa", 0.004))
    obs.append(caixa((0.46, 0.02, 0.10), (0, FR + 0.215, 0.90), "Aco", 0.006))
    obs.append(texto("CRC-0008", 0.098, (0, FR + 0.243, 0.845), "Aco", (math.pi / 2, 0, math.pi), 0.001))
    return obs


def meio():
    """Entre a cabine e a carroceria: motor, estepe em pé, galões e descarga."""
    obs = [caixa((1.30, 0.80, 0.72), (0.0, 2.02, 1.66), "Pintura", 0.035, 4)]
    for i in range(9):
        obs.append(caixa((1.10, 0.025, 0.018), (0, 1.70 + i * 0.075, 2.028), "Aco", 0.005))
    e = juntar("estepe", pneu(0, 0.40) + aro(0, 1, 0.40, 0.08))
    e.data.transform(Matrix.Translation((-0.96, 2.00, 1.98)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(RAIO / 0.52, 4))
    obs.append(e)
    obs.append(tubo([(-1.10, 1.98, 1.20), (-1.22, 1.98, 1.32), (-1.24, 1.98, 1.98)], 0.030, "Aco", suave=False))
    obs.append(caixa((0.40, 0.75, 0.05), (-0.98, 2.00, 1.29), "Aco", 0.010))
    # Galões em pé do outro lado
    obs.append(caixa((0.40, 0.78, 0.05), (1.02, 1.98, 1.42), "Aco", 0.010))
    for i in range(3):
        g = 1.74 + i * 0.235
        obs.append(caixa((0.36, 0.19, 0.50), (1.04, g, 1.71), "Lona", 0.035, 4))
        obs.append(tubo([(0.92, g, 1.95), (0.92, g, 2.01), (1.14, g, 2.01), (1.14, g, 1.95)], 0.013, "Lona"))
        for a in (-1, 1):
            obs.append(tubo([(1.222, g - 0.065, 1.71 - a * 0.16), (1.222, g + 0.065, 1.71 + a * 0.16)], 0.009, "Lona", suave=False))
    obs.append(tubo([(1.24, 1.60, 1.60), (1.24, 2.34, 1.60)], 0.012, "Aco", suave=False))
    # Descarga e admissão altas, encostadas na cabine
    for x, z in ((0.60, 3.25), (0.36, 3.05)):
        obs.append(tubo([(x, 1.78, 2.00), (x, 1.78, z - 0.12), (x, 1.72, z), (x, 1.62, z + 0.03)], 0.055, "Aco", res=16))
    obs.append(cilindro(0.085, 0.62, (0.60, 1.78, 2.55), "Aco", "Z", 32, 0.018))
    for i in range(8):
        obs.append(cilindro(0.094, 0.014, (0.60, 1.78, 2.30 + i * 0.072), "Cromo", "Z", 24, 0.003))
    obs.append(tubo([(-0.30, 2.30, 2.00), (-0.30, 2.30, 3.10)], 0.070, "Aco", suave=False, res=18))
    obs.append(cilindro(0.135, 0.24, (-0.30, 2.30, 3.20), "Aco", "Z", 32, 0.026))
    return obs


def chassi():
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.10, 8.55, 0.30), (s * 0.44, -0.12, 1.16), "Aco", 0.010))
        for y in EIXOS:
            obs += feixe(s * 0.56, y, 0.84, 0.58, 6, 0.045, 0.014, 0.10)
        for y0, y1 in ((EIXOS[0], EIXOS[1]), (EIXOS[2], EIXOS[3])):
            obs.append(tubo([(s * 0.34, y0 - 0.05, 0.66), (s * 0.34, (y0 + y1) / 2, 0.90), (s * 0.34, y1 + 0.05, 0.66)], 0.032, "Aco", suave=False))
        # Para-lamas de chapa dobrada: o do segundo eixo e o corrido dos dois de trás
        for cam in (((0.80, 1.18), (1.00, 1.46), (1.24, 1.565), (1.96, 1.565), (2.14, 1.46)), ((-0.72, 1.14), (-0.92, 1.44), (-1.16, 1.555), (-3.34, 1.555), (-3.58, 1.44), (-3.78, 1.14))):
            secs = [[(s * x, y, z + d) for x, d in ((0.74, 0.0), (1.33, 0.0), (1.345, -0.016), (1.345, -0.045), (1.325, -0.045), (1.31, -0.022), (0.74, -0.022))] for y, z in cam]
            obs.append(loft(secs, "Aco", nome="paralama", angulo=30))  # fosco: de raspão a pintura vira espelho
        obs.append(caixa((0.56, 0.014, 0.52), (s * 1.05, -3.84, 0.88), "Borracha", 0.004))
        # Tanques cilíndricos compridos entre os grupos de eixo
        obs.append(cilindro(0.33, 1.30, (s * 0.92, 0.05, 1.02), "Aco", "Y", 40, 0.03))
        for d in (-0.45, 0.45):
            obs.append(cilindro(0.338, 0.055, (s * 0.92, 0.05 + d, 1.02), "Cromo", "Y", 40, 0.004))
        obs.append(cilindro(0.055, 0.05, (s * 0.92, 0.25, 1.36), "Cromo", "Z", 20))
    for y in (3.9, 2.4, 0.7, -0.6, -2.25, -4.2):
        obs.append(caixa((0.88, 0.12, 0.22), (0, y, 1.16), "Aco", 0.012))
    obs.append(caixa((0.60, 1.30, 0.56), (0, 2.30, 1.12), "Aco", 0.07, 3))
    obs.append(caixa((0.54, 0.46, 0.44), (0, 0.35, 0.98), "Aco", 0.06, 3))
    for y0, z0, y1, z1 in ((0.55, 0.92, EIXOS[1] - 0.28, 0.72), (EIXOS[1] + 0.22, 0.72, EIXOS[0] - 0.28, 0.72), (0.12, 0.92, EIXOS[2] + 0.28, 0.72), (EIXOS[2] - 0.22, 0.72, EIXOS[3] + 0.28, 0.72)):
        obs.append(tubo([(0, y0, z0), (0, y1, z1)], 0.052, "Aco", suave=False, res=16))
    # Travessa de trás com engate de reboque
    obs.append(caixa((2.50, 0.10, 0.26), (0, -4.44, 1.16), "Aco", 0.014))
    for s in (-1, 1):
        for i, m in enumerate(("Lanterna", "Pisca", "Re")):
            obs.append(cilindro(0.062, 0.03, (s * (1.10 - i * 0.17), -4.500, 1.16), m, "Y", 28, 0.010))
        obs.append(tubo([(s * 1.24, -4.50, 1.06), (s * 0.85, -4.55, 1.06), (s * 0.85, -4.55, 1.26), (s * 1.24, -4.50, 1.26)], 0.011, "Aco", fechado=True, suave=False))
    obs.append(caixa((0.34, 0.16, 0.26), (0, -4.50, 1.08), "Aco", 0.020))
    obs.append(tubo([(-0.07, -4.56, 1.08), (-0.07, -4.68, 1.08), (0.07, -4.68, 1.08), (0.07, -4.56, 1.08)], 0.028, "Lanterna"))
    obs.append(caixa((0.42, 0.012, 0.13), (0.44, -4.497, 0.985), "Placa", 0.004))
    obs.append(texto("CRC-0008", 0.098, (0.44, -4.505, 0.985), "Aco", (math.pi / 2, 0, 0), 0.001))
    return obs


def carga():
    """Carroceria militar: assoalho de prancha, laterais baixas de aço e arcos de lona recolhidos na frente."""
    obs = []
    ym, comp = (C0 + C1) / 2, C0 - C1
    for i in range(13):
        obs.append(caixa((0.196, comp - 0.04, 0.045), ((i - 6) * 0.201, ym, PISO - 0.022), "Madeira", 0.006))
    for i in range(11):
        obs.append(caixa((2.60, 0.09, 0.12), (0, C0 - 0.20 - i * (comp - 0.40) / 10, PISO - 0.11), "Aco", 0.010))
    for s in (-1, 1):
        obs.append(caixa((0.12, comp - 0.3, 0.16), (s * 0.44, ym, PISO - 0.25), "Aco", 0.010))
        obs.append(caixa((0.05, comp + 0.02, 0.15), (s * 1.325, ym, PISO - 0.055), "Pintura", 0.012, 3))
        n, vao = 5, comp / 5
        for i in range(n):  # tampas laterais, uma por vão, com X estampado
            y = C0 - vao * (i + 0.5)
            obs.append(caixa((0.040, vao - 0.10, 0.56), (s * 1.300, y, PISO + 0.335), "Pintura", 0.010, 3))
            obs.append(tubo([(s * 1.322, y - vao / 2 + 0.12, PISO + 0.12), (s * 1.322, y + vao / 2 - 0.12, PISO + 0.12), (s * 1.322, y + vao / 2 - 0.12, PISO + 0.56), (s * 1.322, y - vao / 2 + 0.12, PISO + 0.56)], 0.015, "Pintura", fechado=True, suave=False))
            for d in (-0.30, 0.30):
                obs.append(cilindro(0.022, 0.12, (s * 1.335, y + d, PISO + 0.045), "Aco", "Y", 18))
        for i in range(n + 1):  # fueiros
            y = C0 - 0.03 - i * (comp - 0.06) / n
            obs.append(caixa((0.075, 0.085, 0.90), (s * 1.310, y, PISO + 0.35), "Pintura", 0.012, 3))
            obs.append(caixa((0.030, 0.05, 0.10), (s * 1.355, y, PISO + 0.50), "Aco", 0.008))
        for i in range(8):
            y = C0 - 0.40 - i * 0.745
            obs.append(tubo([(s * 1.345, y - 0.05, PISO - 0.04), (s * 1.395, y - 0.03, PISO - 0.09), (s * 1.395, y + 0.03, PISO - 0.09), (s * 1.345, y + 0.05, PISO - 0.04)], 0.010, "Aco"))
    obs.append(caixa((2.58, 0.045, 0.60), (0, C1 + 0.01, PISO + 0.33), "Pintura", 0.010, 3))
    for x in (-0.86, 0, 0.86):
        obs.append(caixa((0.08, 0.05, 0.60), (x, C1 - 0.022, PISO + 0.33), "Pintura", 0.012, 3))
    # Frente alta de tubo e chapa, com os arcos da lona recolhidos
    obs.append(caixa((2.58, 0.045, 0.62), (0, C0 - 0.01, PISO + 0.33), "Pintura", 0.010, 3))
    obs.append(tubo([(-1.28, C0 + 0.02, PISO), (-1.28, C0 + 0.02, 3.02), (-1.16, C0 + 0.02, 3.14), (1.16, C0 + 0.02, 3.14), (1.28, C0 + 0.02, 3.02), (1.28, C0 + 0.02, PISO)], 0.036, "Aco", res=16))
    for x in (-0.80, -0.40, 0, 0.40, 0.80):
        obs.append(tubo([(x, C0 + 0.02, PISO + 0.62), (x, C0 + 0.02, 3.13)], 0.018, "Aco", suave=False))
    obs.append(tubo([(-1.28, C0 + 0.02, 2.75), (1.28, C0 + 0.02, 2.75)], 0.020, "Aco", suave=False))
    rolo = loft([[(x, C0 + 0.10 + r * math.cos(a), 3.17 + r * math.sin(a) * 0.86) for a in [i * math.tau / 20 for i in range(20)]]
                 for x, r in [(-1.14 + i * 2.28 / 18, 0.105 + 0.010 * math.sin(i * 2.1)) for i in range(19)]], "Lona", nome="rolo", angulo=60)
    obs.append(rolo)
    for x in (-0.85, -0.28, 0.28, 0.85):
        obs.append(tubo([(x, C0 + 0.10 + 0.118 * math.cos(a), 3.17 + 0.102 * math.sin(a)) for a in [i * math.tau / 24 for i in range(24)]], 0.010, "Banco", fechado=True))
    return obs


def letreiros():
    h = math.pi / 2
    obs = []
    for s in (-1, 1):
        obs.append(texto("PATRULHA DA SERRA", 0.058, (s * 1.301, 3.47, 1.88), "Creme", (h, 0, s * h), 0.002))
        obs.append(texto("08", 0.26, (s * 1.321, C0 - 0.60, PISO + 0.33), "Creme", (h, 0, s * h), 0.002))
        obs.append(texto("8x8", 0.16, (s * 1.321, C1 + 0.60, PISO + 0.33), "Creme", (h, 0, s * h), 0.002))
    obs.append(texto("MANTENHA DISTÂNCIA", 0.10, (0.0, C1 - 0.048, PISO + 0.32), "Creme", (h, 0, 0), 0.002))
    return obs


corpo = juntar("Corpo", cabine() + cara() + meio() + chassi() + carga() + letreiros())
pecas = [corpo, interior(-0.58, 1.22, 1.0, 3.980, 2.070, False), volante((-0.58, 3.745, 1.975), 42, 1.10),
         *rodas(RAIO, 0.44, 0.44, 0, 0.12), eixo_rigido("EixoDianteiro", 0.0, 1.20), eixo_rigido("EixoTraseiro", 0.0, 1.20)]
exportar("carcara.glb", pecas, [(y, BITOLA) for y in EIXOS], RAIO, {
    "frente": ((7.0, 10.2, 3.0), (0, 0.4, 1.65), 38), "tras": ((-6.8, -10.6, 3.9), (0, -0.4, 1.6), 38),
    "lado": ((14.0, 0, 2.1), (0, 0, 1.75), 38), "cabine": ((-0.58, 3.36, 2.56), (-0.4, 7, 2.1), 20), "nariz": ((2.6, 8.4, 2.3), (0, 3.6, 1.8), 38)})
