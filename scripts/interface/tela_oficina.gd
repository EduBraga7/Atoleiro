class_name TelaOficina
extends TelaBalcao
## Oficina do Nivaldo: melhorias do veículo em uso, compra e troca de veículo.

const FOTOS := "res://assets/texturas/veiculos/%s.jpg"
## Cargas citadas na ficha, na ordem do quadro da cooperativa.
const LEVA := [["sacas", "sacas de café"], ["telhas", "pilhas de telha"], ["toras", "toras"], ["gerador", "gerador"], ["caixas", "caixas de feira"]]

var _ficha: VBoxContainer


func montar() -> void:
	titulo = "OFICINA DO NIVALDO"
	abas = ["Melhorias", "Veículos"]
	paginas = [_melhorias, _veiculos]
	super()
	var folha := Papel.folha(34)
	por(folha, 950, 80, 910, 900)
	_ficha = VBoxContainer.new()
	_ficha.add_theme_constant_override("separation", 8)
	folha.add_child(_ficha)
	ir_para(0)


# ------------------------------------------------------------------ melhorias

func _melhorias() -> Button:
	var foco: Button = null
	_conteudo.add_child(Papel.texto("Serviço no %s, à vista: na oficina não tem fiado." % Config.ficha("nome"), 25, Papel.TINTA_FRACA))
	for id in Carreira.lista("melhoria"):
		_conteudo.add_child(Papel.risco())
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "nome"), 36, Papel.TINTA, Papel.F_FORTE))
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "texto"), 25, Papel.TINTA, Papel.F_MEDIA, true))
		_conteudo.add_child(Papel.texto(Carreira.melhoria(id, "resumo"), 26, Papel.VERDE, Papel.F_FORTE))
		var preco := Carreira.preco_melhoria(id)
		var b := Papel.botao("Instalado" if Carreira.tem(id) else _preco("Instalar por", preco), _comprar.bind(id), 28, 56)
		b.disabled = Carreira.tem(id) or Carreira.dinheiro < preco
		_conteudo.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	_mostrar(Carreira.veiculo)
	return foco


static func _preco(frase: String, preco: int) -> String:
	if Carreira.dinheiro < preco:
		return "%s  (faltam %s)" % [Carreira.reais(preco), Carreira.reais(preco - Carreira.dinheiro)]
	return "%s %s" % [frase, Carreira.reais(preco)]


func _comprar(id: String) -> void:
	if Carreira.comprar(id):
		tocar("catraca")
		jornada.salvar_ja()
		_refazer()


# ------------------------------------------------------------------ veículos

func _veiculos() -> Button:
	var foco: Button = null
	var ocupado := Carreira.atual != ""
	_conteudo.add_child(Papel.texto("Entregue a carga antes de trocar de veículo." if ocupado else "O que não está rodando fica guardado aqui no pátio, com o diesel e as peças dele.",
		25, Papel.TERRA if ocupado else Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	for id in Config.veiculos():
		_conteudo.add_child(Papel.risco())
		var em_uso := id == Carreira.veiculo
		var meu := Carreira.possui(id)
		var preco := Carreira.preco_veiculo(id)
		var cabeca := Papel.linha(Config.ficha("nome", id), Config.ficha("classe", id), 34, Papel.TINTA, Papel.F_FORTE)
		_conteudo.add_child(cabeca)
		_conteudo.add_child(Papel.texto(Config.ficha("texto", id), 24, Papel.TINTA, Papel.F_MEDIA, true))
		var frase := "Em uso"
		if meu and not em_uso:
			frase = "Sair com ele"
		elif not meu:
			frase = _preco("Comprar por", preco)
		var b := Papel.botao(frase, _usar.bind(id), 28, 56)
		b.set_meta("veiculo", id)
		# Em uso ou caro demais continua focável, para mostrar a ficha ao lado.
		if ocupado or em_uso or (not meu and Carreira.dinheiro < preco):
			b.modulate.a = 0.6
		b.focus_entered.connect(_mostrar.bind(id))
		_conteudo.add_child(b)
		if foco == null or (not em_uso and (meu or Carreira.dinheiro >= preco) and foco.modulate.a < 1.0):
			foco = b
	return foco


func _usar(id: String) -> void:
	if id == Carreira.veiculo or Carreira.atual != "" or (not Carreira.possui(id) and Carreira.dinheiro < Carreira.preco_veiculo(id)):
		tocar("papel", -10.0)
		return
	fechar_e("Pegando a chave" if Carreira.possui(id) else "Assinando o recibo", jornada.usar_veiculo.bind(id))


# ------------------------------------------------------------------ ficha ao lado

func _mostrar(id: String) -> void:
	limpar(_ficha)
	var foto := TextureRect.new()
	foto.texture = load(FOTOS % id)
	foto.custom_minimum_size = Vector2(842, 474)
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ficha.add_child(foto)
	_ficha.add_child(Papel.linha(Config.ficha("nome", id), Config.ficha("classe", id), 36, Papel.TINTA, Papel.F_FORTE))
	_ficha.add_child(Papel.linha("Peso e tanque", "%s t  ·  %d L" % [_virgula(Config.de_outro(id, "chassi", "massa") / 1000.0), int(Config.de_outro(id, "combustivel", "tanque_litros"))], 26))
	_ficha.add_child(Papel.linha("Guincho", "%s t  ·  %d m de cabo" % [_virgula(Config.de_outro(id, "guincho", "forca_max") / 9810.0), int(Config.de_outro(id, "guincho", "comprimento_max"))], 26))
	_ficha.add_child(Papel.linha("Diesel", "bebe %d%% do que bebe o Tropeiro" % roundi(float(Config.ficha("consumo", id)) * 100.0) if id != Config.PADRAO else "a medida dos outros", 26))
	var leva: Array[String] = []
	for c: Array in LEVA:
		var n := Carroceria.lugares(c[0], id).size()
		if n > 0:
			leva.append("%d %s" % [n, c[1] if n > 1 else (c[1] as String).replace("pilhas", "pilha")])
	_ficha.add_child(Papel.texto("Leva " + ", ".join(leva) + ".", 26, Papel.TINTA, Papel.F_MEDIA, true))
	var pecas: Array = Carreira.frota.get(id, {}).get("melhorias", [])
	if not pecas.is_empty():
		_ficha.add_child(Papel.texto("Com " + ", ".join(pecas.map(func(m: String) -> String: return (Carreira.melhoria(m, "nome") as String).to_lower())) + ".", 26, Papel.VERDE, Papel.F_FORTE, true))


static func _virgula(n: float) -> String:
	return ("%.1f" % n).replace(".", ",")
