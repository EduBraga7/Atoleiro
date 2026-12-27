class_name TelaBalcao
extends TelaPapel
## Folha de balcão com título, dinheiro na mão e abas: cooperativa, oficina e bomba partem daqui.

var titulo := ""
## Nome de cada aba e, na mesma ordem, a função que a preenche e devolve o botão que recebe o foco.
var abas: Array[String] = []
var paginas: Array[Callable] = []

var _aba := 0
var _conteudo: VBoxContainer
var _dinheiro: Label
var _botoes: Array[Button] = []


func montar() -> void:
	var folha := Papel.folha(40)
	por(folha, 60, 50, 850, 980)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	folha.add_child(v)
	var topo := HBoxContainer.new()
	v.add_child(topo)
	var nome := Papel.texto(titulo, 42, Papel.TINTA, Papel.F_TITULO)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(nome)
	_dinheiro = Papel.texto("", 38, Papel.TINTA, Papel.F_FORTE)
	topo.add_child(_dinheiro)
	var dica := dica_fechar()
	if abas.size() > 1:
		dica += "     " + ("LB / RB  trocar de aba" if Controles.usando_controle else "Q / E  trocar de aba")
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		v.add_child(fila)
		for i in abas.size():
			var b := Papel.botao(abas[i], ir_para.bind(i), 27, 50)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fila.add_child(b)
			_botoes.append(b)
	_conteudo = VBoxContainer.new()
	_conteudo.add_theme_constant_override("separation", 9)
	v.add_child(_conteudo)
	por(Papel.texto(dica, 24, Color(0.92, 0.87, 0.76, 0.75)), 950, 1005, 910, 40)


func _unhandled_input(evento: InputEvent) -> void:
	var passo := 0
	if evento is InputEventJoypadButton:
		if evento.is_action_pressed("marcha_mais"):
			passo = 1
		elif evento.is_action_pressed("marcha_menos"):
			passo = -1
	elif evento.is_action_pressed("bloqueio"):
		passo = 1
	elif evento.is_action_pressed("tracao"):
		passo = -1
	if passo != 0 and abas.size() > 1:
		get_viewport().set_input_as_handled()
		ir_para(posmod(_aba + passo, abas.size()))
		return
	super(evento)


func ir_para(aba: int) -> void:
	_aba = aba
	for i in _botoes.size():
		Papel.marcar_aba(_botoes[i], i == aba)
	_refazer()


func _refazer() -> void:
	limpar(_conteudo)
	_dinheiro.text = Carreira.reais(Carreira.dinheiro)
	_dinheiro.add_theme_color_override("font_color", Papel.TERRA if Carreira.dinheiro < 0 else Papel.TINTA)
	var foco: Button = paginas[_aba].call()
	if foco == null and not _botoes.is_empty():
		foco = _botoes[_aba]
	if foco != null:
		foco.grab_focus.call_deferred()
