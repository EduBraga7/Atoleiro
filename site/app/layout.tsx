import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import type { ReactNode } from "react";
import { JOGO, SITE } from "@/dados/jogo";
import "./globals.css";

// As letras do próprio jogo; a Barlow normal entra só no texto corrido.
const titulo = localFont({ src: "../fontes/alfa_slab_one.woff2", variable: "--f-titulo", weight: "400" });
const placa = localFont({
  src: [
    { path: "../fontes/barlow_condensed_500.woff2", weight: "500" },
    { path: "../fontes/barlow_condensed_700.woff2", weight: "700" },
  ],
  variable: "--f-placa",
});
const texto = localFont({
  src: [
    { path: "../fontes/barlow-latin-400-normal.woff2", weight: "400" },
    { path: "../fontes/barlow-latin-600-normal.woff2", weight: "600" },
  ],
  variable: "--f-texto",
});

const descricao = "Simulador de caminhão offroad no interior do Brasil. Lama que guarda o rastro, carga que pesa e guincho para sair do buraco. Grátis para Windows.";

export const metadata: Metadata = {
  metadataBase: new URL(SITE),
  title: `${JOGO.nome}: simulador de caminhão offroad brasileiro, grátis para PC`,
  description: descricao,
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    locale: "pt_BR",
    url: "/",
    siteName: JOGO.nome,
    title: `${JOGO.nome}. ${JOGO.frase}`,
    description: descricao,
    images: [{ url: "/og.jpg", width: 1200, height: 630, alt: "Caminhão azul de farol aceso numa estrada de lama" }],
  },
  twitter: { card: "summary_large_image" },
};

export const viewport: Viewport = { themeColor: "#1a0f0a" };

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="pt-BR" className={`${titulo.variable} ${placa.variable} ${texto.variable}`}>
      <body>{children}</body>
    </html>
  );
}
