shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Samambaias, caetés e mudas do chão da mata. Somem ao longe encolhendo e deitam no rastro.
// Cor do vértice: R sombra, G altura (0 a 1).

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/sulcos.gdshaderinc"

uniform sampler2D folhas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D folhas_normal : filter_linear_mipmap, repeat_disable;
uniform float lado_metros = 512.0;
uniform float alcance = 50.0;
uniform vec3 caminhao = vec3(9999.0);

varying float tom;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	tom = sorteio(raiz.xz * 1.7);
	float d = distance(raiz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float tam = smoothstep(alcance, alcance * 0.72, d + tom * 6.0);
	tam *= 1.0 - smoothstep(0.1, 0.6, ler_sulco(raiz.xz, lado_metros).y) * 0.9;
	if (tam > 0.02) {
		VERTEX *= tam;
		float rajada = nuvem_v(raiz.xz * 0.05 - vec2(TIME * 0.45, TIME * 0.16));
		float f = COLOR.g * COLOR.g;
		vec3 leva = vec3(0.8, 0.0, 0.4) * (rajada - 0.25 + sin(TIME * 2.6 + tom * 40.0) * 0.12) * f * 0.16 * vento;
		vec2 foge = raiz.xz - caminhao.xz;
		float perto = smoothstep(3.0, 1.2, length(foge));
		leva += vec3(normalize(foge + 0.001).x, -0.8, normalize(foge + 0.001).y) * perto * f * 0.5;
		VERTEX += (vec4(leva, 0.0) * MODEL_MATRIX).xyz;
	} else {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 t = texture(folhas, UV);
	float mip = max(length(dFdx(UV)), length(dFdy(UV))) * 2048.0;
	ALPHA = t.a * (1.0 + clamp(log2(max(mip, 1.0)), 0.0, 5.0) * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(2048.0);
	if (fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= smoothstep(0.7, 2.2, -VERTEX.z)) {
		discard;
	}
	vec3 cor = t.rgb * mix(vec3(0.78, 0.86, 0.7), vec3(1.18, 1.10, 0.85), tom) * mix(0.35, 1.1, COLOR.r) * mix(1.0, 0.82, molhado);
	vec2 nm = texture(folhas_normal, UV).rg * 2.0 - 1.0;
	vec3 nv = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(nv + (TANGENT * nm.x + BINORMAL * nm.y) * 0.7);
	ALBEDO = cor;
	ROUGHNESS = mix(0.66, 0.28, molhado);
	SPECULAR = mix(0.18, 0.5, molhado);
	BACKLIGHT = cor * vec3(0.8, 0.9, 0.3) * COLOR.r;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.3;
}
