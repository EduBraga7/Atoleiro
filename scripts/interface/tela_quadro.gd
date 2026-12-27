class_name TelaQuadro
extends TelaBalcao
## Quadro de serviços de uma base: a lista à esquerda; a rota no mapa e o recado à direita.

const NOMES_TEMPO := ["tempo firme", "garoa", "temporal"]
const NOMES_HORA := ["De manhã", "Ao meio-dia", "Fim de tarde", "De noite"]

var _base := ""
var _escolhida := ""
var _mapa: MapaPapel
var _detalhe: VBoxContainer


func _init(da_jornada: Jornada, base: String) -> void:
	super(da_jornada)
	_base = base


func montar() -> void:
	titulo = (Carreira.valor("quadro_" + _base, "nome") as String).to_upper()
	paginas = [_servicos]
	super()
	_mapa = MapaPapel.new(jornada)
	por(_mapa, 940, 50, 940, 470)
	var folha := Papel.folha(32)
	por(folha, 940, 535, 940, 455)
	_detalhe = VBoxContainer.new()
	_detalhe.add_theme_constant_override("separation", 8)
	folha.add_child(_detalhe)
	_escolhida = Carreira.atual if Carreira.atual != "" else _sugerir()
	ir_para(0)


## A mais nova ainda não feita que cabe no veículo; senão, a primeira aberta.
func _sugerir() -> String:
	var ids := Carreira.do_quadro(_base)
	var abertas := ids.filter(Carreira.disponivel)
	for bom: Callable in [func(id: String) -> bool: return Carreira.vezes(id) == 0 and Carreira.cabe(id), Carreira.cabe]:
		var servem := abertas.filter(bom)
		if not servem.is_empty():
			return servem[0]
	return abertas[0] if not abertas.is_empty() else ids[0]


func _servicos() -> Button:
	var foco: Button = null
	_conteudo.add_child(Papel.texto(Carreira.valor("quadro_" + _base, "frase"), 26, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	_conteudo.add_child(Papel.risco())
	if Carreira.atual != "":
		_conteudo.add_child(Papel.texto("EM ANDAMENTO", 24, Papel.TERRA, Papel.F_FORTE))
		_conteudo.add_child(Papel.linha(Carreira.entrega(Carreira.atual, "nome"), Carreira.reais(Carreira.frete(Carreira.atual)), 32, Papel.TINTA, Papel.F_FORTE))
		_conteudo.add_child(Papel.texto("Um serviço de cada vez: termine este para pegar outro.", 25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
		_conteudo.add_child(Papel.botao("%s  (%s)" % ["Desistir do socorro" if Carreira.e_socorro(Carreira.atual) else "Devolver a carga",
			Carreira.reais(-int(Carreira.valor("resgate", "desistir")))], func() -> void: fechar_e("Desfazendo o combinado", jornada.desistir), 26, 54))
	else:
		for id in Carreira.do_quadro(_base):
			var b := _cartao(id)
			_conteudo.add_child(b)
			if id == _escolhida:
				Papel.marcar_item(b)
				foco = b
	_conteudo.add_child(Papel.risco())
	var tr := jornada.caminhao().transmissao
	_conteudo.add_child(Papel.linha("Ao volante: %s" % Config.ficha("nome"), "%d L no tanque" % roundi(tr.combustivel), 26, Papel.TINTA, Papel.F_FORTE))
	var rota := _detalhar()
	return rota if rota != null and (Carreira.atual != "" or _veio_da_lista) else foco


var _veio_da_lista := false


func _cartao(id: String) -> Button:
	var aberta := Carreira.disponivel(id)
	var n := Carreira.vezes(id)
	var embaixo := ""
	if n > 0 and not aberta:
		embaixo = "Feito. Este não se repete"
	elif not aberta:
		var antes := Carreira.precisa(id).filter(func(p: String) -> bool: return Carreira.vezes(p) == 0)
		embaixo = "Abre depois de: %s" % ", ".join(antes.map(func(p: String) -> String: return Carreira.entrega(p, "nome")))
	elif Carreira.e_socorro(id):
		embaixo = "Socorro  ·  %s" % Carreira.entrega(id, "destino")
	else:
		var carga: String = Carreira.entrega(id, "carga")
		embaixo = "%s  ·  %s" % [Carreira.entrega(id, "destino"), "%s, %s t" % [Carroceria.nome_de(carga).to_lower(), ("%.1f" % (Carroceria.peso_de(carga) / 1000.0)).replace(".", ",")] \
			if Carreira.cabe(id) else "não dá com o %s" % Config.ficha("nome")]
	var b := Papel.cartao([[Carreira.entrega(id, "nome"), 30, true, false], [embaixo, 22, false, false],
		[Carreira.reais(Carreira.frete(id)) if aberta else "", 31, true, true], ["feito %d×" % n if n > 0 and aberta else "", 20, false, true]], _escolher.bind(id), 66)
	b.disabled = not aberta
	return b


## Recado, tempo e rotas do serviço escolhido. Devolve o primeiro botão de rota que dá para usar.
func _detalhar() -> Button:
	limpar(_detalhe)
	var id := _escolhida
	_detalhe.add_child(Papel.texto("%s: “%s”" % [Carreira.entrega(id, "quem"), Carreira.entrega(id, "recado")], 24, Papel.TINTA, Papel.F_MEDIA, true))
	_detalhe.add_child(Papel.texto("%s, %s.%s" % [NOMES_HORA[int(Carreira.entrega(id, "hora"))], NOMES_TEMPO[int(Carreira.entrega(id, "tempo"))],
		"  " + _quem_leva(id) if not Carreira.cabe(id) else ""], 24, Papel.TERRA, Papel.F_FORTE, true))
	var foco: Button = null
	var rotas: Array = Carreira.entrega(id, "rotas")
	for i in rotas.size():
		var r: Array = rotas[i]
		var pontos := jornada.tracar(id, i)
		var marcada := Carreira.atual != "" and Carreira.rota == i
		var b := Papel.cartao([[("Marcada: " if marcada else ("Aceitar e carregar: " if not Carreira.e_socorro(id) else "Aceitar: ") if Carreira.atual == "" else "") + str(r[0]), 27, true, false], [r[3], 21, false, false],
			["%s  ·  ~%d L" % [TelaMapa.distancia(Estradas.comprimento(pontos)), roundi(jornada.estradas.litros(pontos) * float(Config.ficha("consumo")))], 24, true, true],
			[["risco baixo", "risco médio", "risco alto"][int(r[2]) - 1], 21, false, true]], _carregar.bind(i), 64)
		b.disabled = not Carreira.cabe(id) or not (Carreira.disponivel(id) or id == Carreira.atual)
		b.focus_entered.connect(_mostrar_rota.bind(i))
		_detalhe.add_child(b)
		if not b.disabled and (foco == null or marcada):
			foco = b
	_mostrar_rota(Carreira.rota if Carreira.atual != "" else 0)
	return foco


## Que veículos servem: os da frota primeiro.
func _quem_leva(id: String) -> String:
	var servem := Config.veiculos().filter(func(v: String) -> bool: return Carreira.cabe(id, v))
	var meus := servem.filter(Carreira.possui)
	var nomes := (meus if not meus.is_empty() else servem).map(func(v: String) -> String: return Config.ficha("nome", v))
	return ("Volte aqui com: %s." if not meus.is_empty() else "Precisa de um destes: %s.") % " ou ".join(nomes)


func _mostrar_rota(i: int) -> void:
	_mapa.destino = jornada.fim_de(_escolhida)
	_mapa.rota = jornada.tracar(_escolhida, i)
	_mapa.enquadrar(_mapa.rota)


func _escolher(id: String) -> void:
	_escolhida = id
	_veio_da_lista = true
	tocar("papel", -10.0)
	_refazer()


func _carregar(i: int) -> void:
	if Carreira.atual != "":
		jornada.marcar_rota(i)
		tocar("papel", -10.0)
		_refazer()
		return
	fechar_e("Combinado" if Carreira.e_socorro(_escolhida) else "Carregando", jornada.aceitar.bind(_escolhida, i))
