# ATOLEIRO

Entregas offroad no interior do Brasil. Godot 4.8, Forward+, Jolt, GDScript.

**Estado:** etapa 2, pista de teste com sulcos permanentes, guincho e carga.

## Abrir
1. Baixe o **Godot 4.8 (estável, versão padrão, sem .NET)** em godotengine.org.
2. No gerenciador de projetos: *Importar* → escolha `project.godot` desta pasta.
3. Espere a primeira importação e aperte **F5** no editor.

## Controles da etapa 2
F1 no jogo mostra todos.

| Tecla | Controle | Ação |
|---|---|---|
| V | apertar analógico direito | mirar, prender e soltar o guincho |
| X / Z | apertar analógico esquerdo / D-pad baixo | recolher / soltar cabo |
| K | — | trocar a carga ou recolher a que caiu (parado) |
| L | — | apertar as cintas (parado) |
| F6 | — | alisar o chão |

## Documentos
- [`docs/GDD.md`](docs/GDD.md): o jogo
- [`AGENTS.md`](AGENTS.md): padrões de código e visual
- [`config/fisica.cfg`](config/fisica.cfg): todos os valores da física, comentados
- [`config/cargas.cfg`](config/cargas.cfg): peso, tamanho e lugar de cada carga
- [`docs/CREDITOS.md`](docs/CREDITOS.md): origem dos assets
