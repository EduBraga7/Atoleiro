# Arquitetura

Como o ATOLEIRO funciona por dentro e por que foi feito assim. O design do jogo está no [GDD](GDD.md); as regras de
código, no [AGENTS.md](../AGENTS.md).

## Visão geral

```mermaid
flowchart LR
    subgraph Dados
        F[config/fisica.cfg] --> FI[Ficha]
        V[config/veiculos/*.cfg] --> FI
        E[config/entregas.cfg]
    end
    subgraph Veículo
        FI --> C[Caminhao<br>RigidBody3D]
        C --> R[Roda ×4 a 8]
        C --> T[Transmissao]
        C --> G[Guincho]
        C --> CA[Carroceria]
    end
    subgraph Mundo
        TE[Terreno] --> S[Sulcos]
        CL[Clima] --> TE
        CO[Comboio] --> C
    end
    subgraph Carreira
        E --> K[Carreira<br>regras e salvamento]
        J[Jornada<br>o que acontece no mapa] --> K
        J --> CO
        TL[Telas] --> J
    end
    R <--> S
    R --> TE
```

Três fronteiras seguram o projeto:

- **Dado fora do código.** Nenhum número de física ou medida de veículo fica no código. `fisica.cfg` traz o valor comum,
  a ficha do veículo troca o que for diferente e as melhorias entram por cima. Um veículo novo é um arquivo `.cfg` e um modelo.
- **Regra separada do mundo.** `Carreira` sabe de dinheiro e progresso e não conhece a cena; `Jornada` liga as regras ao
  mapa; as telas só mostram e chamam. É o que permite jogar a carreira inteira num teste sem janela.
- **Vários veículos de verdade.** Cada um é um `Caminhao` completo com a própria ficha. Parado e sem motorista, congela e
  sai da conta da física até alguém puxar ou assumir o volante.

## Física do veículo

A simulação roda a **120 Hz** em `_integrate_forces`, sobre um `RigidBody3D` do Jolt. O `VehicleBody3D` da Godot ficou de
fora porque não tem lama, sulco, reduzida nem bloqueio.

**Suspensão** ([`roda.gd`](../scripts/caminhao/roda.gd)). Cada roda lança 14 raios (7 ângulos em 2 fileiras). Cada raio diz
até onde a circunferência do pneu poderia descer, e vale o mais restritivo. Assim o pneu abraça pedra e degrau; um raio só no
centro cairia no vão entre duas pedras. Raios quase empatados dividem o contato, para o ponto de apoio não pular.

**Pneu.** A banda é uma mola: acumula deformação enquanto agarra e escorrega ao passar do limite. A mesma conta segura o
caminhão parado na ladeira e dá a resposta em curva, sem o caso especial de velocidade zero que os modelos de escorregamento
puro exigem.

**Transmissão** ([`transmissao.gd`](../scripts/caminhao/transmissao.gd)). Embreagem e diferenciais bloqueados são resolvidos por
troca de impulso, em 4 subpassos. Tratados como mola dura, eles explodiriam na primeira reduzida, em que a relação é enorme.

**Lama.** A carga sobre a área de contato dá a pressão, e a pressão dá o quanto a roda afunda. Patinar cava mais; sair do
buraco custa distância rodada. O arrasto cresce com o quadrado da profundidade.

## Chão com memória

[`sulcos.gd`](../scripts/mundo/sulcos.gd) guarda onde cada roda passou, em dois mapas:

| Mapa | Célula | Para quê |
|---|---|---|
| Física | 12,5 cm | o que a roda sente na próxima passagem |
| Visual | 6,25 cm | o desenho das garras e do barro empurrado, lido pelo shader do terreno |

- A física é gravada só **atrás** da roda. Gravada embaixo, a roda se acharia dentro do sulco que ela mesma está abrindo.
- Num mapa de 2 × 2 km, o chão inteiro ocuparia perto de 1 GB. A memória é cortada em pedaços que só existem depois de pisados.
- A placa de vídeo recebe só os blocos perto do jogador, no máximo dois por quadro.
- Os sulcos vão para o arquivo da carreira: o atoleiro que você cavou ontem continua lá.

## Avaria: de palpite a contato

A primeira versão comparava a velocidade entre dois passos e chamava salto grande de batida. O guincho e a sapata, que mudam a
velocidade sem encostar em nada, cobravam conserto. A atual lê os contatos do Jolt:

- o choque é o impulso na direção da normal dividido pela massa, em m/s, e vale igual para jipe e 8x8;
- pontos de um mesmo par de peças somam; entre pares diferentes vale o maior;
- ninguém perde mais velocidade do que a que tinha ao chegar, porque no relevo cada triângulo devolve o choque inteiro;
- a carga do próprio caminhão não conta, e o mesmo choque só soma o que passar do pico já contado;
- o lugar atingido pesa: frente e perto do motor doem mais.

## Mundo de 2 × 2 km

- **Terreno** em anéis de detalhe concêntricos (clipmap) que andam com o veículo. A altura é lida no shader, que também funde a
  borda de cada anel com o seguinte, sem degrau. A malha mais fina tem 12,5 cm, o bastante para o sulco aparecer como relevo.
- **Mata** em `MultiMesh`, com três níveis: malha cheia, malha leve (que também faz a sombra) e placa com foto. A troca é por
  árvore, no shader.
- **Colisão de troncos e pedras** só em volta de veículo que está rodando.
- **Clima** muda céu, som e física juntos: a chuva encharca a terra, afunda o atoleiro e lava o caminhão.

## Assets por script

Modelos, cidade, relevo, sons e trilha são gerados por [`ferramentas/`](../ferramentas), em Python (NumPy, SciPy) e Blender sem
interface. O resultado fica no repositório: para jogar ou programar não é preciso rodar nada disso. O que veio de fora
(texturas e plantas escaneadas, fontes, voz) está em [CREDITOS.md](CREDITOS.md).

## Testes

São cenas da Godot que rodam sem janela, com `--fixed-fps 120`, mais rápido que o tempo real. O código de saída é 1 se algo falha.

| Suíte | O que faz |
|---|---|
| [`teste_fisica`](../testes/teste_fisica.gd) | 31 casos por veículo numa pista própria: arrancar, frear, tombar, atolar em 4x2, sair em 4x4, vau, guincho, reboque, carga e avaria |
| [`teste_rotas`](../testes/teste_rotas.gd) | um piloto automático percorre as estradas da serra e confere tempo, diesel e se saiu sem avaria; no Brejão, prova que dá para sair no guincho |
| [`teste_carreira`](../testes/teste_carreira.gd) | aceita serviço, entrega, socorre, compra, explora, salva, recarrega e lê arquivo estragado |

A [integração contínua](../.github/workflows/testes.yml) roda as três, com a física repetida nos 7 veículos. Shader e som não
existem sem janela: para eles há [`captura.tscn`](../testes/captura.tscn), que fotografa o jogo para revisão.

## Salvamento

O arquivo é escrito ao lado e só então trocado; o anterior fica guardado. Se a energia cair no meio, sobra uma versão boa, e
um arquivo estragado faz o jogo voltar para a anterior. O formato tem versão, e carreiras antigas continuam abrindo.
