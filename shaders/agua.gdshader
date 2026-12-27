shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Rio barrento: refração, cor que fecha com a profundidade, ondulação e espuma na beira.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"

uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D profundidade : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 cor_rasa : source_color = vec3(0.36, 0.23, 0.12);
uniform vec3 cor_funda : source_color = vec3(0.16, 0.115, 0.06);
uniform vec2 corrente = vec2(0.05, 0.55);
uniform vec3 caminhao = vec3(9999.0);
uniform float agito = 0.0;

varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float onda(vec2 p) {
	vec2 q = p - corrente * TIME;
	float h = nuvem(q * 0.9 + 0.35 * nuvem(p * 0.4 - corrente * TIME * 0.4)) * 0.6;
	h += nuvem(q * 2.3 + vec2(TIME * 0.12, 0.0)) * 0.16;
	float d = distance(p, caminhao.xz);
	h += sin(d * 5.0 - TIME * 9.0) * exp(-d * 0.35) * agito * 0.35;
	return h;
}

void fragment() {
	vec2 p = mundo.xz;
	float e = 0.09;
	float h = onda(p);
	vec2 inclina = vec2(onda(p + vec2(e, 0.0)) - h, onda(p + vec2(0.0, e)) - h) / e * 0.075;
	if (chuva > 0.01) {
		inclina += gotas(p, TIME) * chuva * 0.22 * smoothstep(26.0, 10.0, -VERTEX.z);
	}
	// Ao longe a onda é menor que o pixel: achata e passa para a rugosidade, senão cintila.
	float longe = smoothstep(8.0, 70.0, -VERTEX.z);
	inclina *= mix(1.0, 0.18, longe);
	vec3 n = normalize(vec3(-inclina.x, 1.0, -inclina.y));

	vec2 uv = SCREEN_UV + n.xz * 0.045;
	float z = texture(profundidade, uv).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0);
	float fundo = -v.z / v.w + VERTEX.z;
	if (fundo < 0.0) {
		uv = SCREEN_UV;
	}
	z = texture(profundidade, SCREEN_UV).r;
	v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float reta = max(0.0, -v.z / v.w + VERTEX.z);
	fundo = max(fundo, 0.0);

	float turvo = 1.0 - exp(-fundo * 1.9);
	vec3 atras = textureLod(tela, uv, turvo * 2.5).rgb;
	vec3 agua = mix(cor_rasa, cor_funda, smoothstep(0.2, 2.2, fundo));
	float beira = (1.0 - longe) * smoothstep(0.16, 0.0, reta) * smoothstep(0.45, 0.62, nuvem(p * 6.0 - corrente * TIME * 1.6));
	float d = distance(p, caminhao.xz);
	float espuma = clamp(beira * 0.5 + agito * smoothstep(4.2, 1.4, d) * 0.65
		* smoothstep(0.46, 0.72, nuvem(p * 2.1 - corrente * TIME) * 0.45 + nuvem(p * 9.0 - corrente * TIME * 1.3) * 0.55), 0.0, 1.0);

	// O que se vê do fundo já vem iluminado da tela; só a cor da água recebe luz.
	ALBEDO = mix(agua * turvo, vec3(0.62, 0.55, 0.46), espuma);
	EMISSION = atras * (1.0 - turvo) * (1.0 - espuma) * vec3(0.92, 0.86, 0.78);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(mix(0.05, 0.16, longe), 0.6, espuma);
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.0, 0.04, reta);
}
