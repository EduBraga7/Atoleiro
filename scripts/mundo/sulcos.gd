class_name Sulcos
extends RefCounted
## Memória do chão: onde cada roda passou, quanto fundo e quão revirado está.
##
## Há dois mapas. O da física (12,5 cm) é gravado só atrás da roda: a roda sente o que JÁ foi
## cavado, não o que ela mesma está cavando. O do visual (6,25 cm) é gravado debaixo da roda, na
## hora, com o desenho das garras. Profundidade positiva = cavado, negativa = barro empurrado.

const CELULA_FISICA := 0.125
const CELULA_VISUAL := 0.0625
## O visual é cortado em blocos: por quadro só sobe para a placa o bloco que mudou.
const BLOCO := 256
const BORDA := 1
const LADO_BLOCO := BLOCO + BORDA * 2
const BLOCO_METROS := BLOCO * CELULA_VISUAL
const ENVIOS_POR_QUADRO := 2
## A placa guarda só os blocos perto do caminhão (~51 MB); o resto espera na memória comum.
const CAMADAS := 192
const ALCANCE_VOLTA := 100.0
const QUADROS_REVISAO := 30
const PASSO_GARRA := 0.21
## Lado do pedaço guardado (células da física) e assinatura do arquivo.
const PEDACO := 64
const MARCA := 0x53554C31

var textura: Texture2DArray
## Um pixel por bloco: camada do bloco em `textura` + 1, ou 0 se não está na placa.
var indice: ImageTexture

var _lado := 0
var _meio := 0.0
var _fundo: PackedFloat32Array
var _blocos_lado := 0
## Bytes RG de 16 bits por bloco; só existe para bloco já pisado.
var _bytes := {}
var _sujos: Array[int] = []
var _camada_de := {}
var _livres: Array[int] = []
var _mapa_indice: Image
var _revisao := 0
## Pedaços do mapa da física já pisados, para guardar só o que mudou.
var _pisados := {}


func preparar(metros: float, com_visual: bool) -> void:
	_lado = int(ceilf(metros / CELULA_FISICA))
	_meio = _lado * CELULA_FISICA * 0.5
	_fundo.resize(_lado * _lado)
	_blocos_lado = int(ceilf(metros / BLOCO_METROS))
	if not com_visual:
		return
	var vazia := Image.create_empty(LADO_BLOCO, LADO_BLOCO, false, Image.FORMAT_RGH)
	var camadas: Array[Image] = []
	var total := mini(CAMADAS, _blocos_lado * _blocos_lado)
	for i in total:
		camadas.append(vazia)
		_livres.append(total - 1 - i)
	textura = Texture2DArray.new()
	textura.create_from_images(camadas)
	_mapa_indice = Image.create_empty(_blocos_lado, _blocos_lado, false, Image.FORMAT_R8)
	indice = ImageTexture.create_from_image(_mapa_indice)


## Deixa o chão como novo.
func alisar() -> void:
	_fundo.fill(0.0)
	for bloco: int in _bytes:
		(_bytes[bloco] as PackedByteArray).fill(0)
		if not _sujos.has(bloco):
			_sujos.append(bloco)


## Guarda o chão num arquivo: só os pedaços pisados, comprimidos.
func gravar(caminho: String) -> bool:
	var f := FileAccess.open_compressed(caminho, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_32(MARCA)
	f.store_32(_lado)
	f.store_32(_pisados.size())
	for p: int in _pisados:
		f.store_32(p)
		for linha in PEDACO:
			var de := (p / 4096 * PEDACO + linha) * _lado + p % 4096 * PEDACO
			f.store_buffer(_fundo.slice(de, de + PEDACO).to_byte_array())
	f.store_32(_bytes.size())
	for bloco: int in _bytes:
		f.store_32(bloco)
		f.store_buffer(_bytes[bloco])
	return f.get_error() == OK


func ler(caminho: String) -> bool:
	if not FileAccess.file_exists(caminho):
		return false
	var f := FileAccess.open_compressed(caminho, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != MARCA or f.get_32() != _lado:
		return false
	for n in f.get_32():
		var p := f.get_32()
		_pisados[p] = true
		for linha in PEDACO:
			var de := (p / 4096 * PEDACO + linha) * _lado + p % 4096 * PEDACO
			var valores := f.get_buffer(PEDACO * 4).to_float32_array()
			if valores.size() != PEDACO or de + PEDACO > _fundo.size():
				return false
			for i in PEDACO:
				_fundo[de + i] = valores[i]
	for n in f.get_32():
		var bloco := f.get_32()
		var dados := f.get_buffer(LADO_BLOCO * LADO_BLOCO * 4)
		if dados.size() != LADO_BLOCO * LADO_BLOCO * 4:
			return false
		# Sem janela não há textura para receber o desenho.
		if textura != null:
			_bytes[bloco] = dados
	return true


## Profundidade gravada (m) naquele ponto, interpolada.
func fundo(x: float, z: float) -> float:
	var fx := (x + _meio) / CELULA_FISICA - 0.5
	var fz := (z + _meio) / CELULA_FISICA - 0.5
	var ix := int(fx)
	var iz := int(fz)
	if ix < 0 or iz < 0 or ix > _lado - 2 or iz > _lado - 2:
		return 0.0
	fx -= ix
	fz -= iz
	var i := iz * _lado + ix
	return lerpf(lerpf(_fundo[i], _fundo[i + 1], fx), lerpf(_fundo[i + _lado], _fundo[i + _lado + 1], fx), fz)


## Grava na física. `frente` é a direção de rolagem no plano; `meia` metade da largura do pneu.
func cavar(centro: Vector2, frente: Vector2, meia: float, comprido: float, prof: float, monte: float) -> void:
	var alcance := meia + 0.30
	var r := alcance + comprido
	var x0 := maxi(0, int((centro.x - r + _meio) / CELULA_FISICA))
	var x1 := mini(_lado - 1, int((centro.x + r + _meio) / CELULA_FISICA))
	var z0 := maxi(0, int((centro.y - r + _meio) / CELULA_FISICA))
	var z1 := mini(_lado - 1, int((centro.y + r + _meio) / CELULA_FISICA))
	for pz in range(z0 / PEDACO, z1 / PEDACO + 1):
		for px in range(x0 / PEDACO, x1 / PEDACO + 1):
			_pisados[pz * 4096 + px] = true
	for iz in range(z0, z1 + 1):
		var dz := (iz + 0.5) * CELULA_FISICA - _meio - centro.y
		for ix in range(x0, x1 + 1):
			var dx := (ix + 0.5) * CELULA_FISICA - _meio - centro.x
			if absf(dx * frente.x + dz * frente.y) > comprido:
				continue
			var lateral := absf(dz * frente.x - dx * frente.y)
			if lateral > alcance:
				continue
			var i := iz * _lado + ix
			var atual := _fundo[i]
			var novo := prof * smoothstep(meia + 0.09, meia - 0.05, lateral)
			if novo > 0.004:
				if novo > atual:
					_fundo[i] = novo
			elif atual <= 0.0:
				_fundo[i] = minf(atual, -monte * smoothstep(alcance, meia + 0.10, lateral))


## Grava no visual, com garras. `fase` = metros rodados; `revirado` de 0 a 1.
func desenhar(centro: Vector2, frente: Vector2, meia: float, comprido: float, prof: float, monte: float,
		revirado: float, fase: float, garra: float) -> void:
	if textura == null:
		return
	var alcance := meia + 0.30
	var r := Vector2(absf(frente.x) * comprido + absf(frente.y) * alcance, absf(frente.y) * comprido + absf(frente.x) * alcance)
	var metade := _blocos_lado * BLOCO_METROS * 0.5
	var ini := (centro - r + Vector2(metade, metade)) / CELULA_VISUAL
	var fim := (centro + r + Vector2(metade, metade)) / CELULA_VISUAL
	# A borda de um bloco repete as células do vizinho: por isso o alcance cresce 1 de cada lado.
	for bz in range(maxi(0, int(ini.y - BORDA) / BLOCO), mini(_blocos_lado - 1, int(fim.y + BORDA) / BLOCO) + 1):
		for bx in range(maxi(0, int(ini.x - BORDA) / BLOCO), mini(_blocos_lado - 1, int(fim.x + BORDA) / BLOCO) + 1):
			_desenhar_bloco(bx, bz, ini, fim, metade, centro, frente, meia, comprido, prof, monte, revirado, fase, garra)


func _desenhar_bloco(bx: int, bz: int, ini: Vector2, fim: Vector2, metade: float, centro: Vector2, frente: Vector2,
		meia: float, comprido: float, prof: float, monte: float, revirado: float, fase: float, garra: float) -> void:
	var bloco := bz * _blocos_lado + bx
	if not _bytes.has(bloco):
		var novo := PackedByteArray()
		novo.resize(LADO_BLOCO * LADO_BLOCO * 4)
		_bytes[bloco] = novo
	var dados: PackedByteArray = _bytes[bloco]
	# Tira do dicionário enquanto escreve: com duas referências cada escrita copiaria o bloco.
	_bytes[bloco] = null
	var alcance := meia + 0.30
	var bx0 := bx * BLOCO
	var bz0 := bz * BLOCO
	for iz in range(maxi(int(ini.y), bz0 - BORDA), mini(int(fim.y), bz0 + BLOCO - 1 + BORDA) + 1):
		var dz := (iz + 0.5) * CELULA_VISUAL - metade - centro.y
		for ix in range(maxi(int(ini.x), bx0 - BORDA), mini(int(fim.x), bx0 + BLOCO - 1 + BORDA) + 1):
			var dx := (ix + 0.5) * CELULA_VISUAL - metade - centro.x
			var ao_longo := dx * frente.x + dz * frente.y
			if absf(ao_longo) > comprido:
				continue
			var lateral := absf(dz * frente.x - dx * frente.y)
			if lateral > alcance:
				continue
			var onde := ((iz - bz0 + BORDA) * LADO_BLOCO + ix - bx0 + BORDA) * 4
			var atual := dados.decode_half(onde)
			var dentro := smoothstep(meia + 0.07, meia - 0.03, lateral)
			if dentro > 0.02:
				# Garra em V: o gomo do pneu deixa um dente a cada passo.
				var dente := sin((fase + ao_longo + lateral * 0.7) * TAU / PASSO_GARRA)
				var alvo := (prof + garra * clampf(dente * 1.6, -1.0, 1.0)) * dentro
				# Quem passa por último refaz o desenho das garras no fundo do sulco.
				if alvo > atual - garra * 2.2:
					dados.encode_half(onde, maxf(alvo, atual - garra * 2.0))
				dados.encode_half(onde + 2, maxf(dados.decode_half(onde + 2), revirado * dentro))
			elif atual <= 0.002:
				var crista := smoothstep(alcance, meia + 0.13, lateral)
				dados.encode_half(onde, minf(atual, -monte * crista))
				dados.encode_half(onde + 2, maxf(dados.decode_half(onde + 2), revirado * crista * 0.6))
	_bytes[bloco] = dados
	if not _sujos.has(bloco):
		_sujos.append(bloco)


## Sobe para a placa de vídeo os blocos mexidos. Chamar uma vez por quadro.
func enviar(foco: Vector2) -> void:
	if textura == null:
		return
	_revisao += 1
	if _revisao >= QUADROS_REVISAO:
		_revisao = 0
		_revisar(foco)
	var mudou := false
	for i in mini(ENVIOS_POR_QUADRO, _sujos.size()):
		var bloco: int = _sujos.pop_front()
		if not _camada_de.has(bloco):
			if _livres.is_empty():
				_despejar_mais_longe(foco)
			_camada_de[bloco] = _livres.pop_back()
			_marcar(bloco, int(_camada_de[bloco]) + 1)
			mudou = true
		textura.update_layer(Image.create_from_data(LADO_BLOCO, LADO_BLOCO, false, Image.FORMAT_RGH, _bytes[bloco]), _camada_de[bloco])
	if mudou:
		indice.update(_mapa_indice)


## Bloco pisado antes, que saiu da placa e voltou a ficar perto.
func _revisar(foco: Vector2) -> void:
	for bloco: int in _bytes:
		if not _camada_de.has(bloco) and _centro(bloco).distance_to(foco) < ALCANCE_VOLTA and not _sujos.has(bloco):
			_sujos.append(bloco)


func _despejar_mais_longe(foco: Vector2) -> void:
	var pior := -1
	var maior := -1.0
	for bloco: int in _camada_de:
		var d := _centro(bloco).distance_squared_to(foco)
		if d > maior:
			maior = d
			pior = bloco
	_livres.append(_camada_de[pior])
	_camada_de.erase(pior)
	_marcar(pior, 0)


func _marcar(bloco: int, valor: int) -> void:
	_mapa_indice.set_pixel(bloco % _blocos_lado, bloco / _blocos_lado, Color8(valor, 0, 0))


func _centro(bloco: int) -> Vector2:
	var meio := _blocos_lado * 0.5 - 0.5
	return Vector2(bloco % _blocos_lado - meio, bloco / _blocos_lado - meio) * BLOCO_METROS
