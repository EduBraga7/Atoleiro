#!/usr/bin/env python3
"""Sintetiza todos os sons do jogo (nenhuma gravação). Uso: python3 ferramentas/gerar_sons.py"""
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

FS = 32000
SAIDA = Path(__file__).resolve().parent.parent / "assets/sons"
SAIDA.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(3)


def gravar(nome, x, pico=0.85):
    x = np.asarray(x, float)
    x = x - x.mean()
    x = x / (np.abs(x).max() + 1e-9) * pico
    with wave.open(str(SAIDA / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(FS)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def banda(x, a, b, ordem=2):
    if a <= 0:
        s = butter(ordem, b, "low", fs=FS, output="sos")
    elif b >= FS / 2:
        s = butter(ordem, a, "high", fs=FS, output="sos")
    else:
        s = butter(ordem, (a, b), "band", fs=FS, output="sos")
    return sosfilt(s, x)


def laco(x, cruz=0.25):
    """Emenda o fim no começo com potência constante."""
    n = int(cruz * FS)
    r = np.sqrt(np.linspace(0, 1, n))
    y = x[:-n].copy()
    y[:n] = y[:n] * r + x[-n:] * r[::-1]
    return y


def ressoa(f, q, dur):
    t = np.arange(int(dur * FS)) / FS
    return np.sin(2 * np.pi * f * t) * np.exp(-np.pi * f / q * t)


def motor(rpm, carga):
    """Diesel 6 cilindros, 4 tempos: 3 explosões por volta. Laço em ciclos inteiros."""
    ciclo = 120.0 / rpm
    ciclos = int(np.ceil(2.4 / ciclo))
    n = int(round(ciclos * ciclo * FS))
    imp_grave, imp_seco, imp_agudo = np.zeros(n), np.zeros(n), np.zeros(n)
    desigual = 1 + np.array([0.10, -0.07, 0.03, -0.12, 0.08, -0.02])
    atraso = np.array([0, 0.012, -0.008, 0.006, -0.012, 0.004])
    for c in range(ciclos):
        for k in range(6):
            pos = int(((c + (k + atraso[k]) / 6) * ciclo) * FS) % n
            g = desigual[k] * (1 + 0.05 * rng.standard_normal())
            imp_grave[pos] += g
            imp_seco[pos] += g * (1 + 0.15 * rng.standard_normal())
            m = int(0.006 * FS)
            i = (pos + np.arange(m)) % n
            imp_agudo[i] += g * rng.standard_normal(m) * np.exp(-np.arange(m) / (0.0016 * FS))
    e = 1.0 if carga else 0.0
    corpo = sum(a * ressoa(f, q, 0.35)[:int(0.35 * FS)] for f, q, a in
                ((58, 3.0, 1.0), (96, 3.5, 0.9 + 0.4 * e), (168, 4, 0.5 + 0.5 * e), (265, 5, 0.22 + 0.4 * e)))
    bloco = sum(a * ressoa(f, q, 0.12) for f, q, a in
                ((520, 6, 0.5), (910, 7, 0.4), (1480, 8, 0.28), (2300, 9, 0.16)))

    def circ(x, h):
        return np.real(np.fft.ifft(np.fft.fft(x) * np.fft.fft(h, n)))
    y = circ(imp_grave, corpo) * (0.75 + 0.55 * e)
    y = y / np.abs(y).max()
    s = circ(imp_seco, bloco)
    y += s / np.abs(s).max() * (0.30 - 0.06 * e)
    a = circ(imp_agudo, ressoa(3100, 2.0, 0.02))
    y += a / np.abs(a).max() * (0.16 if not carga else 0.12)
    # Ar da admissão e turbina: ruído que respira com as explosões.
    env = circ(imp_grave, np.exp(-np.arange(int(0.05 * FS)) / (0.012 * FS)))
    ar = np.real(np.fft.ifft(np.fft.fft(rng.standard_normal(n)) *
                             np.exp(-((np.abs(np.fft.fftfreq(n, 1 / FS)) - 700) / 600) ** 2)))
    y += ar / np.abs(ar).max() * env / env.max() * (0.10 + 0.30 * e)
    if carga:  # saturação: motor forçando "rasga"
        y = np.tanh(y * 1.9) / np.tanh(1.9)
    return y


for r in (650, 1000, 1450, 1950, 2500):
    gravar(f"motor_{r}_leve", motor(r, False), 0.6)
    gravar(f"motor_{r}_forca", motor(r, True), 0.9)


def ruido(d):
    return rng.standard_normal(int(d * FS))


def graos(d, por_s, f0, f1, dur=(0.01, 0.04), forma=2.0):
    """Nuvem de estalos ressonantes: pedrinha, barro, gota."""
    y = np.zeros(int(d * FS) + FS)
    for _ in range(int(d * por_s)):
        p, l = rng.integers(0, int(d * FS)), int(rng.uniform(*dur) * FS)
        t = np.arange(l) / FS
        f = np.exp(rng.uniform(np.log(f0), np.log(f1)))
        g = rng.random() ** forma
        y[p:p + l] += g * np.sin(2 * np.pi * f * t * (1 + rng.uniform(-3, 6) * t) + rng.uniform(0, 6.28)) \
            * np.hanning(l) ** 0.5 * np.exp(-t / (l / FS / 3))
    return y[:int(d * FS)]


# Lama: massa grave que borbulha + estalos de sucção
b = banda(ruido(4.3), 60, 420) * (0.6 + 0.4 * banda(ruido(4.3), 0, 9) / 0.03)
gravar("lama", laco(np.tanh(b / b.std() * 0.5) + 1.3 * graos(4.3, 95, 130, 900, (0.02, 0.09))
                    + 0.35 * banda(ruido(4.3), 900, 3200)))
# Rolagem em terra e cascalho
gravar("terra", laco(banda(ruido(4.3), 50, 260) * 2.2 + 0.8 * graos(4.3, 260, 700, 4200, (0.003, 0.014), 3)
                     + 0.3 * banda(ruido(4.3), 500, 2500)))
# Asfalto: zumbido de pneu de garra
t = np.arange(int(4.3 * FS)) / FS
gravar("asfalto", laco(banda(ruido(4.3), 80, 700) * (1 + 0.5 * np.sin(2 * np.pi * 86 * t))
                       + 0.25 * banda(ruido(4.3), 700, 2400)))
# Pneu cantando/raspando
c = sum(banda(ruido(3.3), f * 0.985, f * 1.015) * a for f, a in ((640, 1), (980, 0.7), (1310, 0.4)))
gravar("derrapagem", laco(c / c.std() * 0.6 + 0.5 * banda(ruido(3.3), 250, 1500)))
# Água
gravar("agua", laco(banda(ruido(4.3), 250, 1800) * (0.7 + 6 * np.abs(banda(ruido(4.3), 0, 5)))
                    + 1.2 * graos(4.3, 170, 350, 2600, (0.012, 0.06))))


def batida(f, q, d, sujo=0.3):
    y = sum(a * np.pad(ressoa(f * m, q, d), (0, 0)) for m, a in ((1, 1), (1.7, 0.5), (2.9, 0.25)))
    m = int(0.012 * FS)
    y[:m] += sujo * ruido(0.012)[:m] * np.linspace(1, 0, m)
    return y


for i, f in enumerate((62, 74, 54)):  # molas batendo
    r = batida(f, 3.2, 0.5) + 0.3 * np.pad(batida(410 + 60 * i, 14, 0.3, 0), (0, int(0.2 * FS)))
    gravar(f"suspensao_{i}", r)
for i in range(3):  # rangido de feixe de mola e madeira: atrito prende-e-solta
    d = 0.5 + 0.15 * i
    n = int(d * FS)
    tt = np.linspace(0, 1, n)
    freq = 34 + 22 * i + 40 * np.sin(np.pi * tt) ** 2
    fase = np.cumsum(freq) / FS
    pulso = np.diff(np.floor(fase + 0.15 * banda(ruido(d), 0, 30)[:n]), prepend=0).clip(0, 1)
    y = fftconvolve(pulso, ressoa(520 + 170 * i, 9, 0.05) + 0.6 * ressoa(1250 + 90 * i, 10, 0.05))[:n]
    gravar(f"rangido_{i}", y * np.sin(np.pi * tt) ** 0.7, 0.6)
gravar("engate", np.pad(batida(170, 5, 0.25, 0.9), (0, 2000)) + 0.6 * np.pad(batida(620, 9, 0.12, 0.5), (1500, int(0.13 * FS) + 500))[:int(0.25 * FS) + 2000])
d = int(0.55 * FS)  # descarga do freio a ar
gravar("freio_ar", banda(ruido(0.55), 1800, 9000) * np.exp(-np.arange(d) / (0.13 * FS)) * np.minimum(1, np.arange(d) / 200), 0.6)
gravar("impacto", batida(90, 2.5, 0.6, 1.0) + 0.5 * np.pad(batida(340, 6, 0.4, 0.6), (0, int(0.2 * FS))))
# Buzina de corneta dupla
t = np.arange(int(1.5 * FS)) / FS
bz = sum(np.tanh(3 * np.sin(2 * np.pi * f * t + 0.02 * np.sin(2 * np.pi * 5 * t))) for f in (233.1, 293.7))
nb = int(round(FS / 233.1 * 200))
gravar("buzina", laco(banda(bz, 180, 3800), 0.2), 0.7)

# Ambiente: vento na mata, grilos e passarinhos distantes
D = 16.5
amb = banda(ruido(D), 120, 900) * (0.5 + 9 * np.abs(banda(ruido(D), 0, 0.5))) * 0.5
tt = np.arange(int(D * FS)) / FS
for f, m in ((4300, 17), (5100, 23), (3900, 13)):
    amb += 0.05 * np.sin(2 * np.pi * f * tt) * np.clip(np.sin(2 * np.pi * m * tt), 0, 1) ** 3 * (0.6 + 0.4 * np.sin(2 * np.pi * tt / D * 2 + m))
for _ in range(16):
    p, f, notas = rng.uniform(0.2, D - 2.2), rng.uniform(1900, 3600), rng.integers(2, 6)
    g = rng.uniform(0.04, 0.16)
    for k in range(notas):
        l = int(rng.uniform(0.06, 0.16) * FS)
        u = np.linspace(0, 1, l)
        fr = f * (1 + rng.uniform(-0.12, 0.12) + 0.16 * np.sin(np.pi * u) * rng.choice([-1, 1]))
        i = int((p + k * 0.17) * FS)
        if i + l < len(amb):
            amb[i:i + l] += g * np.sin(2 * np.pi * np.cumsum(fr) / FS) * np.hanning(l)
gravar("ambiente", laco(amb, 0.5), 0.5)
# ---------------------------------------------------------------- etapa 2: guincho e carga
# Guincho hidráulico: assobio da bomba, engrenagem e tambor. Laço em ciclos inteiros.
dg = 4.0
tt = np.arange(int(dg * FS)) / FS
bomba = sum(a * np.sin(2 * np.pi * f * tt + 0.6 * np.sin(2 * np.pi * 7 * tt)) for f, a in
            ((92, 0.9), (184, 0.6), (276, 0.35), (552, 0.30), (828, 0.16), (1656, 0.07)))
dente = np.clip(np.sin(2 * np.pi * 23 * tt), 0, 1) ** 6
g = np.tanh(0.8 * bomba * (0.85 + 0.15 * np.sin(2 * np.pi * 3 * tt)))
g += dente * banda(ruido(dg), 500, 3200) * 0.55 + 0.12 * banda(ruido(dg), 80, 500)
gravar("guincho", g, 0.7)
for i in range(3):  # cabo de aço estalando sob tensão
    d = 0.7
    n = int(d * FS)
    y = np.zeros(n)
    for k in range(9 + 4 * i):
        p0 = int(rng.beta(1.3, 2.2) * (n - 3000))
        f0 = rng.uniform(900, 2600)
        r = ressoa(f0, 22, 0.08) + 0.6 * ressoa(f0 * 1.48, 26, 0.08)
        y[p0:p0 + len(r)] += rng.random() ** 1.5 * r[:n - p0]
    y += 0.35 * np.pad(ressoa(150 + 25 * i, 7, 0.4), (0, n - int(0.4 * FS)))
    gravar(f"cabo_{i}", y, 0.6)
gravar("gancho", np.pad(batida(1450, 24, 0.35, 0.6), (0, 3000)) + 0.7 * np.pad(batida(2150, 28, 0.35, 0.4), (3000, 0)), 0.7)
# Cinta esticando na catraca e cinta arrebentando
y = np.zeros(int(0.9 * FS))
for k in range(8):
    c = batida(1900 + 60 * k, 9, 0.05, 0.9)
    y[int(k * 0.1 * FS):int(k * 0.1 * FS) + len(c)] += c * (0.5 + 0.06 * k)
gravar("catraca", y, 0.6)
y = banda(ruido(0.5), 300, 7000) * np.exp(-np.arange(int(0.5 * FS)) / (0.035 * FS))
y[:int(0.4 * FS)] += 0.9 * ressoa(210, 3, 0.4)
gravar("cinta_rompe", y, 0.85)
for i, f in enumerate((105, 128)):  # volume batendo na madeira e no chão
    y = batida(f, 2.6, 0.45, 0.8) + 0.4 * batida(f * 3.3, 6, 0.45, 0.3)
    gravar(f"carga_{i}", y, 0.85)

# ---------------------------------------------------------------- etapa 3: chuva, trovão e noite

D = 9.3
chuva = banda(ruido(D), 900, 9000) * (1 + 0.8 * banda(ruido(D), 0, 0.6) * 8) + 0.6 * banda(ruido(D), 200, 900)
chuva = chuva / chuva.std() + 1.5 * graos(D, 900, 1500, 7500, (0.002, 0.008), 3)
gravar("chuva", laco(chuva, 0.6), 0.6)
# Dentro da cabine: a chapa do teto tamborila e o resto chega abafado.
teto = graos(D, 420, 260, 900, (0.008, 0.03), 4) + 0.6 * graos(D, 160, 900, 2400, (0.003, 0.01), 3)
teto = teto / teto.std() + 0.55 * banda(chuva, 60, 500) / banda(chuva, 60, 500).std()
gravar("chuva_cabine", laco(teto, 0.6), 0.7)
for i, (dur, estalo) in enumerate(((7.0, 0.9), (8.5, 0.25), (6.0, 0.5))):
    n = int(dur * FS)
    tt = np.arange(n) / FS
    rolo = np.zeros(n)
    for _ in range(9):
        p, l = rng.uniform(0, dur * 0.55), rng.uniform(0.5, 1.8)
        rolo += np.exp(-((tt - p) / l) ** 2) * rng.uniform(0.3, 1.0) * np.exp(-tt / (dur * 0.35))
    y = banda(ruido(dur)[:n], 22, 130) * rolo * 3 + banda(ruido(dur)[:n], 100, 500) * rolo ** 2 * 0.6
    y += estalo * banda(ruido(dur)[:n], 500, 5000) * np.exp(-tt / 0.10) * np.abs(banda(ruido(dur)[:n], 0, 60)) * 12
    gravar(f"trovao_{i}", y * np.minimum(1, (dur - tt) / 1.0), 0.9)
# Noite: grilos em camadas, sapos do brejo e um bacurau ao longe.
D = 14.6
tt = np.arange(int(D * FS)) / FS
noite = 0.05 * banda(ruido(D), 120, 700)
for f, m, g in ((4700, 29, 0.10), (4320, 23, 0.08), (5350, 37, 0.05), (3650, 11, 0.05)):
    canto = np.clip(np.sin(2 * np.pi * tt / D * round(D * m / 9)) * 3, 0, 1) if g > 0.06 else 1.0
    noite += g * np.sin(2 * np.pi * f * tt) * np.clip(np.sin(2 * np.pi * m * tt), 0, 1) ** 2 * canto
for _ in range(34):
    p, f, l = rng.uniform(0.1, D - 0.8), rng.choice([310, 420, 540, 690]), int(rng.uniform(0.10, 0.24) * FS)
    u = np.arange(l) / FS
    i = int(p * FS)
    noite[i:i + l] += rng.uniform(0.03, 0.12) * np.sin(2 * np.pi * f * u + 3 * np.sin(2 * np.pi * 38 * u)) * np.hanning(l)
for p in (3.1, 9.8):
    for k, f in enumerate((1150, 1500, 980)):
        l = int(0.22 * FS)
        u = np.linspace(0, 1, l)
        i = int((p + k * 0.27) * FS)
        noite[i:i + l] += 0.10 * np.sin(2 * np.pi * np.cumsum(f * (1 + 0.12 * np.sin(np.pi * u))) / FS) * np.hanning(l)
gravar("noite", laco(noite, 0.5), 0.5)

# ---------------------------------------------------------------- etapa 4: papel, carimbo, caixa e turbina

n = int(0.42 * FS)  # folha virando
env = np.interp(np.arange(n) / FS, [0, 0.03, 0.14, 0.22, 0.30, 0.42], [0, 0.8, 0.25, 1.0, 0.3, 0])
gravar("papel", (banda(ruido(0.42), 1800, 11000) + graos(0.42, 700, 2500, 9000, (0.001, 0.004), 2)[:n] * 0.5) * env, 0.45)
y = np.zeros(int(0.5 * FS))  # carimbo na mesa de madeira
for ini, vol in ((0.0, 0.35), (0.13, 1.0)):
    c = batida(135, 2.2, 0.3, 0.9) + 0.35 * batida(520, 5, 0.3, 0.5)
    i = int(ini * FS)
    y[i:i + len(c)] += c * vol
gravar("carimbo", y, 0.8)
y = np.zeros(int(1.1 * FS))  # gaveta e sineta da caixa registradora
for ini, f, q, vol in ((0.0, 420, 4, 0.7), (0.05, 260, 3, 0.8), (0.16, 2093, 90, 0.8), (0.16, 4310, 80, 0.3), (0.34, 180, 3, 0.7)):
    c = batida(f, q, 0.7, 0.2)
    i = int(ini * FS)
    y[i:i + len(c)] += (c * vol)[:len(y) - i]
gravar("caixa", y, 0.6)
D = 2.0  # assobio da turbina: tom fino que treme, com o ar por trás
t = np.arange(int(D * FS)) / FS
fase = 2 * np.pi * np.cumsum(2600 * (1 + 0.004 * banda(ruido(D), 0, 9) * 20)) / FS
turbina = np.sin(fase) + 0.35 * np.sin(2.01 * fase) + 0.5 * banda(ruido(D), 1800, 5200) / 0.4
gravar("turbina", laco(turbina, 0.3), 0.4)
# ---------------------------------------------------------------- abertura: caminhão passando e viola
# Os tempos são os do roteiro em scripts/interface/abertura.gd (T_NOME, T_GODOT, T_FIM).


def abrir(nome):
    with wave.open(str(SAIDA / f"{nome}.wav")) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0


def corda(f, dur, brilho=0.5, dedo=0.17):
    """Corda dedilhada (Karplus-Strong): ruído que gira numa linha de atraso e vai ficando macio."""
    n, p = int(dur * FS), FS / f
    m = int(p)
    x = np.zeros(n)
    x[:m] = rng.uniform(-1, 1, m)
    k = max(1, int(dedo * m))  # beliscada longe do cavalete: corta parte dos harmônicos
    x[k:m + k] -= 0.8 * x[:m]
    frac = p - m
    # Laço: atraso fracionário + média de vizinhos = um filtro recursivo só.
    a = np.zeros(m + 3)
    a[0] = 1.0
    g = 0.5 ** (1.0 / (f * 1.5 * (220 / f) ** 0.4))
    b0, b1 = 0.5 + 0.5 * brilho, 0.5 - 0.5 * brilho
    for d, c in ((m, (1 - frac) * b0), (m + 1, frac * b0 + (1 - frac) * b1), (m + 2, frac * b1)):
        a[d] -= g * c
    y = lfilter([1.0], a, x)
    return y * np.minimum(1, np.arange(n) / 40.0) * np.interp(np.arange(n), [0, n * 0.8, n], [1, 1, 0])


def viola(notas, dur):
    """Viola caipira: cada ordem é um par, em uníssono nas agudas e em oitava nas graves."""
    y = np.zeros((int(dur * FS), 2))
    for ini, f, vol in notas:
        for fator, v, lado, atraso in ((1.0, 1.0, 0.42, 0.0), (2.004 if f < 200 else 1.0025, 0.55 if f < 200 else 0.8, 0.60, 0.011)):
            c = corda(f * fator, dur - ini - atraso) * vol * v
            j = int((ini + atraso) * FS)
            c = c[:len(y) - j]
            y[j:j + len(c)] += np.outer(c, (np.cos(lado * np.pi / 2), np.sin(lado * np.pi / 2)))
    return y


DUR = 13.0
n = int(DUR * FS)
t = np.arange(n) / FS
# Posição do meio do caminhão e distância até a câmera, que fica a uns 3 m da trilha.
xc = 1.45 + 3.2 * (t - 3.7) + 2.0
dist = np.hypot(xc - 0.8, 2.4)
perto = (2.4 / dist) ** 1.15
lado = np.clip(0.5 + (xc - 0.8) / 14.0, 0.12, 0.88)
some = np.interp(t, [0, 0.4, 6.4, 7.6], [0, 1, 1, 0])
# Efeito Doppler exagerado de leve: agudo chegando, grave indo.
passo = 1.03 - 0.07 / (1 + np.exp(-(xc - 0.8) / 1.6))
mot = abrir("motor_1000_forca")
mot = np.interp(np.cumsum(passo) % (len(mot) - 1), np.arange(len(mot)), mot)
abafado = banda(mot, 0, 420)
mot = abafado * 0.9 * perto ** 0.8 + (mot - abafado) * perto ** 1.6
barro = np.resize(abrir("lama"), n)
rodas = sum(np.exp(-((1.45 + 3.2 * (t - 3.7) + d - 0.8) / 0.9) ** 2) for d in (0.0, 4.0))
centro = mot * 0.75 + barro * (0.15 * perto + 0.75 * rodas)
mix = np.column_stack([centro * np.cos(lado * np.pi / 2), centro * np.sin(lado * np.pi / 2)]) * some[:, None]
noite = np.resize(abrir("noite"), n) * np.interp(t, [0, 0.8, 6.8, 7.6], [0, 0.20, 0.20, 0])
mix += noite[:, None]
# Cada letra sai do barro com um estalo chupado, da esquerda para a direita.
for k in range(12):
    c = batida(95 + 10 * (k % 3), 1.6, 0.16, 0.9) * 0.16
    j = int((3.7 - (11.5 - k) * 0.072) * FS)
    mix[j:j + len(c)] += np.outer(c, (1.1 - k * 0.05, 0.55 + k * 0.05))
# Viola em ré (cebolão): o acorde abre quando o nome fica pronto, sobe na água, muda no motor e resolve no menu.
D3, A3, D4, E4, Fs4, A4, B4, D5, G3 = 146.83, 220.0, 293.66, 329.63, 369.99, 440.0, 493.88, 587.33, 196.0
notas = [(3.72, D3, 0.9), (3.79, A3, 0.75), (3.86, D4, 0.75), (3.93, Fs4, 0.7), (4.00, A4, 0.7),
         (4.75, D4, 0.45), (5.05, Fs4, 0.5), (5.35, A4, 0.55), (5.65, D5, 0.6), (6.05, B4, 0.5), (6.35, A4, 0.45),
         (7.62, G3, 0.7), (7.69, D4, 0.6), (7.76, G3 * 2, 0.6), (7.83, B4, 0.6), (8.45, A4, 0.5), (8.75, Fs4, 0.5), (9.10, E4, 0.5),
         (9.85, D3, 0.9), (9.92, A3, 0.7), (9.99, D4, 0.7), (10.06, Fs4, 0.65), (10.13, A4, 0.6), (10.20, D5, 0.5)]
vio = viola(notas, DUR)
vio /= np.abs(vio).max()
# Batida grave embaixo dos três acordes, para dar peso.
for ini, vol in ((3.70, 0.55), (7.60, 0.35), (9.85, 0.5)):
    j = int(ini * FS)
    tt = np.arange(n - j) / FS
    vio[j:] += (np.sin(2 * np.pi * (42 * tt + 1.6 * (1 - np.exp(-tt * 14)))) * np.exp(-tt * 2.4) * vol * np.minimum(1, tt / 0.004))[:, None]
sala = np.random.default_rng(9).standard_normal((int(2.2 * FS), 2)) * np.exp(-np.arange(int(2.2 * FS)) / FS * 3.1)[:, None]
for canal in range(2):
    cauda = fftconvolve(vio[:, canal], banda(sala[:, canal], 180, 5200))[:n]
    vio[:, canal] += cauda / (np.abs(cauda).max() + 1e-9) * 0.32
mix = mix / np.abs(mix).max() * 0.62 + vio * 0.62
mix *= np.interp(t, [0, 11.2, DUR], [1, 1, 0])[:, None]
mix = np.tanh(mix / np.abs(mix).max() * 1.25)
mix = mix / np.abs(mix).max() * 0.82
with wave.open(str(SAIDA / "abertura.wav"), "wb") as w:
    w.setnchannels(2), w.setsampwidth(2), w.setframerate(FS)
    w.writeframes((mix * 32767).astype("<i2").tobytes())
print("ok", sum(f.stat().st_size for f in SAIDA.glob("*.wav")) // 1024, "KB em", len(list(SAIDA.glob("*.wav"))), "arquivos")
