#!/usr/bin/env python3
"""Gera o Vale do Barreiro: relevo, rio, estradas, mata, vilarejo e tudo que tem lugar no mapa.

Uso: python3 ferramentas/gerar_vale.py [previa.png]
Saída em ferramentas/.cache/vale/ (entra no mapa grande por gerar_serra.py) (mapas comprimidos com zlib):
  altura.r32z      float32, metros, linha = z, coluna = x
  controle.rgbaz   R piso duro, G lama (também é a profundidade), B pedra, A grama; resto = terra
  extra.rgbaz      metade da resolução: R folhiço de mata, G plantas baixas, B calçamento, A encharcado
  rasteiras.binz   plantas baixas, no formato do buffer do MultiMesh
  pista.json       dimensões, pontos, pedras, árvores, construções, cercas, postes, ancoragens

Norte = -Z, leste = +X. A cooperativa fica a sudoeste, o vilarejo a leste do rio, a capela no
morro a noroeste e o posto de saúde no fundo da mata, a sudeste."""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter

from relevo import Caminho, Grade, previa, suave

LADO, CELULA, SEMENTE = 2048, 0.25, 11
NIVEL_AGUA = 0.0
SAIDA = Path(__file__).resolve().parent / ".cache/vale"
grade = Grade(LADO, CELULA, SEMENTE)
rng, X, Z = grade.rng, grade.X, grade.Z
grossa = Grade(LADO // 4, CELULA * 4, SEMENTE + 1)


def largo(escala, oitavas=4):
    """Ruído de escala grande: calculado a 1 m e ampliado, que é rápido e dá no mesmo."""
    g = grossa.ruido(escala, oitavas)
    i = np.clip((np.arange(LADO) + 0.5) / 4 - 0.5, 0, LADO // 4 - 1.001)
    a, f = i.astype(int), (i % 1).astype("f4")
    g = g[a] * (1 - f[:, None]) + g[a + 1] * f[:, None]
    return g[:, a] * (1 - f) + g[:, a + 1] * f


def morro(x, z, alt, raio, estica=1.0):
    return alt * np.exp(-(((X - x) / raio) ** 2 + ((Z - z) / (raio * estica)) ** 2))


def caixa(x, z, rumo, lx, lz):
    """Distância com sinal até um retângulo girado (negativa dentro)."""
    a = np.radians(rumo)
    dx, dz = X - x, Z - z
    u, v = dx * np.cos(a) - dz * np.sin(a), dx * np.sin(a) + dz * np.cos(a)
    qx, qz = np.abs(u) - lx / 2, np.abs(v) - lz / 2
    return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0)


# ---------------------------------------------------------------- relevo de base
rio = Caminho(grade, [(24, -275, 0), (6, -205, 0), (-6, -152, 0), (12, -100, 0), (26, -48, 0), (10, 8, 0),
                      (-4, 62, 0), (12, 112, 0), (32, 162, 0), (14, 215, 0), (4, 275, 0)], banda=45)
ondas = largo(75, 5)
base = 1.6 + 8.0 * suave(16, 120, rio.dist) + ondas * 5.0 * suave(8, 70, rio.dist)
base += morro(-186, -168, 40, 62) + morro(-240, 10, 24, 48, 1.6) + morro(-110, -235, 14, 55)
base += morro(196, -196, 30, 62) + morro(60, -215, 13, 48) + morro(232, 70, 16, 42, 1.3)
base += morro(190, 196, 14, 55) + morro(70, 218, 15, 45) + morro(-70, 225, 13, 50) + morro(-75, 20, 9, 34, 1.4)
# Patamares: gente constrói onde é plano.
for x, z, alt, r in ((-178, 152, 6.0, 52), (150, 4, 9.0, 62), (184, 168, 17.0, 26), (-186, -170, 41.5, 20)):
    m = suave(r * 1.5, r * 0.75, np.hypot(X - x, Z - z))
    base = base * (1 - m) + (alt + 0.6 * ondas) * m
borda = np.maximum(np.abs(X), np.abs(Z))
# Sem muralha na borda: o relevo continua no mapa grande (gerar_serra.py).
# Brejos: chão quase na altura do rio, com poças abertas.
irregular = largo(26, 3)
r1, r2 = np.hypot((X - 56) / 46, (Z - 58) / 34), np.hypot((X - 98) / 40, (Z - 146) / 27)
# Mínimo suave: sem ele nasce um vinco reto entre os dois brejos.
r_brejo = -np.log(np.exp(-4 * r1) + np.exp(-4 * r2)) / 4 + 0.22 * irregular
molhado = suave(1.0, 0.72, r_brejo)
miudo = largo(9, 3)
# O terreno desce para o brejo aos poucos, bem antes de o chão encharcar.
m = suave(1.95, 0.85, r_brejo)
base = base * (1 - m) + (0.62 + 0.62 * miudo * molhado) * m
base = np.maximum(base, 0.55 + 0.25 * miudo * (1 - molhado) - molhado * 0.9)
largura_rio = 7.6 + 1.6 * largo(30, 2)
leito = -1.35 + 0.35 * largo(14, 3) - 0.5 * suave(4, 0, rio.dist)
base = base + (leito - base) * suave(largura_rio + 4.5, largura_rio - 2.5, rio.dist)

# ---------------------------------------------------------------- estradas
longa = Caminho(grade, [
    (-128, 140, 0), (-140, 112, 0), (-152, 78, 0), (-146, 40, 0), (-160, 4, 0), (-150, -40, 0), (-120, -74, 0), (-96, -108, 0),
    (-64, -140, 0)] + [(x, -153.5, 0) for x in range(-32, 24, 4)] + [
    (52, -143, 0), (84, -148, 0), (118, -134, 0), (134, -104, 0),
    (128, -74, 0), (146, -52, 0), (150, -30, 0), (150, 4, 0), (148, 34, 0)], suavizar=12, banda=28)  # muitos pontos em fila: a ponte é reta, a estrada também tem de ser
curta = Caminho(grade, [
    (-139, 114, 0), (-112, 106, 0), (-84, 92, 0), (-58, 72, 0), (-34, 66, 0), (-4, 62, 0), (18, 58, 0), (40, 64, 0), (62, 56, 0), (82, 58, 0),
    (102, 44, 0), (122, 32, 0), (149, 26, 0)], suavizar=12, banda=28)
subida = Caminho(grade, [
    (-156, -14, 0), (-184, -26, 0), (-210, -48, 0), (-206, -76, 0), (-176, -86, 0), (-146, -100, 0), (-146, -126, 0), (-172, -132, 0),
    (-204, -132, 0), (-222, -156, 0), (-206, -178, 0), (-188, -176, 0)], suavizar=20, banda=28)
posto = Caminho(grade, [
    (148, 30, 0), (158, 58, 0), (190, 74, 0), (214, 98, 0), (206, 126, 0), (176, 128, 0), (164, 146, 0), (180, 164, 0), (188, 168, 0)], suavizar=12, banda=28)
atalho = Caminho(grade, [
    (24, 60, 0), (34, 84, 0), (50, 108, 0), (72, 134, 0), (98, 146, 0), (112, 150, 0), (126, 164, 0), (143, 176, 0), (162, 177, 0), (178, 165, 0)], suavizar=10, banda=28)
asfalto_e = Caminho(grade, [(-262, 168, 0), (-226, 172, 0), (-190, 176, 0), (-158, 168, 0), (-137, 150, 0), (-130, 139, 0)], suavizar=4, banda=28)

ALT_PONTE = 2.7
solo = gaussian_filter(base, 6)
corta_ponte = longa.perto(rio.x[rio.perto(-6, -153)], -153)
s_ponte = longa.s[corta_ponte]
asfalto_e.assentar(grade, solo, [(-190, 176, 6.0), (-158, 168, 6.0), (-130, 139, 5.9)], 0.07)
y_j = asfalto_e.y[-1]
longa.assentar(grade, solo, [(-128, 140, y_j), (longa.x[longa.perto(-22, -152)], -152, ALT_PONTE), (longa.x[longa.perto(12, -152)], -152, ALT_PONTE),
                            (150, -30, 9.2), (150, 4, 9.0), (148, 34, 8.8)], 0.13)
# O tabuleiro é reto: a estrada chega na altura dele dos dois lados.
na_ponte = suave(24, 17, np.abs(longa.s - s_ponte))
longa.y = longa.y * (1 - na_ponte) + ALT_PONTE * na_ponte
longa.altura = longa.y[longa.i]


def alt_em(c, x, z):
    return c.y[c.perto(x, z)]


curta.assentar(grade, solo, [(-139, 114, alt_em(longa, -139, 114)), (-130, 112, alt_em(longa, -139, 114) + 0.5), (-20, 64, 1.0), (-4, 62, -0.58), (10, 60, 0.55), (40, 64, 0.5), (62, 56, 0.42), (82, 58, 0.6),
                            (149, 26, alt_em(longa, 149, 26))], 0.15, 8)
subida.assentar(grade, solo, [(-156, -14, alt_em(longa, -156, -14)), (-188, -176, 41.5), (-206, -178, 41.5)], 0.19, 10)
posto.assentar(grade, solo, [(148, 30, alt_em(longa, 148, 30)), (180, 164, 17.0), (188, 168, 17.0)], 0.15, 10)
atalho.assentar(grade, solo, [(24, 60, alt_em(curta, 24, 60)), (72, 134, 0.6), (98, 146, 0.35), (106, 148, 0.6), (178, 165, alt_em(posto, 178, 163))], 0.23, 8)

MEIA = 2.9
# A última pintada manda no encontro: o atalho vem antes, senão o aterro dele corta a estrada do posto.
vias = ((subida, 1.0), (atalho, 0.9), (posto, 1.0), (curta, 1.0), (longa, 1.08), (asfalto_e, 1.15))
alt = base.copy()
fora_ponte = suave(10.5, 14.5, np.abs(longa.ao_longo - s_ponte))
treme = 0.6 * largo(7, 2)
for c, k in vias:
    # Barranco: do lado do corte a parede é íngreme, do lado do aterro escorre.
    corte = np.clip(alt - c.altura, 0, 6)
    acost = 2.6 + 0.75 * corte + 2.2 * np.clip(c.altura - alt, 0, 4)
    m = suave(MEIA * k + 0.6 + acost, MEIA * k + 0.6, c.dist + treme * 0.5)
    if c is longa:
        m = m * fora_ponte
    alt = alt * (1 - m) + c.altura * m

# Pátios nivelados: (x, z, rumo, largura, comprimento, altura, piso duro)
coop_y, praca_y = float(asfalto_e.y[asfalto_e.perto(-185, 175)]), 9.0
PATIOS = [(-184, 153, 8, 46, 30, coop_y + 0.02, 1.0), (150, -2, 0, 26, 24, praca_y, 0.0), (188, 171, 20, 24, 19, 17.0, 0.0), (-190, -174, 0, 25, 24, 41.5, 0.0),
          (-206, 187, -6, 27, 19, coop_y + 0.02, 1.0), (-168, 188.5, 14, 36, 28, coop_y + 0.02, 1.0)]
patio_duro = np.zeros_like(alt)
patios = np.full_like(alt, 99.0)
for x, z, r, lx, lz, y, duro in PATIOS:
    d = caixa(x, z, r, lx, lz)
    m = suave(7.0, 0.0, d)
    alt = alt * (1 - m) + y * m
    patios = np.minimum(patios, d)
    patio_duro = np.maximum(patio_duro, duro * suave(0.25, -0.25, d + 0.15 * treme))

# Construções: (tipo, x, z, rumo, largura, fundo). Rumo = para onde a frente olha (0 = norte, 90 = oeste).
CONSTRUCOES = [
    ("galpao", -187, 146, 188, 26, 14), ("caixa_dagua", -207, 141, 0, 4, 4), ("escritorio", -166, 146, 188, 8, 6),
    ("casa_a", 136, -44, 270, 9, 8), ("casa_b", 163, -38, 90, 9, 7), ("casa_c", 137, -27, 270, 7.5, 7.5), ("venda", 165, -18, 90, 9, 8),
    ("casa_b", 134, -4, 270, 9, 7), ("casa_a", 167, 10, 90, 9, 8), ("casa_c", 134, 13, 270, 7.5, 7.5), ("casa_b", 166, 27, 90, 9, 7),
    ("casa_a", 132, 48, 300, 9, 8), ("abrigo", 141.6, -11, 270, 4, 2), ("caixa_dagua", 180, -4, 0, 4, 4), ("paiol", 178, 18, 90, 6, 5),
    ("capela", -190, -180, 180, 7, 13), ("posto", 192, 177, 20, 11, 8), ("caixa_dagua", 203, 170, 0, 4, 4),
    ("casa_c", -118, 44, 100, 7.5, 7.5), ("paiol", -112, 58, 100, 6, 5), ("casa_b", 100, -116, 200, 9, 7), ("paiol", 88, -119, 200, 6, 5),
    ("casa_a", -96, 118, 10, 9, 8), ("paiol", -178, -56, 40, 6, 5),
    ("vereda", -206, 187, -6, 15, 14), ("oficina", -166.7, 193.3, 14, 18, 10), ("bomba", 157.2, -10.2, 90, 3, 2.4),
]
construcoes, predios = [], np.full_like(alt, 99.0)
for tipo, x, z, r, lx, lz in CONSTRUCOES:
    d = caixa(x, z, r, lx, lz)
    dentro = d < 0
    y = float(np.median(alt[dentro]))
    m = suave(5.0, 0.8, d)
    alt = alt * (1 - m) + y * m
    predios = np.minimum(predios, d)
    construcoes.append(dict(tipo=tipo, x=x, y=round(y, 3), z=z, rumo=r))

# ---------------------------------------------------------------- pisos
franja = 0.7 * largo(4, 3)
pista = np.zeros_like(alt)
for c, k in vias:
    v = suave(MEIA * k + 0.9, MEIA * k - 0.4, c.dist + franja)
    pista = np.maximum(pista, v * (fora_ponte if c is longa else 1))
reto = 0.12 * largo(2.2, 2)
faixa = suave(3.5, 3.35, asfalto_e.dist + reto) * suave(1.0, 3.0, np.hypot(X + 130, Z - 139) + franja)
asfalto = np.maximum(faixa, patio_duro)
alt += 0.05 * suave(3.4, 0, asfalto_e.dist) * faixa * (1 - patio_duro)
# Rua calçada do vilarejo e a pracinha.
s_rua = suave(-46, -43, Z) * suave(42, 39, Z)
calcada = np.maximum(suave(3.7, 3.55, longa.dist + reto) * s_rua * (X > 100), suave(0.2, -0.2, caixa(150, -2, 0, 24, 22) + reto))
capela_c = suave(0.2, -0.2, np.minimum(caixa(-190, -169, 0, 3.2, 9), caixa(-190, -180, 0, 9, 15)) + reto)
calcada = np.maximum(calcada, capela_c)
duro = np.maximum(asfalto, calcada)
firme = 1 - duro

lama = np.zeros_like(alt)
def atoleiro(c, a, b, fundo, folga=6, meia=4.2):
    global lama
    lama = np.maximum(lama, fundo * c.trecho(a, b, folga) * suave(meia + 1.8, meia - 0.8, c.dist + franja))

atoleiro(curta, (20, 58), (50, 62), 0.72)
atoleiro(curta, (56, 58), (84, 57), 0.76)
atoleiro(curta, (-70, 82), (-48, 69), 0.42)
atoleiro(atalho, (30, 78), (44, 100), 0.55)
atoleiro(atalho, (70, 132), (106, 148), 1.0, 7, 4.8)
atoleiro(longa, (-150, 62), (-146, 44), 0.30)
atoleiro(longa, (60, -140), (80, -148), 0.34)
atoleiro(posto, (207, 90), (213, 112), 0.38)
lama = np.maximum(lama, molhado * np.clip(0.45 + 0.9 * largo(6, 3), 0, 0.9) * suave(0.9, 0.3, alt))
manchas = np.clip(largo(10, 3) * 1.7 - 0.7, 0, 1) * pista
lama = np.maximum(lama, 0.24 * manchas * suave(30, 12, alt))
margem = suave(1.1, 0.1, np.abs(alt - 0.3)) * suave(18, 9, rio.dist)
lama = np.clip(np.maximum(lama, 0.22 * margem), 0, 1) * firme

inclina = np.hypot(*np.gradient(gaussian_filter(alt, 2), CELULA))
perto_via = np.min([c.dist for c, _ in vias], axis=0)
cascalho = suave(largura_rio + 1.2, largura_rio - 1.0, rio.dist + franja)
# Barranco de estrada é terra vermelha viva; rocha só aparece no morro, longe do corte.
rocha = suave(0.75, 1.1, inclina + 0.25 * largo(8, 2)) * suave(8, 16, perto_via) * suave(5, 14, np.minimum(patios, predios)) * suave(14, 24, rio.dist)
laje = subida.trecho((-222, -150), (-210, -176), 5) * suave(5.5, 3.4, subida.dist)
laje = np.maximum(laje, 0.9 * posto.trecho((186, 73), (204, 84), 5) * suave(6, 3.6, posto.dist))
pedra = np.maximum.reduce([cascalho * 0.85, rocha, laje * 0.8]) * firme * (1 - np.minimum(1, lama * 3) * 0.8)
barranco = suave(0.62, 0.95, inclina + 0.2 * largo(3, 3)) * suave(13, 8, perto_via) * (1 - pista)

# Mata fechada, pasto e capoeira em manchas; à beira do rio sempre há mata.
mosaico = largo(85, 3)
mata = suave(-0.12, 0.28, mosaico + 0.3 * suave(110, 200, np.hypot(X - 20, Z - 20)) - 0.05)
mata = np.maximum(mata, 0.9 * suave(30, 17, rio.dist) * suave(9, 13, rio.dist))
mata = np.maximum(mata, suave(205, 232, borda))
for x, z, r in ((150, 0, 66), (-178, 154, 54), (-190, -174, 26), (-112, 52, 30), (94, -116, 24), (-96, 116, 20)):
    mata *= suave(r * 0.8, r * 1.15, np.hypot(X - x, Z - z) + 9 * irregular)
mata = np.maximum(mata, suave(30, 44, np.hypot(X - 188, Z - 171)) * suave(105, 80, np.hypot(X - 175, Z - 165)))
mata *= suave(MEIA + 1.8, MEIA + 5.0, perto_via + franja) * (1 - molhado * 0.75) * suave(0.3, 0.9, alt) * suave(2.0, 5.0, predios) * suave(1.0, 5.0, patios)

fora = (1 - pista) * firme
grama = fora * (1 - pedra) * (1 - barranco) * suave(0.05, 0.6, alt + 0.2 * largo(3, 3)) * suave(-0.75, 0.35, largo(14, 4) + 0.45)
grama = np.maximum(grama, 0.85 * molhado * suave(0.2, 0.55, alt) * fora)
grama *= (1 - 0.85 * mata) * (1 - np.minimum(1, lama * 3)) * suave(0.2, 1.6, predios + 0.8 * largo(3, 2))
# Tufo no canteiro central: a marca da estrada rural pouco usada.
for c, k in ((subida, 0.7), (atalho, 0.55), (posto, 0.6), (longa, 0.35)):
    meio = suave(0.55, 0.2, c.dist + 0.35 * franja) * suave(0.0, 0.4, largo(12, 2) + 0.25) * k
    grama = np.maximum(grama, meio * firme * (1 - np.minimum(1, lama * 4)) * (1 - pedra))
folhico = np.clip(mata * 1.1 * (1 - pedra * 0.5), 0, 1)
rasteira = np.clip(mata * suave(-0.5, 0.3, largo(9, 3) + 0.1) + 0.7 * molhado * suave(0.3, 0.6, alt) * fora, 0, 1) * (1 - barranco)

# ---------------------------------------------------------------- detalhe de pista
fino = grade.ruido(1.6, 2)
for c, k in vias[:5]:
    trilho = np.exp(-((np.abs(c.lateral) - 0.98) / 0.27) ** 2) * suave(MEIA, MEIA - 1, c.dist)
    if c is longa:
        trilho = trilho * fora_ponte
    alt -= 0.06 * trilho * firme
alt += 0.022 * fino * firme + 0.07 * largo(3.5, 2) * fora
muita = suave(0.05, 0.5, lama)
alt += muita * (0.06 * fino + 0.12 * miudo) * pista
# Buracos e costelas nas retas da rota longa: é segura, mas sacode.
s = longa.ao_longo
costela = np.maximum(longa.trecho((-155, 70), (-148, 30), 8), longa.trecho((132, -100), (130, -78), 8)) * suave(3.0, 1.6, longa.dist)
alt += costela * 0.035 * np.sin(s * 2 * np.pi / 1.15) * firme
buraco = np.clip(largo(5.5, 2) * 1.8 - 1.0, 0, 1) * pista * (1 - muita)
alt -= 0.10 * buraco * firme
# Erosão: valetas de enxurrada atravessando a subida da capela.
valeta = subida.trecho((-184, -26), (-206, -76), 8) + subida.trecho((-146, -126), (-204, -132), 8)
alt += np.clip(valeta, 0, 1) * suave(4.5, 2.5, subida.dist) * (0.08 * np.sin(subida.ao_longo * 2 * np.pi / 3.8 + subida.lateral * 1.3) - 0.16 * np.exp(-((subida.lateral - 0.5 * np.sin(subida.ao_longo / 7)) / 0.3) ** 2))
alt += laje * 0.16 * np.abs(grade.ruido(1.9, 3))
alt += barranco * 0.22 * largo(3.0, 3) + pedra * (1 - pista) * 0.12 * fino
# Nas poças da pista a água é a do rio: afunda só no brejo.
alt = gaussian_filter(alt, 0.7)

# ---------------------------------------------------------------- objetos
na = grade.ler
dist_vias = perto_via
pedras, ocupado = [], []


def por_pedra(x, z, esc, enterrar):
    if any(abs(x - o[0]) < 4 and np.hypot(x - o[0], z - o[1]) < (esc + o[2]) * 0.8 for o in ocupado):
        return
    ocupado.append((x, z, esc))
    pedras.append([round(float(v), 3) for v in (x, na(alt, x, z) - esc * enterrar, z, esc, rng.uniform(0, 360), rng.uniform(-14, 14))] + [int(rng.integers(0, 4))])


for c, a, b, n in ((posto, (186, 73), (206, 88), 26), (subida, (-222, -150), (-208, -178), 22)):
    ia, ib = sorted((c.perto(*a), c.perto(*b)))
    for _ in range(n):
        i, d = rng.integers(ia, ib), rng.uniform(-3.2, 3.2)
        por_pedra(c.x[i] - c.tz[i] * d, c.z[i] + c.tx[i] * d, rng.uniform(0.2, 0.42), 0.42)
P = rng.uniform(-246, 246, (9000, 2))
dv, dr, roc, pr = (grade.ler_varios(m, P[:, 0], P[:, 1]) for m in (dist_vias, rio.dist, rocha, np.minimum(predios, patios)))
chance = np.where(dr < 13, 0.45, 0.02 + 0.5 * roc)
for (x, z), v, r, ok in zip(P, dv, dr, (dv > 5.0) & (pr > 3) & (rng.random(len(P)) < chance)):
    if ok and len(pedras) < 620:
        por_pedra(x, z, rng.uniform(0.25, 1.0) if r < 13 else rng.uniform(0.5, 1.9), 0.35)

# Árvores: 0 canela, 1 jacarandá, 2 figueira, 3 angico, 4 embaúba, 5 palmeira, 6 bananeira
arvores = []
grelha = {}


def livre(x, z, r):
    cx, cz = int(x // 8), int(z // 8)
    for i in range(cx - 1, cx + 2):
        for j in range(cz - 1, cz + 2):
            for ax, az, ar in grelha.get((i, j), ()):
                if (x - ax) ** 2 + (z - az) ** 2 < ((r + ar) * 0.5) ** 2:
                    return False
    grelha.setdefault((cx, cz), []).append((x, z, r))
    return True


ESPACO = (5.4, 6.4, 8.5, 5.8, 4.0, 3.6, 3.0)


def por_arvore(x, z, tipo, esc):
    if livre(x, z, ESPACO[tipo] * esc):
        # Em barranco, a base desce até o lado mais baixo: tronco não fica pendurado.
        volta = min(na(alt, x + a * 0.4 * esc, z + b * 0.4 * esc) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        arvores.append([round(float(v), 3) for v in (x, min(na(alt, x, z) - 0.12, volta), z, esc, rng.uniform(0, 360))] + [int(tipo)])


# Escolhidas a dedo: a figueira da praça, bananal atrás das casas, palmeiras da capela.
for x, z, t, e in ((157.5, 4.5, 2, 1.15), (143.2, 6.5, 5, 1.0), (128, -44, 6, 1.0), (126.5, -40, 6, 0.9), (172, -36, 6, 1.0), (174, -32, 6, 1.1), (126, 16, 6, 1.0),
                   (125, 12, 6, 0.9), (174, 30, 6, 1.0), (-178.5, -168, 5, 1.1), (-201.5, -168, 5, 1.0), (-126, 47, 6, 1.0), (-127, 42, 6, 1.1), (108, -120, 6, 1.0),
                   (-104, 121, 6, 1.0), (-105, 117, 6, 0.9), (-163, 158, 1, 0.9), (182, 183, 5, 1.0), (-108, 40, 1, 0.9), (124, -6, 1, 0.85), (176, 40, 0, 0.9)):
    por_arvore(x, z, t, e)
P = rng.uniform(-250, 250, (26000, 2))
m, dv, dr, y, pa, inc, pp = (grade.ler_varios(q, P[:, 0], P[:, 1]) for q in (mata, dist_vias, rio.dist, alt, np.minimum(predios, patios), inclina, molhado))
sorte, qual = rng.random(len(P)), rng.random(len(P))
for i, (x, z) in enumerate(P):
    if dv[i] < 5.6 or pa[i] < 4.5 or y[i] < 0.45 or inc[i] > 1.1:
        continue
    pasto = 0.012 * (m[i] < 0.2) * (dv[i] > 8)
    if sorte[i] > m[i] ** 1.5 * 0.9 + pasto + 0.02 * pp[i]:
        continue
    q = qual[i]
    if pp[i] > 0.3:
        t = 5 if q < 0.7 else 4
    elif m[i] < 0.2:
        t = 2 if q < 0.35 else (1 if q < 0.75 else 5)
    elif m[i] < 0.75 or dr[i] < 22:
        # Beira de mata: embaúba e palmeira gostam de luz.
        t = 4 if q < 0.28 else (5 if q < 0.45 else (0 if q < 0.75 else (1 if q < 0.92 else 6)))
    else:
        t = 0 if q < 0.42 else (3 if q < 0.60 else (1 if q < 0.76 else (5 if q < 0.90 else (4 if q < 0.95 else 2))))
    por_arvore(x, z, t, rng.uniform(0.72, 1.22))

# Plantas baixas: já no formato do buffer do MultiMesh (12 floats), agrupadas por bloco e tipo.
RASTEIRAS = ["Samambaia", "SamambaiaBaixa", "Caete", "Anturio", "Muda"]
BLOCO_R = 24.0
n = int(500 / 1.45)
gx, gz = np.meshgrid(np.arange(n), np.arange(n))
P = (np.column_stack([gx.ravel(), gz.ravel()]) + rng.random((n * n, 2))) * 1.45 - 250
ra, dv, y, pp, inc, tom, ma = (grade.ler_varios(q, P[:, 0], P[:, 1]) for q in (rasteira, dist_vias, alt, molhado, inclina, largo(7, 2), mata))
fica = (rng.random(len(P)) < ra ** 1.3 * 0.92) & (dv > 4.2) & (inc < 1.2) & (y > 0.3)
P, dv, y, pp, tom, ma = (q[fica] for q in (P, dv, y, pp, tom, ma))
q = rng.random(len(P)) * 0.75 + np.clip(tom * 0.9 + 0.5, 0, 1) * 0.25
tipo = np.select([pp > 0.3, ma < 0.6], [np.where(q < 0.6, 2, 3), np.where(q < 0.38, 4, np.where(q < 0.7, 1, 0))], np.where(q < 0.40, 0, np.where(q < 0.66, 1, np.where(q < 0.78, 2, np.where(q < 0.90, 3, 4)))))
esc, giro = rng.uniform(0.75, 1.35, len(P)), rng.uniform(0, 2 * np.pi, len(P))
c, s_ = np.cos(giro) * esc, np.sin(giro) * esc
o = np.zeros_like(c)
buf = np.column_stack([c, o, s_, P[:, 0], o, esc, o, y - 0.03, -s_, o, c, P[:, 1]]).astype("<f4")
bx, bz = np.floor(P[:, 0] / BLOCO_R).astype(int), np.floor(P[:, 1] / BLOCO_R).astype(int)
ordem = np.lexsort((tipo, bz, bx))
chave = np.column_stack([bx, bz, tipo])[ordem]
corte = np.flatnonzero(np.any(np.diff(chave, axis=0), axis=1)) + 1
ini = np.r_[0, corte]
rasteiras = dict(nomes=RASTEIRAS, bloco=BLOCO_R, total=len(P), grupos=[[*map(int, chave[a]), int(a), int(b - a)] for a, b in zip(ini, np.r_[corte, len(P)])])
plantas = buf[ordem]

ancoras = []
for c, x, z, d in ((curta, 20, 58, 5.0), (curta, 36, 64, -5.2), (curta, 50, 62, 5.2), (curta, 62, 56, -5.4), (curta, 76, 58, 5.4), (curta, 90, 54, -5.0), (curta, -16, 64, -5.0),
                   (atalho, 38, 92, 5.0), (atalho, 72, 134, -5.4), (atalho, 88, 144, 5.6), (atalho, 104, 146, -5.6), (atalho, 120, 143, 5.4), (atalho, 136, 146, -5.0),
                   (subida, -184, -26, 4.8), (subida, -146, -112, 4.8), (subida, -216, -146, -4.8), (longa, 72, -144, 5.0), (posto, 212, 100, 4.8)):
    ax, az, r = c.ao_lado(x, z, d)
    ancoras.append([round(float(v), 3) for v in (ax, na(alt, ax, az), az, r + 90)])


def ao_longo_de(c, a, b, lado, passo):
    """Fileira de pontos na beira da estrada: cerca e posteação."""
    sa, sb = c.s[c.perto(*a)], c.s[c.perto(*b)]
    saida = []
    for q in np.linspace(sa, sb, max(2, int(abs(sb - sa) / passo) + 1)):
        i = min(np.searchsorted(c.s, q), len(c.s) - 1)
        x, z = c.x[i] - c.tz[i] * lado, c.z[i] + c.tx[i] * lado
        saida.append([round(float(x), 2), round(na(alt, x, z), 2), round(float(z), 2)])
    return saida


cercas = [ao_longo_de(*q, 2.6) for q in (
    (longa, (-140, 104), (-152, 70), -6.0), (longa, (-148, 34), (-160, 2), 6.2), (longa, (118, -134), (134, -106), 6.2), (longa, (90, -147), (108, -140), 6.0),
    (curta, (-128, 110), (-92, 97), -5.8), (curta, (-128, 110), (-110, 105), 5.8), (longa, (146, -56), (142, -60), -6), (posto, (160, 60), (184, 72), -5.6),
    (curta, (104, 43), (122, 32), 5.8), (asfalto_e, (-222, 172), (-206, 175), -6.5))]
def posteacao(c, a, b, lado, passo):
    """Como ao_longo_de, com o giro que aponta o braço da luminária (+Z do modelo) para a estrada."""
    saida = ao_longo_de(c, a, b, lado, passo)
    for p in saida:
        i = c.perto(p[0], p[2])
        p.append(round(float(np.degrees(np.arctan2(c.x[i] - p[0], c.z[i] - p[2]))), 1))
    return saida


# No asfalto o poste cai entre os pátios, não no meio da entrada do posto e da oficina.
postes = [[posteacao(asfalto_e, (x, 172), (x, 172), 7.0, 31.0)[0] for x in (-250, -223, -189.5, -146)]]
postes += [posteacao(*q, 31.0) for q in ((longa, (-134, 126), (-152, -36), 6.6), (longa, (120, -132), (148, 34), -6.8), (posto, (156, 54), (180, 164), 6.0))]
porteiras = []
for c, x, z, d, t in ((curta, -104, 103, 6.0, "porteira"), (longa, -146.5, 47, 6.4, "porteira"), (longa, 108, -140, 6.4, "porteira")):
    ax, az, r = c.ao_lado(x, z, d)
    porteiras.append(dict(tipo=t, x=round(float(ax), 2), y=round(na(alt, ax, az), 2), z=round(float(az), 2), rumo=round(r + 90, 1)))
construcoes += porteiras
# Placas de madeira nas bifurcações: o jogador escolhe a rota lendo a estrada.
for c, x, z, d, giro, texto in (
        (longa, -141, 121, -5.0, 0, "VILA — PONTE|estrada boa, volta maior"), (curta, -129, 111, 5.0, 0, "VILA — VAU|só tração nas quatro"),
        (longa, -156, -4, -5.2, 0, "CAPELA|subida forte"), (curta, 14, 58.5, -5.2, 0, "BREJO|fundo mole"), (atalho, 29, 74, 5.0, 0, "POSTO DE SAÚDE|pelo brejo"),
        (posto, 153, 46, -5.0, 0, "POSTO DE SAÚDE|pela serra"), (longa, -52, -143, 5.0, 0, "PONTE|passe devagar"), (longa, 146, -50, -5.4, 0, "BARREIRO DE CIMA|vilarejo"),
        (longa, -132, 132, 5.0, 0, "VALE DO BARREIRO|")):
    ax, az, r = c.ao_lado(x, z, d)
    construcoes.append(dict(tipo="placa", x=round(float(ax), 2), y=round(na(alt, ax, az), 2), z=round(float(az), 2), rumo=round(r + 180 + giro, 1), texto=texto))
i = corta_ponte
construcoes.append(dict(tipo="ponte", x=round(float(longa.x[i]), 3), y=ALT_PONTE, z=round(float(longa.z[i]), 3),
                        rumo=round(float(np.degrees(np.arctan2(-longa.tx[i], -longa.tz[i]))), 2)))

pontos = [
    dict(nome="Cooperativa", dica="Saída no asfalto. À esquerda a ponte, à direita o vau", x=-172.0, z=162.5, rumo=-97.0),
    dict(nome="Vau do Barreiro", dica="0,6 m de água, fundo de cascalho. Sem parar", **curta.ponto(-34, 66)),
    dict(nome="Brejo", dica="4x4, reduzida e bloqueio. Há mourões de guincho dos dois lados", **curta.ponto(16, 59)),
    dict(nome="Ponte de madeira", dica="Estreita: alinhe antes de entrar", **longa.ponto(-46, -146)),
    dict(nome="Barreiro de Cima", dica="Vilarejo calçado, com venda e praça", **longa.ponto(148, -48)),
    dict(nome="Subida da Capela", dica="Rampa forte com valetas de enxurrada", **subida.ponto(-172, -20)),
    dict(nome="Capela", dica="O alto do morro: dá para ver o vale inteiro", **subida.ponto(-198, -178)),
    dict(nome="Posto de saúde", dica="O lugar mais isolado do vale", **posto.ponto(176, 160)),
    dict(nome="Atalho do brejo", dica="O pior trecho do mapa", **atalho.ponto(52, 111)),
]

SAIDA.mkdir(parents=True, exist_ok=True)
alt = np.round(alt * 1024) / 1024
(SAIDA / "altura.r32z").write_bytes(zlib.compress(alt.astype("<f4").tobytes(), 6))
ctrl = (np.clip(np.stack([duro, lama, pedra, grama], -1), 0, 1) * 255 + 0.5).astype("u1")
(SAIDA / "controle.rgbaz").write_bytes(zlib.compress(ctrl.tobytes(), 6))
ex = np.stack([folhico, rasteira, calcada, molhado], -1)
ex = (ex[::2, ::2] + ex[1::2, ::2] + ex[::2, 1::2] + ex[1::2, 1::2]) / 4
(SAIDA / "extra.rgbaz").write_bytes(zlib.compress((np.clip(ex, 0, 1) * 255 + 0.5).astype("u1").tobytes(), 6))
(SAIDA / "rasteiras.binz").write_bytes(zlib.compress(plantas.tobytes(), 6))
(SAIDA / "pista.json").write_text(json.dumps(
    dict(lado=LADO, celula=CELULA, nivel_agua=NIVEL_AGUA, altura_max=round(float(alt.max()), 1), pontos=pontos, pedras=pedras, arvores=arvores, ancoras=ancoras, rasteiras=rasteiras,
         construcoes=construcoes, cercas=cercas, postes=postes,
         rio=[[round(float(rio.x[i]), 1), round(float(rio.z[i]), 1)] for i in range(0, 4000, 80)],
         rotas={n: [[round(float(c.x[i]), 1), round(float(c.z[i]), 1)] for i in np.searchsorted(c.s, np.arange(3, c.s[-1] - 1, 6))]
                for n, c in (("longa", longa), ("curta", curta), ("subida", subida), ("posto", posto), ("atalho", atalho))}), ensure_ascii=False))

for n, c in (("longa", longa), ("curta", curta), ("subida", subida), ("posto", posto), ("atalho", atalho)):
    r = np.gradient(c.y, c.s)
    print(f"{n}: {c.s[-1]:.0f} m, rampa {r.max():.0%}/{r.min():.0%}, altura {c.y.min():.1f}..{c.y.max():.1f}")
print(f"altura {alt.min():.1f}..{alt.max():.1f} | plantas {len(plantas)} | pedras {len(pedras)} arvores {len(arvores)}", np.bincount([a[5] for a in arvores]))
if len(sys.argv) > 1:
    pontinhos = np.zeros_like(alt)
    for a in arvores:
        i, j = int(a[2] / CELULA + 1024), int(a[0] / CELULA + 1024)
        pontinhos[max(0, i - 6):i + 6, max(0, j - 6):j + 6] = 1
    previa(sys.argv[1], alt, CELULA, ((grama, (0.42, 0.5, 0.22)), (folhico, (0.25, 0.3, 0.14)), (pedra, (0.55, 0.53, 0.5)), (duro, (0.4, 0.4, 0.42)),
                                      (np.minimum(1, lama * 1.4), (0.22, 0.1, 0.06)), (pontinhos * 0.6, (0.1, 0.22, 0.08)), ((predios < 0) * 1.0, (0.95, 0.9, 0.8))), NIVEL_AGUA, 2)
