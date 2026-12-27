const REPO = "https://github.com/EduBraga7/Atoleiro";

export const JOGO = {
  nome: "ATOLEIRO",
  frase: "A entrega é fácil. O difícil é a estrada.",
  versao: "0.1.0",
  tamanho: "246 MB",
  repositorio: REPO,
  // Nome fixo: o link vale para qualquer versão publicada em Releases (ver .github/workflows/windows.yml).
  download: process.env.NEXT_PUBLIC_DOWNLOAD ?? `${REPO}/releases/latest/download/ATOLEIRO-Windows.zip`,
};

// Na Vercel o endereço de produção vem pronto; fora dela, defina NEXT_PUBLIC_SITE.
export const SITE =
  process.env.NEXT_PUBLIC_SITE ??
  (process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : "http://localhost:3000");
