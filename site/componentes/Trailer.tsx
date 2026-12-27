"use client";

import { useRef, useState } from "react";

/** O arquivo só desce depois do clique: quem não assiste não paga os 10 MB. */
export function Trailer() {
  const video = useRef<HTMLVideoElement>(null);
  const [aberto, setAberto] = useState(false);

  return (
    <div className="trailer-tela">
      <video ref={video} src="/video/trailer.mp4" poster="/img/trailer.webp" preload="none" controls={aberto} playsInline aria-label="Trailer do ATOLEIRO" />
      {!aberto && (
        <button
          type="button"
          onClick={() => {
            setAberto(true);
            video.current?.play();
            video.current?.focus();
          }}
        >
          <svg viewBox="0 0 48 48" aria-hidden="true">
            <path d="M15 9.5v29L39 24z" />
          </svg>
          Assistir ao trailer
          <small>38 segundos, com som</small>
        </button>
      )}
    </div>
  );
}
