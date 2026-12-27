class_name TelaOficina
extends TelaBalcao
## Oficina: peças do veículo em uso, conserto e estoque de socorro, compra de veículo.

const FOTOS := "res://assets/texturas/veiculos/%s.jpg"
## Cargas citadas na ficha.
const LEVA := [["sacas", "sacas de café"], ["telhas", "pilhas de telha"], ["toras", "toras"], ["gerador", "gerador"], ["vigas", "vigas"], ["turbina", "turbina"], ["cascalho", "caçamba de brita"], ["caixas", "caixas de feira"]]

var _oficina := ""
var _ficha: VBoxContainer


func _init(da_jornada: Jornada, oficina: String) -> void:
	super(da_jornada)
	_oficina = oficina


func montar() -> void:
	titulo = (Carreira.valor("oficina_" + _oficina, "nome") as String).to_upper()
	abas = ["Melhorias", "Conserto", "Veículos"]
	paginas = [_melhorias, _conserto, _veiculos]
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
	_mostrar(Carreira.veiculo)
	var faltam := 0
	for id in Carreira.lista("melhoria"):
		if not Carreira.conhecida(id):
			faltam += 1
			continue
		var preco := Carreira.preco_melhoria(id)
		var tem := Carreira.tem(id)
		var b := Papel.cartao([[Carreira.melhoria(id, "nome"), 30, true, false], [Carreira.melhoria(id, "resumo"), 22, false, false],
			["Instalado" if tem else Carreira.reais(preco), 29, true, true], ["" if tem or Carreira.dinheiro >= preco else "faltam %s" % Carreira.reais(preco - Carreira.dinheiro), 20, false, true]],
			_comprar.bind(id), 64)
		# Já instalada ou cara demais continua focável, para ler o que faz.
		if tem or Carreira.dinheiro < preco:
			b.modulate.a = 0.62
		b.focus_entered.connect(_explicar.bind(id))
		_conteudo.add_child(b)
		if foco == null or (foco.modulate.a < 1.0 and b.modulate.a == 1.0):
			foco = b
	if faltam > 0:
		_conteudo.add_child(Papel.texto("Tem mais %d %s por aí, em esconderijo da serra. Ache e eu instalo." % [faltam, "peça perdida" if faltam == 1 else "peças perdidas"], 25, Papel.TERRA, Papel.F_FORTE, true))
	return foco


var _explicacao: Label


func _explicar(id: String) -> void:
	if _explicacao == null or not is_instance_valid(_explicacao):
		_explicacao = Papel.texto("", 26, Papel.TERRA, Papel.F_FORTE, true)
		_ficha.add_child(_explicacao)
	_explicacao.text = "%s: %s" % [Carreira.melhoria(id, "nome"), Carreira.melhoria(id, "texto")]


static func _preco(frase: String, preco: int) -> String:
	if Carreira.dinheiro < preco:
		return "%s  (faltam %s)" % [Carreira.reais(preco), Carreira.reais(preco - Carreira.dinheiro)]
	return "%s %s" % [frase, Carreira.reais(preco)]


func _comprar(id: String) -> void:
	if Carreira.comprar(id):
		tocar("catraca")
		jornada.salvar_ja()
		_refazer()


# ------------------------------------------------------------------ conserto e peças

func _conserto() -> Button:
	_mostrar(Carreira.veiculo)
	var c := jornada.caminhao()
	_conteudo.add_child(Papel.linha("Mecânica do %s" % Config.ficha("nome"), "inteira" if c.avaria <= 0.0 else "avaria %d%%" % roundi(c.avaria * 100.0), 32, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.texto("Pancada de pedra e queda quebram por dentro: o motor perde força e, no fim, para.", 25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	var custo := jornada.custo_conserto()
	var foco := Papel.botao("Nada para consertar" if custo == 0 else "Consertar tudo por %s" % Carreira.reais(custo), _consertar)
	foco.disabled = custo == 0 or not Carreira.pode_fiado(custo)
	_conteudo.add_child(foco)
	_conteudo.add_child(Papel.risco())
	var preco := int(Carreira.valor("apoio", "preco_peca"))
	_conteudo.add_child(Papel.linha("Peças de conserto a bordo", "%d de %d" % [Carreira.pecas(), Carreira.cabem_pecas()], 32, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.texto("Servem para pôr outro veículo para andar no meio do mato, ou o seu. Cada uma tira %d%% de avaria." % roundi(Carreira.numero("apoio", "conserta") * 100.0),
		25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	var cabem := Carreira.cabem_pecas() - Carreira.pecas()
	var primeiro := foco if not foco.disabled else null
	for n: int in ([1, cabem] if cabem > 1 else ([1] if cabem == 1 else [])):
		var b := Papel.botao("Levar %d por %s" % [n, Carreira.reais(n * preco)], _pecas.bind(n))
		b.disabled = not Carreira.pode_fiado(n * preco)
		_conteudo.add_child(b)
		if primeiro == null and not b.disabled:
			primeiro = b
	if cabem == 0:
		_conteudo.add_child(Papel.texto("Não cabe mais nenhuma.", 26, Papel.VERDE, Papel.F_FORTE))
	_conteudo.add_child(Papel.risco())
	_conteudo.add_child(Papel.linha("Galões de socorro", "%d de %d L" % [roundi(Carreira.galao()), roundi(Carreira.cabe_galao())], 32, Papel.TINTA, Papel.F_FORTE))
	_conteudo.add_child(Papel.texto("Galão se enche na bomba.", 25, Papel.TINTA_FRACA))
	return primeiro


func _consertar() -> void:
	jornada.consertar_na_oficina()
	tocar("catraca")
	_refazer()


func _pecas(n: int) -> void:
	jornada.comprar_pecas(n)
	tocar("caixa", -8.0)
	_refazer()


# ------------------------------------------------------------------ veículos

func _veiculos() -> Button:
	var foco: Button = null
	var vende: Array = Carreira.valor("oficina_" + _oficina, "vende")
	_conteudo.add_child(Papel.texto("Veículo à venda fica no pátio. Os seus ficam onde você deixou: o mapa (Tab) leva ao volante de qualquer um.", 25, Papel.TINTA_FRACA, Papel.F_MEDIA, true))
	for id in Config.veiculos():
		var meu := Carreira.possui(id)
		var aqui := vende.has(id)
		var preco := Carreira.preco_veiculo(id)
		var direita := "É seu" if meu else (Carreira.reais(preco) if aqui else "Não está à venda")
		var embaixo: String = Config.ficha("classe", id)
		if not meu and not aqui:
			embaixo = "Dizem que tem um largado por aí" if _largado(id) else "Só na Oficina do Nivaldo"
		var b := Papel.cartao([[Config.ficha("nome", id), 32, true, false], [embaixo, 23, false, false], [direita, 28, true, true],
			["faltam %s" % Carreira.reais(preco - Carreira.dinheiro) if aqui and not meu and Carreira.dinheiro < preco else "", 21, false, true]], _usar.bind(id), 74)
		var compra := aqui and not meu and Carreira.dinheiro >= preco
		if not compra:
			b.modulate.a = 0.62
		b.set_meta("veiculo", id)
		b.focus_entered.connect(_mostrar.bind(id))
		_conteudo.add_child(b)
		if foco == null or (compra and foco.modulate.a < 1.0):
			foco = b
	return foco


static func _largado(id: String) -> bool:
	for lugar in Carreira.chaves("carcacas"):
		var c: Array = Carreira.valor("carcacas", lugar)
		if c[0] == "veiculo" and c[1] == id:
			return true
	return false


func _usar(id: String) -> void:
	var vende: Array = Carreira.valor("oficina_" + _oficina, "vende")
	if Carreira.possui(id) or not vende.has(id) or Carreira.dinheiro < Carreira.preco_veiculo(id):
		tocar("papel", -10.0)
		return
	fechar_e("Assinando o recibo", jornada.comprar_veiculo.bind(id))


# ------------------------------------------------------------------ ficha ao lado

func _mostrar(id: String) -> void:
	limpar(_ficha)
	_explicacao = null
	var foto := TextureRect.new()
	foto.texture = load(FOTOS % id)
	foto.custom_minimum_size = Vector2(842, 430)
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ficha.add_child(foto)
	_ficha.add_child(Papel.linha(Config.ficha("nome", id), Config.ficha("classe", id), 36, Papel.TINTA, Papel.F_FORTE))
	_ficha.add_child(Papel.texto(Config.ficha("texto", id), 24, Papel.TINTA, Papel.F_MEDIA, true))
	_ficha.add_child(Papel.linha("Peso e tanque", "%s t  ·  %d L" % [_virgula(Config.de_outro(id, "chassi", "massa") / 1000.0), int(Config.de_outro(id, "combustivel", "tanque_litros"))], 25))
	_ficha.add_child(Papel.linha("Guincho", "%s t  ·  %d m de cabo" % [_virgula(Config.de_outro(id, "guincho", "forca_max") / 9810.0), int(Config.de_outro(id, "guincho", "comprimento_max"))], 25))
	_ficha.add_child(Papel.linha("Socorro", "%d peças  ·  %d L de galão" % [int(Config.de_outro(id, "apoio", "pecas")), int(Config.de_outro(id, "apoio", "galao"))], 25))
	_ficha.add_child(Papel.linha("Diesel", "bebe %d%% do que bebe o Tropeiro" % roundi(float(Config.ficha("consumo", id)) * 100.0) if id != Config.PADRAO else "a medida dos outros", 25))
	var leva: Array[String] = []
	for c: Array in LEVA:
		var n := Carroceria.lugares(c[0], id).size()
		if n > 0:
			leva.append("%d %s" % [n, c[1] if n > 1 else (c[1] as String).replace("pilhas", "pilha").replace("vigas", "viga")])
	_ficha.add_child(Papel.texto("Leva " + ", ".join(leva) + "." if not leva.is_empty() else "Não leva carga: puxa quem leva.", 25, Papel.TINTA, Papel.F_MEDIA, true))
	var pecas: Array = Carreira.frota.get(id, {}).get("melhorias", [])
	if not pecas.is_empty():
		_ficha.add_child(Papel.texto("Com " + ", ".join(pecas.map(func(m: String) -> String: return (Carreira.melhoria(m, "nome") as String).to_lower())) + ".", 25, Papel.VERDE, Papel.F_FORTE, true))


static func _virgula(n: float) -> String:
	return ("%.1f" % n).replace(".", ",")
