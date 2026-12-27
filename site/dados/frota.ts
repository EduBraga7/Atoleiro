// Números e textos saem das fichas do jogo (config/veiculos/*.cfg) e do docs/GDD.md.
export type Veiculo = {
  id: string;
  nome: string;
  classe: string;
  texto: string;
  /** Cor da lataria, a mesma do jogo. */
  pintura: string;
  vazio: string;
  leva: string;
  tanque: string;
  consegue: string;
};

export const FROTA: Veiculo[] = [
  {
    id: "tropeiro",
    nome: "Tropeiro 1400",
    classe: "Médio 4x4",
    texto: "O pau para toda obra. Cabe em qualquer estrada do vale e leva quase tudo que a cooperativa tem.",
    pintura: "#1f4e63",
    vazio: "6,2 t",
    leva: "5,2 t",
    tanque: "120 L",
    consegue: "É seu desde o começo",
  },
  {
    id: "mutuca",
    nome: "Mutuca 300",
    classe: "Apoio 4x4",
    texto: "Picape de apoio. Leva peça, galão e cabo até quem atolou, crava a sapata e puxa.",
    pintura: "#b5752a",
    vazio: "1,8 t",
    leva: "0,8 t",
    tanque: "60 L",
    consegue: "É sua desde o começo",
  },
  {
    id: "boiadeiro",
    nome: "Boiadeiro 2600",
    classe: "Pesado 6x6",
    texto: "Três eixos puxando e carroceria de seis metros. Leva o que os outros nem tentam. Quando afunda, afunda de verdade.",
    pintura: "#2c5140",
    vazio: "11,2 t",
    leva: "12 t",
    tanque: "260 L",
    consegue: "Na oficina, por R$ 7.800",
  },
  {
    id: "cascudo",
    nome: "Cascudo 2200",
    classe: "Caçamba 6x4",
    texto: "Leva brita solta, bloco e o que mais jogarem dentro. Carregado ele agarra, vazio ele patina.",
    pintura: "#8a2f20",
    vazio: "10,4 t",
    leva: "11 t",
    tanque: "220 L",
    consegue: "Na oficina, por R$ 6.900",
  },
  {
    id: "carrapato",
    nome: "Carrapato",
    classe: "Jipe 4x4",
    texto: "Jipe de trilha, aberto e teimoso. Uma tonelada só: anda por cima da lama onde os outros afundam.",
    pintura: "#6d8257",
    vazio: "1,1 t",
    leva: "350 kg",
    tanque: "42 L",
    consegue: "Abandonado na olaria",
  },
  {
    id: "jatoba",
    nome: "Jatobá 90",
    classe: "Trator 4x4",
    texto: "Não leva carga e anda devagar, mas quando finca a lâmina e estica o cabo, arranca do atoleiro até caminhão de vinte toneladas.",
    pintura: "#b9791a",
    vazio: "5,2 t",
    leva: "Só puxa",
    tanque: "120 L",
    consegue: "Abandonado no eucaliptal",
  },
  {
    id: "carcara",
    nome: "Carcará 8x8",
    classe: "Extrapesado 8x8",
    texto: "Oito rodas motrizes da antiga patrulha da serra. Leva quatorze toneladas por onde não tem mais estrada.",
    pintura: "#4a5236",
    vazio: "14,2 t",
    leva: "14 t",
    tanque: "340 L",
    consegue: "Abandonado no Brejão",
  },
];
