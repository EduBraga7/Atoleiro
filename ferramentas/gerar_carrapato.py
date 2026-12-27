"""Modela o Carrapato (jipe 4x4 fictício) e exporta assets/modelos/carrapato.glb.

Uso: blender -b -P ferramentas/gerar_carrapato.py [-- previa.png [cam]]
Medidas iguais às de config/veiculos/carrapato.cfg.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pecas_caminhao import *  # noqa: E402,F403

EIXO, RAIO, MEIA = 1.05, 0.37, 0.66
TRASEIRA = -1.60


def banheira():
    """O corpo é uma banheira de chapa com frisos, aberta em cima."""
    obs = []
    lado = [(TRASEIRA, 0.60), (TRASEIRA, 1.06), (-0.42, 1.06), (-0.35, 1.03), (-0.31, 0.95), (-0.26, 0.86), (-0.18, 0.81), (0.26, 0.79),
            (0.34, 0.82), (0.39, 0.92), (0.42, 1.06), (0.47, 1.155), (0.62, 1.155), (0.62, 0.60)]
    for s in (-1, 1):
        c = chapa(lado, 0.05, "Pintura", "X", s * (MEIA - 0.025), chanfro=0.010, seg=3)
        cortar(c, cilindro(0.455, 0.4, (s * MEIA, -EIXO, 0.43), None, "X", 48, 0))
        c.data.materials.clear()
        obs.append(finalizar(c, "Pintura", 0.006, 2, 40))
        for z in (0.955, 0.90):  # frisos estampados
            obs.append(tubo([(s * (MEIA + 0.001), -0.45, z), (s * (MEIA + 0.001), TRASEIRA + 0.06, z)], 0.011, "Pintura", suave=False))
        obs.append(arco(s, -EIXO, 0.52, 0.80, 0.452, 0.43, "Pintura", 0.022, 4, 176))
        obs.append(arco(s, -EIXO, 0.785, 0.835, 0.450, 0.43, "Borracha", 0.022, 4, 176))
        obs.append(tubo([(s * (MEIA - 0.02), y, z + 0.012) for y, z in lado[1:12]], 0.016, "Pintura", res=12))
        # Tampa de lona baixa da porta e o pega-mão
        obs.append(tubo([(s * (MEIA + 0.005), 0.50, 1.10), (s * (MEIA + 0.05), 0.51, 1.16), (s * (MEIA + 0.05), 0.51, 1.32), (s * (MEIA - 0.02), 0.50, 1.38)], 0.010, "Aco"))
        # Estribo
        obs.append(caixa((0.16, 0.56, 0.022), (s * 0.71, 0.05, 0.47), "Aco", 0.007))
        for y in (-0.14, 0.24):
            obs.append(tubo([(s * 0.71, y, 0.46), (s * 0.60, y, 0.50), (s * 0.56, y, 0.62)], 0.014, "Aco"))
        for i in range(5):
            obs.append(caixa((0.13, 0.014, 0.008), (s * 0.71, -0.15 + i * 0.10, 0.483), "Aco", 0.003))
    # Assoalho, parede de fogo e traseira
    obs.append(caixa((MEIA * 2 - 0.06, 1.05, 0.035), (0, 0.10, 0.645), "Pintura", 0.006))
    obs.append(caixa((MEIA * 2 - 0.06, 1.16, 0.035), (0, -1.01, 0.722), "Aco", 0.006))
    for i in range(7):
        obs.append(caixa((0.030, 1.10, 0.012), ((i - 3) * 0.15, -1.02, 0.742), "Aco", 0.005))
    obs.append(caixa((MEIA * 2 - 0.06, 0.04, 0.50), (0, 0.60, 0.88), "Pintura", 0.008))
    obs.append(caixa((MEIA * 2 - 0.02, 0.045, 0.46), (0, TRASEIRA - 0.005, 0.83), "Pintura", 0.010, 3))
    obs.append(texto("CARRAPATO", 0.085, (-0.20, TRASEIRA - 0.029, 0.97), "Creme", (math.pi / 2, 0, 0), 0.003))
    # Capô: painel de vento alto que desce para a frente
    secs = []
    for y, b, t in ((0.56, 0.655, 1.175), (0.70, 0.64, 1.168), (0.80, 0.52, 1.150), (1.10, 0.475, 1.120), (1.45, 0.435, 1.075), (1.56, 0.425, 1.050), (1.60, 0.41, 1.015)):
        meio = [(b, 0.70), (b, t - 0.10), (b * 0.985, t - 0.045), (b * 0.93, t - 0.014), (b * 0.6, t), (b * 0.2, t + 0.006)]
        secs.append([(x, y, z) for x, z in meio] + [(-x, y, z) for x, z in reversed(meio)])
    obs.append(loft(secs, "Pintura", nome="capo", angulo=35))
    # Estampo do capô
    est = [[(x, y, 1.172 - (y - 0.70) * 0.128 + d) for x, d in ((0.17, -0.02), (0.15, 0.022), (-0.15, 0.022), (-0.17, -0.02))] for y in (0.86, 0.92, 1.38, 1.46)]
    obs.append(loft(est, "Pintura", chanfro=0.008, seg=3, angulo=50))
    for s in (-1, 1):
        for i in range(5):
            obs.append(caixa((0.016, 0.020, 0.11), (s * 0.492 - s * i * 0.009, 0.92 + i * 0.075, 0.965), "Pintura", 0.008, 3, rot=(0, 0, s * 0.35)))
        obs.append(caixa((0.022, 0.10, 0.030), (s * 0.455, 1.42, 1.00), "Cromo", 0.008))
        # Para-lama: chapa chata que dobra para baixo na ponta, com o farol espetado em cima
        cam = [(0.60, 0.915), (0.80, 0.925), (1.30, 0.925), (1.47, 0.905), (1.56, 0.845), (1.59, 0.74)]
        cima = [[(s * x, y, z + d) for x, d in ((0.40, 0.0), (0.80, 0.0), (0.825, -0.02), (0.825, -0.045), (0.805, -0.045), (0.79, -0.022), (0.40, -0.022))] for y, z in cam]
        obs.append(loft(cima, "Pintura", nome="paralama", angulo=45))
        obs.append(chapa([(0.60, 0.60), (0.60, 0.91), (1.46, 0.90), (1.555, 0.84), (1.585, 0.74), (1.585, 0.62), (1.50, 0.62), (1.44, 0.72), (1.30, 0.835),
                          (1.05, 0.868), (0.82, 0.835), (0.68, 0.72), (0.63, 0.60)], 0.02, "Pintura", "X", s * 0.47, chanfro=0.004))
        obs += farol(s * 0.62, 1.44, 1.045, 0.092, "Cromo", 0.17)
        obs.append(cilindro(0.030, 0.09, (s * 0.62, 1.37, 0.955), "Aco", "Z", 20))
        obs.append(caixa((0.055, 0.085, 0.040), (s * 0.765, 1.36, 0.945), "Pisca", 0.016, 3))
        # Lanternas de trás e barrigueira
        obs.append(cilindro(0.040, 0.03, (s * 0.60, TRASEIRA - 0.035, 0.98), "Lanterna", "Y", 28, 0.010))
        obs.append(cilindro(0.030, 0.03, (s * 0.60, TRASEIRA - 0.035, 0.885), "Pisca", "Y", 28, 0.010))
        obs.append(caixa((0.21, 0.010, 0.22), (s * 0.68, -1.50, 0.48), "Borracha", 0.004))
    return obs


def cara():
    obs = []
    # Máscara com boca larga de tela, sem as fendas em pé dos jipes de verdade
    m = loft([[(u, y, 0.835 + w) for u, w in ret_redondo(0.86, 0.40, 0.10, 8)] for y in (1.585, 1.630)], "Pintura", nome="mascara")
    boca = ret_redondo(0.64, 0.22, 0.10, 10)
    cortar(m, loft([[(u, y, 0.870 + w) for u, w in boca] for y in (1.5, 1.7)], None, suave=False))
    m.data.materials.clear()
    obs.append(finalizar(m, "Pintura", 0.008, 2, 40))
    obs.append(tubo([(u, 1.632, 0.870 + w) for u, w in boca], 0.013, "Creme", fechado=True))
    obs.append(caixa((0.66, 0.015, 0.24), (0, 1.565, 0.870), "Interior", 0.003))
    obs += grade(-0.32, 0.32, 0.762, 0.978, 1.610, 0.032, 0.006, "Creme")
    obs.append(texto("CARRAPATO", 0.052, (0, 1.634, 0.690), "Creme", (math.pi / 2, 0, math.pi), 0.004))
    # Para-choque em U, guincho exposto e gancho
    obs.append(caixa((1.50, 0.10, 0.12), (0, 1.735, 0.560), "Aco", 0.012, 3))
    for s in (-1, 1):
        obs.append(caixa((0.07, 0.24, 0.09), (s * 0.30, 1.62, 0.560), "Aco", 0.008))
        obs.append(tubo([(s * 0.56, 1.77, 0.53), (s * 0.56, 1.84, 0.53), (s * 0.56, 1.84, 0.60), (s * 0.56, 1.77, 0.60)], 0.013, "Lanterna"))
        obs.append(tubo([(s * 0.36, 1.78, 0.60), (s * 0.36, 1.80, 0.86), (s * 0.31, 1.80, 0.94), (s * 0.05, 1.80, 0.955), (0, 1.80, 0.955)], 0.018, "Aco", res=16))
    obs.append(caixa((0.44, 0.17, 0.022), (0, 1.735, 0.630), "Aco", 0.006))
    obs += guincho(1.735, 0.705, 0.22, 0.052)
    obs.append(caixa((0.22, 0.020, 0.055), (0, 1.795, 0.575), "Cromo", 0.008))
    obs.append(caixa((0.34, 0.010, 0.105), (0.0, 1.790, 0.480), "Placa", 0.004))
    obs.append(texto("CRP-0044", 0.075, (0, 1.796, 0.480), "Aco", (math.pi / 2, 0, math.pi), 0.001))
    # Respiro alto encostado na coluna do vidro
    obs.append(tubo([(0.46, 1.02, 1.02), (0.60, 0.96, 1.06), (0.69, 0.80, 1.14), (0.70, 0.58, 1.30), (0.70, 0.50, 1.68)], 0.024, "Aco", res=16))
    obs.append(cilindro(0.048, 0.09, (0.70, 0.50, 1.72), "Aco", "Z", 28, 0.010))
    return obs


def vidro_e_capota():
    obs = []
    # Quadro do para-brisa, deitado um pouco para trás
    def q(x, z):
        return (x, 0.545 - (z - 1.17) * 0.16, z)
    quadro = [q(u, 1.40 + w) for u, w in ret_redondo(1.22, 0.45, 0.06, 5)]
    obs.append(tubo(quadro, 0.024, "Pintura", fechado=True, res=14))
    obs.append(tubo([q(0, 1.18), q(0, 1.62)], 0.013, "Pintura", suave=False))
    for s in (-1, 1):
        pts = [q(s * 0.300 + u, 1.40 + w) for u, w in ret_redondo(0.55, 0.38, 0.045, 5)]
        obs.append(tubo(pts, 0.009, "Borracha", fechado=True))
        obs.append(malha("vidro", pts, [tuple(range(len(pts)))], "Vidro", suave=False))
        obs.append(tubo([(s * 0.42, 0.575, 1.635), (s * 0.34, 0.545, 1.52), (s * 0.24, 0.555, 1.36)], 0.005, "Aco", suave=False))
        # Espelho e dobradiça do quadro
        obs.append(tubo([(s * 0.63, 0.53, 1.28), (s * 0.75, 0.56, 1.34), (s * 0.77, 0.56, 1.42)], 0.008, "Aco"))
        obs.append(caixa((0.13, 0.03, 0.17), (s * 0.775, 0.565, 1.47), "Aco", 0.014, 3))
        obs.append(caixa((0.11, 0.006, 0.145), (s * 0.775, 0.547, 1.47), "Espelho", 0.002))
        obs.append(cilindro(0.020, 0.09, (s * 0.56, 0.575, 1.175), "Cromo", "X", 20))
    # Santantônio
    y = -0.44
    obs.append(tubo([(-0.60, y, 0.75), (-0.60, y, 1.56), (-0.56, y, 1.68), (-0.45, y, 1.735), (0.45, y, 1.735), (0.56, y, 1.68), (0.60, y, 1.56), (0.60, y, 0.75)], 0.026, "Aco", res=16))
    for s in (-1, 1):
        obs.append(tubo([(s * 0.585, y, 1.62), (s * 0.60, y - 0.60, 1.22), (s * 0.60, y - 0.72, 1.06)], 0.022, "Aco", res=16))
        obs.append(tubo([(s * 0.52, 0.47, 1.635), (s * 0.545, 0.0, 1.70), (s * 0.55, y, 1.705)], 0.016, "Aco", res=12))
    # Capota de lona só sobre os bancos: barriga entre os arcos e saia curta costurada
    secs = []
    for i in range(13):
        t = i / 12
        yy = 0.555 - t * 1.10
        barriga = 0.020 * math.sin(t * math.pi) + 0.004 * math.sin(t * 28)
        z = 1.672 + 0.090 * min(1, t * 1.7) - barriga
        meio = [(0.675, z - 0.135), (0.668, z - 0.06), (0.635, z - 0.012), (0.54, z + 0.012), (0.30, z + 0.026), (0.0, z + 0.032)]
        fora = [(x, yy, zz) for x, zz in meio] + [(-x, yy, zz) for x, zz in reversed(meio[:-1])]
        dentro = [(x * 0.982, yy, zz - 0.012) for x, _, zz in reversed(fora)]
        secs.append(fora + dentro)
    obs.append(loft(secs, "Lona", nome="capota", angulo=60))
    for s in (-1, 1):
        for i in range(5):
            obs.append(cilindro(0.012, 0.012, (s * 0.678, 0.44 - i * 0.22, 1.575), "Cromo", "X", 14, 0.003))
    # Rolo da lona de trás, preso com correia
    obs.append(cilindro(0.055, 1.16, (0, -0.575, 1.665), "Lona", "X", 20, 0.012))
    for x in (-0.40, 0.0, 0.40):
        obs.append(cilindro(0.060, 0.028, (x, -0.575, 1.665), "Banco", "X", 20, 0.004))
    # Farol de busca no santantônio
    obs += farol(0.36, 0.60, 1.80, 0.070, "Cromo", 0.10)
    obs.append(caixa((0.03, 0.05, 0.06), (0.36, 0.54, 1.735), "Aco", 0.008))
    return obs


def resto():
    obs = []
    for s in (-1, 1):
        obs.append(caixa((0.05, 3.32, 0.09), (s * 0.31, 0.02, 0.56), "Aco", 0.008))
        for y in (EIXO, -EIXO):
            obs += feixe(s * 0.43, y, 0.440, 0.38, 4, 0.024, 0.009, 0.065, 0.10)
            obs.append(cilindro(0.024, 0.24, (s * 0.41, y - 0.14, 0.55), "Lanterna", "Z", 20))
    for y in (1.5, 0.55, -0.45, -1.5):
        obs.append(caixa((0.62, 0.06, 0.07), (0, y, 0.56), "Aco", 0.008))
    obs.append(caixa((0.36, 0.60, 0.30), (0, 1.12, 0.62), "Aco", 0.05, 3))
    obs.append(caixa((0.24, 0.66, 0.20), (0, 0.40, 0.55), "Aco", 0.05, 3))
    for y0, y1 in ((0.10, -0.93), (0.25, 0.92)):
        obs.append(tubo([(0.02, y0, 0.49), (0, y1, 0.40)], 0.024, "Aco", suave=False, res=14))
    obs.append(caixa((0.46, 0.44, 0.15), (0.05, -0.62, 0.56), "Aco", 0.04, 3))
    obs.append(tubo([(-0.22, 0.6, 0.48), (-0.40, 0.0, 0.46), (-0.44, -0.6, 0.55), (-0.46, -1.3, 0.56), (-0.48, -1.68, 0.50)], 0.021, "Aco", res=14))
    # Estepe e galão pendurados atrás
    e = juntar("estepe", pneu(0, 0.29) + aro(0, 1, 0.29, 0.06))
    e.data.transform(Matrix.Translation((0.27, TRASEIRA - 0.17, 0.98)) @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Scale(RAIO / 0.52, 4))
    obs.append(e)
    obs.append(caixa((0.10, 0.12, 0.10), (0.27, TRASEIRA - 0.06, 0.98), "Aco", 0.012))
    obs.append(cilindro(0.045, 0.05, (0.27, TRASEIRA - 0.27, 0.98), "Cromo", "Y", 6, 0.006))
    obs.append(caixa((0.34, 0.15, 0.46), (-0.32, TRASEIRA - 0.115, 0.86), "Lona", 0.030, 3))
    for a in (-1, 1):
        obs.append(tubo([(-0.32 - 0.12, TRASEIRA - 0.193, 0.86 - a * 0.14), (-0.32 + 0.12, TRASEIRA - 0.193, 0.86 + a * 0.14)], 0.008, "Lona", suave=False))
    obs.append(tubo([(-0.42, TRASEIRA - 0.115, 1.08), (-0.42, TRASEIRA - 0.115, 1.13), (-0.26, TRASEIRA - 0.115, 1.13), (-0.26, TRASEIRA - 0.115, 1.08)], 0.011, "Lona"))
    obs.append(caixa((0.40, 0.19, 0.03), (-0.32, TRASEIRA - 0.115, 0.625), "Aco", 0.006))
    obs.append(caixa((1.30, 0.07, 0.11), (0, TRASEIRA - 0.02, 0.540), "Aco", 0.010))
    obs.append(caixa((0.08, 0.10, 0.045), (0, TRASEIRA - 0.09, 0.52), "Aco", 0.010))
    # Pá presa no lado: cabo de madeira e lâmina, que todo jipe de trilha leva
    x = -(MEIA + 0.028)
    obs.append(tubo([(x, -0.36, 1.005), (x, 0.0, 0.70), (x, 0.02, 0.69)], 0.001, "Aco", suave=False))
    obs.append(tubo([(x, -1.50, 1.015), (x, -0.62, 1.015)], 0.015, "Madeira", suave=False, res=12))
    obs.append(chapa([(-0.64, 0.985), (-0.60, 0.940), (-0.42, 0.945), (-0.385, 1.015), (-0.42, 1.085), (-0.60, 1.090), (-0.64, 1.045)], 0.010, "Aco", "X", x, chanfro=0.003))
    # Número pintado na porta
    h = math.pi / 2
    for s in (-1, 1):
        obs.append(texto("44", 0.15, (s * (MEIA + 0.001), 0.52, 0.93), "Creme", (h, 0, s * h), 0.002))
    return obs


corpo = juntar("Corpo", banheira() + cara() + vidro_e_capota() + resto())
pecas = [corpo, interior(-0.42, 0.83, 0.72, 0.42, 1.115), volante((-0.302, 0.255, 1.095), 55, 0.80),
         *rodas(RAIO, 0.21, 0.21, 0, 0.06), eixo_rigido("EixoDianteiro", 0.15, 0.66), eixo_rigido("EixoTraseiro", 0.0, 0.66)]
exportar("carrapato.glb", pecas, [(EIXO, 0.64), (-EIXO, 0.64)], RAIO, {
    "frente": ((3.0, 4.4, 1.7), (0, 0.10, 0.85), 38), "tras": ((-3.0, -4.4, 2.0), (0, -0.2, 0.85), 38),
    "lado": ((6.4, 0, 1.3), (0, 0, 0.9), 42), "cabine": ((-0.30, -0.06, 1.42), (-0.22, 3, 1.15), 20),
    "nariz": ((1.0, 3.4, 1.3), (0, 1.3, 0.85), 40)})
