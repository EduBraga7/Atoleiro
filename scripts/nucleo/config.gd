extends Node
## Números da física. Lê config/fisica.cfg, põe por cima o arquivo do veículo em uso
## (config/veiculos/) e as melhorias, e avisa quem usa quando algo muda. Autoload "Config".

signal recarregada
## Trocou de veículo: quem tem peça montada (Caminhao) monta de novo.
signal vestiu

const CAMINHO := "res://config/fisica.cfg"
const VEICULOS := "res://config/veiculos/"
const PADRAO := "tropeiro"

## Veículo em uso.
var veiculo := PADRAO

var _dados := ConfigFile.new()
var _do_veiculo := ConfigFile.new()
## Melhorias: "secao/chave" -> fator. Ficam por cima dos arquivos, nunca dentro deles.
var _fatores := {}
## Fichas já lidas de outros veículos (preço, nome, medidas).
var _fichas := {}


func _enter_tree() -> void:
	recarregar()


func recarregar() -> bool:
	var novo := _abrir(CAMINHO)
	var proprio := _abrir(caminho_de(veiculo))
	if novo == null or proprio == null:
		return false
	_dados = novo
	_do_veiculo = proprio
	_fichas.clear()
	recarregada.emit()
	return true


func _abrir(caminho: String) -> ConfigFile:
	var arquivo := ConfigFile.new()
	var erro := arquivo.load(caminho)
	if erro != OK:
		push_error("Falha ao ler %s (erro %d); mantendo valores atuais." % [caminho, erro])
		return null
	return arquivo


static func caminho_de(id: String) -> String:
	return "%s%s.cfg" % [VEICULOS, id]


## Passa a usar outro veículo, com as melhorias dele.
func vestir(id: String, fatores := {}) -> void:
	var proprio := _abrir(caminho_de(id))
	if proprio == null:
		return
	var trocou := id != veiculo
	veiculo = id
	_do_veiculo = proprio
	_fatores = fatores
	if trocou:
		vestiu.emit()
	recarregada.emit()


## Todos os veículos, na ordem da oficina.
func veiculos() -> Array[String]:
	var ids: Array[String] = []
	for nome in DirAccess.get_files_at(VEICULOS):
		if nome.ends_with(".cfg"):
			ids.append(nome.trim_suffix(".cfg"))
	ids.sort_custom(func(a: String, b: String) -> bool: return int(ficha("ordem", a)) < int(ficha("ordem", b)))
	return ids


## Dado da seção [veiculo] do arquivo: nome, preço, medidas do modelo.
func ficha(chave: String, id := "") -> Variant:
	if id == "" or id == veiculo:
		return _do_veiculo.get_value("veiculo", chave)
	if not _fichas.has(id):
		_fichas[id] = _abrir(caminho_de(id))
	return (_fichas[id] as ConfigFile).get_value("veiculo", chave)


func ponto(chave: String, id := "") -> Vector3:
	return em_ponto(ficha(chave, id))


static func em_ponto(n: Array) -> Vector3:
	return Vector3(n[0], n[1], n[2])


func chaves(secao: String) -> PackedStringArray:
	return _dados.get_section_keys(secao)


## Valor em uso: o do arquivo vezes as melhorias compradas.
func numero(secao: String, chave: String) -> float:
	return base(secao, chave) * float(_fatores.get(secao + "/" + chave, 1.0))


## Valor dos arquivos, sem melhorias (é o que o painel de debug mostra e grava).
func base(secao: String, chave: String) -> float:
	return float(valor(secao, chave))


## Um valor de outro veículo, sem trocar para ele (as telas comparam).
func de_outro(id: String, secao: String, chave: String) -> float:
	if id == veiculo:
		return base(secao, chave)
	ficha("nome", id)
	return float((_fichas[id] as ConfigFile).get_value(secao, chave, _dados.get_value(secao, chave)))


func multiplicar(fatores: Dictionary) -> void:
	_fatores = fatores
	recarregada.emit()


func lista(secao: String, chave: String) -> PackedFloat32Array:
	return PackedFloat32Array(valor(secao, chave))


func valor(secao: String, chave: String) -> Variant:
	return _onde(secao, chave).get_value(secao, chave)


## O arquivo que manda nesse valor: o do veículo, se ele trocar; senão o geral.
func _onde(secao: String, chave: String) -> ConfigFile:
	return _do_veiculo if _do_veiculo.has_section_key(secao, chave) else _dados


## Muda em memória, sem gravar.
func definir(secao: String, chave: String, novo_valor: float) -> void:
	_onde(secao, chave).set_value(secao, chave, novo_valor)
	recarregada.emit()


## Grava os números atuais, cada um no arquivo de onde veio.
func gravar() -> bool:
	return _regravar(CAMINHO, _dados) and _regravar(caminho_de(veiculo), _do_veiculo)


## Troca só o valor de cada linha, para não perder os comentários (ConfigFile.save() apagaria todos).
func _regravar(caminho: String, dados: ConfigFile) -> bool:
	var linhas := FileAccess.get_file_as_string(caminho).split("\n")
	var secao := ""
	for i in linhas.size():
		var linha := linhas[i].strip_edges()
		if linha.begins_with("["):
			secao = linha.trim_prefix("[").trim_suffix("]")
		elif secao != "veiculo" and not linha.is_empty() and not linha.begins_with(";"):
			var chave := linha.get_slice("=", 0).strip_edges()
			var atual: Variant = dados.get_value(secao, chave)
			if atual is float or atual is int:
				linhas[i] = "%s=%s" % [chave, _formatar(float(atual))]
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	if arquivo == null:
		push_error("Não foi possível gravar %s" % caminho)
		return false
	arquivo.store_string("\n".join(linhas))
	return true


func _formatar(n: float) -> String:
	var texto := String.num(n, 5)
	return texto if texto.contains(".") else texto + ".0"
