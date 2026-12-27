"""Modela as construções do Vale do Barreiro e exporta assets/modelos/construcoes.glb + .json.

Uso: blender -b -P ferramentas/gerar_construcoes.py
Origem no chão, no centro da planta; a frente é +Y (vira -Z no jogo). O .json leva as caixas de
colisão e as lâmpadas, já nos eixos do Godot.

Cor do vértice: tinta da peça. Alfa 0 = parede, que recebe a cor da casa no jogo.
UV das telhas: coluna e fileira, para cada telha ter seu tom."""
import json
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from malhas import *  # noqa: E402,F403

RAIZ = Path(__file__).resolve().parent.parent
for n in ("Reboco", "Tijolo", "Tabua", "Pintada", "TelhaBarro", "Zinco", "Cimento", "Janela", "Ferro", "Mourao", "Lampada", "Fibra"):
    MAT[n] = bpy.data.materials.new(n)
PAREDE = (1, 1, 1, 0)
BRANCO, AZUL, VERDE, VERMELHO, AMARELO = (0.86, 0.84, 0.78), (0.05, 0.16, 0.34), (0.07, 0.22, 0.13), (0.34, 0.06, 0.04), (0.72, 0.46, 0.10)
MADEIRA, ESCURA = (0.75, 0.62, 0.5), (0.45, 0.36, 0.29)
caixas, luzes = [], []


def cor(ob, c):
    c = (*c, 1) if len(c) == 3 else c
    me = ob.data
    at = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.tile(c, len(me.vertices)).astype("f4"))
    return ob


def cx(tam, pos, mat, c=(1, 1, 1), ch=0.012, seg=1, **k):
    return cor(caixa(tam, pos, mat, ch, seg, **k), c)


def solido(tam, pos, rot=0.0):
    """Caixa de colisão (eixos do Blender) -> [centro, tamanho, giro] nos do Godot."""
    caixas.append([[round(pos[0], 3), round(pos[2], 3), round(-pos[1], 3)], [round(tam[0], 3), round(tam[2], 3), round(tam[1], 3)], round(math.degrees(rot), 2)])


def luz(pos, alcance=9.0):
    luzes.append([round(pos[0], 2), round(pos[2], 2), round(-pos[1], 2), alcance])


def girar(obs, a, pos=(0, 0, 0)):
    m = Matrix.Translation(pos) @ Matrix.Rotation(a, 4, "Z")
    for o, atual in zip(obs, aplicar_todos(obs)):
        o.data.transform(m @ atual)
        o.matrix_world = Matrix.Identity(4)
    return obs


# ------------------------------------------------------------------ paredes e aberturas
def caixilho(l, a, tipo, tinta, aberta=1):
    """Janela ou porta no plano XZ, frente para +Y, centrada embaixo. Devolve peças."""
    m, obs = 0.07, []
    for x in (-l / 2 - m / 2 + 0.01, l / 2 + m / 2 - 0.01):
        obs.append(cx((m, 0.20, a + 0.02), (x, -0.06, a / 2), "Pintada", BRANCO, 0.008))
    obs.append(cx((l + 2 * m, 0.21, m), (0, -0.06, a + m / 2 - 0.01), "Pintada", BRANCO, 0.008))
    if tipo == "janela":
        obs.append(cx((l + 0.26, 0.26, 0.05), (0, -0.02, -0.025), "Cimento", (1, 1, 1), 0.012))
        obs.append(cx((l, 0.012, a), (0, -0.13, a / 2), "Janela", ch=0))
        for x in (0,):
            obs.append(cx((0.05, 0.035, a), (x, -0.11, a / 2), "Pintada", BRANCO, 0.006))
        obs.append(cx((l, 0.03, 0.035), (0, -0.11, a * 0.62), "Pintada", BRANCO, 0.006))
        if aberta:
            for s in (-1, 1):
                folha = folha_madeira(l / 2, a, tinta, True)
                obs += girar(folha, s * math.radians(random.uniform(4, 16)), (s * (l / 2 + m + l / 4 + 0.02), 0.075, 0))
    else:
        obs.append(cx((l + 0.2, 0.34, 0.06), (0, -0.02, -0.03), "Cimento", (1, 1, 1), 0.012))
        obs += [o for o in girar(folha_madeira(l, a, tinta, False), 0, (0, -0.10, 0))]
        obs.append(cor(cilindro(0.018, 0.05, (l * 0.36, -0.05, 1.0), "Ferro", "Y", 12, 0.004), (0.4, 0.33, 0.2)))
    return obs


def folha_madeira(l, a, tinta, veneziana):
    obs = []
    e = 0.035
    for x in (-l / 2 + 0.035, l / 2 - 0.035):
        obs.append(cx((0.07, e, a), (x, 0, a / 2), "Pintada", tinta, 0.006))
    for z in (0.04, a * 0.5, a - 0.04):
        obs.append(cx((l, e * 0.96, 0.08), (0, 0, z), "Pintada", tinta, 0.006))
    if veneziana:
        n = int(a / 0.062)
        for i in range(n):
            z = 0.09 + (a - 0.18) * (i + 0.5) / n
            obs.append(cx((l - 0.12, 0.008, 0.055), (0, 0, z), "Pintada", tinta, 0, rot=(math.radians(38), 0, 0)))
    else:
        n = max(3, round(l / 0.14))
        for i in range(n):
            w = (l - 0.12) / n
            k = random.uniform(0.88, 1.06)
            obs.append(cx((w - 0.004, 0.02, a - 0.06), (-l / 2 + 0.06 + w * (i + 0.5), -0.004, a / 2), "Pintada", tuple(t * k for t in tinta), 0.004))
    return obs


def parede(p0, p1, alt, esp=0.18, aberturas=(), mat="Reboco", tinta=AZUL, barrado=None, h_barra=0.85, colide=True):
    """Parede de p0 a p1 (x, y); a face externa fica à direita de quem anda. aberturas: (posição, largura, peitoril, altura, tipo)."""
    p0, p1 = Vector((*p0, 0)), Vector((*p1, 0))
    d = (p1 - p0)
    comp = d.length
    a = math.atan2(d.y, d.x) + math.pi  # com a frente (+Y local) para fora
    ob = caixa((comp + esp, esp, alt + 0.7), (0, 0, (alt - 0.7) / 2), mat, 0)
    ob.modifiers.clear()
    obs = [cor(aplicar(ob), PAREDE if mat == "Reboco" else (1, 1, 1))]
    extra = []
    for pos, l, peit, h, tipo in aberturas:
        c = caixa((l, 1, h), (comp / 2 - pos, 0, peit + h / 2), None, 0)
        cortar(obs[0], c)
        extra += girar(caixilho(l, h, tipo, tinta), 0, (comp / 2 - pos, esp / 2, peit))
        if tipo == "porta":
            extra.append(cx((l + 0.5, 0.62, 0.7), (comp / 2 - pos, esp / 2 + 0.3, -0.30), "Cimento", (1, 1, 1), 0.02))
    if barrado:
        # Barrado pintado: some nas portas.
        cortes = sorted((comp / 2 - q[0] - q[1] / 2 - 0.08, comp / 2 - q[0] + q[1] / 2 + 0.08) for q in aberturas if q[4] == "porta")
        x = -comp / 2 - esp / 2
        for c0, c1 in cortes + [(comp / 2 + esp / 2, 0)]:
            if c0 > x:
                extra.append(cx((c0 - x, 0.02, h_barra + 0.6), ((c0 + x) / 2, esp / 2 + 0.004, (h_barra - 0.6) / 2), "Reboco", barrado, 0.004))
            x = c1
    obs += extra
    meio = (p0 + p1) / 2
    if colide:
        solido((comp + esp, esp, alt + 0.7), (meio.x, meio.y, (alt - 0.7) / 2), a)
    return girar(obs, a, meio)


# ------------------------------------------------------------------ telhado
def agua_telhado(x0, x1, y0, z0, y1, z1, tipo="barro"):
    """Pano inclinado de (y0, z0) no beiral até (y1, z1) na cumeeira, com a onda das telhas."""
    L = math.hypot(y1 - y0, z1 - z0)
    onda, amp, fil, pts = (0.235, 0.048, 0.40, 6) if tipo == "barro" else (0.18, 0.016, 2.2, 4)
    nx = max(2, round((x1 - x0) / onda))
    onda = (x1 - x0) / nx
    nf = max(1, round(L / fil))
    dy, dz = (y1 - y0) / L, (z1 - z0) / L
    ny, nz = (-dz, dy) if dy > 0 else (dz, -dy)
    v, f, uv = [], [], []
    rng = random.Random(int(abs(x0 * 7 + y0 * 13 + z0 * 31)))
    for k in range(nf):
        torto = [rng.uniform(-0.007, 0.007) if tipo == "barro" else 0 for _ in range(nx + 1)]
        # Três linhas por fileira: a aba que cai na ponta de baixo, a ponta e o topo.
        for aba, ponta in ((1, 0), (0, 0), (0, 1)):
            q0 = L * (k + ponta) / nf + (0.03 if ponta and k < nf - 1 and tipo == "barro" else 0)
            # Cada fileira apoia na de baixo: a ponta de baixo fica mais alta.
            h = (0.028 if tipo == "barro" else 0.006) * (1 - ponta) - aba * (0.022 if tipo == "barro" else 0.008)
            for i in range(nx * pts + 1):
                c = i / pts
                q = min(nx, int(c))
                w = h + amp * (abs(math.cos(math.pi * c)) ** 0.8 * 2 - 1 if tipo == "barro" else math.cos(2 * math.pi * c)) + torto[q]
                yy = q0 + torto[q] * 2 * (1 - ponta) + aba * 0.004
                v.append((x0 + c * onda, y0 + dy * yy + ny * w, z0 + dz * yy + nz * w))
                uv.append((c + 0.5, k + 0.5))
        n = nx * pts + 1
        for b in (k * 3 * n, k * 3 * n + n):
            f += [(b + i, b + i + 1, b + n + i + 1, b + n + i) for i in range(n - 1)]
    me = bpy.data.meshes.new("t")
    me.from_pydata(v, [], f)
    ob = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(ob)
    # Normal para fora, seja qual for o sentido do pano.
    if me.polygons[n + 4].normal.z < 0:
        me.flip_normals()
    lay = me.uv_layers.new(name="UVMap")
    for li, lo in enumerate(me.loops):
        lay.data[li].uv = uv[lo.vertex_index]
    ob.data.materials.append(MAT["TelhaBarro" if tipo == "barro" else "Zinco"])
    return cor(finalizar(ob, None, angulo=50), (1, 1, 1))


def cumeeira(x0, x1, y, z, tipo="barro"):
    obs, n = [], max(1, round((x1 - x0) / (0.42 if tipo == "barro" else 2.4)))
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n + 0.03
        arco = [(math.cos(t) * 0.13, math.sin(t) * 0.10) for t in [math.pi * k / 10 for k in range(11)]]
        r = random.uniform(-0.006, 0.006)
        v = [(x, y + p[0] * e, z + p[1] * e + r) for x, e in ((a, 1.06), (b, 0.94)) for p in arco]
        ob = malha("c", v, [(k, k + 1, 12 + k, 11 + k) for k in range(10)], "TelhaBarro" if tipo == "barro" else "Zinco", angulo=60)
        lay = ob.data.uv_layers.new(name="UVMap")
        for q in lay.data:
            q.uv = (i + 0.5, 40.5)
        obs.append(cor(ob, (1, 1, 1)))
    return obs


def duas_aguas(lx, y_f, y_t, z_par, pend, beiral=0.55, tipo="barro", lateral=0.35, frente_z=None):
    """Telhado de duas águas com cumeeira no eixo X, sobre paredes em y_f (frente) e y_t (fundo)."""
    ym = (y_f + y_t) / 2
    topo = z_par + (y_f - ym) * pend + 0.10
    x0, x1 = -lx / 2 - lateral, lx / 2 + lateral
    obs = []
    for y, s in ((y_f, 1), (y_t, -1)):
        yb = y + s * beiral
        zb = z_par + 0.10 - beiral * pend
        obs.append(agua_telhado(x0, x1, yb, zb, ym, topo, tipo))
        a = math.atan(pend)
        # Caibros à vista no beiral e tábua de testa.
        n = max(2, round((x1 - x0) / 0.62))
        for i in range(n + 1):
            x = x0 + 0.08 + (x1 - x0 - 0.16) * i / n
            comp = (beiral + 0.35) / math.cos(a)
            obs.append(cx((0.06, comp, 0.09), (x, y + s * (beiral - 0.35) / 2 - 0.02 * s, z_par + 0.005 - (beiral - 0.35) / 2 * pend), "Tabua", ESCURA, 0.006, rot=(-s * a, 0, 0)))
    obs += cumeeira(x0, x1, ym, topo + 0.01, tipo)
    for x in (x0 + 0.03, x1 - 0.03):
        for y, s in ((y_f, 1), (y_t, -1)):
            L = (abs(y - ym) + beiral) / math.cos(math.atan(pend))
            obs.append(cx((0.035, L, 0.15), (x, (ym + y + s * beiral) / 2, (topo + z_par + 0.10 - beiral * pend) / 2 - 0.075), "Tabua", ESCURA, 0.006, rot=(-s * math.atan(pend), 0, 0)))
    return obs, topo


def oitao(lx, y_f, y_t, z_par, topo, mat="Reboco", esp=0.18):
    """Triângulo das paredes laterais."""
    ym, obs = (y_f + y_t) / 2, []
    for x in (-lx / 2, lx / 2):
        v = [(x + s * esp / 2, y, z) for s in (-1, 1) for y, z in ((y_f + esp / 2, z_par - 0.02), (y_t - esp / 2, z_par - 0.02), (ym, topo - 0.12))]
        obs.append(cor(malha("o", v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], mat, suave=False), PAREDE if mat == "Reboco" else (1, 1, 1)))
    return obs


def poste_madeira(x, y, h, l=0.13, z=0.0):
    solido((l, l, h), (x, y, z + h / 2))
    return [cx((l, l, h), (x, y, z + h / 2), "Tabua", MADEIRA, 0.014, seg=2), cx((l + 0.10, l + 0.10, 0.16), (x, y, z + 0.08), "Cimento", ch=0.02),
            cx((0.55, 0.09, 0.10), (x, y, z + h - 0.05), "Tabua", MADEIRA, 0.012)]


def lampada(pos, parede_=True):
    """Luminária de prato esmaltado na parede."""
    x, y, z = pos
    luz((x, y + 0.42, z - 0.12))
    obs = [cor(tubo([(x, y, z), (x, y + 0.2, z + 0.12), (x, y + 0.42, z + 0.06)], 0.013, "Ferro"), (0.1, 0.1, 0.1))]
    p = cor(torno([(0.0, 0.03), (0.03, 0.05), (0.07, 0.14), (0.075, 0.16)], "Pintada", 24), VERDE)
    p.rotation_euler, p.location = (0, math.radians(90), 0), (x, y + 0.42, z + 0.07)
    b = cor(torno([(-0.045, 0.0), (-0.035, 0.02), (0.0, 0.035), (0.04, 0.02)], "Lampada", 16), (1, 1, 1))
    b.rotation_euler, b.location = (0, math.radians(90), 0), (x, y + 0.42, z - 0.01)
    return obs + [p, b]


def lata(x, y, z=0.0):
    """Lata de tinta reaproveitada como vaso."""
    c = random.choice((AZUL, VERMELHO, BRANCO, AMARELO, VERDE))
    return [cor(cilindro(0.14, 0.30, (x, y, z + 0.15), "Pintada", "Z", 20, 0.008), c), cor(cilindro(0.128, 0.02, (x, y, z + 0.292), "Tabua", "Z", 20, 0), (0.2, 0.12, 0.08))]


def antena(x, y, z):
    obs = [cor(tubo([(x, y, z), (x, y, z + 1.9)], 0.014, "Ferro"), (0.5, 0.5, 0.5)), cor(tubo([(x - 0.7, y, z + 1.8), (x + 0.6, y, z + 1.8)], 0.008, "Ferro"), (0.5, 0.5, 0.5))]
    for i in range(7):
        q = x - 0.65 + i * 0.19
        w = 0.34 - i * 0.025
        obs.append(cor(tubo([(q, y - w, z + 1.8), (q, y + w, z + 1.8)], 0.005, "Ferro", res=4), (0.5, 0.5, 0.5)))
    return obs


# ------------------------------------------------------------------ construções
def casa_a():
    """Casa caipira com varanda na frente."""
    lx, f, t, h = 8.4, 1.6, -3.7, 2.75
    j = lambda p: (p, 1.05, 0.95, 1.15, "janela")
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(1.6), (3.9, 0.92, 0.10, 2.1, "porta"), j(6.4)], barrado=AZUL)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(2.6)], barrado=AZUL)
    obs += parede((-lx / 2, t), (lx / 2, t), h, aberturas=[j(2.0), (5.4, 0.85, 0.10, 2.05, "porta")], barrado=AZUL)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[j(2.6)], barrado=AZUL)
    tel, topo = duas_aguas(lx, f, t, h, 0.46, beiral=0.42)
    obs += tel + oitao(lx, f, t, h, topo)
    # Varanda: piso de cimento queimado, esteios e um pano de telha mais baixo.
    vy = f + 2.35
    obs.append(cx((lx + 0.2, 2.5, 0.75), (0, f + 1.25, -0.27), "Cimento", (0.95, 0.5, 0.42), 0.03))
    solido((lx + 0.2, 2.5, 0.75), (0, f + 1.25, -0.27))
    for x in (-lx / 2 + 0.1, -lx / 2 + 2.8, lx / 2 - 2.8, lx / 2 - 0.1):
        obs += poste_madeira(x, vy, 2.15, z=0.10)
    obs.append(cx((lx + 0.5, 0.11, 0.15), (0, vy, 2.32), "Tabua", MADEIRA, 0.012))
    obs.append(agua_telhado(-lx / 2 - 0.35, lx / 2 + 0.35, vy + 0.45, 2.27, f + 0.05, 2.72))
    for i in range(12):
        x = -lx / 2 - 0.1 + (lx + 0.2) * i / 11
        obs.append(cx((0.055, 2.75, 0.08), (x, f + 1.4, 2.46), "Tabua", ESCURA, 0.006, rot=(-math.atan(0.45 / 2.8), 0, 0)))
    for x, n in ((-lx / 2 + 1.45, 2.4), (lx / 2 - 1.45, 2.4)):
        obs.append(cx((n, 0.06, 0.09), (x, vy, 0.95), "Tabua", MADEIRA, 0.01))
        for i in range(9):
            obs.append(cx((0.05, 0.03, 0.78), (x - n / 2 + 0.12 + i * (n - 0.24) / 8, vy, 0.52), "Tabua", MADEIRA, 0.006))
        solido((n, 0.08, 1.0), (x, vy, 0.5))
    # Banco na varanda, vasos e chaminé do fogão a lenha.
    obs += [cx((1.6, 0.34, 0.045), (-2.6, f + 0.45, 0.55), "Tabua", MADEIRA, 0.01)] + [cx((0.06, 0.3, 0.42), (-2.6 + s * 0.65, f + 0.45, 0.32), "Tabua", MADEIRA, 0.01) for s in (-1, 1)]
    obs += lata(1.6, vy - 0.35, 0.1) + lata(lx / 2 - 0.5, vy - 0.4, 0.1) + lampada((0.75, f + 0.09, 2.3))
    obs += [cx((0.55, 0.55, 2.2), (lx / 2 - 1.1, t + 1.1, topo - 0.9), "Tijolo", ch=0.02), cx((0.7, 0.7, 0.08), (lx / 2 - 1.1, t + 1.1, topo + 0.24), "Cimento", ch=0.015)]
    return obs


def casa_b():
    """Casa de porta e janela, com puxado de zinco no fundo."""
    lx, f, t, h = 8.4, 3.0, -2.2, 2.85
    j = lambda p: (p, 1.1, 0.95, 1.2, "janela")
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(1.5), (3.6, 0.9, 0.08, 2.1, "porta"), j(6.3)], barrado=VERMELHO, tinta=VERDE)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(2.6)], barrado=VERMELHO, tinta=VERDE)
    obs += parede((-lx / 2, t), (lx / 2, t), h, barrado=VERMELHO)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[j(2.6)], barrado=VERMELHO, tinta=VERDE)
    tel, topo = duas_aguas(lx, f, t, h, 0.50)
    obs += tel + oitao(lx, f, t, h, topo)
    # Puxado de tijolo aparente: a obra que sempre fica para depois.
    obs += parede((-lx / 2 + 0.2, t), (-lx / 2 + 0.2, t - 2.2), 2.1, 0.13, mat="Tijolo")
    obs += parede((-lx / 2 + 0.2, t - 2.2), (0.6, t - 2.2), 2.1, 0.13, aberturas=[(1.2, 0.8, 0.06, 1.95, "porta")], mat="Tijolo", tinta=ESCURA)
    obs += parede((0.6, t - 2.2), (0.6, t), 2.1, 0.13, mat="Tijolo")
    obs.append(agua_telhado(-lx / 2 - 0.1, 0.95, t - 2.6, 2.12, t, 2.62, "zinco"))
    obs += lampada((-0.45, f + 0.09, 2.45)) + antena(-2.2, t + 1.6, topo - 0.6) + lata(1.35, f + 0.35) + lata(-0.2, f + 0.33)
    obs.append(cx((1.3, 0.32, 0.05), (2.7, f + 0.4, 0.46), "Tabua", MADEIRA, 0.01))
    obs += [cx((0.28, 0.28, 0.45), (2.7 + s * 0.45, f + 0.4, 0.22), "Tijolo", ch=0.01) for s in (-1, 1)]
    return obs


def casa_c():
    """Casinha com a empena para a frente e alpendre na porta."""
    lx, f, t, h = 6.4, 3.0, -3.0, 2.7
    j = lambda p: (p, 1.0, 0.95, 1.1, "janela")
    # Monta com a cumeeira em X e gira 90 graus no fim.
    antes = len(caixas)
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(3.2)], barrado=VERDE, tinta=AMARELO)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(3.0)], barrado=VERDE, tinta=AMARELO)
    obs += parede((-lx / 2, t), (lx / 2, t), h, aberturas=[j(3.2)], barrado=VERDE, tinta=AMARELO)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[(1.7, 0.9, 0.08, 2.05, "porta"), j(4.3)], barrado=VERDE, tinta=AMARELO)
    tel, topo = duas_aguas(lx, f, t, h, 0.52, beiral=0.5)
    obs += tel + oitao(lx, f, t, h, topo)
    girar(obs, math.pi / 2)
    for c in caixas[antes:]:
        x, z = c[0][0], c[0][2]
        c[0][0], c[0][2], c[2] = z, -x, c[2] + 90
    f = lx / 2
    for x in (0.5, 2.1):
        obs += poste_madeira(x, f + 1.2, 2.2, 0.10)
    obs += [cx((1.9, 0.09, 0.10), (1.3, f + 1.2, 2.2), "Tabua", MADEIRA, 0.01), agua_telhado(0.25, 2.35, f + 1.6, 2.2, f + 0.05, 2.62)]
    obs.append(cx((2.0, 1.4, 0.6), (1.3, f + 0.75, -0.24), "Cimento", ch=0.03))
    obs += lampada((-0.35, f + 0.09, 2.35)) + lata(0.2, f + 0.5) + lata(-2.4, f + 0.35)
    # Varal nos fundos.
    return obs


def venda():
    """Venda de esquina: duas portas largas, balcão de alvenaria, toldo de zinco e letreiro."""
    lx, f, t, h = 8.6, 2.6, -3.6, 3.3
    j = lambda p: (p, 1.1, 1.1, 1.3, "janela")
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[(1.5, 1.5, 0.12, 2.35, "porta"), (4.3, 1.5, 0.12, 2.35, "porta"), j(7.1)], barrado=AZUL, tinta=AZUL, h_barra=1.05)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(3.0)], barrado=AZUL, h_barra=1.05)
    obs += parede((-lx / 2, t), (lx / 2, t), h, barrado=AZUL, h_barra=1.05)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[j(3.0)], barrado=AZUL, h_barra=1.05)
    # Platibanda: a fachada sobe e esconde o telhado.
    obs.append(cx((lx + 0.3, 0.2, 1.15), (0, f, h + 0.55), "Reboco", PAREDE, 0.01))
    obs.append(cx((lx + 0.5, 0.32, 0.10), (0, f, h + 1.15), "Reboco", AZUL, 0.02))
    obs.append(cx((lx + 0.4, 0.27, 0.08), (0, f, h + 0.05), "Reboco", AZUL, 0.02))
    tel, topo = duas_aguas(lx - 0.4, f - 0.35, t, h - 0.25, 0.32, beiral=0.05, lateral=0.45)
    obs += tel + oitao(lx, f, t, h, topo)
    obs.append(agua_telhado(-lx / 2 - 0.1, lx / 2 + 0.1, f + 2.0, 2.62, f + 0.1, 2.95, "zinco"))
    for x in (-lx / 2 + 0.1, 0, lx / 2 - 0.1):
        obs += poste_madeira(x, f + 1.75, 2.62, 0.11)
    obs.append(cx((lx, 0.08, 0.12), (0, f + 1.75, 2.58), "Tabua", MADEIRA, 0.01))
    obs.append(cx((lx + 0.3, 2.2, 0.75), (0, f + 1.05, -0.25), "Cimento", ch=0.03))
    solido((lx + 0.3, 2.2, 0.75), (0, f + 1.05, -0.25))
    obs += lampada((0.95, f + 0.09, 2.62)) + lampada((-2.2, f + 0.09, 2.62)) + lata(-1.2, f + 0.4, 0.12)
    obs += [cx((1.8, 0.34, 0.05), (-3.0, f + 0.5, 0.57), "Tabua", MADEIRA, 0.01)] + [cx((0.06, 0.3, 0.44), (-3.0 + s * 0.75, f + 0.5, 0.34), "Tabua", MADEIRA, 0.01) for s in (-1, 1)]
    return obs


def escritorio():
    lx, f, t, h = 7.4, 2.4, -2.4, 2.9
    j = lambda p: (p, 1.2, 0.95, 1.2, "janela")
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(1.4), (3.5, 1.0, 0.08, 2.15, "porta"), j(5.8)], barrado=VERDE, tinta=VERDE)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(2.4)], barrado=VERDE, tinta=VERDE)
    obs += parede((-lx / 2, t), (lx / 2, t), h, barrado=VERDE)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[j(2.4)], barrado=VERDE, tinta=VERDE)
    tel, topo = duas_aguas(lx, f, t, h, 0.45)
    obs += tel + oitao(lx, f, t, h, topo) + lampada((-0.6, f + 0.09, 2.5)) + antena(2.6, 0.4, topo - 0.4)
    return obs


def galpao():
    """Galpão da cooperativa: pilares de concreto, tijolo até meia altura, zinco e plataforma de carga."""
    lx, f, t, h = 25.0, 5.0, -6.4, 5.4
    obs = [cx((lx + 0.6, f - t + 0.6, 1.3), (0, (f + t) / 2, -0.55), "Cimento", ch=0.03)]
    solido((lx + 0.6, f - t + 0.6, 1.3), (0, (f + t) / 2, -0.55))
    n = 5
    for i in range(n + 1):
        x = -lx / 2 + lx * i / n
        for y in (f, t):
            obs.append(cx((0.32, 0.32, h + 0.6), (x, y, (h - 0.6) / 2), "Cimento", ch=0.02))
            solido((0.34, 0.34, h), (x, y, h / 2))
        # Tesoura de madeira.
        obs.append(cx((0.12, f - t, 0.2), (x, (f + t) / 2, h - 0.12), "Tabua", ESCURA, 0.012))
        obs.append(cx((0.12, 0.12, 1.5), (x, (f + t) / 2, h + 0.7), "Tabua", ESCURA, 0.012))
        for s in (-1, 1):
            obs.append(cx((0.10, 3.4, 0.14), (x, (f + t) / 2 + s * 1.7, h + 0.55), "Tabua", ESCURA, 0.01, rot=(s * -0.32, 0, 0)))
    for y, aberto in ((t, False), (f, True)):
        for i in range(n):
            x0 = -lx / 2 + lx * i / n + 0.16
            x1 = -lx / 2 + lx * (i + 1) / n - 0.16
            if aberto and i in (1, 2, 3):
                continue
            obs.append(cx((x1 - x0, 0.15, 1.7), ((x0 + x1) / 2, y, 0.85), "Tijolo", ch=0))
            obs.append(cx((x1 - x0, 0.03, h - 1.7), ((x0 + x1) / 2, y, 1.7 + (h - 1.7) / 2), "Zinco", (0.9, 0.95, 1.0), 0))
            solido((x1 - x0, 0.2, h), ((x0 + x1) / 2, y, h / 2))
    for x in (-lx / 2, lx / 2):
        obs.append(cx((0.15, f - t - 0.3, 1.7), (x, (f + t) / 2, 0.85), "Tijolo", ch=0))
        obs.append(cx((0.03, f - t - 0.3, h - 1.7), (x, (f + t) / 2, 1.7 + (h - 1.7) / 2), "Zinco", (0.9, 0.95, 1.0), 0))
        solido((0.2, f - t, h), (x, (f + t) / 2, h / 2))
    tel, topo = duas_aguas(lx, f, t, h, 0.32, beiral=1.5, tipo="zinco", lateral=0.7)
    obs += tel
    ym = (f + t) / 2
    for x in (-lx / 2, lx / 2):
        v = [(x + s * 0.015, y, z) for s in (-1, 1) for y, z in ((f, h), (t, h), (ym, topo - 0.12))]
        obs.append(cor(malha("o", v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "Zinco", suave=False), (0.9, 0.95, 1.0)))
    # Plataforma na altura da carroceria.
    obs.append(cx((12.0, 1.9, 1.7), (0, f + 1.15, 0.27), "Cimento", ch=0.03))
    solido((12.0, 1.9, 1.7), (0, f + 1.15, 0.27))
    for i in range(6):
        obs.append(cor(cilindro(0.33, 0.2, (-5 + i * 2, f + 2.18, 0.62), "Ferro", "Y", 28, 0.03), (0.02, 0.02, 0.02)))
    for i in range(4):
        obs.append(cx((1.4, 0.34, 0.24), (7.0, f + 0.55 + i * 0.34, 0.95 - i * 0.26), "Cimento", ch=0.02))
    # Faixa pintada na testeira, com o letreiro (texto no jogo).
    obs.append(cx((13.0, 0.06, 1.15), (0, f + 0.42, h - 0.55), "Pintada", VERDE, 0.01))
    # Pilhas de saca e paletes lá dentro.
    for x, y, q in ((-9.5, -4.2, 4), (-7.6, -4.4, 3), (-9.4, -2.0, 3), (3.4, -4.6, 4), (5.4, -4.6, 5), (8.8, -3.6, 3)):
        obs.append(cx((1.5, 1.2, 0.13), (x, y, 0.17), "Tabua", MADEIRA, 0.01))
        for k in range(q):
            for s in (-1, 1):
                obs.append(cor(finalizar(caixa((0.62, 1.05, 0.2), (x + s * 0.34 + random.uniform(-0.03, 0.03), y + random.uniform(-0.03, 0.03), 0.34 + k * 0.2), "Juta", 0.08, 3), None), (1, 1, 1)))
        solido((1.5, 1.2, 0.2 + q * 0.2), (x, y, 0.2 + q * 0.1))
    for x in (-5, 0, 5):
        luz((x, f - 1.0, h - 0.7), 14.0)
        obs.append(cor(cilindro(0.05, 0.12, (x, f - 1.0, h - 0.4), "Lampada", "Z", 16, 0.02), (1, 1, 1)))
    return obs


def capela():
    """Capela caiada, com torre sineira no meio da fachada."""
    lx, f, t, h = 6.2, 5.6, -5.6, 4.2
    j = lambda p: (p, 0.75, 1.6, 1.5, "janela")
    # Cumeeira ao longo do comprimento: monta deitada e gira.
    antes = len(caixas)
    L = f - t
    obs = parede((L / 2, lx / 2), (-L / 2, lx / 2), h, 0.28, [j(2.6), j(5.6), j(8.6)], barrado=AZUL, h_barra=0.7)
    obs += parede((-L / 2, lx / 2), (-L / 2, -lx / 2), h, 0.28, barrado=AZUL, h_barra=0.7)
    obs += parede((-L / 2, -lx / 2), (L / 2, -lx / 2), h, 0.28, [j(2.6), j(5.6), j(8.6)], barrado=AZUL, h_barra=0.7)
    tel, topo = duas_aguas(L, lx / 2, -lx / 2, h, 0.62, beiral=0.35, lateral=0.12)
    obs += tel + oitao(L, lx / 2, -lx / 2, h, topo, esp=0.28)
    girar(obs, math.pi / 2)
    for c in caixas[antes:]:
        x, z = c[0][0], c[0][2]
        c[0][0], c[0][2], c[2] = z, -x, c[2] + 90
    obs += parede((lx / 2, f), (-lx / 2, f), h, 0.30, [(lx / 2, 1.5, 0.14, 2.6, "porta")], barrado=AZUL, h_barra=0.7)
    # Cunhais e cornija azuis.
    for s in (-1, 1):
        obs.append(cx((0.34, 0.34, h + 0.6), (s * lx / 2, f + 0.02, (h - 0.6) / 2), "Reboco", AZUL, 0.02))
    obs.append(cx((lx + 0.5, 0.44, 0.14), (0, f + 0.02, h), "Reboco", AZUL, 0.03))
    # Torre.
    obs.append(cx((2.2, 2.0, 3.2), (0, f - 0.85, h + 1.55), "Reboco", PAREDE, 0.015))
    solido((2.2, 2.0, 3.2), (0, f - 0.85, h + 1.55))
    r = cor(torno([(0, 0.30), (0.03, 0.42), (0.10, 0.42), (0.12, 0.30)], "Reboco", 32), AZUL)
    r.rotation_euler, r.location = (0, 0, math.pi / 2), (0, f + 0.14, h + 0.95)
    vd = cor(cilindro(0.31, 0.02, (0, f + 0.19, h + 0.95), "Janela", "Y", 28, 0), (1, 1, 1))
    obs += [r, vd]
    zc = h + 3.15
    obs.append(cx((2.5, 2.3, 0.14), (0, f - 0.85, zc), "Reboco", AZUL, 0.03))
    for sx in (-1, 1):
        for sy in (-1, 1):
            obs.append(cx((0.34, 0.34, 1.5), (sx * 0.85, f - 0.85 + sy * 0.75, zc + 0.8), "Reboco", PAREDE, 0.015))
    obs.append(cx((2.4, 2.2, 0.14), (0, f - 0.85, zc + 1.6), "Reboco", AZUL, 0.03))
    pir = [(sx * 1.2, f - 0.85 + sy * 1.1, zc + 1.66) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(0, f - 0.85, zc + 3.0)]
    p = malha("pir", pir, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], "TelhaBarro", suave=False)
    lay = p.data.uv_layers.new(name="UVMap")
    for lo in p.data.loops:
        q = p.data.vertices[lo.vertex_index].co
        lay.data[lo.index].uv = ((q.x + q.y) * 4.3, q.z * 2.5)
    obs.append(cor(p, (1, 1, 1)))
    obs += [cx((0.09, 0.09, 1.1), (0, f - 0.85, zc + 3.4), "Ferro", (0.05, 0.05, 0.05), 0.01), cx((0.6, 0.09, 0.09), (0, f - 0.85, zc + 3.6), "Ferro", (0.05, 0.05, 0.05), 0.01)]
    sino = cor(torno([(0.0, 0.05), (0.05, 0.14), (0.28, 0.20), (0.40, 0.29), (0.43, 0.30), (0.42, 0.26)], "Ferro", 28), (0.45, 0.30, 0.10))
    sino.rotation_euler, sino.location = (0, math.pi / 2, 0), (0, f - 0.85, zc + 1.28)
    obs += [sino, cx((1.7, 0.10, 0.12), (0, f - 0.85, zc + 1.36), "Tabua", ESCURA, 0.01)]
    for i in range(3):
        obs.append(cx((3.0 + i * 0.6, 0.5 + i * 0.35, 0.8), (0, f + 0.35 + i * 0.18, -0.28 - i * 0.12), "Cimento", ch=0.02))
    obs += lampada((-1.15, f + 0.15, 2.9)) + lampada((1.15, f + 0.15, 2.9))
    return obs


def posto():
    """Posto de saúde: branco e verde, rampa e varanda de espera."""
    lx, f, t, h = 10.4, 1.7, -3.8, 3.0
    j = lambda p: (p, 1.2, 1.0, 1.2, "janela")
    obs = parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(1.5), (4.0, 1.2, 0.10, 2.15, "porta"), j(6.4), j(8.8)], barrado=VERDE, tinta=VERDE)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(2.7)], barrado=VERDE, tinta=VERDE)
    obs += parede((-lx / 2, t), (lx / 2, t), h, aberturas=[j(2.5), j(7.5)], barrado=VERDE, tinta=VERDE)
    obs += parede((lx / 2, t), (lx / 2, f), h, aberturas=[j(2.7)], barrado=VERDE, tinta=VERDE)
    tel, topo = duas_aguas(lx, f, t, h, 0.42)
    obs += tel + oitao(lx, f, t, h, topo)
    obs.append(cx((lx + 0.2, 2.3, 0.75), (0, f + 1.15, -0.26), "Cimento", ch=0.03))
    solido((lx + 0.2, 2.3, 0.75), (0, f + 1.15, -0.26))
    for i in range(5):
        obs += poste_madeira(-lx / 2 + 0.1 + i * (lx - 0.2) / 4, f + 2.1, 2.35, 0.12, 0.1)
    obs += [cx((lx + 0.3, 0.1, 0.14), (0, f + 2.1, 2.5), "Tabua", MADEIRA, 0.01), agua_telhado(-lx / 2 - 0.3, lx / 2 + 0.3, f + 2.55, 2.5, f + 0.05, 2.98)]
    # Cruz verde de saúde na parede.
    for l, a in ((0.72, 0.24), (0.24, 0.72)):
        obs.append(cx((l, 0.05, a), (-1.9 + 0.75, f + 0.12, 2.05), "Pintada", (0.05, 0.35, 0.16), 0.01))
    obs += lampada((0.55, f + 0.09, 2.55)) + lampada((-3.7, f + 0.09, 2.55))
    for x in (2.4, 3.9):
        obs += [cx((1.3, 0.34, 0.05), (x, f + 0.45, 0.55), "Tabua", MADEIRA, 0.01)] + [cx((0.06, 0.3, 0.42), (x + s * 0.5, f + 0.45, 0.32), "Tabua", MADEIRA, 0.01) for s in (-1, 1)]
    return obs


def paiol():
    lx, f, t, h = 5.4, 2.2, -2.2, 2.4
    obs = []
    for p0, p1 in (((lx / 2, f), (-lx / 2, f)), ((-lx / 2, f), (-lx / 2, t)), ((-lx / 2, t), (lx / 2, t)), ((lx / 2, t), (lx / 2, f))):
        a, b = Vector((*p0, 0)), Vector((*p1, 0))
        comp = (b - a).length
        n, d = round(comp / 0.17), (b - a).normalized()
        frente = p0[1] == f and p1[1] == f
        for i in range(n):
            q = a + d * comp * (i + 0.5) / n
            if frente and abs(q.x - 0.4) < 0.75:
                continue
            k = random.uniform(0.8, 1.1)
            obs.append(cx((comp / n - 0.008 if abs(d.x) > 0.5 else 0.028, 0.028 if abs(d.x) > 0.5 else comp / n - 0.008, h + random.uniform(-0.03, 0.03)),
                          (q.x, q.y, h / 2 + 0.05), "Tabua", tuple(k * m for m in MADEIRA), 0.004))
        m = (a + b) / 2
        solido((comp if abs(d.x) > 0.5 else 0.1, 0.1 if abs(d.x) > 0.5 else comp, h), (m.x, m.y, h / 2))
    for x in (-lx / 2, lx / 2):
        for y in (f, t):
            obs.append(cx((0.16, 0.16, h + 0.7), (x, y, (h - 0.5) / 2), "Tabua", ESCURA, 0.02))
    obs += girar(folha_madeira(1.45, 2.1, MADEIRA, False), math.radians(70), (1.15, f + 0.72, 0.05))
    obs.append(cx((lx - 0.1, f - t - 0.1, 0.5), (0, 0, -0.2), "Tabua", ESCURA, 0))
    tel, topo = duas_aguas(lx, f, t, h, 0.42, beiral=0.6, tipo="zinco")
    obs += tel
    for x in (-lx / 2, lx / 2):
        v = [(x + s * 0.015, y, z) for s in (-1, 1) for y, z in ((f, h), (t, h), (0, topo - 0.1))]
        obs.append(cor(malha("o", v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "Tabua", suave=False), ESCURA))
    return obs


def caixa_dagua():
    obs, H = [], 4.6
    for sx in (-1, 1):
        for sy in (-1, 1):
            obs.append(cx((0.2, 0.2, H + 0.6), (sx * 0.85, sy * 0.85, (H - 0.6) / 2), "Cimento", ch=0.015))
            solido((0.22, 0.22, H), (sx * 0.85, sy * 0.85, H / 2))
    for z in (1.6, 3.1):
        for s in (-1, 1):
            obs += [cx((1.7, 0.12, 0.16), (0, s * 0.85, z), "Cimento", ch=0.012), cx((0.12, 1.7, 0.16), (s * 0.85, 0, z), "Cimento", ch=0.012)]
    obs.append(cx((2.3, 2.3, 0.14), (0, 0, H + 0.05), "Cimento", ch=0.015))
    solido((2.3, 2.3, 1.9), (0, 0, H + 0.95))
    b = cor(torno([(0, 0.0), (0, 0.80), (0.05, 0.86), (1.05, 1.02), (1.10, 1.06), (1.16, 1.06), (1.20, 1.0), (1.42, 0.45), (1.46, 0.0)], "Fibra", 40), (0.06, 0.22, 0.42))
    b.rotation_euler, b.location = (0, -math.pi / 2, 0), (0, 0, H + 0.12)
    obs.append(b)
    for x in (-0.2, 0.2):
        obs.append(cor(tubo([(x, 1.0, 0.0), (x, 1.0, H + 0.4)], 0.018, "Ferro"), (0.3, 0.3, 0.3)))
    for i in range(16):
        obs.append(cor(tubo([(-0.2, 1.0, 0.3 + i * 0.29), (0.2, 1.0, 0.3 + i * 0.29)], 0.012, "Ferro", res=4), (0.3, 0.3, 0.3)))
    obs.append(cor(tubo([(0.4, -0.4, 0), (0.4, -0.4, H)], 0.03, "Pintada"), (0.35, 0.18, 0.1)))
    return obs


def abrigo():
    obs = [cx((3.4, 1.9, 0.5), (0, 0, -0.16), "Cimento", ch=0.03)]
    for x in (-1.5, 1.5):
        obs += poste_madeira(x, 0.75, 2.4) + poste_madeira(x, -0.75, 2.4)
    for i in range(8):
        obs.append(cx((3.1, 0.025, 0.15), (0, -0.80, 0.5 + i * 0.165), "Pintada", (0.55, 0.5, 0.4), 0.004))
    solido((3.2, 0.1, 1.8), (0, -0.8, 0.9))
    obs += [cx((2.7, 0.36, 0.05), (0, -0.5, 0.48), "Tabua", MADEIRA, 0.01)] + [cx((0.3, 0.3, 0.42), (s * 1.0, -0.5, 0.25), "Tijolo", ch=0.01) for s in (-1, 1)]
    obs.append(agua_telhado(-1.9, 1.9, 1.35, 2.42, -1.2, 2.75))
    return obs


def porteira():
    """Porteira de cinco réguas entre dois esteios de aroeira."""
    obs = []
    for x in (-1.95, 1.95):
        obs.append(cor(tora(0.13, 2.3, (x, 0, 0.65)), (0.8, 0.75, 0.7)))
        solido((0.28, 0.28, 1.8), (x, 0, 0.9))
    for i in range(5):
        obs.append(cx((3.55, 0.035, 0.13), (0, 0, 0.32 + i * 0.27), "Tabua", MADEIRA, 0.008))
    for x in (-1.72, 0, 1.72):
        obs.append(cx((0.12, 0.05, 1.35), (x, 0.04, 0.88), "Tabua", MADEIRA, 0.008))
    obs.append(cx((3.7, 0.04, 0.11), (0, 0.045, 0.86), "Tabua", MADEIRA, 0.008, rot=(0, math.radians(-17), 0)))
    solido((3.6, 0.12, 1.5), (0, 0, 0.8))
    return obs


def tora(r, comp, pos, eixo="Z", mat="Mourao"):
    """Tronco roliço, levemente torto."""
    sem = random.random() * 99
    pts = 12
    secs = []
    for i in range(7):
        z = -comp / 2 + comp * i / 6
        dx, dy = 0.10 * r * math.sin(sem + z), 0.10 * r * math.cos(sem * 1.7 + z * 1.2)
        rr = r * (1 + 0.05 * math.sin(sem * 3 + z * 2.3)) * (1.05 - 0.10 * i / 6)
        secs.append([(dx + rr * math.cos(a) * (1 + 0.04 * math.sin(3 * a + sem)), dy + rr * math.sin(a), z) for a in [2 * math.pi * k / pts for k in range(pts)]])
    ob = loft(secs, mat, chanfro=0.01, angulo=60)
    ob.rotation_euler = {"Z": (0, 0, 0), "X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0)}[eixo]
    ob.location = pos
    return ob


def ponte():
    """Ponte de madeira: cavaletes de tora, longarinas, pranchões atravessados e trilhos de rodagem."""
    L, W, obs = 29.0, 4.7, []
    for x in (-1.55, -0.5, 0.5, 1.55):
        for k in range(4):
            obs.append(cor(tora(0.21, L / 4 + 0.5, (x, -L / 2 + L * (k + 0.5) / 4, -0.42), "Y"), (0.75, 0.7, 0.66)))
    n = round(L / 0.27)
    for i in range(n):
        k = random.uniform(0.72, 1.12)
        obs.append(cx((W + random.uniform(-0.14, 0.14), L / n - random.uniform(0.008, 0.03), 0.10), (random.uniform(-0.05, 0.05), -L / 2 + L * (i + 0.5) / n, -0.13 + random.uniform(-0.008, 0.004)),
                      "Tabua", tuple(k * m for m in (0.95, 0.82, 0.70)), 0.012, rot=(random.uniform(-0.01, 0.01), 0, random.uniform(-0.006, 0.006))))
    # Trilhos: duas fileiras de prancha por onde o pneu passa.
    for x in (-1.15, -0.78, 0.78, 1.15):
        y = -L / 2
        while y < L / 2 - 0.1:
            c = min(random.uniform(3.2, 4.6), L / 2 - y)
            k = random.uniform(0.62, 0.9)
            obs.append(cx((0.345, c - 0.015, 0.07), (x, y + c / 2, -0.045), "Tabua", (k, k * 0.88, k * 0.78), 0.012))
            y += c
    for y in (-10.2, -4.6, 0.8, 6.2, 11.0):
        for x, inc in ((-1.95, 0.10), (-0.65, 0.0), (0.65, 0.0), (1.95, -0.10)):
            t = tora(0.18, 5.6, (x - inc * 2.0, y, -3.4))
            t.rotation_euler = (0, inc, 0)
            obs.append(cor(t, (0.6, 0.58, 0.55)))
        obs.append(cor(tora(0.20, 5.0, (0, y, -0.80), "X"), (0.7, 0.66, 0.62)))
        for s in (-1, 1):
            obs.append(cx((4.6, 0.07, 0.2), (0, y + s * 0.2, -2.0), "Tabua", ESCURA, 0.012, rot=(0, s * 0.42, 0)))
        solido((4.8, 0.5, 5.0), (0, y, -3.6))
    for s in (-1, 1):
        x = s * (W / 2 - 0.08)
        obs.append(cor(tora(0.12, L, (x, 0, 0.05), "Y"), (0.8, 0.74, 0.68)))
        solido((0.26, L, 0.30), (x, 0, 0.05))
        for i in range(11):
            y = -L / 2 + 0.5 + (L - 1.0) * i / 10
            obs.append(cx((0.12, 0.12, 1.25), (x + s * 0.12, y, 0.42), "Tabua", MADEIRA, 0.012))
        for z in (0.60, 0.98):
            for i in range(5):
                obs.append(cx((0.045, L / 5 + 0.1, 0.13), (x + s * 0.04, -L / 2 + L * (i + 0.5) / 5, z + random.uniform(-0.015, 0.015)), "Tabua", MADEIRA, 0.01, rot=(random.uniform(-0.004, 0.004), 0, 0)))
        solido((0.16, L, 1.1), (x + s * 0.1, 0, 0.5))
    # Encontros de pedra nas margens.
    for s in (-1, 1):
        obs.append(cx((W + 0.8, 1.1, 3.0), (0, s * (L / 2 + 0.42), -1.62), "Cimento", (0.8, 0.76, 0.7), 0.05))
    solido((W, L + 2.6, 0.5), (0, 0, -0.26))
    return obs


def placa():
    obs = []
    for x in (-0.72, 0.72):
        obs.append(cx((0.10, 0.10, 2.5), (x, 0, 0.75), "Tabua", MADEIRA, 0.012))
        solido((0.12, 0.12, 2.0), (x, 0, 1.0))
    for i in range(3):
        k = random.uniform(0.9, 1.05)
        obs.append(cx((1.95 + random.uniform(-0.05, 0.05), 0.035, 0.265), (random.uniform(-0.02, 0.02), 0.07, 1.22 + i * 0.27), "Pintada", tuple(k * c for c in (0.80, 0.74, 0.60)), 0.01))
    obs.append(cx((2.2, 0.34, 0.03), (0, 0.04, 2.08), "Tabua", ESCURA, 0.008, rot=(0.12, 0, 0)))
    return obs


def poste():
    """Poste de luz de madeira, com cruzeta, isoladores e luminária."""
    obs = [cor(tora(0.13, 8.6, (0, 0, 3.6)), (0.62, 0.55, 0.48))]
    # Cruzeta atravessada à estrada, do mesmo lado do braço da luminária.
    cruz = [cx((1.9, 0.11, 0.11), (0, 0.13, 7.35), "Tabua", ESCURA, 0.012)]
    solido((0.28, 0.28, 7.6), (0, 0, 3.8))
    for s in (-1, 1):
        cruz.append(cx((0.9, 0.04, 0.05), (s * 0.4, 0.17, 7.05), "Ferro", (0.25, 0.25, 0.25), 0.006, rot=(0, s * 0.72, 0)))
    for x in (-0.82, -0.3, 0.3, 0.82):
        i = cor(torno([(0, 0.02), (0.02, 0.045), (0.05, 0.03), (0.07, 0.05), (0.11, 0.035), (0.14, 0.0)], "Fibra", 16), (0.55, 0.5, 0.42))
        i.rotation_euler, i.location = (0, -math.pi / 2, 0), (x, 0.13, 7.40)
        cruz.append(i)
    obs += girar(cruz, math.pi / 2)
    obs.append(cor(tubo([(0, -0.1, 6.1), (0, -0.7, 6.45), (0, -1.35, 6.45)], 0.025, "Ferro"), (0.35, 0.35, 0.35)))
    p = cor(torno([(0, 0.05), (0.05, 0.08), (0.14, 0.21), (0.15, 0.22)], "Pintada", 28), (0.5, 0.5, 0.46))
    p.rotation_euler, p.location = (0, math.pi / 2, 0), (0, -1.42, 6.48)
    b = cor(torno([(-0.09, 0.0), (-0.07, 0.04), (0.0, 0.07), (0.06, 0.04)], "Lampada", 18), (1, 1, 1))
    b.rotation_euler, b.location = (0, math.pi / 2, 0), (0, -1.42, 6.36)
    luz((0, -1.42, 6.25), 17.0)
    return obs + [p, b]


def mourao():
    return [cor(tora(0.075, 1.95, (0, 0, 0.55)), (0.75, 0.7, 0.64))]


# ------------------------------------------------------------------ oficina e abastecimento
PRETO, CREME, FERRUGEM = (0.02, 0.02, 0.02), (0.74, 0.66, 0.46), (0.22, 0.09, 0.04)


def pneu_velho(pos, r=0.5, larg=0.28, eixo="Z", c=PRETO):
    """Pneu de borracharia, com sulcos rasos."""
    m = larg / 2
    perfil = [(-m, r * 0.56), (-m - 0.01, r * 0.70), (-m, r * 0.90), (-m * 0.72, r * 0.985)]
    for k in (-0.36, 0, 0.36):
        perfil += [(m * k - 0.022, r), (m * k - 0.012, r - 0.018), (m * k + 0.012, r - 0.018), (m * k + 0.022, r)]
    perfil += [(m * 0.72, r * 0.985), (m, r * 0.90), (m + 0.01, r * 0.70), (m, r * 0.56), (m * 0.8, r * 0.60), (-m * 0.8, r * 0.60), (-m, r * 0.56)]
    ob = cor(torno(perfil, "Ferro", 36, angulo=40), c)
    ob.rotation_euler = {"X": (0, 0, 0), "Y": (0, 0, math.pi / 2), "Z": (0, math.pi / 2, 0)}[eixo]
    ob.location = pos
    return ob


def pilha_pneus(x, y, n, r=0.5):
    solido((r * 1.8, r * 1.8, n * 0.29), (x, y, n * 0.145))
    return [pneu_velho((x + random.uniform(-0.03, 0.03), y + random.uniform(-0.03, 0.03), 0.15 + i * 0.29), r) for i in range(n)]


def tambor(x, y, c, z=0.0):
    solido((0.58, 0.58, 0.88), (x, y, z + 0.44))
    p = [(0.0, 0.02), (0.0, 0.27), (0.01, 0.29), (0.28, 0.285), (0.295, 0.298), (0.31, 0.285), (0.57, 0.285), (0.585, 0.298), (0.60, 0.285), (0.87, 0.29), (0.88, 0.27), (0.86, 0.262), (0.86, 0.02)]
    ob = cor(torno(p, "Ferro", 32, angulo=40), c)
    ob.rotation_euler, ob.location = (0, -math.pi / 2, 0), (x, y, z)
    return ob


def bomba_antiga(x, y, z, c=VERMELHO):
    """Bomba de mostrador redondo, com globo aceso em cima. Atende pelos dois lados."""
    solido((0.66, 0.50, 1.7), (x, y, z + 0.85))
    obs = [cx((0.72, 0.56, 0.10), (x, y, z + 0.05), "Cimento", ch=0.02)]

    def corpo(secs, c_):
        return cor(loft([[(x + u, y + w, z + a) for u, w in ret_redondo(l, p, 0.09, 5)] for a, l, p in secs], "Reboco", angulo=40), c_)
    obs.append(corpo([(0.10, 0.60, 0.44), (0.12, 0.62, 0.46), (0.98, 0.60, 0.44), (1.00, 0.58, 0.42)], c))
    obs.append(corpo([(1.00, 0.585, 0.425), (1.40, 0.565, 0.41), (1.52, 0.50, 0.37), (1.58, 0.36, 0.28)], CREME))
    for s in (-1, 1):
        d = [cor(cilindro(0.165, 0.03, (x, y + s * 0.205, z + 1.24), "Reboco", "Y", 36, 0.006), (0.92, 0.90, 0.84))]
        aro_ = cor(torno([(0, 0.160), (s * 0.016, 0.164), (s * 0.020, 0.176), (s * 0.010, 0.190), (0, 0.192)], "Ferro", 40), (0.6, 0.6, 0.6))
        aro_.rotation_euler, aro_.location = (0, 0, math.pi / 2), (x, y + s * 0.212, z + 1.24)
        d.append(aro_)
        for i in range(12):
            a = math.tau * i / 12
            d.append(cx((0.010, 0.004, 0.030), (x + math.sin(a) * 0.135, y + s * 0.221, z + 1.24 + math.cos(a) * 0.135), "Ferro", PRETO, 0, rot=(0, a, 0)))
        d.append(cx((0.012, 0.004, 0.13), (x + 0.035, y + s * 0.223, z + 1.28), "Ferro", VERMELHO, 0, rot=(0, 0.75, 0)))
        d.append(cx((0.34, 0.012, 0.15), (x, y + s * 0.222, z + 0.78), "Reboco", CREME, 0.004))
        for k in range(5):
            d.append(cx((0.36, 0.010, 0.012), (x, y + s * 0.226, z + 0.28 + k * 0.05), "Ferro", (0.6, 0.6, 0.6), 0.003))
        obs += d
    for s in (-1, 1):  # mangueira e bico, um de cada lado
        q = x + s * 0.30
        obs.append(cor(tubo([(q, y, z + 0.92), (q + s * 0.14, y, z + 0.86), (q + s * 0.22, y + s * 0.02, z + 0.45), (q + s * 0.16, y + s * 0.06, z + 0.20), (q + s * 0.09, y + s * 0.10, z + 0.55), (q + s * 0.07, y + s * 0.10, z + 1.02)], 0.019, "Ferro", res=12), PRETO))
        obs.append(cor(tubo([(q + s * 0.07, y + s * 0.10, z + 1.00), (q + s * 0.07, y + s * 0.10, z + 1.13), (q + s * 0.02, y + s * 0.10, z + 1.20)], 0.024, "Ferro", res=12), (0.55, 0.55, 0.55)))
        obs.append(cx((0.05, 0.13, 0.08), (q + s * 0.02, y + s * 0.06, z + 1.02), "Ferro", (0.3, 0.3, 0.3), 0.01))
    obs.append(cor(cilindro(0.055, 0.12, (x, y, z + 1.62), "Ferro", "Z", 24, 0.006), (0.6, 0.6, 0.6)))
    g = cor(torno([(0.0, 0.05), (0.03, 0.11), (0.10, 0.165), (0.18, 0.18), (0.26, 0.165), (0.33, 0.11), (0.36, 0.02)], "Lampada", 28, angulo=60), (1, 1, 1))
    g.rotation_euler, g.location = (0, -math.pi / 2, 0), (x, y, z + 1.66)
    obs.append(g)
    luz((x, y, z + 1.85), 5.0)
    return obs


def laje(lx, ly, pos, esp, c, r=0.5):
    x, y, z = pos
    return cor(loft([[(x + u, y + w, z + a) for u, w in ret_redondo(lx, ly, r, 8)] for a in (-esp / 2, esp / 2)], "Reboco", chanfro=0.02, angulo=40), c)


def vereda():
    """Posto de combustível dos anos 50: marquise de cantos redondos, ilha com duas bombas e lojinha."""
    obs = []
    # Ilha
    obs.append(cor(loft([[(u, 2.5 + w, a) for u, w in ret_redondo(8.6, 1.2, 0.58, 8)] for a in (-0.4, 0.16)], "Cimento", chanfro=0.03, angulo=40), (1, 1, 1)))
    solido((8.4, 1.1, 0.4), (0, 2.5, -0.04))
    for s in (-1, 1):
        obs += bomba_antiga(s * 1.35, 2.5, 0.16, VERMELHO if s < 0 else AZUL)
        obs.append(cor(cilindro(0.17, 4.9, (s * 3.3, 2.5, 2.4), "Reboco", "Z", 32, 0.01), CREME))
        obs.append(cor(cilindro(0.178, 0.9, (s * 3.3, 2.5, 0.60), "Reboco", "Z", 32, 0.01), AZUL))
        solido((0.34, 0.34, 4.8), (s * 3.3, 2.5, 2.4))
        obs.append(tambor(s * 2.45, 2.5, (AMARELO, AZUL)[s > 0], 0.16))
    # Marquise
    obs += [laje(11.6, 8.4, (0, 2.5, 4.98), 0.30, CREME, 1.2), laje(11.72, 8.52, (0, 2.5, 5.05), 0.09, AZUL, 1.26), laje(11.2, 8.0, (0, 2.5, 5.16), 0.12, CREME, 1.1)]
    solido((11.4, 8.2, 0.4), (0, 2.5, 5.0))
    obs.append(cx((5.4, 0.12, 0.84), (0, 6.55, 5.50), "Reboco", VERMELHO, 0.03, seg=2))
    for x in (-2.2, 2.2):
        obs.append(cx((0.07, 0.07, 0.6), (x, 6.45, 5.3), "Ferro", PRETO))
    for x in (-3.8, 0, 3.8):
        for y in (0.6, 4.6):
            obs.append(cor(cilindro(0.16, 0.05, (x, y, 4.81), "Lampada", "Z", 24, 0.01), (1, 1, 1)))
    for x in (-3.4, 3.4):
        luz((x, 2.6, 4.5), 11.0)
    # Lojinha
    lx, f, t, h = 8.4, -3.2, -6.4, 3.0
    j = lambda p, l=1.5: (p, l, 0.95, 1.25, "janela")
    obs += parede((lx / 2, f), (-lx / 2, f), h, aberturas=[j(1.6), (4.1, 1.05, 0.10, 2.15, "porta"), j(6.6)], barrado=AZUL, tinta=AZUL)
    obs += parede((-lx / 2, f), (-lx / 2, t), h, aberturas=[j(1.6, 1.0)], barrado=AZUL, tinta=AZUL)
    obs += parede((-lx / 2, t), (lx / 2, t), h, barrado=AZUL)
    obs += parede((lx / 2, t), (lx / 2, f), h, barrado=AZUL)
    obs += [laje(lx + 1.3, f - t + 1.6, (0, (f + t) / 2 + 0.25, h + 0.10), 0.24, CREME, 0.55), laje(lx + 1.4, f - t + 1.7, (0, (f + t) / 2 + 0.25, h + 0.14), 0.07, AZUL, 0.6)]
    obs.append(cx((lx + 0.6, 1.3, 0.6), (0, f + 0.55, -0.2), "Cimento", ch=0.03))
    solido((lx + 0.6, 1.3, 0.6), (0, f + 0.55, -0.2))
    obs += lampada((-0.95, f + 0.09, 2.65))
    # Prateleira de óleo, latas e calibrador
    for z in (0.35, 0.72, 1.09):
        obs.append(cx((1.1, 0.32, 0.03), (3.35, f + 0.30, z), "Ferro", (0.5, 0.5, 0.5), 0.004))
        for i in range(6):
            obs.append(cor(cilindro(0.065, 0.22, (2.92 + i * 0.17, f + 0.30, z + 0.125), "Ferro", "Z", 16, 0.008), random.choice((VERMELHO, AZUL, AMARELO, CREME))))
    for x in (2.82, 3.88):
        obs.append(cx((0.03, 0.30, 1.35), (x, f + 0.30, 0.78), "Ferro", (0.5, 0.5, 0.5), 0.004))
    obs += pilha_pneus(5.2, -3.9, 4, 0.48) + pilha_pneus(5.3, -5.0, 3, 0.52)
    obs.append(cx((0.34, 0.26, 1.25), (-5.0, -3.4, 0.62), "Reboco", VERMELHO, 0.04, seg=3))
    obs.append(cor(cilindro(0.12, 0.03, (-5.0, -3.265, 1.02), "Reboco", "Y", 28, 0.005), (0.9, 0.9, 0.85)))
    obs.append(cor(tubo([(-5.17, -3.4, 0.8), (-5.40, -3.38, 0.5), (-5.34, -3.35, 0.15), (-5.22, -3.33, 0.5), (-5.2, -3.32, 0.95)], 0.014, "Ferro"), PRETO))
    solido((0.4, 0.3, 1.25), (-5.0, -3.4, 0.62))
    # Totem do preço
    x, y = -7.7, 6.6
    for s in (-1, 1):
        obs.append(cor(cilindro(0.055, 4.9, (x + s * 0.62, y, 2.2), "Ferro", "Z", 20, 0.006), (0.6, 0.6, 0.6)))
    obs.append(cx((1.75, 0.16, 1.05), (x, y, 4.15), "Reboco", VERMELHO, 0.05, seg=3))
    obs.append(cx((1.75, 0.13, 1.10), (x, y, 3.02), "Reboco", CREME, 0.04, seg=3))
    solido((1.5, 0.2, 5.0), (x, y, 2.4))
    luz((x, y + 0.9, 4.4), 4.0)
    return obs


def bomba():
    """Bomba avulsa da vila, com cobertinha de zinco."""
    obs = [cx((2.6, 1.7, 0.6), (0, 0, -0.18), "Cimento", ch=0.03)]
    solido((2.6, 1.7, 0.6), (0, 0, -0.18))
    obs += bomba_antiga(0.15, 0.25, 0.12, VERDE)
    for x in (-1.1, 1.1):
        obs += poste_madeira(x, -0.6, 2.9, 0.11, 0.05)
    obs.append(agua_telhado(-1.5, 1.5, 1.15, 2.62, -0.85, 2.98, "zinco"))
    for x in (-1.1, 1.1):
        obs.append(cx((0.07, 1.9, 0.09), (x, 0.12, 2.68), "Tabua", MADEIRA, 0.008, rot=(-0.18, 0, 0)))
    obs.append(cx((1.7, 0.05, 0.42), (0, 1.12, 2.42), "Pintada", BRANCO, 0.008))
    obs.append(tambor(-0.85, -0.25, AMARELO, 0.12))
    obs += lata(0.95, -0.3, 0.12)
    return obs


def oficina():
    """Oficina de beira de estrada: dois vãos altos, onde entra caminhão, e o escritório do lado."""
    lx, f, t, h = 16.4, 4.5, -4.5, 5.3
    div = 2.7
    obs = [cx((lx + 0.8, f - t + 0.8, 0.9), (0, 0, -0.42), "Cimento", ch=0.03)]
    solido((lx + 0.8, f - t + 0.8, 0.9), (0, 0, -0.42))
    ZN = (0.86, 0.90, 0.94)
    # Paredes: tijolo até meia altura e zinco em cima, como no galpão
    for (x0, y0), (x1, y1) in (((-lx / 2, t), (lx / 2, t)), ((-lx / 2, t), (-lx / 2, f)), ((lx / 2, t), (lx / 2, f))):
        compr = math.hypot(x1 - x0, y1 - y0)
        deitada = y0 == y1
        c = ((x0 + x1) / 2, (y0 + y1) / 2)
        tam = lambda e, a: (compr, e, a) if deitada else (e, compr, a)
        obs.append(cx(tam(0.16, 2.0), (*c, 1.0), "Tijolo", ch=0))
        obs.append(cx(tam(0.04, h - 2.0), (*c, 2.0 + (h - 2.0) / 2), "Zinco", ZN, 0))
        solido(tam(0.2, h), (*c, h / 2))
    for x in (-lx / 2, (-lx / 2 + div) / 2, div):
        obs.append(cx((0.34, 0.34, h + 0.3), (x, f, (h - 0.3) / 2), "Cimento", ch=0.02))
        obs.append(cx((0.36, 0.36, 1.1), (x, f, 0.55), "Reboco", AMARELO, 0.02))
        solido((0.36, 0.36, h), (x, f, h / 2))
        obs.append(cx((0.12, f - t, 0.22), (x, 0, h - 0.10), "Tabua", ESCURA, 0.012))
    # Testeira com o letreiro
    obs.append(cx((lx + 0.2, 0.10, 0.98), (0, f + 0.20, h - 0.42), "Pintada", AZUL, 0.012))
    obs.append(cx((lx + 0.3, 0.13, 0.07), (0, f + 0.21, h + 0.08), "Pintada", CREME, 0.01))
    obs.append(cx((lx + 0.3, 0.13, 0.07), (0, f + 0.21, h - 0.92), "Pintada", CREME, 0.01))
    # Escritório e almoxarifado
    obs += parede((lx / 2, f), (div, f), h - 0.9, aberturas=[(1.6, 1.5, 0.95, 1.2, "janela"), (4.1, 1.0, 0.08, 2.15, "porta")], barrado=AZUL, tinta=VERMELHO)
    obs += parede((div, f), (div, t), h - 0.9, barrado=AZUL)
    obs += lampada((5.4, f + 0.09, 2.75))
    tel, topo = duas_aguas(lx, f, t, h, 0.30, beiral=0.9, tipo="zinco", lateral=0.6)
    obs += tel
    for x in (-lx / 2, lx / 2):
        v = [(x + s * 0.015, y, z) for s in (-1, 1) for y, z in ((f, h), (t, h), (0, topo - 0.12))]
        obs.append(cor(malha("o", v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "Zinco", suave=False), ZN))
    # Bancada no fundo, com morsa e painel de ferramentas
    obs.append(cx((5.6, 0.75, 0.07), (-4.9, t + 0.55, 0.92), "Tabua", ESCURA, 0.01))
    solido((5.6, 0.75, 0.95), (-4.9, t + 0.55, 0.47))
    for x in (-7.5, -4.9, -2.3):
        obs.append(cx((0.10, 0.65, 0.88), (x, t + 0.55, 0.45), "Tabua", MADEIRA, 0.01))
    obs.append(cx((5.4, 0.55, 0.04), (-4.9, t + 0.55, 0.30), "Tabua", MADEIRA, 0.008))
    obs += [cx((0.16, 0.30, 0.10), (-6.7, t + 0.72, 1.01), "Ferro", AZUL, 0.02, seg=2), cx((0.18, 0.05, 0.12), (-6.7, t + 0.90, 1.10), "Ferro", AZUL, 0.01)]
    obs.append(cor(cilindro(0.012, 0.26, (-6.7, t + 1.02, 1.04), "Ferro", "X", 10, 0.002), (0.6, 0.6, 0.6)))
    obs.append(cx((4.4, 0.03, 1.15), (-4.9, t + 0.12, 1.95), "Pintada", VERDE, 0.006))
    for i in range(16):  # chaves, em escadinha
        x, l = -6.85 + i * 0.24, 0.46 - (i % 8) * 0.035
        z = 2.22 if i < 8 else 1.72
        obs.append(cx((0.028, 0.014, l), (x if i < 8 else x - 1.0, t + 0.145, z), "Ferro", (0.55, 0.55, 0.56), 0.004))
        for s in (-1, 1):
            obs.append(cor(cilindro(0.034, 0.016, (x if i < 8 else x - 1.0, t + 0.145, z + s * l / 2), "Ferro", "Y", 12, 0.003), (0.55, 0.55, 0.56)))
    for i in range(4):  # serrote, martelos
        obs.append(cx((0.03, 0.02, 0.32), (-3.55 + i * 0.2, t + 0.15, 1.72), "Tabua", MADEIRA, 0.006))
        obs.append(cx((0.13, 0.04, 0.045), (-3.55 + i * 0.2, t + 0.155, 1.88), "Ferro", (0.3, 0.3, 0.3), 0.008))
    for i in range(7):
        obs.append(cor(cilindro(random.uniform(0.05, 0.10), random.uniform(0.12, 0.26), (-5.8 + i * 0.42, t + random.uniform(0.35, 0.6), 1.07), "Ferro", "Z", 16, 0.006), random.choice((VERMELHO, AZUL, AMARELO, CREME, FERRUGEM))))
    # Carrinho de ferramentas
    obs.append(cx((0.75, 0.48, 0.80), (1.7, t + 0.75, 0.52), "Reboco", VERMELHO, 0.025, seg=2))
    solido((0.75, 0.48, 0.9), (1.7, t + 0.75, 0.45))
    for i in range(5):
        obs.append(cx((0.68, 0.02, 0.012), (1.7, t + 1.0, 0.24 + i * 0.145), "Ferro", (0.6, 0.6, 0.6), 0.003))
    # Motor pendurado na girafa
    x, y = 0.9, -1.4
    obs.append(cor(tubo([(x, y - 1.5, 0.08), (x, y - 1.5, 2.1), (x, y - 1.3, 2.3), (x, y + 0.25, 2.55)], 0.055, "Ferro", suave=False, res=12), AMARELO))
    for s in (-1, 1):
        obs.append(cor(tubo([(x, y - 1.5, 0.10), (x + s * 0.55, y + 0.5, 0.10)], 0.045, "Ferro", suave=False, res=12), AMARELO))
    obs.append(cor(tubo([(x, y - 1.5, 0.9), (x, y - 0.6, 2.40)], 0.035, "Ferro", suave=False), (0.5, 0.5, 0.5)))
    obs.append(cor(tubo([(x, y + 0.2, 2.52), (x, y + 0.2, 1.72)], 0.012, "Ferro", suave=False), (0.4, 0.4, 0.4)))
    obs += [cx((0.42, 0.80, 0.42), (x, y + 0.2, 1.28), "Ferro", FERRUGEM, 0.05, seg=3), cx((0.26, 0.74, 0.16), (x, y + 0.2, 1.58), "Ferro", (0.3, 0.3, 0.3), 0.03, seg=2), cx((0.30, 0.66, 0.16), (x, y + 0.2, 1.02), "Ferro", PRETO, 0.05, seg=2)]
    obs.append(cor(cilindro(0.20, 0.06, (x, y + 0.65, 1.22), "Ferro", "Y", 28, 0.01), (0.4, 0.4, 0.4)))
    for i in range(4):
        obs.append(cor(cilindro(0.035, 0.10, (x + 0.24, y - 0.05 + i * 0.17, 1.40), "Ferro", "X", 14, 0.006), FERRUGEM))
    solido((0.9, 2.2, 2.0), (x, y - 0.4, 1.0))
    # Compressor
    x, y = -7.4, 0.4
    obs += [cor(cilindro(0.24, 1.15, (x, y, 0.52), "Ferro", "Y", 28, 0.05), VERMELHO), cx((0.26, 0.36, 0.30), (x, y - 0.2, 0.92), "Ferro", PRETO, 0.03), cor(cilindro(0.19, 0.05, (x + 0.16, y - 0.2, 0.95), "Ferro", "X", 24, 0.008), (0.4, 0.4, 0.4)), cor(cilindro(0.12, 0.30, (x, y + 0.28, 0.88), "Ferro", "Y", 20, 0.02), AZUL)]
    for s in (-1, 1):
        obs.append(cor(cilindro(0.11, 0.05, (x + 0.2, y + s * 0.42, 0.13), "Ferro", "X", 20, 0.01), PRETO))
    solido((0.6, 1.2, 1.1), (x, y, 0.55))
    # Faixas da vala e manchas ficam no piso: tinta gasta, sem relevo
    for vao in (-5.45, 0.0):
        for s in (-1, 1):
            obs.append(cx((0.10, 6.6, 0.012), (vao + s * 1.55, 0.9, 0.034), "Pintada", AMARELO, 0))
    # Do lado de fora: pneus, tambores e o pneu pintado que faz de placa
    obs += pilha_pneus(8.95, 3.6, 5) + pilha_pneus(8.95, 2.5, 3, 0.56) + pilha_pneus(-8.95, 3.4, 4, 0.52)
    obs += [tambor(-8.9, 2.4, AZUL), tambor(-8.9, 1.7, FERRUGEM), tambor(8.9, 1.5, AMARELO)]
    for i in range(3):
        obs.append(pneu_velho((-9.05, -0.2 - i * 0.55, 0.48), 0.50, 0.24, "Y"))
    x, y = 9.6, 8.6
    obs.append(cor(cilindro(0.07, 4.2, (x, y, 1.8), "Ferro", "Z", 20, 0.006), (0.7, 0.7, 0.7)))
    solido((0.2, 0.2, 4.0), (x, y, 2.0))
    obs.append(pneu_velho((x, y, 4.35), 0.62, 0.30, "Y", CREME))
    obs.append(cx((1.9, 0.07, 0.46), (x, y, 3.35), "Pintada", AMARELO, 0.01))
    for vao in (-5.45, 0.0):
        for y in (-1.8, 1.8):
            obs.append(cx((0.14, 1.25, 0.07), (vao, y, h - 0.42), "Ferro", (0.85, 0.85, 0.85), 0.01))
            obs.append(cor(cilindro(0.022, 1.15, (vao, y, h - 0.49), "Lampada", "Y", 12, 0.004), (1, 1, 1)))
        luz((vao, 0.4, h - 0.9), 11.0)
    return obs


FAZER = [casa_a, casa_b, casa_c, venda, escritorio, galpao, capela, posto, paiol, caixa_dagua, abrigo, porteira, ponte, placa, poste, mourao, vereda, bomba, oficina]
exec(compile((Path(__file__).resolve().parent / "construcoes_serra.py").read_text(), "construcoes_serra.py", "exec"))
so = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
saida = {}
for k, faz in enumerate(FAZER):
    if so and faz.__name__ not in so:
        continue
    random.seed(100 + k)
    caixas, luzes = [], []
    ob = juntar(faz.__name__, faz())
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    saida[faz.__name__] = dict(caixas=caixas, luzes=luzes)
    print("CONSTRUCAO", ob.name, [round(d, 2) for d in ob.dimensions], "faces", sum(len(p.vertices) - 2 for p in ob.data.polygons), "caixas", len(caixas))
if not so:
    (RAIZ / "assets/modelos/construcoes.json").write_text(json.dumps(saida))
    bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos/construcoes.glb"), export_apply=True, export_yup=True)
