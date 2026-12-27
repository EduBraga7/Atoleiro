extends Node
## Lê config/fisica.cfg e avisa quem usa quando algo muda. Autoload "Config".

signal recarregada

const CAMINHO := "res://config/fisica.cfg"

var _dados := ConfigFile.new()
## Melhorias do caminhão: "secao/chave" -> fator. Ficam por cima do arquivo, nunca dentro dele.
var _fatores := {}


func _enter_tree() -> void:
	recarregar()


func recarregar() -> bool:
	var novo := ConfigFile.new()
	var erro := novo.load(CAMINHO)
	if erro != OK:
		push_error("Falha ao ler %s (erro %d); mantendo valores atuais." % [CAMINHO, erro])
		return false
	_dados = novo
	recarregada.emit()
	return true


func secoes() -> PackedStringArray:
	return _dados.get_sections()


func chaves(secao: String) -> PackedStringArray:
	return _dados.get_section_keys(secao)


## Valor em uso: o do arquivo vezes as melhorias compradas.
func numero(secao: String, chave: String) -> float:
	return base(secao, chave) * float(_fatores.get(secao + "/" + chave, 1.0))


## Valor do arquivo, sem melhorias (é o que o painel de debug mostra e grava).
func base(secao: String, chave: String) -> float:
	return float(_dados.get_value(secao, chave))


func multiplicar(fatores: Dictionary) -> void:
	_fatores = fatores
	recarregada.emit()


func lista(secao: String, chave: String) -> PackedFloat32Array:
	return PackedFloat32Array(_dados.get_value(secao, chave))


func valor(secao: String, chave: String) -> Variant:
	return _dados.get_value(secao, chave)


## Muda em memória, sem gravar.
func definir(secao: String, chave: String, novo_valor: float) -> void:
	_dados.set_value(secao, chave, novo_valor)
	recarregada.emit()


## Grava os números atuais trocando só o valor de cada linha, para não perder os comentários
## (ConfigFile.save() apagaria todos).
func gravar() -> bool:
	var linhas := FileAccess.get_file_as_string(CAMINHO).split("\n")
	var secao := ""
	for i in linhas.size():
		var linha := linhas[i].strip_edges()
		if linha.begins_with("["):
			secao = linha.trim_prefix("[").trim_suffix("]")
		elif not linha.is_empty() and not linha.begins_with(";"):
			var chave := linha.get_slice("=", 0).strip_edges()
			var atual: Variant = _dados.get_value(secao, chave)
			if atual is float or atual is int:
				linhas[i] = "%s=%s" % [chave, _formatar(float(atual))]
	var arquivo := FileAccess.open(CAMINHO, FileAccess.WRITE)
	if arquivo == null:
		push_error("Não foi possível gravar %s" % CAMINHO)
		return false
	arquivo.store_string("\n".join(linhas))
	return true


func _formatar(n: float) -> String:
	var texto := String.num(n, 5)
	return texto if texto.contains(".") else texto + ".0"
