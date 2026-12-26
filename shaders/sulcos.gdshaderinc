// Mapa de sulcos em blocos (scripts/mundo/sulcos.gd). x = profundidade em metros (negativa =
// barro empurrado para cima), y = quanto o chão está revirado.

uniform sampler2DArray sulcos : filter_linear, repeat_disable;

const float SULCO_CELULA = 0.0625;
const float SULCO_BLOCO = 256.0;
const float SULCO_BORDA = 1.0;

vec2 ler_sulco(vec2 p, float lado) {
	float blocos = ceil(lado / (SULCO_BLOCO * SULCO_CELULA));
	vec2 q = p / SULCO_CELULA + blocos * SULCO_BLOCO * 0.5;
	vec2 b = clamp(floor(q / SULCO_BLOCO), vec2(0.0), vec2(blocos - 1.0));
	vec2 uv = (q - b * SULCO_BLOCO + SULCO_BORDA) / (SULCO_BLOCO + SULCO_BORDA * 2.0);
	return textureLod(sulcos, vec3(uv, b.y * blocos + b.x), 0.0).rg;
}
