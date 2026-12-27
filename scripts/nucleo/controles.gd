extends Node
## Registra teclado e controle em código, num lugar só. Autoload "Controles".

const TECLAS := {
	"acelerar": [KEY_W, KEY_UP],
	"frear": [KEY_S, KEY_DOWN],
	"esquerda": [KEY_A, KEY_LEFT],
	"direita": [KEY_D, KEY_RIGHT],
	"freio_mao": [KEY_SPACE],
	"tracao": [KEY_Q],
	"bloqueio": [KEY_E],
	"reduzida": [KEY_R],
	"marcha_mais": [KEY_SHIFT],
	"marcha_menos": [KEY_CTRL],
	"cambio_modo": [KEY_G],
	"farol": [KEY_F],
	"buzina": [KEY_H],
	"camera": [KEY_C],
	"desvirar": [KEY_BACKSPACE],
	"pausa": [KEY_ESCAPE],
	"ajuda": [KEY_F1],
	"debug": [KEY_F3],
	"recarregar": [KEY_F5],
	"hora": [KEY_N],
	"tempo": [KEY_M],
	"veiculo": [KEY_T],
	"guincho": [KEY_V],
	"guincho_recolher": [KEY_X],
	"guincho_soltar": [KEY_Z],
	"carga": [KEY_K],
	"cintas": [KEY_L],
	"ancorar": [KEY_B],
	"alisar": [KEY_F6],
	# A buzina chama quem recebe e quem entrega: é o jeito do interior.
	"interagir": [KEY_H, KEY_ENTER, KEY_KP_ENTER],
	"mapa": [KEY_TAB],
}

const BOTOES := {
	"freio_mao": JOY_BUTTON_A,
	"tracao": JOY_BUTTON_X,
	"bloqueio": JOY_BUTTON_B,
	"camera": JOY_BUTTON_Y,
	"marcha_menos": JOY_BUTTON_LEFT_SHOULDER,
	"marcha_mais": JOY_BUTTON_RIGHT_SHOULDER,
	"reduzida": JOY_BUTTON_DPAD_UP,
	"farol": JOY_BUTTON_DPAD_DOWN,
	"cambio_modo": JOY_BUTTON_DPAD_LEFT,
	"buzina": JOY_BUTTON_DPAD_RIGHT,
	"interagir": JOY_BUTTON_DPAD_RIGHT,
	"desvirar": JOY_BUTTON_BACK,
	"pausa": JOY_BUTTON_START,
	"guincho": JOY_BUTTON_RIGHT_STICK,
	"guincho_recolher": JOY_BUTTON_LEFT_STICK,
}

const EIXOS := {
	"acelerar": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"frear": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"esquerda": [JOY_AXIS_LEFT_X, -1.0],
	"direita": [JOY_AXIS_LEFT_X, 1.0],
	"olhar_esquerda": [JOY_AXIS_RIGHT_X, -1.0],
	"olhar_direita": [JOY_AXIS_RIGHT_X, 1.0],
	"olhar_cima": [JOY_AXIS_RIGHT_Y, -1.0],
	"olhar_baixo": [JOY_AXIS_RIGHT_Y, 1.0],
}

## Verdadeiro se o último comando veio do controle: a direção analógica pede tratamento próprio.
var usando_controle := false
var _saindo := false


func _ready() -> void:
	# O X da janela também passa por sair().
	get_tree().auto_accept_quit = false


func _enter_tree() -> void:
	for acao: String in TECLAS:
		_garantir(acao)
		for tecla: Key in TECLAS[acao]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			InputMap.action_add_event(acao, evento)
	for acao: String in BOTOES:
		_garantir(acao)
		var evento := InputEventJoypadButton.new()
		evento.button_index = BOTOES[acao]
		InputMap.action_add_event(acao, evento)
	for acao: String in EIXOS:
		_garantir(acao)
		var evento := InputEventJoypadMotion.new()
		evento.axis = EIXOS[acao][0]
		evento.axis_value = EIXOS[acao][1]
		InputMap.action_add_event(acao, evento)


func _input(evento: InputEvent) -> void:
	if evento is InputEventJoypadButton:
		usando_controle = true
	elif evento is InputEventJoypadMotion:
		if absf((evento as InputEventJoypadMotion).axis_value) > 0.3:
			usando_controle = true
	elif evento is InputEventKey:
		usando_controle = false


func _garantir(acao: String) -> void:
	if not InputMap.has_action(acao):
		InputMap.add_action(acao, 0.12)


func _notification(aviso: int) -> void:
	# Adiado: o aviso chega no meio de um percurso da árvore, quando remover nó derruba o jogo.
	if aviso == NOTIFICATION_WM_CLOSE_REQUEST:
		sair.call_deferred()


## Desmonta a cena e dá tempo ao thread de áudio de soltar os sons em laço; fechar com eles
## tocando faz o motor acusar recurso preso no console.
func sair() -> void:
	if _saindo:
		return
	_saindo = true
	var arvore := get_tree()
	arvore.paused = false
	arvore.call_group(Carreira.GRUPO_SALVAR, "salvar_ja")
	if arvore.current_scene != null:
		arvore.unload_current_scene()
	# Relógio de verdade, não o do jogo: o áudio não segue o tempo simulado.
	var limite := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < limite:
		await arvore.process_frame
	arvore.quit()
