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
Pegar a entrega → escolher a rota → vencer a lama → entregar → receber → melhorar o caminhão →
encarar entregas piores.

| Decisão | Curta e arriscada | Longa e segura |
|---|---|---|
| Rota | Vau fundo, lama, inclinação | Mais combustível, mais tempo |
| Tração | 4x4 + bloqueio: tração, mas curva mal | 4x2: econômico, patina fácil |
| Marcha | Reduzida: força, lenta | Normal: embalo, risco de cavar |

## 3. Caminhão: Tropeiro 1400
Bicudo 4x4 fictício, dois eixos, rodado duplo atrás, carroceria de madeira com filetes pintados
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

Resgate pago leva à última estrada firme (etapa 4).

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

## 7. Entregas e economia (etapa 4)
| # | Entrega | Peso | Lição |
|---|---|---|---|
| 1 | Sacas de café até o vilarejo | 1,5 t | direção e lama rasa |
| 2 | Telhas para a capela da serra | 3 t | subida, reduzida, carga frágil |
| 3 | Gerador para o posto isolado | 4,5 t | tudo junto, à noite e com chuva |

Combustível custa dinheiro; resgate também. **Upgrades:** pneu lameiro, motor, guincho.

## 8. Câmera, som e interface
Externa livre e cabine. HUD mínimo: velocidade, marcha, rotação, tração, combustível. Motor muda
com o esforço; pneu, lama, suspensão, guincho e chuva têm som próprio.

## 9. Meta técnica
60 FPS em 1080p em RX 7600 + Ryzen 7 5700X. Três níveis de imagem (`scripts/nucleo/qualidade.gd`):
alta, média e baixa, que mexem em resolução 3D, reflexos, oclusão, neblina, capim e sombra.

## 10. Etapas
1. Pista de teste e caminhão dirigível ✔
2. Guincho, sulcos e carga ✔
3. **Mapa e visual final** ← *etapa atual*
4. Entregas, dinheiro, upgrades, salvamento
