// Nível da água: o do rio, ou o da represa dentro do retângulo dela.

uniform float nivel_agua = -1.0;
// x0, z0, x1, z1 em metros. Vazio = mapa sem represa.
uniform vec4 lago = vec4(0.0);
uniform float nivel_lago = 0.0;

float agua_em(vec2 p) {
	bool nele = p.x > lago.x && p.y > lago.y && p.x < lago.z && p.y < lago.w;
	return nele ? nivel_lago : nivel_agua;
}
