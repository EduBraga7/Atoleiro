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
## A física também é cortada em pedaços (células), e só existe memória para os que já foram pisados:
## num mapa de 2 km o chão inteiro ocuparia 1 GB.
const PEDACO := 64
const AREA := PEDACO * PEDACO
const CRESCE := 16
## Desenho guardado na memória, no máximo tantos blocos; o mais longe sai e é refeito da física se
## alguém voltar lá. No arquivo vão só os mais perto.
const BLOCOS_NA_MEMORIA := 260
const BLOCOS_NO_ARQUIVO := 60
const MARCA := 0x53554C32

var textura: Texture2DArray
## Um pixel por bloco: camada do bloco em `textura` + 1, ou 0 se não está na placa.
var indice: ImageTexture

var _lado := 0
var _meio := 0.0
## Pedaços pisados, um atrás do outro, e onde começa cada um (-1 = chão virgem).
var _fundo: PackedFloat32Array
var _onde: PackedInt32Array
var _pedacos_lado := 0
var _usados := 0
var _blocos_lado := 0
## Bytes RG de 16 bits por bloco; só existe para bloco já pisado.
var _bytes := {}
var _sujos: Array[int] = []
var _camada_de := {}
var _livres: Array[int] = []
var _mapa_indice: Image
var _revisao := 0
var _indice_mudou := false
## Blocos de desenho que faltam refazer a partir da física.
var _refazer: Array[int] = []
var _foco := Vector2.ZERO


func preparar(metros: float, com_visual: bool) -> void:
	_lado = int(ceilf(metros / CELULA_FISICA))
	_meio = _lado * CELULA_FISICA * 0.5
	_pedacos_lado = _lado / PEDACO + 1
	_onde.resize(_pedacos_lado * _pedacos_lado)
	_onde.fill(-1)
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
	_onde.fill(-1)
	_usados = 0
	_refazer.clear()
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
	f.store_32(_usados)
	f.store_buffer(_onde.to_byte_array())
	if _usados > 0:
		f.store_buffer(_fundo.slice(0, _usados * AREA).to_byte_array())
	var perto := _bytes.keys()
	perto.sort_custom(func(a: int, b: int) -> bool: return _centro(a).distance_squared_to(_foco) < _centro(b).distance_squared_to(_foco))
	perto.resize(mini(perto.size(), BLOCOS_NO_ARQUIVO))
	f.store_32(perto.size())
	for bloco: int in perto:
		f.store_32(bloco)
		f.store_buffer(_bytes[bloco])
	return f.get_error() == OK


func ler(caminho: String) -> bool:
	if not FileAccess.file_exists(caminho):
		return false
	var f := FileAccess.open_compressed(caminho, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or f.get_32() != MARCA or f.get_32() != _lado:
		return false
	var usados := f.get_32()
	var onde := f.get_buffer(_onde.size() * 4).to_int32_array()
	var fundo_lido := f.get_buffer(usados * AREA * 4).to_float32_array()
	if onde.size() != _onde.size() or fundo_lido.size() != usados * AREA:
		return false
	_onde = onde
	_fundo = fundo_lido
	_usados = usados
	for n in f.get_32():
		var bloco := f.get_32()
		var dados := f.get_buffer(LADO_BLOCO * LADO_BLOCO * 4)
		if dados.size() != LADO_BLOCO * LADO_BLOCO * 4:
			return false
		# Sem janela não há textura para receber o desenho.
		if textura != null:
			_bytes[bloco] = dados
	return true


func _celula(ix: int, iz: int) -> float:
	var onde := _onde[(iz >> 6) * _pedacos_lado + (ix >> 6)]
	return 0.0 if onde < 0 else _fundo[onde + ((iz & 63) << 6) + (ix & 63)]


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
	if (ix & 63) < 63 and (iz & 63) < 63:
		# Quase sempre as quatro células moram no mesmo pedaço.
		var i := _onde[(iz >> 6) * _pedacos_lado + (ix >> 6)]
		if i < 0:
			return 0.0
		i += ((iz & 63) << 6) + (ix & 63)
		return lerpf(lerpf(_fundo[i], _fundo[i + 1], fx), lerpf(_fundo[i + PEDACO], _fundo[i + PEDACO + 1], fx), fz)
	return lerpf(lerpf(_celula(ix, iz), _celula(ix + 1, iz), fx), lerpf(_celula(ix, iz + 1), _celula(ix + 1, iz + 1), fx), fz)


## Memória para um pedaço que ninguém tinha pisado.
func _abrir_pedaco(p: int) -> int:
	if (_usados + 1) * AREA > _fundo.size():
		_fundo.resize(_fundo.size() + CRESCE * AREA)
	var de := _usados * AREA
	for i in AREA:
		_fundo[de + i] = 0.0
	_onde[p] = de
	_usados += 1
	return de


## Grava na física. `frente` é a direção de rolagem no plano; `meia` metade da largura do pneu.
func cavar(centro: Vector2, frente: Vector2, meia: float, comprido: float, prof: float, monte: float) -> void:
	var alcance := meia + 0.30
	var r := alcance + comprido
	var x0 := maxi(0, int((centro.x - r + _meio) / CELULA_FISICA))
	var x1 := mini(_lado - 1, int((centro.x + r + _meio) / CELULA_FISICA))
	var z0 := maxi(0, int((centro.y - r + _meio) / CELULA_FISICA))
	var z1 := mini(_lado - 1, int((centro.y + r + _meio) / CELULA_FISICA))
	for iz in range(z0, z1 + 1):
		var dz := (iz + 0.5) * CELULA_FISICA - _meio - centro.y
		for ix in range(x0, x1 + 1):
			var dx := (ix + 0.5) * CELULA_FISICA - _meio - centro.x
			if absf(dx * frente.x + dz * frente.y) > comprido:
				continue
			var lateral := absf(dz * frente.x - dx * frente.y)
			if lateral > alcance:
				continue
			var p := (iz >> 6) * _pedacos_lado + (ix >> 6)
			var i := _onde[p]
			if i < 0:
				i = _abrir_pedaco(p)
			i += ((iz & 63) << 6) + (ix & 63)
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
	_foco = foco
	_revisao += 1
	if _revisao >= QUADROS_REVISAO:
		_revisao = 0
		_revisar(foco)
	elif not _refazer.is_empty():
		_refazer_bloco(_refazer.pop_back())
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
	if mudou or _indice_mudou:
		_indice_mudou = false
		indice.update(_mapa_indice)


## Bloco pisado antes, que saiu da placa e voltou a ficar perto.
func _revisar(foco: Vector2) -> void:
	for bloco: int in _bytes:
		if not _camada_de.has(bloco) and _centro(bloco).distance_to(foco) < ALCANCE_VOLTA and not _sujos.has(bloco):
			_sujos.append(bloco)
	if _bytes.size() > BLOCOS_NA_MEMORIA:
		_esquecer_longe(foco)
	# Pedaço pisado na física, mas sem desenho: veio do arquivo ou o desenho já tinha sido esquecido.
	var metade := _blocos_lado * BLOCO_METROS * 0.5
	var alcance := ALCANCE_VOLTA * 0.7
	for bz in range(maxi(0, int((foco.y - alcance + metade) / BLOCO_METROS)), mini(_blocos_lado - 1, int((foco.y + alcance + metade) / BLOCO_METROS)) + 1):
		for bx in range(maxi(0, int((foco.x - alcance + metade) / BLOCO_METROS)), mini(_blocos_lado - 1, int((foco.x + alcance + metade) / BLOCO_METROS)) + 1):
			var bloco := bz * _blocos_lado + bx
			if not _bytes.has(bloco) and not _refazer.has(bloco) and _pisado(bx, bz):
				_refazer.append(bloco)


## Um bloco do desenho cobre 2 x 2 pedaços da física.
func _pisado(bx: int, bz: int) -> bool:
	for k in 4:
		var px := bx * 2 + k % 2
		var pz := bz * 2 + k / 2
		if px < _pedacos_lado and pz < _pedacos_lado and _onde[pz * _pedacos_lado + px] >= 0:
			return true
	return false


## Sem as garras, mas com o sulco no lugar certo: monta a 12,5 cm e amplia.
func _refazer_bloco(bloco: int) -> void:
	if _bytes.has(bloco):
		return
	const M := 130
	var cru := PackedByteArray()
	cru.resize(M * M * 4)
	var x0 := bloco % _blocos_lado * 128 - 1
	var z0 := bloco / _blocos_lado * 128 - 1
	for iz in M:
		for ix in M:
			var cx := x0 + ix
			var cz := z0 + iz
			if cx < 0 or cz < 0 or cx >= _lado or cz >= _lado:
				continue
			var v := _celula(cx, cz)
			if v != 0.0:
				var i := (iz * M + ix) * 4
				cru.encode_half(i, v)
				cru.encode_half(i + 2, clampf(absf(v) * 12.0, 0.0, 0.8))
	var imagem := Image.create_from_data(M, M, false, Image.FORMAT_RGH, cru)
	imagem.resize(M * 2, M * 2, Image.INTERPOLATE_BILINEAR)
	_bytes[bloco] = imagem.get_region(Rect2i(1, 1, LADO_BLOCO, LADO_BLOCO)).get_data()
	_sujos.append(bloco)


func _esquecer_longe(foco: Vector2) -> void:
	var todos := _bytes.keys()
	todos.sort_custom(func(a: int, b: int) -> bool: return _centro(a).distance_squared_to(foco) > _centro(b).distance_squared_to(foco))
	for i in 20:
		var bloco: int = todos[i]
		_bytes.erase(bloco)
		_sujos.erase(bloco)
		if _camada_de.has(bloco):
			_livres.append(_camada_de[bloco])
			_camada_de.erase(bloco)
			_marcar(bloco, 0)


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
	_indice_mudou = true
	_mapa_indice.set_pixel(bloco % _blocos_lado, bloco / _blocos_lado, Color8(valor, 0, 0))


func _centro(bloco: int) -> Vector2:
	var meio := _blocos_lado * 0.5 - 0.5
	return Vector2(bloco % _blocos_lado - meio, bloco / _blocos_lado - meio) * BLOCO_METROS
