"""Modela a Mutuca 300 (picape 4x4 fictícia) e exporta assets/modelos/mutuca.glb.

Uso: blender -b -P ferramentas/gerar_mutuca.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/mutuca.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

EIXO, RAIO = 1.32, 0.39
TRAS, FRENTE = -0.50, 0.92
PERFIL = [
    (0.60, 0.755, FRENTE - 0.02, TRAS + 0.01, 0.05), (0.66, 0.785, FRENTE, TRAS, 0.07),
    (1.00, 0.80, FRENTE, TRAS, 0.08), (1.27, 0.798, FRENTE, TRAS, 0.08), (1.32, 0.785, FRENTE - 0.012, TRAS, 0.08),
    (1.79, 0.735, 0.735, TRAS + 0.03, 0.09), (1.86, 0.722, 0.705, TRAS + 0.04, 0.10),
    (1.905, 0.68, 0.655, TRAS + 0.08, 0.12), (1.935, 0.58, 0.55, TRAS + 0.18, 0.14), (1.95, 0.38, 0.35, TRAS + 0.37, 0.13)]


def cabine():
    cab = Cabine(PERFIL, [(0.68, *PERFIL[1][1:])] + PERFIL[2:7] + [(1.90, 0.60, 0.56, TRAS + 0.17, 0.14)], 1.80)
    obs, lado_x, frente_y = cab.obs, cab.lado_x, cab.frente_y
    zb, zt = 1.355, 1.775
    cab.parabrisa(zb, zt, 1.34, 1, aperta=0.075)
    cab.vigia(1.565, 1.06, 0.34)
    for s in (-1, 1):
        cab.lateral(s, zb, zt, 0.22, 0.94, 0.13)
        cab.fresta(s, 0.20, 1.225, 1.10, 1.14, 0.09, 0.07)
        obs.append(tubo([(s * (lado_x(z) - 0.008), 0.44, z) for z in (zb, 1.56, zt)], 0.009, "Borracha"))
        obs.append(caixa((0.026, 0.12, 0.024), (s * 0.812, -0.21, 1.19), "Cromo", 0.010))
        for z in (0.86, 1.18):
            obs.append(cilindro(0.014, 0.07, (s * (lado_x(z) + 0.003), 0.745, z), "Pintura", "Z"))
        # Estribo de tubo, que protege a soleira nas pedras
        obs.append(tubo([(s * 0.60, 0.72, 0.60), (s * 0.86, 0.66, 0.54), (s * 0.87, 0.5, 0.53), (s * 0.87, -0.38, 0.53),
                         (s * 0.86, -0.50, 0.54), (s * 0.60, -0.56, 0.60)], 0.026, "Aco", res=16))
        # Espelho
        obs.append(tubo([(s * 0.775, 0.66, 1.36), (s * 0.92, 0.72, 1.42), (s * 0.95, 0.72, 1.50)], 0.010, "Aco"))
        obs.append(caixa((0.17, 0.045, 0.22), (s * 0.955, 0.725, 1.55), "Aco", 0.02, 3))
        obs.append(caixa((0.145, 0.006, 0.19), (s * 0.955, 0.700, 1.55), "Espelho", 0.002))
        # Calha do teto
        obs.append(tubo([(s * (lado_x(1.81) + 0.006), y, 1.81) for y in (0.66, 0.1, -0.44)], 0.010, "Creme"))
        obs.append(tubo([(s * 0.46, frente_y(1.348) + 0.012, 1.345), (s * 0.20, frente_y(1.37) + 0.022, 1.37),
                         (s * 0.02 + 0.03, frente_y(1.385) + 0.012, 1.385)], 0.006, "Aco", suave=False))
    cab.pintar_teto()
    # Bagageiro com o estepe em cima do teto: a caçamba fica livre
    for s in (-1, 1):
        obs.append(tubo([(s * 0.60, 0.50, 2.03), (s * 0.60, -0.30, 2.03)], 0.014, "Aco", suave=False))
        for y in (0.42, -0.24):
            obs.append(tubo([(s * 0.60, y, 2.03), (s * 0.69, y, 1.87)], 0.011, "Aco", suave=False))
    for i in range(6):
        y = 0.50 - i * 0.16
        obs.append(tubo([(-0.60, y, 2.03), (0.60, y, 2.03)], 0.011, "Aco", suave=False))
    estepe = pneu(0, 0.31) + aro(0, 1, 0.31, 0.06)
    e = juntar("estepe", estepe)
    e.data.transform(Matrix.Translation((0, 0.10, 2.155)) @ Matrix.Rotation(-math.pi / 2, 4, "Y") @ Matrix.Scale(RAIO / 0.52, 4))
    obs.append(e)
    # Respiro alto: a tomada de ar que deixa entrar no vau
    obs.append(tubo([(0.74, 1.30, 1.06), (0.84, 1.18, 1.14), (0.85, 0.98, 1.30), (0.80, 0.80, 1.72), (0.79, 0.77, 1.94)], 0.030, "Aco", res=16))
    obs.append(cilindro(0.060, 0.11, (0.79, 0.77, 1.99), "Aco", "Z", 28, 0.012))
    return obs


def arco(s, y, x0, x1, r, z, mat, esp=0.03, ini=-8, fim=188):
    """Aba de para-lama em volta da roda."""
    secs = []
    for i in range(25):
        a = math.radians(ini + (fim - ini) * i / 24)
        c, n = math.cos(a), math.sin(a)
        secs.append([(s * x, y + c * (r + h), z + n * (r + h)) for x, h in
                     ((x0, 0), (x1 - 0.015, 0.0), (x1, 0.012), (x1, esp + 0.006), (x1 - 0.02, esp + 0.018), (x0, esp + 0.03))])
    return loft(secs, mat, nome="aba", angulo=50)


def frente():
    obs = []
    # Capô estreito e alto entre os para-lamas, à moda dos jipes antigos
    est = [(0.90, 0.60, 0.50, 1.285), (1.20, 0.585, 0.485, 1.272), (1.60, 0.565, 0.465, 1.248), (1.95, 0.545, 0.445, 1.215),
           (2.07, 0.54, 0.43, 1.195), (2.11, 0.53, 0.40, 1.165)]
    secs = []
    for y, b, c, t in est:
        meio = [(b, 0.74), (b, 1.02), (b * 0.995, t - 0.10), (b * 0.97, t - 0.05), (c + (b - c) * 0.4, t - 0.015), (c * 0.8, t), (c * 0.3, t + 0.007)]
        secs.append([(x, y, z) for x, z in meio] + [(-x, y, z) for x, z in reversed(meio)])
    obs.append(loft(secs, "Pintura", nome="capo", angulo=40))
    obs.append(tubo([(0, 0.93, 1.297), (0, 1.5, 1.264), (0, 2.05, 1.212)], 0.009, "Pintura"))
    for s in (-1, 1):
        for i in range(6):
            obs.append(caixa((0.020, 0.022, 0.13), (s * 0.575, 1.42 + i * 0.075, 1.12), "Pintura", 0.009, 3, rot=(0, 0, s * 0.35)))
        obs.append(caixa((0.02, 0.09, 0.022), (s * 0.56, 1.95, 1.09), "Cromo", 0.007))
        # Para-lama: caixa de cantos moles com o vão da roda recortado
        sec = [[(s * x, y, z) for x, z in ((0.54, 0.62), (0.80, 0.62), (0.815, 0.70), (0.815, t - 0.09), (0.80, t - 0.035), (0.76, t), (0.54, t + 0.012))]
               for y, t in ((0.915, 1.06), (1.10, 1.075), (1.70, 1.075), (1.98, 1.05), (2.08, 1.01), (2.105, 0.96))]
        p = loft(sec, "Pintura", nome="paralama", angulo=40)
        cortar(p, cilindro(0.475, 1.2, (s * 0.80, EIXO, 0.47), None, "X", 48, 0))
        p.data.materials.clear()
        finalizar(p, "Pintura", 0.006, 2, 40)
        obs.append(p)
        obs.append(arco(s, EIXO, 0.70, 0.885, 0.472, 0.47, "Borracha", ini=2, fim=178))
        obs.append(caixa((0.24, 0.010, 0.20), (s * 0.74, 0.83, 0.53), "Borracha", 0.004))
        # Pisca em cima do para-lama
        obs.append(caixa((0.06, 0.09, 0.045), (s * 0.70, 1.92, 1.085), "Pisca", 0.018, 3))
    # Máscara: chapa creme com fendas em pé e faróis redondos dentro dela
    chapa = [(u, 0.945 + w) for u, w in ret_redondo(1.50, 0.42, 0.09, 6)]
    m = loft([[(u, 2.095, z) for u, z in chapa], [(u, 2.135, z) for u, z in chapa]], "Creme", nome="mascara")
    for i in range(7):
        x = (i - 3) * 0.088
        f = [(x + u, 0.955 + w) for u, w in ret_redondo(0.050, 0.27, 0.024, 4)]
        cortar(m, loft([[(u, 2.05, z) for u, z in f], [(u, 2.2, z) for u, z in f]], None, suave=False))
    m.data.materials.clear()
    obs.append(finalizar(m, "Creme", 0.008, 2, 40))
    obs.append(caixa((0.70, 0.02, 0.32), (0, 2.100, 0.955), "Interior", 0.004))
    for s in (-1, 1):
        ar = torno([(0.0, 0.118), (0.030, 0.114), (0.036, 0.100), (0.02, 0.092)], "Cromo", 36)
        l = torno([(0.012, 0.096), (0.036, 0.070), (0.048, 0.035), (0.050, 0.001)], "Farol", 36)
        re = torno([(0.010, 0.094), (0.004, 0.05), (0.004, 0.001)], "Cromo", 28)
        for o in (ar, l, re):
            o.rotation_euler, o.location = (0, 0, math.pi / 2), (s * 0.55, 2.132, 0.99)
            obs.append(o)
        obs.append(cilindro(0.030, 0.02, (s * 0.55, 2.140, 0.815), "Pisca", "Y", 24, 0.008))
    # Para-choque de aço com guincho e quebra-mato
    pts = [(-0.10, 0.0), (-0.10, 0.10), (0.10, 0.10), (0.10, 0.0)]
    obs.append(loft([[(x, 2.20 - 0.16 * max(0, abs(x) - 0.55) / 0.3 + d, 0.64 + z * (1 - 0.35 * max(0, abs(x) - 0.55) / 0.3)) for z, d in pts]
                     for x in (-0.85, -0.70, -0.55, 0, 0.55, 0.70, 0.85)], "Aco", chanfro=0.010, angulo=40))
    obs.append(caixa((0.60, 0.22, 0.03), (0, 2.20, 0.755), "Aco", 0.008))
    obs.append(cilindro(0.045, 0.30, (0, 2.20, 0.86), "Aco", "X", 28))
    for i in range(12):
        a = torno([(-0.010, 0.050), (-0.005, 0.058), (0.005, 0.058), (0.010, 0.050)], "Aco", 20)
        a.location = (-0.13 + i * 0.0236, 2.20, 0.86)
        obs.append(a)
    for x, l in ((-0.21, 0.10), (0.22, 0.13)):
        obs.append(cilindro(0.068, l, (x, 2.20, 0.86), "Aco", "X", 28, 0.012))
    obs.append(caixa((0.26, 0.025, 0.07), (0, 2.315, 0.70), "Cromo", 0.010))
    obs.append(tubo([(-0.36, 2.27, 0.72), (-0.36, 2.29, 1.02), (-0.30, 2.285, 1.13), (0.0, 2.285, 1.15), (0.30, 2.285, 1.13), (0.36, 2.29, 1.02), (0.36, 2.27, 0.72)], 0.022, "Aco", res=16))
    for x in (-0.19, 0.19):
        obs.append(cilindro(0.075, 0.05, (x, 2.30, 1.215), "Aco", "Y", 28, 0.014))
        obs.append(cilindro(0.064, 0.02, (x, 2.325, 1.215), "Farol", "Y", 28, 0.008))
    for s in (-1, 1):
        obs.append(tubo([(s * 0.64, 2.28, 0.60), (s * 0.64, 2.35, 0.60), (s * 0.64, 2.35, 0.67), (s * 0.64, 2.28, 0.67)], 0.014, "Lanterna"))
    # Miolo do cofre, visto por baixo
    obs.append(caixa((0.44, 0.75, 0.30), (0, 1.45, 0.68), "Aco", 0.05, 3))
    return obs


def chassi():
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.06, 4.25, 0.11), (s * 0.34, -0.03, 0.63), "Aco", 0.008))
        for y in (EIXO, -EIXO):
            for i in range(4):
                c = 0.44 - i * 0.075
                obs.append(tubo([(s * 0.44, y + t * c, 0.475 - 0.010 * i + 0.075 * t * t * (c / 0.44) ** 2) for t in (-1, -0.5, 0, 0.5, 1)], 0.012, "Aco"))
            obs.append(cilindro(0.028, 0.30, (s * 0.46, y - 0.16, 0.62), "Cromo", "Z", 20))
            obs.append(cilindro(0.040, 0.14, (s * 0.46, y - 0.16, 0.70), "Lanterna", "Z", 20))
    for y in (1.95, 0.75, -0.55, -2.05):
        obs.append(caixa((0.68, 0.07, 0.08), (0, y, 0.63), "Aco", 0.008))
    obs.append(caixa((0.28, 0.80, 0.26), (0, 0.62, 0.62), "Aco", 0.05, 3))
    for y0, y1 in ((0.2, -1.18), (0.4, 1.15)):
        obs.append(tubo([(0.02, y0, 0.52), (0, y1, 0.42)], 0.028, "Aco", suave=False, res=16))
    obs.append(caixa((0.40, 0.62, 0.20), (0.0, -1.80, 0.62), "Aco", 0.05, 3))
    obs.append(tubo([(-0.25, 0.4, 0.52), (-0.28, -0.6, 0.50), (-0.56, -1.0, 0.72), (-0.58, -1.8, 0.62), (-0.60, -2.24, 0.56)], 0.026, "Aco", res=16))
    # Travessa de trás com lanternas
    obs.append(caixa((1.62, 0.09, 0.13), (0, -2.27, 0.66), "Aco", 0.012))
    for s in (-1, 1):
        for i, m in enumerate(("Lanterna", "Pisca")):
            obs.append(cilindro(0.045, 0.03, (s * (0.72 - i * 0.12), -2.322, 0.66), m, "Y", 28, 0.010))
        obs.append(caixa((0.24, 0.010, 0.22), (s * 0.74, -1.82, 0.52), "Borracha", 0.004))
    obs.append(caixa((0.36, 0.010, 0.11), (0, -2.320, 0.66), "Placa", 0.004))
    obs.append(caixa((0.09, 0.10, 0.05), (0, -2.33, 0.575), "Aco", 0.010))
    obs.append(texto("MTC-0300", 0.082, (0, -2.327, 0.66), "Aco", (math.pi / 2, 0, 0), 0.001))
    return obs


def cacamba():
    obs = []
    y0, y1 = -0.54, -2.19
    ym, comp = (y0 + y1) / 2, y0 - y1
    obs.append(caixa((1.58, comp, 0.06), (0, ym, 0.862), "Aco", 0.008))
    for i in range(9):  # assoalho de ripas
        obs.append(caixa((0.160, comp - 0.05, 0.028), ((i - 4) * 0.172, ym, 0.906), "Madeira", 0.004))
    for s in (-1, 1):
        lado = loft([[(s * x, y, z) for x, z in ((0.755, 0.66), (0.80, 0.66), (0.812, 0.72), (0.812, 1.14), (0.80, 1.17), (0.755, 1.17))]
                     for y in (y0, y1)], "Pintura", nome="lado", angulo=40)
        cortar(lado, cilindro(0.475, 0.5, (s * 0.80, -EIXO, 0.47), None, "X", 48, 0))
        lado.data.materials.clear()
        obs.append(finalizar(lado, "Pintura", 0.006, 2, 40))
        obs.append(arco(s, -EIXO, 0.70, 0.885, 0.472, 0.47, "Borracha", ini=2, fim=178))
        # Caixa de roda por dentro
        obs.append(arco(s, -EIXO, 0.55, 0.78, 0.455, 0.47, "Aco", 0.012, 20, 160))
        obs.append(tubo([(s * 0.815, y0 - 0.02, 1.155), (s * 0.815, y1 + 0.02, 1.155)], 0.013, "Pintura", suave=False))
        # Grade de madeira em cima da lataria
        for i in range(4):
            y = y0 - 0.08 - i * (comp - 0.16) / 3
            obs.append(caixa((0.032, 0.055, 0.36), (s * 0.772, y, 1.20), "Aco", 0.006))
        for z in (1.235, 1.335):
            t = caixa((0.026, comp - 0.02, 0.080), (s * 0.798, ym, z), "Madeira", 0.007)
            obs.append(t)
    frente = caixa((1.58, 0.04, 0.50), (0, y0 - 0.02, 0.92), "Pintura", 0.010)
    obs.append(frente)
    for z in (1.235, 1.335):
        obs.append(caixa((1.56, 0.026, 0.080), (0, y0 - 0.02, z), "Madeira", 0.007))
        obs.append(caixa((1.56, 0.026, 0.080), (0, y1 + 0.01, z), "Madeira", 0.007))
    # Tampa com o nome e correntes
    obs.append(caixa((1.50, 0.045, 0.37), (0, y1 + 0.015, 0.985), "Pintura", 0.012, 3))
    obs.append(caixa((1.30, 0.012, 0.24), (0, y1 - 0.012, 0.985), "Pintura", 0.005))
    obs.append(texto("MUTUCA", 0.15, (0, y1 - 0.020, 0.985), "Creme", (math.pi / 2, 0, 0), 0.004))
    for s in (-1, 1):
        obs.append(tubo([(s * 0.76, y1 + 0.10, 1.16), (s * 0.77, y1 + 0.03, 1.03), (s * 0.73, y1 - 0.01, 1.14)], 0.006, "Cromo"))
    # Santantônio
    y = y0 - 0.09
    obs.append(tubo([(-0.70, y, 0.93), (-0.70, y, 1.70), (-0.66, y, 1.88), (-0.52, y, 1.98), (0.52, y, 1.98), (0.66, y, 1.88),
                     (0.70, y, 1.70), (0.70, y, 0.93)], 0.027, "Aco", res=16))
    for s in (-1, 1):
        obs.append(tubo([(s * 0.67, y, 1.80), (s * 0.70, y - 0.45, 1.36), (s * 0.70, y - 0.55, 1.18)], 0.022, "Aco", res=16))
        obs.append(cilindro(0.070, 0.05, (s * 0.30, y - 0.02, 2.06), "Aco", "Y", 28, 0.014))
        obs.append(cilindro(0.060, 0.02, (s * 0.30, y - 0.045, 2.06), "Farol", "Y", 28, 0.006))
    return obs


def letreiros():
    h = math.pi / 2
    return [texto("MUTUCA", 0.062, (s * 0.590, 1.24, 1.12), "Cromo", (h, 0, s * h + s * 0.03)) for s in (-1, 1)] + \
        [texto("300", 0.10, (s * 0.804, -0.33, 0.92), "Creme", (h, 0, s * h), 0.002) for s in (-1, 1)] + \
        [texto("PEQUENA, MAS INCOMODA", 0.055, (0, 0.722, 1.832), "Pintura", (h - 0.4, 0, math.pi), 0.004)]


corpo = juntar("Corpo", cabine() + frente() + chassi() + cacamba() + letreiros())
pecas = [corpo, interior(-0.45, 0.905, 0.8, 0.478, 1.335), volante((-0.36, 0.30, 1.30), 55, 0.86),
         *rodas(RAIO, 0.24, 0.24, 0, 0.07), eixo_rigido("EixoDianteiro", 0.18, 0.70), eixo_rigido("EixoTraseiro", 0.0, 0.70)]
exportar("mutuca.glb", pecas, [(EIXO, 0.72), (-EIXO, 0.72)], RAIO, {
    "frente": ((3.7, 5.3, 1.8), (0, 0.15, 0.95), 38), "tras": ((-3.6, -5.4, 2.1), (0, -0.2, 0.95), 38),
    "lado": ((7.6, 0, 1.4), (0, 0, 1.0), 42), "cabine": ((-0.36, -0.06, 1.60), (-0.26, 3, 1.30), 20),
    "nariz": ((1.4, 3.9, 1.4), (0, 1.6, 0.95), 40)})
