shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Copa das árvores: recorte por alfa, vento e luz atravessando a folha.

#include "res://shaders/comum.gdshaderinc"

uniform sampler2D folhas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float vento = 1.0;

varying float tom;

void vertex() {
	vec3 raiz = MODEL_MATRIX[3].xyz;
	tom = sorteio(raiz.xz);
	vec3 m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float rajada = nuvem_v(raiz.xz * 0.03 - vec2(TIME * 0.35, TIME * 0.12)) - 0.3;
	float alt = clamp(VERTEX.y / 9.0, 0.0, 1.2);
	VERTEX.xz += vec2(0.8, 0.4) * rajada * alt * alt * 0.55 * vento;
	VERTEX += NORMAL * sin(TIME * 2.3 + m.x * 1.7 + m.z * 1.3) * 0.045 * UV.y * vento;
}

void fragment() {
	vec4 t = texture(folhas, UV);
	float mip = max(length(dFdx(UV)), length(dFdy(UV))) * 1024.0;
	ALPHA = t.a * (1.0 + clamp(log2(max(mip, 1.0)), 0.0, 5.0) * 0.28);
	// Folha entre a lente e o caminhão atrapalha dirigir: desmancha perto da câmera.
	float perto = smoothstep(2.5, 5.5, -VERTEX.z);
	if (!IN_SHADOW_PASS && perto < 0.999) {
		if (sorteio(floor(FRAGCOORD.xy)) >= perto) {
			discard;
		}
	}
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(1024.0);
	vec3 cor = t.rgb * mix(vec3(0.75, 0.95, 0.6), vec3(1.25, 1.12, 0.75), tom);
	// COLOR.r = oclusão assada no gerador (miolo da copa escuro).
	cor *= mix(0.45, 1.15, COLOR.r);
	ALBEDO = cor;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	BACKLIGHT = cor * vec3(0.75, 0.85, 0.3);
}
