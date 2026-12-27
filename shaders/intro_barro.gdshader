shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Chão da abertura: barro mole que a roda amassa ao passar. O pneu de fora de trás deixa o nome do autor,
// e a água vai enchendo as letras. Tudo em função de onde as rodas estão, sem textura gravada.

uniform sampler2D lama_cor : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lama_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D nome : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform vec2 lado_nome = vec2(3.2, 0.4);

// Onde o pneu encosta (x) em cada eixo; anda no sentido +X.
uniform float x_frente = -100.0;
uniform float x_tras = -100.0;
uniform float raio = 0.52;
// Distância do meio do caminhão a cada trilha e meia largura do pneu.
uniform vec2 trilha_frente = vec2(0.98, 0.135);
uniform vec2 trilha_fora = vec2(1.10, 0.165);
uniform vec2 trilha_dentro = vec2(0.74, 0.165);
uniform float fundo_frente = 0.055;
uniform float fundo_tras = 0.078;
uniform float fundo_letra = 0.042;
// Metros atrás da roda em que a letra termina de encher.
uniform float enche = 3.4;
// Meio lado da malha fina: a malha grossa, de longe, deixa esse buraco.
uniform vec2 buraco = vec2(0.0);

varying vec3 mundo;

// Garra em V: gomos inclinados que se encontram no meio da banda.
float garra(vec2 p, float meia) {
	float v = fract((p.x + abs(p.y) * 0.75) / 0.125);
	return smoothstep(0.10, 0.22, v) * smoothstep(0.62, 0.50, v) * smoothstep(0.012, 0.03, abs(p.y)) * smoothstep(meia, meia - 0.02, abs(p.y));
}

// Chão que o pneu deixa no ponto; dx > 0 ainda não passou: vale a curva do próprio pneu.
float sob_pneu(float dx, float fundo) {
	return -fundo + max(dx, 0.0) * max(dx, 0.0) / (2.0 * raio);
}

vec2 ler_nome(vec2 p) {
	vec2 uv = vec2(p.x, p.y - trilha_fora.x) / lado_nome + 0.5;
	return any(greaterThan(abs(uv - 0.5), vec2(0.5))) ? vec2(0.0) : textureLod(nome, uv, 0.0).rg;
}

float amassa(float h, vec2 p, float z, vec2 trilha, float x_roda, float fundo, vec2 letra, float solto) {
	float d = abs(z - trilha.x);
	float dx = p.x - x_roda;
	float passou = smoothstep(0.30, -0.05, dx);
	// Barro espremido para os lados do pneu.
	float fora = (d - trilha.y - 0.045) / 0.040;
	float beira = exp(-fora * fora) * (0.35 + solto) * 0.048 * passou;
	float piso = sob_pneu(dx, fundo) + (garra(vec2(p.x, z - trilha.x), trilha.y) * 0.020 * (1.0 - letra.g) - letra.r * fundo_letra) * step(dx, 0.02);
	float dentro = smoothstep(trilha.y + 0.022, trilha.y - 0.006, d + (solto - 0.5) * 0.02);
	return mix(h + beira, min(h, piso), dentro);
}

float altura(vec2 p) {
	float grosso = textureLod(ruido, p / 4.7, 0.0).r;
	float solto = textureLod(ruido, p / 0.83 + 0.37, 0.0).r;
	float h = (grosso - 0.5) * 0.12 + (textureLod(lama_cor, p / 1.9, 1.0).a - 0.5) * 0.075;
	float z = abs(p.y);
	vec2 letra = p.y > 0.0 ? ler_nome(p) : vec2(0.0);
	h = amassa(h, p, z, trilha_frente, x_frente, fundo_frente, vec2(0.0), solto);
	h = amassa(h, p, z, trilha_dentro, x_tras, fundo_tras, vec2(0.0), solto);
	return amassa(h, p, z, trilha_fora, x_tras, fundo_tras, letra, solto);
}

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mundo.y = altura(mundo.xz);
	VERTEX.y = mundo.y;
}

void fragment() {
	vec2 p = mundo.xz;
	if (all(lessThan(abs(p), buraco))) {
		discard;
	}
	float h = altura(p);
	float e = max(0.003, length(fwidth(p)) * 0.5);
	vec3 n = normalize(vec3(h - altura(p + vec2(e, 0.0)), e, h - altura(p + vec2(0.0, e))));

	vec4 cor = texture(lama_cor, p / 1.9);
	vec4 det = texture(lama_det, p / 1.9);
	vec3 barro = cor.rgb * mix(0.55, 1.0, texture(ruido, p / 3.1).r);
	// Barro recém-prensado: mais escuro e mais liso.
	float prensado = smoothstep(-0.02, -0.055, h);
	barro *= mix(0.62, 0.42, prensado);
	float rug = clamp(det.b * mix(0.62, 0.42, prensado), 0.12, 1.0);

	// Poças naturais nas baixadas e água que mina para dentro das letras.
	vec2 letra = p.y > 0.0 ? ler_nome(p) : vec2(0.0);
	float cheia = smoothstep(0.15, enche, x_tras - p.x);
	float nivel = letra.r > 0.02 ? -fundo_tras - fundo_letra * (1.05 - 0.80 * cheia) : -0.050;
	// Na trilha só as letras juntam água: poça ali apagaria o nome.
	float z = abs(p.y);
	float na_trilha = max(smoothstep(0.10, 0.0, abs(z - trilha_fora.x) - trilha_fora.y), smoothstep(0.10, 0.0, abs(z - trilha_dentro.x) - trilha_dentro.y));
	float agua = smoothstep(-0.0015, 0.004, nivel - h) * (letra.r > 0.02 ? 1.0 : 1.0 - na_trilha);
	vec2 onda = (texture(ruido, p / 0.9 + TIME * 0.02).rg - 0.5) * 0.035;
	n = normalize(mix(n + vec3(det.r - 0.5, 0.0, 0.5 - det.g) * 0.9, vec3(onda.x, 1.0, onda.y), agua));
	barro = mix(barro, barro * 0.35, agua);
	rug = mix(rug, 0.035, agua);

	// Água parada quase não espelha vista de cima: nas letras ela é prata de propósito, senão o nome não se lê.
	float prata = agua * smoothstep(0.02, 0.10, letra.r) * smoothstep(0.35, 1.0, cheia);
	barro = mix(barro, vec3(0.98, 0.90, 0.74), prata);
	METALLIC = prata * 0.92;

	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = barro;
	ROUGHNESS = rug;
	SPECULAR = mix(0.5, 0.62, agua);
	AO = mix(det.a, 1.0, agua) * mix(1.0, 0.7, prensado * (1.0 - agua));
	AO_LIGHT_AFFECT = 0.3;
}
