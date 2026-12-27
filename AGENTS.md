# AGENTS.md — padrões do projeto ATOLEIRO

Leia antes de mexer. Design em `docs/GDD.md`; origem de assets em `docs/CREDITOS.md`.

## Projeto
- Godot **4.8 estável**, Forward+, Jolt, **GDScript** (sem C#, sem GDExtension).
- Nada de marca real em nome, logo, grade ou placa.
- Física a **120 Hz**. Lógica de força só em `_physics_process`.

## Pastas
| Pasta | Conteúdo |
|---|---|
| `config/` | valores ajustáveis (`fisica.cfg`, `cargas.cfg`, `entregas.cfg`, `prologo.cfg`) e a ficha de cada veículo (`veiculos/`) |
| `scripts/` | código por área: `nucleo`, `caminhao`, `mundo`, `interface`, `audio` |
| `cenas/` | cenas `.tscn` |
| `shaders/` | `.gdshader` e `.gdshaderinc` |
| `assets/` | modelos, texturas, sons, terreno (gerados ou com licença livre) |
| `ferramentas/` | geradores offline (Python/Blender) — a fonte dos assets próprios |
| `site/` | página de divulgação em Next.js; o Godot ignora a pasta (`.gdignore`) |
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

- Há vários veículos no mundo ao mesmo tempo. Física lê `ficha.numero` do **próprio** veículo (já com as melhorias
  dele); `Config.numero` é só o de quem o jogador dirige, para HUD, câmera e telas.
- Medida ou ponto de um veículo vem da ficha (`ficha.medida`, `ficha.ponto`), nunca do código.
- Regra de dinheiro mora em `Carreira`; o que acontece no mapa, em `Jornada`; os veículos no mundo, em `Comboio`;
  névoa, mirantes, esconderijos e carcaças, em `Exploracao`; tela só mostra e chama.
- Veículo parado sem motorista dorme (`Caminhao.dormir`): quem mexer nele chama `acordar()`.
- Avaria só vem de contato (`Caminhao._integrate_forces`), nunca de diferença de velocidade. Quem põe o veículo num lugar
  ou mexe no peso dele chama `relevar()`; quem compara velocidade entre passos zera a memória junto (`zerar_tranco()`).
- Gente na cabine só com `Caminhao.tem_motorista()` (jogador, ou `encenado` em roteiro e foto). Lugar no banco, tamanho e pedais
  vêm da ficha (`motorista*`); `Motorista` leva mãos e pés até lá sozinho. Mexeu em volante, banco ou ficha: rode o caso `motorista`.
- Lugar da carga na carroceria é calculado (`Carroceria.lugares`), não escrito: carga nova só pede peso e tamanho.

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
O jogo começa em `cenas/abertura.tscn`; mudou os tempos dela, mude também em `gerar_sons.py`.
O prólogo (`scripts/mundo/prologo.gd`) roda no mapa de verdade, com tempos e falas em `config/prologo.cfg`: mudou, rode
`gerar_prologo.py` (e `gerar_voz.py` se mudou fala). Os cortes caem no compasso da música.
Som do mundo (veículo, clima) toca no barramento `Mundo`; interface e locutor, no `Master`. O prólogo abaixa o `Mundo` por plano
e durante a fala (`[mundo]` em `prologo.cfg`): efeito novo na cena fica ao menos 12 dB abaixo da voz.
O mapa do jogo é `cenas/serra.tscn`, feito por `gerar_serra.py` (que põe o Vale de `gerar_vale.py` no meio); depois
dele rode `gerar_mapa.py` (mapa de papel) e importe. As estradas têm teste próprio, que dirige sozinho:
`res://testes/teste_rotas.tscn` (`... -- via:norte brejo:brejao`). Mexeu no mapa, na lama, chuva ou piso: rode.
A carreira também se joga sozinha: `res://testes/teste_carreira.tscn` (entregas, socorro, exploração, frota,
melhorias, resgate, salvamento). Mexeu em `entregas.cfg`, consumo ou `carreira.gd`: rode.
Os mesmos testes de física valem para cada veículo: `... -- --veiculo=mutuca`
(`boiadeiro`, `carrapato`, `jatoba`, `cascudo`, `carcara`). Mexeu em `config/veiculos/` ou na física: rode os sete.
Dá para rodar só alguns casos: `... -- lama_funda_4x4 paredao_4x4`. Mexeu em carga, colisão ou `[mecanica]`: `avaria_cintas
avaria_irregular avaria_batida`.
Para fotos: `testes/captura.tscn` (mundo; `ATOLEIRO_AVARIA=0.6` mostra o vapor do capô; `abertura:3.6:6` fotografa a abertura nesses segundos, `prologo:12:45` o prólogo) e `testes/telas.tscn` (telas da carreira); uso no topo do script.
O trailer (`docs/trailer.mp4`) sai do jogo: `testes/trailer.gd` filma os planos em quadros soltos (`TRAILER_PROVA=1` faz só um
de cada, para conferir) e `ferramentas/montar_trailer.py` junta com trilha, locutor e letreiros. Uso no topo de cada um.
O `.exe` sai de `ferramentas/empacotar.py` (precisa dos modelos de exportação da Godot). Arquivo lido por `FileAccess` só entra no
pacote se estiver no `include_filter` de `export_presets.cfg`; `res://` é só leitura no jogo exportado. O workflow `Versão Windows`
monta e abre o jogo num Windows; etiqueta `v*` publica em Releases.
O site (`site/`, uso no README de lá) tira vídeos e imagens do jogo com `gerar_midia_site.py`; os números de `site/dados/` repetem as
fichas e o GDD: mudou veículo, serviço ou tamanho do download, mude lá também.
Sem erro nem aviso no console, **também com janela**: shader e som não rodam em modo headless. Mudou visual: tire screenshot e olhe.

## Commits
Um por etapa ou mudança coerente, em português: `Etapa 1: ...`.
