shader_type sky;
// Céu de dia úmido: azul lavado, nuvens carregadas e clarão em volta do sol.

#include "res://shaders/comum.gdshaderinc"

uniform vec3 zenite : source_color = vec3(0.16, 0.31, 0.52);
uniform vec3 linha : source_color = vec3(0.70, 0.74, 0.74);
uniform vec3 chao : source_color = vec3(0.20, 0.15, 0.10);
uniform float carregado : hint_range(0.0, 1.0) = 0.0;
uniform float clarao = 0.0;
uniform float cobertura : hint_range(0.0, 1.0) = 0.52;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float baixo = LIGHT0_ENABLED ? clamp(1.0 - LIGHT0_DIRECTION.y * 2.4, 0.0, 1.0) : 0.0;
	vec3 sol = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(1.0);
	vec3 cor = mix(linha, zenite, pow(h, 0.42));
	cor = mix(cor, cor * sol * 1.15, baixo * 0.75 * exp(-h * 2.5));
	float c = LIGHT0_ENABLED ? max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0) : 0.0;
	cor += sol * (pow(c, 6.0) * 0.16 + pow(c, 48.0) * 0.45) * mix(0.6, 1.2, baixo);
	if (EYEDIR.y > 0.005) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.14);
		float n = nuvem(p * 0.95 + 3.0) * 0.72 + nuvem(p * 3.4 + 1.0) * 0.28;
		float n2 = nuvem((p + LIGHT0_DIRECTION.xz * 0.16) * 0.95 + 3.0) * 0.72 + nuvem((p + LIGHT0_DIRECTION.xz * 0.16) * 3.4 + 1.0) * 0.28;
		float d = smoothstep(1.0 - cobertura - 0.06, 1.0 - cobertura + 0.24, n);
		float luz = clamp(0.62 + (n - n2) * 3.4, 0.25, 1.25);
		vec3 nuv = mix(vec3(0.40, 0.44, 0.49), vec3(1.02, 0.99, 0.95) * mix(vec3(1.0), sol, 0.65), luz);
		nuv *= mix(1.0, 0.72, d * 0.6);
		nuv += sol * pow(c, 10.0) * 0.35 * (1.0 - d);
		cor = mix(cor, nuv, d * smoothstep(0.02, 0.24, EYEDIR.y));
	}
	// Tempo fechado: tudo vira nuvem de chuva, mais clara no horizonte.
	float manto = nuvem(EYEDIR.xz / (h + 0.25) * 0.6 + TIME * 0.004);
	vec3 cinza = mix(vec3(0.56, 0.60, 0.64), vec3(0.34, 0.37, 0.41), pow(h, 0.5)) * mix(0.75, 1.25, manto);
	cor = mix(cor, cinza * mix(vec3(1.0), sol, 0.35), carregado);
	cor += vec3(0.75, 0.82, 1.0) * clarao * (0.3 + manto);
	if (!AT_CUBEMAP_PASS && LIGHT0_ENABLED) {
		cor += LIGHT0_COLOR * LIGHT0_ENERGY * smoothstep(0.99985, 0.99996, dot(EYEDIR, LIGHT0_DIRECTION)) * 14.0 * (1.0 - carregado);
	}
	COLOR = EYEDIR.y < 0.0 ? mix(cor, chao, smoothstep(0.0, -0.12, EYEDIR.y)) : cor;
}
