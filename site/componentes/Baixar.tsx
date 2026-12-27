"use client";

import { useEffect, useRef, useState } from "react";
import { JOGO } from "@/dados/jogo";

const BAIXOU = "atoleiro:baixou";

/** O jogo só roda em Windows: no celular o mesmo botão manda o link para a pessoa abrir no computador. */
export function Baixar({ curto = false }: { curto?: boolean }) {
  const [aviso, setAviso] = useState("");

  async function mandar() {
    const url = location.origin;
    if (navigator.share) {
      // Fechar a folha de compartilhar também rejeita: não é erro.
      await navigator.share({ title: JOGO.nome, text: `${JOGO.nome}: ${JOGO.frase}`, url }).catch(() => {});
      return;
    }
    try {
      await navigator.clipboard.writeText(url);
      setAviso("Link copiado. Abra no seu PC com Windows.");
    } catch {
      setAviso(`Abra ${url} no seu PC.`);
    }
  }

  return (
    <span className="baixar">
      <a className="botao so-pc" href={JOGO.download} onClick={() => dispatchEvent(new Event(BAIXOU))}>
        {curto ? "Baixar grátis" : "Baixar grátis para Windows"}
      </a>
      <button className="botao so-celular" type="button" onClick={mandar}>
        {curto ? "Jogar no PC" : "Mandar o link para o meu PC"}
      </button>
      <span className="aviso" role="status">
        {aviso}
      </span>
    </span>
  );
}

/** Abre quando o download começa: o aviso do Windows é onde mais gente desiste. */
export function Instalar() {
  const janela = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const abrir = () => janela.current?.showModal();
    addEventListener(BAIXOU, abrir);
    return () => removeEventListener(BAIXOU, abrir);
  }, []);

  return (
    <dialog ref={janela} className="instalar papel" aria-labelledby="instalar-titulo">
      <h2 id="instalar-titulo">O download começou</h2>
      <p>São {JOGO.tamanho}. Enquanto baixa, veja como abrir:</p>
      <ol>
        <li>
          <strong>Extraia a pasta.</strong> Clique com o botão direito no arquivo <code>.zip</code> e escolha <em>Extrair tudo</em>.
        </li>
        <li>
          <strong>Abra o ATOLEIRO.exe.</strong> Não precisa instalar nada.
        </li>
        <li>
          <strong>O Windows avisou que protegeu o computador?</strong> Isso aparece porque o jogo ainda não tem assinatura digital paga. Clique em{" "}
          <em>Mais informações</em> e depois em <em>Executar assim mesmo</em>.
        </li>
      </ol>
      <div className="instalar-fim">
        <a href={JOGO.download}>Não começou? Baixar de novo</a>
        <button className="botao" type="button" onClick={() => janela.current?.close()}>
          Entendi
        </button>
      </div>
    </dialog>
  );
}
