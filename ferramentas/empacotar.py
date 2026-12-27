#!/usr/bin/env python3
"""Monta o .zip do jogo para distribuir: executável único, LEIA-ME e licenças.

Uso: python3 ferramentas/empacotar.py [Windows|Linux]
Precisa da Godot 4.8 no PATH (ou em GODOT) com os modelos de exportação instalados e dos assets importados.
Sai em export/ATOLEIRO-<versão>-<sistema>.zip.
"""
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "godot")
SAIDAS = {"Windows": "ATOLEIRO.exe", "Linux": "ATOLEIRO.x86_64"}


def godot(*args: str) -> None:
    r = subprocess.run([GODOT, "--headless", "--path", str(RAIZ), *args], capture_output=True, encoding="utf-8", errors="replace")
    texto = r.stdout + r.stderr
    # A exportação que falha nem sempre devolve erro ao sistema.
    if r.returncode or re.search(r"^\s*(SCRIPT )?ERROR", texto, re.M):
        sys.exit(texto)


def main() -> None:
    sistema = sys.argv[1] if len(sys.argv) > 1 else "Windows"
    versao = re.search(r'config/version="([^"]+)"', (RAIZ / "project.godot").read_text(encoding="utf-8")).group(1)
    pasta = RAIZ / "export" / sistema.lower()
    shutil.rmtree(pasta, ignore_errors=True)
    pasta.mkdir(parents=True)
    godot("--export-release", sistema, str(pasta / SAIDAS[sistema]))
    godot("-s", "ferramentas/pacote/licencas.gd", "--", str(pasta / "LICENCAS.txt"))
    # O Bloco de Notas antigo só acerta acento e quebra de linha assim.
    leia = (RAIZ / "ferramentas/pacote/LEIA-ME.txt").read_text(encoding="utf-8")
    (pasta / "LEIA-ME.txt").write_text(leia, encoding="utf-8-sig", newline="\r\n")
    shutil.copy(RAIZ / "docs/CREDITOS.md", pasta / "CREDITOS.txt")
    for fonte in (RAIZ / "assets/fontes").glob("OFL_*.txt"):
        shutil.copy(fonte, pasta)

    destino = RAIZ / "export" / f"ATOLEIRO-{versao}-{sistema}.zip"
    with zipfile.ZipFile(destino, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for arquivo in sorted(pasta.iterdir()):
            z.write(arquivo, f"ATOLEIRO/{arquivo.name}")
    print(f"{destino.relative_to(RAIZ)}: {destino.stat().st_size / 1e6:.0f} MB")


main()
