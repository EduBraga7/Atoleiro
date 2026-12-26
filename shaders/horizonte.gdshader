shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;
// Serra ao longe: mata fechada vista de cima, com copas sugeridas por ruído.

#include "res://shaders/comum.gdshaderinc"

uniform vec3 mata_clara : source_color = vec3(0.19, 0.25, 0.09);
uniform vec3 mata_escura : source_color = vec3(0.045, 0.085, 0.035);
uniform vec3 pasto : source_color = vec3(0.30, 0.31, 0.13);

varying vec3 mundo;

void vertex() {
	mundo = VERTEX;
}

float copas(vec2 p) {
	float a = ruido2(p * 0.16);
	float b = ruido2(p * 0.37 + 4.0);
	return a * 0.6 + b * 0.4;
}

void fragment() {
	vec2 p = mundo.xz;
	float longe = smoothstep(150.0, 900.0, length(p));
	float c = copas(p);
	float e = 1.2;
	vec2 g = vec2(copas(p + vec2(e, 0.0)) - c, copas(p + vec2(0.0, e)) - c) * 3.2 * (1.0 - longe * 0.7);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(-g.x, 0.0, -g.y));
	float clareira = smoothstep(0.56, 0.68, nuvem(p * 0.006 + 2.0)) * smoothstep(0.75, 0.95, n.y);
	vec3 cor = mix(mata_escura, mata_clara, smoothstep(0.25, 0.75, c) * 0.75 + nuvem(p * 0.02) * 0.25);
	cor = mix(cor, pasto * mix(0.8, 1.1, nuvem(p * 0.05)), clareira);
	ALBEDO = cor;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	AO = mix(0.45, 1.0, smoothstep(0.2, 0.6, c));
	AO_LIGHT_AFFECT = 0.4;
}
