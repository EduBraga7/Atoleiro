"""Modela o Boiadeiro 2600 (cara-chata 6x6 fictício) e exporta assets/modelos/boiadeiro.glb.

Uso: blender -b -P ferramentas/gerar_boiadeiro.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/boiadeiro.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

DIANT, TRAS1, TRAS2, RAIO = 2.75, -1.45, -2.80, 0.60
FR, TR = 3.79, 1.97
PERFIL = [
    (1.16, 1.10, FR - 0.04, TR + 0.03, 0.08), (1.24, 1.155, FR - 0.01, TR, 0.11), (1.70, 1.18, FR, TR, 0.13),
    (2.17, 1.18, FR - 0.01, TR, 0.13), (2.23, 1.165, FR - 0.025, TR, 0.13), (2.90, 1.125, FR - 0.13, TR + 0.02, 0.13),
    (3.00, 1.105, FR - 0.16, TR + 0.04, 0.15), (3.07, 1.05, FR - 0.23, TR + 0.10, 0.18),
    (3.12, 0.92, FR - 0.37, TR + 0.24, 0.20), (3.145, 0.62, FR - 0.68, TR + 0.55, 0.20)]


def cabine():
    cab = Cabine(PERFIL, [(1.545, *PERFIL[2][1:]), *PERFIL[2:7], (3.075, 0.95, FR - 0.36, TR + 0.22, 0.20)], 2.90)
    obs, lado_x, frente_y = cab.obs, cab.lado_x, cab.frente_y
    # Vão da roda, com folga para o fim de curso da mola
    for s in (-1, 1):
        cortar(cab.casca, cilindro(0.79, 0.62, (s * 1.02, DIANT, 0.70), None, "X", 56, 0))
    zb, zt = 2.27, 2.86
    cab.parabrisa(zb, zt, 1.02, 2, 0.05, 0.05)
    cab.vigia(2.56, 1.30, 0.42)
    for s in (-1, 1):
        cab.lateral(s, zb, zt, 2.93, 1.06, 0.16)
        cab.fresta(s, 2.93, 2.23, 1.20, 1.40, 0.10, 0.10)
        obs.append(tubo([(s * (lado_x(z) - 0.008), 3.22, z) for z in (zb, 2.56, zt)], 0.011, "Borracha"))
        obs.append(caixa((0.03, 0.15, 0.028), (s * 1.194, 2.48, 2.08), "Cromo", 0.012))
        for z in (1.74, 2.55):
            obs.append(cilindro(0.017, 0.09, (s * (lado_x(z) + 0.004), 3.565, z), "Pintura", "Z"))
        obs.append(caixa((0.014, 1.72, 0.024), (s * 1.184, 2.87, 1.93), "Cromo", 0.006))
        # Pega-mão atrás da porta e degraus na frente da roda
        obs.append(tubo([(s * 1.17, 2.17, 1.72), (s * 1.24, 2.17, 1.78), (s * 1.23, 2.17, 2.50), (s * 1.14, 2.17, 2.56)], 0.013, "Cromo"))
        obs.append(tubo([(s * 1.03, frente_y(2.0) - 0.01, 1.72), (s * 1.03, frente_y(2.0) + 0.06, 1.76), (s * 1.03, frente_y(2.0) + 0.05, 2.12), (s * 1.03, frente_y(2.16) - 0.01, 2.16)], 0.012, "Cromo"))
        # Aba de borracha do para-lama
        secs = []
        for i in range(27):
            a = math.radians(-12 + 204 * i / 26)
            c, n = math.cos(a), math.sin(a)
            secs.append([(s * x, DIANT + c * (0.785 + h), 0.70 + n * (0.785 + h)) for x, h in
                         ((1.02, 0), (1.225, 0), (1.245, 0.012), (1.245, 0.045), (1.225, 0.060), (1.02, 0.070))])
        obs.append(loft(secs, "Borracha", nome="aba", angulo=50))
        obs.append(caixa((0.46, 0.012, 0.44), (s * 1.00, 1.93, 0.66), "Borracha", 0.004))
        # Espelhos grandes de braço duplo
        obs.append(tubo([(s * 1.11, 3.56, 2.80), (s * 1.34, 3.66, 2.84), (s * 1.42, 3.67, 2.76), (s * 1.42, 3.67, 2.24), (s * 1.34, 3.66, 2.16), (s * 1.16, 3.60, 2.20)], 0.013, "Aco"))
        obs.append(caixa((0.22, 0.05, 0.44), (s * 1.43, 3.685, 2.50), "Aco", 0.02, 3))
        obs.append(caixa((0.19, 0.006, 0.40), (s * 1.43, 3.657, 2.50), "Espelho", 0.002))
        # Limpador deitado
        f = lambda x, z, d: (s * x, frente_y(z) + d, z)
        obs.append(tubo([f(0.92, 2.255, 0.012), f(0.66, 2.285, 0.030), f(0.42, 2.315, 0.022)], 0.007, "Aco", suave=False))
        obs.append(tubo([f(0.78, 2.300, 0.012), f(0.12, 2.335, 0.012)], 0.008, "Borracha", suave=False))
    cab.pintar_teto()
    # Pala creme sobre o para-brisa
    secs = []
    for x in (-1.10, -1.02, -0.5, 0, 0.5, 1.02, 1.10):
        cai = 0.05 * (abs(x) / 1.1) ** 4
        secs.append([(x, 3.60, 2.965 - cai), (x, 3.92 - cai, 2.885 - cai), (x, 3.93 - cai, 2.900 - cai), (x, 3.62, 2.990 - cai)])
    obs.append(loft(secs, "Creme", chanfro=0.004, angulo=40))
    for x in (-0.80, -0.40, 0, 0.40, 0.80):
        obs.append(caixa((0.12, 0.065, 0.045), (x, 3.42, 3.115), "Pisca", 0.018, 3))
    for x in (-0.42, 0.42):  # cornetas
        t = torno([(-0.22, 0.013), (-0.07, 0.018), (0.13, 0.036), (0.22, 0.075), (0.226, 0.070), (0.13, 0.026)], "Cromo", 24)
        t.rotation_euler, t.location = (0, 0, math.pi / 2), (x, 3.05, 3.24)
        obs += [t, caixa((0.035, 0.06, 0.10), (x, 3.02, 3.18), "Aco", 0.006)]
    # Grade: moldura creme funda com barras cromadas
    mold = [(u, 3.815, 1.70 + w) for u, w in ret_redondo(1.44, 0.44, 0.10, 8)]
    ext = [(u, 3.780, 1.70 + w) for u, w in ret_redondo(1.58, 0.58, 0.15, 8)]
    fr = [(u, 3.845, 1.70 + w) for u, w in ret_redondo(1.50, 0.50, 0.13, 8)]
    fd = [(u, 3.798, 1.70 + w) for u, w in ret_redondo(1.40, 0.40, 0.09, 8)]
    obs.append(loft([ext, fr, mold, fd], "Creme", tampas=(False, False), nome="moldura", angulo=50))
    obs.append(malha("fundo", fd, [tuple(range(len(fd)))], "Interior", suave=False))
    for i in range(5):
        obs.append(caixa((1.42 if 0 < i < 4 else 1.34, 0.034, 0.030), (0, 3.820, 1.54 + i * 0.080), "Cromo", 0.011, 3))
    for x in (-0.36, 0.36):
        obs.append(caixa((0.030, 0.030, 0.40), (x, 3.826, 1.70), "Cromo", 0.010, 3))
    for s in (-1, 1):  # faróis no canto da cabine
        base = torno([(-0.03, 0.150), (0.030, 0.146), (0.045, 0.130), (0.030, 0.118)], "Creme", 40)
        ar = torno([(0.028, 0.128), (0.056, 0.122), (0.062, 0.108), (0.040, 0.100)], "Cromo", 40)
        l = torno([(0.034, 0.106), (0.060, 0.078), (0.074, 0.040), (0.077, 0.001)], "Farol", 36)
        re = torno([(0.032, 0.104), (0.026, 0.05), (0.026, 0.001)], "Cromo", 28)
        for o in (base, ar, l, re):
            o.rotation_euler, o.location = (0, 0, math.pi / 2), (s * 0.94, 3.785, 1.37)
            obs.append(o)
        obs.append(caixa((0.13, 0.05, 0.07), (s * 0.94, 3.795, 1.62), "Pisca", 0.02, 3))
    # Tomada de ar alta, do outro lado do escapamento
    obs.append(tubo([(1.02, 1.86, 1.35), (1.04, 1.86, 1.8), (1.04, 1.86, 2.95)], 0.065, "Aco", res=16))
    obs.append(cilindro(0.115, 0.20, (1.04, 1.86, 3.05), "Aco", "Z", 32, 0.02))
    obs.append(cilindro(0.050, 0.05, (1.04, 1.86, 3.17), "Aco", "Z", 24, 0.01))
    # Escapamento em pé
    obs.append(tubo([(-0.55, 1.95, 0.95), (-0.95, 1.86, 1.00), (-1.03, 1.86, 1.2), (-1.03, 1.86, 1.5)], 0.055, "Aco", res=16))
    obs.append(cilindro(0.072, 1.05, (-1.03, 1.86, 2.05), "Aco", "Z"))
    for i in range(13):
        obs.append(cilindro(0.080, 0.014, (-1.03, 1.86, 1.58 + i * 0.078), "Cromo", "Z", 24, 0.003))
    obs.append(tubo([(-1.03, 1.86, 2.55), (-1.03, 1.86, 3.12), (-1.03, 1.80, 3.27), (-1.03, 1.70, 3.32)], 0.050, "Cromo", res=16))
    return obs


def parachoque():
    obs = []
    perfil = [(-0.19, 0.0), (-0.19, 0.055), (0.19, 0.055), (0.19, 0.0), (0.155, 0.0), (0.155, 0.03), (-0.155, 0.03), (-0.155, 0.0)]

    def viga(x):
        recuo = 0.16 * max(0, (abs(x) - 0.75) / 0.47) ** 1.6
        return [(x, 3.93 - recuo + d, 0.93 + z) for z, d in perfil]
    obs.append(loft([viga(x) for x in (-1.22, -1.12, -1.0, -0.88, -0.75, 0, 0.75, 0.88, 1.0, 1.12, 1.22)], "Creme", chanfro=0.010, angulo=40, nome="viga"))
    for s in (-1, 1):
        obs.append(caixa((0.10, 0.34, 0.20), (s * 0.42, 3.78, 0.96), "Aco", 0.01))
        obs.append(tubo([(s * 0.56, 3.97, 0.88), (s * 0.56, 4.07, 0.88), (s * 0.56, 4.07, 0.98), (s * 0.56, 3.97, 0.98)], 0.022, "Lanterna"))
        obs.append(cilindro(0.085, 0.035, (s * 0.84, 4.005, 0.93), "Farol", "Y", 28, 0.008))
        obs.append(cilindro(0.097, 0.05, (s * 0.84, 3.98, 0.93), "Aco", "Y", 28, 0.008))
    # Boca do guincho: chapa e roletes; o tambor fica atrás do para-choque
    obs.append(caixa((0.62, 0.025, 0.26), (0, 3.995, 1.00), "Aco", 0.012))
    for z in (0.94, 1.06):
        obs.append(cilindro(0.028, 0.34, (0, 4.045, z), "Cromo", "X", 20))
    for x in (-0.19, 0.19):
        obs.append(cilindro(0.028, 0.18, (x, 4.045, 1.00), "Cromo", "Z", 20))
        obs.append(caixa((0.05, 0.07, 0.22), (x * 1.25, 4.03, 1.00), "Aco", 0.010))
    obs.append(cilindro(0.11, 0.60, (0, 3.80, 1.02), "Aco", "X", 32))
    # Degrau de entrada nas pontas
    for s in (-1, 1):
        obs.append(caixa((0.34, 0.20, 0.03), (s * 1.02, 3.72, 0.80), "Aco", 0.008))
        obs.append(caixa((0.30, 0.03, 0.26), (s * 1.02, 3.66, 0.94), "Aco", 0.008))
    obs.append(caixa((0.42, 0.012, 0.13), (0, 3.992, 0.805), "Placa", 0.004))
    return obs


def chassi():
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.08, 7.55, 0.26), (s * 0.42, -0.08, 1.06), "Aco", 0.010))
        for y in (DIANT, TRAS1, TRAS2):
            n = 6 if y == DIANT else 8
            base = 0.62 if y == DIANT else 0.60
            for i in range(n):
                c = base - i * 0.065
                p = [(s * 0.54, y + t * c, 0.76 - 0.016 * i + 0.11 * t * t * (c / base) ** 2) for t in (-1, -0.6, -0.2, 0.2, 0.6, 1)]
                v, f = [], []
                for q in p:
                    v += [(q[0] - 0.042, q[1], q[2]), (q[0] + 0.042, q[1], q[2]), (q[0] + 0.042, q[1], q[2] + 0.013), (q[0] - 0.042, q[1], q[2] + 0.013)]
                for j in range(5):
                    a = j * 4
                    f += [(a + k, a + (k + 1) % 4, a + 4 + (k + 1) % 4, a + 4 + k) for k in range(4)]
                f += [(0, 1, 2, 3), (20, 21, 22, 23)]
                obs.append(malha("mola", v, f, "Aco", chanfro=0.002, seg=1))
            for e in (-base, base):
                obs.append(caixa((0.06, 0.08, 0.17), (s * 0.50, y + e, 0.95), "Aco", 0.012))
        # Tensor do tandem
        obs.append(tubo([(s * 0.33, TRAS1 + 0.05, 0.60), (s * 0.33, (TRAS1 + TRAS2) / 2, 0.82), (s * 0.33, TRAS2 - 0.05, 0.60)], 0.028, "Aco", suave=False))
    for y in (3.5, 1.9, 0.9, -0.4, -2.12, -3.7):
        obs.append(caixa((0.84, 0.10, 0.18), (0, y, 1.06), "Aco", 0.012))
    # Motor sob a cabine, câmbio, caixa de transferência e cardãs
    obs.append(caixa((0.70, 1.25, 0.52), (0, 2.75, 1.10), "Aco", 0.07, 3))
    obs.append(caixa((0.40, 0.85, 0.40), (0, 1.55, 0.98), "Aco", 0.07, 3))
    obs.append(caixa((0.50, 0.40, 0.40), (0.04, 0.45, 0.88), "Aco", 0.06, 3))
    for y0, z0, y1, z1 in ((0.25, 0.82, TRAS1 + 0.28, 0.63), (0.65, 0.82, DIANT - 0.30, 0.63), (TRAS1 - 0.22, 0.64, TRAS2 + 0.28, 0.64)):
        obs.append(tubo([(0.03, y0, z0), (0, y1, z1)], 0.045, "Aco", suave=False, res=16))
    # Dois tanques de um lado; caixa de ferramentas, bateria e cilindros de ar do outro
    for y in (1.12, -0.10):
        obs.append(cilindro(0.31, 1.08, (0.86, y, 0.92), "Aco", "Y", 40, 0.03))
        for d in (-0.36, 0.36):
            obs.append(cilindro(0.318, 0.055, (0.86, y + d, 0.92), "Cromo", "Y", 40, 0.004))
        obs.append(cilindro(0.055, 0.05, (0.86, y + 0.2, 1.24), "Cromo", "Z", 20))
    obs.append(caixa((0.48, 0.95, 0.46), (-0.88, 1.12, 0.94), "Aco", 0.02))
    for y in (0.88, 1.36):
        obs.append(caixa((0.02, 0.10, 0.03), (-1.125, y, 1.04), "Cromo", 0.006))
    for z in (0.80, 1.06):
        obs.append(cilindro(0.115, 0.95, (-0.92, -0.05, z), "Aco", "Y", 28, 0.03))
        for d in (-0.3, 0.3):
            obs.append(cilindro(0.120, 0.03, (-0.92, -0.05 + d, z), "Cromo", "Y", 28, 0.004))
    # Para-lama corrido sobre os dois eixos de trás
    for s in (-1, 1):
        caminho = []
        for i in range(8):
            a = math.radians(15 + i * 75 / 7)
            caminho.append((TRAS1 + math.cos(a) * 0.74, 0.60 + math.sin(a) * 0.74, math.cos(a), math.sin(a)))
        for i in range(8):
            a = math.radians(90 + i * 75 / 7)
            caminho.append((TRAS2 + math.cos(a) * 0.74, 0.60 + math.sin(a) * 0.74, math.cos(a), math.sin(a)))
        secs = [[(s * x, y + ny * h, z + nz * h) for x, h in ((0.58, 0), (1.27, 0), (1.285, -0.035), (1.272, -0.035), (1.258, -0.013), (0.58, -0.013))]
                for y, z, ny, nz in caminho]
        obs.append(loft(secs, "Aco", angulo=50))
        obs.append(caixa((0.68, 0.012, 0.56), (s * 0.94, -3.58, 0.62), "Borracha", 0.004))
    # Travessa de trás
    obs.append(caixa((2.42, 0.10, 0.24), (0, -3.90, 1.02), "Creme", 0.012))
    for s in (-1, 1):
        for i, m in enumerate(("Lanterna", "Pisca", "Re")):
            x = s * (1.04 - i * 0.18)
            obs.append(cilindro(0.066, 0.03, (x, -3.960, 1.02), m, "Y", 28, 0.010))
            obs.append(cilindro(0.074, 0.02, (x, -3.952, 1.02), "Cromo", "Y", 28, 0.004))
    obs.append(caixa((0.42, 0.012, 0.13), (0, -3.957, 0.99), "Placa", 0.004))
    # Ganchos de amarração
    for s in (-1, 1):
        for i in range(9):
            y = 1.45 - i * 0.64
            obs.append(tubo([(s * 1.21, y - 0.04, 1.45), (s * 1.26, y - 0.03, 1.40), (s * 1.26, y + 0.03, 1.40), (s * 1.21, y + 0.04, 1.45)], 0.008, "Aco"))
    return obs


def letreiros():
    h = math.pi / 2
    obs = [caixa((2.42, 0.02, 0.14), (0, -3.962, 1.215), "Creme", 0.006),
           texto("QUEM TEM PRESSA VAI NA FRENTE  ·  E ME ESPERA NO ATOLEIRO", 0.066, (0, -3.975, 1.215), "Pintura", (h, 0, 0), 0.002)]
    obs.append(texto("BOIADEIRO", 0.135, (0, 3.785, 2.075), "Creme", (h, 0, math.pi), 0.012))
    for s in (-1, 1):
        obs.append(texto("2600  6x6", 0.10, (s * 1.182, 2.93, 1.80), "Creme", (h, 0, s * h), 0.003))
        obs.append(texto("ATL-2600", 0.10, (0, 4.000 if s > 0 else -3.965, 0.805 if s > 0 else 0.99), "Aco", (h, 0, math.pi if s > 0 else 0), 0.001))
    return obs


corpo = juntar("Corpo", cabine() + parachoque() + chassi() + carroceria(1.75, -4.01, 1.513, 1.255) + letreiros())
pecas = [corpo, interior(-0.55, 1.10, 1.0, 3.395, 2.115, False), volante((-0.55, 3.16, 2.02), 42, 1.10),
         *rodas(RAIO, 0.38, 0.30, 0.18), eixo_rigido("EixoDianteiro", 0.18, 1.15), eixo_rigido("EixoTraseiro", 0.0, 1.15)]
exportar("boiadeiro.glb", pecas, [(DIANT, 1.02), (TRAS1, 0.95), (TRAS2, 0.95)], RAIO, {
    "frente": ((6.4, 9.0, 2.6), (0, 0.5, 1.55), 38), "tras": ((-6.2, -9.4, 3.4), (0, -0.4, 1.5), 38),
    "lado": ((12.5, 0, 1.9), (0, 0, 1.6), 38), "nariz": ((2.2, 7.2, 1.9), (0, 3.2, 1.8), 38)})
