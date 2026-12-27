shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Pedra solta: projeção por três lados, líquen e terra vermelha acumulada no pé.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"

uniform sampler2D pedra_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pedra_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 0.42;
uniform float umidade : hint_range(0.0, 1.0) = 0.35;

varying vec3 mundo;
varying vec3 nmundo;
varying float altura_local;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nmundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
	altura_local = mundo.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec3 n = normalize(nmundo);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec2 ux = mundo.zy * escala;
	vec2 uy = mundo.xz * escala;
	vec2 uz = mundo.xy * escala;
	vec4 c = texture(pedra_cor, ux) * w.x + texture(pedra_cor, uy) * w.y + texture(pedra_cor, uz) * w.z;
	vec4 dx = texture(pedra_det, ux);
	vec4 dy = texture(pedra_det, uy);
	vec4 dz = texture(pedra_det, uz);
	vec3 nn = n;
	nn += vec3(0.0, 1.0 - dx.g * 2.0, dx.r * 2.0 - 1.0) * w.x;
	nn += vec3(dy.r * 2.0 - 1.0, 0.0, 1.0 - dy.g * 2.0) * w.y;
	nn += vec3(dz.r * 2.0 - 1.0, 1.0 - dz.g * 2.0, 0.0) * w.z;
	nn = normalize(nn);
	vec4 det = dx * w.x + dy * w.y + dz * w.z;
	float r = nuvem3(mundo * 1.3);
	vec3 cor = c.rgb * mix(0.75, 1.15, r);
	float liquen = smoothstep(0.55, 0.68, nuvem3(mundo * 2.4 + 9.0)) * smoothstep(0.1, 0.7, nn.y);
	cor = mix(cor, vec3(0.20, 0.23, 0.12), liquen * 0.55);
	float terra = smoothstep(0.30, 0.0, altura_local + (r - 0.5) * 0.35);
	cor = mix(cor, vec3(0.23, 0.10, 0.052), terra * 0.8);
	float m = mix(umidade, 1.0, molhado * 0.85) * (0.5 + 0.5 * (1.0 - c.a));
	ALBEDO = cor * mix(1.0, 0.62, m);
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = clamp(mix(det.b, det.b * 0.45, m), 0.08, 1.0);
	AO = det.a;
	SPECULAR = 0.45;
}
