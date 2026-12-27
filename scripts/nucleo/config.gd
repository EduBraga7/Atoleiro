extends Node
## Números da física: config/fisica.cfg e, por cima, o arquivo de cada veículo (config/veiculos/).
## `atual` é a ficha do veículo que o jogador dirige; as funções sem veículo falam dela. Autoload "Config".

## Os arquivos mudaram (F5 ou painel de debug).
signal recarregada
## O jogador passou a dirigir outro veículo.
signal vestiu

const CAMINHO := "res://config/fisica.cfg"
const VEICULOS := "res://config/veiculos/"
const PADRAO := "tropeiro"

var atual: Ficha
## Veículo em uso.
var veiculo: String:
	get:
		return atual.id

var _dados := ConfigFile.new()
var _fichas := {}
var _ordem: Array[String] = []


func _enter_tree() -> void:
	recarregar()
	atual = Ficha.new(PADRAO)


func recarregar() -> bool:
	var novo := _abrir(CAMINHO)
	var fichas := {}
	for nome in DirAccess.get_files_at(VEICULOS):
		if nome.ends_with(".cfg"):
			fichas[nome.trim_suffix(".cfg")] = _abrir(VEICULOS + nome)
	if novo == null or fichas.values().has(null):
		return false
	_dados = novo
	_fichas = fichas
	_ordem.assign(fichas.keys())
	_ordem.sort_custom(func(a: String, b: String) -> bool: return int(ficha("ordem", a)) < int(ficha("ordem", b)))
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


## O veículo dirigido vira outro, com as melhorias dele.
func vestir(id: String, fatores := {}) -> void:
	var trocou := id != atual.id
	atual.vestir(id, fatores)
	if trocou:
		vestiu.emit()


## O jogador passou para outro Caminhao do mundo.
func assumir(ficha_dele: Ficha) -> void:
	if atual != ficha_dele:
		atual = ficha_dele
		vestiu.emit()


## Todos os veículos, na ordem da oficina.
func veiculos() -> Array[String]:
	return _ordem.duplicate()


## Dado da seção [veiculo] do arquivo: nome, preço, medidas do modelo.
func ficha(chave: String, id := "") -> Variant:
	return (_fichas[id if id != "" else atual.id] as ConfigFile).get_value("veiculo", chave)


func ponto(chave: String, id := "") -> Vector3:
	return em_ponto(ficha(chave, id))


static func em_ponto(n: Array) -> Vector3:
	return Vector3(n[0], n[1], n[2])


func chaves(secao: String) -> PackedStringArray:
	return _dados.get_section_keys(secao)


## Valor em uso: o do arquivo vezes as melhorias compradas.
func numero(secao: String, chave: String) -> float:
	return atual.numero(secao, chave)


## Valor dos arquivos, sem melhorias (é o que o painel de debug mostra e grava).
func base(secao: String, chave: String) -> float:
	return float(valor(secao, chave))


## Um valor de outro veículo, sem melhorias.
func de_outro(id: String, secao: String, chave: String) -> float:
	return float(valor(secao, chave, id))


func multiplicar(fatores: Dictionary) -> void:
	atual.vestir(atual.id, fatores)


func valor(secao: String, chave: String, id := "") -> Variant:
	return _onde(secao, chave, id).get_value(secao, chave)


## O arquivo que manda nesse valor: o do veículo, se ele trocar; senão o geral.
func _onde(secao: String, chave: String, id := "") -> ConfigFile:
	var proprio: ConfigFile = _fichas[id if id != "" else atual.id]
	return proprio if proprio.has_section_key(secao, chave) else _dados


## Muda em memória, sem gravar.
func definir(secao: String, chave: String, novo_valor: float) -> void:
	_onde(secao, chave).set_value(secao, chave, novo_valor)
	recarregada.emit()


## Grava os números atuais, cada um no arquivo de onde veio.
func gravar() -> bool:
	return _regravar(CAMINHO, _dados) and _regravar(caminho_de(veiculo), _fichas[veiculo])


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
