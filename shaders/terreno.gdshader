shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/sulcos.gdshaderinc"
#include "res://shaders/nivel_agua.gdshaderinc"

uniform sampler2D mapa_altura : filter_linear, repeat_disable;
uniform sampler2D mapa_controle : filter_linear, repeat_disable;
// R folhiço, G plantas baixas, B calçamento, A encharcado.
uniform sampler2D mapa_extra : filter_linear_mipmap, repeat_disable;
uniform float lado_metros = 256.0;
uniform float lado_amostras = 1024.0;
uniform vec2 centro;

// Cada piso: "cor" traz a altura no alfa; "det" traz normal (rg), rugosidade (b) e oclusão (a).
group_uniforms texturas;
uniform sampler2D terra_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terra_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pedra_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pedra_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asfalto_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asfalto_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grama_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grama_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhico_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D folhico_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D calcamento_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D calcamento_det : filter_linear_mipmap_anisotropic, repeat_enable;
group_uniforms aparencia;
uniform float umidade : hint_range(0.0, 1.0) = 0.35;
uniform float forca_normal : hint_range(0.0, 3.0) = 1.2;

varying vec3 mundo;

vec2 uv_mapa(vec2 p) {
	// Centro da amostra i em (i + 0,5) / N.
	return (p / (lado_metros / lado_amostras) + lado_amostras * 0.5) / lado_amostras;
}

float altura(vec2 p) {
	return textureLod(mapa_altura, uv_mapa(p), 0.0).r;
}

void vertex() {
	float c = UV.x;
	float borda = UV.y;
	vec2 origem = MODEL_MATRIX[3].xz;
	vec2 p = VERTEX.xz + origem;
	float d = max(abs(p.x - centro.x), abs(p.y - centro.y));
	// O foco pode estar a até 4 m do centro da malha: termina de fundir antes da borda.
	float fim = borda - 4.0 - 2.0 * c;
	float funde = clamp((d - fim * 0.6) / (fim * 0.4), 0.0, 1.0);
	vec2 impar = fract(VERTEX.xz / (2.0 * c)) * 2.0;
	p -= impar * c * funde;
	float limite = lado_metros * 0.5 - 0.25;
	p = clamp(p, vec2(-limite), vec2(limite));
	// A malha só tem vértices para um sulco perto do foco; mais longe sobra a normal.
	float h = altura(p) - ler_sulco(p, lado_metros).x * smoothstep(24.0, 17.0, d);
	// O anel mais grosso passa por baixo da emenda com o de dentro.
	if (c > 3.5) {
		h -= smoothstep(borda * 0.5 + 3.0 * c, borda * 0.5 - 0.5 * c, d) * 0.3 * c;
	}
	VERTEX = vec3(p.x - origem.x, h, p.y - origem.y);
	mundo = vec3(p.x, h, p.y);
	float e = max(lado_metros / lado_amostras, c * 0.5);
	NORMAL = normalize(vec3(altura(p - vec2(e, 0.0)) - altura(p + vec2(e, 0.0)), 2.0 * e,
		altura(p - vec2(0.0, e)) - altura(p + vec2(0.0, e))));
}

struct Piso {
	vec4 cor;
	vec4 det;
};

const mat2 GIRO = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));

// Duas leituras giradas, trocadas por ruído: some a repetição da textura. Fora da faixa de
// transição só uma delas é lida. Gradiente explícito porque a chamada fica dentro de if.
Piso ler(sampler2D t_cor, sampler2D t_det, vec2 uv, vec2 gx, vec2 gy, float troca) {
	Piso s;
	s.cor = vec4(0.0);
	s.det = vec4(0.0);
	if (troca < 0.999) {
		vec4 d = textureGrad(t_det, uv, gx, gy);
		s.cor = textureGrad(t_cor, uv, gx, gy) * (1.0 - troca);
		s.det = vec4(d.rg * 2.0 - 1.0, d.ba) * (1.0 - troca);
	}
	if (troca > 0.001) {
		vec2 uv2 = GIRO * uv * 0.73 + vec2(0.37, 0.11);
		vec2 gx2 = GIRO * gx * 0.73;
		vec2 gy2 = GIRO * gy * 0.73;
		vec4 d = textureGrad(t_det, uv2, gx2, gy2);
		s.cor += textureGrad(t_cor, uv2, gx2, gy2) * troca;
		// Desfaz a rotação da normal.
		s.det += vec4(transpose(GIRO) * (d.rg * 2.0 - 1.0), d.ba) * troca;
	}
	return s;
}

void fragment() {
	vec2 p = mundo.xz;
	float longe = distance(mundo, CAMERA_POSITION_WORLD);
	// Ao longe a rampa é medida em passo maior: sem isto o relevo miúdo cintila.
	float e = lado_metros / lado_amostras * max(1.0, longe / 140.0);
	vec3 n = normalize(vec3(altura(p - vec2(e, 0.0)) - altura(p + vec2(e, 0.0)), 2.0 * e,
		altura(p - vec2(0.0, e)) - altura(p + vec2(0.0, e))));
	vec4 ctrl = texture(mapa_controle, uv_mapa(p));
	vec4 extra = texture(mapa_extra, uv_mapa(p));
	vec2 sulco = longe < 90.0 ? ler_sulco(p, lado_metros) : vec2(0.0);
	float revirado = smoothstep(0.05, 0.75, sulco.y) * smoothstep(90.0, 60.0, longe);
	if (revirado > 0.001) {
		float es = SULCO_CELULA;
		vec2 rampa = vec2(ler_sulco(p + vec2(es, 0.0), lado_metros).x - ler_sulco(p - vec2(es, 0.0), lado_metros).x,
			ler_sulco(p + vec2(0.0, es), lado_metros).x - ler_sulco(p - vec2(0.0, es), lado_metros).x) / (2.0 * es);
		// Garra de pneu longe da câmera vira cintilação.
		n = normalize(n + vec3(rampa.x, 0.0, rampa.y) * smoothstep(55.0, 18.0, longe));
		// Rodou em cima: arranca o capim e mostra a terra.
		ctrl.a *= 1.0 - revirado * 0.92;
		ctrl.b *= 1.0 - revirado * 0.35;
		extra.r *= 1.0 - revirado * 0.92;
	}
	float macro = nuvem(p * 0.045);
	float medio = nuvem(p * 0.31 + 11.0);
	float troca = smoothstep(0.42, 0.52, nuvem(p * 0.17 + 5.0));
	vec2 gx = dFdx(p);
	vec2 gy = dFdy(p);

	float p_lama = smoothstep(0.02, 0.32, ctrl.g + (medio - 0.5) * 0.12);
	float p_terra = max(0.0, 1.0 - ctrl.r - ctrl.b - ctrl.a);
	// Debaixo da mata o chão é folha morta: toma o lugar da terra e de parte do capim.
	float p_folha = smoothstep(0.15, 0.75, extra.r + (medio - 0.5) * 0.5) * (1.0 - ctrl.r) * (1.0 - ctrl.b);
	// Nunca zero: a mistura divide pela soma.
	vec4 pesos = vec4(max(p_terra * (1.0 - p_folha), 0.011), ctrl.b, ctrl.r, ctrl.a * (1.0 - p_folha));
	bool pedras_da_rua = extra.b > 0.5;
	Piso terra;
	Piso lama;
	Piso asfalto;
	Piso grama;
	Piso pedra;
	terra.cor = vec4(0.0);
	terra.det = vec4(0.0);
	lama = terra;
	asfalto = terra;
	grama = terra;
	pedra = terra;
	if (pesos.x > 0.01 || pesos.z > 0.01) {
		terra = ler(terra_cor, terra_det, p / 2.6, gx / 2.6, gy / 2.6, troca);
	}
	if (p_lama > 0.01) {
		lama = ler(lama_cor, lama_det, p / 2.4, gx / 2.4, gy / 2.4, troca);
	}
	if (pesos.z > 0.01) {
		if (pedras_da_rua) {
			// Sem giro: calçamento é fileira assentada à mão.
			asfalto = ler(calcamento_cor, calcamento_det, p / 2.6, gx / 2.6, gy / 2.6, 0.0);
		} else {
			asfalto = ler(asfalto_cor, asfalto_det, p / 2.2, gx / 2.2, gy / 2.2, troca);
		}
	}
	if (pesos.w > 0.01) {
		grama = ler(grama_cor, grama_det, p / 2.2, gx / 2.2, gy / 2.2, troca);
	}
	if (pesos.y > 0.01) {
		// Em barranco projeta pelo lado mais inclinado, para a pedra não esticar.
		vec3 w = abs(n);
		vec2 uv_pedra = w.y > 0.72 ? p : (w.x > w.z ? mundo.zy : mundo.xy);
		vec2 gpx = w.y > 0.72 ? gx : (w.x > w.z ? dFdx(mundo.zy) : dFdx(mundo.xy));
		vec2 gpy = w.y > 0.72 ? gy : (w.x > w.z ? dFdy(mundo.zy) : dFdy(mundo.xy));
		pedra = ler(pedra_cor, pedra_det, uv_pedra / 3.0, gpx / 3.0, gpy / 3.0, troca);
	}

	// Mistura pela altura do material: o cascalho aparece entre a lama, não em degradê.
	vec4 alturas = vec4(terra.cor.a, pedra.cor.a, asfalto.cor.a, grama.cor.a);
	vec4 v = pesos * (0.35 + alturas) + pesos * 0.4;
	float teto = max(max(v.x, v.y), max(v.z, v.w));
	v = max(v - teto + 0.22, 0.0) * step(0.001, pesos);
	v /= dot(v, vec4(1.0));

	vec3 cor = terra.cor.rgb * v.x + pedra.cor.rgb * v.y + asfalto.cor.rgb * v.z + grama.cor.rgb * v.w;
	vec4 det = terra.det * v.x + pedra.det * v.y + asfalto.det * v.z + grama.det * v.w;
	float relevo = dot(alturas, v);
	if (p_folha > 0.01) {
		Piso folha = ler(folhico_cor, folhico_det, p / 1.7, gx / 1.7, gy / 1.7, troca);
		float f = smoothstep(0.2, 0.7, p_folha * 1.25 + (folha.cor.a - relevo) * 0.35 - 0.1);
		cor = mix(cor, folha.cor.rgb, f);
		det = mix(det, folha.det, f);
		relevo = mix(relevo, folha.cor.a, f);
	}
	// Terra vermelha suja a beira do asfalto e o pé do capim.
	cor = mix(cor, terra.cor.rgb * 0.85, v.z * smoothstep(0.52, 0.72, macro * 0.6 + medio * 0.45) * 0.75);

	float m = smoothstep(0.25, 0.75, p_lama * 1.35 - relevo * 0.35);
	cor = mix(cor, lama.cor.rgb, m);
	det = mix(det, lama.det, m);
	relevo = mix(relevo, lama.cor.a, m);

	cor *= mix(0.78, 1.18, macro) * mix(0.93, 1.07, medio);

	// Umidade: escurece e alisa. Junto da água e na lama, encharca.
	float beira = smoothstep(0.55, 0.0, mundo.y - agua_em(p));
	float umido = clamp(mix(umidade, 1.0, molhado * 0.8) * (0.35 + 0.9 * (1.0 - relevo)) + extra.a * 0.45 + beira + m * 0.75 + revirado * mix(0.22, 0.5, m), 0.0, 1.0) * (1.0 - v.w * 0.5);
	cor *= mix(1.0, 0.52, umido * (1.0 - v.z * 0.4));
	// Fundo do sulco na sombra e encharcado; a crista empurrada seca e clareia.
	cor *= mix(1.0, sulco.x > 0.0 ? 0.66 : 1.15, revirado * smoothstep(0.004, 0.05, abs(sulco.x)));
	float rug = clamp(mix(det.b, det.b * 0.38, umido), 0.05, 1.0);

	// Água parada nos pontos baixos da lama.
	float fundo = 1.0 - relevo;
	float poca = m * smoothstep(0.61, 0.76, fundo * 0.62 + nuvem(p * 0.55 + 3.0) * 0.62 + (ctrl.g - 0.3) * 0.18)
		* smoothstep(0.93, 0.985, n.y);
	// Chovendo, a pista empoça nas baixadas mesmo fora do atoleiro; o que está em rampa escorre.
	float junta = smoothstep(0.60, 0.80, nuvem(p * 0.23 + 1.7) * 0.75 + fundo * 0.35 + molhado * 0.14)
		* smoothstep(0.35, 0.95, molhado) * smoothstep(0.985, 0.998, n.y) * (1.0 - v.w) * (1.0 - p_folha);
	poca = max(poca, junta * 0.95);
	// O sulco fundo junta água: é o ponto mais baixo do atoleiro.
	poca = max(poca, m * revirado * smoothstep(0.075, 0.125, sulco.x + (nuvem(p * 1.7) - 0.5) * 0.07));
	// Barro recém-aberto é liso e sem grão.
	det.rg *= 1.0 - revirado * m * 0.45;
	rug *= 1.0 - revirado * m * 0.35;
	vec2 nd = det.rg * forca_normal * (1.0 - poca * 0.96);
	rug = mix(rug, 0.03, poca);
	cor = mix(cor, cor * 0.45 + vec3(0.012, 0.006, 0.003), poca);

	vec3 tx = normalize(vec3(n.y, -n.x, 0.0));
	vec3 tz = normalize(cross(tx, n));
	vec3 nn = normalize(mix(n, vec3(0.0, 1.0, 0.0), poca * 0.85) + tx * nd.x + tz * -nd.y);
	if (chuva > 0.01 && longe < 28.0) {
		vec2 g = gotas(p, TIME) * chuva * smoothstep(28.0, 14.0, longe) * mix(0.05, 0.30, poca) * step(0.5, umido + poca);
		nn = normalize(nn + vec3(g.x, 0.0, g.y));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ALBEDO = cor;
	ROUGHNESS = rug;
	SPECULAR = mix(0.45, 0.6, poca);
	AO = mix(det.a, 1.0, poca);
	AO_LIGHT_AFFECT = 0.25;
}
