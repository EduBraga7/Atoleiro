shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Construções: textura escaneada projetada por três lados, tinta por peça, barro no pé, limo e
// escorrido de chuva. Cor do vértice = tinta; alfa 0 = parede, que usa a cor da casa.

#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/clima.gdshaderinc"

uniform sampler2D mapa_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mapa_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 0.6;
uniform vec3 tinta : source_color = vec3(1.0);
// 1 = da textura só fica o claro e escuro: a cor é toda da tinta.
uniform float pintado : hint_range(0.0, 1.0) = 0.0;
uniform float gasto : hint_range(0.0, 1.0) = 0.0;
uniform float forca_normal = 0.9;
uniform float barro : hint_range(0.0, 1.0) = 1.0;
uniform float limo : hint_range(0.0, 1.0) = 0.3;
uniform float metal = 0.0;
uniform bool telhas = false;
instance uniform vec3 parede : source_color = vec3(0.86, 0.84, 0.78);

varying vec3 local;
varying vec3 normal_local;
varying vec3 mundo;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(normal_local);
	vec3 w = pow(abs(n), vec3(6.0));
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

	vec3 pinta = COLOR.a < 0.5 ? parede : COLOR.rgb;
	float claro = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	float grande = nuvem(mundo.xz * 0.7 + mundo.y * 0.9);
	float medio = nuvem(mundo.zx * 2.6 + mundo.y * 2.1 + 5.0);
	vec3 cor = c.rgb * pinta * tinta;
	vec3 tinta_nova = pinta * tinta * mix(0.72, 1.12, smoothstep(0.05, 0.75, claro));
	// Tinta gasta deixa ver o material de baixo.
	float falha = gasto * smoothstep(0.60, 0.72, medio * 0.75 + (1.0 - c.a) * 0.35);
	cor = mix(cor, mix(tinta_nova, c.rgb * tinta * 0.9, falha), pintado);
	if (telhas) {
		vec2 peca = floor(UV) + floor(MODEL_MATRIX[3].xz);
		float t = sorteio(peca);
		cor *= mix(vec3(0.58, 0.52, 0.50), vec3(1.28, 1.14, 1.0), t);
		// Telha velha escurece em mancha e cria limo.
		float velho = smoothstep(0.45, 0.75, grande * 0.7 + t * 0.35);
		cor = mix(cor, vec3(0.085, 0.070, 0.055), velho * 0.62);
	}
	cor *= mix(0.84, 1.08, grande);
	float verde = limo * smoothstep(0.50, 0.72, medio * 0.6 + grande * 0.5 + max(n.y, 0.0) * 0.12);
	cor = mix(cor, vec3(0.10, 0.12, 0.045), verde * 0.6);
	// Escorrido escuro que desce dos beirais e peitoris.
	float escorre = (1.0 - abs(n.y)) * smoothstep(0.58, 0.80, nuvem(vec2(dot(local.xz, vec2(1.0, 1.3)) * 3.2, mundo.y * 0.22))) * (1.0 - metal);
	cor *= 1.0 - escorre * 0.28;
	// Respingo de terra vermelha: a assinatura de casa em estrada de chão.
	float pe = barro * smoothstep(0.95, 0.05, local.y + (medio - 0.5) * 0.9 + (grande - 0.5) * 0.5) * (1.0 - max(n.y, 0.0) * 0.4);
	cor = mix(cor, vec3(0.27, 0.105, 0.052), pe * 0.78);
	float molha = molhado * mix(0.25, 1.0, max(max(n.y, 0.0), 1.0 - smoothstep(0.0, 2.2, local.y)));
	ALBEDO = cor * mix(1.0, 0.60, molha);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(nn, 0.0)).xyz);
	ROUGHNESS = clamp(mix(mix(det.b, 0.55, pintado * (1.0 - falha) * 0.5), 0.22, molha * 0.8), 0.1, 1.0);
	METALLIC = metal * (1.0 - pe) * 0.7;
	AO = det.a;
	SPECULAR = 0.4;
}
