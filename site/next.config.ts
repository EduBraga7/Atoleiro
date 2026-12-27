import type { NextConfig } from "next";

const config: NextConfig = {
  // O repositório tem o jogo na raiz: sem isto o Next procura a raiz fora desta pasta.
  turbopack: { root: __dirname },
  poweredByHeader: false,
};

export default config;
