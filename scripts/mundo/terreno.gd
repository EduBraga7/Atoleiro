class_name Terreno
extends StaticBody3D
## Mapa de altura e de pisos: colisão, consulta de solo e malha visual.
## Os dados vêm de ferramentas/gerar_pista.py e gerar_vale.py.

const GRUPO := &"terreno"
const CAMADA_CHAO := 1
const CAMADA_OBSTACULO := 2

@export var pasta := "res://assets/terreno/pista"
@export var material: ShaderMaterial

var lado := 0
var celula := 0.25
var nivel_agua := -1000.0
var textura_altura: ImageTexture
var textura_controle: ImageTexture
## Só do visual: R folhiço, G plantas baixas, B calçamento, A encharcado.
var textura_extra: ImageTexture
var dados: Dictionary
var sulcos := Sulcos.new()

var _alturas: PackedFloat32Array
var _controle: PackedByteArray
var _meio := 0.0
var _profundidade_lama := 0.6
## 0 = seco, 1 = encharcado (scripts/mundo/clima.gd).
var molhado := 0.0
var _chuva := {}
# Uma linha por piso: pico, deslizando, rolamento, rigidez.
var _asfalto: PackedFloat32Array
var _terra: PackedFloat32Array
var _pedra: PackedFloat32Array
var _grama: PackedFloat32Array
var _lama: PackedFloat32Array


func _enter_tree() -> void:
	add_to_group(GRUPO)


func _ready() -> void:
	collision_layer = CAMADA_CHAO
	collision_mask = 0
	_carregar()
	_criar_colisao()
	sulcos.preparar(lado * celula, material != null and DisplayServer.get_name() != "headless")
	Config.recarregada.connect(_ler_config)
	_ler_config()
	if material != null and DisplayServer.get_name() != "headless":
		_criar_visual()


func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		sulcos.enviar(Vector2(camera.global_position.x, camera.global_position.z))


func _ler_config() -> void:
	_asfalto = _ler_piso("piso_asfalto")
	_terra = _ler_piso("piso_terra")
	_pedra = _ler_piso("piso_pedra")
	_grama = _ler_piso("piso_grama")
	_lama = _ler_piso("piso_lama")
	_profundidade_lama = Config.numero("lama", "profundidade_max")
	for chave in Config.chaves("chuva"):
		_chuva[chave] = Config.numero("chuva", chave)


func _ler_piso(secao: String) -> PackedFloat32Array:
	return PackedFloat32Array([
		Config.numero(secao, "pico"), Config.numero(secao, "deslizando"),
		Config.numero(secao, "rolamento"), Config.numero(secao, "rigidez")])


func _carregar() -> void:
	dados = JSON.parse_string(FileAccess.get_file_as_string(pasta + "/pista.json"))
	lado = int(dados["lado"])
	celula = float(dados["celula"])
	nivel_agua = float(dados["nivel_agua"])
	_meio = (lado - 1) * 0.5
	var bytes := ler_mapa(pasta + "/altura.r32", lado * lado * 4)
	assert(bytes.size() == lado * lado * 4, "altura.r32 com tamanho errado")
	_alturas = bytes.to_float32_array()
	_controle = ler_mapa(pasta + "/controle.rgba", lado * lado * 4)
	assert(_controle.size() == lado * lado * 4, "controle.rgba com tamanho errado")
	if DisplayServer.get_name() != "headless":
		textura_altura = ImageTexture.create_from_image(
			Image.create_from_data(lado, lado, false, Image.FORMAT_RF, bytes))
		textura_controle = ImageTexture.create_from_image(
			Image.create_from_data(lado, lado, false, Image.FORMAT_RGBA8, _controle))
		var meio_lado := lado / 2
		var extra := ler_mapa(pasta + "/extra.rgba", meio_lado * meio_lado * 4)
		var imagem := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8) if extra.is_empty() \
			else Image.create_from_data(meio_lado, meio_lado, false, Image.FORMAT_RGBA8, extra)
		imagem.generate_mipmaps()
		textura_extra = ImageTexture.create_from_image(imagem)


## Mapa grande vem comprimido (mesmo nome com "z" no fim). Vazio se não existe de nenhum jeito.
static func ler_mapa(caminho: String, tamanho_cru: int) -> PackedByteArray:
	if FileAccess.file_exists(caminho + "z"):
		return FileAccess.get_file_as_bytes(caminho + "z").decompress(tamanho_cru, FileAccess.COMPRESSION_DEFLATE)
	if FileAccess.file_exists(caminho):
		return FileAccess.get_file_as_bytes(caminho)
	return PackedByteArray()


func _criar_colisao() -> void:
	# O HeightMapShape3D tem célula de 1 m; a escala uniforme leva para o tamanho real, e a
	# faixa 0..1/célula da conversão já desconta essa escala da altura.
	var forma := HeightMapShape3D.new()
	forma.update_map_data_from_image(
		Image.create_from_data(lado, lado, false, Image.FORMAT_RF, _alturas.to_byte_array()), 0.0, 1.0 / celula)
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.scale = Vector3.ONE * celula
	add_child(colisao)
	# Cerca invisível: fora do mapa não há chão.
	for i in 4:
		var parede := WorldBoundaryShape3D.new()
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5)
		parede.plane = Plane(-dir, -(tamanho() * 0.5 - 4.0))
		var limite := CollisionShape3D.new()
		limite.shape = parede
		add_child(limite)


func _criar_visual() -> void:
	ligar_material(material)
	var malha := MalhaTerreno.new()
	malha.name = "Malha"
	malha.preparar(material, lado * celula)
	add_child(malha)


## Todo shader que pisa no chão lê os mesmos mapas.
func ligar_material(m: ShaderMaterial) -> void:
	m.set_shader_parameter("mapa_altura", textura_altura)
	m.set_shader_parameter("mapa_controle", textura_controle)
	m.set_shader_parameter("mapa_extra", textura_extra)
	m.set_shader_parameter("sulcos", sulcos.textura)
	m.set_shader_parameter("sulcos_indice", sulcos.indice)
	m.set_shader_parameter("lado_metros", lado * celula)
	m.set_shader_parameter("lado_amostras", float(lado))
	m.set_shader_parameter("nivel_agua", nivel_agua)


func tamanho() -> float:
	return (lado - 1) * celula


## Altura do chão firme (m), interpolada.
func altura(x: float, z: float) -> float:
	var fx := clampf(x / celula + _meio, 0.0, lado - 1.001)
	var fz := clampf(z / celula + _meio, 0.0, lado - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := iz * lado + ix
	var a := lerpf(_alturas[i], _alturas[i + 1], fx)
	var b := lerpf(_alturas[i + lado], _alturas[i + lado + 1], fx)
	return lerpf(a, b, fz)


## Rio e poças grandes ficam onde o chão está abaixo do nível da água.
func tem_agua(x: float, z: float) -> bool:
	return altura(x, z) < nivel_agua


func normal(x: float, z: float) -> Vector3:
	var d := celula
	return Vector3(
		altura(x - d, z) - altura(x + d, z), 2.0 * d, altura(x, z - d) - altura(x, z + d)).normalized()


## Preenche a amostra com o piso naquele ponto. `obstaculo`: a roda está numa pedra solta.
func amostrar(ponto: Vector3, obstaculo: bool, saida: AmostraPiso) -> void:
	saida.agua = maxf(0.0, nivel_agua - ponto.y)
	if obstaculo:
		var escorrega: float = lerpf(1.0, _chuva["aderencia_pedra"], molhado)
		saida.pico = _pedra[0] * escorrega
		saida.deslizando = _pedra[1] * escorrega
		saida.rolamento = _pedra[2]
		saida.rigidez = _pedra[3]
		saida.lama = 0.0
		saida.profundidade_lama = 0.0
		saida.asfalto = 0.0
		saida.terra = 0.0
		saida.grama = 0.0
		saida.pedra = 1.0
		return
	var ix := clampi(roundi(ponto.x / celula + _meio), 0, lado - 1)
	var iz := clampi(roundi(ponto.z / celula + _meio), 0, lado - 1)
	var i := (iz * lado + ix) * 4
	var asfalto := _controle[i] / 255.0
	var lama := _controle[i + 1] / 255.0
	var pedra := _controle[i + 2] / 255.0
	var grama := _controle[i + 3] / 255.0
	var terra := maxf(0.0, 1.0 - asfalto - pedra - grama)
	var soma := asfalto + pedra + grama + terra
	var pico := (_asfalto[0] * asfalto + _pedra[0] * pedra + _grama[0] * grama + _terra[0] * terra) / soma
	var desl := (_asfalto[1] * asfalto + _pedra[1] * pedra + _grama[1] * grama + _terra[1] * terra) / soma
	var rola := (_asfalto[2] * asfalto + _pedra[2] * pedra + _grama[2] * grama + _terra[2] * terra) / soma
	var rigi := (_asfalto[3] * asfalto + _pedra[3] * pedra + _grama[3] * grama + _terra[3] * terra) / soma
	if molhado > 0.0:
		var solta: float = (_chuva["aderencia_asfalto"] * asfalto + _chuva["aderencia_pedra"] * pedra
			+ _chuva["aderencia_grama"] * grama + _chuva["aderencia_terra"] * terra) / soma
		pico *= lerpf(1.0, solta, molhado)
		desl *= lerpf(1.0, solta, molhado)
		lama = minf(1.0, lama * (1.0 + molhado * (_chuva["lama_cresce"] as float)) + molhado * terra / soma * (_chuva["lama_nova"] as float))
	# Uma camada fina de barro já escorrega como lama; a profundidade só decide o afundamento.
	var liso := smoothstep(0.03, 0.3, lama)
	saida.pico = lerpf(pico, _lama[0], liso)
	saida.deslizando = lerpf(desl, _lama[1], liso)
	saida.rolamento = lerpf(rola, _lama[2], liso)
	saida.rigidez = lerpf(rigi, _lama[3], liso)
	saida.lama = lama
	saida.profundidade_lama = lama * _profundidade_lama
	saida.asfalto = asfalto
	saida.pedra = pedra
	saida.grama = grama
	saida.terra = terra
