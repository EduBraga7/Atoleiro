"""Modela o Jatobá (trator florestal 4x4 fictício) e exporta assets/modelos/jatoba.glb.

Uso: blender -b -P ferramentas/gerar_jatoba.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/jatoba.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

EIXO, RAIO, MEIA = 1.35, 0.70, 0.90
PISO = 1.18


def frente():
    obs = []
    # Capô comprido e estreito, com o nariz cortado reto
    est = [(0.42, 0.44, 1.80), (0.90, 0.435, 1.785), (1.70, 0.42, 1.735), (2.02, 0.405, 1.700), (2.10, 0.39, 1.660)]
    secs = []
    for y, b, t in est:
        meio = [(b, 1.02), (b + 0.012, 1.30), (b, t - 0.13), (b * 0.96, t - 0.05), (b * 0.86, t - 0.012), (b * 0.4, t + 0.004)]
        secs.append([(x, y, z) for x, z in meio] + [(-x, y, z) for x, z in reversed(meio)])
    obs.append(loft(secs, "Pintura", nome="capo", angulo=38))
    for s in (-1, 1):
        # Lateral do motor: chapa furada com fresta de ar
        obs.append(caixa((0.02, 0.98, 0.40), (s * 0.440, 1.24, 1.36), "Aco", 0.010))
        for i in range(11):
            obs.append(caixa((0.024, 0.030, 0.32), (s * 0.452, 0.84 + i * 0.080, 1.36), "Pintura", 0.008, 2, rot=(0, 0, s * 0.45)))
        obs.append(caixa((0.02, 0.10, 0.03), (s * 0.456, 0.70, 1.60), "Cromo", 0.008))
        obs.append(texto("JATOBÁ", 0.115, (s * (0.434), 1.24, 1.635), "Creme", (math.pi / 2 - 0.10, 0, s * math.pi / 2 + s * 0.02), 0.004))
    # Grade do radiador recuada atrás de barras grossas: galho não chega nela
    obs.append(caixa((0.74, 0.03, 0.58), (0, 2.085, 1.31), "Interior", 0.010))
    obs += grade(-0.35, 0.35, 1.04, 1.58, 2.106, 0.045, 0.006, "Aco")
    for x in (-0.36, -0.18, 0, 0.18, 0.36):
        obs.append(caixa((0.035, 0.060, 0.66), (x, 2.155, 1.32), "Creme", 0.010, 3))
    for z in (1.01, 1.64):
        obs.append(caixa((0.82, 0.070, 0.050), (0, 2.155, z), "Creme", 0.012, 3))
    # Motor à vista por baixo
    obs.append(caixa((0.50, 1.35, 0.40), (0, 1.30, 0.96), "Aco", 0.05, 3))
    for i in range(4):
        obs.append(cilindro(0.060, 0.12, (0.30, 0.86 + i * 0.24, 1.10), "Aco", "X", 24, 0.012))
    obs.append(cilindro(0.075, 0.24, (-0.33, 1.50, 1.02), "Creme", "Z", 28, 0.018))
    # Descarga em pé e filtro de ar
    obs.append(cilindro(0.060, 0.55, (0.27, 1.42, 2.03), "Aco", "Z", 28, 0.014))
    obs.append(tubo([(0.27, 1.42, 1.72), (0.27, 1.42, 2.52)], 0.034, "Aco", suave=False, res=16))
    obs.append(caixa((0.085, 0.10, 0.010), (0.27, 1.455, 2.545), "Aco", 0.004, rot=(0.55, 0, 0)))
    obs.append(tubo([(-0.26, 1.02, 1.74), (-0.26, 1.02, 2.10)], 0.045, "Aco", suave=False, res=16))
    obs.append(cilindro(0.115, 0.22, (-0.26, 1.02, 2.18), "Creme", "Z", 32, 0.022))
    obs.append(cilindro(0.075, 0.05, (-0.26, 1.02, 2.31), "Aco", "Z", 28, 0.014))
    return obs


def lamina():
    """Lâmina da frente: limpa o caminho e, fincada, segura o trator enquanto o guincho puxa."""
    obs, secs = [], []
    for x in (-1.15, -1.12, -0.6, 0, 0.6, 1.12, 1.15):
        c = []
        for i in range(9):
            a = -0.65 + 1.45 * i / 8
            c.append((2.86 - 0.62 * math.cos(a), 0.86 + 0.62 * math.sin(a)))
        frente_ = [(x, y, z) for y, z in c]
        atras = [(x, y - 0.030, z) for y, z in reversed(c)]
        secs.append(frente_ + atras)
    obs.append(loft(secs, "Pintura", nome="lamina", angulo=45))
    obs.append(caixa((2.34, 0.030, 0.14), (0, 2.405, 0.475), "Cromo", 0.006, rot=(-0.60, 0, 0)))
    for i in range(9):
        obs.append(cilindro(0.016, 0.02, (-1.04 + i * 0.26, 2.415, 0.505), "Aco", "Y", 6, 0.004))
    for s in (-1, 1):
        obs.append(chapa([(2.24, 0.52), (2.42, 0.46), (2.50, 0.62), (2.34, 1.28), (2.20, 1.10)], 0.028, "Pintura", "X", s * 1.155, chanfro=0.006))
        obs.append(chapa([(1.10, 0.80), (1.10, 0.97), (2.25, 0.84), (2.25, 0.62)], 0.06, "Aco", "X", s * 0.42, chanfro=0.010))
        obs.append(cilindro(0.055, 0.12, (s * 0.42, 1.12, 0.885), "Cromo", "X", 24))
        obs.append(tubo([(s * 0.42, 1.95, 1.18), (s * 0.42, 2.20, 0.86)], 0.022, "Cromo", suave=False, res=16))
        obs.append(tubo([(s * 0.42, 1.62, 1.60 - 0.02), (s * 0.42, 2.00, 1.12)], 0.042, "Aco", suave=False, res=20))
        obs.append(chapa([(1.55, 1.50), (1.55, 1.66), (1.70, 1.66), (1.70, 1.50)], 0.05, "Aco", "X", s * 0.44, chanfro=0.010))
    obs.append(caixa((0.90, 0.09, 0.30), (0, 2.20, 0.76), "Aco", 0.012))
    # Olhal do cabo no meio da lâmina
    obs.append(tubo([(-0.07, 2.30, 0.98), (-0.07, 2.42, 0.98), (0.07, 2.42, 0.98), (0.07, 2.30, 0.98)], 0.022, "Lanterna"))
    return obs


def cabine():
    obs = []
    # Plataforma, degraus e para-lamas de chapa sobre as rodas de trás
    obs.append(caixa((1.10, 1.30, 0.06), (0, -0.12, PISO - 0.03), "Aco", 0.010))
    for s in (-1, 1):
        for i, z in enumerate((0.62, 0.88)):
            obs.append(caixa((0.24, 0.30, 0.03), (s * (0.74 - i * 0.04), 0.0, z), "Aco", 0.008))
            for k in range(4):
                obs.append(caixa((0.20, 0.012, 0.012), (s * (0.74 - i * 0.04), -0.10 + k * 0.065, z + 0.020), "Aco", 0.003))
        for y in (-0.14, 0.14):
            obs.append(tubo([(s * 0.76, y, 0.60), (s * 0.68, y, 0.90), (s * 0.52, y, PISO - 0.04)], 0.016, "Aco", suave=False))
        obs.append(arco(s, -EIXO, 0.56, 1.17, 0.80, 0.72, "Pintura", 0.022, 40, 140))
        obs.append(arco(s, EIXO, 0.60, 1.14, 0.80, 0.72, "Pintura", 0.022, 62, 128))
        obs.append(tubo([(s * 0.42, EIXO, 1.18), (s * 0.70, EIXO, 1.50)], 0.026, "Aco", suave=False))
    # Estrutura contra capotamento: tubo grosso, teto e tela nas costas
    x, yf, yt, zt = 0.60, 0.40, -0.74, 2.70
    for s in (-1, 1):
        obs.append(tubo([(s * x, yf, PISO), (s * x, yf, 2.45), (s * x, yf - 0.05, 2.62), (s * x, yf - 0.20, zt), (s * x, yt + 0.20, zt), (s * x, yt + 0.05, 2.62),
                         (s * x, yt, 2.45), (s * x, yt, PISO)], 0.045, "Aco", res=20))
        obs.append(tubo([(s * x, yf, 1.62), (s * x, yt, 1.62)], 0.022, "Aco", suave=False, res=14))
        obs.append(tubo([(s * (x + 0.04), yf + 0.03, 1.50), (s * (x + 0.12), yf + 0.05, 1.56), (s * (x + 0.12), yf + 0.05, 2.14), (s * (x + 0.04), yf + 0.03, 2.20)], 0.013, "Cromo"))
        # Galho escorrega neste cano, do nariz ao teto
        obs.append(tubo([(s * 0.42, 2.08, 1.66), (s * 0.52, 1.20, 2.10), (s * x, yf + 0.02, 2.56)], 0.022, "Aco", res=14))
        for y in (yf + 0.05, yt - 0.05):  # faróis de serviço
            f = farol(s * 0.44, 0, 2.60, 0.075, "Aco", 0.09)
            for o in f:
                o.location.y = y
                if y < 0:
                    o.rotation_euler.z += math.pi
            obs += f
    for y in (yf, yt):
        obs.append(tubo([(-x, y, 2.55), (x, y, 2.55)], 0.028, "Aco", suave=False, res=16))
    teto = [[(u, w - 0.17, z) for u, w in ret_redondo(l, c, 0.14, 7)] for z, l, c in ((2.735, 1.36, 1.42), (2.755, 1.44, 1.50), (2.785, 1.44, 1.50), (2.825, 1.30, 1.36), (2.838, 1.0, 1.06))]
    obs.append(loft(teto, "Creme", nome="teto", angulo=40))
    obs += grade(-0.58, 0.58, 1.64, 2.54, yt, 0.075, 0.007, "Aco")
    # Vidro só na frente, com limpador
    pts = [(u, yf + 0.02, 2.09 + w) for u, w in ret_redondo(1.08, 0.80, 0.07, 5)]
    obs.append(tubo(pts, 0.014, "Borracha", fechado=True))
    obs.append(malha("vidro", pts, [tuple(range(len(pts)))], "Vidro", suave=False))
    obs.append(tubo([(0, yf + 0.035, 2.46), (-0.18, yf + 0.045, 2.10)], 0.008, "Aco", suave=False))
    # Giroflex apagado
    obs.append(cilindro(0.055, 0.10, (0, -0.60, 2.88), "Pisca", "Z", 28, 0.020))
    # Tanque de um lado, caixa de ferramentas do outro
    obs.append(caixa((0.26, 0.62, 0.42), (-0.50, 0.32, 0.93), "Aco", 0.05, 4))
    obs.append(cilindro(0.045, 0.04, (-0.52, 0.40, 1.16), "Cromo", "Z", 24))
    obs.append(caixa((0.24, 0.50, 0.34), (0.50, 0.40, 0.95), "Pintura", 0.02))
    return obs


def traseira():
    obs = []
    # Chassi, transmissão e contrapeso
    for s in (-1, 1):
        obs.append(caixa((0.10, 4.15, 0.24), (s * 0.30, -0.10, 0.88), "Aco", 0.012))
    obs.append(caixa((0.56, 1.10, 0.44), (0, -0.05, 0.92), "Aco", 0.06, 3))
    obs.append(caixa((0.66, 0.90, 0.46), (0, -1.30, 1.02), "Aco", 0.05, 3))
    for y0, y1 in ((0.45, EIXO - 0.25), (-0.55, -EIXO + 0.25)):
        obs.append(tubo([(0, y0, 0.80), (0, y1, 0.73)], 0.050, "Aco", suave=False, res=16))
    for s in (-1, 1):
        for y in (EIXO, -EIXO):
            obs.append(caixa((0.16, 0.22, 0.14), (s * 0.36, y, 0.80), "Aco", 0.016))
    # Guincho grande atrás do operador e o arco por onde o cabo sai
    obs += guincho(-1.18, 1.52, 0.52, 0.17)
    for s in (-1, 1):
        obs.append(chapa([(-0.80, 1.20), (-0.80, 1.42), (-1.02, 1.76), (-1.34, 1.76), (-1.56, 1.42), (-1.56, 1.20)], 0.04, "Pintura", "X", s * 0.40, chanfro=0.010))
        obs.append(tubo([(s * 0.46, -1.55, 1.10), (s * 0.40, -2.02, 1.55), (s * 0.27, -2.18, 1.98), (s * 0.18, -2.20, 2.04)], 0.055, "Pintura", res=20))
        obs.append(tubo([(s * 0.40, -1.36, 1.72), (s * 0.27, -2.12, 1.96)], 0.032, "Aco", suave=False, res=16))
    obs.append(cilindro(0.045, 0.46, (0, -2.19, 1.98), "Cromo", "X", 24))
    obs.append(cilindro(0.045, 0.46, (0, -2.19, 1.84), "Cromo", "X", 24))
    for x in (-0.20, 0.20):
        obs.append(cilindro(0.036, 0.20, (x, -2.24, 1.91), "Cromo", "Z", 20))
    # Escudo de trás, onde a tora encosta
    obs.append(loft([[(x, y, z) for y, z in ((-2.18, 0.62), (-2.26, 0.62), (-2.24, 1.10), (-2.14, 1.42), (-2.08, 1.42), (-2.17, 1.08))] for x in (-0.92, 0.92)], "Pintura", nome="escudo", chanfro=0.010, seg=3, angulo=40))
    for x in (-0.62, 0, 0.62):
        obs.append(caixa((0.05, 0.05, 0.62), (x, -2.262, 0.92), "Aco", 0.010, rot=(0.04, 0, 0)))
    obs.append(caixa((0.60, 0.34, 0.14), (0, -2.05, 0.90), "Aco", 0.012))
    for s in (-1, 1):
        obs.append(cilindro(0.050, 0.035, (s * 0.80, -2.262, 1.02), "Lanterna", "Y", 28, 0.010))
        obs.append(cilindro(0.040, 0.035, (s * 0.80, -2.262, 0.90), "Pisca", "Y", 28, 0.010))
    obs.append(caixa((0.34, 0.012, 0.11), (0.31, -2.262, 0.74), "Placa", 0.004))
    obs.append(texto("JTB-0090", 0.075, (0.31, -2.270, 0.74), "Aco", (math.pi / 2, 0, 0), 0.001))
    obs.append(texto("JATOBÁ 90", 0.13, (0, -2.215, 1.285), "Creme", (math.pi / 2 - 0.28, 0, 0), 0.004))
    # Corrente enrolada no arco
    for i in range(16):
        a = i * 0.62
        o = torno([(-0.007, 0.030), (0.0, 0.037), (0.007, 0.030), (0.0, 0.023)], "Cromo", 14)
        o.location, o.rotation_euler = (0.47 + 0.02 * math.cos(a), -1.78 - i * 0.012, 1.42 - i * 0.030), (a, 0, i * 1.57)
        obs.append(o)
    return obs


def posto():
    """Banco, painel e alavancas do operador, sentado no meio."""
    obs = [caixa((0.98, 1.14, 0.020), (0, -0.12, PISO + 0.008), "Borracha", 0.004)]
    obs.append(loft([[(x, y, z) for y, z in ((0.36, PISO), (0.36, 1.78), (0.24, 1.80), (0.16, 1.74), (0.20, 1.50), (0.26, PISO))] for x in (-0.36, 0.36)], "Pintura", chanfro=0.016, seg=3))
    obs.append(loft([[(u, yy, 1.655 + w + (yy - 0.17) * 0.0) for u, w in ret_redondo(0.44, 0.19, 0.07, 6)] for yy in (0.21, 0.155)], "Interior", chanfro=0.008))
    for x in (-0.10, 0.10):
        obs.append(cilindro(0.075, 0.012, (x, 0.150, 1.655), "Mostrador", "Y", 32, 0.002))
        t = torno([(-0.012, 0.071), (-0.012, 0.083), (0.008, 0.083)], "Cromo", 32)
        t.rotation_euler, t.location = (0, 0, math.pi / 2), (x, 0.146, 1.655)
        obs.append(t)
    obs.append(tubo([(0, 0.20, 1.45), (0, 0.045, 1.60)], 0.026, "Interior", suave=False))
    # Banco de concha com mola
    obs.append(caixa((0.50, 0.46, 0.11), (0, -0.42, 1.55), "Banco", 0.045, 4))
    obs.append(caixa((0.50, 0.11, 0.50), (0, -0.655, 1.83), "Banco", 0.045, 4, rot=(0.14, 0, 0)))
    for s in (-1, 1):
        obs.append(caixa((0.07, 0.32, 0.06), (s * 0.29, -0.46, 1.74), "Borracha", 0.024, 4))
        obs.append(tubo([(s * 0.29, -0.58, 1.72), (s * 0.27, -0.62, 1.52)], 0.012, "Aco", suave=False))
    obs.append(cilindro(0.12, 0.28, (0, -0.42, 1.34), "Aco", "Z", 28, 0.02))
    for x, y, h in ((0.40, 0.02, 0.50), (0.46, -0.10, 0.44), (0.46, -0.20, 0.44), (-0.42, 0.04, 0.46)):
        obs.append(tubo([(x, y, PISO), (x, y - 0.01, PISO + h * 0.6), (x - 0.01, y - 0.07, PISO + h)], 0.009, "Cromo"))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.026, segments=16, ring_count=10, location=(x - 0.01, y - 0.07, PISO + h + 0.01))
        obs.append(finalizar(bpy.context.object, "Borracha"))
    for x in (-0.22, 0.12, 0.22):
        obs.append(caixa((0.075, 0.02, 0.10), (x, 0.20, 1.31), "Borracha", 0.006, rot=(0.5, 0, 0)))
    return juntar("Interior", obs)


corpo = juntar("Corpo", frente() + lamina() + cabine() + traseira())
pecas = [corpo, posto(), volante((0, 0.03, 1.615), 48, 0.86),
         *rodas(RAIO, 0.48, 0.48, 0, 0.10), eixo_rigido("EixoDianteiro", 0.0, 1.02), eixo_rigido("EixoTraseiro", 0.0, 1.02)]
exportar("jatoba.glb", pecas, [(EIXO, MEIA), (-EIXO, MEIA)], RAIO, {
    "frente": ((4.8, 6.6, 2.6), (0, 0.15, 1.25), 38), "tras": ((-4.6, -6.6, 3.0), (0, -0.2, 1.25), 38),
    "lado": ((9.0, 0, 1.9), (0, 0, 1.35), 40), "cabine": ((0, -0.46, 2.24), (0, 3, 1.75), 20),
    "nariz": ((1.8, 5.2, 1.6), (0, 1.8, 1.1), 40)})
