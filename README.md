# ATOLEIRO

Entregas offroad no interior do Brasil. Um jogo de **Eduardo Braga**. Godot 4.8, Forward+, Jolt, GDScript.

**Estado:** etapa 6. Mapa de 2 × 2 km com vale, cidade, represa, serra, chapada e brejão; 7 veículos que ficam
de verdade no mundo; 25 serviços (fretes, socorros e obras) em 8 quadros; exploração com névoa, mirantes, 22
esconderijos e veículos abandonados para recuperar.

- **Nova carreira / Continuar:** o jogo. Salva sozinho a cada 20 s, em cada evento e ao sair.
- **Passeio livre:** o mesmo mapa sem dinheiro, com hora, tempo e carga na mão.
- **Pista de teste:** para sentir e ajustar a física.

## Abrir
1. Baixe o **Godot 4.8 (estável, versão padrão, sem .NET)** em godotengine.org.
2. No gerenciador de projetos: *Importar* → escolha `project.godot` desta pasta.
3. Espere a primeira importação e aperte **F5** no editor. Qualquer tecla pula a abertura.
   **Nova carreira** começa pelo prólogo (Espaço pula); para ver de novo, **Rever o prólogo** no menu.

## Controles principais
F1 no jogo mostra todos.

| Tecla | Controle | Ação |
|---|---|---|
| H | D-pad direita | buzinar parado: quadro de serviços, oficina, bomba, entrega, achado, ou socorrer o veículo ao lado |
| Tab | Pausa > Mapa | mapa: rota, lugares, frota (passar para outro volante) e marcar um ponto |
| B | Pausa | cravar ou recolher a sapata: o veículo não sai do lugar enquanto puxa outro |
| Backspace | Back | pedir resgate (nos modos livres, desvira) |
| V | apertar analógico direito | mirar, prender e soltar o guincho (árvore, ancoragem ou outro veículo) |
| X / Z | apertar analógico esquerdo / D-pad baixo | recolher / soltar cabo |
| K | — | recolher a carga caída (parado); nos modos livres, trocar a carga |
| L | — | apertar as cintas (parado) |
| F3 | — | painel de debug: física ajustável, FPS e tempo da placa de vídeo |

Só no passeio livre e na pista: **T** troca de veículo (também no menu e na pausa), **1 a 9** vai direto a um lugar, **N** muda a hora, **M** muda o tempo e
**F6** alisa o chão.

**Desempenho:** a opção *Imagem* (menu inicial e pausa) alterna entre Alta, Média e Baixa.

## Documentos
- [`docs/GDD.md`](docs/GDD.md): o jogo
- [`AGENTS.md`](AGENTS.md): padrões de código e visual
- [`config/fisica.cfg`](config/fisica.cfg): todos os valores da física, comentados
- [`config/veiculos/`](config/veiculos): a ficha de cada veículo e o que ele muda na física
- [`config/cargas.cfg`](config/cargas.cfg): peso, tamanho e lugar de cada carga
- [`config/entregas.cfg`](config/entregas.cfg): entregas, rotas, fretes, bombas, oficina, preços e melhorias
- [`docs/CREDITOS.md`](docs/CREDITOS.md): origem dos assets
