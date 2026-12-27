# Origem dos assets

Tudo que está no jogo é próprio (gerado pelos scripts de `ferramentas/`) ou tem licença livre.

| Asset | Origem | Licença |
|---|---|---|
| `assets/modelos/caminhao.glb`, `mutuca.glb`, `boiadeiro.glb`, `carrapato.glb`, `jatoba.glb`, `cascudo.glb`, `carcara.glb` | próprios, `ferramentas/gerar_caminhao.py` e um `gerar_<nome>.py` por veículo (peças comuns em `pecas_caminhao.py`) | do projeto |
| `assets/texturas/veiculos/*` | próprias, fotos tiradas no jogo com `testes/captura.tscn` | do projeto |
| `assets/modelos/objetos.glb` (cargas, ancoragem, gancho, baliza) | próprio, `ferramentas/gerar_objetos.py` | do projeto |
| `assets/modelos/motorista.glb`, `assets/texturas/motorista/*` | próprio, modelado e pintado por `ferramentas/gerar_motorista.py` (bordado do boné escrito com Liberation Sans, OFL 1.1) | do projeto |
| `assets/modelos/pedras.glb` | próprio, `ferramentas/gerar_pedras.py` | do projeto |
| `assets/modelos/mata.glb`, `assets/texturas/mata_*` | árvores escaneadas do [Poly Haven](https://polyhaven.com) remontadas para o jogo por `ferramentas/assar_arvore.py` e `gerar_mata.py`: Tree Small 02 (canela e angico), Jacaranda Tree, Island Tree 02 (figueira), Shrub 02. Palmeira, embaúba e bananeira são próprias | CC0 / do projeto |
| `assets/modelos/rasteiras.glb`, `assets/texturas/rasteiras_*` | plantas do [Poly Haven](https://polyhaven.com), `ferramentas/gerar_rasteiras.py`: Fern 02, Calathea Orbifolia 01, Anthurium Botany 01, Pachira Aquatica 01 | CC0 |
| `assets/modelos/construcoes.glb` e `.json` (casas, capela, posto, oficina, bomba, ponte, postes, placas) | próprio, `ferramentas/gerar_construcoes.py` | do projeto |
| `assets/texturas/filete.png`, `nuvem.png`, `ruido.png`, `assets/icone.png` | próprio, `ferramentas/gerar_pinturas.py` | do projeto |
| `assets/texturas/mapa_serra.webp`, `papel.png` | próprio, `ferramentas/gerar_mapa.py`, a partir do terreno do jogo | do projeto |
| `assets/texturas/pisos/*` | [Poly Haven](https://polyhaven.com), cor ajustada por `ferramentas/baixar_texturas.py`: Red Dirt Mud 01 (terra), Brown Mud 03 (lama), Rock Face 03 (pedra), Asphalt Pit Lane (asfalto), Forrest Ground 01 (grama), Japanese Camphor Bark (casca), Hessian 230 (juta), Clay Plaster (telha), Forest Leaves 03 (folhiço), Mossy Cobblestone (calçamento), Worn Corrugated Iron (zinco), Weathered Planks (tábua), Large Red Bricks (tijolo), Painted Plaster Wall (reboco), Palm Tree Bark (palmeira) e os troncos das árvores acima | CC0 |
| `assets/texturas/intro/nome.png` | próprio, `ferramentas/gerar_intro.py` | do projeto |
| `assets/texturas/intro/godot.png` | logo da Godot Engine, (c) 2017 Andrea Calabró, tirado da tela de abertura do [repositório oficial](https://github.com/godotengine/godot) e só recortado | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| `assets/sons/*.wav` | próprio, sintetizado por `ferramentas/gerar_sons.py` (sem gravação) | do projeto |
| `assets/sons/prologo.ogg` | música e efeitos próprios, `ferramentas/gerar_prologo.py`; a fala é a de baixo | do projeto |
| `docs/trailer.mp4` | quadros do jogo (`testes/trailer.gd`), música, letreiros e montagem próprios (`ferramentas/montar_trailer.py`); a fala é a de baixo | do projeto |
| `ferramentas/voz/*.wav` (locutor do prólogo) | voz sintética **cadu** em português do Brasil, do [Piper](https://github.com/OHF-Voice/piper1-gpl), modelo distribuído em [k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models), gerada por `ferramentas/gerar_voz.py`. Conjunto de vozes [OHF-Voice/voice-datasets](https://github.com/OHF-Voice/voice-datasets) | CC0 |
| `assets/terreno/pista/*` | próprio, `ferramentas/gerar_pista.py` | do projeto |
| `assets/terreno/serra/*` | próprio, `ferramentas/gerar_serra.py` e `gerar_serra_objetos.py`, com o Vale no meio | do projeto |
| `assets/terreno/vale/*` | próprio, `ferramentas/gerar_vale.py` | do projeto |
| `assets/fontes/alfa_slab_one.woff2` | Alfa Slab One, JM Solé, via `@fontsource/alfa-slab-one` 6.0.0 | SIL OFL 1.1 |
| `assets/fontes/barlow_condensed_*.woff2` | Barlow Condensed, Tribby Type Co., via `@fontsource/barlow-condensed` 6.0.0 | SIL OFL 1.1 |
| `site/fontes/barlow-*.woff2` | Barlow, Tribby Type Co., via `@fontsource/barlow` | SIL OFL 1.1 |
| `site/public/*` | vídeos e imagens do próprio jogo, `ferramentas/gerar_midia_site.py` e `testes/caminhao_de_cima.gd` | as mesmas de cima |

Feito por **Eduardo Braga** com a [Godot Engine](https://godotengine.org) (licença MIT,
[godotengine.org/license](https://godotengine.org/license)).

Os sete veículos, os lugares, o Posto Vereda e a Oficina do Nivaldo são fictícios e não reproduzem
modelo nem marca real.
