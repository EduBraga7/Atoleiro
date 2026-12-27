# ATOLEIRO

Entregas offroad no interior do Brasil. Godot 4.8, Forward+, Jolt, GDScript.

**Estado:** etapa 3, o Vale do Barreiro: mapa com rio, vilarejo, mata, rotas alternativas, chuva e noite.
A pista de teste continua no menu.

## Abrir
1. Baixe o **Godot 4.8 (estável, versão padrão, sem .NET)** em godotengine.org.
2. No gerenciador de projetos: *Importar* → escolha `project.godot` desta pasta.
3. Espere a primeira importação e aperte **F5** no editor.

## Controles principais
F1 no jogo mostra todos.

| Tecla | Controle | Ação |
|---|---|---|
| 1 a 9 | — | ir direto a um lugar do mapa (só para testar) |
| N | — | mudar a hora: manhã, meio-dia, tarde, noite |
| M | — | mudar o tempo: firme, garoa, temporal |
| V | apertar analógico direito | mirar, prender e soltar o guincho |
| X / Z | apertar analógico esquerdo / D-pad baixo | recolher / soltar cabo |
| K | — | trocar a carga ou recolher a que caiu (parado) |
| L | — | apertar as cintas (parado) |
| F6 | — | alisar o chão |
| F3 | — | painel de debug: física ajustável, FPS e tempo da placa de vídeo |

**Desempenho:** a opção *Imagem* (menu inicial e pausa) alterna entre Alta, Média e Baixa.

## Documentos
- [`docs/GDD.md`](docs/GDD.md): o jogo
- [`AGENTS.md`](AGENTS.md): padrões de código e visual
- [`config/fisica.cfg`](config/fisica.cfg): todos os valores da física, comentados
- [`config/cargas.cfg`](config/cargas.cfg): peso, tamanho e lugar de cada carga
- [`docs/CREDITOS.md`](docs/CREDITOS.md): origem dos assets
