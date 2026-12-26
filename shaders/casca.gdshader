shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/comum.gdshaderinc"

void fragment() {
	float f = nuvem(UV * vec2(14.0, 2.2));
	float g = nuvem(UV * vec2(5.0, 9.0) + 4.0);
	vec3 cor = mix(vec3(0.075, 0.055, 0.04), vec3(0.24, 0.19, 0.14), f);
	ALBEDO = mix(cor, vec3(0.16, 0.19, 0.10), smoothstep(0.5, 0.7, g) * 0.6);
	NORMAL = normalize(NORMAL + (TANGENT * (f - 0.45) + BINORMAL * (g - 0.45) * 0.4) * 0.9);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	AO = mix(0.5, 1.0, f);
}
