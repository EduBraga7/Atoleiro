#!/usr/bin/env python3
"""Gera a pista de teste: altura, mapa de pisos e pontos de interesse.

Uso: python3 ferramentas/gerar_pista.py [previa.png]
Saída em assets/terreno/pista/:
  altura.r32      float32, metros, linha = z, coluna = x
  controle.rgba   R asfalto, G lama (também é a profundidade), B pedra, A grama; resto = terra
  pista.json      dimensões, nível da água, pontos, pedras e árvores
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator, splev, splprep
from scipy.ndimage import gaussian_filter, gaussian_filter1d, zoom
from scipy.spatial import cKDTree

LADO, CELULA, SEMENTE = 1024, 0.25, 7
NIVEL_AGUA = -1.0
SAIDA = Path(__file__).resolve().parent.parent / "assets/terreno/pista"
rng = np.random.default_rng(SEMENTE)

eixo = (np.arange(LADO) - (LADO - 1) / 2) * CELULA
X, Z = np.meshgrid(eixo, eixo)
XZ = np.column_stack([X.ravel(), Z.ravel()])


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ruido(escala_m, oitavas=4, ganho=0.5):
    """Ruído de valor suave, média 0, amplitude ~1."""
    total, amp, soma = np.zeros((LADO, LADO)), 1.0, 0.0
    for _ in range(oitavas):
        n = max(4, int(np.ceil(LADO * CELULA / escala_m)) + 3)
        g = rng.standard_normal((n, n))
        total += amp * zoom(g, LADO / (n - 3), order=3)[:LADO, :LADO]
        soma += amp
        amp *= ganho
        escala_m /= 2.03
    return total / soma


class Caminho:
    """Curva suave pelos pontos (x, z, altura) com distância de cada célula até ela."""

    def __init__(self, pontos, suavizar=0.0):
        p = np.array(pontos, float)
        tck, u = splprep(p[:, :2].T, s=suavizar, k=min(3, len(p) - 1))
        t = np.linspace(0, 1, 4000)
        self.x, self.z = splev(t, tck)
        d = np.hypot(np.diff(self.x), np.diff(self.z))
        self.s = np.concatenate([[0], np.cumsum(d)])
        # Altura à parte, monótona entre pontos: spline comum cria lombadas que ninguém pediu.
        self.y = PchipInterpolator(np.interp(u, t, self.s), p[:, 2])(self.s)
        self.y = gaussian_filter1d(self.y, 2.5 / (self.s[-1] / 4000), mode="nearest")
        tx, tz = np.gradient(self.x), np.gradient(self.z)
        n = np.hypot(tx, tz)
        self.tx, self.tz = tx / n, tz / n
        dist, i = cKDTree(np.column_stack([self.x, self.z])).query(XZ, workers=-1)
        self.dist = dist.reshape(X.shape)
        self.i = i.reshape(X.shape)
        self.altura = self.y[self.i]
        self.ao_longo = self.s[self.i]
        self.lateral = (X - self.x[self.i]) * -self.tz[self.i] + (Z - self.z[self.i]) * self.tx[self.i]

    def perto(self, x, z):
        return int(np.argmin(np.hypot(self.x - x, self.z - z)))

    def ponto(self, x, z):
        i = self.perto(x, z)
        # Rumo em graus no padrão do Godot (frente -Z).
        return {"x": float(self.x[i]), "z": float(self.z[i]),
                "rumo": float(np.degrees(np.arctan2(-self.tx[i], -self.tz[i])))}


# ---------------------------------------------------------------- relevo de base
base = ruido(70, 5) * 2.6 + 1.2
borda = np.maximum(np.abs(X), np.abs(Z))
base += suave(100, 128, borda) * (9 + 6 * ruido(40, 3))

rio = Caminho([(-98, -135, 0), (-90, -90, 0), (-97, -40, 0), (-88, 0, 0), (-93, 40, 0),
               (-86, 80, 0), (-96, 135, 0)])
largura_rio = 7.5 + 1.2 * ruido(25, 2)
vale = suave(30, 10, rio.dist)
base = base * (1 - vale) + vale * np.minimum(base, 0.35 + 0.2 * ruido(12, 3))
leito = -2.3 + 0.18 * ruido(5, 3)
base = base + (leito - base) * suave(largura_rio + 5, largura_rio - 2.5, rio.dist)

# ---------------------------------------------------------------- estradas
volta = Caminho([
    (0, 96, 1.2), (30, 97, 1.2), (62, 96, 1.2), (92, 84, 1.3), (104, 58, 1.2),  # asfalto
    (103, 32, 0.6), (101, 8, 0.5),                                                # lama rasa
    (94, -18, 1.2), (80, -40, 0.7), (58, -58, 0.4), (36, -70, 0.7),               # lama funda
    (14, -80, 1.6), (-10, -88, 1.8),                                              # pedras
    (-28, -90, 3.0), (-46, -80, 7.4), (-54, -62, 10.8), (-54, -48, 11.2),         # subida
    (-54, -34, 9.2), (-56, -14, 3.8), (-62, 0, 1.0),                              # descida
    (-74, 5, -0.6), (-88, 7, -1.9), (-101, 11, -0.7), (-113, 24, 1.0),            # vau fundo
    (-112, 48, 1.2), (-103, 62, 0.0), (-88, 67, -1.38), (-74, 72, 0.0),           # vau raso
    (-52, 84, 1.0), (-28, 93, 1.2), (0, 96, 1.2)], suavizar=6)
atalho = Caminho([
    (22, 92, 1.2), (18, 74, 1.2), (14, 55, 1.2), (10, 34, 1.2), (4, 12, 1.4),
    (-5, -7, 1.6), (-14, -18, 2.0), (-24.5, -29, 7.4), (-34, -38, 11.2), (-52, -50, 11.2)], suavizar=0.3)

MEIA = 3.3
alt = base.copy()
for c, acost in ((atalho, 7.0), (volta, 8.0)):
    m = suave(MEIA + acost, MEIA, c.dist)
    alt = alt * (1 - m) + c.altura * m

i_asfalto = volta.s[volta.perto(100, 70)]
no_asfalto = (volta.ao_longo < i_asfalto) | (volta.ao_longo > volta.s[volta.perto(-28, 93)])


def trecho(c, a, b, folga=6.0):
    """1 entre os pontos a e b do caminho, com transição."""
    sa, sb = c.s[c.perto(*a)], c.s[c.perto(*b)]
    return suave(sa - folga, sa + folga, c.ao_longo) * suave(sb + folga, sb - folga, c.ao_longo)


borda_irregular = 0.7 * ruido(4, 3)
pista_v = suave(MEIA + 1.0, MEIA - 0.4, volta.dist + borda_irregular)
pista_a = suave(MEIA + 0.8, MEIA - 0.5, atalho.dist + borda_irregular)

# Asfalto de verdade tem borda reta e abaulamento.
faixa_asfalto = suave(3.75, 3.6, volta.dist + 0.12 * ruido(1.5, 2)) * no_asfalto
patio = suave(0.25, -0.25, np.maximum(np.abs(X - 14) - 17, np.abs(Z - 90) - 9.5) + 0.1 * ruido(1.5, 2))
alt = np.where(patio > 0, alt * (1 - patio) + 1.2 * patio, alt)
asfalto = np.maximum(faixa_asfalto, patio)
alt += 0.05 * suave(3.6, 0, volta.dist) * faixa_asfalto * (1 - patio)

# Lama: fração = profundidade. Rasa ~0,22 m, funda ~0,6 m.
lama_rasa = trecho(volta, (103.5, 38), (101, 2), 5) * suave(5.6, 3.4, volta.dist + borda_irregular)
lama_funda = trecho(volta, (82, -37), (40, -68), 6) * suave(6.4, 3.8, volta.dist + borda_irregular)
lama = np.maximum(0.34 * lama_rasa, 0.92 * lama_funda)
manchas = np.clip(ruido(9, 3) * 1.6 - 0.75, 0, 1) * np.maximum(pista_v, pista_a) * (1 - asfalto)
alto = suave(4.0, 2.5, alt)
lama = np.maximum(lama, 0.22 * manchas * alto)
margem = suave(1.1, 0.1, np.abs(alt - NIVEL_AGUA - 0.35)) * np.maximum(pista_v, 0.5 * suave(16, 8, rio.dist))
lama = np.clip(np.maximum(lama, 0.18 * margem), 0, 1)
lama *= 1 - asfalto

pedras_t = trecho(volta, (12, -81), (-14, -89), 5) * suave(6.5, 4.0, volta.dist)
cascalho = suave(largura_rio + 1.5, largura_rio - 1.0, rio.dist + borda_irregular)
ingreme = suave(0.55, 0.85, np.hypot(*np.gradient(gaussian_filter(alt, 2), CELULA)))
pedra = np.clip(np.maximum.reduce([pedras_t, cascalho * 0.85, ingreme * (1 - pista_v) * (1 - pista_a)]), 0, 1)
pedra = np.maximum(pedra, 0.35 * trecho(atalho, (-17, -21), (-48, -48), 4) * pista_a)
pedra *= (1 - asfalto) * (1 - np.minimum(1, lama * 3) * 0.8)

fora = 1 - np.maximum(pista_v, pista_a)
grama = fora * (1 - pedra) * suave(-0.9, -0.2, alt - 0.25 * ruido(3, 3)) * suave(-0.9, 0.5, ruido(14, 4) + 0.5)
grama *= (1 - np.minimum(1, lama * 4)) * (1 - asfalto)

# ---------------------------------------------------------------- detalhe de pista
firme = 1 - asfalto
fino = ruido(1.6, 3)
trilho_v = np.exp(-((np.abs(volta.lateral) - 0.98) / 0.27) ** 2)
trilho_a = np.exp(-((np.abs(atalho.lateral) - 0.98) / 0.27) ** 2)
alt -= 0.055 * (trilho_v * pista_v + trilho_a * pista_a * (1 - pista_v)) * firme
alt += 0.022 * fino * firme + 0.05 * ruido(3.5, 2) * firme * (0.4 + 0.6 * fora)
muita = suave(0.05, 0.5, lama)
alt += muita * (0.07 * ruido(1.1, 2) + 0.12 * ruido(4, 2) - 0.10 * trilho_v)
alt += pedras_t * (0.13 * np.abs(ruido(1.8, 3)) + 0.05 * ruido(0.8, 2))

# Costelas alternadas: torcem o chassi, uma roda sobe enquanto a outra desce.
costelas = trecho(atalho, (14, 56), (9, 30), 3) * suave(4.5, 3.0, np.abs(atalho.lateral))
fase = atalho.ao_longo * 2 * np.pi / 5.2 + np.where(atalho.lateral > 0, np.pi, 0)
alt += costelas * 0.20 * np.maximum(0, np.sin(fase)) * suave(0.05, 0.5, np.abs(atalho.lateral))
# Inclinação lateral: o lugar para descobrir quanto falta para tombar.
lado = trecho(atalho, (6, 18), (-3, -4), 5) * suave(7, 3.5, np.abs(atalho.lateral))
alt += lado * atalho.lateral * 0.30
# Areião de erosão atravessando a subida.
subida = trecho(volta, (-30, -90), (-52, -66), 5) * suave(5, 3, volta.dist)
alt += subida * 0.07 * np.sin(volta.ao_longo * 2 * np.pi / 3.4 + volta.lateral * 1.2)

alt = gaussian_filter(alt, 0.7)

# ---------------------------------------------------------------- pedras e vegetação
def na_grade(m, x, z):
    c = np.clip(np.round(np.array([z, x]) / CELULA + (LADO - 1) / 2).astype(int), 0, LADO - 1)
    return float(m[c[0], c[1]])


pedras, ocupado = [], []


def por_pedra(x, z, esc, enterrar):
    if any(np.hypot(x - o[0], z - o[1]) < (esc + o[2]) * 0.8 for o in ocupado):
        return
    ocupado.append((x, z, esc))
    pedras.append([round(v, 3) for v in (x, na_grade(alt, x, z) - esc * enterrar, z, esc,
                                         rng.uniform(0, 360), rng.uniform(-14, 14))] + [int(rng.integers(0, 4))])


# Escala = raio aproximado (m). Na pista só o que um pneu de 1,04 m consegue subir.
ia, ib = volta.perto(12, -81), volta.perto(-14, -89)
for _ in range(400):
    i = rng.integers(min(ia, ib), max(ia, ib))
    d = rng.uniform(-3.6, 3.6)
    por_pedra(volta.x[i] - volta.tz[i] * d, volta.z[i] + volta.tx[i] * d, rng.uniform(0.24, 0.52), 0.42)
    if len(pedras) > 62:
        break
for _ in range(900):
    x, z = rng.uniform(-120, 120, 2)
    dv, da, dr = na_grade(volta.dist, x, z), na_grade(atalho.dist, x, z), na_grade(rio.dist, x, z)
    if min(dv, da) < 5.5 or na_grade(patio, x, z) > 0:
        continue
    chance = 0.75 if dr < 12 else 0.12 + 0.5 * na_grade(ingreme, x, z)
    if rng.random() < chance:
        por_pedra(x, z, rng.uniform(0.5, 1.7) if dr > 12 else rng.uniform(0.25, 1.0), 0.35)

arvores = []
for _ in range(6000):
    x, z = rng.uniform(-126, 126, 2)
    if min(na_grade(volta.dist, x, z), na_grade(atalho.dist, x, z)) < 7.0:
        continue
    if na_grade(alt, x, z) < 0.1 or max(abs(x - 14) - 23, abs(z - 90) - 16) < 0:
        continue
    denso = na_grade(grama, x, z) * (0.2 + 0.8 * suave(80, 112, max(abs(x), abs(z))))
    if rng.random() < denso and all(np.hypot(x - a[0], z - a[2]) > 4.2 for a in arvores):
        arvores.append([round(v, 3) for v in (x, na_grade(alt, x, z) - 0.1, z, rng.uniform(0.75, 1.3),
                                              rng.uniform(0, 360))] + [int(rng.integers(0, 3))])
    if len(arvores) >= 420:
        break

# Ancoragens de guincho: na beira da pista, onde se atola longe de árvore.
ancoras = []
for c, x, z, d in ((volta, 94, -18, 5.2), (volta, 74, -46, 5.6), (volta, 58, -58, -5.6), (volta, 38, -69, 5.4),
                   (volta, 101, -1, -5.0), (volta, 104, 40, 5.0), (volta, -106, 15, -5.0), (volta, -54, -53, -5.0),
                   (atalho, -31.6, -35.6, 4.6), (atalho, -10, -13, -5.0)):
    i = c.perto(x, z)
    ax, az = c.x[i] - c.tz[i] * d, c.z[i] + c.tx[i] * d
    ancoras.append([round(v, 3) for v in (ax, na_grade(alt, ax, az), az, float(np.degrees(np.arctan2(-c.tx[i], -c.tz[i]))) + 90)])

pontos = [
    dict(nome="Pátio", dica="Saída no asfalto: sinta o peso, a freada e a inclinação na curva", **volta.ponto(14, 96)),
    dict(nome="Lama rasa", dica="Passa em 4x2 se não parar no meio", **volta.ponto(104, 52)),
    dict(nome="Lama funda", dica="4x4, reduzida e bloqueio. Acelerador leve: patinar cava", **volta.ponto(92, -22)),
    dict(nome="Pedras", dica="Devagar, uma roda de cada vez", **volta.ponto(22, -77)),
    dict(nome="Subida longa", dica="Escolha a marcha antes de começar", **volta.ponto(-18, -90)),
    dict(nome="Vau fundo", dica="0,9 m de água: marcha constante", **volta.ponto(-64, 1.5)),
    dict(nome="Vau raso", dica="Fundo de cascalho", **volta.ponto(-111, 52)),
    dict(nome="Costelas e inclinação", dica="Torção do chassi e depois risco de tombar", **atalho.ponto(16, 66)),
    dict(nome="Paredão", dica="Rampa de 40%: 4x4 e reduzida", **atalho.ponto(-10, -13)),
]

SAIDA.mkdir(parents=True, exist_ok=True)
alt.astype("<f4").tofile(SAIDA / "altura.r32")
ctrl = np.stack([asfalto, lama, pedra, grama], -1)
(np.clip(ctrl, 0, 1) * 255 + 0.5).astype("u1").tofile(SAIDA / "controle.rgba")
(SAIDA / "pista.json").write_text(json.dumps(
    dict(lado=LADO, celula=CELULA, nivel_agua=NIVEL_AGUA, pontos=pontos, pedras=pedras, arvores=arvores, ancoras=ancoras),
    ensure_ascii=False))

rampa = np.gradient(volta.y, volta.s)
rampa_a = np.gradient(atalho.y, atalho.s)
print(f"altura {alt.min():.1f}..{alt.max():.1f} m | volta {volta.s[-1]:.0f} m | rampa volta max "
      f"{rampa.max():.0%} min {rampa.min():.0%} | paredao {rampa_a.max():.0%} | pedras {len(pedras)} arvores {len(arvores)}")

if len(sys.argv) > 1:
    from PIL import Image
    gy, gx = np.gradient(alt, CELULA)
    luz = np.clip(0.65 + 0.5 * (gx + gy) / np.sqrt(1 + gx**2 + gy**2), 0.15, 1.2)[..., None]
    cor = np.array([0.62, 0.32, 0.2]) * np.ones((LADO, LADO, 3))
    for m, c in ((grama, (0.33, 0.45, 0.2)), (pedra, (0.55, 0.53, 0.5)), (asfalto, (0.25, 0.25, 0.27)),
                 (np.minimum(1, lama * 1.6), (0.22, 0.1, 0.06))):
        cor = cor * (1 - m[..., None]) + np.array(c) * m[..., None]
    agua = (alt < NIVEL_AGUA)[..., None]
    cor = np.where(agua, cor * 0.5 + np.array([0.1, 0.2, 0.25]) * 0.6, cor) * luz
    Image.fromarray((np.clip(cor, 0, 1) * 255).astype("u1")).save(sys.argv[1])
