"use client";

import { useEffect, useRef, useState } from "react";

/*
 * Lama que guarda rastro, como a do jogo. O relevo é um canvas 2D em tons de cinza (claro = alto): cada passo do
 * caminhão carimba nele o sulco dos pneus. O shader lê esse relevo, tira a inclinação e põe luz e água por cima.
 */

/** Medidas do Tropeiro em metros (config/veiculos/tropeiro.cfg); a foto de cima cobre 8 x 4 m. */
const FOTO = 8;
const EIXO = 2;
const MEIA_BITOLA = 0.93;
const PNEU = 0.52;
const CHAO = 150;

const VERTICE = `attribute vec2 p; varying vec2 uv; void main(){ uv = p * .5 + .5; uv.y = 1. - uv.y; gl_Position = vec4(p, 0., 1.); }`;
const PONTO = `
precision highp float;
varying vec2 uv;
uniform sampler2D relevo, lama;
uniform vec2 tela;
uniform float tempo;
float onda(vec2 q){ return sin(q.x * 1.3 + sin(q.y * .9)) * sin(q.y * 1.1 + sin(q.x * .7)); }
float altura(vec2 u){
  vec2 q = u * tela;
  float grao = dot(texture2D(lama, q / 620.).rgb, vec3(.5));
  // Baixadas largas que a chuva já encheu; nenhuma atrás do texto.
  float poca = smoothstep(.42, .92, onda(q / 118. + 1.7)) * .30 * smoothstep(.34, .5, max(u.y, u.x - .22));
  return texture2D(relevo, u).r + grao * .30 - poca + onda(q / 90.) * .04 + onda(q / 37. + 4.) * .02;
}
void main(){
  vec2 e = 1.2 / tela;
  float h = altura(uv);
  vec3 n = normalize(vec3(altura(uv - vec2(e.x, 0.)) - altura(uv + vec2(e.x, 0.)), altura(uv - vec2(0., e.y)) - altura(uv + vec2(0., e.y)), .17));
  vec3 sol = normalize(vec3(-.62, -.58, .50));
  float claro = dot(texture2D(lama, uv * tela / 620.).rgb, vec3(.5, .35, .15));
  vec3 cor = mix(vec3(.115, .052, .030), vec3(.56, .29, .175), smoothstep(.03, .46, claro));
  // Fundo do sulco encharca: mais escuro e menos rugoso, os dois juntos.
  float molhado = smoothstep(.66, .44, h);
  float luz = max(dot(n, sol), 0.);
  vec3 c = cor * mix(1., .58, molhado) * (.34 + 1.35 * luz);
  float brilho = pow(max(dot(reflect(-sol, n), vec3(0., 0., 1.)), 0.), mix(7., 26., molhado));
  c += brilho * mix(.07, .42, molhado) * vec3(1., .88, .74);
  float agua = smoothstep(.43, .36, h);
  vec2 q = uv * tela;
  float r = onda(q / 15. + tempo * .7) * onda(q / 23. - tempo * .5);
  // Água barrenta: a cor é do barro, só o reflexo do céu clareia, em manchas.
  float ceu = smoothstep(-.35, 1.3, 1. - uv.y + uv.x * .35 + onda(q / 210.) * .35 + r * .16);
  c = mix(c, mix(vec3(.17, .09, .055), vec3(.66, .50, .37), ceu * ceu), agua * .9);
  float beira = smoothstep(0., .16, uv.y) * smoothstep(1., .84, uv.y);
  gl_FragColor = vec4(c * mix(.42, 1., beira), 1.);
}`;

function programa(gl: WebGLRenderingContext): WebGLProgram | null {
  const p = gl.createProgram()!;
  for (const [tipo, fonte] of [[gl.VERTEX_SHADER, VERTICE], [gl.FRAGMENT_SHADER, PONTO]] as const) {
    const s = gl.createShader(tipo)!;
    gl.shaderSource(s, fonte);
    gl.compileShader(s);
    gl.attachShader(p, s);
  }
  gl.linkProgram(p);
  return gl.getProgramParameter(p, gl.LINK_STATUS) ? p : null;
}

export function Lama() {
  const caixa = useRef<HTMLDivElement>(null);
  const tela = useRef<HTMLCanvasElement>(null);
  const foto = useRef<HTMLImageElement>(null);
  const alisar = useRef<() => void>(() => {});
  const [mexeu, setMexeu] = useState(false);

  useEffect(() => {
    const area = caixa.current!;
    const canvas = tela.current!;
    const carro = foto.current!;
    const gl = canvas.getContext("webgl", { alpha: false, antialias: false });
    const p = gl && programa(gl);
    if (!gl || !p) return;
    area.dataset.pronto = "";

    const calmo = matchMedia("(prefers-reduced-motion: reduce)").matches;
    const relevo = document.createElement("canvas");
    const r = relevo.getContext("2d", { willReadFrequently: true })!;
    const u = (nome: string) => gl.getUniformLocation(p, nome);
    gl.useProgram(p);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(gl.getAttribLocation(p, "p"));
    gl.vertexAttribPointer(gl.getAttribLocation(p, "p"), 2, gl.FLOAT, false, 0, 0);
    gl.uniform1i(u("relevo"), 0);
    gl.uniform1i(u("lama"), 1);
    const uTela = u("tela");
    const uTempo = u("tempo");

    gl.activeTexture(gl.TEXTURE1);
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, 1, 1, 0, gl.RGB, gl.UNSIGNED_BYTE, new Uint8Array([96, 46, 28]));
    const barro = new window.Image();
    barro.onload = () => {
      gl.activeTexture(gl.TEXTURE1);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, barro);
      gl.generateMipmap(gl.TEXTURE_2D);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
      if (calmo) desenhar(0);
    };
    barro.src = "/img/lama.webp";
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    for (const eixo of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, eixo, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);

    let l = 0;
    let a = 0;
    let metro = 40;
    let sujo = true;
    const c = { x: 0, y: 0, giro: 0, v: 0, andou: 0 };
    let alvo: { x: number; y: number } | null = null;
    let roteiro = 0;

    /** Um passo de pneu: borda que sobe dos lados, fundo que desce e a marca das garras em espinha. */
    function carimbar(x: number, y: number, giro: number, andou: number, passo: number) {
      const w = PNEU * metro;
      r.save();
      r.translate(x, y);
      r.rotate(giro);
      r.globalAlpha = 0.3;
      r.fillStyle = "rgb(212 212 212)";
      r.fillRect(-1, -w * 0.72, passo + 2, w * 0.24);
      r.fillRect(-1, w * 0.48, passo + 2, w * 0.24);
      const garra = 0.3 * metro;
      for (let i = 0; i < 14; i++) {
        const t = (i + 0.5) / 7 - 1;
        const fase = (andou + Math.abs(t) * garra * 0.9 + (t > 0 ? garra / 2 : 0)) % garra;
        const g = fase < garra * 0.46 ? 28 : 84;
        r.globalAlpha = 0.62;
        r.fillStyle = `rgb(${g} ${g} ${g})`;
        r.fillRect(-0.5, (t * w) / 2 - w / 28, passo + 1, w / 14 + 0.5);
      }
      r.restore();
    }

    function andar(dt: number) {
      let destino = alvo;
      if (!destino) {
        // Sozinho até alguém pegar: cruza a tela fazendo curva.
        roteiro += dt;
        const t = roteiro * 0.17;
        destino = { x: l * (0.5 + 0.62 * Math.sin(t * 2.1 - 1.3)), y: a * (0.62 + 0.2 * Math.sin(t * 5.3)) };
      }
      const dx = destino.x - c.x;
      const dy = destino.y - c.y;
      const longe = Math.hypot(dx, dy);
      const chegada = EIXO * metro;
      const quer = longe < chegada ? 0 : Math.min((longe - chegada) * 1.7, metro * 9);
      c.v += (quer - c.v) * Math.min(1, dt * 3);
      if (c.v < 2) return;
      let erro = Math.atan2(dy, dx) - c.giro;
      erro = Math.atan2(Math.sin(erro), Math.cos(erro));
      const andado = c.v * dt;
      // Caminhão vira andando: o raio mínimo é o que impede de rodar no lugar.
      const volta = andado / (metro * 2.6);
      const giro = Math.max(-volta, Math.min(volta, erro));
      const partes = Math.max(1, Math.ceil(andado / 1.6));
      const passo = andado / partes;
      for (let i = 0; i < partes; i++) {
        c.giro += giro / partes;
        c.x += Math.cos(c.giro) * passo;
        c.y += Math.sin(c.giro) * passo;
        c.andou += passo;
        const cos = Math.cos(c.giro);
        const sen = Math.sin(c.giro);
        for (const lado of [-MEIA_BITOLA, MEIA_BITOLA])
          carimbar(c.x - (cos * EIXO + sen * lado) * metro, c.y - (sen * EIXO - cos * lado) * metro, c.giro, c.andou, passo);
      }
      sujo = true;
    }

    function desenhar(agora: number) {
      if (!gl || !l) return;
      gl.activeTexture(gl.TEXTURE0);
      if (sujo) gl.texImage2D(gl.TEXTURE_2D, 0, gl.LUMINANCE, gl.LUMINANCE, gl.UNSIGNED_BYTE, relevo);
      sujo = false;
      gl.uniform1f(uTempo, agora / 1000);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      carro.style.transform = `translate(${c.x}px, ${c.y}px) translate(-50%, -50%) rotate(${c.giro}rad)`;
    }

    function limpar() {
      r.globalAlpha = 1;
      r.fillStyle = `rgb(${CHAO} ${CHAO} ${CHAO})`;
      r.fillRect(0, 0, l, a);
      sujo = true;
    }
    alisar.current = () => {
      limpar();
      if (calmo) desenhar(0);
    };

    function medir() {
      const novoL = Math.round(area.clientWidth);
      const novoA = Math.round(area.clientHeight);
      if (novoL === l && novoA === a) return;
      l = novoL;
      a = novoA;
      metro = l < 700 ? 24 : 38;
      relevo.width = l;
      relevo.height = a;
      canvas.width = l;
      canvas.height = a;
      gl!.viewport(0, 0, l, a);
      gl!.uniform2f(uTela, l, a);
      carro.style.width = `${FOTO * metro}px`;
      limpar();
      Object.assign(c, { x: -EIXO * 2 * metro, y: a * 0.7, giro: -0.1, v: 0 });
      roteiro = 0;
      // Entra já com a estrada marcada; quem pediu menos movimento vê o caminhão parado no fim do rastro.
      for (let i = 0; i < (calmo ? 420 : 90); i++) andar(1 / 60);
      desenhar(0);
    }
    const regua = new ResizeObserver(medir);
    regua.observe(area);

    let quadro = 0;
    let antes = 0;
    function laco(agora: number) {
      quadro = requestAnimationFrame(laco);
      const dt = Math.min((agora - antes) / 1000, 0.05);
      antes = agora;
      andar(dt);
      desenhar(agora);
    }
    const olho = new IntersectionObserver(([e]) => {
      cancelAnimationFrame(quadro);
      if (e.isIntersecting && (!calmo || alvo)) {
        antes = performance.now();
        quadro = requestAnimationFrame(laco);
      }
    });
    olho.observe(area);

    function guiar(e: PointerEvent) {
      const q = area.getBoundingClientRect();
      const primeira = !alvo;
      alvo = { x: e.clientX - q.left, y: e.clientY - q.top };
      if (primeira) {
        setMexeu(true);
        if (calmo) {
          antes = performance.now();
          quadro = requestAnimationFrame(laco);
        }
      }
    }
    area.addEventListener("pointermove", guiar);
    area.addEventListener("pointerdown", guiar);
    return () => {
      cancelAnimationFrame(quadro);
      regua.disconnect();
      olho.disconnect();
      area.removeEventListener("pointermove", guiar);
      area.removeEventListener("pointerdown", guiar);
      gl.getExtension("WEBGL_lose_context")?.loseContext();
    };
  }, []);

  return (
    <section className="lama" ref={caixa}>
      <canvas ref={tela} aria-hidden="true" />
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img ref={foto} className="lama-carro" src="/img/caminhao-de-cima.webp" alt="" width={640} height={320} />
      <div className="lama-texto largura">
        <h2>A lama guarda o rastro</h2>
        <p>
          No jogo, cada passagem cava um sulco que fica. A próxima passa por ele, afunda mais, e uma hora alguém atola.
          <strong className="so-pc"> Mexa o mouse e dirija.</strong>
          <strong className="so-celular"> Arraste o dedo e dirija.</strong>
        </p>
        {mexeu && (
          <button type="button" className="alisar" onClick={() => alisar.current()}>
            Alisar o chão
          </button>
        )}
      </div>
    </section>
  );
}
