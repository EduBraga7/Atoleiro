shader_type sky;
// Céu de antes do sol nascer. A claridade baixa contorna o caminhão; a nuvem acesa no alto existe
// para se refletir na água das letras quando a câmera olha de cima.

uniform vec3 zenite : source_color = vec3(0.060, 0.095, 0.15);
uniform vec3 horizonte : source_color = vec3(0.60, 0.36, 0.24);
uniform vec3 nuvem_cor : source_color = vec3(1.0, 0.82, 0.58);
uniform vec3 nuvem_dir = vec3(0.0, 0.83, -0.56);
uniform float nuvem_forca = 1.25;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;

// Fileira de copas redondas, cada uma com altura própria.
float copas(float x, float alto) {
	float q = (fract(x) - 0.5) * 2.0;
	float sorte = fract(sin(floor(x) * 127.1) * 43758.5453);
	return alto * (0.35 + 0.65 * sorte) * sqrt(max(0.0, 1.0 - q * q * (0.7 + 0.3 * sorte)));
}

void sky() {
	vec3 d = EYEDIR;
	float alto = max(d.y, 0.0);
	float lado = 0.55 + 0.45 * dot(normalize(d.xz + 1e-4), normalize(vec2(-0.8, -0.6)));
	vec3 c = mix(horizonte * lado * 0.9, zenite, smoothstep(0.0, 0.42, alto));
	vec2 uv = d.xz / (alto + 0.35);
	float manchas = texture(ruido, uv * 0.35).r * 0.65 + texture(ruido, uv * 0.9 + 0.3).r * 0.35;
	c += nuvem_cor * nuvem_forca * smoothstep(0.62, 0.95, dot(d, normalize(nuvem_dir))) * mix(0.55, 1.2, manchas);
	c = mix(c, c * 0.6 + horizonte * 0.25 * manchas, smoothstep(0.45, 0.75, manchas) * smoothstep(0.02, 0.2, alto) * 0.6);
	// Morro e copa das árvores em silhueta.
	float giro = atan(d.x, d.z) * 0.6;
	float serra = 0.035 + texture(ruido, vec2(giro * 0.32, 0.1)).r * 0.10;
	float copa = serra * 0.40 + max(copas(giro * 34.0, 0.024), max(copas(giro * 21.0 + 3.7, 0.034), copas(giro * 71.0 + 1.3, 0.016)));
	c = mix(c, horizonte * 0.42 + zenite * 0.5, smoothstep(0.002, -0.002, d.y - serra));
	c = mix(c, horizonte * 0.13 + zenite * 0.25, smoothstep(0.0015, -0.0015, d.y - copa));
	COLOR = d.y < 0.0 ? horizonte * 0.10 : c;
}
