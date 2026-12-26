class_name Horizonte
extends MeshInstance3D
## Serra em volta do mapa: anéis quadrados que nascem na borda do terreno e sobem até as montanhas.

const POR_LADO := 128
const ANEIS := 44

@export var material_mata: Material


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
		var esc := 1.0 + s * 17.0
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
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
