#!/usr/bin/env python3
"""Trailer: junta os quadros de testes/trailer.gd com letreiros, locutor, trilha e sons do jogo -> docs/trailer.mp4,
e uma amostra muda para o README -> docs/imagens/jogo.webp.

  python3 ferramentas/montar_trailer.py pasta_dos_quadros [saida.mp4]     (precisa do ffmpeg, Pillow, fonttools e brotli)

Os cortes caem no compasso da trilha: dois tempos a cada 1,5 s. Plano sem quadros sai preto, para dar para ouvir antes."""
import io
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont
from scipy.signal import fftconvolve

from sintese import FS, abrir, banda, batida, dedilha, fole, hz, ler_voz, pancada, rng, roteiro, ruido, somar

RAIZ = Path(__file__).resolve().parent.parent
QUADROS = Path(sys.argv[1])
SAIDA = Path(sys.argv[2]) if len(sys.argv) > 2 else RAIZ / "docs/trailer.mp4"
FPS, LARG, ALT, TARJA = 24, 1920, 1080, 96
CREME, TERRA = (224, 210, 173), (196, 96, 54)
COMPASSO = 1.5
RODAPE = Image.linear_gradient("L").resize((LARG, 300)).point(lambda v: int(v * 0.62))

# (plano, segundos). "" = tela preta.
CORTES = [("", 3.0), ("neblina", 3.0), ("cabine", 1.5), ("vau", 3.0), ("roda", 3.0),
          ("brejao", 1.5), ("trilha", 1.5), ("toras", 1.5), ("pedreira", 1.5), ("trator", 1.5), ("noite", 1.5),
          ("guincho", 3.0), ("chegada", 3.0), ("final", 3.0), ("", 6.0)]
INICIO, _t = {}, 0.0
for _nome, _dur in CORTES:
    INICIO[_nome or ("titulo" if _t else "abre")] = _t
    _t += _dur
DUR = _t
N = int(DUR * FS)
T = INICIO["titulo"]
# Fala do prólogo -> quando entra.
FALAS = {"torre": 0.7, "vau": INICIO["cabine"] + 0.1, "chegada": INICIO["final"] - 0.1}
FROTA = {"brejao": "carcara", "trilha": "carrapato", "toras": "boiadeiro", "pedreira": "cascudo", "trator": "jatoba", "noite": "mutuca"}
LETREIROS = {"roda": "A LAMA GUARDA O RASTRO", "guincho": "ATOLOU? TEM GUINCHO.", "chegada": "UMA SERRA INTEIRA PARA ENTREGAR"}

# ---------------------------------------------------------------- som


def curva(*pontos):
    return np.interp(np.arange(N) / FS, [p[0] for p in pontos], [p[1] for p in pontos])


def som_do_jogo():
    """Laços e batidas do próprio jogo, com o motor na rotação que cada plano pede."""
    pista = np.zeros((N, 2))
    dur = dict(CORTES)

    def laco(nome, plano, vol, tom=1.0, lado=0.5, sobe=0.0):
        """`tom` muda a altura; `sobe`, quanto ela ainda cresce até o fim do plano."""
        x = abrir(nome)
        n = int(dur[plano] * FS)
        passo = tom * (1.0 + sobe * np.linspace(0, 1, n))
        y = np.interp(np.cumsum(passo) % (len(x) - 1), np.arange(len(x)), x)
        borda = int(0.04 * FS)
        y[:borda] *= np.linspace(0, 1, borda)
        y[-borda:] *= np.linspace(1, 0, borda)
        somar(pista, y, INICIO[plano], vol, lado)

    for plano, motor, tom, sobe, vol in (
            ("neblina", "motor_1000_forca", 1.0, 0.12, 0.30), ("cabine", "motor_1450_leve", 0.95, 0.05, 0.22),
            ("vau", "motor_1450_forca", 0.95, 0.06, 0.26), ("roda", "motor_1950_forca", 1.0, 0.18, 0.42),
            ("brejao", "motor_1000_forca", 0.85, 0.1, 0.45), ("trilha", "motor_2500_leve", 1.15, 0.1, 0.38),
            ("toras", "motor_1450_forca", 0.85, 0.08, 0.42), ("pedreira", "motor_1950_forca", 0.85, 0.08, 0.42),
            ("trator", "motor_1000_forca", 1.25, 0.06, 0.42), ("noite", "motor_1950_leve", 1.1, 0.1, 0.36),
            ("guincho", "motor_1000_forca", 1.0, 0.25, 0.30), ("chegada", "motor_1450_forca", 1.0, 0.08, 0.32),
            ("final", "motor_650_leve", 1.2, 0.0, 0.20)):
        laco(motor, plano, vol, tom, 0.5, sobe)
    for nome, plano, vol in (("chuva_cabine", "cabine", 0.16), ("chuva", "vau", 0.14), ("agua", "vau", 0.34), ("chuva", "roda", 0.14),
                             ("lama", "roda", 0.42), ("chuva", "brejao", 0.18), ("lama", "brejao", 0.34), ("terra", "trilha", 0.34),
                             ("terra", "toras", 0.28), ("terra", "pedreira", 0.32), ("terra", "trator", 0.28), ("chuva", "noite", 0.20),
                             ("asfalto", "noite", 0.20), ("guincho", "guincho", 0.40), ("terra", "chegada", 0.26), ("ambiente", "neblina", 0.30),
                             ("ambiente", "final", 0.24)):
        laco(nome, plano, vol)
    for nome, quando, vol in (("suspensao_0", INICIO["trilha"] + 0.35, 0.5), ("suspensao_2", INICIO["pedreira"] + 0.6, 0.45),
                              ("rangido_1", INICIO["toras"] + 0.5, 0.4), ("cabo_1", INICIO["guincho"] + 0.7, 0.45),
                              ("rangido_0", INICIO["guincho"] + 1.8, 0.4), ("trovao_1", INICIO["brejao"] + 0.1, 0.5),
                              ("buzina", INICIO["chegada"] + 1.0, 0.30)):
        somar(pista, abrir(nome), quando, vol)
    # O último eco não passa por cima do título.
    return pista * curva((0, 1), (T - 0.05, 1), (T + 0.05, 0))[:, None]


def trilha():
    grave, pads, viola, bate = (np.zeros((N, 2)) for _ in range(4))
    seg = np.arange(N) / FS
    # Antes da batida: bordão em ré menor, a viola pingando e um baque por corte.
    bordao = sum(np.sin(2 * np.pi * hz(n) * seg * d) * a for n, d, a in (("D2", 1.0, 1.0), ("D2", 1.004, 0.8), ("A2", 1.0, 0.45), ("F3", 1.002, 0.16)))
    grave += (bordao * curva((0, 0), (3, 0.7), (INICIO["vau"], 1.0), (INICIO["roda"], 0)) * 0.15)[:, None]
    for plano, notas in (("neblina", ("D4", "A4", "F4", "D5")), ("cabine", ("Bb3", "F4", "D5")), ("vau", ("A3", "E4", "C#5", "E5"))):
        pancada(grave, INICIO[plano], 0.6)
        for k, n in enumerate(notas):
            dedilha(viola, n, INICIO[plano] + 0.05 + k * 0.1875, 0.42 - 0.04 * k, 3.4)
    # Vento que cresce e corta seco na entrada da batida.
    x = banda(ruido(1.5), 300, 3500)
    somar(pads, x / np.abs(x).max() * np.linspace(0, 1, len(x)) ** 3, INICIO["roda"] - 1.5, 0.28)
    acordes = {"Dm": ("D3", "A3", "D4", "F4", "A4"), "F": ("F3", "A3", "C4", "F4", "A4"), "C": ("C3", "G3", "C4", "E4", "G4"),
               "Bb": ("Bb2", "F3", "Bb3", "D4", "F4"), "A": ("A2", "E3", "A3", "C#4", "E4"), "D": ("D3", "A3", "D4", "F#4", "A4"),
               "G": ("G2", "G3", "B3", "D4", "G4")}
    semi = COMPASSO / 8
    # Baião: roda 2, frota 6, guincho 2, chegada 2 (o sol abre em ré maior), e o final fica só com a viola.
    harmonia = ["Dm", "Dm", "F", "C", "Dm", "Bb", "F", "C", "Bb", "A", "D", "G", "D", "A"]
    assert abs(INICIO["roda"] + len(harmonia) * COMPASSO - T) < 0.01, "a trilha tem de fechar no título"
    for i, nome in enumerate(harmonia):
        ini, ac, cheio = INICIO["roda"] + i * COMPASSO, acordes[nome], i < 12
        for k, q in enumerate((1, 3, 2, 4, 3, 2, 4, 3)):
            dedilha(viola, ac[q], ini + k * semi + rng.normal(0, 0.004), 0.42 if k in (0, 3, 6) else 0.28, 1.5)
        fole(pads, ac[1:4], ini, COMPASSO, 0.17 if cheio else 0.06, 0.1)
        if not cheio:
            continue
        tt = np.arange(int(0.7 * FS)) / FS
        for k, v in ((0, 1.0), (3, 0.7), (6, 0.55)):
            w = np.pi * hz(ac[0]) * tt
            somar(grave, (np.sin(w) + 0.35 * np.sin(2 * w)) * np.exp(-tt * 4.5) * np.minimum(1, tt / 0.006), ini + k * semi, 0.32 * v)
        for k, v in ((0, 0.85), (3, 0.7)):  # zabumba
            somar(bate, batida(62, 5, 0.4, 0.7), ini + k * semi, 0.46 * v)
        somar(bate, banda(ruido(0.09), 900, 5000) * np.linspace(1, 0, int(0.09 * FS)) ** 2, ini + 6 * semi, 0.32, 0.45)
        for k in range(8):  # triângulo
            aberto = k % 4 == 2
            somar(bate, batida(3900, 260 if aberto else 40, 0.5 if aberto else 0.08, 0.1), ini + k * semi, 0.060 if aberto else 0.032, 0.7)
    for plano, vol in [("roda", 1.1), ("guincho", 0.9), ("chegada", 0.9)] + [(p, 0.5) for p in FROTA]:
        pancada(grave, INICIO[plano], vol)
    for pos, n, dur in ((0, "A4", 2), (2, "D5", 2), (4, "F#5", 3), (7, "E5", 1), (8, "D5", 2), (10, "B4", 2), (12, "D5", 4)):
        fole(pads, (n,), INICIO["chegada"] + pos * semi, dur * semi - 0.05, 0.17, 0.05, 1.2)
        dedilha(viola, n, INICIO["chegada"] + pos * semi, 0.45, 2.4)
    # O nome.
    pancada(grave, T, 1.6, 36.7)
    for k, n in enumerate(("D3", "A3", "D4", "F#4", "A4", "D5")):
        dedilha(viola, n, T + k * 0.045, 0.8, 5.8)
    fole(pads, ("D3", "A3", "D4", "F#4"), T, 3.4, 0.22, 0.03)
    seco = viola * 0.9 + pads + bate + grave
    cauda = np.arange(int(2.4 * FS)) / FS
    sala = np.random.default_rng(9).standard_normal((len(cauda), 2)) * np.exp(-cauda * 2.8)[:, None]
    for canal in range(2):
        molhado = fftconvolve(viola[:, canal] + pads[:, canal] * 0.7 + bate[:, canal] * 0.4, banda(sala[:, canal], 200, 5200))[:N]
        seco[:, canal] += molhado / (np.abs(molhado).max() + 1e-9) * 0.28
    return seco


def som():
    radio, perto, fala = np.zeros(N), np.zeros(N), np.zeros(N)
    for nome, ini in FALAS.items():
        x, j = ler_voz(nome), int(ini * FS)
        (perto if nome == "chegada" else radio)[j:j + len(x)] += x
        fala[j:j + len(x)] = 1.0
    janela = np.hanning(int(0.35 * FS))
    fala = fftconvolve(fala, janela / janela.sum(), "same")
    # Rádio AM sintonizando; a última frase já é o jogo falando.
    chiado = banda(ruido(DUR), 500, 5200)[:N]
    chiado *= curva((0, 0), (0.1, 0.5), (0.7, 0.10), (INICIO["roda"] - 0.3, 0.08), (INICIO["roda"], 0)) / np.abs(chiado).max()
    voz = np.tanh(banda(radio, 320, 3300, 3) * 7.0) * 0.5 + chiado + np.tanh(banda(perto, 75, 9000) * 2.2) * 0.85
    mix = trilha() * 0.60 * (1 - 0.62 * fala)[:, None] + som_do_jogo() * 0.55 * (1 - 0.70 * fala)[:, None] + voz[:, None] * 0.78
    mix *= curva((0, 1), (DUR - 1.5, 1), (DUR, 0))[:, None]
    mix = np.tanh(mix * 1.15)
    return mix / np.abs(mix).max() * 0.79  # sobra para o AAC, e fica perto de -14 LUFS


# ---------------------------------------------------------------- imagem


def fonte(nome, tam):
    """As fontes do jogo são .woff2; o Pillow lê .ttf."""
    f = TTFont(RAIZ / "assets/fontes" / f"{nome}.woff2")
    f.flavor = None
    b = io.BytesIO()
    f.save(b)
    b.seek(0)
    return ImageFont.truetype(b, tam)


def ficha(veiculo, campo):
    return re.search(rf'^{campo}="(.*)"', (RAIZ / f"config/veiculos/{veiculo}.cfg").read_text(encoding="utf-8"), re.M).group(1)


def escrever(camada, xy, texto, f, cor, ancora="ls", forca=1.0, espaco=0):
    """Texto com sombra macia, letra a letra quando tem espaço extra."""
    d = ImageDraw.Draw(camada)
    larg = sum(f.getlength(c) + espaco for c in texto) - espaco
    x = xy[0] - (larg / 2 if ancora[0] == "m" else 0)
    for c in texto if espaco else [texto]:
        d.text((x + 2, xy[1] + 3), c, font=f, fill=(0, 0, 0, int(190 * forca)), anchor="l" + ancora[1])
        d.text((x, xy[1]), c, font=f, fill=(*cor, int(255 * forca)), anchor="l" + ancora[1])
        x += f.getlength(c) + espaco


def entrada(t, dur, sobe=0.18, desce=0.15):
    return float(np.clip(min(t / sobe, (dur - t) / desce), 0, 1))


def letreiros(plano, t, dur, agora, letra):
    camada = Image.new("RGBA", (LARG, ALT))
    d = ImageDraw.Draw(camada)
    base = ALT - TARJA - 64
    if plano in FROTA:
        v = entrada(t, dur, 0.15, 0.08)
        x = 96 - int(40 * (1 - v) ** 2)
        d.rectangle((x, base - 118, x + 8, base + 2), fill=(*TERRA, int(255 * v)))
        escrever(camada, (x + 30, base - 48), ficha(FROTA[plano], "nome"), letra["nome"], CREME, forca=v)
        escrever(camada, (x + 32, base), ficha(FROTA[plano], "classe").upper(), letra["classe"], CREME, forca=v * 0.9, espaco=3)
    elif plano in LETREIROS:
        v = entrada(t - 0.25, dur - 0.25)
        escrever(camada, (LARG / 2, base - 10), LETREIROS[plano], letra["frase"], CREME, "ms", v, espaco=int(4 + 5 * t / dur))
    elif agora >= T:
        t = agora - T
        v = entrada(t, DUR - T, 0.05, 1.0)
        escrever(camada, (LARG / 2, ALT / 2 + 40), "ATOLEIRO", letra["titulo"], CREME, "ms", v, espaco=int(6 + 3 * t))
        r = np.clip((t - 0.5) / 0.6, 0, 1)
        r = 1 - (1 - r) ** 3
        d.rectangle((LARG / 2 - 330 * r, ALT / 2 + 82, LARG / 2 + 330 * r, ALT / 2 + 87), fill=(*TERRA, int(255 * v)))
        escrever(camada, (LARG / 2, ALT / 2 + 160), "UM JOGO DE EDUARDO BRAGA", letra["classe"], CREME, "ms", v * np.clip((t - 1.0) / 0.5, 0, 1), espaco=7)
    for nome, ini in FALAS.items():
        texto = roteiro()["falas"][nome][1]
        fim = ini + len(ler_voz(nome)) / FS + 0.25
        if ini <= agora < fim:
            # Frase comprida quebra perto do meio, de preferência na pontuação.
            linhas = [texto]
            if len(texto) > 48:
                meio = min(re.finditer(r"[.,]? ", texto), key=lambda m: abs(m.end() - len(texto) / 2) - 12 * (len(m[0]) - 1)).end()
                linhas = [texto[:meio].strip(), texto[meio:].strip()]
            for k, linha in enumerate(linhas):
                escrever(camada, (LARG / 2, base + 4 - 50 * (len(linhas) - 1 - k)), linha, letra["fala"], (240, 236, 224), "ms", entrada(agora - ini, fim - ini))
    return camada


def imagem(k, letra):
    agora = k / FPS
    ini = 0.0
    for nome, dur in CORTES:
        if agora < ini + dur - 1e-6:
            break
        ini += dur
    q = QUADROS / f"{nome}_{round((agora - ini) * FPS):03d}.jpg"
    tela = Image.new("RGB", (LARG, ALT))
    if nome and q.exists():
        foto = Image.open(q).convert("RGB")
        if foto.size != tela.size:
            foto = foto.resize(tela.size, Image.LANCZOS)
        # Revelação: contraste leve em S, preto um pouco quente. A cor do jogo continua a mesma.
        x = np.arange(256) / 255.0
        s = x * 0.55 + (3 * x ** 2 - 2 * x ** 3) * 0.45
        foto = foto.point([int(np.clip(v * g, 0, 1) * 255) for g in (1.03, 1.0, 0.975) for v in s])
        clarao = float(np.clip((agora - ini) / 0.5, 0, 1)) if nome == "neblina" else 1.0
        saida = float(np.clip((ini + dur - agora) / 0.35, 0, 1)) if nome == "final" else 1.0
        tela = Image.blend(tela, foto, clarao * saida)
        # Rodapé mais escuro: letra clara se lê até sobre o reflexo da água.
        tela.paste((0, 0, 0), (0, ALT - TARJA - RODAPE.height), RODAPE)
        d = ImageDraw.Draw(tela)
        d.rectangle((0, 0, LARG, TARJA), fill=0)
        d.rectangle((0, ALT - TARJA, LARG, ALT), fill=0)
    tela.paste(camada := letreiros(nome, agora - ini, dur, agora, letra), (0, 0), camada)
    return tela


def amostra(destino):
    """Trechos mudos do trailer, sem as tarjas, para abrir o README."""
    trechos = [(INICIO["vau"] + 1.5, 1.5), (INICIO["roda"] + 0.5, 1.5), (INICIO["brejao"], 9.0), (INICIO["guincho"] + 0.5, 1.5)]
    quais = "+".join(f"between(t,{a:.3f},{a + d - 0.02:.3f})" for a, d in trechos)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(SAIDA), "-an", "-vf",
                    f"select='{quais}',setpts=N/{FPS}/TB,fps=12,crop=iw:ih-{TARJA * 2},scale=800:-2:flags=lanczos",
                    "-c:v", "libwebp_anim", "-quality", "62", "-compression_level", "5", "-loop", "0", str(destino)], check=True)


def main():
    onda = som()
    wav = QUADROS / "_trailer.f32"
    wav.write_bytes(onda.astype("<f4").tobytes())
    letra = {"titulo": fonte("alfa_slab_one", 190), "nome": fonte("alfa_slab_one", 62), "frase": fonte("barlow_condensed_700", 66),
             "classe": fonte("barlow_condensed_700", 38), "fala": fonte("barlow_condensed_500", 42)}
    ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{LARG}x{ALT}", "-r", str(FPS), "-i", "-",
                           "-f", "f32le", "-ar", str(FS), "-ac", "2", "-i", str(wav), "-c:v", "libx264", "-preset", "slow", "-crf", "24",
                           "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", "-map_metadata", "-1", str(SAIDA)],
                          stdin=subprocess.PIPE)
    for k in range(round(DUR * FPS)):
        ff.stdin.write(imagem(k, letra).tobytes())
    ff.stdin.close()
    if ff.wait():
        sys.exit("ffmpeg falhou")
    wav.unlink()
    amostra(SAIDA.parent / "imagens/jogo.webp")
    print(f"{SAIDA}: {DUR:.0f} s, {SAIDA.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
