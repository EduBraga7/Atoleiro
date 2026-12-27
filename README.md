<div align="center">

<img src="docs/imagens/capa.jpg" alt="ATOLEIRO: caminhão azul na estrada de terra vermelha" width="100%">

# ATOLEIRO

**A entrega é fácil. O difícil é a estrada.**

Simulador 3D de entregas offroad no interior do Brasil, feito em Godot 4.8 com física de veículo própria.

[![Testes](https://github.com/EduBraga7/Atoleiro/actions/workflows/testes.yml/badge.svg)](https://github.com/EduBraga7/Atoleiro/actions/workflows/testes.yml)
![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-tipado-355570)
![Física](https://img.shields.io/badge/f%C3%ADsica-Jolt%20120%20Hz-8a4024)

[English](README.en.md) · [Arquitetura](docs/ARQUITETURA.md) · [Design do jogo](docs/GDD.md) · [Como rodar](#como-rodar)

</div>

---

Você é caminhoneiro autônomo na Serra do Jacu. Choveu a semana inteira, a ponte caiu e São Bento está sem remédio.
O adversário não é cronômetro nem outro piloto: é **o peso do caminhão contra o barro**.

<div align="center">
<a href="docs/trailer.mp4"><img src="docs/imagens/jogo.webp" alt="Trechos do trailer: vau, lama, guincho e chuva na cidade" width="100%"></a>

**[▶ Assistir ao trailer com som](docs/trailer.mp4)** (38 s)

<sub>Tudo filmado dentro do jogo por <a href="testes/trailer.gd"><code>trailer.gd</code></a>: os caminhões andam pela mesma física que o jogador dirige.</sub>
</div>

## O que tem de interessante aqui

| | |
|---|---|
| **Física de veículo própria** | Nada de `VehicleBody3D`. Cada roda tem 14 raios de suspensão, um pneu que se deforma antes de escorregar, e a transmissão resolve embreagem, reduzida, 4x4 e bloqueios por troca de impulso. [`roda.gd`](scripts/caminhao/roda.gd) · [`transmissao.gd`](scripts/caminhao/transmissao.gd) |
| **O chão tem memória** | Cada passagem cava um sulco que fica, aparece na tela, muda a próxima passagem e é salvo com a carreira. Só ocupa memória onde alguém pisou. [`sulcos.gd`](scripts/mundo/sulcos.gd) |
| **Carga é corpo físico** | Amarrada, sobe o centro de gravidade; se a cinta cede, cada volume se solta, bate nas tábuas e cai. [`carroceria.gd`](scripts/caminhao/carroceria.gd) |
| **Avaria por contato real** | O dano sai do impulso da colisão e do lugar atingido, não de um palpite sobre a velocidade. [`caminhao.gd`](scripts/caminhao/caminhao.gd) |
| **Mapa de 2 × 2 km** | Terreno em anéis de detalhe (clipmap) deslocado no shader, mata densa em `MultiMesh`, chuva que encharca o chão. [`malha_terreno.gd`](scripts/mundo/malha_terreno.gd) · [`terreno.gdshader`](shaders/terreno.gdshader) |
| **Assets gerados por código** | Caminhões, cidade, terreno, motorista, sons e trilha saem de scripts em Python e Blender. [`ferramentas/`](ferramentas) |
| **Testes que dirigem** | Um piloto automático percorre as estradas, atola, usa o guincho e joga a carreira, sem janela. [`testes/`](testes) |

A explicação de cada decisão, com os problemas que apareceram no caminho, está em **[docs/ARQUITETURA.md](docs/ARQUITETURA.md)**.

## O jogo

<table>
<tr>
<td width="50%"><img src="docs/imagens/lama.jpg" alt="Caminhão atolado no brejo sob temporal"><br><sub>Temporal no brejo: a chuva deixa o atoleiro mais fundo</sub></td>
<td width="50%"><img src="docs/imagens/cabine.jpg" alt="Câmera de cabine com as mãos no volante"><br><sub>Cabine: mostradores vivos e mãos que trocam de pega no volante</sub></td>
</tr>
<tr>
<td><img src="docs/imagens/cidade.jpg" alt="Rua calçada de São Bento da Serra ao anoitecer"><br><sub>São Bento da Serra</sub></td>
<td><img src="docs/imagens/oficina.jpg" alt="Oficina, com a ficha do caminhão à venda"><br><sub>Oficina: comprar, consertar e melhorar cada veículo</sub></td>
</tr>
</table>

- **7 veículos** com ficha própria, do jipe de 1,1 t ao 8x8 de 14 t. Todos existem no mundo ao mesmo tempo: largue um atolado e volte com outro para puxá-lo.
- **25 serviços** (fretes, socorros e obras que mudam o mapa), cada um com rotas alternativas.
- **Exploração**: mapa coberto de névoa, 7 mirantes, 22 esconderijos e veículos abandonados para recuperar.
- **Economia**: diesel, conserto, melhorias, resgate fiado e salvamento automático.

<img src="docs/imagens/frota.jpg" alt="Os sete veículos: Tropeiro, Mutuca, Boiadeiro, Cascudo, Carrapato, Jatobá e Carcará" width="100%">

## Como rodar

Precisa do [Godot 4.8 estável](https://godotengine.org/download), versão padrão (sem .NET).

```bash
git clone --depth 1 https://github.com/EduBraga7/Atoleiro.git
cd Atoleiro
godot --headless --path . --import
godot --path .
```

A primeira importação leva um ou dois minutos. Pelo editor: *Importar*, escolha `project.godot` e aperte **F5**.
O `--depth 1` evita baixar o histórico de assets.

Para gerar o `.zip` do Windows, com os modelos de exportação da Godot instalados: `python3 ferramentas/empacotar.py`.

O projeto mira 60 FPS em 1080p numa RX 7600. A opção *Imagem*, no menu e na pausa, alterna entre Alta, Média e Baixa.

<details>
<summary><b>Controles</b> (F1 no jogo mostra todos)</summary>

| Tecla | Controle | Ação |
|---|---|---|
| H | D-pad direita | buzinar parado: quadro de serviços, oficina, bomba, entrega, achado, ou socorrer o veículo ao lado |
| Tab | Pausa > Mapa | mapa: rota, lugares, frota (passar para outro volante) e marcar um ponto |
| V | apertar analógico direito | mirar, prender e soltar o guincho (árvore, ancoragem ou outro veículo) |
| X / Z | apertar analógico esquerdo / D-pad baixo | recolher / soltar cabo |
| B | Pausa | cravar ou recolher a sapata: o veículo não sai do lugar enquanto puxa outro |
| K | — | recolher a carga caída (parado); nos modos livres, trocar a carga |
| L | — | apertar as cintas (parado) |
| Backspace | Back | pedir resgate (nos modos livres, desvira) |
| F3 | — | painel de debug: física ajustável, FPS e tempo da placa de vídeo |

Só no passeio livre e na pista: **T** troca de veículo, **1 a 9** vai direto a um lugar, **N** muda a hora, **M** muda o
tempo e **F6** alisa o chão.
</details>

<details>
<summary><b>Modos</b></summary>

- **Nova carreira / Continuar:** o jogo. Começa pelo prólogo (Espaço pula) e salva sozinho.
- **Passeio livre:** o mesmo mapa sem dinheiro, com hora, tempo e carga na mão.
- **Pista de teste:** para sentir e ajustar a física.
</details>

## Testes

Rodam sem janela e sem placa de vídeo, e também a cada push no GitHub Actions.

```bash
# física: 31 casos por veículo (atolar, tombar, frear, puxar no guincho, bater...)
godot --headless --fixed-fps 120 --path . res://testes/teste_fisica.tscn -- --veiculo=mutuca

# estradas: o piloto automático percorre o mapa
godot --headless --fixed-fps 120 --path . res://testes/teste_rotas.tscn -- via:norte brejo:brejao

# carreira: aceita serviço, entrega, socorre, compra, salva e recarrega
godot --headless --fixed-fps 120 --path . res://testes/teste_carreira.tscn
```

## Organização

| Pasta | Conteúdo |
|---|---|
| [`scripts/`](scripts) | jogo em GDScript tipado: `nucleo`, `caminhao`, `mundo`, `interface`, `audio` |
| [`config/`](config) | todo valor ajustável, comentado: física, cargas, entregas e a ficha de cada veículo |
| [`shaders/`](shaders) | terreno, lama, água, vegetação, chuva |
| [`ferramentas/`](ferramentas) | geradores de modelos, terreno, sons e trilha (Python e Blender) |
| [`testes/`](testes) | física, estradas, carreira, captura de fotos e a filmagem do trailer |
| [`site/`](site) | página de divulgação em Next.js, com a lama que guarda rastro em WebGL |
| [`docs/`](docs) | [design](docs/GDD.md), [arquitetura](docs/ARQUITETURA.md) e [origem dos assets](docs/CREDITOS.md) |

## Créditos e autoria

Um jogo de **Eduardo Braga**: conceito, direção e decisões de design. O código, os modelos e os testes foram produzidos
com o Claude Code, assistente de programação com IA, sob essa direção; o histórico de commits registra isso.

O projeto não tem marcas reais. Texturas e plantas escaneadas são CC0 do [Poly Haven](https://polyhaven.com); a origem e
a licença de cada asset estão em [docs/CREDITOS.md](docs/CREDITOS.md).
