#!/usr/bin/env python3
"""Fala do locutor do prólogo, a partir das legendas em config/prologo.cfg -> ferramentas/voz/<fala>.wav

Voz sintética "cadu" (Piper, português do Brasil, CC0). Só é preciso rodar se o texto mudar:
  pip install "sherpa-onnx<2"
  baixe e abra vits-piper-pt_BR-cadu-medium.tar.bz2 de github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models
  python3 ferramentas/gerar_voz.py pasta_do_modelo
Para usar uma pessoa de verdade, grave cada fala por cima do .wav de mesmo nome e rode só gerar_prologo.py.
"""
import sys
import wave
from pathlib import Path

import numpy as np
import sherpa_onnx

from sintese import roteiro

modelo = Path(sys.argv[1])
saida = Path(__file__).resolve().parent / "voz"
saida.mkdir(exist_ok=True)
vits = sherpa_onnx.OfflineTtsVitsModelConfig(model=str(next(modelo.glob("*.onnx"))), tokens=str(modelo / "tokens.txt"),
                                             data_dir=str(modelo / "espeak-ng-data"))
tts = sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(model=sherpa_onnx.OfflineTtsModelConfig(vits=vits)))
for nome, (_, legenda, falado) in roteiro()["falas"].items():
    a = tts.generate(falado or legenda, sid=0, speed=0.97)
    x = np.array(a.samples)
    x = x / np.abs(x).max() * 0.9
    with wave.open(str(saida / f"{nome}.wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(a.sample_rate)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{nome}: {len(x) / a.sample_rate:.1f} s")
