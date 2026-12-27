class_name TelaApoio
extends TelaPapel
## Parado ao lado de outro veículo: consertar com peça, passar diesel, cruzar o cabo ou trocar de volante.

const FOTOS := "res://assets/texturas/veiculos/%s.jpg"

var _outro: Caminhao
var _v: VBoxContainer


func _init(da_jornada: Jornada, outro: Caminhao) -> void:
	super(da_jornada)
	_outro = outro


func montar() -> void:
	var folha := Papel.folha(44)
	por(folha, 540, 90, 840, 880)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 12)
	folha.add_child(_v)
	por(Papel.texto(dica_fechar(), 26, Color(0.92, 0.87, 0.76, 0.7)), 540, 985, 400, 40)
	_refazer()


func _refazer() -> void:
	# Consertada e abastecida, a carcaça troca de corpo ao entrar para a frota.
	if not is_instance_valid(_outro) or not _outro.is_inside_tree():
		fechar()
		return
	limpar(_v)
	var chave := jornada.comboio.chave_de(_outro)
	var tr := _outro.transmissao
	_v.add_child(Papel.texto(jornada.nome_de(_outro).to_upper(), 40, Papel.TINTA, Papel.F_TITULO, true))
	if chave.begins_with("c_"):
		_v.add_child(Papel.texto(Exploracao.carcaca(chave)[3], 27, Papel.TINTA, Papel.F_MEDIA, true))
		_v.add_child(Papel.texto(_falta_para_andar(), 26, Papel.TERRA, Papel.F_FORTE, true))
	elif chave == Jornada.SOCORRIDO:
		var falta := jornada.falta_socorro()
		_v.add_child(Papel.texto("Falta: %s." % ", ".join(falta) if not falta.is_empty() else "Pronto para seguir: solte o cabo e buzine.", 27, Papel.TERRA, Papel.F_FORTE, true))
	_v.add_child(Papel.risco())
	_v.add_child(Papel.linha("Mecânica", "inteira" if _outro.avaria <= 0.0 else "avaria %d%%" % roundi(_outro.avaria * 100.0), 30, Papel.TINTA, Papel.F_FORTE))
	_v.add_child(Papel.linha("Tanque", "%d de %d L" % [roundi(tr.combustivel), roundi(tr.tanque())], 30, Papel.TINTA, Papel.F_FORTE))
	if _outro.carroceria.tipo != "":
		_v.add_child(Papel.linha("Carga", "%s, %d de %d" % [_outro.carroceria.nome.to_lower(), _outro.carroceria.a_bordo(), _outro.carroceria.total()], 30, Papel.TINTA, Papel.F_FORTE))
	_v.add_child(Papel.risco())
	var foco: Button = null
	var disponivel := jornada.diesel_disponivel(_outro)
	var cabe := tr.tanque() - tr.combustivel
	var meu := jornada.comboio.frota.has(_outro.ficha.id) and chave == ""
	var itens: Array = [
		["Consertar com uma peça", "Você tem %d. Cada uma tira %d%% de avaria" % [Carreira.pecas(), roundi(Jornada.conserto_por_peca(_outro) * 100.0)], _outro.avaria > 0.0 and Carreira.pecas() > 0, _consertar],
		["Passar 20 L de diesel", "Galões: %d L. Tirando do seu tanque, dá até %d L" % [roundi(Carreira.galao()), roundi(disponivel)], cabe >= 1.0 and disponivel >= 1.0, _diesel.bind(20.0)],
		["Passar o que couber", "O tanque dele leva mais %d L" % roundi(cabe), cabe >= 1.0 and disponivel >= 1.0, _diesel.bind(cabe)],
		["Prender o cabo do guincho", "No para-choque mais perto, sem descer", _outro.rebocador == null and not jornada.caminhao().guincho.preso, _cabo]]
	if meu:
		itens.append(["Passar para o volante dele", "O seu fica onde está, com o cabo e a sapata", true, func() -> void: fechar_e("Trocando de volante", jornada.dirigir.bind(_outro.ficha.id))])
	if chave == Jornada.SOCORRIDO and jornada.socorro_pronto():
		itens.push_front(["Receber pelo socorro", Carreira.reais(Carreira.frete(Carreira.atual)), true, func() -> void:
			fechar()
			jornada.receber_socorro()])
	for i: Array in itens:
		var b := Papel.cartao([[i[0], 30, true, false], [i[1], 23, false, false]], i[3], 74)
		b.disabled = not i[2]
		_v.add_child(b)
		if foco == null and not b.disabled:
			foco = b
	if foco != null:
		foco.grab_focus.call_deferred()


func _falta_para_andar() -> String:
	var falta: Array[String] = []
	var n := jornada.pecas_para_andar(_outro)
	if n > 0:
		falta.append("mais %d %s" % [n, "peça" if n == 1 else "peças"])
	if _outro.transmissao.combustivel < 5.0:
		falta.append("um pouco de diesel")
	return "Para voltar a andar e ser seu, falta %s." % " e ".join(falta)


func _consertar() -> void:
	if jornada.consertar(_outro):
		tocar("catraca")
	_refazer()


func _diesel(litros: float) -> void:
	jornada.passar_diesel(_outro, litros)
	tocar("caixa", -10.0)
	_refazer()


func _cabo() -> void:
	var c := jornada.caminhao()
	# A ponta mais perto dele, e o lado dele mais perto de mim.
	var na_frente := (c.global_position - _outro.global_position).dot(-_outro.global_basis.z) > 0.0
	fechar()
	c.guincho.prender_em(_outro, na_frente)
