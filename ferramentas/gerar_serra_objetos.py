"""Segunda metade de gerar_serra.py: tudo que tem lugar no mapa, e a gravação dos arquivos.

É executado dentro de gerar_serra.py (usa os mapas que ele deixou prontos)."""

alt = gaussian_filter(alt, 0.55)
na = lambda x, z: float(M.ler(alt, x, z))
y_vale = lambda x, z: float(v_alt[int(np.clip(round((z - OZ + 255.75) / CELULA), 0, kv - 1)), int(np.clip(round((x - OX + 255.75) / CELULA), 0, kv - 1))])


def muda(x, y, z):
    """Leva um ponto do vale para o mapa grande, corrigindo a altura onde o chão mudou."""
    gx_, gz_ = x + OX, z + OZ
    return round(gx_, 3), round(y + na(gx_, gz_) - y_vale(gx_, gz_), 3), round(gz_, 3)


livre_via = lambda x, z, d: float(M.ler(perto_via, x, z)) > d
# ---------------------------------------------------------------- pedras
pedras, grade_p = [], {}


def por_pedra(x, z, esc, enterrar, y=None):
    c = (int(x // 6), int(z // 6))
    for i in range(c[0] - 1, c[0] + 2):
        for j in range(c[1] - 1, c[1] + 2):
            if any(np.hypot(x - o[0], z - o[1]) < (esc + o[2]) * 0.8 for o in grade_p.get((i, j), ())):
                return
    grade_p.setdefault(c, []).append((x, z, esc))
    pedras.append([round(float(v), 3) for v in (x, na(x, z) - esc * enterrar, z, esc, rng.uniform(0, 360), rng.uniform(-14, 14))] + [int(rng.integers(0, 4))])


for p in dados_vale["pedras"]:
    x, y, z = muda(*p[:3])
    if livre_via(x, z, 4.0) and max(abs(p[0]), abs(p[2])) < 246:
        pedras.append([x, y, z] + p[3:])
        grade_p.setdefault((int(x // 6), int(z // 6)), []).append((x, z, p[3]))
for nome, a, b, n in (("serra", (-560, -400), (-600, -445), 20), ("serra", (-690, -240), (-672, -285), 16), ("onca", (-440, -735), (-425, -790), 26), ("antena", (-880, -215), (-914, -262), 24), ("morro_leste", (945, -555), (958, -585), 14),
                      ("cruzeiro", (318, 290), (350, 275), 12), ("garimpo", (320, -585), (365, -632), 20), ("volta_lago", (930, -210), (922, -160), 14)):
    v = E[nome]
    ia, ib = sorted((v.perto(*a), v.perto(*b)))
    for _ in range(n):
        i, d = rng.integers(ia, ib), rng.uniform(-1, 1) * (v.meia + 0.3)
        por_pedra(v.x[i] - v.tz[i] * d, v.z[i] + v.tx[i] * d, rng.uniform(0.18, 0.38), 0.42)
P = rng.uniform(-1010, 1010, (110000, 2))
fora_vale = ~((np.abs(P[:, 0] - OX) < 240) & (np.abs(P[:, 1] - OZ) < 240))
P = P[fora_vale]
dv, dr, roc, pr, lg, yy = (M.ler(m_, P[:, 0], P[:, 1]) for m_ in (perto_via, d_agua_f, pedra, np.minimum(predios, patios), lago_f, alt))
chance = np.where(dr < 15, 0.42, 0.012 + 0.34 * roc * suave(0.3, 0.8, roc) + 0.05 * suave(80, 130, yy)) * (lg > 1)
for x, z in P[(dv > 5.0) & (pr > 3) & (rng.random(len(P)) < chance)]:
    if len(pedras) < 4200:
        por_pedra(x, z, rng.uniform(0.25, 1.0) if M.ler(d_agua_f, x, z) < 14 else rng.uniform(0.45, 2.1), 0.35)
passo(f"{len(pedras)} pedras")

# ---------------------------------------------------------------- árvores: ver as espécies em arvores.gd
arvores, grelha = [], {}
ESPACO = (6.0, 7.0, 9.2, 6.4, 4.4, 4.0, 3.2, 2.5)


def livre(x, z, r):
    cx, cz = int(x // 8), int(z // 8)
    for i in range(cx - 1, cx + 2):
        for j in range(cz - 1, cz + 2):
            for ax, az, ar in grelha.get((i, j), ()):
                if (x - ax) ** 2 + (z - az) ** 2 < ((r + ar) * 0.5) ** 2:
                    return False
    grelha.setdefault((cx, cz), []).append((x, z, r))
    return True


def por_arvore(x, z, tipo, esc, giro=None):
    if livre(x, z, ESPACO[tipo] * esc):
        volta = min(na(x + a * 0.5 * esc, z + b * 0.5 * esc) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        arvores.append([round(float(v), 2) for v in (x, min(na(x, z) - 0.12, volta), z, esc, rng.uniform(0, 360) if giro is None else giro)] + [int(tipo)])


for a in dados_vale["arvores"]:
    x, y, z = muda(*a[:3])
    if max(abs(a[0]), abs(a[2])) < 236 and livre_via(x, z, 5.2) and livre(x, z, ESPACO[a[5]] * a[3] * 0.8):
        arvores.append([round(x, 2), round(y, 2), round(z, 2), round(a[3], 2), round(a[4]), a[5]])
# Praça, terreiro da fazenda, orla e estação: escolhidas a dedo.
for x, z, t, e in ((166, 112, 2, 1.1), (190, 110, 5, 1.0), (191, 125, 5, 1.05), (166, 125, 1, 0.85), (186, 104, 5, 0.95), (-165, -364, 5, 1.15), (-135, -364, 5, 1.1), (-165, -352, 5, 1.0), (-135, -352, 5, 1.0), (-112, -345, 2, 1.0), (-186, -330, 1, 1.0),
                   (668, -536, 6, 1.0), (671, -533, 6, 0.9), (745, -533, 5, 1.0), (752, -528, 5, 0.9), (690, -528, 1, 0.8), (782, -535, 2, 0.8), (-776, 52, 6, 1.0), (-772, 50, 6, 1.1), (820, 140, 2, 0.9), (862, 138, 5, 1.0), (95, 648, 6, 1.0), (92, 652, 6, 1.0), (-318, -556, 2, 1.0), (128, 178, 1, 0.9), (208, 182, 0, 0.9)):
    if livre_via(x, z, 4.6):
        por_arvore(x, z, t, e)
# Eucalipto em linha, a cada 3,4 m.
for cxz, rumo_, lx, lz in (((215, 560), 12, 126, 186), ((-40, 610), -8, 86, 76)):
    a = np.radians(rumo_)
    for u in np.arange(-lx / 2, lx / 2, 4.6):
        for w in np.arange(-lz / 2, lz / 2, 3.3):
            x = cxz[0] + u * np.cos(a) + w * np.sin(a) + rng.normal(0, 0.12)
            z = cxz[1] - u * np.sin(a) + w * np.cos(a) + rng.normal(0, 0.12)
            if M.ler(eucalipto, x, z) > 0.5 and livre_via(x, z, 5.0) and M.ler(patios, x, z) > 4 and M.ler(predios, x, z) > 4 and rng.random() < 0.96:
                por_arvore(x, z, 7, rng.uniform(0.82, 1.08))
P = rng.uniform(-1016, 1016, (330000, 2))
P = P[~((np.abs(P[:, 0] - OX) < 236) & (np.abs(P[:, 1] - OZ) < 236))]
m_, dv, dr, y, pa, inc, pp, lg = (M.ler(q, P[:, 0], P[:, 1]) for q in (mata, perto_via, d_agua_f, alt, np.minimum(predios, patios), inclina, molhado_f, lago_f))
eu, cf = M.ler(eucalipto, P[:, 0], P[:, 1]), M.ler(cafezal, P[:, 0], P[:, 1])
sorte, qual = rng.random(len(P)), rng.random(len(P))
serve = (dv > 5.4) & (pa > 4.5) & (y > 0.45) & (inc < 1.1) & (lg > 2) & (eu < 0.1) & (cf < 0.1)
serve &= sorte < m_ ** 1.5 * 0.8 + 0.010 * (m_ < 0.2) * (dv > 8) * (y < 120) + 0.03 * pp
for i in np.flatnonzero(serve):
    q = qual[i]
    if pp[i] > 0.3:
        t = 5 if q < 0.7 else 4
    elif m_[i] < 0.2:
        t = 2 if q < 0.35 else (1 if q < 0.75 else 5)
    elif m_[i] < 0.75 or dr[i] < 24:
        t = 4 if q < 0.28 else (5 if q < 0.45 else (0 if q < 0.75 else (1 if q < 0.92 else 6)))
    else:
        t = 0 if q < 0.42 else (3 if q < 0.60 else (1 if q < 0.76 else (5 if q < 0.90 else (4 if q < 0.95 else 2))))
    por_arvore(P[i, 0], P[i, 1], t, rng.uniform(0.72, 1.22))
passo(f"{len(arvores)} árvores {np.bincount([a[5] for a in arvores])}")

# Pé de café: fileira a cada 3,2 m seguindo o talhão, planta a cada 1,1 m.
cafe = []
for cxz, rumo_, lx, lz in (((-60, -372), 8, 86, 70), ((-225, -415), -10, 106, 62)):
    a = np.radians(rumo_)
    for u in np.arange(-lx / 2, lx / 2, 3.2):
        for w in np.arange(-lz / 2, lz / 2, 1.15):
            x = cxz[0] + u * np.cos(a) + w * np.sin(a) + rng.normal(0, 0.06)
            z = cxz[1] - u * np.sin(a) + w * np.cos(a) + rng.normal(0, 0.06)
            if M.ler(cafezal, x, z) > 0.5 and livre_via(x, z, 4.6) and M.ler(patios, x, z) > 3 and M.ler(predios, x, z) > 3:
                cafe.append([round(x, 2), round(na(x, z) - 0.05, 2), round(z, 2), round(rng.uniform(0.85, 1.2), 2), int(rng.integers(0, 360))])
passo(f"{len(cafe)} pés de café")

# ---------------------------------------------------------------- ancoragens, cercas, postes, porteiras, placas
ancoras = []
for x, y, z, r in dados_vale["ancoras"]:
    ancoras.append([*muda(x, y, z), r])
for nome, a, b, *_ in ATOLEIROS:
    v = E[nome]
    sa, sb = sorted((v.s[v.perto(*a)], v.s[v.perto(*b)]))
    lado = 1
    for q in np.arange(sa - 6, sb + 14, 19.0):
        i = min(np.searchsorted(v.s, max(0, q)), len(v.s) - 1)
        d = lado * (v.meia + 2.3)
        x, z = float(v.x[i] - v.tz[i] * d), float(v.z[i] + v.tx[i] * d)
        ancoras.append([round(x, 3), round(na(x, z), 3), round(z, 3), round(v.rumo(i) + 90, 1)])
        lado = -lado


def cerca(nome, a, b, lado, passo_=2.6):
    return [[round(x, 2), round(na(x, z), 2), round(z, 2)] for x, z, _ in E[nome].fileira(a, b, lado, passo_)]


def linha(pontos_, passo_=2.6):
    saida = []
    for (x0, z0), (x1, z1) in zip(pontos_, pontos_[1:]):
        n = max(1, int(np.hypot(x1 - x0, z1 - z0) / passo_))
        saida += [(x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n) for k in range(n)]
    return [[round(x, 2), round(na(x, z), 2), round(z, 2)] for x, z in saida + [pontos_[-1]]]


cercas = [[list(muda(*p)) for p in c if max(abs(p[0]), abs(p[2])) < 238] for c in dados_vale["cercas"]]
for q in (("norte", (-505, 60), (-480, -30), 5.8), ("norte", (-400, -125), (-330, -205), -5.8), ("norte", (-300, -243), (-200, -305), 5.8), ("chapada", (-140, -345), (-60, -420), 5.8), ("chapada", (60, -430), (150, -438), -5.8), ("chapada", (60, -430), (150, -438), 5.8),
          ("fazenda_rio", (-130, -326), (-30, -290), 5.8), ("leste", (-90, 415), (-20, 330), -5.8), ("leste", (20, 280), (60, 235), 5.8), ("olaria", (-835, 460), (-815, 410), 5.8), ("olaria", (-840, 210), (-815, 120), 5.8), ("olaria", (-840, 210), (-815, 120), -5.8),
          ("eucalipto", (205, 420), (215, 350), 5.8), ("estacao", (450, 40), (590, 60), 5.8), ("estacao", (660, 90), (760, 110), -5.8), ("represa", (310, 105), (400, 20), 5.8), ("sul", (-90, 725), (-240, 764), -5.8), ("volta_lago", (840, -545), (900, -510), -5.8)):
    cercas.append(cerca(*q))
cercas += [linha([(-187, -293), (-187, -275), (-160, -275)]), linha([(-250, -330), (-262, -372), (-240, -384)])]
cercas = [c for c in cercas if len(c) > 1]


def fora_da_estrada(p, folga=3.4):
    """Poste ou ancoragem que caiu numa estrada: vai para o lado livre mais perto."""
    x, y, z = p[:3]
    if livre_via(x, z, folga):
        return [x, y, z, p[3]]
    for d in np.arange(0.5, 9, 0.5):
        for a in np.radians(np.arange(0, 360, 30)):
            nx, nz = x + d * np.cos(a), z + d * np.sin(a)
            if livre_via(nx, nz, folga) and M.ler(np.minimum(predios, patios), nx, nz) > 1.0:
                return [round(float(nx), 2), round(na(nx, nz), 2), round(float(nz), 2), p[3]]
    raise SystemExit(f"poste sem lugar em {x} {z}")


postes = [[fora_da_estrada([*muda(*p[:3]), p[3]]) for p in l] for l in dados_vale["postes"]]


def posteacao(nome, a, b, lado, passo_=36.0):
    v, saida = E[nome], []
    for x, z, i in v.fileira(a, b, lado, passo_):
        if not livre_via(x, z, 3.7):
            continue
        saida.append([round(x, 2), round(na(x, z), 2), round(z, 2), round(float(np.degrees(np.arctan2(v.x[i] - x, v.z[i] - z))), 1)])
    return saida


postes += [posteacao(*q) for q in (("asfalto", (-1000, 610), (-700, 588), 6.5), ("norte", (-498, 230), (-160, -325), -6.2), ("leste", (-225, 490), (74, 175), 6.4), ("rua_direita", (82, 130), (268, 130), 4.7, 31), ("represa", (290, 118), (470, -240), -6.4), ("beira_lago", (480, -440), (655, -565), 6.4),
                                    ("porto", (662, -566), (788, -566), 4.6, 31), ("serraria", (-84, 440), (40, 588), 6.2), ("estacao", (410, 24), (820, 104), 6.4), ("olaria", (-795, 580), (-802, 60), 6.2))]
# Ancoragem cravada na beira de uma estrada pode ter ficado no meio de outra que passa ali.
for a in ancoras:
    a[:3] = fora_da_estrada(a, 3.0)[:3]
porteiras = []
for nome, x, z, d in (("chapada", 104, -426, 5.9), ("leste", -45, 374, -5.9), ("olaria", -838, 200, 5.9), ("estacao", 520, 35, 5.9), ("sul", -160, 749, -5.9), ("represa", 350, 70, 5.9)):
    ax, az, r = E[nome].ao_lado(x, z, d)
    porteiras.append(dict(tipo="porteira", x=round(ax, 2), y=round(na(ax, az), 2), z=round(az, 2), rumo=round(r + 90, 1)))
placas = []
for nome, x, z, d, giro, texto in (
        ("norte", -494, 240, -4.8, 0, "FAZENDA BOA VISTA|e a serra"), ("norte", -492, -20, -4.8, 0, "SERRA DA ONÇA|à esquerda, subida forte"), ("leste", -205, 482, 4.8, 0, "SÃO BENTO|estrada boa"), ("leste", -104, 432, -4.8, 0, "SERRARIA|à direita"),
        ("rua_direita", 92, 130, 5.4, 0, "SÃO BENTO DA SERRA|"), ("represa", 292, 117, 4.8, 0, "REPRESA|e Porto do Jacu"), ("brejao", 300, 165, 4.8, 0, "BREJÃO|só com tração e guincho"), ("represa", 392, 28, 4.8, 0, "ESTAÇÃO VELHA|à direita"),
        ("eucalipto", 190, 290, 4.8, 180, "SERRARIA|toras na pista"), ("serraria", 0, 575, 4.8, 0, "SERRARIA DO TONHO|"), ("volta_brejo", 110, 605, 4.8, 180, "BREJÃO|pelo Rio Preto"), ("sul", 30, 652, -4.8, 0, "COOPERATIVA|pelo vau de baixo"),
        ("olaria", -797, 575, 4.8, 0, "OLARIA|barro no caminho"), ("chapada", -132, -355, 4.8, 0, "REPRESA|pela chapada"), ("vau_norte", -127, -290, 4.8, 0, "VAU DA CIDADE|fundo de cascalho"), ("fazenda_rio", -110, -322, 4.8, 0, "PONTE ALTA|interditada"),
        ("serra", -520, -95, -4.8, 0, "PEDREIRA|desça engatado"), ("beira_lago", 600, -540, 4.8, 0, "PORTO DO JACU|"), ("volta_lago", 830, -548, 4.8, 0, "VOLTA DO LAGO|estrada ruim"), ("fazenda_rio", 135, -5, -4.8, 180, "PONTE ALTA|interditada")):
    ax, az, r = E[nome].ao_lado(x, z, d)
    # Em bifurcação a beira de uma estrada é o meio da outra: afasta até ficar no canteiro.
    for passo_v in range(0, 60, 4):
        k = min(E[nome].perto(x, z) + passo_v * 3, len(E[nome].s) - 1)
        ax, az, r = E[nome].ao_lado(E[nome].x[k], E[nome].z[k], d)
        if livre_via(ax, az, 3.9):
            break
    placas.append(dict(tipo="placa", x=round(ax, 2), y=round(na(ax, az), 2), z=round(az, 2), rumo=round(r + 180 + giro, 1), texto=texto))
do_vale_ = []
for c in dados_vale["construcoes"]:
    x, y, z = muda(c["x"], c["y"], c["z"]) if c["tipo"] != "ponte" else (c["x"] + OX, c["y"], c["z"] + OZ)
    do_vale_.append({**c, "x": round(x, 3), "y": round(y, 3), "z": round(z, 3)})
v = E["fazenda_rio"]
i = v.perto(*PONTE_ALTA)
r_ponte = round(v.rumo(i), 2)
px, pz = round(float(v.x[i]), 3), round(float(v.z[i]), 3)
obras = dict(ponte=[dict(tipo="ponte_quebrada", x=px, y=Y_PONTE, z=pz, rumo=r_ponte, ate="ponte"), dict(tipo="ponte_nova", x=px, y=Y_PONTE, z=pz, rumo=r_ponte, desde="ponte")])
for lado_ in (-1, 1):
    ax, az, r = v.ao_lado(v.x[i + int(lado_ * 24 / 0.3)], v.z[i + int(lado_ * 24 / 0.3)], 0)
    obras["ponte"].append(dict(tipo="cavalete", x=round(ax, 2), y=round(na(ax, az), 2), z=round(az, 2), rumo=round(r, 1), ate="ponte"))
v = E["volta_lago"]
i = v.perto(963, -350)
obras["barreira"] = [dict(tipo="barreira", x=round(float(v.x[i]), 2), y=round(na(v.x[i], v.z[i]), 2), z=round(float(v.z[i]), 2), rumo=round(v.rumo(i), 1), ate="barreira")]
# Árvore não nasce em cima de obra.
construcoes = do_vale_ + construcoes + porteiras + placas + [c for l in obras.values() for c in l]

# ---------------------------------------------------------------- lugares com nome (missões, exploração e mapa usam só estes)
def lugar(nome, x, z, rumo_=0.0, tipo="ponto", raio=9.0, **k):
    return dict(nome=nome, x=round(float(x), 2), z=round(float(z), 2), rumo=round(float(rumo_), 1), tipo=tipo, raio=raio, **k)


def na_via(nome, x, z, volta=False):
    v = E[nome]
    i = v.perto(x, z)
    return float(v.x[i]), float(v.z[i]), v.rumo(i) + (180 if volta else 0)


L = dict(
    cooperativa=lugar("Cooperativa do Vale", -172 + OX, 162.5 + OZ, -97, "base", 13.5), oficina=lugar("Oficina do Nivaldo", -169.5 + OX, 182.1 + OZ, 14, "oficina", 8.5),
    vereda=lugar("Posto Vereda", -206.3 + OX, 184.5 + OZ, 0, "bomba", 9), bomba_vila=lugar("Bomba da vila", 153.8 + OX, -10.2 + OZ, 0, "bomba", 5.5),
    venda=lugar("Venda do vilarejo", 150 + OX, -18 + OZ), capela=lugar("Capela do morro", -197.9 + OX, -179.7 + OZ, 0), posto_vale=lugar("Posto de saúde", 174.7 + OX, 161.6 + OZ), praca_vila=lugar("Feira da praça", 149.4 + OX, 9 + OZ), beira_ponte=lugar("Serraria do outro lado", 52 + OX, -143 + OZ),
    cidade=lugar("Armazém de São Bento", 112, 144, 0, "base", 9), oficina_cidade=lugar("Oficina de São Bento", 235, 145.5, 0, "oficina", 8.5), bomba_cidade=lugar("Bomba da praça", 262, 136.8, 90, "bomba", 5.5), igreja=lugar("Matriz de São Bento", 170, 118, 0), hospital=lugar("Hospital de São Bento", 212, 122, 90),
    fazenda=lugar("Fazenda Boa Vista", -150, -350, 0, "base", 11), tulha=lugar("Tulha de café", -188, -340, 90), curral=lugar("Curral", -172, -311, 0),
    serraria=lugar("Serraria do Tonho", 58, 610, 90, "base", 11), oficina_serraria=lugar("Barracão de solda", 26, 621, 0, "oficina", 8.5), olaria=lugar("Olaria do Barro Fino", -800, 40, 0, "base", 11),
    pedreira=lugar("Pedreira da Onça", -640, -604, 0, "base", 13), represa=lugar("Casa de máquinas da represa", 480, -238, 0), porto=lugar("Porto do Jacu", 738, -543, 90, "base", 9), bomba_porto=lugar("Bomba do porto", 754, -562, 90, "bomba", 5.5), pier=lugar("Píer", 712, -528, 0),
    estacao=lugar("Estação Velha", 842, 117, 90, "base", 10), torre=lugar("Torre de rádio", -880, -334, 0), ponte_norte=lugar("Canteiro da Ponte Alta", *na_via("fazenda_rio", 34, -212), raio=9), barreira=lugar("Queda de barreira", *na_via("volta_lago", 957, -400, True), raio=11))
for id_, nome, x, z in (("m_antena", "Mirante da Antena", -880, -334), ("m_onca", "Pico da Onça", -500, -831), ("m_cruzeiro", "Morro do Cruzeiro", 331, 251), ("m_brejao", "Torre do Brejão", 799, 616), ("m_leste", "Mirante do Jacu", 935, -608), ("m_represa", "Mirante da Barragem", 482, -229), ("m_capela", "Alto da Capela", -190 + OX, -172 + OZ)):
    L[id_] = lugar(nome, x, z, 0, "mirante", 10)
# Fora da estrada, escondidos: peça, dinheiro e carcaça de veículo.
for id_, x, z, r in (("e_grota", -297, -556, 20), ("e_garimpo", 381, -639, 160), ("e_furo", -925, 508, 60), ("e_ferrovia", 884, 402, 100), ("e_pinguela", 62, 827, 210), ("e_ilha", 690, 391, 40), ("e_ilha_oeste", 547, 471, 10), ("e_olaria", -822, 30, 0), ("e_pedreira", -676, -628, 0), ("e_fazenda", -222, -350, 0),
                     ("e_estacao", 868, 112, 0), ("e_serraria", 118, 612, 0), ("e_onca", -545, -652, 0), ("e_lago", 985, -165, 0), ("e_chapada", 205, -462, 0), ("e_norte", -388, -88, 0), ("e_sul", -520, 768, 0), ("e_leste", 48, 330, 0), ("e_vau", -62, -52, 0), ("e_represa", 440, -352, 0), ("e_represa_sul", 520, -170, 0), ("e_rio", -290, 48, 0)):
    L[id_] = lugar("", x, z, r, "esconderijo", 7)


for id_, (via_, x, z, d, giro, _) in CARCACAS.items():
    ax, az, r = E[via_].ao_lado(x, z, d)
    L[id_] = lugar("", ax, az, r + giro, "carcaca", 9)
for id_, nome_via, x, z, volta in (("r_norte", "norte", -350, -183, False), ("r_leste", "leste", 18, 283, False), ("r_represa", "represa", 440, -40, False), ("r_brejao", "brejao", 530, 368, False), ("r_sul", "sul", -290, 768, False), ("r_serra", "serra", -615, -313, False), ("r_lago", "volta_lago", 962, -345, False), ("r_estacao", "estacao", 575, 54, False), ("r_chapada", "chapada", 30, -437, False)):
    L[id_] = lugar("", *na_via(nome_via, x, z, volta), tipo="atolado", raio=9)
for q in L.values():
    q["y"] = round(na(q["x"], q["z"]), 2)

pontos = [dict(nome=p["nome"], dica=p["dica"], x=p["x"] + OX, z=p["z"] + OZ, rumo=p["rumo"]) for p in dados_vale["pontos"]]
for nome, dica, via_, x, z in (("São Bento da Serra", "A cidade: armazém, oficina, hospital e bomba", "rua_direita", 86, 130), ("Fazenda Boa Vista", "Café no planalto", "norte", -190, -310), ("Vau da cidade", "Água na porta e fundo firme", "vau_norte", -98, -75), ("Ponte Alta", "O tabuleiro caiu na última cheia", "fazenda_rio", 20, -232),
                               ("Serra da Onça", "Subida longa, pedra e curva fechada", "serra", -520, -95), ("Pedreira da Onça", "O ponto mais alto que caminhão alcança", "serra", -665, -575), ("Olaria do Barro Fino", "Tijolo e lenha", "olaria", -812, 110), ("Barragem do Jacu", "Crista estreita: água de um lado, vazio do outro", "barragem", 470, -390),
                               ("Porto do Jacu", "Vila de pescador na beira da represa", "porto", 668, -566), ("Estação Velha", "O trem não vem mais", "estacao", 800, 106), ("Brejão", "Atoleiro sem fundo. Leve guincho e paciência", "brejao", 440, 292), ("Serraria do Tonho", "Eucalipto até onde a vista alcança", "serraria", 30, 588),
                               ("Vau de baixo", "O caminho do sul, por dentro do rio", "sul", -360, 766)):
    a, b, r = na_via(via_, x, z)
    pontos.append(dict(nome=nome, dica=dica, x=round(a, 2), z=round(b, 2), rumo=round(r, 1)))

# ---------------------------------------------------------------- grava
SAIDA.mkdir(parents=True, exist_ok=True)
passo("objetos prontos")
from concurrent.futures import ThreadPoolExecutor  # noqa: E402  (zlib solta a trava do Python)

alt = np.round(alt * 512) / 512
ex = (np.clip(extra, 0, 1) * 255 + 0.5).astype("u1")


def gravar(nome, dados_):
    (SAIDA / nome).write_bytes(zlib.compress(dados_, 6))


with ThreadPoolExecutor(3) as fila:
    for t in [fila.submit(gravar, *q) for q in (("altura.r32z", alt.astype("<f4").tobytes()), ("controle.rgbaz", ctrl.tobytes()), ("extra.rgbaz", ex.tobytes()))]:
        t.result()
rotas = {n: [[round(p[0] + OX, 1), round(p[1] + OZ, 1)] for p in q] for n, q in dados_vale["rotas"].items()}
rotas["asfalto"] = [[round(float(a), 1), round(float(b), 1)] for a, b in [(-1000, 610), (-960, 606), (-920, 598), (-880, 593), (-840, 595), (-800, 597), (-767, 595), (-735, 592), (-705, 589), (-682, 588)] + [(-646, 592), (-628, 595), (-610, 596), (-592, 593), (-578, 588), (-566, 580), (-557, 570), (-550, 559)]]
tipos_via = {"asfalto": "asfalto", "longa": "terra", "curta": "ruim", "subida": "terra", "posto": "terra", "atalho": "ruim"}
for n, v in E.items():
    if n != "asfalto":
        rotas[n] = [[round(float(v.x[i]), 1), round(float(v.z[i]), 1)] for i in np.unique(np.r_[np.searchsorted(v.s, np.arange(0, v.s[-1], 7)), len(v.s) - 1])]
        tipos_via[n] = v.tipo if n not in ("brejao", "volta_brejo", "sul", "vau_norte") else "ruim"
(SAIDA / "pista.json").write_text(json.dumps(
    dict(lado=LADO, celula=CELULA, nivel_agua=0.0, lagos=[dict(nivel=NIVEL_LAGO, x0=X_BARRAGEM + 1, z0=-520.0, x1=1000.0, z1=-90.0)], altura_max=round(float(alt.max()), 1), pontos=pontos, pedras=pedras, arvores=arvores, cafe=cafe, ancoras=ancoras,
         construcoes=construcoes, cercas=cercas, postes=postes, lugares=L, rio=[[round(float(rio.x[i]), 1), round(float(rio.z[i]), 1)] for i in range(0, len(rio.x), 60)] + [[round(float(preto.x[i]), 1), round(float(preto.z[i]), 1)] for i in range(0, len(preto.x), 60)],
         rotas=rotas, tipos_via=tipos_via, obras={"fazenda_rio": "ponte", "volta_lago": "barreira"}), ensure_ascii=False, separators=(",", ":")))
passo("gravado: " + ", ".join(f"{p.name} {p.stat().st_size / 1e6:.1f} MB" for p in sorted(SAIDA.iterdir())))
print(f"altura {alt.min():.1f}..{alt.max():.1f} | âncoras {len(ancoras)} construções {len(construcoes)} estrada {sum(v.s[-1] for v in E.values()) / 1000:.1f} km + vale")
if len(sys.argv) > 1:
    from PIL import Image
    r = 2
    h = alt[::r, ::r]
    gy, gx = np.gradient(h, CELULA * r)
    luz = np.clip(0.65 + 0.5 * (gx + gy) / np.sqrt(1 + gx**2 + gy**2), 0.12, 1.2)[..., None]
    cor = np.array([0.62, 0.32, 0.2]) * np.ones((*h.shape, 3), "f4")
    c8 = ctrl[::r, ::r] / 255
    pontinhos = np.zeros_like(h)
    for a in arvores:
        i, j = int((a[2] + 1024) / CELULA / r), int((a[0] + 1024) / CELULA / r)
        pontinhos[max(0, i - 2):i + 2, max(0, j - 2):j + 2] = 1
    for m1, c1 in ((c8[..., 3], (0.42, 0.5, 0.22)), (ex[..., 0] / 255, (0.25, 0.3, 0.14)), (c8[..., 2], (0.55, 0.53, 0.5)), (c8[..., 0], (0.4, 0.4, 0.42)), (np.minimum(1, c8[..., 1] * 1.4), (0.22, 0.1, 0.06)), (pontinhos * 0.6, (0.1, 0.22, 0.08)), ((predios[::r, ::r] < 0) * 1.0, (0.95, 0.9, 0.8))):
        cor = cor * (1 - m1[..., None]) + np.array(c1) * m1[..., None]
    agua = (h < 0) | ((h < NIVEL_LAGO) & (lago_f[::r, ::r] < 3))
    cor = np.where(agua[..., None], cor * 0.4 + np.array([0.1, 0.2, 0.25]) * 0.7, cor) * luz
    Image.fromarray((np.clip(cor, 0, 1) * 255).astype("u1")).save(sys.argv[1])
