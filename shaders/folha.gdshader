shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Copa das árvores: galhos escaneados em cartões curvos, com vento e luz atravessando a folha.
// Cor do vértice: R sombra da copa, G sorte do cartão, B quanto balança.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/lod.gdshaderinc"

uniform sampler2D folhas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D folhas_normal : filter_linear_mipmap, repeat_disable;

varying float tom;
varying float sorte;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	tom = sorteio(raiz.xz);
	sorte = COLOR.g;
	lod = lod_faixa(raiz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (lod.x > 0.0 && lod.y < 1.0) {
		vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float rajada = nuvem_v(raiz.xz * 0.03 - vec2(TIME * 0.35, TIME * 0.12)) - 0.3;
		float alt = clamp(VERTEX.y / 13.0, 0.0, 1.3);
		vec3 leva = vec3(0.8, 0.0, 0.4) * rajada * alt * alt * 0.75 * vento;
		// Cada cartão tem seu ritmo; folha solta na ponta treme mais.
		float t = TIME * (1.5 + COLOR.g * 0.9) + COLOR.g * 31.0;
		leva += vec3(sin(t + m.y), cos(t * 1.3) * 0.7, sin(t * 0.8 + m.x)) * 0.07 * COLOR.b * vento * (0.4 + max(rajada, 0.0) * 2.0);
		VERTEX += (vec4(leva, 0.0) * MODEL_MATRIX).xyz;
	} else {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float n = lod_sorteio(FRAGCOORD.xy);
	if (n >= lod.x || n < lod.y) {
		discard;
	}
	vec4 t = texture(folhas, UV);
	float mip = max(length(dFdx(UV)), length(dFdy(UV))) * 2048.0;
	ALPHA = t.a * (1.0 + clamp(log2(max(mip, 1.0)), 0.0, 5.0) * 0.17);
	// Folha entre a lente e o caminhão atrapalha dirigir: desmancha perto da câmera.
	if (!IN_SHADOW_PASS && n >= smoothstep(2.5, 6.0, -VERTEX.z)) {
		discard;
	}
	if (!IN_SHADOW_PASS) {
		// Cartão visto de quina vira um caco sem folha: some antes disso.
		vec3 plano = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		ALPHA *= smoothstep(0.10, 0.42, abs(dot(plano, normalize(VERTEX))));
	}
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(2048.0);
	vec3 cor = t.rgb * mix(vec3(0.80, 0.95, 0.72), vec3(1.22, 1.10, 0.86), tom) * mix(0.86, 1.14, sorte);
	cor *= mix(0.52, 1.12, COLOR.r) * mix(1.0, 0.80, molhado);
	vec2 nm = texture(folhas_normal, UV).rg * 2.0 - 1.0;
	// Normal de volume: a copa recebe luz como uma massa, igual dos dois lados do cartão.
	vec3 nv = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(nv + (TANGENT * nm.x + BINORMAL * nm.y) * 0.65);
	ALBEDO = cor;
	ROUGHNESS = mix(0.58, 0.30, molhado);
	SPECULAR = mix(0.28, 0.5, molhado);
	BACKLIGHT = cor * vec3(0.95, 1.0, 0.35) * COLOR.r;
	AO = mix(0.5, 1.0, COLOR.r);
	AO_LIGHT_AFFECT = 0.25;
}
