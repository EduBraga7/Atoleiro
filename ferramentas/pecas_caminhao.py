"""Peças que os caminhões do jogo dividem: cabine, interior, carroceria de madeira, rodas, eixos e exportação.

Eixos no Blender: +Y frente, +X direita, +Z cima. Os nomes de peça e de material são contrato com
scripts/caminhao/visual_caminhao.gd; as medidas têm que bater com config/veiculos/<id>.cfg."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

from malhas import *  # noqa: F403

RAIZ = Path(__file__).resolve().parent.parent


# ------------------------------------------------------------------ cabine
class Cabine:
    """Casca oca feita de seções empilhadas: (altura, meia largura, frente, trás, raio do canto)."""

    def __init__(self, perfil, dentro, teto):
        """`dentro` = seções do vão interno; acima de `teto` a pintura vira creme, em dois tons."""
        self.perfil, self.teto, self.obs = perfil, teto, []
        self.casca = loft([self.secao(p) for p in perfil], None, nome="casca", angulo=28)
        for m in ("Pintura", "Creme", "Interior"):
            self.casca.data.materials.append(MAT[m])
        miolo = loft([self.secao(p, 0.045) for p in dentro], None, nome="miolo")
        miolo.data.materials.append(MAT["Interior"])
        cortar(self.casca, miolo)
        self.obs.append(self.casca)

    def lado_x(self, z):
        return interp([(p[0], p[1]) for p in self.perfil], z)

    def frente_y(self, z):
        return interp([(p[0], p[2]) for p in self.perfil], z)

    def tras_y(self, z):
        return interp([(p[0], p[3]) for p in self.perfil], z)

    @staticmethod
    def secao(p, folga=0.0):
        z, mx, yf, yt, r = p
        l, a = 2 * (mx - folga), (yf - yt) - 2 * folga
        return [(x, y + (yf + yt) / 2, z) for x, y in ret_redondo(l, a, max(r - folga, 0.03), 7)]

    def janela(self, pts, d):
        """Recorte na casca, borracha em volta e vidro no plano dos pontos."""
        d = Vector(d)
        cortar(self.casca, loft([[Vector(p) - d for p in pts], [Vector(p) + d for p in pts]], None, suave=False))
        self.obs.append(tubo(pts, 0.016, "Borracha", fechado=True, nome="borracha"))
        self.obs.append(malha("vidro", pts, [tuple(range(len(pts)))], "Vidro", suave=False))

    def parabrisa(self, zb, zt, larg, folhas=2, vao=0.05, aperta=0.09):
        for s in ((-1, 1) if folhas == 2 else (0,)):
            cx = (larg + vao) / 2
            pts = []
            for u, w in ret_redondo(larg, zt - zb, 0.09, 5):
                z = (zb + zt) / 2 + w
                aperto = 1 - aperta * (z - zb) / (zt - zb)
                pts.append((s * cx + u * aperto - s * 0.012 * (z - zb), self.frente_y(z) - 0.012, z))
            self.janela(pts, (0, 0.12, 0))

    def lateral(self, s, zb, zt, y, larg, folga_frente=0.17):
        pts = []
        for u, w in ret_redondo(larg, zt - zb, 0.09, 5):
            z = (zb + zt) / 2 + w
            pts.append((s * (self.lado_x(z) - 0.010), min(y + u, self.frente_y(z) - folga_frente), z))
        self.janela(pts, (0.12, 0, 0))

    def vigia(self, z0, larg, alt):
        self.janela([(u, self.tras_y(z0 + w) + 0.012, z0 + w) for u, w in ret_redondo(larg, alt, 0.08, 5)], (0, 0.12, 0))

    def fresta(self, s, y, z0, larg, alt, r=0.10, folga_frente=0.10):
        """Contorno da porta: tubo escuro quase todo embutido, que lê como fresta e dispensa booleano."""
        porta = []
        for u, w in ret_redondo(larg, alt, r, 6):
            z = z0 + w
            porta.append((s * (self.lado_x(z) - 0.0035), min(y + u, self.frente_y(z) - folga_frente), z))
        self.obs.append(tubo(porta, 0.0055, "Borracha", fechado=True))

    def pintar_teto(self):
        for f in self.casca.data.polygons:
            if f.material_index == 0 and f.center.z > self.teto and f.normal.z > -0.2:
                f.material_index = 1


def interior(mx=-0.42, meia=0.95, k=1.0, face_y=0.902, face_z=1.80, piso=True):
    """Painel, banco e pedais. `mx` = x do motorista; `meia` = meia largura do painel, antes da escala `k`.
    (face_y, face_z) = centro da face dos relógios, que a ficha do veículo repete em `relogios`."""
    obs = [caixa((meia * 2 + 0.02, 1.30, 0.05), (0, 0.62, 1.13), "Interior", 0.01)] if piso else []
    # Painel: chapa curva com capelinha
    sec = [(1.235, 1.93), (1.02, 1.90), (0.965, 1.86), (0.955, 1.72), (1.0, 1.58), (1.235, 1.56)]
    obs.append(loft([[(x, y, z) for y, z in sec] for x in (-meia, meia)], "Pintura", chanfro=0.02, seg=3))
    obs.append(loft([[(mx + u, yy, 1.80 + w) for u, w in ret_redondo(0.52, 0.24, 0.1, 6)]
                     for yy in (1.0, 0.92)], "Interior", chanfro=0.008))
    for x, r in ((mx - 0.11, 0.088), (mx + 0.11, 0.088)):
        obs.append(cilindro(r, 0.012, (x, 0.916, 1.80), "Mostrador", "Y", 32, 0.002))
        t = torno([(-0.012, r - 0.004), (-0.012, r + 0.008), (0.008, r + 0.008)], "Cromo", 32)
        t.rotation_euler, t.location = (0, 0, math.pi / 2), (x, 0.912, 1.80)
        obs.append(t)
    obs.append(caixa((0.42, 0.02, 0.15), (-mx + 0.03, 0.953, 1.72), "Interior", 0.01))
    obs.append(caixa((0.10, 0.02, 0.02), (-mx + 0.03, 0.942, 1.76), "Cromo", 0.006))
    obs.append(caixa((0.20, 0.02, 0.07), (0.0, 0.95, 1.78), "Aco", 0.008))
    for x in (-0.05, 0.05):
        obs.append(cilindro(0.014, 0.03, (x, 0.935, 1.78), "Cromo", "Y", 16, 0.003))
    # Banco inteiriço com gomos
    gomos = round((meia - 0.04) * 2 / 0.26)
    for i in range(gomos):
        x = (i - (gomos - 1) / 2) * 0.26
        obs.append(caixa((0.262, 0.52, 0.15), (x, 0.30, 1.44), "Banco", 0.05, 4))
        obs.append(caixa((0.262, 0.13, 0.58), (x, 0.045, 1.76), "Banco", 0.05, 4, rot=(0.16, 0, 0)))
    obs.append(caixa((gomos * 0.26 + 0.02, 0.46, 0.22), (0, 0.29, 1.25), "Interior", 0.02))
    # Alavancas e pedais
    for x, y, h in ((0.02, 0.72, 0.52), (0.15, 0.70, 0.34)):
        obs.append(tubo([(x, y, 1.15), (x, y - 0.02, 1.15 + h * 0.6), (x - 0.02, y - 0.09, 1.15 + h)], 0.010, "Cromo"))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.028, segments=16, ring_count=10, location=(x - 0.02, y - 0.09, 1.16 + h))
        obs.append(finalizar(bpy.context.object, "Borracha"))
    for x in (mx - 0.20, mx - 0.02, mx + 0.14):
        obs.append(caixa((0.08, 0.02, 0.10), (x, 1.02, 1.30), "Borracha", 0.006, rot=(0.5, 0, 0)))
    obs.append(caixa((0.24, 0.03, 0.07), (0, 1.02, 2.42), "Aco", 0.012))
    # Coluna de direção
    obs.append(tubo([(mx, 1.02, 1.55), (mx, 0.72, 1.745)], 0.026, "Interior", suave=False))
    ob = juntar("Interior", obs)
    ob.data.transform(Matrix.Translation((0, face_y, face_z)) @ Matrix.Scale(k, 4) @ Matrix.Translation((0, -0.902, -1.80)))
    return ob


def volante(pos, graus=57, k=1.0):
    """Inclinado, com o eixo de giro no Z local."""
    obs = []
    anel = [(math.cos(a) * 0.215, math.sin(a) * 0.215, 0) for a in [i * math.tau / 48 for i in range(48)]]
    obs.append(tubo(anel, 0.0145, "Borracha", fechado=True, res=12))
    for a in (90, 210, 330):
        a = math.radians(a)
        obs.append(tubo([(0, 0, -0.02), (math.cos(a) * 0.21, math.sin(a) * 0.21, 0)], 0.009, "Cromo", suave=False))
    obs.append(cilindro(0.045, 0.04, (0, 0, -0.012), "Creme", "Z", 24, 0.01))
    ob = juntar("Volante", obs)
    ob.data.transform(Matrix.Scale(k, 4))
    ob.location, ob.rotation_euler = pos, (math.radians(graus), 0, 0)
    return ob


# ------------------------------------------------------------------ carroceria
def carroceria(y0, y1, piso, meia):
    """Carroceria de madeira com fueiros, no jeito das oficinas do interior.
    `piso` = altura do assoalho; `meia` = meia largura por fora."""
    obs = []
    sobe, abre = piso - 1.233, meia - 1.235
    vaos = round((y0 - y1 - 0.20) / 0.56)
    comp = y0 - y1
    ym = (y0 + y1) / 2
    for s in (-1, 1):  # vigas longitudinais
        obs.append(caixa((0.12, comp - 0.26, 0.13), (s * 0.40, ym + 0.12, 1.04), "Madeira", 0.010))
    for i in range(vaos + 2):
        obs.append(caixa((2.36 + abre * 2, 0.09, 0.09), (0, y0 - 0.12 - i * (comp - 0.24) / (vaos + 1), 1.15), "Madeira", 0.008))
    for i in range(12):  # assoalho
        x = (i - 5.5) * 0.20 * meia / 1.235
        obs.append(caixa((0.192 * meia / 1.235, comp, 0.036), (x, ym, 1.215), "Madeira", 0.005))
    for s in (-1, 1):
        obs.append(caixa((0.05, comp + 0.02, 0.10), (s * (1.215 + abre), ym, 1.20), "Aco", 0.010))
    alturas = [(1.335, 0.20), (1.555, 0.20), (1.775, 0.20), (1.965, 0.14)]

    def tabua(tam, pos, eixo_y, faixa):
        t = caixa(tam, pos, "Filete", 0.008)
        aplicar(t)
        uv = t.data.uv_layers.new(name="UVMap")
        larg = tam[1] if eixo_y else tam[0]
        for lp in t.data.loops:
            c = t.data.vertices[lp.vertex_index].co
            # u em metros (a textura repete a cada 1,2 m); v escolhe a faixa pintada.
            u = (c.y if eixo_y else c.x) / 1.2 + 0.5
            v = (faixa + min(max(c.z / tam[2] + 0.5, 0.01), 0.99)) / 4
            uv.data[lp.index].uv = (u, v)
        return t
    for k, (z, h) in enumerate(alturas):
        for s in (-1, 1):
            obs.append(tabua((0.032, comp - 0.02, h), (s * (1.185 + abre), ym, z), True, k))
        obs.append(tabua((2.33 + abre * 2, 0.032, h), (0, y1 + 0.018, z), False, k))
        obs.append(tabua((2.33 + abre * 2, 0.032, h), (0, y0 - 0.018, z), False, k))
    for s in (-1, 1):
        for i in range(vaos + 1):  # fueiros
            y = y0 - 0.10 - i * (comp - 0.20) / vaos
            obs.append(caixa((0.035, 0.075, 0.92), (s * (1.222 + abre), y, 1.60), "Creme", 0.008))
            for z in (1.335, 1.555, 1.775, 1.965):
                obs.append(cilindro(0.013, 0.016, (s * (1.245 + abre), y, z), "Aco", "X", 12, 0.004))
        for y in (y0 - 0.02, y1 + 0.02):
            obs.append(caixa((0.06, 0.06, 0.95), (s * (1.19 + abre), y, 1.60), "Aco", 0.008))
    for x in (-0.6, 0, 0.6):
        obs.append(caixa((0.075, 0.035, 0.86), (x, y1 - 0.012, 1.60), "Creme", 0.008))
    # Malhal: grade que protege a cabine
    for x in (-1.10, -0.55, 0, 0.55, 1.10):
        obs.append(caixa((0.06, 0.05, 0.62), (x, y0 + 0.03, 2.32), "Aco", 0.008))
    for z in (2.18, 2.40, 2.62):
        obs.append(caixa((2.30, 0.045, 0.06), (0, y0 + 0.03, z), "Aco", 0.010))
    for o in obs:
        o.location.z += sobe
    return obs


# ------------------------------------------------------------------ rodas e eixos
def pneu(x, larg, lameiro=False):
    """`lameiro`: garra mais alta, mais larga e bem mais espaçada, que sobe pelo ombro."""
    r, m = 0.52, larg / 2
    fundo = 0.022 if lameiro else 0.0
    perfil = [(-m + 0.035, 0.265), (-m + 0.012, 0.285), (-m - 0.004, 0.34), (-m - 0.006, 0.40), (-m + 0.004, 0.445),
              (-m + 0.022, 0.478 - fundo * 0.6), (-m + 0.05, 0.492 - fundo), (0, 0.497 - fundo), (m - 0.05, 0.492 - fundo), (m - 0.022, 0.478 - fundo * 0.6),
              (m - 0.004, 0.445), (m + 0.006, 0.40), (m + 0.004, 0.34), (m - 0.012, 0.285), (m - 0.035, 0.265)]
    obs = [torno(perfil, "Pneu", 64, angulo=50)]
    for rr in (0.318, 0.425):  # frisos na lateral
        for s in (-1, 1):
            obs.append(torno([(s * (m + 0.001), rr - 0.006), (s * (m + 0.0085), rr), (s * (m + 0.001), rr + 0.006)], "Pneu", 64))
    N = 15 if lameiro else 22
    for i in range(N):  # garras em espinha de peixe
        for s in (-1, 1):
            a = math.tau * (i + (0.5 if s > 0 else 0)) / N
            comp = m + (0.024 if lameiro else 0.012)
            v, f = [], []
            passos = 4
            for j in range(passos + 1):
                t = j / passos
                xx = s * (0.012 + t * comp)
                aa = a + (0.20 if lameiro else 0.105) * (t ** 0.8)
                teto = r + fundo * 0.35 - 0.004 * t if t < 0.99 else r - 0.016
                base = 0.47 - fundo if t < 0.99 else 0.40 - fundo * 1.5
                meia = (0.046 if lameiro else 0.036) + 0.010 * t
                for da, rr in ((-meia, base), (meia, base), (meia * 0.80, teto), (-meia * 0.80, teto)):
                    v.append((xx, rr * math.cos(aa + da), rr * math.sin(aa + da)))
            for j in range(passos):
                b = j * 4
                f += [(b + k, b + (k + 1) % 4, b + 4 + (k + 1) % 4, b + 4 + k) for k in range(4)]
            f += [(0, 1, 2, 3), tuple(passos * 4 + k for k in range(4))]
            obs.append(malha("garra", v, f, "Pneu", chanfro=0.006, seg=1, angulo=40))
    for o in obs:
        o.location.x = x
    return obs


def aro(x, s, larg, fundo):
    """`s` = lado de fora; `fundo` = quanto o disco entra (roda traseira) ou sai (dianteira)."""
    m = larg / 2
    obs = [torno([(-m + 0.03, 0.272), (-m + 0.025, 0.285), (-m + 0.018, 0.275), (-m + 0.03, 0.255), (-0.03, 0.235),
                  (0.03, 0.235), (m - 0.03, 0.255), (m - 0.018, 0.275), (m - 0.025, 0.285), (m - 0.03, 0.272)], "Creme", 48, angulo=40)]
    d = fundo * s
    disco = torno([(d * 0.2 - 0.006, 0.236), (d * 0.6 - 0.006, 0.205), (d - 0.006, 0.165), (d - 0.006, 0.07),
                   (d + 0.006, 0.07), (d + 0.006, 0.165), (d * 0.6 + 0.006, 0.205), (d * 0.2 + 0.006, 0.236)], "Creme", 48, angulo=40)
    for i in range(8):
        a = math.tau * i / 8
        cortar(disco, cilindro(0.027, 0.3, (d * 0.7, 0.193 * math.cos(a), 0.193 * math.sin(a)), None, "X", 16, 0))
    disco.data.materials.clear()
    disco.data.materials.append(MAT["Creme"])
    finalizar(disco, "Creme", angulo=40)
    obs.append(disco)
    for o in obs:
        o.location.x = x
    return obs


def cubo(x, s):
    obs = [torno([(x, 0.10), (x + s * 0.03, 0.10), (x + s * 0.045, 0.085), (x + s * 0.12, 0.075), (x + s * 0.135, 0.06),
                  (x + s * 0.14, 0.001)], "Aco", 28)]
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        obs.append(cilindro(0.014, 0.035, (x + s * 0.015, 0.125 * math.cos(a), 0.125 * math.sin(a)), "Cromo", "X", 6, 0.003))
    return obs


def rodas(raio=0.52, larg_d=0.30, larg_t=0.27, dupla=0.165, fundo=0.10):
    """Molde das quatro rodas: olham para a direita (+X fora); o Godot gira 180° para o lado esquerdo.
    `dupla` = meia distância entre os pneus de trás; 0 = pneu simples. Larguras já no tamanho final."""
    k = raio / 0.52
    ld, lt, dup = larg_d / k, larg_t / k, dupla / k

    def simples(nome, larg, lama):
        return juntar(nome, pneu(0, larg + (0.02 if lama else 0), lama) + aro(0, 1, larg, fundo) + cubo(fundo, 1)
                      + [cilindro(0.19, 0.12, (-0.07, 0, 0), "Aco", "X", 28)])

    def duas(nome, lama):
        extra, afasta = (0.015, 0.003) if lama else (0, 0)
        return juntar(nome, pneu(dup + afasta, lt + extra, lama) + pneu(-dup - afasta, lt + extra, lama)
                      + aro(dup, 1, lt, -0.12) + aro(-dup, -1, lt, -0.12)
                      + cubo(0.045, 1) + [cilindro(0.19, 0.10, (-0.20, 0, 0), "Aco", "X", 28)])
    feitas = []
    for sufixo, lama in (("", False), ("Lama", True)):
        feitas.append(simples("RodaDianteira" + sufixo, ld, lama))
        feitas.append(duas("RodaTraseira" + sufixo, lama) if dupla else simples("RodaTraseira" + sufixo, lt, lama))
    for o in feitas:
        o.data.transform(Matrix.Scale(k, 4))
    return feitas


def eixo_rigido(nome, dx, k=1.0):
    # Centro na altura do cubo; comprimento cobre a distância entre as rodas.
    obs = [cilindro(0.062, 1.62, (0, 0, 0), "Aco", "X", 24)]
    dif = torno([(-0.13, 0.05), (-0.115, 0.13), (-0.05, 0.185), (0.05, 0.185), (0.115, 0.13), (0.13, 0.05)], "Aco", 32, angulo=50)
    dif.location.x = dx
    obs.append(dif)
    obs.append(cilindro(0.07, 0.22, (dx, 0.20 if nome == "EixoTraseiro" else -0.20, 0.01), "Aco", "Y", 20, 0.01))
    for i in range(10):
        a = math.tau * i / 10
        obs.append(cilindro(0.011, 0.02, (dx + 0.12 * math.cos(a), (-0.165 if nome == "EixoTraseiro" else 0.165), 0.12 * math.sin(a)), "Aco", "Y", 6, 0.002))
    for s in (-1, 1):
        obs.append(caixa((0.10, 0.13, 0.12), (s * 0.52, 0, 0.05), "Aco", 0.012))
    ob = juntar(nome, obs)
    ob.data.transform(Matrix.Scale(k, 4))
    return ob


# ------------------------------------------------------------------ peças soltas
def arco(s, y, x0, x1, r, z, mat, esp=0.03, ini=-8, fim=188):
    """Aba de para-lama em volta da roda."""
    secs = []
    for i in range(25):
        a = math.radians(ini + (fim - ini) * i / 24)
        c, n = math.cos(a), math.sin(a)
        secs.append([(s * x, y + c * (r + h), z + n * (r + h)) for x, h in
                     ((x0, 0), (x1 - 0.015, 0.0), (x1, 0.012), (x1, esp + 0.006), (x1 - 0.02, esp + 0.018), (x0, esp + 0.03))])
    return loft(secs, mat, nome="aba", angulo=50)


def farol(x, y, z, r, aro_cor="Cromo", copo=0.0):
    """Farol redondo olhando para a frente. `copo` = comprimento da caneca atrás dele."""
    obs = [torno([(0.0, r * 1.13), (0.028, r * 1.10), (0.034, r * 0.97), (0.02, r * 0.90)], aro_cor, 36),
           torno([(0.012, r * 0.94), (0.034, r * 0.68), (0.045, r * 0.34), (0.047, 0.001)], "Farol", 36),
           torno([(0.010, r * 0.92), (0.004, r * 0.5), (0.004, 0.001)], "Cromo", 28)]
    if copo:
        obs.append(torno([(-copo, 0.001), (-copo, r * 0.45), (-copo * 0.75, r * 0.80), (-copo * 0.3, r * 1.06), (0.004, r * 1.10)], "Pintura", 36))
    for o in obs:
        o.rotation_euler, o.location = (0, 0, math.pi / 2), (x, y, z)
    return obs


def feixe(x, y, z, meio, folhas, larg=0.042, esp=0.013, flecha=0.11, olhal=0.16):
    """Feixe de molas: `z` = altura da folha de cima no meio; as de baixo são mais curtas."""
    obs = []
    for i in range(folhas):
        c = meio * (1 - i * 0.62 / folhas)
        v, f = [], []
        for t in (-1, -0.6, -0.2, 0.2, 0.6, 1):
            q = z - (esp + 0.003) * i + flecha * t * t * (c / meio) ** 2
            v += [(x - larg, y + t * c, q), (x + larg, y + t * c, q), (x + larg, y + t * c, q + esp), (x - larg, y + t * c, q + esp)]
        for j in range(5):
            a = j * 4
            f += [(a + k, a + (k + 1) % 4, a + 4 + (k + 1) % 4, a + 4 + k) for k in range(4)]
        f += [(0, 1, 2, 3), (20, 21, 22, 23)]
        obs.append(malha("mola", v, f, "Aco", chanfro=0.002, seg=1))
    for e in (-meio, meio):
        obs.append(caixa((larg * 1.5, larg * 2, olhal), (x, y + e, z + flecha + olhal * 0.4), "Aco", 0.010))
    return obs


def chapa(contorno, esp, mat, plano="X", em=0.0, **k):
    """Chapa recortada: contorno 2D (y, z) no plano X, (x, z) no Y ou (x, y) no Z, com espessura."""
    def p(a, b, c):
        return {"X": (c, a, b), "Y": (a, c, b), "Z": (a, b, c)}[plano]
    return loft([[p(a, b, em + d) for a, b in contorno] for d in (-esp / 2, esp / 2)], mat, nome="chapa", suave=False, **k)


def grade(x0, x1, z0, z1, y, passo, fio=0.004, mat="Aco"):
    """Tela de arame em pé, de frente para Y."""
    obs = []
    for i in range(1, round((x1 - x0) / passo)):
        obs.append(caixa((fio, fio, z1 - z0), (x0 + i * passo, y, (z0 + z1) / 2), mat, 0.001, 1))
    for i in range(1, round((z1 - z0) / passo)):
        obs.append(caixa((x1 - x0, fio, fio), ((x0 + x1) / 2, y, z0 + i * passo), mat, 0.001, 1))
    return obs


def guincho(y, z, larg, r):
    """Tambor de guincho com cabo enrolado e as duas flanges."""
    obs = [cilindro(r * 0.75, larg, (0, y, z), "Aco", "X", 28)]
    n = int(larg / (r * 0.30))
    for i in range(n):
        a = torno([(-r * 0.14, r * 0.80), (-r * 0.06, r * 0.93), (r * 0.06, r * 0.93), (r * 0.14, r * 0.80)], "Cromo", 24)
        a.location = ((i - (n - 1) / 2) * larg / n, y, z)
        obs.append(a)
    for s in (-1, 1):
        obs.append(cilindro(r * 1.25, r * 0.55, (s * (larg / 2 + r * 0.25), y, z), "Aco", "X", 32, 0.010))
    return obs


# ------------------------------------------------------------------ letreiro e saída
def texto(frase, tam, pos, mat, rot, extr=0.006):
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body, cu.size, cu.extrude, cu.align_x, cu.align_y = frase, tam, extr, "CENTER", "CENTER"
    cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = 0.0012, 1, 3
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.collection.objects.link(ob)
    ob.location, ob.rotation_euler = pos, rot
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    novo = bpy.data.objects.new("txt", me)
    novo.matrix_world = ob.matrix_world.copy()
    bpy.context.collection.objects.link(novo)
    bpy.data.objects.remove(ob)
    me.materials.clear()
    return finalizar(novo, mat, angulo=30)


def exportar(arquivo, pecas, eixos, raio, cams):
    """Grava o .glb. Com `-- previa.png [cam...]`, monta o veículo e tira foto para conferir.
    `eixos` = [(y, meia distância entre as rodas)], o primeiro dianteiro."""
    for o in pecas:
        o.data.calc_loop_triangles()
        print(f"{o.name}: {len(o.data.loop_triangles)} triângulos")
    bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos" / arquivo), export_apply=True,
                              export_yup=True, export_tangents=False, export_materials="EXPORT")
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not args:
        return
    por_nome = {o.name: o for o in pecas}
    for i, (y, meia) in enumerate(eixos):
        lado = "Dianteir" if i == 0 else "Traseir"
        moldes = [(-1, por_nome[f"Roda{lado}aLama"]), (1, por_nome[f"Roda{lado}a"])]
        for s, molde in moldes:
            c = molde.copy()
            c.location, c.rotation_euler = (s * meia, y, raio), (0, 0, math.pi if s < 0 else 0)
            bpy.context.collection.objects.link(c)
        e = por_nome[f"Eixo{lado}o"].copy()
        e.location = (0, y, raio)
        bpy.context.collection.objects.link(e)
    for o in pecas:
        o.hide_render = o.name.startswith(("Roda", "Eixo"))
    bpy.ops.mesh.primitive_plane_add(size=60)
    bpy.context.object.data.materials.append(MAT["Interior"])
    cena = bpy.context.scene
    w = bpy.data.worlds.new("w")
    cena.world = w
    w.use_nodes = True
    ceu = w.node_tree.nodes.new("ShaderNodeTexSky")
    ceu.sun_elevation, ceu.sun_rotation = math.radians(35), math.radians(200)
    w.node_tree.links.new(ceu.outputs[0], w.node_tree.nodes["Background"].inputs[0])
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.12
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    cena.camera = cam
    cena.render.engine = "CYCLES"
    cena.cycles.samples, cena.cycles.use_denoising = 24, False
    cena.view_settings.view_transform = "AgX"
    cena.render.resolution_x, cena.render.resolution_y = 900, 560
    for nome in (args[1:] or ["frente", "tras"]):
        p, alvo, lente = cams[nome]
        cam.location, cam.data.lens = p, lente
        cam.rotation_euler = (Vector(alvo) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cena.render.filepath = args[0].replace(".png", f"_{nome}.png")
        bpy.ops.render.render(write_still=True)
