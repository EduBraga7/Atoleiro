shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Vidraça e lâmpada: de dia refletem, no escuro acendem. Nem toda janela tem gente em casa.

#include "res://shaders/comum.gdshaderinc"

global uniform float noite;
uniform vec3 quente : source_color = vec3(1.0, 0.62, 0.26);
uniform float forca = 2.2;
uniform bool lampada = false;
instance uniform float acesa = 1.0;

varying vec3 local;
varying vec3 normal_local;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	float liga = smoothstep(0.25, 0.7, noite) * acesa;
	if (lampada) {
		ALBEDO = vec3(0.85, 0.82, 0.74);
		ROUGHNESS = 0.3;
		EMISSION = quente * liga * forca * 5.0;
	} else {
		vec2 janela = floor(local.xz / 2.2 + normal_local.xz * 0.9) + floor(MODEL_MATRIX[3].xz);
		float gente = step(0.42, sorteio(janela));
		// Cortina: mais clara em cima, com pregas.
		float prega = 0.75 + 0.25 * sin((local.x + local.z) * 55.0 + sin(local.y * 3.0));
		ALBEDO = vec3(0.030, 0.034, 0.036) + vec3(0.05, 0.045, 0.035) * prega * gente;
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
		EMISSION = quente * liga * gente * forca * prega * mix(0.35, 0.8, smoothstep(0.8, 2.2, local.y));
	}
}
