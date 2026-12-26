shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/comum.gdshaderinc"

uniform sampler2D casca_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D casca_det : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 det = texture(casca_det, UV);
	float limo = nuvem(UV * vec2(1.5, 0.8) + 4.0);
	vec3 cor = texture(casca_cor, UV).rgb * mix(0.7, 1.15, nuvem(UV * vec2(3.0, 0.7)));
	ALBEDO = mix(cor, cor * vec3(0.72, 0.95, 0.55), smoothstep(0.45, 0.7, limo) * 0.7);
	vec2 n = (det.rg * 2.0 - 1.0) * 1.4;
	NORMAL = normalize(NORMAL + TANGENT * n.x + BINORMAL * n.y);
	ROUGHNESS = mix(det.b, 1.0, 0.4);
	SPECULAR = 0.25;
	AO = det.a;
}
