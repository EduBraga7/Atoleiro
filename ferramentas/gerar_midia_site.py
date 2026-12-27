#!/usr/bin/env python3
"""Prepara vídeos e imagens do site (site/public) a partir dos quadros do trailer e das imagens do jogo.

Uso: python3 ferramentas/gerar_midia_site.py PASTA_DOS_QUADROS [CAMINHAO_DE_CIMA.png]
A pasta é a mesma de montar_trailer.py; a foto de cima vem de testes/caminhao_de_cima.gd e só é refeita se for dada.
Precisa de ffmpeg e Pillow.
"""
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
SAIDA = RAIZ / "site/public"
QUADROS = Path(sys.argv[1]).resolve()

PLANO = {"final": 72, "vau": 72, "trilha": 36, "guincho": 72, "brejao": 36, "toras": 36, "pedreira": 36}
# arquivo: (planos, largura, crf). A abertura é uma montagem, com uma versão leve para celular; o resto é um plano só.
MONTAGEM = ["final", "vau", "trilha", "guincho", "brejao"]
LACOS = {
    "abertura": (MONTAGEM, 1280, 28),
    "abertura-p": (MONTAGEM, 640, 28),
    "guincho": (["guincho"], 960, 28),
    "vau": (["vau"], 960, 28),
    "carga": (["toras", "pedreira"], 960, 28),
}


def quadro(plano: str, i: int) -> Path:
    return QUADROS / f"{plano}_{i:03d}.jpg"


def laco(nome: str) -> None:
    planos, largura, crf = LACOS[nome]
    arquivos = [quadro(p, i) for p in planos for i in range(PLANO[p])]
    with tempfile.NamedTemporaryFile("w", suffix=".txt") as lista:
        lista.writelines(f"file '{a}'\nduration {1 / 24:.6f}\n" for a in arquivos)
        lista.flush()
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lista.name, "-vf", f"scale={largura}:-2,fps=24",
             "-c:v", "libx264", "-preset", "slow", "-crf", str(crf), "-pix_fmt", "yuv420p", "-threads", "1", "-an", "-movflags", "+faststart",
             str(SAIDA / f"video/{nome}.mp4")], check=True)
    if nome.endswith("-p"):
        return
    # O cartaz é o primeiro quadro: quando o vídeo entra, nada pula.
    Image.open(arquivos[0]).resize((largura, largura * 9 // 16), Image.LANCZOS).save(SAIDA / f"video/{nome}.webp", quality=78)


def trailer() -> None:
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(RAIZ / "docs/trailer.mp4"), "-vf", "scale=1280:-2", "-c:v", "libx264", "-preset", "medium",
         "-crf", "25", "-pix_fmt", "yuv420p", "-threads", "2", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart",
         str(SAIDA / "video/trailer.mp4")], check=True)


def imagem(origem: str, destino: str, tamanho: tuple[int, int], qualidade: int = 80) -> None:
    im = Image.open(RAIZ / origem).convert("RGB")
    # Recorte central na proporção pedida.
    alvo = tamanho[0] / tamanho[1]
    l, a = im.size
    if l / a > alvo:
        corte = int(a * alvo)
        im = im.crop(((l - corte) // 2, 0, (l + corte) // 2, a))
    else:
        corte = int(l / alvo)
        im = im.crop((0, (a - corte) // 2, l, (a + corte) // 2))
    im.resize(tamanho, Image.LANCZOS).save(SAIDA / destino, quality=qualidade)


def imagens() -> None:
    for v in ("tropeiro", "mutuca", "boiadeiro", "cascudo", "carrapato", "jatoba", "carcara"):
        imagem(f"assets/texturas/veiculos/{v}.jpg", f"img/{v}.webp", (960, 540), 84)
    imagem("assets/texturas/mapa_serra.webp", "img/mapa.webp", (1400, 1400), 80)
    imagem("assets/texturas/pisos/lama_cor.png", "img/lama.webp", (1024, 1024), 80)
    imagem("assets/texturas/papel.png", "img/papel.webp", (512, 512), 70)
    imagem("docs/imagens/capa.jpg", "og.jpg", (1200, 630), 85)
    Image.open(quadro("brejao", 18)).save(SAIDA / "img/trailer.webp", quality=80)
    if len(sys.argv) > 2:
        Image.open(sys.argv[2]).resize((640, 320), Image.LANCZOS).save(SAIDA / "img/caminhao-de-cima.webp", quality=86)
    # Só duas tábuas do filete, a vermelha e a azul: o padrão repete.
    im = Image.open(RAIZ / "assets/texturas/filete.png").convert("RGB")
    im.crop((0, 0, im.width, im.height // 2)).resize((1024, 256), Image.LANCZOS).save(SAIDA / "img/filete.webp", quality=84)
    Image.open(RAIZ / "assets/icone.png").save(RAIZ / "site/app/icon.png")


for pasta in ("video", "img"):
    (SAIDA / pasta).mkdir(parents=True, exist_ok=True)
imagens()
with ThreadPoolExecutor(3) as fila:
    for f in [fila.submit(laco, n) for n in LACOS] + [fila.submit(trailer)]:
        f.result()
