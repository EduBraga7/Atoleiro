"use client";

import Image from "next/image";
import { type CSSProperties, type KeyboardEvent, useRef, useState } from "react";
import { FROTA } from "@/dados/frota";

export function Frota() {
  const [atual, setAtual] = useState(0);
  const abas = useRef<(HTMLButtonElement | null)[]>([]);
  const v = FROTA[atual];

  function andar(e: KeyboardEvent) {
    const passo = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
    if (!passo) return;
    e.preventDefault();
    const novo = (atual + passo + FROTA.length) % FROTA.length;
    setAtual(novo);
    abas.current[novo]?.focus();
  }

  return (
    <section id="frota" className="frota" style={{ "--pintura": v.pintura } as CSSProperties}>
      <div className="largura">
        <h2>Sete veículos no mesmo mundo, ao mesmo tempo</h2>
        <p className="guia">Largou o caminhão no brejo? Ele fica lá, do jeito que você deixou. Volte com outro e puxe.</p>

        <div className="frota-abas" role="tablist" aria-label="Veículos" onKeyDown={andar}>
          {FROTA.map((f, i) => (
            <button
              key={f.id}
              ref={(el) => {
                abas.current[i] = el;
              }}
              type="button"
              role="tab"
              id={`aba-${f.id}`}
              aria-selected={i === atual}
              aria-controls="ficha"
              tabIndex={i === atual ? 0 : -1}
              onClick={() => setAtual(i)}
            >
              {f.nome}
            </button>
          ))}
        </div>

        <div id="ficha" className="frota-palco" role="tabpanel" aria-labelledby={`aba-${v.id}`}>
          <div className="frota-foto">
            {FROTA.map((f, i) => (
              <Image key={f.id} src={`/img/${f.id}.webp`} alt={i === atual ? `${f.nome}, ${f.classe}` : ""} fill sizes="(max-width: 900px) 100vw, 860px" data-atual={i === atual} />
            ))}
          </div>
          <div className="ficha papel">
            <h3>{v.nome}</h3>
            <p className="ficha-classe">{v.classe}</p>
            <p>{v.texto}</p>
            <dl>
              <dt>Pesa vazio</dt>
              <dd>{v.vazio}</dd>
              <dt>Leva até</dt>
              <dd>{v.leva}</dd>
              <dt>Tanque</dt>
              <dd>{v.tanque}</dd>
              <dt>Onde arranjar</dt>
              <dd>{v.consegue}</dd>
            </dl>
          </div>
        </div>
      </div>
    </section>
  );
}
