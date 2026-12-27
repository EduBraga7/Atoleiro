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
| Veículo | Tração | Vazio | Leva até | Tanque | Como se consegue | Para quê |
|---|---|---|---|---|---|---|
| **Tropeiro 1400**, o primeiro | 4x4 | 6,2 t | 5,2 t | 120 L | é seu | faz de tudo |
| **Mutuca 300**, picape de apoio | 4x4 | 1,8 t | 0,8 t | 60 L | é sua | socorrer, desatolar os outros e explorar |
| **Boiadeiro 2600**, cara-chata | 6x6 | 11,2 t | 12 t | 260 L | oficina, R$ 7.800 | carga grande; bebe o dobro |
| **Cascudo 2200**, caçamba | 6x4 | 10,4 t | 11 t | 220 L | oficina, R$ 6.900 | brita solta e obra; vazio, patina |
| **Carrapato**, jipe | 4x4 | 1,1 t | 0,35 t | 42 L | abandonado na olaria | entra em toda trilha, quase não bebe |
| **Jatobá 90**, trator florestal | 4x4 | 5,2 t | — | 120 L | abandonado no eucaliptal | o melhor guincho e a sapata mais firme |
| **Carcará 8x8**, ex-patrulha | 8x8 | 14,2 t | 14 t | 340 L | abandonado no Brejão | leva tudo por onde ninguém passa |

Cada um tem a própria ficha em `config/veiculos/`: eixos, peso, motor, marchas, tanque, guincho e carroceria.
O que a ficha não diz vale o de `config/fisica.cfg`. Melhorias, diesel, avaria e barro são de cada um.

**A frota mora no mundo.** Veículo largado fica onde parou, com a carga, o cabo e a sapata como estavam. Pelo mapa
passa-se para o volante de outro a qualquer hora. É assim que um tira o outro do buraco.

### O carro de apoio
A Mutuca prende o cabo no para-choque de outro veículo, crava a **sapata** para não ser arrastada e puxa; quem está
no volante do atolado ajuda com o motor. Também leva **peças** (tiram avaria) e **galões** (diesel onde não há bomba).
Mecânica maior pede mais peças.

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

**Batida:** a mecânica só sofre com contato de verdade da lataria ou do chassi (muro, pedra, árvore, outro veículo, chão ao
tombar), nunca com buraco, sulco, guincho ou carga reapertada. O dano segue a força do choque e o lugar: frente e perto do
motor doem mais, traseira e lado menos. Mais de 35% de avaria e o capô solta vapor; perto do fim, fumaça escura. Valores em
`[mecanica]` de `config/fisica.cfg`.

**Resgate:** o Tião do reboque desvira, puxa até o último trecho firme, leva à cooperativa ou traz
diesel. Vale fiado: sempre existe saída, só custa.

### Abertura
Dez segundos antes do menu, que carrega por trás: o Tropeiro cruza o barro de madrugada, o pneu de trás carimba
"Eduardo Braga" e a água enche as letras; depois a Godot e o menu. Qualquer tecla pula. O roteiro (tempos e câmera)
está em `scripts/interface/abertura.gd`; o som foi composto em cima dele.

### Prólogo
Pouco mais de um minuto, no mapa de verdade, quando se começa uma carreira. O locutor da **Rádio Serra** conta como a
semana de chuva fechou tudo: a torre na tempestade, a Ponte Alta caída, a barreira na volta do lago, o Carcará no
Brejão, São Bento sem remédio. O Tropeiro ouve isso no rádio da cabine, passa o vau, quase fica no atoleiro e chega à
cooperativa com o céu abrindo. O nome do jogo cobre a troca e a tela abre já no volante. Tudo o que aparece é lugar ou
problema que o jogador vai encontrar. O caminhão anda pela física do jogo. Espaço pula; o menu tem **Rever o prólogo**.
Tempos e falas: `config/prologo.cfg`.

## 6. Mundo
Um mapa de **2 × 2 km**, a **Serra do Jacu**, com mais de 15 km de estrada em volta do Vale do Barreiro.

| Região | O que tem | O que pede |
|---|---|---|
| Vale do Barreiro | cooperativa, oficina, posto, vilarejo, capela | aprender: vau, brejo curto e subida |
| São Bento da Serra | cidade calçada, matriz, hospital, oficina, bomba | estrada boa, diesel para a distância |
| Fazenda Boa Vista e Chapada | cafezal, tulha, curral, campo aberto | rampa longa; pela Ponte Alta encurta |
| Serra da Onça | pedreira, torre de rádio, trilhas | subida forte, pedra e queda de barreira |
| Represa e Porto do Jacu | barragem, vila de pescador | peso e vento, volta do lago fechada |
| Estação Velha | trilho morto, armazém | longe de tudo |
| Brejão | o pior atoleiro da região | guincho, companhia e paciência |

**Obras mudam o mapa:** a brita conserta a **Ponte Alta** (cidade à fazenda cai de 1,5 km para 650 m) e as ferramentas
abrem a **queda de barreira** da volta do lago. Até lá, a estrada está fechada mesmo.

**Exploração:** o mapa de papel começa coberto de névoa, menos no Vale. Dirigir abre um pedaço; subir num dos 7
**mirantes** abre muito e marca o que há em volta. Há 22 **esconderijos** (dinheiro, peças, diesel, mapas e 7 melhorias
que a oficina não vende antes de achadas) e 6 **veículos largados**: três voltam a andar com peças e diesel e
entram para a frota; três são sucata com prêmio.

**Clima:** firme, garoa e temporal. O chão encharca em cerca de um minuto: a terra fica lisa, os
atoleiros mais fundos, e a chuva lava o caminhão. Valores em `[chuva]` de `config/fisica.cfg`.

**Serviços à beira do asfalto:** o Posto Vereda (diesel a R$ 6,20) e a Oficina do Nivaldo, com os outros
veículos parados no pátio. No vilarejo há uma bomba só, mais cara (R$ 7,10): é o preço de não ter enchido antes.

## 7. Serviços e economia
São **25 serviços em 8 quadros**: cooperativa, cidade, fazenda, serraria, olaria, pedreira, porto e estação. Cada um
tem quem pede, o porquê, tempo, hora e duas rotas com diesel e risco. Um abre o outro; ninguém trava a carreira.

| Tipo | Exemplo | Como se ganha |
|---|---|---|
| Frete (20) | Café para a venda, R$ 900 · A turbina, R$ 9.000 | levar inteiro; o frete é por volume e o que falta desconta |
| Socorro (5) | A picape do veterinário, R$ 650 · Sumiu no Brejão, R$ 5.200 | achar o atolado, puxar até chão firme, abastecer e consertar |
| Obra (2 dos fretes) | Brita para a Ponte Alta | além do frete, abre a estrada para sempre |

Repetir um frete paga 70%; socorro não se repete. O consumo soma esforço e distância: patinar também custa.

| Melhoria | Preço | Efeito |
|---|---|---|
| Pneu lameiro | R$ 1.200 | +25% de tração na lama, +8% na terra |
| Motor com turbina | R$ 1.700 | +30% de torque, com assobio próprio |
| Guincho pesado | R$ 1.500 | +50% de força e +33% de cabo |
| *Achadas no mapa:* corrente, respiro alto, tanque reserva, peito de aço, roldana dupla, caixa de tora, bagageiro | R$ 350 a 900 | lama, vau, autonomia, pancada, guincho, reduzida e socorro |

Preços do Tropeiro; cada veículo tem o seu multiplicador. Diesel e resgate valem fiado; oficina, não. Valores em
`config/entregas.cfg`.

**Onde:** buzinar parado abre o que houver ali: quadro, oficina, bomba, entrega, achado ou o veículo ao lado. Quatro
balizas com lanterna marcam a descarga. Depois da nota, dá para voltar dirigindo ou dormir na boleia.

**Salvamento:** um arquivo por jogador, com frota e onde cada veículo ficou, carga, névoa, achados, obras, clima e sulcos do chão. Grava a cada 20 s, em
cada evento e ao sair, sempre por arquivo temporário: queda de luz não estraga a carreira.

## 8. Câmera, som e interface
Externa livre e cabine, com o motorista ao volante: as mãos acompanham o giro e trocam de pega, o corpo sente tranco e
ladeira, e de ré ele olha o retrovisor. Na câmera de cabine a cabeça some e ficam os braços. Veículo parado
tem a cabine vazia.

HUD mínimo: velocidade, marcha, rotação, tração, combustível, rumo e distância da rota. As telas são papel de cooperativa:
nota, carimbo e mapa desenhado. Motor muda com o esforço; pneu, lama, suspensão, guincho e chuva têm som próprio.

## 9. Meta técnica
60 FPS em 1080p em RX 7600 + Ryzen 7 5700X. Três níveis de imagem (`scripts/nucleo/qualidade.gd`):
alta, média e baixa, que mexem em resolução 3D, reflexos, oclusão, neblina, capim e sombra.

## 10. Etapas
1. Pista de teste e caminhão dirigível ✔
2. Guincho, sulcos e carga ✔
3. Mapa e visual final ✔
4. Entregas, dinheiro, upgrades, salvamento ✔ ← *primeira versão completa*
5. Três veículos, oficina e bombas no mapa, serviços extras ✔
6. Mapa de 2 × 2 km, 7 veículos no mundo, socorro, exploração e 25 serviços ✔
