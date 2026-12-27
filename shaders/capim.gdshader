shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, diffuse_burley, specular_schlick_ggx;
// Capim em volta da câmera. As touceiras ficam numa janela que "dá a volta": nada é
// recalculado na CPU quando o caminhão anda.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/sulcos.gdshaderinc"

uniform sampler2D mapa_altura : filter_linear, repeat_disable;
uniform sampler2D mapa_controle : filter_linear, repeat_disable;
uniform float lado_metros = 256.0;
uniform float lado_amostras = 1024.0;
uniform float janela = 70.0;
uniform vec2 centro;
uniform vec3 cor_base : source_color = vec3(0.18, 0.24, 0.065);
uniform vec3 cor_ponta : source_color = vec3(0.33, 0.43, 0.14);
uniform vec3 cor_seca : source_color = vec3(0.52, 0.45, 0.22);
uniform vec3 caminhao = vec3(9999.0);

varying float subida;
varying float seco;
varying float tom;

vec2 uv_mapa(vec2 p) {
	return (p / (lado_metros / lado_amostras) + lado_amostras * 0.5) / lado_amostras;
}

void vertex() {
	vec2 semente = MODEL_MATRIX[3].xz;
	vec2 p = centro + mod(semente - centro + janela * 0.5, janela) - janela * 0.5;
	float grama = textureLod(mapa_controle, uv_mapa(p), 0.0).a;
	float d = distance(p, centro);
	float some = smoothstep(janela * 0.5, janela * 0.36, d);
	float r = sorteio(semente);
	float ralo = nuvem_v(p * 0.16 + 9.0);
	float tam = smoothstep(0.25, 0.7, grama) * some * mix(0.45, 1.25, r) * smoothstep(0.22, 0.6, ralo + r * 0.25);
	float dentro = step(max(abs(p.x), abs(p.y)), lado_metros * 0.5 - 1.0);
	tam *= dentro;
	vec2 sulco = ler_sulco(p, lado_metros);
	tam *= 1.0 - smoothstep(0.15, 0.7, sulco.y) * 0.93;
	// Lâmina colada na lente tapa a tela.
	tam *= smoothstep(0.7, 1.8, distance(p, CAMERA_POSITION_WORLD.xz));
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * tam;
	subida = UV.y;
	float f = subida * subida;
	float rajada = nuvem_v(p * 0.07 - vec2(TIME * 0.55, TIME * 0.2));
	float treme = sin(TIME * 3.1 + semente.x * 3.0 + v.x * 6.0) * 0.12;
	v.xz += vec2(0.9, 0.35) * (rajada * 0.75 - 0.2 + treme) * f * 0.34 * vento * tam;
	// Deita com a passagem do caminhão.
	vec2 foge = p - caminhao.xz;
	float perto = smoothstep(2.6, 1.0, length(foge));
	v.xz += normalize(foge + 0.001) * perto * f * 0.4;
	v.y *= 1.0 - perto * 0.65;
	float h = textureLod(mapa_altura, uv_mapa(p + v.xz * 0.4), 0.0).r;
	vec3 mundo = vec3(p.x + v.x, h - sulco.x + v.y - 0.02, p.y + v.z);
	VERTEX = (VIEW_MATRIX * vec4(mundo, 1.0)).xyz;
	// Normal puxada para cima: o capim recebe luz como o chão, sem ficar listrado.
	vec3 nw = normalize(mat3(MODEL_MATRIX) * NORMAL * 0.35 + vec3(0.0, 1.0, 0.0));
	NORMAL = (VIEW_MATRIX * vec4(nw, 0.0)).xyz;
	seco = smoothstep(0.5, 0.85, nuvem_v(p * 0.09) * 0.7 + r * 0.35) * 0.8;
	tom = mix(0.75, 1.2, sorteio(semente + 3.0));
}

void fragment() {
	// O motor vira a normal no verso da lâmina; aqui os dois lados recebem a luz do chão.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 cor = mix(cor_base, mix(cor_ponta, cor_seca, seco), subida) * tom;
	cor *= mix(1.0, 0.80, molhado);
	ALBEDO = cor;
	ROUGHNESS = mix(0.75, 0.42, molhado);
	SPECULAR = mix(0.12, 0.3, molhado);
	BACKLIGHT = cor * 0.22;
	AO = mix(0.6, 1.0, subida);
	AO_LIGHT_AFFECT = 0.5;
}
