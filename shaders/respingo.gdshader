shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled, shadows_disabled, depth_draw_never;
// Coroa de gota batendo no chão ou na água, sorteada de novo a cada ciclo.

uniform sampler2D mapa_altura : filter_linear, repeat_disable;
uniform float lado_metros = 512.0;
uniform float lado_amostras = 2048.0;
#include "res://shaders/nivel_agua.gdshaderinc"
uniform float janela = 18.0;

varying float idade;
varying float some;

float s1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 olho = INV_VIEW_MATRIX[3].xyz;
	vec2 semente = MODEL_MATRIX[3].xz;
	float t = TIME * 3.4 + s1(semente);
	float ciclo = floor(t);
	idade = fract(t);
	vec2 alvo = semente + vec2(s1(semente + ciclo), s1(semente.yx - ciclo)) * janela;
	vec2 centro = olho.xz - INV_VIEW_MATRIX[2].xz * janela * 0.3;
	vec2 p = mod(alvo - centro + janela * 0.5, janela) - janela * 0.5 + centro;
	vec2 uv = (p / (lado_metros / lado_amostras) + lado_amostras * 0.5) / lado_amostras;
	float h = max(textureLod(mapa_altura, uv, 0.0).r, nivel_agua);
	vec3 c = (VIEW_MATRIX * vec4(p.x, h, p.y, 1.0)).xyz;
	float tam = mix(0.014, 0.046, idade) * mix(0.6, 1.3, s1(semente + 3.0));
	vec3 cima = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	VERTEX = c + vec3(1.0, 0.0, 0.0) * VERTEX.x * tam * 2.0 + cima * (VERTEX.y + 0.5) * tam * 1.3;
	// De muito perto (ou com a lente fechada) a coroa vira desenho: some antes.
	some = mix(0.25, 1.0, smoothstep(0.8, 3.2, -c.z * 1.43 / abs(PROJECTION_MATRIX[1][1])));
	NORMAL = normalize(-c + cima * 0.5);
}

void fragment() {
	vec2 q = vec2(abs(UV.x - 0.5) * 2.0, 1.0 - UV.y);
	// Arco da coroa com três pontas.
	float arco = smoothstep(0.22, 0.0, abs(q.y - q.x * q.x * 0.9 - 0.06));
	float ponta = smoothstep(0.15, 0.0, abs(fract(UV.x * 3.0) - 0.5) - 0.12) * step(q.y, q.x * 0.9 + 0.25);
	ALBEDO = vec3(0.80, 0.80, 0.78);
	BACKLIGHT = vec3(0.6);
	ALPHA = max(arco, ponta * 0.5) * (1.0 - idade) * 0.38 * some;
}
