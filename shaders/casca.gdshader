shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Tronco e galhos, com limo do lado da sombra e escorrido de chuva.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/lod.gdshaderinc"

uniform sampler2D casca_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D casca_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tinta : source_color = vec3(1.0);
uniform float limo : hint_range(0.0, 1.0) = 0.7;

varying vec3 lugar;
varying float do_chao;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	lod = lod_faixa(raiz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	do_chao = VERTEX.y;
	if (lod.x > 0.0 && lod.y < 1.0) {
		// O modelo escaneado nasce reto do chão: alarga o pé em sapopemas.
		float volta = atan(NORMAL.z, NORMAL.x);
		VERTEX.xz += normalize(NORMAL.xz + 1e-4) * exp(-max(VERTEX.y, 0.0) * 3.2) * (0.15 + 0.09 * sin(volta * 4.0 + raiz.x));
		float rajada = nuvem_v(raiz.xz * 0.03 - vec2(TIME * 0.35, TIME * 0.12)) - 0.3;
		float alt = clamp(VERTEX.y / 13.0, 0.0, 1.3);
		VERTEX += (vec4(vec3(0.8, 0.0, 0.4) * rajada * alt * alt * 0.75 * vento, 0.0) * MODEL_MATRIX).xyz;
		lugar = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		VERTEX = vec3(0.0);
		lugar = raiz;
	}
}

void fragment() {
	float s = lod_sorteio(FRAGCOORD.xy);
	if (s >= lod.x || s < lod.y) {
		discard;
	}
	vec4 det = texture(casca_det, UV);
	vec3 cor = texture(casca_cor, UV).rgb * tinta * mix(0.8, 1.12, nuvem(lugar.xy * 0.6 + lugar.z));
	vec3 nm = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float verde = smoothstep(0.42, 0.68, nuvem(lugar.xz * 0.9 + lugar.y * 0.35) + nm.z * -0.12 + nm.y * 0.15) * limo;
	cor = mix(cor, vec3(0.10, 0.14, 0.035) * (0.6 + dot(cor, vec3(1.2))), verde * 0.62);
	ALBEDO = cor * mix(1.0, 0.55, molhado) * mix(0.55, 1.0, COLOR.r);
	// Terra respingada no pé.
	float barro = smoothstep(0.75, 0.10, do_chao + (nuvem(lugar.xz * 5.0 + lugar.y * 4.0) - 0.5) * 0.6);
	ALBEDO = mix(ALBEDO, vec3(0.16, 0.075, 0.042) * mix(1.0, 0.6, molhado), barro * 0.75);
	vec2 n = (det.rg * 2.0 - 1.0) * 1.3;
	NORMAL = normalize(NORMAL + TANGENT * n.x + BINORMAL * n.y);
	ROUGHNESS = mix(mix(det.b, 1.0, 0.35), 0.38, molhado * 0.8);
	SPECULAR = 0.3;
	AO = det.a * mix(0.5, 1.0, COLOR.r) * mix(0.45, 1.0, smoothstep(0.0, 0.5, do_chao));
}
