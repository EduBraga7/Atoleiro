shader_type spatial;
render_mode cull_disabled, diffuse_burley, skip_vertex_transform, shadows_disabled;
// Arame de cerca e fio de luz: fita virada para a câmera. Mais fino que um pixel, engrossa e
// fica transparente na mesma medida, em vez de cintilar.
// NORMAL = direção do fio; UV.x = lado (-1 a 1); UV.y = raio em metros.

#include "res://shaders/clima.gdshaderinc"

uniform vec3 cor : source_color = vec3(0.12, 0.11, 0.10);

varying float cobre;
varying float fino;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 lado = normalize(cross(d, normalize(p)) + 1e-5);
	float pixel = 2.0 * -p.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float r = max(UV.y, pixel * 0.8);
	fino = smoothstep(1.0, 3.0, r / UV.y);
	cobre = clamp(UV.y / r * 2.2, 0.0, 1.0) * smoothstep(170.0, 90.0, -p.z);
	VERTEX = p + lado * UV.x * r;
	NORMAL = normalize(-p);
}

void fragment() {
	ALBEDO = cor;
	ROUGHNESS = mix(0.6, 0.25, molhado);
	METALLIC = 0.3;
	// Fio fino some para a borda: sem isso a escada de pixels vira tracejado.
	ALPHA = cobre * mix(1.0, 1.0 - UV.x * UV.x, fino);
}
