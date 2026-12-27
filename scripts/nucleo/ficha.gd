class_name Ficha
extends RefCounted
## Números de um veículo: o arquivo dele por cima de fisica.cfg, vezes as melhorias que ele tem.
## Cada Caminhao carrega a sua, por isso vários veículos diferentes rodam ao mesmo tempo.

signal recarregada
## Virou outro veículo: quem tem peça montada (Caminhao) monta de novo.
signal vestiu

var id := ""
## Melhorias: "secao/chave" -> fator. Ficam por cima dos arquivos, nunca dentro deles.
var fatores := {}

## Pisos já com as melhorias de pneu: [pico, deslizando, rolamento, rigidez].
var asfalto: PackedFloat32Array
var terra: PackedFloat32Array
var pedra: PackedFloat32Array
var grama: PackedFloat32Array
var lama: PackedFloat32Array


func _init(qual: String, com := {}) -> void:
	id = qual
	fatores = com
	Config.recarregada.connect(_reler)
	_reler()


func _reler() -> void:
	asfalto = _piso("piso_asfalto")
	terra = _piso("piso_terra")
	pedra = _piso("piso_pedra")
	grama = _piso("piso_grama")
	lama = _piso("piso_lama")
	recarregada.emit()


func _piso(secao: String) -> PackedFloat32Array:
	return PackedFloat32Array([numero(secao, "pico"), numero(secao, "deslizando"), numero(secao, "rolamento"), numero(secao, "rigidez")])


func vestir(qual: String, com := {}) -> void:
	var trocou := qual != id
	id = qual
	fatores = com
	if trocou:
		vestiu.emit()
	_reler()


## Dado da seção [veiculo]: nome, preço, medidas do modelo.
func medida(chave: String) -> Variant:
	return Config.ficha(chave, id)


func ponto(chave: String) -> Vector3:
	return Config.ponto(chave, id)


## Valor em uso: o do arquivo vezes as melhorias.
func numero(secao: String, chave: String) -> float:
	return Config.de_outro(id, secao, chave) * float(fatores.get(secao + "/" + chave, 1.0))


func valor(secao: String, chave: String) -> Variant:
	return Config.valor(secao, chave, id)


func lista(secao: String, chave: String) -> PackedFloat32Array:
	return PackedFloat32Array(valor(secao, chave))
