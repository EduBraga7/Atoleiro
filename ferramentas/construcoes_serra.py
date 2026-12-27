"""Construções da serra, da cidade, da represa e da roça. Executado dentro de gerar_construcoes.py (usa as peças de lá)."""
CAL, PEDRA, ENXOFRE, ZINCO_VELHO = (0.88, 0.86, 0.80), (0.8, 0.76, 0.7), (0.80, 0.62, 0.22), (0.85, 0.70, 0.60)
LARANJA = (0.62, 0.22, 0.04)


def deitar(obs, antes):
    """Vira 90 graus o que foi montado com a cumeeira em X, junto com as caixas de colisão."""
    girar(obs, math.pi / 2)
    for c in caixas[antes:]:
        x, z = c[0][0], c[0][2]
        c[0][0], c[0][2], c[2] = z, -x, c[2] + 90
    return obs


def piramide(lx, ly, pos, alt_, mat="TelhaBarro"):
    x, y, z = pos
    v = [(x + sx * lx / 2, y + sy * ly / 2, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [(x, y, z + alt_)]
    p = malha("pir", v, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], mat, suave=False)
    lay = p.data.uv_layers.new(name="UVMap")
    for lo in p.data.loops:
        q = p.data.vertices[lo.vertex_index].co
        lay.data[lo.index].uv = ((q.x + q.y) * 4.3, q.z * 2.5)
    return cor(p, (1, 1, 1))


def esteio(x, y, h, r=0.14, z=0.0, c=(0.72, 0.64, 0.56)):
    solido((r * 2, r * 2, h), (x, y, z + h / 2))
    return cor(tora(r, h + 0.5, (x, y, z + (h - 0.5) / 2)), c)


def monte(rx, ry, h, pos, mat, c, sem=1, colide=True):
    """Monte de material solto, com encosta irregular."""
    rng = random.Random(sem)
    ns, nr = 40, 9
    v = []
    for k in range(nr):
        t = k / (nr - 1)
        for i in range(ns):
            a = math.tau * i / ns
            w = 1 + 0.10 * math.sin(3 * a + sem) + 0.06 * math.sin(7 * a + sem * 2) + rng.uniform(-0.02, 0.02)
            z = h * (1 - t ** 1.25) * (1 + rng.uniform(-0.03, 0.03)) - (0.35 if k == nr - 1 else 0)
            v.append((pos[0] + math.cos(a) * rx * t * w, pos[1] + math.sin(a) * ry * t * w, pos[2] + z))
    f = [(k * ns + i, (k + 1) * ns + i, (k + 1) * ns + (i + 1) % ns, k * ns + (i + 1) % ns) for k in range(nr - 1) for i in range(ns)]
    if colide:
        solido((rx * 1.35, ry * 1.35, h * 0.55), (pos[0], pos[1], pos[2] + h * 0.27))
        solido((rx * 0.7, ry * 0.7, h * 0.9), (pos[0], pos[1], pos[2] + h * 0.45))
    return cor(malha("monte", v, f, mat, angulo=60), c)


def rochedo(pos, r, sem, c=PEDRA, mat="Cimento", colide=True):
    rng = random.Random(sem)
    n = [Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() for _ in range(13)]
    k = [rng.uniform(0.68, 1.0) for _ in n]
    v, f, na, nb = [], [], 18, 11
    for j in range(nb):
        t = math.pi * j / (nb - 1)
        for i in range(na):
            a = math.tau * i / na
            d = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
            q = min([1.15] + [k[m] / max(0.05, d.dot(n[m])) for m in range(len(n)) if d.dot(n[m]) > 0.05])
            p = d * r * q
            v.append((pos[0] + p.x * 1.15, pos[1] + p.y, pos[2] + p.z * 0.85))
    f = [(j * na + i, (j + 1) * na + i, (j + 1) * na + (i + 1) % na, j * na + (i + 1) % na) for j in range(nb - 1) for i in range(na)]
    if colide:
        solido((r * 1.7, r * 1.5, r * 1.3), pos, rng.uniform(0, 1.5))
    return cor(malha("rocha", v, f, mat, angulo=32), c)


def pilha_toras(x, y, comp, nx, r=0.19, z=0.0, eixo="X"):
    obs = []
    for k in range(nx):
        for i in range(nx - k):
            u = (i - (nx - k - 1) / 2) * r * 2.02
            w = z + r + k * r * 1.76
            p = (x + random.uniform(-0.15, 0.15), y + u, w) if eixo == "X" else (x + u, y + random.uniform(-0.15, 0.15), w)
            q = random.uniform(0.85, 1.1)
            obs.append(cor(tora(r * random.uniform(0.9, 1.05), comp, p, eixo), (0.78 * q, 0.70 * q, 0.60 * q)))
    l, a = nx * r * 1.7, nx * r * 1.6
    solido((comp, l, a) if eixo == "X" else (l, comp, a), (x, y, z + a / 2))
    return obs


def pilha_tabuas(x, y, comp, larg, n, z=0.0):
    obs = []
    for k in range(n):
        w = z + 0.12 + k * 0.075
        m = max(3, round(larg / 0.21))
        for i in range(m):
            q = random.uniform(0.95, 1.35)
            obs.append(cx((comp + random.uniform(-0.12, 0.12), larg / m - 0.012, 0.035), (x + random.uniform(-0.04, 0.04), y - larg / 2 + larg * (i + 0.5) / m, w), "Tabua", (0.95 * q, 0.78 * q, 0.58 * q), 0.004))
        if k % 4 == 0:
            for s in (-0.38, 0, 0.38):
                obs.append(cx((0.05, larg, 0.03), (x + s * comp, y, w - 0.033), "Tabua", ESCURA, 0))
    solido((comp, larg, 0.12 + n * 0.075), (x, y, z + (0.12 + n * 0.075) / 2))
    return obs


def guarda_corpo(p0, p1, h=1.0, passo=1.4, mat="Tabua", c=MADEIRA, z=0.0):
    a, b = Vector((*p0, z)), Vector((*p1, z))
    n = max(1, round((b - a).length / passo))
    obs = []
    ang = math.atan2(b.y - a.y, b.x - a.x)
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        obs.append(cx((0.09, 0.09, h), (p.x, p.y, z + h / 2), mat, c, 0.01))
    m = (a + b) / 2
    for q in (0.55, 0.97):
        obs.append(cx(((b - a).length, 0.05, 0.10), (m.x, m.y, z + h * q), mat, c, 0.01, rot=(0, 0, ang)))
    solido(((b - a).length, 0.1, h), (m.x, m.y, z + h / 2), ang)
    return obs


def trelica(p0, p1, l0, l1, h0, h1, n, c, r=0.035):
    """Torre trelicada de base quadrada entre duas alturas."""
    obs = []
    lado = lambda z: l0 + (l1 - l0) * (z - h0) / (h1 - h0)
    canto = lambda z, k: (p0[0] + (p1[0] - p0[0]) * (z - h0) / (h1 - h0) + (1, 1, -1, -1)[k] * lado(z) / 2, p0[1] + (1, -1, -1, 1)[k] * lado(z) / 2, z)
    for i in range(n):
        za, zb = h0 + (h1 - h0) * i / n, h0 + (h1 - h0) * (i + 1) / n
        t = c[i * len(c) // n]
        for k in range(4):
            j = (k + 1) % 4
            obs.append(cor(tubo([canto(za, k), canto(zb, k)], r * 1.5, "Ferro", res=6, suave=False), t))
            obs.append(cor(tubo([canto(za, k), canto(zb, j)], r * 0.8, "Ferro", res=5, suave=False), t))
            obs.append(cor(tubo([canto(za, j), canto(zb, k)], r * 0.8, "Ferro", res=5, suave=False), t))
            obs.append(cor(tubo([canto(zb, k), canto(zb, j)], r * 0.9, "Ferro", res=5, suave=False), t))
    return obs


# ------------------------------------------------------------------ cidade
def matriz():
    """Igreja matriz de duas torres, com adro e escadaria."""
    lx, f, t, h = 11.0, 10.0, -10.0, 7.4
    L, antes = f - t, len(caixas)
    j = lambda p: (p, 1.0, 3.0, 2.5, "janela")
    lados = [j(3.4), j(7.4), j(11.4), j(15.4), (18.2, 1.2, 0.1, 2.5, "porta")]
    obs = parede((L / 2, lx / 2), (-L / 2, lx / 2), h, 0.4, lados, barrado=ENXOFRE, h_barra=1.0)
    obs += parede((-L / 2, lx / 2), (-L / 2, -lx / 2), h, 0.4, barrado=ENXOFRE, h_barra=1.0)
    obs += parede((-L / 2, -lx / 2), (L / 2, -lx / 2), h, 0.4, [j(4.6), j(8.6), j(12.6), j(16.6)], barrado=ENXOFRE, h_barra=1.0)
    tel, topo = duas_aguas(L, lx / 2, -lx / 2, h, 0.62, beiral=0.45, lateral=0.1)
    obs += tel + oitao(L, lx / 2, -lx / 2, h, topo, esp=0.4)
    deitar(obs, antes)
    # Fachada com três portas e frontão recortado.
    obs += parede((lx / 2, f + 0.2), (-lx / 2, f + 0.2), h + 1.7, 0.45, [(lx / 2, 2.0, 0.35, 3.7, "porta"), (lx / 2, 1.5, 5.2, 1.9, "janela")], barrado=ENXOFRE, h_barra=1.0, tinta=VERDE)
    perfil = [(3.0, 0), (3.0, 0.5), (2.5, 0.9), (2.2, 1.6), (1.4, 2.0), (1.0, 2.9), (0.0, 3.3)]
    pts = [(-x, z) for x, z in perfil] + [(x, z) for x, z in perfil[::-1][1:]]
    v = [(x, f + 0.2 + s * 0.225, h + 1.6 + z) for s in (1, -1) for x, z in pts]
    n = len(pts)
    obs.append(cor(malha("fr", v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [((i + 1) % n, i, n + i, n + (i + 1) % n) for i in range(n)], "Reboco", suave=False), PAREDE))
    for a, b in zip(pts, pts[1:]):
        obs.append(cor(tubo([(a[0], f + 0.42, h + 1.6 + a[1]), (b[0], f + 0.42, h + 1.6 + b[1])], 0.10, "Reboco", res=8), ENXOFRE))
    o = cor(torno([(0, 0.55), (0.05, 0.75), (0.14, 0.75), (0.16, 0.55)], "Reboco", 36), ENXOFRE)
    o.rotation_euler, o.location = (0, 0, math.pi / 2), (0, f + 0.4, h + 2.8)
    obs += [o, cor(cilindro(0.56, 0.02, (0, f + 0.46, h + 2.8), "Janela", "Y", 32, 0), (1, 1, 1))]
    obs.append(cx((lx + 2.8, 0.62, 0.22), (0, f + 0.25, h + 1.65), "Reboco", ENXOFRE, 0.05, seg=2))
    for s in (-1, 1):
        x = s * (lx / 2 + 0.3)
        obs.append(cx((3.1, 3.1, h + 5.6), (x, f - 1.0, (h + 4.2) / 2), "Reboco", PAREDE, 0.02))
        solido((3.1, 3.1, h + 5.6), (x, f - 1.0, (h + 4.2) / 2))
        for sx in (-1, 1):
            obs.append(cx((0.34, 0.34, h + 5.0), (x + sx * 1.48, f + 0.5, (h + 4.4) / 2), "Reboco", ENXOFRE, 0.02))
        for z in (3.0, 6.0):
            obs += girar(caixilho(0.8, 1.6, "janela", VERDE, 0), 0, (x, f + 0.55, z))
        obs.append(cx((3.7, 3.7, 0.28), (x, f - 1.0, h + 4.4), "Reboco", ENXOFRE, 0.06, seg=2))
        zc = h + 4.5
        for sx in (-1, 1):
            for sy in (-1, 1):
                obs.append(cx((0.62, 0.62, 2.5), (x + sx * 1.15, f - 1.0 + sy * 1.15, zc + 1.25), "Reboco", PAREDE, 0.02))
        sino = cor(torno([(0.0, 0.06), (0.07, 0.20), (0.42, 0.30), (0.62, 0.44), (0.66, 0.46), (0.64, 0.40)], "Ferro", 28), (0.45, 0.30, 0.10))
        sino.rotation_euler, sino.location = (0, math.pi / 2, 0), (x, f - 1.0, zc + 1.95)
        obs += [sino, cx((2.6, 0.14, 0.16), (x, f - 1.0, zc + 2.05), "Tabua", ESCURA, 0.01)]
        obs.append(cx((3.5, 3.5, 0.26), (x, f - 1.0, zc + 2.6), "Reboco", ENXOFRE, 0.06, seg=2))
        cup = cor(torno([(0, 1.55), (0.5, 1.50), (1.1, 1.25), (1.6, 0.85), (2.0, 0.42), (2.3, 0.22), (2.6, 0.16), (2.75, 0.0)], "Reboco", 8, angulo=20), ENXOFRE)
        cup.rotation_euler, cup.location = (0, -math.pi / 2, 0), (x, f - 1.0, zc + 2.7)
        obs += [cup, cx((0.08, 0.08, 1.2), (x, f - 1.0, zc + 5.9), "Ferro", PRETO, 0.01), cx((0.65, 0.08, 0.08), (x, f - 1.0, zc + 6.1), "Ferro", PRETO, 0.01)]
    for i in range(5):
        obs.append(cx((5.0 + i * 0.7, 0.45 + i * 0.42, 1.1), (0, f + 0.60 + i * 0.21, -0.20 - i * 0.16), "Cimento", ch=0.02))
    solido((6.5, 1.8, 0.8), (0, f + 1.0, -0.05))
    return obs + lampada((-1.7, f + 0.43, 3.6)) + lampada((1.7, f + 0.43, 3.6))


def coreto():
    """Coreto de ferro da praça, oito lados."""
    obs, r = [], 2.7
    oit = lambda q, z: [(q * math.cos(math.tau * (k + 0.5) / 8), q * math.sin(math.tau * (k + 0.5) / 8), z) for k in range(8)]
    obs.append(cor(loft([oit(r + 0.15, -0.4), oit(r + 0.15, 0.95)], "Reboco", chanfro=0.03, angulo=30), CAL))
    obs.append(cor(loft([oit(r + 0.28, 0.95), oit(r + 0.28, 1.07)], "Cimento", chanfro=0.03, angulo=30), (1, 1, 1)))
    solido((5.0, 5.0, 1.4), (0, 0, 0.35))
    cantos = oit(r, 1.07)
    for k in range(8):
        x, y, _ = cantos[k]
        obs.append(cor(torno([(0, 0.13), (0.12, 0.13), (0.18, 0.08), (0.5, 0.055), (2.3, 0.05), (2.42, 0.09), (2.55, 0.12)], "Ferro", 16), VERDE))
        obs[-1].rotation_euler, obs[-1].location = (0, -math.pi / 2, 0), (x, y, 1.07)
        solido((0.2, 0.2, 2.5), (x, y, 2.3))
        a, b = Vector(cantos[k]), Vector(cantos[(k + 1) % 8])
        if k == 1:
            continue  # subida
        for z in (0.12, 0.92):
            obs.append(cor(tubo([a + Vector((0, 0, z)), b + Vector((0, 0, z))], 0.025, "Ferro"), VERDE))
        for i in range(1, 11):
            p = a.lerp(b, i / 11)
            obs.append(cor(tubo([p + Vector((0, 0, 0.12)), p + Vector((0, 0, 0.92))], 0.010, "Ferro", res=5), VERDE))
        for i in range(5):
            p0, p1 = a.lerp(b, i / 5), a.lerp(b, (i + 1) / 5)
            m = (p0 + p1) / 2
            obs.append(cor(tubo([p0 + Vector((0, 0, 2.5)), m + Vector((0, 0, 2.30)), p1 + Vector((0, 0, 2.5))], 0.014, "Ferro", res=5), VERDE))
    obs.append(cor(loft([oit(r + 0.55, 3.55), oit(r + 0.55, 3.66)], "Tabua", chanfro=0.02, angulo=30), BRANCO))
    tet = cor(loft([oit(r + 0.75, 3.62), oit(1.5, 4.55), oit(0.75, 5.15), oit(0.12, 5.55)], "Zinco", angulo=20), (0.50, 0.62, 0.55))
    b = cor(torno([(0, 0.13), (0.1, 0.2), (0.25, 0.05), (0.8, 0.02), (0.85, 0.0)], "Ferro", 16), VERDE)
    b.rotation_euler, b.location = (0, -math.pi / 2, 0), (0, 0, 5.52)
    for i in range(5):
        obs.append(cx((1.5, 0.32, 0.22), (0, r + 0.35 + i * 0.30, 0.92 - i * 0.22), "Cimento", ch=0.02))
    luz((0, 0, 3.2), 9.0)
    return obs + [tet, b, cor(cilindro(0.12, 0.10, (0, 0, 3.45), "Lampada", "Z", 20, 0.03), (1, 1, 1))]


# ------------------------------------------------------------------ fazenda
def casarao():
    """Sede de fazenda de café: porão alto de pedra, janelas em fila e escada de dois lances."""
    lx, f, t, z0, h = 21.0, 4.6, -5.4, 1.5, 3.7
    obs = [cx((lx + 0.3, f - t + 0.3, z0 + 0.9), (0, (f + t) / 2, (z0 - 0.9) / 2), "Cimento", PEDRA, 0.05, seg=2)]
    solido((lx + 0.3, f - t + 0.3, z0 + 0.9), (0, (f + t) / 2, (z0 - 0.9) / 2))
    antes = len(caixas)
    j = lambda p: (p, 1.1, 0.75, 1.9, "janela")
    pf = [j(1.6 + i * 2.55) for i in range(8) if i != 3 and i != 4] + [(lx / 2, 1.6, 0.05, 2.75, "porta")]
    c = parede((lx / 2, f), (-lx / 2, f), h, 0.35, pf, barrado=AZUL, h_barra=0.4)
    c += parede((-lx / 2, f), (-lx / 2, t), h, 0.35, [j(2.0), j(5.0), j(8.0)], barrado=AZUL, h_barra=0.4)
    c += parede((-lx / 2, t), (lx / 2, t), h, 0.35, [j(3.0 + i * 3.7) for i in range(5)], barrado=AZUL, h_barra=0.4)
    c += parede((lx / 2, t), (lx / 2, f), h, 0.35, [j(2.0), j(5.0), j(8.0)], barrado=AZUL, h_barra=0.4)
    tel, topo = duas_aguas(lx, f, t, h, 0.52, beiral=0.95, lateral=0.7)
    c += tel + oitao(lx, f, t, h, topo, esp=0.35)
    for s in (-1, 1):
        c.append(cx((0.36, 0.42, h + 0.4), (s * lx / 2, f, (h - 0.4) / 2), "Pintada", AZUL, 0.02))
    c += lampada((-1.4, f + 0.18, 2.9)) + lampada((1.4, f + 0.18, 2.9))
    girar(c, 0, (0, 0, z0))
    for q in caixas[antes:]:
        q[0][1] = round(q[0][1] + z0, 3)
    for q in luzes:
        q[1] += z0
    obs += c
    # Patamar e escadas laterais.
    obs.append(cx((3.2, 1.9, z0 + 0.6), (0, f + 1.0, (z0 - 0.6) / 2), "Cimento", PEDRA, 0.04))
    solido((3.2, 1.9, z0 + 0.6), (0, f + 1.0, (z0 - 0.6) / 2))
    for s in (-1, 1):
        for i in range(7):
            obs.append(cx((0.34, 1.7, z0 - i * 0.2 + 0.5), (s * (1.75 + i * 0.33), f + 1.0, (z0 - i * 0.2 - 0.5) / 2 - 0.1), "Cimento", PEDRA, 0.02))
        solido((2.3, 1.7, 0.8), (s * 2.7, f + 1.0, 0.4))
        obs += guarda_corpo((s * 1.55, f + 1.9), (s * 1.0, f + 1.9), 0.95, 0.6, "Pintada", BRANCO, z0)
    obs += guarda_corpo((-1.5, f + 1.92), (1.5, f + 1.92), 0.95, 0.5, "Pintada", BRANCO, z0)
    for x in (-8, -4.5, 4.5, 8):  # respiros do porão
        obs.append(cx((0.7, 0.05, 0.4), (x, f + 0.16, 0.75), "Ferro", PRETO, 0.01))
    obs += [cx((0.8, 0.8, 2.6), (7.5, t + 2.0, z0 + topo - 0.5), "Tijolo", ch=0.02), cx((1.0, 1.0, 0.1), (7.5, t + 2.0, z0 + topo + 0.85), "Cimento", ch=0.02)]
    for x in (-9.2, 9.2):
        obs += lata(x, f + 0.6)
    return obs


def silo():
    """Silo metálico de grão, com cone, escada de marinheiro e bica."""
    r, H, obs = 3.5, 9.5, [cor(cilindro(3.9, 0.8, (0, 0, -0.15), "Cimento", "Z", 40, 0.04), (1, 1, 1))]
    perfil = []
    for i in range(int(H / 0.19)):
        z = 0.25 + i * 0.19
        perfil += [(z, r), (z + 0.095, r + 0.035)]
    c = cor(torno(perfil + [(H + 0.2, r)], "Zinco", 56, angulo=70), (0.92, 0.94, 0.98))
    c.rotation_euler = (0, -math.pi / 2, 0)
    t = cor(torno([(H + 0.15, r + 0.12), (H + 0.2, r + 0.12), (H + 1.9, 0.5), (H + 2.0, 0.5), (H + 2.0, 0.62), (H + 2.25, 0.55), (H + 2.3, 0.0)], "Zinco", 28, angulo=12), (0.85, 0.87, 0.9))
    t.rotation_euler = (0, -math.pi / 2, 0)
    obs += [c, t]
    for a in range(14):
        q = math.tau * a / 14
        obs.append(cx((0.07, 0.10, H - 0.1), ((r + 0.06) * math.cos(q), (r + 0.06) * math.sin(q), H / 2 + 0.2), "Ferro", (0.55, 0.57, 0.6), 0.006, rot=(0, 0, q)))
    for x in (-0.22, 0.22):
        obs.append(cor(tubo([(x, r + 0.28, 0.2), (x, r + 0.28, H + 0.6)], 0.02, "Ferro"), AMARELO))
    for i in range(32):
        obs.append(cor(tubo([(-0.22, r + 0.28, 0.4 + i * 0.3), (0.22, r + 0.28, 0.4 + i * 0.3)], 0.012, "Ferro", res=5), AMARELO))
    obs.append(cx((1.0, 0.08, 1.7), (1.6, r - 0.18, 1.3), "Ferro", (0.5, 0.52, 0.55), 0.02, rot=(0, 0, -0.46)))
    obs.append(cor(tubo([(-1.8, r - 0.6, 2.4), (-2.3, r + 0.8, 1.4)], 0.16, "Zinco", res=16), (0.9, 0.9, 0.95)))
    solido((6.6, 5.0, H), (0, 0, H / 2))
    solido((5.0, 6.6, H), (0, 0, H / 2))
    return obs


def curral():
    """Curral de tábua com cocho coberto e tronco de contenção."""
    obs, X, Y = [], 9.0, 6.0

    def cercado(p0, p1):
        a, b = Vector((*p0, 0)), Vector((*p1, 0))
        n = max(1, round((b - a).length / 2.2))
        ang = math.atan2(b.y - a.y, b.x - a.x)
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            obs.append(cor(tora(0.12, 2.5, (p.x, p.y, 0.75)), (0.72, 0.66, 0.6)))
        for i in range(n):
            m = a.lerp(b, (i + 0.5) / n)
            for z in (0.35, 0.72, 1.09, 1.46):
                k = random.uniform(0.8, 1.05)
                obs.append(cx(((b - a).length / n + 0.12, 0.04, 0.19), (m.x, m.y - 0.13 * math.cos(ang), z + random.uniform(-0.02, 0.02)), "Tabua", tuple(k * c for c in MADEIRA), 0.008, rot=(0, random.uniform(-0.012, 0.012), ang)))
        m = (a + b) / 2
        solido(((b - a).length, 0.25, 1.7), (m.x, m.y, 0.85), ang)
    for a, b in (((-X, Y), (-2.2, Y)), ((2.2, Y), (X, Y)), ((X, Y), (X, -Y)), ((X, -Y), (-X, -Y)), ((-X, -Y), (-X, Y)), ((0.5, -Y), (0.5, 1.0)), ((-X, -0.5), (-3.0, -0.5))):
        cercado(a, b)
    for x in (3.2, 7.4):
        for y in (-5.0, -2.8):
            obs.append(esteio(x, y, 2.7, 0.11))
    obs.append(agua_telhado(2.6, 8.0, -2.2, 2.55, -5.6, 3.1, "zinco"))
    obs += [cx((4.2, 0.7, 0.10), (5.3, -4.0, 0.45), "Tabua", ESCURA, 0.01)] + [cx((4.2, 0.05, 0.4), (5.3, -4.0 + s * 0.35, 0.62), "Tabua", MADEIRA, 0.01) for s in (-1, 1)] + [cx((0.12, 0.6, 0.45), (5.3 + s * 1.8, -4.0, 0.2), "Tabua", ESCURA, 0.01) for s in (-1, 1)]
    solido((4.2, 0.8, 0.85), (5.3, -4.0, 0.42))
    obs += girar([o for o in porteira() if True], 0, (0, Y, 0))
    for q in caixas[-3:]:
        q[0][2] = round(q[0][2] - Y, 3)
    return obs


# ------------------------------------------------------------------ indústria da roça
def barracao(lx, f, t, h, n, c=(0.86, 0.80, 0.76), pend=0.30):
    """Galpão aberto: esteios roliços, tesoura e telha de zinco."""
    obs, ym = [], (f + t) / 2
    for i in range(n + 1):
        x = -lx / 2 + lx * i / n
        for y in (f, t):
            obs.append(esteio(x, y, h, 0.16))
        obs.append(cx((0.14, f - t, 0.22), (x, ym, h - 0.1), "Tabua", ESCURA, 0.012))
        obs.append(cx((0.12, 0.12, (f - t) / 2 * pend), (x, ym, h + (f - t) / 4 * pend), "Tabua", ESCURA, 0.012))
        for s in (-1, 1):
            obs.append(cx((0.09, 1.5, 0.12), (x, (f if s > 0 else t) - s * 0.55, h - 0.6), "Tabua", ESCURA, 0.01, rot=(s * -0.78, 0, 0)))
    tel, topo = duas_aguas(lx, f, t, h, pend, beiral=1.0, tipo="zinco", lateral=0.8)
    for o in tel:
        if o.data.materials and o.data.materials[0].name == "Zinco":
            cor(o, c)
    return obs + tel, topo


def serraria():
    lx, f, t = 27.0, 5.0, -5.0
    obs, topo = barracao(lx, f, t, 4.4, 5)
    obs.append(cx((lx + 1, f - t + 1, 0.5), (0, 0, -0.19), "Cimento", (0.95, 0.85, 0.72), 0.03))
    solido((lx + 1, f - t + 1, 0.5), (0, 0, -0.19))
    # Fundo tapado de costaneira, e o letreiro na testeira.
    for i in range(110):
        x = -lx / 2 + lx * (i + 0.5) / 110
        k = random.uniform(0.7, 1.1)
        obs.append(cx((0.24, 0.035, 2.7 + random.uniform(-0.12, 0.12)), (x, t - 0.1 + (i % 2) * 0.03, 1.4), "Tabua", tuple(k * m for m in MADEIRA), 0.004))
    solido((lx, 0.2, 2.7), (0, t - 0.1, 1.35))
    obs.append(cx((9.0, 0.06, 1.0), (0, f + 0.98, 4.15), "Pintada", (0.42, 0.13, 0.06), 0.01))
    # Serra-fita: dois volantes, lâmina e o carro com a tora.
    x, y = 1.0, -1.2
    obs += [cx((1.0, 1.1, 0.9), (x, y, 0.45), "Ferro", VERDE, 0.05, seg=2), cx((0.35, 0.45, 2.6), (x + 0.15, y - 0.45, 1.75), "Ferro", VERDE, 0.05, seg=2)]
    solido((1.1, 1.4, 3.2), (x, y, 1.6))
    for z in (0.95, 2.75):
        obs.append(cor(torno([(-0.05, 0.62), (0.05, 0.62), (0.05, 0.54), (0.012, 0.52), (0.012, 0.10), (0.06, 0.08), (-0.06, 0.08), (-0.012, 0.10), (-0.012, 0.52), (-0.05, 0.54), (-0.05, 0.62)], "Ferro", 40), (0.35, 0.36, 0.34)))
        obs[-1].rotation_euler, obs[-1].location = (0, 0, 0), (x - 0.25, y + 0.1, z)
    obs.append(cx((0.006, 0.07, 1.8), (x - 0.25, y + 0.72, 1.85), "Ferro", (0.75, 0.75, 0.75), 0))
    for s in (-0.45, 0.45):
        obs.append(cx((14.0, 0.07, 0.10), (0, y + 1.35 + s, 0.11), "Ferro", FERRUGEM, 0.01))
    obs += [cx((3.6, 1.1, 0.16), (-2.5, y + 1.35, 0.42), "Ferro", LARANJA, 0.02), cor(tora(0.30, 4.2, (-2.4, y + 1.30, 0.80), "X"), (0.85, 0.75, 0.62))]
    solido((3.8, 1.1, 1.1), (-2.5, y + 1.35, 0.55))
    obs.append(monte(1.3, 1.1, 0.85, (4.2, -3.2, 0.05), "Juta", (1.25, 0.95, 0.55), 5))
    obs += pilha_tabuas(8.5, -2.6, 4.2, 1.3, 14, 0.06) + pilha_tabuas(8.4, 0.6, 4.2, 1.3, 9, 0.06) + pilha_tabuas(-9.5, -2.8, 4.2, 1.3, 17, 0.06)
    # Pátio de toras do lado de fora.
    obs += pilha_toras(-19.0, 3.0, 5.6, 6, eixo="Y", z=-0.05) + pilha_toras(-22.6, 3.4, 5.6, 5, eixo="Y", z=-0.05) + pilha_toras(18.6, -1.0, 5.6, 5, eixo="Y", z=-0.05)
    for q in (-7, 0.5, 8):
        luz((q, 1.0, 4.0), 13.0)
        obs.append(cor(cilindro(0.05, 0.12, (q, 1.0, 4.18), "Lampada", "Z", 16, 0.02), (1, 1, 1)))
    return obs


def olaria():
    """Olaria: forno redondo com cinta de ferro, chaminé alta e barracão de secagem cheio de tijolo."""
    obs, topo = barracao(17.0, 4.2, -4.2, 3.5, 4, (0.80, 0.62, 0.50))
    girar(obs, 0, (4.0, 0, 0))
    for q in caixas:
        q[0][0] = round(q[0][0] + 4.0, 3)
    fx, fy, r = -9.0, -0.5, 3.1
    p = cor(torno([(-0.5, r + 0.05), (0.0, r), (2.2, r - 0.05), (2.35, r + 0.10), (2.55, r + 0.10), (2.6, r - 0.15), (3.4, r - 0.9), (3.95, r - 1.9), (4.15, 0.35), (4.3, 0.35), (4.3, 0.0)], "Tijolo", 40, angulo=30), (1, 0.9, 0.85))
    p.rotation_euler, p.location = (0, -math.pi / 2, 0), (fx, fy, 0)
    obs.append(p)
    for z in (0.55, 1.35, 2.0):
        a = cor(torno([(-0.05, r + 0.015), (-0.05, r + 0.05), (0.05, r + 0.05), (0.05, r + 0.015)], "Ferro", 40), FERRUGEM)
        a.rotation_euler, a.location = (0, -math.pi / 2, 0), (fx, fy, z)
        obs.append(a)
    solido((5.4, 4.6, 3.4), (fx, fy, 1.7))
    solido((4.6, 5.6, 3.0), (fx, fy, 1.5))
    for a in (0.4, 1.57, 2.75):  # bocas da fornalha
        x, y = fx + math.cos(a) * (r + 0.05), fy + math.sin(a) * (r + 0.05)
        obs += [cx((0.35, 1.3, 1.25), (x, y, 0.55), "Tijolo", (0.9, 0.8, 0.75), 0.03, rot=(0, 0, a)), cx((0.10, 0.7, 0.7), (x + math.cos(a) * 0.17, y + math.sin(a) * 0.17, 0.5), "Ferro", PRETO, 0.05, rot=(0, 0, a))]
    ch = cor(torno([(-0.5, 1.05), (1.4, 1.0), (1.45, 0.85), (11.0, 0.52), (11.1, 0.66), (11.5, 0.66), (11.6, 0.5), (11.55, 0.36), (10.8, 0.36)], "Tijolo", 24, angulo=30), (1, 0.88, 0.8))
    ch.rotation_euler, ch.location = (0, -math.pi / 2, 0), (fx - 0.6, fy - 5.0, 0)
    obs += [ch, cx((0.9, 2.2, 0.8), (fx - 0.4, fy - 3.5, 0.2), "Tijolo", ch=0.02)]
    solido((1.9, 1.9, 11), (fx - 0.6, fy - 5.0, 5.5))
    # Tijolo empilhado para secar: fileiras de verdade só na casca de cada pilha.
    for x, y, nx, nz in ((-1.6, -2.4, 9, 12), (1.6, -2.4, 9, 14), (4.8, -2.4, 9, 10), (8.0, -2.4, 9, 13), (-1.6, 1.6, 9, 9), (1.6, 1.6, 9, 6), (8.2, 1.4, 9, 11)):
        l, hz = nx * 0.235, nz * 0.095
        obs.append(cx((l - 0.05, 0.96, hz - 0.04), (x, y, hz / 2), "Tijolo", (0.8, 0.5, 0.4), 0))
        for k in range(nz):
            for i in range(nx):
                for s in (-1, 1):
                    q = random.uniform(0.75, 1.15)
                    obs.append(cx((0.205, 0.11, 0.078), (x - l / 2 + (i + 0.5 + 0.25 * (k % 2)) * 0.235, y + s * 0.47, 0.05 + k * 0.095), "Fibra", (0.42 * q, 0.15 * q, 0.07 * q), 0.004))
        solido((l + 0.1, 1.15, hz), (x, y, hz / 2))
    obs += pilha_toras(-14.6, 1.5, 2.2, 7, 0.10, eixo="X")
    obs.append(monte(2.4, 2.0, 1.5, (-15.0, -4.2, 0), "Reboco", (0.36, 0.16, 0.09), 9))
    for q in (0.0, 8.0):
        luz((q, 0.0, 3.1), 12.0)
        obs.append(cor(cilindro(0.05, 0.12, (q, 0.0, 3.28), "Lampada", "Z", 16, 0.02), (1, 1, 1)))
    return obs + lampada((fx + 1.4, fy + r - 0.35, 2.3))


def britador():
    """Britador da pedreira: moega, britador de mandíbula, peneira e esteira até o monte de brita."""
    obs, C = [], AMARELO
    for x in (-6.0, -2.6):
        for y in (-1.6, 1.6):
            obs.append(cx((0.26, 0.26, 5.6), (x, y, 2.5), "Ferro", C, 0.02))
            solido((0.3, 0.3, 5.6), (x, y, 2.5))
    for z in (2.2, 4.8):
        for y in (-1.6, 1.6):
            obs.append(cx((3.7, 0.18, 0.24), (-4.3, y, z), "Ferro", C, 0.015))
        for x in (-6.0, -2.6):
            obs.append(cx((0.18, 3.4, 0.24), (x, 0, z), "Ferro", C, 0.015))
    q = lambda l, a, z: [(-4.3 + sx * l / 2, sy * a / 2, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    obs.append(cor(loft([q(1.2, 1.1, 4.4), q(4.6, 4.0, 6.9), q(4.7, 4.1, 7.3)], "Ferro", tampas=(False, False), suave=False), (0.45, 0.33, 0.12)))
    obs.append(monte(1.9, 1.6, 0.9, (-4.3, 0, 6.55), "Cimento", (0.55, 0.55, 0.56), 3, False))
    obs += [cx((2.2, 1.9, 2.0), (-4.3, 0, 3.4), "Ferro", (0.34, 0.36, 0.34), 0.08, seg=2), cx((1.3, 1.5, 1.4), (-4.3, 0, 1.6), "Ferro", FERRUGEM, 0.05)]
    solido((4.6, 4.2, 7.0), (-4.3, 0, 3.6))
    for s in (-1, 1):
        obs.append(cor(cilindro(0.95, 0.22, (-4.3, s * 1.15, 3.6), "Ferro", "Y", 40, 0.03), (0.2, 0.2, 0.2)))
    # Esteira
    a, b = Vector((-3.6, 0, 0.7)), Vector((8.0, 0, 5.2))
    ang = -math.atan2(b.z - a.z, b.x - a.x)
    m, comp = (a + b) / 2, (b - a).length
    for s in (-1, 1):
        obs.append(cx((comp, 0.10, 0.30), (m.x, s * 0.52, m.z), "Ferro", C, 0.015, rot=(0, ang, 0)))
    obs += [cx((comp, 0.86, 0.03), (m.x, 0, m.z + 0.16), "Ferro", PRETO, 0.005, rot=(0, ang, 0)), cx((comp - 0.4, 0.45, 0.10), (m.x, 0, m.z + 0.21), "Cimento", (0.55, 0.55, 0.56), 0.04, rot=(0, ang, 0))]
    solido((comp, 1.2, 0.6), (m.x, 0, m.z))
    caixas[-1][2] = 0
    caixas[-1] = [caixas[-1][0], [0.8, 0.5, 0.8], 0]
    for x, h in ((1.5, 2.4), (5.6, 4.0)):
        for s in (-1, 1):
            obs.append(cx((0.14, 0.14, h + 0.4), (x, s * 0.6, h / 2 - 0.2), "Ferro", C, 0.012))
            obs.append(cx((0.06, 0.06, h * 1.1), (x, 0, h / 2), "Ferro", C, 0.008, rot=(s * math.atan(1.2 / h), 0, 0)))
        solido((0.3, 1.4, h), (x, 0, h / 2))
    obs.append(cor(cilindro(0.22, 1.0, (8.0, 0, 5.25), "Ferro", "Y", 24, 0.02), (0.3, 0.3, 0.3)))
    obs += [monte(3.6, 3.3, 2.9, (9.8, 0, 0), "Cimento", (0.60, 0.60, 0.62), 11), monte(2.6, 2.4, 1.7, (4.6, -5.4, 0), "Cimento", (0.52, 0.50, 0.50), 12), rochedo((-9.2, 2.0, 0.6), 1.2, 4), rochedo((-9.6, -0.8, 0.4), 0.9, 5), rochedo((-8.2, -2.6, 0.35), 0.8, 6)]
    # Cabine do operador
    obs += [cx((2.2, 2.0, 2.3), (-0.4, -3.6, 1.2), "Zinco", (0.8, 0.85, 0.8), 0.02), cx((1.2, 0.04, 0.9), (-0.4, -2.59, 1.6), "Janela", ch=0), cx((2.7, 2.6, 0.08), (-0.4, -3.6, 2.42), "Zinco", (0.8, 0.8, 0.8), 0.01)]
    solido((2.2, 2.0, 2.4), (-0.4, -3.6, 1.2))
    luz((-0.4, -1.6, 2.6), 13.0)
    obs.append(cor(cilindro(0.09, 0.14, (-0.4, -2.4, 2.55), "Lampada", "Y", 16, 0.02), (1, 1, 1)))
    return obs


# ------------------------------------------------------------------ represa, porto e estação
def canoa(pos, giro_, c):
    secs = []
    for i in range(15):
        y = -2.6 + 5.2 * i / 14
        w = 0.52 * (1 - abs(y / 2.62) ** 2.6)
        sobe = 0.24 * abs(y / 2.6) ** 3
        secs.append([(w * math.cos(a), y, 0.02 + sobe + 0.36 * (1 - abs(math.sin(a)) ** 0.8) * 1.0) for a in [math.pi + math.pi * k / 10 for k in range(11)]] + [(w * 0.88 * math.cos(a), y, 0.07 + sobe + 0.33 * (1 - abs(math.sin(a)) ** 0.8)) for a in [math.tau - math.pi * k / 10 for k in range(11)]])
    ob = cor(loft(secs, "Pintada", angulo=50), c)
    obs = [ob] + [cx((0.8, 0.22, 0.03), (0, y, 0.30), "Tabua", MADEIRA, 0.006) for y in (-1.1, 0.7)]
    return girar(obs, giro_, pos)


def pier():
    """Trapiche de pescador, com canoas amarradas. O chão fica 55 cm acima da água."""
    obs, L, W = [], 18.0, 3.0
    for i in range(round(L / 0.21)):
        k = random.uniform(0.75, 1.1)
        obs.append(cx((W + random.uniform(-0.1, 0.1), 0.195, 0.05), (random.uniform(-0.03, 0.03), -L / 2 + 0.21 * (i + 0.5), -0.03), "Tabua", tuple(k * c for c in (0.85, 0.80, 0.74)), 0.006))
    for y in range(-8, 9, 3):
        for x in (-1.35, 1.35):
            obs.append(cor(tora(0.12, 5.0, (x, y, -1.75 if y < 5 else -2.2)), (0.5, 0.48, 0.44)))
        obs.append(cx((3.0, 0.12, 0.18), (0, y, -0.15), "Tabua", ESCURA, 0.01))
    solido((W, L + 1.0, 0.4), (0, 0, -0.2))
    for x, y, g, c in ((2.35, 4.5, 0.12, AZUL), (-2.4, 5.8, -0.2, (0.55, 0.12, 0.06)), (2.6, -0.8, 0.05, VERDE)):
        obs += canoa((x, y, -0.72), g, c)
    for i in range(3):
        obs.append(cx((0.62, 0.42, 0.30), (-0.9, -5.0 + i * 0.7, 0.15), "Tabua", MADEIRA, 0.01))
    solido((0.7, 2.0, 0.35), (-0.9, -4.3, 0.17))
    obs += [cx((0.10, 0.10, 2.9), (1.4, 8.4, 1.4), "Tabua", MADEIRA, 0.01), cor(cilindro(0.07, 0.16, (1.4, 8.4, 2.95), "Lampada", "Z", 16, 0.02), (1, 1, 1))]
    luz((1.4, 8.4, 2.8), 9.0)
    return obs


def estacao():
    """Estação de trem de tijolo inglês, plataforma coberta, trilho e um vagão esquecido."""
    lx, f, t, h = 18.0, 0.4, -5.2, 4.2
    obs = []
    P = 1.0
    obs.append(cx((26.0, 9.4, P + 0.7), (0, -1.2, (P - 0.7) / 2), "Cimento", ch=0.04))
    solido((26.0, 9.4, P + 0.7), (0, -1.2, (P - 0.7) / 2))
    antes, la = len(caixas), len(luzes)
    p = lambda q: (q, 1.2, 0.05, 2.7, "porta")
    j = lambda q: (q, 1.1, 1.0, 1.7, "janela")
    c = parede((lx / 2, f), (-lx / 2, f), h, 0.35, [j(1.8), p(4.4), j(7.0), p(9.0), j(11.0), p(13.6), j(16.2)], mat="Tijolo", tinta=VERDE)
    c += parede((-lx / 2, f), (-lx / 2, t), h, 0.35, [j(1.8), j(3.9)], mat="Tijolo", tinta=VERDE)
    c += parede((-lx / 2, t), (lx / 2, t), h, 0.35, [j(2.0 + i * 3.5) for i in range(5)], mat="Tijolo", tinta=VERDE)
    c += parede((lx / 2, t), (lx / 2, f), h, 0.35, [j(1.8), j(3.9)], mat="Tijolo", tinta=VERDE)
    for x in (-lx / 2, lx / 2):
        for y in (f, t):
            c.append(cx((0.55, 0.55, h + 0.2), (x, y, h / 2), "Reboco", CAL, 0.03))
    c.append(cx((lx + 0.5, 0.46, 0.25), (0, f, h - 0.05), "Reboco", CAL, 0.03))
    tel, topo = duas_aguas(lx, f, t, h, 0.62, beiral=0.5, lateral=0.5)
    c += tel + oitao(lx, f, t, h, topo, "Tijolo", 0.35)
    # Marquise de ferro fundido.
    for i in range(6):
        x = -9.5 + i * 3.8
        q = cor(torno([(0, 0.20), (0.25, 0.20), (0.32, 0.11), (0.7, 0.085), (2.7, 0.075), (2.8, 0.13), (3.0, 0.16)], "Ferro", 18), VERDE)
        q.rotation_euler, q.location = (0, -math.pi / 2, 0), (x, f + 2.5, 0)
        c.append(q)
        solido((0.3, 0.3, 3.0), (x, f + 2.5, 1.5))
        for s in (-1, 1):
            c.append(cor(tubo([(x, f + 2.5, 2.35), (x + s * 0.45, f + 2.5, 2.65), (x + s * 0.8, f + 2.5, 3.0)], 0.03, "Ferro"), VERDE))
        c.append(cor(tubo([(x, f + 0.15, 3.35), (x, f + 3.3, 2.98)], 0.045, "Ferro"), VERDE))
    c.append(cx((20.5, 0.10, 0.16), (0, f + 2.5, 3.02), "Ferro", VERDE, 0.01))
    c.append(agua_telhado(-10.4, 10.4, f + 3.4, 3.02, f + 0.1, 3.45, "zinco"))
    for i in range(44):  # lambrequim
        x = -10.3 + 20.6 * (i + 0.5) / 44
        c.append(cx((0.40, 0.025, 0.24 if i % 2 else 0.34), (x, f + 3.42, 2.92), "Pintada", BRANCO, 0.004))
    c.append(cx((4.8, 0.10, 0.75), (0, f + 0.25, 3.72), "Pintada", (0.86, 0.80, 0.66), 0.02))
    rel = cor(cilindro(0.36, 0.14, (5.7, f + 1.0, 2.75), "Pintada", "X", 32, 0.02), BRANCO)
    c += [rel, cor(tubo([(5.7, f + 0.1, 3.1), (5.7, f + 1.0, 3.12)], 0.025, "Ferro"), PRETO)]
    for x in (-6.8, -1.9, 2.4, 6.6):
        c += [cx((1.7, 0.42, 0.05), (x, f + 0.55, 0.46), "Tabua", MADEIRA, 0.01), cx((1.7, 0.05, 0.42), (x, f + 0.30, 0.78), "Tabua", MADEIRA, 0.01)] + [cx((0.06, 0.4, 0.46), (x + s * 0.7, f + 0.52, 0.22), "Ferro", PRETO, 0.01) for s in (-1, 1)]
    c += lampada((-4.6, f + 0.18, 3.0)) + lampada((4.6, f + 0.18, 3.0))
    girar(c, 0, (0, 0, P))
    for q in caixas[antes:]:
        q[0][1] = round(q[0][1] + P, 3)
    for q in luzes[la:]:
        q[1] += P
    obs += c
    for i in range(4):  # escada para o largo
        obs.append(cx((2.4, 0.34, 0.24), (-11.2, 3.65 + i * 0.32, 0.82 - i * 0.24), "Cimento", ch=0.02))
    # Linha morta do outro lado do prédio, com o vagão.
    yt = -8.2
    obs.append(cx((40.0, 2.8, 0.3), (0, yt, 0.0), "Cimento", (0.62, 0.60, 0.58), 0.10))
    for i in range(62):
        k = random.uniform(0.7, 1.0)
        obs.append(cx((0.22, 2.1, 0.14), (-19.7 + i * 0.645, yt + random.uniform(-0.05, 0.05), 0.18), "Tabua", (0.55 * k, 0.48 * k, 0.42 * k), 0.01))
    for s in (-0.55, 0.55):
        obs += [cx((40.0, 0.06, 0.05), (0, yt + s, 0.38), "Ferro", FERRUGEM, 0.008), cx((40.0, 0.12, 0.03), (0, yt + s, 0.265), "Ferro", FERRUGEM, 0.004), cx((40.0, 0.02, 0.10), (0, yt + s, 0.32), "Ferro", FERRUGEM, 0)]
    vx = -13.0
    for i in range(38):
        k = random.uniform(0.75, 1.05)
        x = vx - 3.4 + 6.8 * (i + 0.5) / 38
        for s in (-1, 1):
            if s > 0 and abs(x - vx) < 0.85:
                continue
            obs.append(cx((0.17, 0.04, 2.3), (x, yt + s * 1.2, 2.25), "Pintada", (0.36 * k, 0.12 * k, 0.07 * k), 0.004))
    for s in (-1, 1):
        obs += [cx((0.04, 2.4, 2.3), (vx + s * 3.42, yt, 2.25), "Pintada", (0.34, 0.11, 0.07), 0.004), cx((0.10, 2.5, 0.12), (vx + s * 3.45, yt, 2.3), "Ferro", FERRUGEM, 0.01)]
        for y in (-1.22, 1.22):
            obs.append(cx((0.12, 0.10, 2.4), (vx + s * 3.4, yt + y, 2.25), "Ferro", FERRUGEM, 0.01))
        for e in (-0.8, 0.8):
            for y in (-0.55, 0.55):
                obs.append(cor(cilindro(0.42, 0.12, (vx + s * 2.2 + e, yt + y, 0.82), "Ferro", "Y", 32, 0.02), FERRUGEM))
        obs.append(cx((2.3, 1.3, 0.18), (vx + s * 2.2, yt, 0.85), "Ferro", (0.12, 0.08, 0.06), 0.02))
    obs.append(cx((7.1, 2.4, 0.18), (vx, yt, 1.08), "Ferro", (0.14, 0.09, 0.07), 0.02))
    arco = [(1.35 * math.cos(a), 0.5 * math.sin(a)) for a in [math.pi * k / 12 for k in range(13)]]
    obs.append(cor(loft([[(x, yt + y, 3.42 + z) for y, z in arco] + [(x, yt + y * 0.97, 3.38 + z * 0.9) for y, z in arco[::-1]] for x in (vx - 3.6, vx + 3.6)], "Zinco", angulo=40), ZINCO_VELHO))
    solido((7.2, 2.5, 3.8), (vx, yt, 2.1))
    solido((40, 2.4, 0.6), (0, yt, 0.05))
    return obs


def vertedouro():
    """Vertedouro no meio da barragem: a pista passa por cima (ao longo de Y); lago em +X, queda em -X."""
    obs = [cx((9.0, 13.0, 1.2), (0, 0, -0.62), "Cimento", ch=0.04)]
    solido((9.0, 13.0, 1.2), (0, 0, -0.62))
    for x in (-4.3, 4.3):
        obs.append(cx((0.30, 13.0, 0.95), (x, 0, 0.42), "Cimento", ch=0.03))
        obs.append(cx((0.46, 13.2, 0.12), (x, 0, 0.94), "Cimento", ch=0.03))
        solido((0.35, 13.2, 1.2), (x, 0, 0.5))
        for i in range(8):
            obs.append(cx((0.34, 0.28, 1.0), (x, -6.1 + i * 1.743, 0.44), "Cimento", (0.92, 0.92, 0.92), 0.03))
    for y in (-6.0, -2.0, 2.0, 6.0):
        obs.append(cx((12.5, 0.8, 9.0), (-1.2, y, -5.5), "Cimento", ch=0.05))
        obs.append(cx((0.6, 0.6, 4.4), (5.3, y, 1.2), "Cimento", ch=0.03))
        solido((0.7, 0.7, 4.4), (5.3, y, 1.2))
    # Comportas e o quadro que as levanta.
    obs.append(cx((0.9, 13.4, 0.35), (5.3, 0, 3.5), "Cimento", ch=0.04))
    for y in (-4.0, 0.0, 4.0):
        obs += [cx((0.16, 3.2, 4.0), (5.2, y, -2.2), "Ferro", FERRUGEM, 0.02)] + [cx((0.28, 3.2, 0.16), (5.2, y, -3.6 + k * 0.9), "Ferro", FERRUGEM, 0.02) for k in range(4)]
        obs += [cor(tubo([(5.3, y, -0.2), (5.3, y, 4.3)], 0.05, "Ferro"), (0.4, 0.4, 0.4)), cx((0.55, 0.7, 0.5), (5.3, y, 3.92), "Ferro", AMARELO, 0.05, seg=2)]
        v = cor(torno([(-0.02, 0.36), (0.02, 0.36), (0.02, 0.31), (-0.02, 0.31), (-0.02, 0.36)], "Ferro", 32), VERMELHO)
        v.rotation_euler, v.location = (0, 0, 0), (4.92, y, 3.95)
        obs.append(v)
        # Rápido de concreto, com a lâmina d'água descendo.
        z0, z1 = -2.4, -13.0
        pts = [(-1.0, z0), (-4.0, z0 - 0.4), (-7.0, z0 - 2.6), (-11.0, z1 + 2.0), (-14.0, z1 + 0.4), (-18.0, z1)]
        s = [[(x, y - 1.62, z), (x, y + 1.62, z), (x, y + 1.62, z - 1.2), (x, y - 1.62, z - 1.2)] for x, z in pts]
        obs.append(cor(loft(s, "Cimento", angulo=30), (0.8, 0.85, 0.82)))
    for y in (-6.4, 6.4):
        s = [[(x, y - 0.3, z + 1.6), (x, y + 0.3, z + 1.6), (x, y + 0.3, z - 1.6), (x, y - 0.3, z - 1.6)] for x, z in ((-4.4, -2.0), (-7.0, -5.0), (-11.0, -11.0), (-14.0, -12.6), (-18.0, -13.0))]
        obs.append(cor(loft(s, "Cimento", angulo=30), (1, 1, 1)))
    for y in (-5.6, 5.6):
        obs += [cor(tubo([(-4.2, y, 0.9), (-4.2, y, 4.4), (-3.4, y, 4.7)], 0.05, "Ferro"), (0.5, 0.5, 0.5)), cor(cilindro(0.09, 0.3, (-3.2, y, 4.66), "Lampada", "X", 16, 0.02), (1, 1, 1))]
        luz((-3.2, y, 4.5), 13.0)
    return obs


# ------------------------------------------------------------------ alto da serra e mata
def torre_radio():
    obs = [cx((3.4, 3.4, 0.9), (0, 0, -0.2), "Cimento", ch=0.04)]
    solido((3.0, 3.0, 5.0), (0, 0, 2.4))
    R, B = (0.62, 0.10, 0.05), (0.86, 0.86, 0.84)
    obs += trelica((0, 0), (0, 0), 2.5, 0.55, 0.2, 30.0, 14, [R, B, R, B, R, B, R])
    obs.append(cor(tubo([(0, 0, 30), (0, 0, 35)], 0.045, "Ferro"), R))
    for z, a in ((24.0, 0.5), (20.5, 3.4), (26.5, 2.2)):
        d = cor(torno([(0, 0.0), (0.05, 0.35), (0.16, 0.62), (0.30, 0.80), (0.27, 0.80), (0.12, 0.6), (0.03, 0.3), (0.02, 0.0)], "Fibra", 36), BRANCO)
        d.rotation_euler, d.location = (0, 0, a), (math.cos(a) * 0.75, math.sin(a) * 0.75, z)
        obs.append(d)
    for k in range(4):
        obs.append(cor(tubo([(-0.5 + k * 0.33, 0.5, 28 + k * 0.4), (-0.5 + k * 0.33, 0.5, 30.5 + k * 0.4)], 0.025, "Ferro"), B))
    obs += [cx((2.8, 2.4, 2.5), (4.2, 0.5, 1.15), "Reboco", CAL, 0.02), cx((3.3, 2.9, 0.12), (4.2, 0.5, 2.48), "Cimento", ch=0.02), cx((0.85, 0.05, 1.95), (3.9, 1.72, 1.0), "Ferro", (0.25, 0.3, 0.32), 0.01)]
    solido((2.8, 2.4, 2.5), (4.2, 0.5, 1.2))
    obs.append(cor(cilindro(0.10, 0.18, (0, 0, 35.1), "Lampada", "Z", 16, 0.03), (1, 0.2, 0.1)))
    luz((3.9, 2.2, 2.3), 8.0)
    return obs


def mirante():
    """Mirante de madeira roliça, com escada e telhadinho."""
    obs, H, l = [], 3.4, 3.6
    for sx in (-1, 1):
        for sy in (-1, 1):
            obs.append(esteio(sx * l / 2, sy * l / 2, H + 2.9, 0.13))
    for s in (-1, 1):
        obs += [cx((l * 1.25, 0.07, 0.16), (0, s * l / 2, H / 2), "Tabua", ESCURA, 0.01, rot=(0, s * 0.72, 0)), cx((0.07, l * 1.25, 0.16), (s * l / 2, 0, H / 2), "Tabua", ESCURA, 0.01, rot=(s * 0.72, 0, 0)), cx((l + 0.6, 0.14, 0.2), (0, s * l / 2, H - 0.14), "Tabua", ESCURA, 0.01)]
    for i in range(20):
        k = random.uniform(0.8, 1.1)
        obs.append(cx((0.19, l + 0.7, 0.05), (-l / 2 - 0.25 + (l + 0.5) * (i + 0.5) / 20, 0, H), "Tabua", tuple(k * c for c in MADEIRA), 0.006))
    solido((l + 0.5, l + 0.7, 0.3), (0, 0, H))
    for a, b in (((-l / 2, l / 2), (l / 2, l / 2)), ((-l / 2, -l / 2), (-l / 2, l / 2)), ((l / 2, -l / 2), (l / 2, l / 2)), ((-l / 2, -l / 2), (0.5, -l / 2))):
        obs += guarda_corpo(a, b, 1.05, 1.2, z=H)
    for i in range(13):
        obs.append(cx((0.95, 0.28, 0.05), (1.2, -l / 2 - 0.35 - i * 0.29, H - 0.24 - i * 0.255), "Tabua", MADEIRA, 0.008))
    for s in (-0.45, 0.45):
        obs.append(cx((0.06, 5.2, 0.22), (1.2 + s, -l / 2 - 1.95, H / 2 + 0.0), "Tabua", ESCURA, 0.01, rot=(math.atan(0.255 / 0.29), 0, 0)))
    obs.append(piramide(l + 1.5, l + 1.5, (0, 0, H + 2.8), 1.5))
    return obs


def cruzeiro():
    obs = []
    for i in range(3):
        l = 3.0 - i * 0.8
        obs.append(cx((l, l, 0.75), (0, 0, 0.05 + i * 0.32), "Cimento", PEDRA, 0.05, seg=2))
        solido((l, l, 0.75), (0, 0, 0.05 + i * 0.32))
    obs += [cx((0.30, 0.30, 6.6), (0, 0, 4.2), "Tabua", (0.62, 0.52, 0.42), 0.03, seg=2), cx((2.9, 0.26, 0.28), (0, 0, 6.0), "Tabua", (0.62, 0.52, 0.42), 0.03, seg=2)]
    solido((0.3, 0.3, 6.6), (0, 0, 4.2))
    obs.append(cor(tubo([(-1.0, 0.16, 6.1), (-0.5, 0.2, 5.5), (0, 0.2, 5.25), (0.5, 0.2, 5.5), (1.0, 0.16, 6.1)], 0.05, "Juta"), BRANCO))
    for x in (-0.6, 0.0, 0.5):
        obs.append(cor(cilindro(0.035, 0.16, (x, 0.75, 0.82), "Reboco", "Z", 12, 0.004), CAL))
    return obs


def tapera():
    """Casa de pau a pique abandonada: parede caída, meio telhado e mato entrando."""
    lx, f, t, h = 7.0, 2.6, -2.6, 2.5
    BARRO = (0.52, 0.30, 0.18)

    def ruina(p0, p1, alturas):
        a, b = Vector((*p0, 0)), Vector((*p1, 0))
        n = len(alturas) - 1
        d = (b - a).normalized()
        nn = Vector((-d.y, d.x, 0)) * 0.1
        v = []
        for i, z in enumerate(alturas):
            p = a.lerp(b, i / n)
            v += [p + nn + Vector((0, 0, -0.3)), p + nn + Vector((0, 0, z)), p - nn + Vector((0, 0, z * 0.985)), p - nn + Vector((0, 0, -0.3))]
        fs = [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(n) for k in range(4)] + [(3, 2, 1, 0), (n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3)]
        m, hz = (a + b) / 2, sum(alturas) / (n + 1)
        if hz > 0.4:
            solido(((b - a).length, 0.24, hz), (m.x, m.y, hz / 2), math.atan2(d.y, d.x))
        return cor(malha("r", v, [tuple(reversed(q)) for q in fs], "Reboco", suave=False), BARRO)
    obs = [ruina((-lx / 2, t), (lx / 2, t), [h, h, h - 0.2, h, h - 0.1, h - 0.5, 1.7, 1.2, 0.9]), ruina((-lx / 2, f), (-lx / 2, t), [h, h, h, h, h]),
           ruina((-lx / 2, f), (-1.0, f), [h, h, h - 0.1, h - 0.3]), ruina((0.1, f), (lx / 2, f), [1.9, 1.3, 0.8, 0.5, 0.35]), ruina((lx / 2, t), (lx / 2, f), [0.9, 0.6, 0.4, 0.5, 0.35])]
    for x in (-lx / 2, -1.0, 0.1, lx / 2):
        for y in (f, t):
            z = h + 0.2 if x < 0 else random.uniform(1.4, 2.6)
            obs.append(esteio(x, y, z, 0.09, c=(0.55, 0.48, 0.42)))
    obs.append(agua_telhado(-lx / 2 - 0.4, -0.6, f + 0.5, h - 0.05, 0, h + 1.3))
    obs.append(agua_telhado(-lx / 2 - 0.4, 0.3, t - 0.5, h - 0.05, 0, h + 1.3))
    for i in range(7):
        x = -0.4 + i * 0.6
        obs.append(cx((0.07, 3.2, 0.09), (x, (1 if i % 2 else -1) * 1.35, h + 0.45 - i * 0.12), "Tabua", ESCURA, 0.006, rot=((-1 if i % 2 else 1) * (0.42 + i * 0.05), 0, random.uniform(-0.15, 0.15))))
    for i in range(26):
        obs.append(cx((0.2, 0.4, 0.025), (random.uniform(0.3, 3.2), random.uniform(-2.2, 2.2), 0.05), "Fibra", (0.42, 0.17, 0.09), 0.004, rot=(random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3))))
    obs.append(monte(1.3, 0.9, 0.5, (2.2, f - 0.4, 0), "Reboco", BARRO, 21))
    return obs


# ------------------------------------------------------------------ obras e achados
def ponte_nova():
    return ponte()


def ponte_quebrada():
    """O que a cheia deixou da Ponte Alta: as duas cabeceiras, com o vão do meio no rio."""
    L, W, obs = 29.0, 4.7, []
    for s in (-1, 1):
        y1 = L / 2
        for x in (-1.55, -0.5, 0.5, 1.55):
            c = random.uniform(5.2, 7.8)
            obs.append(cor(tora(0.21, c, (x, s * (y1 - c / 2), -0.42), "Y"), (0.6, 0.55, 0.5)))
        for i in range(21):
            k = random.uniform(0.6, 0.95)
            if i > 15 and random.random() < 0.5:
                continue
            cai = max(0, i - 15) * 0.05
            obs.append(cx((W + random.uniform(-0.2, 0.2), 0.25, 0.10), (random.uniform(-0.1, 0.1), s * (y1 - 0.14 - i * 0.27), -0.13 - cai), "Tabua", tuple(k * m for m in (0.95, 0.82, 0.70)), 0.012, rot=(s * cai * 0.8, random.uniform(-0.05, 0.05) * (i > 13), random.uniform(-0.03, 0.03) * (i > 13))))
        solido((W, 6.4, 0.5), (0, s * (y1 - 2.9), -0.26))
        for x in (-1.95, -0.65, 0.65, 1.95):
            t = tora(0.18, 5.6, (x, s * 10.6, -3.4))
            t.rotation_euler = (0, -0.05 * x, 0)
            obs.append(cor(t, (0.6, 0.58, 0.55)))
        solido((4.6, 0.5, 5.0), (0, s * 10.6, -3.6))
        obs.append(cor(tora(0.20, 5.0, (0, s * 10.6, -0.80), "X"), (0.7, 0.66, 0.62)))
        for q in (-1, 1):
            obs += [cx((0.12, 0.12, 1.25), (q * 2.35, s * (y1 - 0.5 - i * 2.6), 0.42), "Tabua", MADEIRA, 0.012, rot=(0, q * 0.04 * i, 0)) for i in range(3)]
            obs.append(cx((0.045, 5.4, 0.13), (q * 2.32, s * (y1 - 3.0), 0.75), "Tabua", MADEIRA, 0.01, rot=(s * -0.05, 0, 0)))
            solido((0.16, 6.0, 1.1), (q * 2.35, s * (y1 - 3.0), 0.5))
        obs.append(cx((W + 0.8, 1.1, 3.0), (0, s * (L / 2 + 0.42), -1.62), "Cimento", (0.8, 0.76, 0.7), 0.05))
        solido((W, 1.6, 0.5), (0, s * (L / 2 + 0.6), -0.26))
    for x, y, z, a, b in ((-1.0, 1.5, -4.0, 0.4, 0.5), (0.8, -2.0, -4.3, -0.3, 1.1), (1.6, 3.4, -3.6, 0.6, -0.5), (-1.8, -4.2, -3.9, 0.2, 0.9)):
        t = tora(0.2, 6.0, (x, y, z), "Y")
        t.rotation_euler = (math.pi / 2 + a, 0, b)
        obs.append(cor(t, (0.55, 0.5, 0.46)))
    for x in (-1.6, 1.7):
        t = tora(0.18, 3.4, (x, 0.5, -4.4))
        t.rotation_euler = (0.2, 0.12 * x, 0)
        obs.append(cor(t, (0.55, 0.5, 0.46)))
    return obs


def cavalete():
    """Cavalete de interdição atravessado na pista."""
    obs = []
    for x in (-1.6, 1.6):
        for s in (-1, 1):
            obs.append(cx((0.08, 0.08, 1.35), (x, s * 0.22, 0.6), "Tabua", MADEIRA, 0.01, rot=(s * 0.32, 0, 0)))
    for z in (0.75, 1.12):
        for i in range(10):
            obs.append(cx((0.40, 0.04, 0.22), (-1.8 + i * 0.4, 0.13, z), "Pintada", BRANCO if i % 2 else VERMELHO, 0.004))
    solido((4.0, 0.5, 1.3), (0, 0, 0.65))
    obs += [cx((1.5, 0.03, 0.42), (0, 0.17, 1.52), "Pintada", (0.86, 0.80, 0.66), 0.01), cor(cilindro(0.09, 0.14, (-1.6, 0, 1.32), "Lampada", "Z", 14, 0.03), (1, 0.45, 0.1))]
    for x in (-3.0, 3.0):
        obs.append(tambor(x, 0, LARANJA))
    luz((-1.6, 0.2, 1.4), 4.0)
    return obs


def barreira():
    """Barranco que desceu na chuva: terra, pedra e tronco tomando a estrada."""
    T = (0.42, 0.19, 0.10)
    obs = [monte(6.4, 4.2, 2.1, (1.4, 0, -0.15), "Reboco", T, 31), monte(3.4, 3.0, 1.5, (-3.6, 0.8, -0.1), "Reboco", T, 32), monte(3.0, 2.6, 2.6, (5.6, -0.6, 0), "Reboco", T, 33)]
    solido((13.0, 4.6, 1.4), (0.6, 0, 0.6))
    for i, (x, y, z, r) in enumerate(((-2.6, 2.4, 0.5, 0.95), (0.8, 2.9, 0.45, 0.8), (3.4, 2.8, 0.7, 1.15), (-4.8, -1.8, 0.4, 0.7), (0.2, -2.9, 0.5, 0.9), (4.8, -3.0, 0.6, 1.0), (-1.2, 0.4, 1.7, 0.85), (2.8, 0.2, 2.1, 0.9))):
        obs.append(rochedo((x, y, z), r, 40 + i, (0.72, 0.62, 0.55)))
    for x, y, z, a, c in ((-1.0, 1.6, 1.5, 0.35, 7.0), (2.2, -1.2, 1.9, -0.5, 6.0)):
        t = tora(0.22, c, (x, y, z), "X")
        t.rotation_euler = (0, math.pi / 2 + 0.12, a)
        obs.append(cor(t, (0.6, 0.52, 0.46)))
    return obs


def caixote():
    """Caixa de peça escondida no mato, com lona por cima."""
    obs = []
    for z in (0.12, 0.36, 0.60):
        for s in (-1, 1):
            k = random.uniform(0.85, 1.1)
            obs += [cx((1.24, 0.03, 0.21), (0, s * 0.42, z), "Tabua", tuple(k * c for c in (0.95, 0.76, 0.52)), 0.006), cx((0.03, 0.80, 0.21), (s * 0.61, 0, z), "Tabua", tuple(k * c for c in (0.92, 0.74, 0.50)), 0.006)]
    for sx in (-1, 1):
        for sy in (-1, 1):
            obs.append(cx((0.10, 0.05, 0.74), (sx * 0.52, sy * 0.45, 0.37), "Tabua", MADEIRA, 0.006))
    for i in range(5):
        obs.append(cx((1.28, 0.165, 0.025), (0, -0.36 + i * 0.18, 0.745), "Tabua", tuple(random.uniform(0.85, 1.1) * c for c in (0.95, 0.76, 0.52)), 0.005))
    lona = []
    for i in range(9):
        x = -0.75 + i * 0.105
        q = [(-0.62, 0.12), (-0.50, 0.46), (-0.47, 0.76), (-0.2, 0.79 + 0.02 * math.sin(i)), (0.2, 0.785), (0.47, 0.76), (0.51, 0.42), (0.66, 0.06 + 0.04 * math.cos(i * 2))]
        lona.append([(x, y, z) for y, z in q] + [(x, y * 0.985, z - 0.012) for y, z in q[::-1]])
    obs.append(cor(loft(lona, "Fibra", angulo=50), (0.05, 0.20, 0.30)))
    obs += [cx((0.26, 0.012, 0.26), (0.32, 0.44, 0.37), "Pintada", AMARELO, 0.004)]
    solido((1.3, 0.95, 0.78), (0, 0, 0.39))
    return obs


FAZER += [matriz, coreto, casarao, silo, curral, serraria, olaria, britador, pier, estacao, vertedouro, torre_radio, mirante, cruzeiro, tapera, ponte_nova, ponte_quebrada, cavalete, barreira, caixote]
