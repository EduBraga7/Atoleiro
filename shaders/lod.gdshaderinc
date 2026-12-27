// Troca de nível de detalhe por árvore, não por bloco: cada pixel é de um nível só, sorteado, e
// os dois níveis usam o mesmo sorteio. Fora da faixa a árvore colapsa num ponto.

uniform vec2 entra = vec2(-2.0, -1.0);
uniform vec2 sai = vec2(9000.0, 9001.0);

varying flat vec2 lod;

vec2 lod_faixa(vec3 raiz, vec3 olho) {
	float d = distance(raiz, olho);
	return vec2(smoothstep(entra.x, entra.y, d), smoothstep(sai.x, sai.y, d));
}

float lod_sorteio(vec2 pixel) {
	return fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
}
