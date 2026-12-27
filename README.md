# ATOLEIRO

Entregas offroad no interior do Brasil. Godot 4.8, Forward+, Jolt, GDScript.

**Estado:** primeira versão completa (etapa 4). Três entregas no Vale do Barreiro, rotas à escolha,
diesel, dinheiro, oficina com três melhorias, resgate e salvamento.

- **Nova carreira / Continuar:** o jogo. Salva sozinho a cada 20 s, em cada evento e ao sair.
- **Passeio livre:** o mesmo mapa sem dinheiro, com hora, tempo e carga na mão.
- **Pista de teste:** para sentir e ajustar a física.

## Abrir
1. Baixe o **Godot 4.8 (estável, versão padrão, sem .NET)** em godotengine.org.
2. No gerenciador de projetos: *Importar* → escolha `project.godot` desta pasta.
3. Espere a primeira importação e aperte **F5** no editor.

## Controles principais
F1 no jogo mostra todos.

| Tecla | Controle | Ação |
|---|---|---|
| H | D-pad direita | buzinar: chama a cooperativa e quem recebe a carga |
| Tab | Pausa > Mapa | mapa com a rota marcada |
| Backspace | Back | pedir resgate (nos modos livres, desvira) |
| V | apertar analógico direito | mirar, prender e soltar o guincho |
| X / Z | apertar analógico esquerdo / D-pad baixo | recolher / soltar cabo |
| K | — | recolher a carga caída (parado); nos modos livres, trocar a carga |
| L | — | apertar as cintas (parado) |
| F3 | — | painel de debug: física ajustável, FPS e tempo da placa de vídeo |

Só no passeio livre e na pista: **1 a 9** vai direto a um lugar, **N** muda a hora, **M** muda o tempo e
**F6** alisa o chão.

**Desempenho:** a opção *Imagem* (menu inicial e pausa) alterna entre Alta, Média e Baixa.

## Documentos
- [`docs/GDD.md`](docs/GDD.md): o jogo
- [`AGENTS.md`](AGENTS.md): padrões de código e visual
- [`config/fisica.cfg`](config/fisica.cfg): todos os valores da física, comentados
- [`config/cargas.cfg`](config/cargas.cfg): peso, tamanho e lugar de cada carga
- [`config/entregas.cfg`](config/entregas.cfg): entregas, rotas, fretes, preços e melhorias
- [`docs/CREDITOS.md`](docs/CREDITOS.md): origem dos assets
