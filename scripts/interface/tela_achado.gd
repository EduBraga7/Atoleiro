class_name TelaAchado
extends TelaPapel
## O que havia no caixote ou na sucata: o bilhete e o que ele rende.

var _achado: Array


func _init(da_jornada: Jornada, achado: Array) -> void:
	super(da_jornada)
	_achado = achado


func montar() -> void:
	var folha := Papel.folha(52)
	por(folha, 560, 300, 800, 480)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	folha.add_child(v)
	v.add_child(Papel.texto("ACHADO NO MATO", 26, Papel.TERRA, Papel.F_FORTE))
	v.add_child(Papel.texto((_achado[0] as String).to_upper(), 50, Papel.TINTA, Papel.F_TITULO, true))
	v.add_child(Papel.risco())
	v.add_child(Papel.texto(_achado[1], 29, Papel.TINTA, Papel.F_MEDIA, true))
	v.add_child(Papel.texto(_achado[2], 28, Papel.VERDE, Papel.F_FORTE, true))
	var espaco := Control.new()
	espaco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(espaco)
	var b := Papel.botao("Guardar e seguir", fechar)
	v.add_child(b)
	b.grab_focus.call_deferred()
	tocar("caixa", -6.0)
