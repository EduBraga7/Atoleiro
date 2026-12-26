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
const PASSO_GARRA := 0.21

var textura: Texture2DArray

var _lado := 0
var _meio := 0.0
var _fundo: PackedFloat32Array
var _blocos_lado := 0
## Bytes RG de 16 bits por bloco; só existe para bloco já pisado.
var _bytes := {}
var _sujos: Array[int] = []


func preparar(metros: float, com_visual: bool) -> void:
	_lado = int(ceilf(metros / CELULA_FISICA))
	_meio = _lado * CELULA_FISICA * 0.5
	_fundo.resize(_lado * _lado)
	_blocos_lado = int(ceilf(metros / BLOCO_METROS))
	if not com_visual:
		return
	var vazia := Image.create_empty(LADO_BLOCO, LADO_BLOCO, false, Image.FORMAT_RGH)
	var camadas: Array[Image] = []
	for i in _blocos_lado * _blocos_lado:
		camadas.append(vazia)
	textura = Texture2DArray.new()
	textura.create_from_images(camadas)


## Deixa o chão como novo.
func alisar() -> void:
	_fundo.fill(0.0)
	for bloco: int in _bytes:
		(_bytes[bloco] as PackedByteArray).fill(0)
		if not _sujos.has(bloco):
			_sujos.append(bloco)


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
func enviar() -> void:
	if textura == null:
		return
	for i in mini(ENVIOS_POR_QUADRO, _sujos.size()):
		var bloco: int = _sujos.pop_front()
		textura.update_layer(Image.create_from_data(LADO_BLOCO, LADO_BLOCO, false, Image.FORMAT_RGH, _bytes[bloco]), bloco)
