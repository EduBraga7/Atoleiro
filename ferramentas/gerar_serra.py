#!/usr/bin/env python3
"""Gera a Serra do Barreiro: mapa de 2 x 2 km com o Vale do Barreiro embutido no sudoeste.

Uso: python3 ferramentas/gerar_vale.py && python3 ferramentas/gerar_serra.py [previa.png]
O vale sai em ferramentas/.cache/vale e entra aqui pela metade da resolução. Saída em
assets/terreno/serra/, nos formatos descritos em gerar_vale.py, com célula de 0,5 m.

Norte = -Z, leste = +X. Regiões: vale (sudoeste), serra e pedreira (noroeste), fazenda (norte),
represa (nordeste), cidade (centro), estação (leste), brejão (sudeste), serraria (sul)."""
import json
import sys
import time
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from mapa_grande import Mapa, Via, suave

RAIZ = Path(__file__).resolve().parent.parent
VALE, SAIDA = RAIZ / "ferramentas/.cache/vale", RAIZ / "assets/terreno/serra"
LADO, CELULA = 4096, 0.5
OX, OZ = -420.0, 420.0  # centro do vale no mapa grande
t0 = time.time()


def passo(texto):
    print(f"{time.time() - t0:5.1f}s {texto}", flush=True)


M = Mapa(LADO, CELULA, 77)
rng, X, Z, GX, GZ = M.rng, M.X, M.Z, M.GX, M.GZ
AMP, LARGO, MIUDO = M.ampliar, M.largo, M.miudo


def morro(x, z, alt, raio, estica=1.0, giro=0.0):
    a = np.radians(giro)
    u, v = (GX - x) * np.cos(a) + (GZ - z) * np.sin(a), -(GX - x) * np.sin(a) + (GZ - z) * np.cos(a)
    return alt * np.exp(-((u / raio) ** 2 + (v / (raio * estica)) ** 2))


# ================================================================ relevo (na grade grossa, 2 m)
RIO = [(455, -330), (415, -318), (380, -290), (290, -300), (200, -240), (130, -165), (60, -150), (-20, -90), (-90, -30), (-180, -10), (-260, 40),
       (-330, 85), (-385, 120), (-396, 150), (-414, 215), (-426, 268), (-408, 320), (-394, 372), (-410, 428), (-424, 482), (-408, 532), (-388, 582), (-406, 635), (-416, 695), (-400, 760),
       (-330, 830), (-220, 868), (-60, 880), (80, 930), (150, 985), (190, 1040)]
RIO_PRETO = [(600, 520), (555, 575), (500, 640), (430, 700), (340, 760), (240, 800), (150, 860), (80, 928)]
rio = Via(M, "rio", RIO, suavizar=60, banda=0)
preto = Via(M, "preto", RIO_PRETO, suavizar=40, banda=0)
pg = np.column_stack([GX.ravel(), GZ.ravel()])
d_rio = rio.arvore.query(pg, workers=-1)[0].reshape(GX.shape).astype("f4")
d_preto = preto.arvore.query(pg, workers=-1)[0].reshape(GX.shape).astype("f4")
d_agua = np.minimum(d_rio, d_preto + 4)

entorta = M.grosso(260, 3) * 46
ondas = M.grosso(190, 5)
colinas = M.grosso(95, 4)
# Serra com crista: ruído dobrado ao meio, com o detalhe morrendo onde a encosta já é íngreme.
crista = 1 - np.abs(M.grosso(300, 5, 0.52)) * 1.9
crista2 = 1 - np.abs(M.grosso(130, 4)) * 1.7
base = 3 + 15 * suave(18, 170, d_agua) + ondas * 13 * suave(12, 120, d_agua) + colinas * 5 * suave(10, 60, d_agua)
macico = morro(-760, -720, 1, 330, 0.85, 20) + 0.55 * morro(-900, -330, 1, 210, 1.2) + 0.45 * morro(-430, -860, 1, 240, 0.7)
base += macico * (96 + 62 * crista + 20 * crista2) * suave(30, 170, d_agua)
leste = morro(900, -760, 1, 260) + 0.7 * morro(1000, -200, 1, 170, 1.8) + 0.8 * morro(560, -700, 1, 190, 0.8) + 0.7 * morro(320, -620, 1, 170)
base += leste * (52 + 30 * crista + 12 * crista2)
sul = 0.8 * morro(860, 860, 1, 260) + 0.7 * morro(-820, 860, 1, 240) + 0.45 * morro(340, 200, 1, 95) + 0.5 * morro(-880, 330, 1, 170, 1.4) + 0.4 * morro(260, 880, 1, 120) + 0.35 * morro(-120, 250, 1, 130)
base += sul * (46 + 22 * crista)
# Patamares: gente constrói onde é plano. (x, z, altura, raio, quanto sobra do ruído)
PLANOS = [(-150, -340, 38, 120, 2.2), (175, 130, 15, 125, 0.8), (60, 600, 13, 100, 1.6), (-800, 60, 21, 70, 0.8), (-640, -600, 92, 78, 0.6),
          (725, -565, 16.5, 70, 0.6), (820, 120, 17, 80, 0.8), (-880, -335, 98, 26, 0.3), (-500, -832, 136, 24, 0.3), (330, 250, 52, 16, 0.3),
          (-705, 592, 11, 52, 0.8), (800, 622, 27, 22, 0.3), (935, -610, 62, 20, 0.3), (-300, -560, 50, 60, 2.0)]
for x, z, alt, r, sobra in PLANOS:
    # Cume pequeno desce devagar, senão vira um bolo cercado de paredão.
    m = suave(r * (3.4 if r < 30 else 1.75), r * 0.8, np.hypot(GX - x, GZ - z) + entorta * 0.12)
    base = base * (1 - m) + (alt + sobra * colinas) * m
borda = np.maximum(np.abs(GX), np.abs(GZ))
base += suave(930, 1024, borda) * (26 + 14 * crista2) * suave(16, 60, d_agua)

# Brejão: fundo quase na altura da água, com poças abertas e ilhas de chão firme.
irregular = M.grosso(60, 4)
r_brejo = np.minimum(np.hypot((GX - 610) / 190, (GZ - 440) / 125), np.hypot((GX - 500) / 95, (GZ - 610) / 80)) + 0.24 * irregular
ilhas = np.maximum(suave(34, 20, np.hypot(GX - 690, GZ - 395)), suave(26, 14, np.hypot(GX - 545, GZ - 470)))
molhado = suave(1.0, 0.8, r_brejo) * (1 - ilhas)
miudo_g = M.grosso(16, 3)
m = suave(1.8, 0.9, r_brejo)
base = base * (1 - m) + (0.6 + 0.75 * miudo_g * molhado + 2.0 * ilhas) * m
base = np.maximum(base, 0.6 + 0.3 * miudo_g * (1 - molhado) - molhado * 1.0)

# Represa: lago com nível próprio, preso por uma barragem de terra virada para o rio.
NIVEL_LAGO, X_BARRAGEM, CRISTA = 12.0, 470.0, 14.6
lago = np.full_like(GX, 1e3)
for x, z, r in ((560, -335, 92), (655, -400, 105), (740, -350, 120), (800, -250, 95), (690, -270, 85), (880, -380, 70), (520, -330, 60), (640, -480, 52), (860, -170, 48)):
    lago = np.minimum(lago, np.hypot(GX - x, GZ - z) - r)
lago += irregular * 17 + miudo_g * 3
lago = np.maximum(lago, (X_BARRAGEM + 6) - GX)
# Margem suave e bacia; nada em volta pode ficar mais baixo que o espelho d'água.
fundo = NIVEL_LAGO - 1.0 - 5.5 * suave(0, 45, -lago)
margem = NIVEL_LAGO + 0.4 + 0.055 * np.maximum(lago, 0) * 2.4
cerca = suave(70, 8, lago) * (GX > X_BARRAGEM - 4)
base = base * (1 - cerca) + np.clip(base, margem, margem + np.maximum(lago, 0) * 0.22) * cerca
base = np.where((lago < 90) & (GX > X_BARRAGEM), np.maximum(base, NIVEL_LAGO + 0.5 + np.clip(lago, 0, 40) * 0.05), base)
m = suave(5, -8, lago)
base = base * (1 - m) + fundo * m
# Ombreiras: a barragem morre em encosta dos dois lados.
base += (morro(462, -478, 13, 60, 0.7) + morro(462, -196, 12, 58, 0.7)) * suave(30, 60, d_agua)

largura_rio = 8.2 + 2.2 * M.grosso(60, 2)
leito = -1.45 + 0.4 * M.grosso(28, 3) - 0.5 * suave(4, 0, d_rio)
m = suave(largura_rio + 6, largura_rio - 2.5, d_rio) * (GX < X_BARRAGEM - 38)
base = base + (leito - base) * m
m = suave(8.5, 3.0, d_preto + miudo_g * 1.5)
base = base + (-0.75 + 0.25 * miudo_g - base) * m
passo("relevo de base")

# ---------------------------------------------------------------- o vale entra pronto
dados_vale = json.loads((VALE / "pista.json").read_text())
nv = dados_vale["lado"]
ler_vale = lambda nome, tipo, forma: np.frombuffer(zlib.decompress((VALE / nome).read_bytes()), tipo).reshape(forma).astype("f4")
meia = lambda a: (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4
v_alt = meia(ler_vale("altura.r32z", "<f4", (nv, nv)))
v_ctrl = meia(ler_vale("controle.rgbaz", "u1", (nv, nv, 4)) / 255)
v_extra = ler_vale("extra.rgbaz", "u1", (nv // 2, nv // 2, 4)) / 255
kv = nv // 2
iz0, ix0 = int((OZ - 256) / CELULA + LADO / 2), int((OX - 256) / CELULA + LADO / 2)
JV = np.s_[iz0:iz0 + kv, ix0:ix0 + kv]
b_vale = np.maximum(np.abs(X[JV] - OX), np.abs(Z[JV] - OZ))
vias_vale = [np.array(p, float) + (OX, OZ) for p in dados_vale["rotas"].values()]
arv_vale = cKDTree(np.concatenate([np.column_stack([np.interp(np.linspace(0, len(p) - 1, len(p) * 8), np.arange(len(p)), p[:, k]) for k in (0, 1)]) for p in vias_vale]))
# A emenda serpenteia por onde não há nada; perto de estrada do vale, vale o vale até o fim.
dentro = suave(250, 196, b_vale + 20 * AMP(entorta / 46)[JV])
d_est = arv_vale.query(np.column_stack([X[JV][::4, ::4].ravel(), Z[JV][::4, ::4].ravel()]), workers=-1)[0].reshape(kv // 4, kv // 4)
d_est = np.repeat(np.repeat(d_est, 4, 0), 4, 1)
dentro = np.maximum(dentro, suave(34, 16, d_est) * suave(254, 244, b_vale))
# O asfalto da cooperativa sai pelo oeste: ali o vale vale até a borda.
dentro = np.maximum(dentro, suave(255.5, 250, b_vale) * suave(40, 14, np.abs(Z[JV] - 588)) * (X[JV] < OX - 150))
dentro = gaussian_filter(dentro, 5) * suave(256, 251, b_vale)
alt = AMP(base) + 0.35 * MIUDO(9) + 0.12 * MIUDO(3.5, 2)
alt_v = alt[JV].copy()
alt[JV] = alt_v * (1 - dentro) + v_alt * dentro
solo = AMP(gaussian_filter(M.grosso(9, 1) * 0 + base, 3.2))
solo[JV] = solo[JV] * (1 - dentro) + gaussian_filter(v_alt, 9) * dentro
passo("vale embutido")

# ================================================================ estradas
E = {}
ruas = []


# Encosta aberta: a serra desce até a estrada em rampa de gente, em vez de a estrada furar o morro num corte de parede.
# Contas numa grade de 4 m. `piso_vias` guarda até onde o chão pode baixar sem comer as estradas já prontas.
G = 8
xs, zs = X[0], Z[:, 0]
piso_vias = np.full((LADO // G, LADO // G), -1e3)
fora_vale = suave(256, 330, np.maximum(np.abs(X[::G, ::G] - OX), np.abs(Z[::G, ::G] - OZ)))
piso_lago = np.where((GX > X_BARRAGEM - 6) & (lago < 80), NIVEL_LAGO + 1.6, -1e3)[:: GX.shape[0] * G // LADO, :: GX.shape[0] * G // LADO]
TALUDE = {"asfalto": 0.5, "rua": 0.5, "terra": 0.58, "trilha": 0.72}
ONDA_T = AMP(M.grosso(48, 3))[::G, ::G]


def cone(v, inclina):
    """Menor altura a que se chega subindo `inclina` a partir de qualquer ponto da estrada."""
    c = np.full(piso_vias.shape, 1e4)
    i, j = (np.clip(np.round((p + LADO * CELULA / 2) / (G * CELULA)).astype(int), 0, c.shape[0] - 1) for p in (v.z, v.x))
    np.minimum.at(c, (i, j), v.y)
    n = c.shape[0]
    for salto in (32, 16, 8, 4, 2, 1, 1):
        for a, b in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
            for s in (1, -1):
                p, q = a * salto * s, b * salto * s
                if max(abs(p), abs(q)) >= n:
                    continue
                de = np.s_[max(0, -p):n - max(0, p), max(0, -q):n - max(0, q)]
                para = np.s_[max(0, p):n - max(0, -p), max(0, q):n - max(0, -q)]
                c[para] = np.minimum(c[para], c[de] + inclina * G * CELULA * salto * np.hypot(a, b))
    return c


def abrir_encosta(v):
    global alt, solo, piso_vias
    k = TALUDE[v.tipo]
    sobe = cone(v, k)
    longe = cKDTree(np.column_stack([v.x, v.z])[::10]).query(np.column_stack([X[::G, ::G].ravel(), Z[::G, ::G].ravel()]), workers=-1)[0].reshape(sobe.shape)
    teto = sobe + 3.2 + np.minimum(longe * 0.16, 11) * ONDA_T
    teto = np.maximum(np.maximum(teto, piso_vias), piso_lago)
    # Perto do vale o corte some aos poucos: lá o relevo já veio pronto.
    teto = teto * fora_vale + np.maximum(teto, alt[::G, ::G] + 6) * (1 - fora_vale)
    # As prontas seguram o chão em volta delas; a que nasce agora também, para as próximas.
    menos = cone(type("Nega", (), dict(x=v.x, z=v.z, y=-v.y)), 0.85)
    piso_vias = np.maximum(piso_vias, 1.0 - menos)
    mexe = np.argwhere(teto < alt[::G, ::G] + 4)
    if not len(mexe):
        return
    (a0, b0), (a1, b1) = np.maximum(mexe.min(0) - 1, 0), np.minimum(mexe.max(0) + 2, len(sobe) - 1)
    caixa = np.s_[a0 * G:a1 * G, b0 * G:b1 * G]
    w = np.arange(G) / G
    t = teto[a0:a1 + 1, b0:b1 + 1]
    t = (t[:-1, None] * (1 - w[:, None]) + t[1:, None] * w[:, None]).reshape(-1, t.shape[1])
    t = (t[:, :-1, None] * (1 - w) + t[:, 1:, None] * w).reshape(len(t), -1).astype("f4")
    for chao in (alt, solo):
        # Mínimo macio: a crista nova não tem quina.
        h = np.clip(0.5 + (t - chao[caixa]) / 6.0, 0, 1)
        chao[caixa] = t * (1 - h) + chao[caixa] * h - 3.0 * h * (1 - h)


def via(nome, pontos, tipo="terra", pinos=(), **k):
    """Assenta a estrada já emendada nas anteriores e corta o terreno."""
    global alt
    larg = {"asfalto": 3.6, "rua": 3.6, "terra": 2.95, "trilha": 2.1}[tipo]
    v = Via(M, nome, pontos, tipo, k.pop("meia", larg), k.pop("rampa", {"asfalto": 0.08, "rua": 0.08, "terra": 0.13, "trilha": 0.2}[tipo]), k.pop("suavizar", 14.0))
    pinos, soltas = list(pinos), []
    for i in (0, -1):
        p = (v.x[i], v.z[i])
        if any(np.hypot(q[0] - p[0], q[1] - p[1]) < 5 for q in pinos):
            continue
        melhor = min(((o.arvore.query(p)[0], o) for o in E.values()), key=lambda t: t[0], default=(1e9, None))
        if melhor[0] < 6:
            # Boca de estrada: os primeiros metros saem na altura da outra, senão o caminhão descansa a barriga na quina.
            y_boca = melhor[1].y[melhor[1].perto(*p)]
            for metros in (0, 5, 10):
                j = int(np.argmin(np.abs(v.s - (metros if i == 0 else v.s[-1] - metros))))
                pinos.append((v.x[j], v.z[j], y_boca))
        elif arv_vale.query(p)[0] < 6 or np.abs(p[0] - OX) < 250 and np.abs(p[1] - OZ) < 250:
            pinos.append((*p, float(M.ler(alt, *p))))
        else:
            # Ponta solta também é pino: sem ele a estrada inteira herda o desnível da outra ponta.
            soltas.append(p)
    for p in soltas:
        # Se a rampa não alcança o alto do morro, o fim da estrada fica mais baixo.
        y = float(M.ler(solo, *p))
        for q in pinos:
            alcance = 0.85 * v.rampa * abs(v.s[v.perto(q[0], q[1])] - v.s[v.perto(*p)])
            y = float(np.clip(y, q[2] - alcance, q[2] + alcance))
        pinos.append((*p, y))
    # Cruzou uma estrada pronta no meio do caminho: passa na altura dela.
    for o in E.values():
        d, j = o.arvore.query(np.column_stack([v.x, v.z]))
        for i in np.flatnonzero((d < 1.2) & (d <= np.minimum(np.roll(d, 1), np.roll(d, -1)))):
            if 12 < v.s[i] < v.s[-1] - 12 and all(abs(v.s[v.perto(q[0], q[1])] - v.s[i]) > 5 for q in pinos):
                pinos.append((v.x[i], v.z[i], o.y[j[i]]))
    v.assentar(solo, pinos + v.pinos, k.pop("alisar", 14.0))
    abrir_encosta(v)
    c = v.cel
    a = alt[c]
    altura = v.y[v.i].astype("f4")
    corte, aterro = np.clip(a - altura, 0, 9), np.clip(altura - a, 0, 5)
    acost = (2.4 + 1.1 * corte + 2.1 * aterro) if tipo != "trilha" else (1.2 + 0.95 * corte + 1.7 * aterro)
    m = suave(v.meia + 0.5 + acost, v.meia + 0.5, v.dist + treme[c])
    # Estrada feita antes manda no encontro: a nova encosta nela sem cavar.
    antes = perto_via[c]
    vale_d = arv_vale.query(np.column_stack([X[c], Z[c]]), workers=-1)[0]
    m *= suave(2.4, 4.6, np.minimum(antes, vale_d))
    for x, z, raio in k.pop("pular", ()):
        m *= suave(raio, raio + 5, np.hypot(X[c] - x, Z[c] - z))
    v.solta = m
    alt[c] = a * (1 - m) + altura * m
    perto_via[c] = np.minimum(antes, v.dist)
    E[nome] = v
    r = np.gradient(v.y, v.s)
    print(f"   {nome:12s} {v.s[-1]:5.0f} m  rampa {r.max():4.0%}/{r.min():4.0%}  altura {v.y.min():5.1f}..{v.y.max():5.1f}")
    return v


treme = 0.3 * MIUDO(7, 2)
perto_via = np.full_like(alt, 99)
via("asfalto", [(-1035, 612), (-960, 606), (-880, 592), (-800, 597), (-735, 592), (-682, 588), (-664, 589.5)], "asfalto", rampa=0.09, suavizar=6, pinos=[(-664, 589.5, float(M.ler(alt, -662, 590)))])
# Cidade: ruas retas, na mesma altura, antes das estradas que chegam nela.
via("rua_direita", [(75, 130), (120, 130), (170, 130), (220, 130), (272, 130)], "rua", suavizar=0, pinos=[(75, 130, 14.2), (170, 130, 15.0), (272, 130, 15.8)])
via("rua_da_matriz", [(150, 42), (150, 80), (150, 130), (150, 175), (150, 222)], "rua", suavizar=0, pinos=[(150, 42, 14.0), (150, 130, 14.85), (150, 222, 14.9)])
via("porto", [(660, -566), (700, -566), (740, -566), (790, -566)], "terra", suavizar=0, pinos=[(660, -566, 16.6), (790, -566, 16.6)])
Y_PONTE = 3.4
PONTE_ALTA = (64, -152)
via("olaria", [(-790, 596), (-812, 540), (-835, 470), (-812, 400), (-822, 320), (-846, 240), (-828, 160), (-806, 90), (-800, 50)])
via("norte", [(-484, 276), (-498, 230), (-506, 180), (-522, 120), (-505, 60), (-500, 0), (-470, -60), (-420, -110), (-360, -170), (-310, -235), (-240, -285), (-180, -315), (-150, -330)], rampa=0.12)
via("leste", [(-230, 494), (-200, 480), (-165, 476), (-125, 450), (-90, 415), (-50, 380), (-20, 330), (20, 280), (60, 235), (72, 180), (78, 131)], rampa=0.12)
via("serraria", [(-88, 414), (-80, 460), (-50, 500), (-30, 545), (10, 580), (60, 592)])
via("eucalipto", [(60, 592), (110, 575), (150, 530), (165, 470), (205, 420), (215, 350), (190, 290), (155, 255), (150, 221)])
via("serra", [(-478, -45), (-520, -95), (-560, -140), (-600, -165), (-660, -200), (-690, -250), (-650, -300), (-590, -320), (-545, -365), (-570, -430), (-630, -455), (-690, -480), (-700, -535), (-660, -580), (-640, -595)], rampa=0.15)
via("olaria_serra", [(-800, 50), (-779, 28), (-782, -4), (-800, -60), (-760, -110), (-700, -140), (-650, -150), (-600, -165)])
via("fazenda_rio", [(-150, -330), (-90, -315), (-30, -290), (10, -245), (40, -200), (57, -168), (71, -136), (95, -90), (120, -30), (146, 10), (150, 44)], rampa=0.14,
    pinos=[(52, -178, Y_PONTE), (57, -168, Y_PONTE), (71, -136, Y_PONTE), (76, -126, Y_PONTE)], pular=[(PONTE_ALTA[0], PONTE_ALTA[1], 11.5)])
via("vau_norte", [(-128, -318), (-125, -260), (-140, -200), (-118, -140), (-100, -85), (-86, -34), (-70, 15), (-30, 60), (20, 95), (74, 128)], rampa=0.16, pinos=[(-93, -60, 0.8), (-88, -34, -0.6), (-80, -12, 0.8)])
via("chapada", [(-150, -330), (-110, -385), (-50, -430), (20, -440), (90, -425), (160, -440), (230, -425), (300, -440), (370, -450), (430, -440), (470, -425)], rampa=0.14, pinos=[(470, -425, CRISTA + 0.4)])
via("barragem", [(470, -425), (470, -390), (470, -350), (470, -310), (470, -270), (470, -235)], suavizar=0, rampa=0.05, pinos=[(470, -425, CRISTA + 0.4), (470, -400, CRISTA), (470, -330, CRISTA), (470, -262, CRISTA), (470, -235, CRISTA + 0.4)])
via("represa", [(270, 130), (310, 105), (350, 70), (400, 20), (440, -40), (478, -90), (485, -150), (474, -200), (470, -236)], rampa=0.12)
via("beira_lago", [(470, -424), (500, -470), (545, -505), (590, -535), (630, -560), (662, -566)], rampa=0.13)
via("volta_lago", [(788, -566), (840, -545), (900, -510), (950, -450), (965, -370), (955, -290), (930, -210), (915, -120), (880, -40), (850, 40), (825, 100)], rampa=0.14)
via("estacao", [(402, 18), (450, 40), (520, 35), (590, 60), (660, 90), (740, 110), (825, 104)], rampa=0.12)
via("brejao", [(272, 130), (286, 141), (302, 153), (320, 166), (340, 181), (362, 199), (382, 223), (402, 250), (450, 300), (500, 345), (548, 385), (600, 420), (655, 440), (700, 480), (720, 540), (750, 590), (795, 615)], rampa=0.15,
    pinos=[(470, 320, 1.6), (520, 360, 0.75), (560, 393, 0.55), (610, 424, 0.5), (660, 442, 0.6), (690, 470, 1.0)])
via("volta_brejo", [(790, 613), (740, 650), (670, 680), (600, 690), (530, 720), (478, 712), (428, 700), (380, 690), (310, 660), (240, 640), (160, 625), (110, 605), (62, 592)], rampa=0.14, pinos=[(445, 705, 0.7), (428, 700, -0.5), (410, 696, 0.7)])
via("sul", [(60, 592), (40, 640), (-20, 690), (-90, 725), (-170, 750), (-250, 765), (-330, 770), (-370, 764), (-404, 758), (-440, 756), (-500, 745), (-560, 720), (-610, 685), (-650, 650), (-668, 615), (-672, 590)], rampa=0.14,
    pinos=[(-385, 762, 0.8), (-404, 758, -0.55), (-424, 757, 0.8)])
via("antena", [(-692, -252), (-740, -270), (-790, -250), (-830, -215), (-880, -215), (-915, -255), (-900, -300), (-880, -330)], "trilha", rampa=0.24)
via("onca", [(-640, -595), (-590, -640), (-540, -650), (-500, -690), (-450, -720), (-420, -770), (-450, -815), (-498, -830)], "trilha", rampa=0.24)
via("cruzeiro", [(318, 174), (302, 215), (290, 262), (318, 290), (352, 276), (337, 257)], "trilha", rampa=0.26, suavizar=4)
via("ilha", [(655, 440), (672, 418), (688, 398)], "trilha", rampa=0.2, suavizar=2)
via("ilha_oeste", [(500, 345), (512, 400), (530, 440), (545, 468)], "trilha", rampa=0.2, suavizar=4)
via("grota", [(-300, -243), (-320, -330), (-350, -410), (-330, -490), (-302, -555)], "trilha", rampa=0.22)
via("garimpo", [(230, -425), (250, -500), (300, -540), (330, -600), (380, -640)], "trilha", rampa=0.24)
via("morro_leste", [(900, -510), (930, -540), (960, -575), (938, -608)], "trilha", rampa=0.26, suavizar=4)
via("ferrovia", [(824, 104), (816, 124), (822, 148), (874, 162), (910, 210), (930, 280), (925, 350), (890, 400)], "trilha", rampa=0.16)
via("furo", [(-812, 400), (-870, 380), (-930, 400), (-960, 460), (-930, 510)], "trilha", rampa=0.24)
via("pinguela", [(160, 625), (200, 700), (190, 780), (130, 820), (60, 830)], "trilha", rampa=0.24)
passo("estradas")


def sombra(arquivo, h, reduz=4, pontos=True):
    """Vista de cima sombreada, para conferir o relevo sem abrir o jogo."""
    from PIL import Image, ImageDraw
    h = h[::reduz, ::reduz]
    gy, gx_ = np.gradient(h, CELULA * reduz)
    luz = np.clip(0.62 + 0.55 * (gx_ + gy) / np.sqrt(1 + gx_**2 + gy**2), 0.1, 1.2)[..., None]
    t = np.clip(h / 150, 0, 1)[..., None]
    cor = np.array([0.42, 0.5, 0.3]) * (1 - t) + np.array([0.8, 0.72, 0.6]) * t
    agua = (h < 0) | ((h < NIVEL_LAGO) & (AMP(lago)[::reduz, ::reduz] < 3))
    cor = np.where(agua[..., None], np.array([0.2, 0.35, 0.42]), cor) * luz
    img = Image.fromarray((np.clip(cor, 0, 1) * 255).astype("u1"))
    d = ImageDraw.Draw(img)
    for v in E.values():
        d.line([((x + 1024) / CELULA / reduz, (z + 1024) / CELULA / reduz) for x, z in zip(v.x[::6], v.z[::6])], fill=(200, 60, 30) if v.tipo != "trilha" else (240, 200, 60), width=2)
        d.text(((v.x[len(v.x) // 2] + 1024) / CELULA / reduz, (v.z[len(v.x) // 2] + 1024) / CELULA / reduz), v.nome, fill=(255, 255, 255))
    img.save(arquivo)


if "--relevo" in sys.argv:
    sombra(sys.argv[1], alt)
    raise SystemExit

# ================================================================ pátios e construções
def y_em(x, z):
    return float(M.ler(alt, x, z))


# (x, z, rumo, largura, comprimento, altura, piso: 0 terra, 1 asfalto, 2 calçamento, 3 cascalho)
PATIOS = [(178, 118, 0, 34, 20, 15.0, 2), (232, 152, 0, 46, 26, 15.4, 0), (110, 152, 0, 34, 26, 14.6, 0),
          (-150, -352, 0, 74, 40, 38.0, 0), (-205, -345, 0, 24, 40, 38.0, 0), (62, 618, 0, 92, 46, 13.0, 0), (-800, 32, 0, 56, 44, 21.0, 0),
          (-640, -610, 0, 84, 56, 92.0, 3), (735, -545, 0, 60, 20, 16.5, 0), (845, 122, 0, 60, 26, 17.0, 0), (484, -232, 0, 18, 22, 15.0, 0),
          (-880, -338, 0, 18, 16, None, 0), (-502, -834, 0, 16, 16, None, 0), (330, 250, 0, 15, 15, None, 0), (803, 620, 0, 17, 17, None, 0), (936, -611, 0, 16, 14, None, 0),
          (-300, -562, 0, 26, 22, 50.0, 0), (385, -645, 0, 22, 18, None, 0), (886, 405, 0, 24, 16, None, 0), (-928, 514, 0, 20, 18, None, 0), (56, 832, 0, 20, 18, None, 0), (690, 392, 0, 20, 18, 2.3, 0), (546, 472, 0, 16, 14, 2.1, 0)]
# Carcaças de veículo: (estrada, perto de, distância da beira, giro, fundo do barro em volta). Cada uma num chão que dê para trabalhar.
CARCACAS = dict(c_brejao=("brejao", 596, 418, 7.5, 24, 0.62), c_olaria=("olaria_serra", -800, -72, 7.0, 160, 0.30), c_chapada=("chapada", 205, -432, 7.0, 200, 0.2),
                c_volta=("volta_brejo", 478, 712, 7.0, 30, 0.45), c_vau=("vau_norte", -78, -8, 7.5, 15, 0.3), c_eucalipto=("eucalipto", 168, 470, 7.0, 190, 0.45))
for via_, x, z, d, giro, _ in CARCACAS.values():
    v = E[via_]
    ax, az, r = v.ao_lado(x, z, d)
    PATIOS.append((ax, az, r, 6, 11, float(v.y[v.perto(x, z)]) - 0.15, 0))
patios = np.full_like(alt, 99)
calcada, duro_p, cascalho_p = np.zeros_like(alt), np.zeros_like(alt), np.zeros_like(alt)
bordo = 0.25 * MIUDO(2.6, 2)
for x, z, r, lx, lz, y, piso in PATIOS:
    s, jx, jz = M.janela(x, z, max(lx, lz) * 0.75 + 16)
    d = M.caixa(jx, jz, x, z, r, lx, lz)
    y = y_em(x, z) if y is None else y
    longe = suave(1.0, 5.0, perto_via[s])
    m = suave(9.0, 0.0, d) * np.maximum(longe, suave(0.4, 0, np.abs(alt[s] - y)))
    alt[s] = alt[s] * (1 - m) + y * m
    patios[s] = np.minimum(patios[s], d)
    alvo = {1: duro_p, 2: calcada, 3: cascalho_p}.get(piso)
    if alvo is not None:
        alvo[s] = np.maximum(alvo[s], suave(0.25, -0.25, d + bordo[s]))

# Rumo = para onde a frente olha (0 = norte, 90 = oeste).
CONSTRUCOES = [("matriz", 176, 92, 180, 12, 24), ("coreto", 183, 119, 0, 6, 6), ("venda", 130, 112, 180, 9, 8), ("bomba", 262, 141.5, 0, 3, 2.4), ("oficina", 232, 157, 0, 18, 10), ("caixa_dagua", 262, 168, 0, 4, 4),
               ("escritorio", 106, 143, 0, 8, 6), ("galpao", 112, 160, 0, 26, 14), ("posto", 214, 111, 180, 11, 8),
               ("casarao", -150, -372, 180, 22, 14), ("silo", -196, -362, 180, 9, 9), ("silo", -207, -362, 180, 9, 9), ("galpao", -205, -338, 270, 26, 14), ("paiol", -122, -352, 90, 6, 5), ("casa_c", -116, -366, 180, 7.5, 7.5), ("caixa_dagua", -178, -374, 0, 4, 4), ("curral", -176, -300, 0, 22, 14),
               ("serraria", 76, 634, 0, 30, 14), ("escritorio", 30, 612, 270, 8, 6), ("casa_b", 111, 634, 0, 9, 7), ("casa_c", 125, 629, 0, 7.5, 7.5), ("oficina", 24, 634, 0, 18, 10),
               ("olaria", -800, 22, 180, 26, 16), ("casa_a", -768, 44, 90, 9, 8), ("paiol", -822, 44, 270, 6, 5),
               ("britador", -652, -624, 180, 16, 10), ("escritorio", -612, -606, 90, 8, 6), ("abrigo", -676, -600, 270, 4, 2),
               ("casa_b", 676, -552, 0, 9, 7), ("casa_a", 694, -552, 0, 9, 8), ("venda", 716, -551, 0, 9, 8), ("casa_c", 736, -552, 0, 7.5, 7.5), ("casa_b", 772, -551, 0, 9, 7), ("bomba", 754, -558, 0, 3, 2.4),
               ("casa_a", 684, -580, 180, 9, 8), ("casa_c", 706, -581, 180, 7.5, 7.5), ("casa_b", 762, -581, 180, 9, 7), ("pier", 712, -513, 180, 4, 18),
               ("estacao", 846, 128, 0, 26, 10), ("caixa_dagua", 872, 122, 0, 4, 4), ("casa_a", 806, 132, 0, 9, 8), ("vertedouro", 470, -330, 0, 14, 12),
               ("torre_radio", -882, -343, 180, 4, 4), ("mirante", -504, -838, 180, 5, 5), ("cruzeiro", 326, 245, 180, 3, 3), ("mirante", 806, 624, 45, 5, 5), ("mirante", 940, -614, 45, 5, 5), ("mirante", 488, -226, 90, 5, 5),
               ("tapera", -306, -567, 200, 8, 7), ("tapera", 390, -650, 160, 8, 7), ("tapera", -934, 519, 60, 8, 7), ("tapera", 893, 410, 100, 8, 7), ("tapera", 50, 838, 210, 8, 7)]
# Casas de rua: uma ao lado da outra, de frente para a calçada, cor e modelo variados.
tipos = [("casa_a", 9, 8), ("casa_b", 9, 7), ("casa_c", 7.5, 7.5)]
ocup = [(c[1], c[2], max(c[4], c[5]) * 0.5) for c in CONSTRUCOES] + [(178, 118, 15), (232, 152, 24), (110, 152, 18)]
k = 0
for via_, a, b, lado in (("rua_direita", 82, 268, -1), ("rua_direita", 82, 212, 1), ("rua_da_matriz", 44, 118, -1), ("rua_da_matriz", 44, 78, 1), ("rua_da_matriz", 142, 218, -1), ("rua_da_matriz", 142, 218, 1)):
    q = a + 5
    while q < b - 4:
        nome, lx, lz = tipos[(k * 7 + 2) % 3]
        rec = 3.6 + 2.6 + lz / 2
        x, z, r = (q, 130 + lado * rec, 180 if lado < 0 else 0) if via_ == "rua_direita" else (150 + lado * rec, q, 270 if lado < 0 else 90)
        cruza = abs(x - 150) < 12 if via_ == "rua_direita" else abs(z - 130) < 13
        if not cruza and all(np.hypot(x - o[0], z - o[1]) > lx * 0.55 + o[2] for o in ocup):
            CONSTRUCOES.append((nome, x, z, r, lx, lz))
            ocup.append((x, z, lx * 0.5))
        k += 1
        q += lx + 3.4 + (k % 3) * 1.1
# Sítios espalhados: dão vida à estrada entre uma região e outra.
for x, z, r, t in ((-545, 90, 250, "casa_c"), (-300, -190, 60, "casa_b"), (-24, 303, 240, "casa_a"), (-70, 520, 250, "casa_b"), (232, 395, 80, "casa_c"), (360, 105, 200, "casa_a"),
                   (560, 12, 180, "casa_b"), (110, -470, 180, "casa_a"), (980, -300, 90, "casa_c"), (-845, 330, 270, "casa_b"), (-460, 772, 0, "casa_a"), (-120, -210, 280, "casa_b"), (330, 685, 200, "casa_c")):
    CONSTRUCOES += [(t, x, z, r, 9, 8), ("paiol", x + 13 * np.cos(np.radians(r)), z - 13 * np.sin(np.radians(r)), r, 6, 5)]
construcoes, predios = [], np.full_like(alt, 99)
for tipo, x, z, r, lx, lz in CONSTRUCOES:
    s, jx, jz = M.janela(x, z, max(lx, lz) + 14)
    d = M.caixa(jx, jz, x, z, r, lx, lz)
    y = float(np.median(alt[s][d < 0]))
    if tipo == "vertedouro":
        y = CRISTA
    elif tipo == "pier":
        y = NIVEL_LAGO + 0.55
    else:
        m = suave(6.0, 0.8, d) * suave(2.0, 4.5, perto_via[s])
        alt[s] = alt[s] * (1 - m) + y * m
        predios[s] = np.minimum(predios[s], d)
    construcoes.append(dict(tipo=tipo, x=round(float(x), 2), y=round(y, 3), z=round(float(z), 2), rumo=r))
passo("pátios e construções")

# ================================================================ pisos
franja = 0.55 * MIUDO(3.6, 3)
fr4 = 0.7 * MIUDO(5.5, 3)
pista, firme_v, tufo = np.zeros_like(alt), np.zeros_like(alt), np.zeros_like(alt)
for v in E.values():
    c = v.cel
    f = suave(v.meia + 0.9, v.meia - 0.4, v.dist + franja[c])
    if "fazenda_rio" == v.nome:
        f *= suave(8.5, 11.5, np.hypot(X[c] - PONTE_ALTA[0], Z[c] - PONTE_ALTA[1]))
    pista[c] = np.maximum(pista[c], f)
    if v.tipo == "asfalto":
        duro_p[c] = np.maximum(duro_p[c], suave(3.5, 3.3, v.dist + bordo[c] * 0.5))
    elif v.tipo == "rua":
        calcada[c] = np.maximum(calcada[c], suave(3.75, 3.5, v.dist + bordo[c] * 0.4))
    forca = {"trilha": 0.85, "terra": 0.42}.get(v.tipo, 0)
    tufo[c] = np.maximum(tufo[c], suave(0.55, 0.2, v.dist + 0.35 * franja[c]) * forca)
duro = np.maximum(duro_p, calcada)
firme = 1 - duro

lama = np.zeros_like(alt)
# (estrada, de, até, fundo, meia largura): do barro que escorrega ao que engole eixo.
ATOLEIROS = [("norte", (-505, 60), (-500, 5), 0.32, 3.4), ("norte", (-370, -160), (-330, -210), 0.40, 3.6), ("leste", (-150, 465), (-110, 440), 0.34, 3.6), ("leste", (0, 305), (35, 265), 0.42, 3.6),
             ("serraria", (-70, 478), (-40, 520), 0.55, 3.8), ("eucalipto", (160, 500), (180, 445), 0.50, 3.8), ("olaria", (-822, 440), (-815, 390), 0.36, 3.6), ("olaria_serra", (-795, -40), (-770, -100), 0.55, 3.8),
             ("serra", (-550, -130), (-590, -160), 0.45, 3.6), ("serra", (-640, -305), (-600, -318), 0.50, 3.6), ("vau_norte", (-122, -150), (-104, -95), 0.55, 3.8), ("vau_norte", (-60, 25), (-20, 68), 0.66, 4.0),
             ("chapada", (0, -440), (60, -432), 0.62, 4.0), ("chapada", (180, -438), (225, -426), 0.70, 4.2), ("chapada", (330, -446), (380, -450), 0.55, 3.8), ("represa", (420, -10), (455, -62), 0.46, 3.8),
             ("beira_lago", (520, -488), (560, -515), 0.52, 3.8), ("volta_lago", (960, -400), (962, -330), 0.60, 4.0), ("volta_lago", (905, -90), (880, -40), 0.52, 3.8), ("estacao", (540, 42), (600, 65), 0.50, 3.8),
             ("brejao", (430, 285), (480, 330), 0.62, 4.2), ("brejao", (500, 345), (560, 393), 0.86, 4.8), ("brejao", (575, 405), (640, 436), 1.0, 5.0), ("brejao", (668, 448), (700, 482), 0.80, 4.6),
             ("volta_brejo", (640, 688), (590, 692), 0.72, 4.4), ("volta_brejo", (500, 718), (455, 707), 0.85, 4.6), ("volta_brejo", (400, 694), (366, 683), 0.62, 4.0), ("sul", (-30, 695), (-80, 722), 0.55, 3.8),
             ("sul", (-250, 765), (-320, 770), 0.66, 4.0), ("sul", (-450, 755), (-510, 742), 0.70, 4.2), ("ilha", (657, 438), (680, 408), 0.70, 3.2), ("ilha_oeste", (508, 380), (532, 445), 0.66, 3.2), ("grota", (-335, -370), (-350, -420), 0.55, 3.0),
             ("garimpo", (255, -510), (290, -535), 0.60, 3.0), ("ferrovia", (922, 240), (932, 300), 0.62, 3.0), ("furo", (-900, 385), (-945, 415), 0.58, 3.0), ("pinguela", (202, 720), (185, 785), 0.62, 3.0), ("onca", (-560, -648), (-520, -668), 0.45, 2.8)]
for nome, a, b, fundo_, m2 in ATOLEIROS:
    v = E[nome]
    c = v.cel
    # Na ladeira a água escorre: sobra barro liso, não atoleiro.
    seca = 0.12 + 0.88 * suave(0.15, 0.07, np.abs(np.gradient(v.y, v.s)))[v.i]
    lama[c] = np.maximum(lama[c], fundo_ * seca * v.trecho(a, b) * suave(m2 + 1.6, m2 - 0.8, v.dist + franja[c]))
for via_, x, z, d, _, fundo_ in CARCACAS.values():
    ax, az, r = E[via_].ao_lado(x, z, d)
    c, jx, jz = M.janela(ax, az, 9)
    lama[c] = np.maximum(lama[c], fundo_ * suave(6.0, 3.0, np.hypot(jx - ax, jz - az) + franja[c]))
molhado_f = AMP(molhado)
lama = np.maximum(lama, molhado_f * np.clip(0.5 + 0.8 * MIUDO(7, 3), 0, 0.95) * suave(1.0, 0.3, alt))
lama = np.maximum(lama, 0.26 * np.clip(LARGO(14, 3) * 1.8 - 0.6, 0, 1) * pista * suave(60, 25, alt))
d_agua_f = AMP(d_agua)
d_rio_f = AMP(d_rio)
lago_f = AMP(lago)
beira = suave(1.1, 0.1, np.abs(alt - 0.3)) * suave(20, 10, d_agua_f) + suave(0.9, 0.1, np.abs(alt - NIVEL_LAGO - 0.2)) * suave(16, 6, lago_f)
lama = np.clip(np.maximum(lama, 0.24 * np.clip(beira, 0, 1)), 0, 1) * firme

gz, gx = np.gradient(gaussian_filter(alt, 1.2), CELULA)
inclina = np.hypot(gx, gz)
del gx, gz
pedreira = suave(92, 50, np.hypot(X + 640, Z + 625) + 10 * LARGO(30, 3))
largura_f = AMP(largura_rio)
cascalho = suave(largura_f + 1.6, largura_f - 1.0, d_rio_f + franja) * (X < X_BARRAGEM - 30)
rocha = suave(0.78, 1.12, inclina + 0.22 * MIUDO(8, 2) + 0.16 * suave(70, 130, alt)) * suave(6, 13, perto_via) * suave(5, 14, np.minimum(patios, predios)) * suave(12, 24, d_agua_f)
rocha = np.maximum(rocha, pedreira * suave(0.3, 0.55, inclina + 0.2 * MIUDO(8, 2)))
laje = np.zeros_like(alt)
for nome, a, b, f_ in (("serra", (-560, -400), (-600, -445), 0.75), ("serra", (-690, -240), (-672, -285), 0.7), ("onca", (-440, -735), (-425, -790), 0.9), ("antena", (-880, -215), (-914, -262), 0.9),
                       ("morro_leste", (945, -555), (958, -585), 0.85), ("cruzeiro", (318, 290), (350, 275), 0.8), ("garimpo", (320, -585), (365, -632), 0.85), ("volta_lago", (930, -210), (922, -160), 0.7)):
    v = E[nome]
    c = v.cel
    laje[c] = np.maximum(laje[c], f_ * v.trecho(a, b, 5) * suave(v.meia + 2.6, v.meia + 0.4, v.dist))
barragem_d = np.abs(X - X_BARRAGEM)
enroca = suave(26, 22, barragem_d) * suave(3.6, 4.6, barragem_d) * suave(-425, -415, Z) * suave(-235, -245, Z) * (X > X_BARRAGEM) * suave(CRISTA, CRISTA - 0.8, alt)
pedra = np.maximum.reduce([cascalho * 0.85, rocha, laje * 0.85, cascalho_p * 0.75, enroca, pedreira * 0.5 * (1 - pista)]) * firme * (1 - np.minimum(1, lama * 3) * 0.8)
barranco = np.maximum(suave(0.6, 0.92, inclina + 0.18 * MIUDO(3, 3)) * suave(12, 7, perto_via), 0.0) * (1 - pista)
del rocha

# Mata fechada, capoeira, pasto e lavoura em manchas; à beira d'água sempre há mata.
mosaico = AMP(M.grosso(170, 4))
mata = suave(-0.10, 0.26, mosaico + 0.22 * AMP(suave(40, 110, base)) - 0.04)
mata = np.maximum(mata, 0.9 * suave(34, 18, d_agua_f) * suave(9, 14, d_agua_f))
mata = np.maximum(mata, AMP(suave(925, 985, borda)))
mata *= suave(150, 124, alt + 7 * LARGO(40, 2))  # campo de altitude no topo
irr_f = AMP(irregular)
for x, z, r in ((175, 130, 108), (-150, -335, 100), (62, 612, 66), (-800, 40, 44), (-640, -610, 82), (725, -560, 66), (835, 118, 52), (470, -330, 95), (330, 252, 24), (-880, -335, 18), (-500, -833, 16), (803, 620, 18), (936, -610, 18),
                (-300, -560, 20), (385, -645, 18), (886, 405, 18), (-928, 512, 17), (56, 832, 17)) + tuple((c[1], c[2], 15) for c in CONSTRUCOES if c[0] == "paiol"):
    s, jx, jz = M.janela(x, z, r * 1.5 + 12)
    mata[s] *= suave(r * 0.82, r * 1.12, np.hypot(jx - x, jz - z) + 11 * irr_f[s])
# Talhão de eucalipto da serraria e cafezal da fazenda: fileira plantada, sem mata embaixo.
eucalipto = suave(4, -4, np.minimum(M.caixa(X, Z, 215, 560, 12, 130, 190), M.caixa(X, Z, -40, 610, -8, 90, 80)) + 5 * irr_f)
cafezal = suave(3, -3, np.minimum(M.caixa(X, Z, -60, -372, 8, 90, 74), M.caixa(X, Z, -225, -415, -10, 110, 66)) + 3 * irr_f) * suave(0.45, 0.3, inclina)
mata *= (1 - eucalipto) * (1 - cafezal)
mata *= suave(3.4, 6.5, perto_via + fr4) * (1 - molhado_f * 0.7) * suave(0.3, 0.9, alt) * suave(2.0, 5.0, predios) * suave(1.0, 5.0, patios) * suave(0, 5, lago_f) * suave(30, 38, np.where((Z > -430) & (Z < -230), barragem_d, 99))

fora = (1 - pista) * firme
grama = fora * (1 - pedra) * (1 - barranco) * suave(0.05, 0.6, alt + 0.2 * franja) * suave(-0.75, 0.35, LARGO(24, 4) + 0.5)
grama = np.maximum(grama, 0.85 * molhado_f * suave(0.2, 0.55, alt) * fora)
grama *= (1 - 0.85 * mata) * (1 - 0.55 * eucalipto) * (1 - np.minimum(1, lama * 3)) * suave(0.2, 1.6, predios + 0.8 * franja) * suave(NIVEL_LAGO - 0.1, NIVEL_LAGO + 0.3, np.where(lago_f < 5, alt, 99))
grama *= suave(-0.5, 2.5, patios + 2 * fr4) * (1 - 0.6 * cafezal)
grama = np.maximum(grama, tufo * firme * (1 - np.minimum(1, lama * 4)) * (1 - pedra) * suave(0.0, 0.4, LARGO(18, 2) + 0.3))
folhico = np.clip(mata * 1.1 * (1 - pedra * 0.5) + 0.55 * eucalipto * fora, 0, 1)
rasteira = np.clip(mata * suave(-0.5, 0.3, LARGO(16, 3) + 0.1) + 0.7 * molhado_f * suave(0.3, 0.6, alt) * fora, 0, 1) * (1 - barranco)
passo("pisos e mata")

# ---------------------------------------------------------------- detalhe de pista
fino, medio = MIUDO(1.8, 2), MIUDO(3.5, 2)
muita = suave(0.05, 0.5, lama)
detalhe = 0.022 * fino * firme + 0.05 * medio * fora + muita * (0.05 * fino + 0.10 * MIUDO(8, 2)) * np.maximum(pista, 0.3)
detalhe -= 0.10 * np.clip(MIUDO(5.5, 2) * 1.8 - 1.0, 0, 1) * pista * (1 - muita) * firme
detalhe += laje * 0.18 * np.abs(MIUDO(2.2, 3)) + barranco * 0.22 * medio + pedra * (1 - pista) * 0.12 * fino + pedreira * 0.15 * medio * (1 - pista)
for v in E.values():
    if v.tipo in ("asfalto", "rua"):
        continue
    c = v.cel
    bitola = 0.98 if v.tipo == "terra" else 0.84
    detalhe[c] -= 0.07 * np.exp(-((np.abs(v.lateral) - bitola) / 0.32) ** 2) * suave(v.meia, v.meia - 1, v.dist) * v.solta * firme[c]
# Costela de vaca e valeta de enxurrada nas estradas longas.
for nome, a, b in (("represa", (330, 90), (390, 28)), ("volta_lago", (956, -290), (935, -220)), ("chapada", (100, -426), (150, -438)), ("olaria", (-838, 210), (-824, 150))):
    v = E[nome]
    detalhe[v.cel] += 0.04 * v.trecho(a, b, 8) * suave(3.0, 1.6, v.dist) * np.sin(v.ao_longo * 2 * np.pi / 2.6)
for nome, a, b in (("serra", (-660, -200), (-690, -250)), ("serra", (-690, -480), (-690, -540)), ("antena", (-740, -270), (-820, -220)), ("vau_norte", (-140, -200), (-120, -145)), ("volta_lago", (900, -510), (948, -455))):
    v = E[nome]
    detalhe[v.cel] += v.trecho(a, b, 8) * suave(4.0, 2.2, v.dist) * (0.08 * np.sin(v.ao_longo * 2 * np.pi / 4.4 + v.lateral * 1.2) - 0.16 * np.exp(-((v.lateral - 0.5 * np.sin(v.ao_longo / 7)) / 0.4) ** 2))
limpo = np.ones_like(alt)
limpo[JV] = 1 - dentro
alt += detalhe * limpo * suave(0.0, 0.6, predios)
del detalhe

# O vale traz os próprios pisos; as estradas novas passam por cima deles.
nova = np.zeros_like(v_alt)
for v in E.values():
    s_ = (v.cel[0] - iz0, v.cel[1] - ix0)
    ok = (s_[0] >= 0) & (s_[0] < kv) & (s_[1] >= 0) & (s_[1] < kv)
    a, b = s_[0][ok], s_[1][ok]
    nova[a, b] = np.maximum(nova[a, b], (suave(v.meia + 3.5, v.meia + 1.0, v.dist) * suave(3.0, 7.0, arv_vale.query(np.column_stack([X[v.cel], Z[v.cel]]))[0]))[ok])
peso_v = dentro * (1 - nova)


def do_vale(m, canal, por_cima=False):
    m[JV] = m[JV] * (1 - peso_v) + canal * peso_v
    return m


duro, lama, pedra, grama = (do_vale(m, v_ctrl[..., i]) for i, m in enumerate((duro, lama, pedra, grama)))
ctrl = (np.clip(np.stack([duro, lama, pedra, grama], -1), 0, 1) * 255 + 0.5).astype("u1")
junta = lambda m: (m[::2, ::2] + m[1::2, ::2] + m[::2, 1::2] + m[1::2, 1::2]) / 4
extra = np.stack([junta(m) for m in (folhico, rasteira, calcada, molhado_f)], -1)
jv = np.s_[iz0 // 2:(iz0 + kv) // 2, ix0 // 2:(ix0 + kv) // 2]
pv = junta(peso_v)[..., None]
extra[jv] = extra[jv] * (1 - pv) + ((v_extra[::2, ::2] + v_extra[1::2, ::2] + v_extra[::2, 1::2] + v_extra[1::2, 1::2]) / 4) * pv
passo("vale por cima")
exec((Path(__file__).resolve().parent / "gerar_serra_objetos.py").read_text())
