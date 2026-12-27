import Image from "next/image";
import { Baixar, Instalar } from "@/componentes/Baixar";
import { Frota } from "@/componentes/Frota";
import { Laco, PausarVideos } from "@/componentes/Laco";
import { Lama } from "@/componentes/Lama";
import { Trailer } from "@/componentes/Trailer";
import { JOGO, SITE } from "@/dados/jogo";

const PERGUNTAS = [
  ["É grátis mesmo?", "É. Sem cadastro, sem anúncio e sem compra dentro do jogo."],
  [
    "Roda no meu computador?",
    "Precisa de Windows 10 ou 11 de 64 bits, 8 GB de memória e placa de vídeo com Vulkan ou DirectX 12. O jogo mira 60 quadros por segundo em 1080p numa RX 7600. Em notebook com vídeo integrado ele já começa na imagem Baixa; dá para trocar no menu.",
  ],
  [
    "Por que o Windows mostra um aviso ao abrir?",
    "Porque o jogo ainda não tem assinatura digital, que é paga. O Windows avisa sobre todo programa assim. Clique em Mais informações e depois em Executar assim mesmo. O código é aberto para leitura no GitHub, se quiser conferir antes.",
  ],
  ["Dá para jogar com controle?", "Dá. Controle de videogame ou teclado. No jogo, F1 mostra todos os comandos."],
  ["Tem para celular, Mac ou Linux?", "Por enquanto só Windows."],
  ["O jogo salva sozinho?", "Salva. Dinheiro, frota, serviços e até os sulcos que você deixou na estrada continuam lá quando você volta."],
];

const DADOS = {
  "@context": "https://schema.org",
  "@type": "VideoGame",
  name: JOGO.nome,
  description: "Simulador de entregas offroad no interior do Brasil.",
  url: SITE,
  image: `${SITE}/og.jpg`,
  inLanguage: "pt-BR",
  genre: ["Simulação", "Direção"],
  gamePlatform: "PC",
  operatingSystem: "Windows 10, Windows 11",
  applicationCategory: "Game",
  author: { "@type": "Person", name: "Eduardo Braga" },
  offers: { "@type": "Offer", price: "0", priceCurrency: "BRL" },
};

export default function Pagina() {
  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(DADOS) }} />
      <header className="topo">
        <a href="#inicio" className="marca">
          {JOGO.nome}
        </a>
        <nav aria-label="Seções">
          <a href="#trailer">Trailer</a>
          <a href="#frota">Veículos</a>
          <a href="#perguntas">Perguntas</a>
        </nav>
        <Baixar curto />
      </header>

      <main>
        <section id="inicio" className="abertura">
          <Laco nome="abertura" descricao="Cenas do jogo: caminhões na lama, atravessando rio e puxados no guincho" menor urgente />
          <div className="largura abertura-texto">
            <h1>
              A entrega é fácil. <span>O difícil é a estrada.</span>
            </h1>
            <p>Choveu a semana inteira, a ponte caiu e São Bento está sem remédio. Você tem um caminhão de seis toneladas, um guincho e um atalho pelo brejo.</p>
            <Baixar />
            <p className="miudo">
              {JOGO.tamanho}, Windows 10 e 11. <span>Sem cadastro, sem instalar.</span>
            </p>
          </div>
          <PausarVideos />
        </section>

        <div className="filete" aria-hidden="true" />

        <section id="trailer" className="trailer largura">
          <h2>Tudo filmado dentro do jogo</h2>
          <Trailer />
        </section>

        <Lama />

        <section className="estrada largura">
          <h2 className="estrada-titulo">Acelerar é a pior ideia que você vai ter</h2>
          <article className="lance lance-grande">
            <Laco nome="guincho" descricao="Caminhão preso na lama, puxado pelo cabo do guincho" />
            <div>
              <h3>Atolou? Pense como quem vive disso</h3>
              <p>
                Prenda o cabo numa árvore e puxe. Ligue a reduzida, trave o diferencial. Se não sair, volte com a picape, crave a sapata no chão e arranque o
                caminhão de lá.
              </p>
            </div>
          </article>
          <article className="lance">
            <Laco nome="vau" descricao="Caminhão atravessando o rio na chuva" />
            <h3>O atalho passa por dentro do rio</h3>
            <p>Toda entrega tem mais de um caminho. O curto economiza diesel e pode custar a carga. O longo é seguro e come o lucro.</p>
          </article>
          <article className="lance">
            <Laco nome="carga" descricao="Caminhões de carga numa estrada de terra" />
            <h3>A carga tem peso e vontade própria</h3>
            <p>Ela sobe o centro de gravidade e puxa o caminhão na curva. Bateu, a cinta afrouxa. Afrouxou, vai tora para o barranco.</p>
          </article>
        </section>

        <Frota />

        <section className="serra papel">
          <div className="largura">
            <div>
              <h2>Uma serra inteira para conhecer pelo barro</h2>
              <p>
                São 2 × 2 km de estrada de terra, brejo, rio, represa e cidade. O mapa começa coberto de névoa e abre conforme você roda ou sobe num dos sete mirantes.
              </p>
              <p>
                Tem 25 serviços: frete, socorro a quem ficou na estrada e obra que muda o mapa. E 22 esconderijos, além de três veículos abandonados que passam a ser
                seus se você conseguir tirá-los de lá.
              </p>
              <Baixar />
            </div>
            <Image src="/img/mapa.webp" alt="Mapa da Serra do Jacu em papel, com estradas, rio e represa" width={1400} height={1400} sizes="(max-width: 900px) 100vw, 620px" />
          </div>
        </section>

        <section id="perguntas" className="perguntas largura">
          <h2>Antes de baixar</h2>
          <div>
            {PERGUNTAS.map(([p, r]) => (
              <details key={p}>
                <summary>{p}</summary>
                <p>{r}</p>
              </details>
            ))}
          </div>
        </section>

        <section className="traseira">
          <div className="tabuas">
            <div className="largura">
              <h2>São Bento está esperando</h2>
              <Baixar />
            </div>
          </div>
          <div className="parachoque">
            <span className="lanterna" aria-hidden="true" />
            <p>{JOGO.frase}</p>
            <span className="placa" aria-hidden="true">
              ATL-1400
            </span>
            <span className="lanterna" aria-hidden="true" />
          </div>
        </section>
      </main>

      <footer className="rodape largura">
        <p>Um jogo de Eduardo Braga, feito em Godot. Veículos, lugares e marcas são fictícios.</p>
        <p>
          <a href={JOGO.repositorio}>Código no GitHub</a>
          <a href={`${JOGO.repositorio}/blob/main/docs/CREDITOS.md`}>Créditos e licenças</a>
        </p>
      </footer>
      <Instalar />
    </>
  );
}
