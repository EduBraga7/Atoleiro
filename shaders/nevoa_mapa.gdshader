shader_type canvas_item;
// Neblina do mapa de papel: o que ainda não foi visto fica coberto, como folha sem desenho.

uniform sampler2D visto : filter_linear, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec4 cor : source_color = vec4(0.80, 0.72, 0.55, 1.0);

void fragment() {
	// A borda desfiada tira a cara de quadradinho das casas de 32 m.
	vec2 torto = (texture(ruido, UV * 5.0).rg - 0.5) * 0.030 + (texture(ruido, UV * 17.0).rg - 0.5) * 0.010;
	float v = smoothstep(0.30, 0.72, texture(visto, UV + torto).r);
	float mancha = texture(ruido, UV * 3.0 + 0.37).r * 0.6 + texture(ruido, UV * 11.0).g * 0.4;
	vec3 c = cor.rgb * mix(0.82, 1.06, mancha);
	// Contorno queimado na beira do que se conhece.
	c = mix(c, vec3(0.40, 0.26, 0.15), (1.0 - abs(v * 2.0 - 1.0)) * 0.55);
	COLOR = vec4(c, (1.0 - v) * 0.93);
}
