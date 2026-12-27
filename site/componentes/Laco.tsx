"use client";

import { useEffect, useRef, useState } from "react";

const PAUSA = "atoleiro:pausa";
let pausado = false;

/** Vídeo mudo em laço: só carrega e toca enquanto está na tela, e respeita quem pediu menos movimento. */
export function Laco({ nome, descricao, menor = false, urgente = false }: { nome: string; descricao: string; menor?: boolean; urgente?: boolean }) {
  const video = useRef<HTMLVideoElement>(null);

  useEffect(() => {
    const v = video.current!;
    let visivel = false;
    const calmo = matchMedia("(prefers-reduced-motion: reduce)");
    const ajustar = () => {
      if (visivel && !pausado && !calmo.matches) v.play().catch(() => {});
      else v.pause();
    };
    const olho = new IntersectionObserver(([e]) => {
      visivel = e.isIntersecting;
      ajustar();
    }, { rootMargin: "80px" });
    olho.observe(v);
    addEventListener(PAUSA, ajustar);
    calmo.addEventListener("change", ajustar);
    return () => {
      olho.disconnect();
      removeEventListener(PAUSA, ajustar);
      calmo.removeEventListener("change", ajustar);
    };
  }, []);

  return (
    <video ref={video} className="laco" poster={`/video/${nome}.webp`} preload={urgente ? "metadata" : "none"} muted loop playsInline aria-label={descricao}>
      {menor && <source src={`/video/${nome}-p.mp4`} type="video/mp4" media="(max-width: 760px)" />}
      <source src={`/video/${nome}.mp4`} type="video/mp4" />
    </video>
  );
}

export function PausarVideos() {
  const [parado, setParado] = useState(false);
  return (
    <button
      type="button"
      className="pausar"
      aria-pressed={parado}
      onClick={() => {
        pausado = !parado;
        setParado(pausado);
        dispatchEvent(new Event(PAUSA));
      }}
    >
      {parado ? "Tocar vídeos" : "Pausar vídeos"}
    </button>
  );
}
