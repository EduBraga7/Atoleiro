shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, skip_vertex_transform;
// Árvore distante: uma placa virada para a câmera que mostra a foto do lado certo (8 lados).

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"
#include "res://shaders/lod.gdshaderinc"

uniform sampler2D fotos : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fotos_normal : filter_linear_mipmap, repeat_disable;
uniform float linha = 0.0;
uniform float quadro = 16.0;

varying float tom;
varying flat float vista;
varying vec3 v_lado;
varying vec3 v_frente;
varying float subida;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	vec3 olho = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 pos = raiz;
	tom = sorteio(raiz.xz);
	subida = 1.0 - UV.y;
	lod = lod_faixa(raiz, olho);
	if (lod.x > 0.0 && lod.y < 1.0) {
		vec3 dir = normalize(vec3(olho.x - raiz.x, 0.0, olho.z - raiz.z));
		vec3 lado = vec3(dir.z, 0.0, -dir.x);
		float esc = length(MODEL_MATRIX[1].xyz);
		vec3 local = vec3(dot(MODEL_MATRIX[0].xyz, dir), 0.0, dot(MODEL_MATRIX[2].xyz, dir));
		vista = floor(mod(atan(local.x, local.z) / TAU * 8.0 + tom * 0.6 + 0.2, 8.0));
		float rajada = nuvem_v(raiz.xz * 0.03 - vec2(TIME * 0.35, TIME * 0.12)) - 0.3;
		pos += (lado * (UV.x - 0.5) + vec3(0.0, subida, 0.0)) * quadro * esc;
		pos += vec3(0.8, 0.0, 0.4) * rajada * subida * subida * 0.6 * vento;
		v_lado = (VIEW_MATRIX * vec4(lado, 0.0)).xyz;
		v_frente = (VIEW_MATRIX * vec4(dir, 0.0)).xyz;
	}
	VERTEX = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	NORMAL = v_frente;
}

void fragment() {
	float s = lod_sorteio(FRAGCOORD.xy);
	if (s >= lod.x || s < lod.y) {
		discard;
	}
	vec2 uv = (vec2(vista, linha) + clamp(UV, 0.004, 0.996)) / 8.0;
	vec4 t = texture(fotos, uv);
	float mip = max(length(dFdx(UV)), length(dFdy(UV))) * 256.0;
	ALPHA = t.a * (1.0 + clamp(log2(max(mip, 1.0)), 0.0, 4.0) * 0.38);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 n = texture(fotos_normal, uv).rgb * 2.0 - 1.0;
	vec3 cima = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(v_lado * n.x + cima * n.y + v_frente * max(n.z, 0.05));
	vec3 cor = t.rgb * mix(vec3(0.80, 0.95, 0.72), vec3(1.22, 1.10, 0.86), tom);
	cor *= mix(1.0, 0.80, molhado);
	ALBEDO = cor;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	BACKLIGHT = cor * vec3(0.55, 0.6, 0.2);
	AO = mix(0.45, 1.0, smoothstep(0.1, 0.8, subida));
	AO_LIGHT_AFFECT = 0.2;
}
