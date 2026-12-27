shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Toda superfície externa do caminhão: material base + barro que sobe conforme a sujeira.

#include "res://shaders/comum.gdshaderinc"

uniform vec3 cor : source_color = vec3(0.1);
uniform float rugosidade : hint_range(0.0, 1.0) = 0.4;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float verniz : hint_range(0.0, 1.0) = 0.0;
// 0 = liso, 1 = madeira (veio ao longo de Z)
uniform float veio : hint_range(0.0, 1.0) = 0.0;
uniform bool usa_textura = false;
uniform sampler2D textura : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float desgaste : hint_range(0.0, 1.0) = 0.15;
uniform vec3 cor_luz : source_color = vec3(0.0);
uniform float luz = 0.0;
// Altura (m) somada ao vértice: rodas e eixos têm origem no cubo.
uniform float altura_base = 0.0;
// 0 nas peças que giram: a sujeira não pode depender de um "embaixo" que roda junto.
uniform float peso_altura = 1.0;
uniform float barro_extra : hint_range(0.0, 1.0) = 0.0;
// 0 no veículo parado no pátio: a sujeira global é a do que está rodando.
uniform float acompanha : hint_range(0.0, 1.0) = 1.0;

global uniform float sujeira_caminhao;
global uniform float molhado_caminhao;

varying vec3 local;
varying vec3 normal_local;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	float sujo = mix(0.06, sujeira_caminhao, acompanha);
	float molhado = molhado_caminhao * acompanha;
	vec3 base = cor;
	float rug = rugosidade;
	float met = metal;
	float cc = verniz;
	if (usa_textura) {
		base = texture(textura, UV).rgb;
	}
	if (veio > 0.0) {
		vec2 q = abs(normal_local.y) > 0.6 ? local.xz : local.yz;
		float fibra = nuvem(vec2(q.x * 38.0, q.y * 1.7 + floor(q.x * 5.0) * 7.0));
		float mancha = nuvem(q * vec2(3.0, 0.8) + 9.0);
		base *= mix(1.0, mix(0.55, 1.35, fibra) * mix(0.75, 1.2, mancha), veio);
		rug = mix(rug, clamp(0.55 + 0.35 * fibra, 0.0, 1.0), veio);
	}
	// Uso: brilho irregular e tinta queimada de sol em cima.
	float gasto = nuvem3(local * 3.1);
	rug = clamp(rug + (gasto - 0.45) * 0.35 * desgaste * 2.0, 0.03, 1.0);
	base *= mix(1.0, 0.82 + 0.36 * gasto, desgaste);

	// Poeira vermelha fina assenta sempre um pouco; barro sobe de baixo com a sujeira.
	float h = local.y * peso_altura + altura_base;
	float grao = nuvem3(local * 7.0);
	float respingo = nuvem3(local * 21.0 + 4.0);
	float cima = clamp(normal_local.y, 0.0, 1.0);
	float poeira = clamp((0.16 + 0.55 * sujo) * smoothstep(2.4, 0.4, h) * (0.6 + 0.7 * grao)
		+ cima * 0.12 * grao, 0.0, 0.85);
	float alcance = mix(0.35, 2.7, sujo);
	float cobertura = smoothstep(0.62, 0.30, h / alcance * 0.55 + (1.0 - grao) * 0.35 + (1.0 - respingo) * 0.18);
	float gotas = smoothstep(0.70, 0.76, respingo + sujo * 0.16 - h * 0.05) * smoothstep(0.05, 0.4, sujo);
	float barro = clamp(max(cobertura * smoothstep(0.0, 0.25, sujo + barro_extra), gotas), 0.0, 1.0);

	vec3 cor_poeira = vec3(0.36, 0.165, 0.085);
	vec3 cor_barro = mix(vec3(0.155, 0.066, 0.034), vec3(0.23, 0.105, 0.055), grao);
	float seco = 1.0 - molhado;
	cor_barro *= mix(0.55, 1.15, seco);
	base = mix(base, cor_poeira, poeira * 0.55);
	rug = mix(rug, 0.8, poeira * 0.7);
	cc *= 1.0 - poeira * 0.6;
	base = mix(base, cor_barro, barro);
	rug = mix(rug, mix(0.28, 0.92, seco), barro);
	met *= 1.0 - max(barro, poeira * 0.5);
	cc *= 1.0 - barro;
	rug = mix(rug, rug * 0.6, molhado * (1.0 - barro) * 0.6);

	// Relevo do barro grosso
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	float alt = barro * (0.6 + 0.4 * respingo) * 0.004;
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(alt) * r1 + dFdy(alt) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);

	ALBEDO = base;
	ROUGHNESS = rug;
	METALLIC = met;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = cor_luz * luz * (1.0 - barro * 0.6);
}
