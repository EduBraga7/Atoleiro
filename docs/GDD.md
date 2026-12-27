# ATOLEIRO — Documento de design (GDD)

**Gênero:** simulação de entregas offroad, 3D, PC · **Motor:** Godot 4.8 (Forward+, Jolt)
**Frase:** *A entrega é fácil. O difícil é a estrada.*

## 1. Visão
Você é caminhoneiro autônomo no interior do Brasil. A estrada é de terra vermelha, choveu
a semana inteira e o vilarejo do outro lado da serra precisa da carga. O adversário não é um
cronômetro nem outro piloto: é o **peso do caminhão contra o barro**.

**Pilares**
1. **Peso de verdade** — tudo tem inércia; a pressa atola, tomba e derruba carga.
2. **O chão é o inimigo** — a lama guarda memória: cada passagem piora ou define a próxima.
3. **Decisão antes de força** — rota, marcha, tração e guincho resolvem mais que acelerador.
4. **Brasil do interior** — serra, mata atlântica, terra vermelha, carroceria de madeira pintada.

## 2. Loop
Pegar a entrega → escolher a rota → vencer a lama → entregar → receber → melhorar o caminhão ou comprar outro →
encarar entregas piores.

| Decisão | Curta e arriscada | Longa e segura |
|---|---|---|
| Rota | Vau fundo, lama, inclinação | Mais combustível, mais tempo |
| Tração | 4x4 + bloqueio: tração, mas curva mal | 4x2: econômico, patina fácil |
| Marcha | Reduzida: força, lenta | Normal: embalo, risco de cavar |

## 3. Veículos
| Veículo | Tração | Vazio | Leva | Tanque | Preço | Para quê |
|---|---|---|---|---|---|---|
| **Mutuca 300**, picape cabine simples | 4x4 | 1,8 t | 2 sacas, 1 pilha de telha ou 10 caixas | 60 L | R$ 2.600 | passa leve onde caminhão atola, bebe menos da metade |
| **Tropeiro 1400**, o primeiro | 4x4 | 6,2 t | até 5 t | 120 L | — | faz de tudo |
| **Boiadeiro 2600**, cara-chata | 6x6 | 11,2 t | até 7,3 t | 260 L | R$ 7.800 | carga grande; bebe quase o dobro e é largo para a ponte |

Cada um tem a própria ficha em `config/veiculos/`: eixos, peso, motor, marchas, tanque, guincho e onde vai
cada carga. O que a ficha não diz vale o de `config/fisica.cfg`. Melhorias, diesel e barro são de cada um.

**Tropeiro 1400:** bicudo 4x4 fictício, dois eixos, rodado duplo atrás, carroceria de madeira com filetes pintados
à mão. ~6,2 t vazio, até 5 t de carga.

- **Suspensão** independente por roda (RigidBody3D + shapecast), mola progressiva, amortecedor,
  batente e barra estabilizadora.
- **Pneu** por deformação de banda: segura parado na ladeira, escorrega progressivamente.
- **Transmissão:** diesel, 6 marchas, caixa de transferência (reduzida), 4x4 engatável,
  bloqueio de diferencial.
- **Tombar** é possível; o centro de gravidade sobe com a carga.

## 4. Terreno
| Piso | Aderência | Comportamento |
|---|---|---|
| Asfalto | alta | rola solto; perde aderência com barro no pneu |
| Terra | média | poeira, patina se forçar |
| Pedra | média-alta | irregular, trabalha a suspensão |
| Lama | baixa | afunda pelo peso, cava ao patinar, freia o caminhão |
| Água | baixa | arrasta, lava o barro, afoga o motor se funda |

**Regra da lama:** peso afunda, patinar cava. Quanto mais fundo, maior o arrasto. Parar de
acelerar é, muitas vezes, a jogada certa.

**Sulcos:** cada roda grava onde passou. A passagem seguinte afunda mais, a parede segura a roda
lá dentro e o barro já aberto freia menos. Seguir a própria trilha ajuda até o fundo ficar fundo
demais; aí é hora de abrir trilha nova.

## 5. Guincho, carga e resgate
**Guincho:** 11 t de força, 45 m de cabo, em árvore ou ancoragem com linha livre. Sai pela frente ou
por trás, conforme o ponto. Perde velocidade com o esforço, escorrega em vez de arrebentar e
funciona devagar na bateria se o motor apagar.

**Carga:** amarrada, soma peso e sobe o centro de gravidade. Tranco e inclinação gastam as cintas;
se cedem, cada volume vira corpo solto, bate nas tábuas e cai. Parado, dá para recolher e reapertar.

| Carga | Peso | Tomba com | Jeito |
|---|---|---|---|
| Sem carga | — | 47° | |
| Sacas de café | 1,4 t | — | baixa e comportada |
| Toras de eucalipto | 2,6 t | 43° | rolam se a cinta cede |
| Telhas de barro | 3 t | — | pesa atrás, afunda na lama |
| Gerador | 4,5 t | 38° | alto: inclinação lateral é perigo |

**Avaria:** tranco forte acima do limite estraga a carga aos poucos, conforme a fragilidade. Telha
quebra fácil; tora não quebra. O desconto sai no recibo.

**Resgate:** o Tião do reboque desvira, puxa até o último trecho firme, leva à cooperativa ou traz
diesel. Vale fiado: sempre existe saída, só custa.

## 6. Mundo da primeira versão (etapa 3)
Um mapa pequeno e caprichado, de 512 × 512 m: **Vale do Barreiro**. Cooperativa, rio raso, vilarejo
calçado, capela no alto do morro e posto de saúde no fundo da mata. Placas indicam cada saída.

| Estrada | Tamanho | O que pede (caminhão com 1,5 t) |
|---|---|---|
| Longa, pela ponte de madeira | 690 m | 4x2 no seco, 4x4 na chuva; gasta cerca de 25% mais diesel |
| Curta, pelo vau e pelo brejo | 310 m | 4x4, bloqueio e reduzida; no temporal, guincho |
| Subida da Capela | 320 m | rampa de até 19% com valetas de enxurrada |
| Estrada do posto | 220 m | pedra solta e curvas fechadas |
| Atalho do brejo | 210 m | o pior trecho: guincho quase certo |

**Clima:** firme, garoa e temporal. O chão encharca em cerca de um minuto: a terra fica lisa, os
atoleiros mais fundos, e a chuva lava o caminhão. Valores em `[chuva]` de `config/fisica.cfg`.

**Serviços à beira do asfalto:** o Posto Vereda (diesel a R$ 6,20) e a Oficina do Nivaldo, com os outros
veículos parados no pátio. No vilarejo há uma bomba só, mais cara (R$ 7,10): é o preço de não ter enchido antes.

## 7. Entregas e economia
| # | Entrega | Peso | Frete | Rotas (diesel da ida) | Lição |
|---|---|---|---|---|---|
| 1 | Café até a venda do vilarejo | 1,4 t | R$ 900 | ponte 16 L · vau 13 L | direção e lama rasa |
| 2 | Telhas para a capela do morro | 3 t | R$ 1.500 | subida 19 L | reduzida e carga frágil, com garoa |
| 3 | Gerador para o posto de saúde | 4,5 t | R$ 3.200 | ponte 28 L · vau 23 L · atalho 18 L | tudo junto, à noite, no temporal |

| extra | Feira na praça | 0,4 t | R$ 1.100 | ponte 7 L · vau 5 L | só a Mutuca: leve e frágil |
| extra | Toras para a serraria | 7,3 t | R$ 3.900 | ponte 22 L · por cima 32 L | só o Boiadeiro: peso e freio |

Uma entrega abre a próxima; os extras abrem com o veículo e não travam a carreira. O frete é por volume: quem
leva mais recebe mais. Repetir paga 70%. Volume perdido desconta o valor dele. O consumo soma o
esforço do motor e a distância: a volta longa bebe mais, e patinar também custa.

| Melhoria | Preço | Efeito |
|---|---|---|
| Pneu lameiro | R$ 1.200 | +25% de tração na lama, cava menos, segura menos no asfalto; o desenho do pneu muda |
| Motor com turbina | R$ 1.700 | +30% de torque, com assobio próprio |
| Guincho pesado | R$ 1.500 | +50% de força e +33% de cabo |

Preços do Tropeiro; na Mutuca as peças custam 60%, no Boiadeiro 160%. As três entregas pagam as três
melhorias dele, ou um Boiadeiro mais adiante com repetições e extras: a escolha é do jogador. Diesel e resgate valem
fiado; oficina, não. Valores em `config/entregas.cfg`.

**Onde:** buzinar parado na cooperativa abre o quadro de fretes e rotas; na oficina, melhorias e
veículos; na bomba, o diesel. Só se troca de veículo sem carga. Quatro
balizas com lanterna marcam a descarga. Depois da nota, dá para voltar dirigindo ou dormir na boleia.

**Salvamento:** um arquivo por jogador, com frota, carga, clima e sulcos do chão. Grava a cada 20 s, em
cada evento e ao sair, sempre por arquivo temporário: queda de luz não estraga a carreira.

## 8. Câmera, som e interface
Externa livre e cabine. HUD mínimo: velocidade, marcha, rotação, tração, combustível, rumo e distância
da rota. As telas são papel de cooperativa: nota, carimbo e mapa desenhado. Motor muda
com o esforço; pneu, lama, suspensão, guincho e chuva têm som próprio.

## 9. Meta técnica
60 FPS em 1080p em RX 7600 + Ryzen 7 5700X. Três níveis de imagem (`scripts/nucleo/qualidade.gd`):
alta, média e baixa, que mexem em resolução 3D, reflexos, oclusão, neblina, capim e sombra.

## 10. Etapas
1. Pista de teste e caminhão dirigível ✔
2. Guincho, sulcos e carga ✔
3. Mapa e visual final ✔
4. Entregas, dinheiro, upgrades, salvamento ✔ ← *primeira versão completa*
5. Três veículos, oficina e bombas no mapa, serviços extras ✔
