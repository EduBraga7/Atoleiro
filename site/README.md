# Site do ATOLEIRO

Página única em Next.js, estática, com um objetivo: levar ao download.

```bash
npm install
npm run dev
```

Abre em `http://localhost:3000`. `npm run build` compila e confere os tipos.

## Publicar na Vercel

Importe o repositório e escolha **`site`** em *Root Directory*. O resto a Vercel detecta.

| Variável (opcional) | Para quê |
|---|---|
| `NEXT_PUBLIC_DOWNLOAD` | outro endereço para o `.zip`; o padrão é a última versão em Releases, que só abre com o repositório público |
| `NEXT_PUBLIC_SITE` | endereço do site, fora da Vercel ou com domínio próprio (imagem de compartilhamento e sitemap) |

## Onde mexer

- `dados/jogo.ts`: versão, tamanho e link do download. `dados/frota.ts`: os sete veículos.
- `app/page.tsx`: textos e ordem das seções. `app/globals.css`: todo o visual.
- `componentes/Lama.tsx`: a lama que guarda rastro (WebGL sem biblioteca).
- `public/`: sai de `ferramentas/gerar_midia_site.py`, na raiz do repositório.
