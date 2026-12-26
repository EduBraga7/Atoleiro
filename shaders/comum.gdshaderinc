// Funções compartilhadas pelos shaders do ATOLEIRO.

float sorteio(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ruido2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorteio(i), sorteio(i + vec2(1.0, 0.0)), f.x),
		mix(sorteio(i + vec2(0.0, 1.0)), sorteio(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Ruído fractal lido de textura (assets/texturas/ruido.png): 1 leitura em vez de 16 sorteios.
global uniform sampler2D textura_ruido : repeat_enable, filter_linear_mipmap;

float nuvem(vec2 p) {
	return texture(textura_ruido, p * 0.125).r;
}

// Para o vértice, onde não há derivada.
float nuvem_v(vec2 p) {
	return textureLod(textura_ruido, p * 0.125, 0.0).r;
}

float sorteio3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float ruido3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(sorteio3(i), sorteio3(i + vec3(1, 0, 0)), f.x),
			mix(sorteio3(i + vec3(0, 1, 0)), sorteio3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(sorteio3(i + vec3(0, 0, 1)), sorteio3(i + vec3(1, 0, 1)), f.x),
			mix(sorteio3(i + vec3(0, 1, 1)), sorteio3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float nuvem3(vec3 p) {
	return ruido3(p) * 0.55 + ruido3(p * 2.1 + 7.3) * 0.28 + ruido3(p * 4.3 + 3.1) * 0.17;
}
