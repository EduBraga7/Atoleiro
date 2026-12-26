shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Carga e concreto: textura escaneada projetada por três lados, presa ao objeto (que se move).

#include "res://shaders/comum.gdshaderinc"

uniform sampler2D mapa_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mapa_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 1.5;
uniform vec3 tinta : source_color = vec3(1.0);
uniform float forca_normal = 0.8;
// Variação de cor entre peças coladas (telhas): muda a cada tantos metros.
uniform float variacao = 0.0;
uniform float barro_pe = 0.0;

varying vec3 local;
varying vec3 normal_local;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	vec3 n = normalize(normal_local);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 ux = local.zy * escala;
	vec2 uy = local.xz * escala;
	vec2 uz = local.xy * escala;
	vec4 c = texture(mapa_cor, ux) * w.x + texture(mapa_cor, uy) * w.y + texture(mapa_cor, uz) * w.z;
	vec4 dx = texture(mapa_det, ux);
	vec4 dy = texture(mapa_det, uy);
	vec4 dz = texture(mapa_det, uz);
	vec4 det = dx * w.x + dy * w.y + dz * w.z;
	vec3 nn = n;
	nn += forca_normal * vec3(0.0, 1.0 - dx.g * 2.0, dx.r * 2.0 - 1.0) * w.x;
	nn += forca_normal * vec3(dy.r * 2.0 - 1.0, 0.0, 1.0 - dy.g * 2.0) * w.y;
	nn += forca_normal * vec3(dz.r * 2.0 - 1.0, 1.0 - dz.g * 2.0, 0.0) * w.z;
	vec3 cor = c.rgb * tinta;
	float mancha = nuvem3(local * 2.3);
	cor *= mix(0.82, 1.14, mancha);
	if (variacao > 0.0) {
		float peca = sorteio(floor(vec2(local.z * 25.3, local.x * 4.9 + floor(local.y * 2.5) * 7.0)));
		cor *= mix(vec3(1.0), mix(vec3(0.62, 0.58, 0.56), vec3(1.22, 1.12, 1.0), peca), variacao);
	}
	float barro = barro_pe * smoothstep(0.24, -0.02, local.y + (nuvem3(local * 6.0) - 0.5) * 0.35);
	cor = mix(cor, vec3(0.20, 0.088, 0.046), barro);
	ALBEDO = cor;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = clamp(det.b, 0.35, 1.0);
	AO = det.a;
	SPECULAR = 0.35;
}
