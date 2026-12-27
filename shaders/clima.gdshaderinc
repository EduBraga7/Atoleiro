// Estado do tempo, igual para todos os shaders (scripts/mundo/clima.gd escreve).

global uniform float chuva;
global uniform float molhado;
global uniform float vento;

// Anéis de gota numa superfície de água. Devolve a inclinação (x, z).
vec2 gotas(vec2 p, float t) {
	vec2 soma = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 q = p * (i == 0 ? 3.1 : 4.7) + float(i) * 7.7;
		vec2 c = floor(q);
		float fase = fract(sin(dot(c, vec2(12.99, 78.23))) * 43758.5);
		float ciclo = floor(t * 1.4 + fase);
		vec2 s = fract(sin(vec2(dot(c, vec2(127.1, 311.7)) + ciclo * 3.7, dot(c, vec2(269.5, 183.3)) + ciclo * 5.1)) * 43758.5);
		vec2 d = fract(q) - 0.25 - s * 0.5;
		float r = length(d);
		float idade = fract(t * 1.4 + fase);
		float anel = sin((r - idade * 0.42) * 42.0) * smoothstep(0.09, 0.0, abs(r - idade * 0.42)) * (1.0 - idade);
		soma += d / max(r, 0.02) * anel;
	}
	return soma;
}
