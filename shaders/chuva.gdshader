shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled, shadows_disabled, depth_draw_never;
// Riscos de chuva numa caixa que acompanha a câmera e "dá a volta": nada roda na CPU.

#include "res://shaders/clima.gdshaderinc"

uniform sampler2D mapa_altura : filter_linear, repeat_disable;
uniform float lado_metros = 512.0;
uniform float lado_amostras = 2048.0;
uniform vec3 caixa = vec3(26.0, 14.0, 26.0);
uniform vec3 queda = vec3(1.4, -9.5, 0.6);
// Leva do mundo para a cabine: dentro dela não chove.
uniform mat4 cabine = mat4(1.0);
uniform vec3 cabine_meia = vec3(0.0);

varying float some;
varying vec2 lugar;

void vertex() {
	vec3 olho = INV_VIEW_MATRIX[3].xyz;
	vec3 semente = MODEL_MATRIX[3].xyz;
	vec3 v = queda * mix(0.85, 1.15, fract(semente.x * 7.31));
	v.xz *= vento;
	vec3 p = mod(semente + v * TIME - olho + caixa * 0.5, caixa) - caixa * 0.5 + olho;
	vec2 uv = (p.xz / (lado_metros / lado_amostras) + lado_amostras * 0.5) / lado_amostras;
	vec3 na_cabine = abs((cabine * vec4(p, 1.0)).xyz);
	bool dentro = all(lessThan(na_cabine, cabine_meia));
	float fora = p.y > textureLod(mapa_altura, uv, 0.0).r && !dentro ? 1.0 : 0.0;
	vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 d = normalize((VIEW_MATRIX * vec4(v, 0.0)).xyz);
	vec3 lado = normalize(cross(d, normalize(c)) + 1e-5);
	// O Vulkan vira o eixo Y: o sinal da projeção não interessa, só o tamanho.
	float lente = abs(PROJECTION_MATRIX[1][1]);
	float pixel = 2.0 * -c.z / (lente * VIEWPORT_SIZE.y);
	float larg = max(0.0032, pixel * 0.7);
	// Lente fechada aproxima a gota: o que some perto do olho some mais longe também.
	float perto = -c.z * 1.43 / lente;
	some = 0.0032 / larg * fora * smoothstep(0.4, 1.5, perto) * smoothstep(caixa.x * 0.5, caixa.x * 0.3, length(p.xz - olho.xz));
	VERTEX = c + (lado * VERTEX.x * larg * 2.0 - d * VERTEX.y * 0.42) * fora;
	NORMAL = normalize(-c);
	lugar = UV;
}

void fragment() {
	ALBEDO = vec3(0.80, 0.84, 0.88);
	// Gota desvia a luz de qualquer lado: brilha no farol e contra o céu.
	BACKLIGHT = vec3(0.7);
	ALPHA = some * 0.42 * smoothstep(0.0, 0.25, lugar.y) * smoothstep(1.0, 0.6, lugar.y);
}
