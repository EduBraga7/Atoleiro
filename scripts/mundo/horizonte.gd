class_name Horizonte
extends MeshInstance3D
## Serra em volta do mapa: anéis quadrados que nascem na borda do terreno e sobem até as montanhas.

const POR_LADO := 128
const ANEIS := 44
## Árvores em foto na encosta de fora: quantas, até que anel, e quanto de cada espécie de arvores.gd.
const ARVORES := 6500
## Metros além da borda até onde a encosta tem árvore, e até onde vai a serra.
const FAIXA_ARVORES := 300.0
const ALCANCE := 4350.0
const ESPECIES := [0.42, 0.24, 0.0, 0.16, 0.10, 0.08]

@export var material_mata: Material

var _verts: PackedVector3Array
var _anel_arvores := 0.0


func criar(terreno: Terreno) -> void:
	var meio := terreno.tamanho() * 0.5
	var fino := FastNoiseLite.new()
	fino.seed = 5
	fino.frequency = 0.004
	fino.fractal_octaves = 5
	var largo := FastNoiseLite.new()
	largo.seed = 21
	largo.frequency = 0.0011
	largo.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	largo.fractal_octaves = 4
	var volta := POR_LADO * 4
	var verts := PackedVector3Array()
	for k in ANEIS:
		var s := pow(float(k) / (ANEIS - 1), 1.9)
		var esc := 1.0 + s * ALCANCE / meio
		for i in volta:
			var u := float(i % POR_LADO) / POR_LADO * 2.0 - 1.0
			var p := [Vector2(u, -1), Vector2(1, u), Vector2(-u, 1), Vector2(-1, -u)][i / POR_LADO] as Vector2
			var borda := p * meio
			# Vai de quadrado a círculo para as montanhas não terem canto.
			var longe := (p.normalized() * 1.15).lerp(p, 1.0 / esc) * meio * esc
			var dist := longe.length() - meio
			var h0 := terreno.altura(borda.x, borda.y)
			var perto := smoothstep(0.0, 140.0, dist)
			var serra := smoothstep(120.0, 1500.0, dist)
			var h := h0 + perto * (14.0 + fino.get_noise_2dv(longe) * 26.0)
			h += serra * (70.0 + largo.get_noise_2dv(longe) * 190.0)
			verts.append(Vector3(longe.x, h - (0.15 if k == 0 else 0.0), longe.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		st.add_vertex(v)
	for k in ANEIS - 1:
		for i in volta:
			var a := k * volta + i
			var b := k * volta + (i + 1) % volta
			for ind: int in [a, a + volta, b, b, a + volta, b + volta]:
				st.add_index(ind)
	st.generate_normals()
	mesh = st.commit()
	material_override = material_mata
	_verts = verts
	_anel_arvores = pow(FAIXA_ARVORES / ALCANCE, 1.0 / 1.9) * (ANEIS - 1)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Sem isto a mata acabaria numa linha reta na borda do mapa.
func plantar(arvores: Arvores) -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 14
	var volta := POR_LADO * 4
	var falha := FastNoiseLite.new()
	falha.frequency = 0.012
	var lista: Array[Array] = []
	for e in ESPECIES.size():
		lista.append([])
	for n in ARVORES:
		var kf := pow(sorte.randf(), 0.75) * _anel_arvores + 0.15
		var u := sorte.randf() * volta
		var k := int(kf)
		var i := int(u)
		var a := _verts[k * volta + i].lerp(_verts[k * volta + (i + 1) % volta], u - i)
		var b := _verts[(k + 1) * volta + i].lerp(_verts[(k + 1) * volta + (i + 1) % volta], u - i)
		var p := a.lerp(b, kf - k)
		# Pasto e clareira entre as manchas de mata.
		if falha.get_noise_2d(p.x, p.z) < -0.18:
			continue
		var r := sorte.randf()
		var e := 0
		while e < ESPECIES.size() - 1 and r > ESPECIES[e]:
			r -= ESPECIES[e]
			e += 1
		var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3.ONE * sorte.randf_range(0.85, 1.35))
		lista[e].append(Transform3D(base, p - Vector3.UP * 0.4))
	for e in lista.size():
		if not lista[e].is_empty():
			arvores.por_longe(lista[e], e, Vector2.ZERO)
	_verts.clear()
