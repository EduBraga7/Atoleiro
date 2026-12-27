# AGENTS.md — padrões do projeto ATOLEIRO

Leia antes de mexer. Design em `docs/GDD.md`; origem de assets em `docs/CREDITOS.md`.

## Projeto
- Godot **4.8 estável**, Forward+, Jolt, **GDScript** (sem C#, sem GDExtension).
- Nada de marca real em nome, logo, grade ou placa.
- Física a **120 Hz**. Lógica de força só em `_physics_process`.

## Pastas
| Pasta | Conteúdo |
|---|---|
| `config/` | valores ajustáveis (`fisica.cfg`, `cargas.cfg`, `entregas.cfg`) e a ficha de cada veículo (`veiculos/`) |
| `scripts/` | código por área: `nucleo`, `caminhao`, `mundo`, `interface`, `audio` |
| `cenas/` | cenas `.tscn` |
| `shaders/` | `.gdshader` e `.gdshaderinc` |
| `assets/` | modelos, texturas, sons, terreno (gerados ou com licença livre) |
| `ferramentas/` | geradores offline (Python/Blender) — a fonte dos assets próprios |
| `testes/` | testes de física sem janela |

## Código
- Identificadores, comentários e textos em **português**, sem acento em identificadores.
- `snake_case` para variáveis e funções, `PascalCase` para classes e nós, `CAIXA_ALTA` constantes.
- **Tipagem estática sempre** (`var x: float`, `-> void`).
- Unidades SI. Se não for óbvio, diga no nome ou no comentário (`_kmh`, `_rpm`).
- Comentário explica o **porquê**, não o óbvio.
- **Nenhum número de física solto no código**: vai em `config/fisica.cfg`, com unidade e efeito.
- Nada de alocar em laço de física quando der para reutilizar.
- Eixos: frente do caminhão é **-Z**, direita **+X**, cima **+Y**.
- Não use `VehicleBody3D`.

- Física lê sempre `Config.numero` (já com as melhorias); `Config.base` é o valor do arquivo.
- Medida ou ponto de um veículo vem da ficha (`Config.ficha`, `Config.ponto`), nunca do código. Trocar de veículo é
  `Config.vestir`; quem depende dele se refaz no sinal `vestiu`.
- Regra de dinheiro mora em `Carreira`; o que acontece no mapa, em `Jornada`; tela só mostra e chama.

## Visual
- Realista estilizado: proporção e material reais, cor levemente mais rica. Nada de low poly
  aparente, contorno, cor chapada ou caixa cinza.
- PBR sempre: albedo sem luz pintada, normal, rugosidade e oclusão.
- Paleta: terra vermelha `#8a4024`, lama `#4a2517`, mata `#3f5a2a`, azul do caminhão `#1f4e63`,
  creme `#e0d2ad`. A terra vermelha é a cor-assinatura; o azul contrasta com ela.
- Aresta viva não existe: chanfre em tudo que o jogador vê de perto.
- Molhado = mais escuro **e** menos rugoso, sempre os dois.
- Pós equilibrado: tonemap AgX, brilho sutil; nada de aberração cromática ou vinheta forte.

## Desempenho (RX 7600, 1080p, 60 FPS)
Quadro ≤ 16 ms, física ≤ 2 ms por passo, vegetação só em MultiMesh com distância máxima.

## Testar antes de entregar
```bash
godot --headless --path . --import
godot --headless --fixed-fps 120 --path . res://testes/teste_fisica.tscn
```
As estradas do Vale têm teste próprio, que dirige sozinho: `res://testes/teste_rotas.tscn`. Mexeu em
`gerar_vale.py` ou nos valores de lama, chuva ou piso: rode.
A carreira também se joga sozinha: `res://testes/teste_carreira.tscn` (entregas, dinheiro, melhorias,
resgate, salvamento). Mexeu em `entregas.cfg`, consumo ou `carreira.gd`: rode.
Os mesmos testes de física valem para cada veículo: `... -- --veiculo=mutuca` (ou `boiadeiro`). Mexeu em
`config/veiculos/` ou na física: rode os três.
Dá para rodar só alguns casos: `... -- lama_funda_4x4 paredao_4x4`.
Para fotos: `testes/captura.tscn` (mundo) e `testes/telas.tscn` (telas da carreira); uso no topo do script.
Sem erro nem aviso no console, **também com janela**: shader e som não rodam em modo headless. Mudou visual: tire screenshot e olhe.

## Commits
Um por etapa ou mudança coerente, em português: `Etapa 1: ...`.
