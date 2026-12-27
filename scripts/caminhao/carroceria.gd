class_name Carroceria
extends Node3D
## Carga na carroceria.
##
## Amarrada, a carga faz parte do caminhão: soma massa, sobe o centro de gravidade e aumenta a
## inércia. Quando a cinta cede, cada volume vira um corpo solto com a velocidade que tinha, e
## daí em diante escorrega, bate nas tábuas e cai sozinho.

signal avisou(texto: String)
signal mudou
signal rompeu
signal amarrou
signal bateu(forca: float, onde: Vector3)

const CATALOGO := "res://config/cargas.cfg"
const TIPOS: Array[String] = ["sacas", "telhas", "toras", "gerador", "caixas", "remedio", "racao", "radio", "ferramentas", "vigas", "tijolos",
	"bigbag", "cascalho", "cimento", "sino", "turbina", "tambores"]
const G := 9.81


## Um volume: amarrado (colisao/visual no caminhão) ou solto (corpo).
class Volume:
	var lugar: Transform3D
	var onde: Transform3D
	var colisao: CollisionShape3D
	var visual: MeshInstance3D
	var corpo: VolumeCarga


static var _catalogo := _ler_catalogo()
## "carga/veiculo" -> {lugares, cintas} já arrumados.
static var _arrumadas := {}

var tipo := ""
var nome := ""
## 1 = cintas bem apertadas, 0 = soltas.
var aperto := 1.0
## Quanto as cintas estão sendo exigidas agora (1 = no limite).
var exigencia := 0.0
## Quanto a carga está sacudindo, em g, fora o peso normal.
var trepidacao := 0.0
## 0 = não estraga, 1 = quebra fácil (telha).
var fragilidade := 0.0
## Na carreira a carga vem da cooperativa: o botão só recolhe o que caiu.
var troca_livre := true

var _caminhao: Caminhao
## Vão da carroceria no eixo do caminhão: dentro dele o volume ainda está a bordo.
var _vao := AABB()
var _meia_largura := 0.0
var _tabua := 0.0
var _assoalho := 0.0
var _meio_z := 0.0
var _volumes: Array[Volume] = []
var _massa := 0.0
var _tamanho := Vector3.ONE
var _atrito := 0.5
var _forma: Shape3D
var _giro_forma := Basis.IDENTITY
var _linhas_cinta := PackedFloat32Array()
var _p := {}
var _vel_antes := Vector3.ZERO
var _aparente := Vector3(0.0, G, 0.0)
var _tem_antes := false
## Segundos em que o balanço ainda é do peso novo assentando nas molas, não da estrada.
var _acomoda := 0.0
## Brita solta na caçamba: não tem cinta para apertar nem para ceder, só derrama se tombar.
var _granel := false
var _cintas: MeshInstance3D


func _ready() -> void:
	_caminhao = get_parent() as Caminhao
	_caminhao.ficha.recarregada.connect(_configurar)
	_configurar()


static func _ler_catalogo() -> ConfigFile:
	var arquivo := ConfigFile.new()
	var erro := arquivo.load(CATALOGO)
	if erro != OK:
		push_error("Falha ao ler %s (erro %d)" % [CATALOGO, erro])
	return arquivo


func _exit_tree() -> void:
	# Os volumes soltos moram no mundo, não no caminhão.
	for v in _volumes:
		if is_instance_valid(v.corpo):
			v.corpo.queue_free()


func _configurar() -> void:
	for chave in Config.chaves("carga"):
		_p[chave] = _caminhao.ficha.numero("carga", chave)


## Mede a carroceria do veículo em uso. A carga do anterior fica para trás.
func montar() -> void:
	_meia_largura = _caminhao.ficha.medida("meia_largura")
	_tabua = _caminhao.ficha.medida("tabua")
	_assoalho = _caminhao.ficha.medida("assoalho")
	var z: Array = _caminhao.ficha.medida("carga_z")
	_meio_z = (float(z[0]) + float(z[1])) * 0.5
	_vao = AABB(Vector3(-_meia_largura, _assoalho - 0.23, float(z[0]) - 0.16),
		Vector3(_meia_largura * 2.0, 3.0, float(z[1]) - float(z[0]) + 0.34))
	carregar("")


## Onde vai cada volume da carga num veículo; vazio = não cabe.
static func lugares(qual: String, veiculo := "") -> Array:
	return _do_veiculo(qual, "lugares", veiculo)


static func _do_veiculo(qual: String, chave: String, veiculo := "") -> Array:
	if veiculo == "":
		veiculo = Config.veiculo
	var linha := chave if veiculo == Config.PADRAO else "%s_%s" % [chave, veiculo]
	if _catalogo.has_section_key(qual, linha):
		return _catalogo.get_value(qual, linha)
	var nome_ := "%s/%s" % [qual, veiculo]
	if not _arrumadas.has(nome_):
		_arrumadas[nome_] = _arrumar(qual, veiculo)
	return _arrumadas[nome_][chave]


## Carga sem lugar escrito para este veículo: enche a carroceria em fileiras, do meio para as pontas, até o peso que ele leva.
static func _arrumar(qual: String, veiculo: String) -> Dictionary:
	var nada := {"lugares": [], "cintas": []}
	var tam: Array = _catalogo.get_value(qual, "tamanho")
	var massa := float(_catalogo.get_value(qual, "massa"))
	var z: Array = Config.ficha("carga_z", veiculo)
	var largo := float(Config.ficha("meia_largura", veiculo)) * 2.0 - 0.10
	var comprido := float(z[1]) - float(z[0])
	var limite := mini(int(_catalogo.get_value(qual, "maximo", 99)), floori(float(Config.ficha("carga_max", veiculo)) / massa))
	if _catalogo.get_value(qual, "granel", false) != Config.ficha("cacamba", veiculo) and _catalogo.get_value(qual, "granel", false):
		return nada
	var roda: bool = _catalogo.get_value(qual, "forma") == "cilindro"
	var folga := 0.01 if roda else 0.04
	var colunas := floori((largo + folga) / (float(tam[0]) + folga))
	# Carga comprida pode passar um pouco da tampa.
	var fileiras := floori((comprido + float(_catalogo.get_value(qual, "sobra", 0.0)) + folga) / (float(tam[2]) + folga))
	if colunas < 1 or fileiras < 1 or limite < 1:
		return nada
	var meio := (float(z[0]) + float(z[1])) * 0.5
	if fileiras == 1 and float(tam[2]) > comprido:
		# Encostada na frente, sobrando só atrás.
		meio = float(z[0]) + float(tam[2]) * 0.5 + 0.02
	var ordem: Array = range(fileiras)
	ordem.sort_custom(func(a: int, b: int) -> bool: return absf(a - (fileiras - 1) * 0.5) < absf(b - (fileiras - 1) * 0.5))
	var lista: Array = []
	var cintas := {}
	for camada in int(_catalogo.get_value(qual, "camadas", 1)):
		var nesta := colunas - (camada if roda else 0)
		var y := float(Config.ficha("assoalho", veiculo)) + float(tam[1]) * 0.5 + float(tam[1]) * camada * (0.87 if roda else 1.0) + 0.005
		for f: int in ordem:
			# Só fileira inteira: metade de uma pende para um lado. A última que não cabe toda vai no centro.
			var cabem := mini(nesta, limite - lista.size())
			if cabem < 1:
				break
			var cz := meio + (f - (fileiras - 1) * 0.5) * (float(tam[2]) + folga)
			for c in cabem:
				lista.append([(c - (cabem - 1) * 0.5) * (float(tam[0]) + folga), y, cz])
			for d: float in ([0.0] if float(tam[2]) < 1.7 else [-0.3, 0.3]):
				cintas[snappedf(cz + d * float(tam[2]), 0.01)] = true
	return {"lugares": lista, "cintas": [] if _catalogo.get_value(qual, "granel", false) else cintas.keys()}


func total() -> int:
	return _volumes.size()


## Peso (kg) do que cabe de uma carga do catálogo num veículo, sem carregar.
static func peso_de(qual: String, veiculo := "") -> float:
	return float(_catalogo.get_value(qual, "massa")) * lugares(qual, veiculo).size()


static func nome_de(qual: String) -> String:
	return _catalogo.get_value(qual, "nome")


func presos() -> int:
	return _volumes.reduce(func(n: int, v: Volume) -> int: return n + (0 if v.corpo else 1), 0)


## Volumes na carroceria, amarrados ou não.
func a_bordo() -> int:
	return _volumes.reduce(func(n: int, v: Volume) -> int: return n + (1 if _dentro(v) else 0), 0)


func massa_a_bordo() -> float:
	return a_bordo() * _massa


func _dentro(v: Volume) -> bool:
	if v.corpo == null:
		return true
	return _vao.has_point(_caminhao.global_transform.affine_inverse() * v.corpo.global_position)


## Nada solto ainda rolando dentro da carroceria.
func assentada() -> bool:
	return _volumes.all(func(v: Volume) -> bool: return v.corpo == null or v.corpo.sleeping or not _dentro(v))


func _parado() -> bool:
	return absf(_caminhao.velocidade_kmh()) < (_p["parado_kmh"] as float)


## Botão da carga: recolhe o que caiu por perto; sem nada caído, troca de carga.
func acionar() -> void:
	if not _parado():
		avisou.emit("Pare o caminhão para mexer na carga")
		return
	var soltos := 0
	var longe := 0
	for v in _volumes:
		if v.corpo == null:
			continue
		if v.corpo.global_position.distance_to(_caminhao.global_position) < (_p["alcance_recolher"] as float):
			soltos += 1
		else:
			longe += 1
	if soltos > 0:
		if _caminhao.global_basis.y.y < 0.7:
			avisou.emit("Desvire o caminhão antes de recolher")
			return
		recolher()
		avisou.emit("%d %s de volta na carroceria" % [soltos, "volume" if soltos == 1 else "volumes"]
			+ (" (%d longe)" % longe if longe > 0 else ""))
		return
	if not troca_livre:
		avisou.emit("Carga toda a bordo" if tipo != "" and longe == 0 else ("Nada caído por perto" if longe > 0 else "Sem carga"))
		return
	var n := TIPOS.find(tipo) + 1
	while n < TIPOS.size() and lugares(TIPOS[n], _caminhao.ficha.id).is_empty():
		n += 1
	carregar(TIPOS[n] if n < TIPOS.size() else "")
	avisou.emit("%s: %s t" % [nome, _toneladas(total() * _massa)] if tipo != "" else "Carroceria vazia")


func _toneladas(kg: float) -> String:
	return ("%.1f" % (kg / 1000.0)).replace(".", ",")


## Botão das cintas: aperta o que está a bordo, no lugar em que estiver.
func apertar() -> void:
	if tipo == "":
		avisou.emit("Sem carga para amarrar")
		return
	if not _parado():
		avisou.emit("Pare o caminhão para apertar as cintas")
		return
	if a_bordo() == 0:
		avisou.emit("A carga está no chão")
		return
	for v in _volumes:
		if v.corpo != null and _dentro(v):
			_prender(v, _caminhao.global_transform.affine_inverse() * v.corpo.global_transform)
	aperto = 1.0
	_ao_mudar()
	amarrou.emit()
	avisou.emit("Cintas apertadas")


## Troca a carga inteira. "" esvazia.
func carregar(novo: String) -> void:
	for v in _volumes:
		_desfazer(v)
	_volumes.clear()
	tipo = novo if novo == "" or not lugares(novo, _caminhao.ficha.id).is_empty() else ""
	aperto = 1.0
	exigencia = 0.0
	_aparente = Vector3(0.0, G, 0.0)
	if tipo != "":
		nome = _catalogo.get_value(tipo, "nome")
		_massa = _catalogo.get_value(tipo, "massa")
		_atrito = _catalogo.get_value(tipo, "atrito")
		fragilidade = _catalogo.get_value(tipo, "fragilidade")
		_granel = _catalogo.get_value(tipo, "granel", false)
		_linhas_cinta = PackedFloat32Array(_do_veiculo(tipo, "cintas", _caminhao.ficha.id))
		var tam: Array = _catalogo.get_value(tipo, "tamanho")
		_tamanho = Vector3(tam[0], tam[1], tam[2])
		if _catalogo.get_value(tipo, "forma") == "cilindro":
			var cilindro := CylinderShape3D.new()
			cilindro.radius = _tamanho.x * 0.5
			cilindro.height = _tamanho.z
			_forma = cilindro
			_giro_forma = Basis(Vector3.RIGHT, PI * 0.5)
		else:
			var caixa := BoxShape3D.new()
			caixa.size = _tamanho
			_forma = caixa
			_giro_forma = Basis.IDENTITY
		for p: Array in lugares(tipo, _caminhao.ficha.id):
			var v := Volume.new()
			v.lugar = Transform3D(Basis.IDENTITY, Vector3(p[0], p[1], p[2]))
			_volumes.append(v)
			_prender(v, v.lugar)
	_ao_mudar()


## Põe de volta no lugar, amarrados, os volumes ao alcance.
func recolher() -> void:
	for v in _volumes:
		if v.corpo != null and v.corpo.global_position.distance_to(_caminhao.global_position) < (_p["alcance_recolher"] as float):
			_prender(v, v.lugar)
	aperto = 1.0
	_ao_mudar()
	amarrou.emit()


## Para guardar: tipo, aperto e onde está cada volume (no caminhão ou solto no mundo).
func estado() -> Dictionary:
	var lista: Array = []
	for v in _volumes:
		lista.append([v.corpo != null, em_numeros(v.corpo.global_transform if v.corpo != null else v.onde)])
	return {"tipo": tipo, "aperto": aperto, "volumes": lista}


func restaurar(e: Dictionary) -> void:
	carregar(e.get("tipo", ""))
	var lista: Array = e.get("volumes", [])
	for i in mini(lista.size(), _volumes.size()):
		var onde := de_numeros(lista[i][1])
		if lista[i][0]:
			_soltar(_volumes[i], onde)
		else:
			_prender(_volumes[i], onde)
	aperto = float(e.get("aperto", 1.0))
	_ao_mudar()


static func em_numeros(t: Transform3D) -> Array:
	var q := t.basis.get_rotation_quaternion()
	return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]


static func de_numeros(n: Array) -> Transform3D:
	return Transform3D(Basis(Quaternion(n[3], n[4], n[5], n[6]).normalized()), Vector3(n[0], n[1], n[2]))


func _desfazer(v: Volume) -> void:
	if v.corpo != null:
		v.corpo.queue_free()
		v.corpo = null
	if v.colisao != null:
		v.colisao.queue_free()
		v.colisao = null
	if v.visual != null:
		v.visual.queue_free()
		v.visual = null


func _prender(v: Volume, onde: Transform3D) -> void:
	_desfazer(v)
	v.onde = onde.orthonormalized()
	v.colisao = CollisionShape3D.new()
	v.colisao.shape = _forma
	v.colisao.transform = Transform3D(v.onde.basis * _giro_forma, v.onde.origin)
	_caminhao.add_child(v.colisao)
	if DisplayServer.get_name() != "headless":
		v.visual = MeshInstance3D.new()
		v.visual.mesh = Objetos.malha(_catalogo.get_value(tipo, "modelo"))
		v.visual.transform = v.onde
		add_child(v.visual)


## A cinta cedeu: tudo que estava amarrado fica por conta própria.
func soltar_cintas() -> void:
	var estado := PhysicsServer3D.body_get_direct_state(_caminhao.get_rid())
	var centro := estado.transform * estado.center_of_mass_local
	for v in _volumes:
		if v.corpo != null:
			continue
		var onde := estado.transform * v.onde
		_soltar(v, onde)
		v.corpo.linear_velocity = estado.linear_velocity + estado.angular_velocity.cross(onde.origin - centro)
		v.corpo.angular_velocity = estado.angular_velocity
	aperto = 0.0
	exigencia = 0.0
	_ao_mudar()
	rompeu.emit()


## Vira corpo solto, parado, naquele lugar do mundo.
func _soltar(v: Volume, onde: Transform3D) -> void:
	_desfazer(v)
	v.corpo = VolumeCarga.new()
	v.corpo.dono = _caminhao
	var malha: Mesh = Objetos.malha(_catalogo.get_value(tipo, "modelo")) if DisplayServer.get_name() != "headless" else null
	v.corpo.preparar(_massa, _forma, _giro_forma, _atrito, malha)
	_caminhao.get_parent().add_child(v.corpo)
	v.corpo.global_transform = onde
	v.corpo.reset_physics_interpolation()
	v.corpo.bateu.connect(func(f: float, p: Vector3) -> void: bateu.emit(f, p))


## Esquece o movimento anterior: depois de um teletransporte a diferença seria um tranco falso.
func zerar_tranco() -> void:
	_tem_antes = false
	_aparente = Vector3(0.0, G, 0.0)
	trepidacao = 0.0
	exigencia = 0.0


## Mede o que a carga "sente" e desgasta a cinta. Chamado pelo caminhão a cada passo.
func acompanhar(estado: PhysicsDirectBodyState3D, dt: float) -> void:
	if tipo == "" or presos() == 0:
		trepidacao = 0.0
		return
	if _acomoda > 0.0:
		_acomoda -= dt
		return
	var t := estado.transform
	var meio := t * Vector3(0.0, _assoalho + 0.57, _meio_z)
	var v := estado.linear_velocity + estado.angular_velocity.cross(meio - t * estado.center_of_mass_local)
	if not _tem_antes:
		_tem_antes = true
		_vel_antes = v
		return
	var sente := t.basis.inverse() * ((v - _vel_antes) / dt + Vector3.UP * G)
	_vel_antes = v
	_aparente = _aparente.lerp(sente, minf(1.0, dt / (_p["cinta_atraso"] as float)))
	trepidacao = (_aparente - t.basis.inverse() * Vector3(0.0, G, 0.0)).length() / G
	if _granel:
		if t.basis.y.y < 0.35:
			soltar_cintas()
			avisou.emit("%s: derramou tudo!" % nome)
		return
	# O atrito no assoalho segura uma parte; o resto, ou a carga querendo voar, fica com a cinta.
	var de_lado := Vector2(_aparente.x, _aparente.z).length()
	var apoio := maxf(0.0, _aparente.y) * (_p["atrito_assoalho"] as float)
	var pede := (maxf(0.0, de_lado - apoio) + maxf(0.0, -_aparente.y)) / G
	var aguenta: float = (_p["cinta_resistencia"] as float) * lerpf(0.35, 1.0, aperto)
	exigencia = pede / aguenta
	var trepida := absf(_aparente.y - G * t.basis.y.y) / G
	aperto -= trepida * (_p["cinta_afrouxa"] as float) * dt
	aperto -= maxf(0.0, exigencia - 0.5) * (_p["cinta_tranco"] as float) * dt
	aperto = maxf(aperto, 0.0)
	if exigencia >= 1.0:
		soltar_cintas()
		avisou.emit("A cinta arrebentou! Carga solta")


## Soma os volumes amarrados ao caminhão vazio e devolve [massa, centro, inércia].
func somar(massa: float, centro: Vector3, inercia: Vector3) -> Array:
	var m := massa
	var c := centro * massa
	for v in _volumes:
		if v.corpo == null:
			m += _massa
			c += v.onde.origin * _massa
	c /= m
	var i := inercia + _afastar(massa, centro - c)
	# Caixa cheia: cada eixo resiste conforme as duas outras medidas.
	var q := _tamanho * _tamanho
	var propria := Vector3(q.y + q.z, q.x + q.z, q.x + q.y) * _massa / 12.0
	for v in _volumes:
		if v.corpo == null:
			i += propria + _afastar(_massa, v.onde.origin - c)
	return [m, c, i]


func _afastar(m: float, d: Vector3) -> Vector3:
	return Vector3(d.y * d.y + d.z * d.z, d.x * d.x + d.z * d.z, d.x * d.x + d.y * d.y) * m


func _ao_mudar() -> void:
	_desenhar_cintas()
	# Massa, centro e inércia mudaram de um passo para o outro: comparar a velocidade de antes com a de
	# depois acusaria um tranco que a carga não levou.
	zerar_tranco()
	_acomoda = _p["acomoda_s"]
	mudou.emit()


## Cinta de um gancho ao outro, passando por cima da tábua e da carga.
func _desenhar_cintas() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _cintas == null:
		_cintas = MeshInstance3D.new()
		var tecido := StandardMaterial3D.new()
		tecido.albedo_color = Color("c4661a")
		tecido.roughness = 0.85
		_cintas.material_override = tecido
		add_child(_cintas)
	_cintas.mesh = null
	if tipo == "" or presos() == 0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in _linhas_cinta:
		var topo := 0.0
		var meia := 0.0
		for v in _volumes:
			if v.corpo == null and absf(v.onde.origin.z - z) < _tamanho.z * 0.5:
				topo = maxf(topo, v.onde.origin.y + _tamanho.y * 0.5)
		if topo == 0.0:
			continue
		for v in _volumes:
			if v.corpo == null and v.onde.origin.y + _tamanho.y * 0.5 > topo - 0.05:
				meia = maxf(meia, absf(v.onde.origin.x) + _tamanho.x * (0.5 if _tamanho.x > 0.6 else 0.2))
		topo += 0.012
		var pts := PackedVector2Array([Vector2(_meia_largura + 0.027, _assoalho - 0.09), Vector2(_meia_largura + 0.027, _tabua - 0.02),
			Vector2(_meia_largura, _tabua)])
		if topo < _tabua:
			pts.append(Vector2(_meia_largura - 0.075, _tabua))
		pts.append(Vector2(meia, topo))
		var volta := pts.duplicate()
		volta.reverse()
		for p in volta:
			pts.append(Vector2(-p.x, p.y))
		_faixa(st, pts, z)
	st.generate_normals()
	_cintas.mesh = st.commit()


func _faixa(st: SurfaceTool, pts: PackedVector2Array, z: float) -> void:
	const MEIA := 0.027
	const ESP := 0.004
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var fora := Vector2(b.y - a.y, a.x - b.x).normalized() * ESP
		var q: Array[Vector3] = []
		for p: Vector2 in [a + fora, b + fora, a - fora, b - fora]:
			q.append(Vector3(p.x, p.y, z - MEIA))
			q.append(Vector3(p.x, p.y, z + MEIA))
		st.set_smooth_group(-1)
		for f: Array in [[0, 1, 2, 2, 1, 3], [4, 6, 5, 5, 6, 7], [0, 2, 4, 4, 2, 6], [1, 5, 3, 3, 5, 7]]:
			for k: int in f:
				st.add_vertex(q[k])
