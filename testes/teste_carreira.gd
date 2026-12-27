extends "res://testes/teste_rotas.gd"
## Joga a carreira sozinho no mapa de verdade: aceita, dirige, entrega, recebe, melhora, salva e pede resgate.
##   godot --headless --fixed-fps 120 --path . res://testes/teste_carreira.tscn [-- nome ...]

const ARQUIVO := "user://carreira_teste_%d.json"

var _j: Jornada


func _init() -> void:
	_casos = ["regras", "arquivo", "melhorias", "cafe", "cafe_vau", "telhas", "gerador", "gerador_vau", "resgate", "salvar",
		"frota", "patio", "feira", "feira_vau", "toras", "toras_vau", "cafe_mutuca", "cafe_boiadeiro"]


func _rodar() -> void:
	Carreira.arquivo = ARQUIVO % OS.get_process_id()
	var pedidos := Array(OS.get_cmdline_user_args())
	for caso: String in (pedidos if not pedidos.is_empty() else _casos):
		Carreira.apagar()
		Carreira.nova()
		await call("_t_" + caso)
		await _fechar()
	Carreira.apagar()
	Carreira.desativar()
	print("FALHAS: %d" % _falhas)
	get_tree().quit(1 if _falhas > 0 else 0)


func _abrir() -> void:
	_mundo = (load("res://cenas/serra.tscn") as PackedScene).instantiate() as Node3D
	add_child(_mundo)
	_terreno = _mundo.get_node("Terreno")
	_c = _mundo.get_node("Caminhao")
	_c.jogador = false
	_dados = _terreno.dados
	_j = _mundo.get("_jornada")
	_c.avisou.connect(func(t: String) -> void: print("       aviso: " + t))
	await _esperar(0.5)


func _fechar() -> void:
	if _mundo != null:
		_mundo.queue_free()
		_mundo = null
	await get_tree().process_frame


## Rota marcada, sem os pontos colados no pátio (dentro do raio de giro do caminhão).
func _pontos() -> Array:
	var pontos := Array(_j.rota_atual())
	var aqui := Vector2(_c.global_position.x, _c.global_position.z)
	while (pontos[0] as Vector2).distance_to(aqui) < 18.0:
		pontos.pop_front()
	return pontos


## Reduzida e devagar só na lama e na rampa, como quem quer poupar diesel.
var _poupa := false


func _escolher_marcha(kmh: float) -> float:
	if not _poupa:
		return kmh
	var tr := _c.transmissao
	var frente := -_c.global_basis.z
	var a := _c.global_position + frente * 14.0
	_terreno.amostrar(a, false, _sonda)
	var ruim := frente.y > 0.09 or _sonda.lama > 0.3
	for r in _c.rodas:
		ruim = ruim or r.piso.lama > 0.3
	_calma = 3.0 if ruim else _calma - 1.0 / 120.0
	if (_calma > 0.0) != tr.reduzida:
		if absf(_c.velocidade_kmh()) < 11.0:
			tr.alternar_reduzida(_c.velocidade_kmh())
		return 9.0 if _calma > 0.0 else kmh
	return 16.0 if _calma > 0.0 else kmh


var _calma := 0.0
var _sonda := AmostraPiso.new()


## Como _seguir, mas em forquilha fechada dá ré com o volante virado ao contrário, como um motorista.
func _dirigir(alvos: Array, limite: float, kmh: float) -> float:
	var t := 0.0
	var preso := 0.0
	var re := 0.0
	for alvo: Vector2 in alvos:
		while true:
			var p := _c.global_transform.affine_inverse() * Vector3(alvo.x, _c.global_position.y, alvo.y)
			var longe := Vector2(p.x, p.z).length()
			var angulo := atan2(p.x, -p.z)
			if longe < 4.5 or (longe < 12.0 and absf(angulo) > 1.9 and alvo != alvos[-1]):
				break
			if re <= 0.0 and longe < 17.0 and absf(angulo) > 0.95:
				re = 5.0
			re -= 1.0 / 120.0
			if re > 0.0:
				_c.cmd_volante = -signf(angulo)
				_c.cmd_acelerar = 0.0
				_c.cmd_frear = 0.65 if _c.velocidade_kmh() > -6.0 else 0.0
				if absf(angulo) < 0.35:
					re = 0.0
			else:
				_c.cmd_volante = clampf(angulo * 2.2, -1.0, 1.0)
				# Devagar na curva fechada, senão a cinta arrebenta.
				var falta := _escolher_marcha(kmh) * clampf(1.4 - absf(angulo), 0.5, 1.0) - _c.velocidade_kmh()
				_c.cmd_acelerar = clampf(falta * 0.2, 0.0, 1.0)
				_c.cmd_frear = clampf(-falta * 0.08 - 0.1, 0.0, 1.0) if _c.velocidade > 1.0 else 0.0
			await get_tree().physics_frame
			t += 1.0 / 120.0
			preso = preso + 1.0 / 120.0 if absf(_c.velocidade) < 0.15 else 0.0
			if preso > 9.0 or t > limite or _c.global_basis.y.y < 0.3:
				print("       parou em %s, alvo %s" % [_c.global_position.round(), alvo])
				return -1.0
	_c.cmd_volante = 0.0
	return t


## Aceita, vai pela rota e entrega. Devolve o recibo (vazio se não chegou).
func _fazer(id: String, rota: int, kmh: float, limite: float) -> Dictionary:
	_j.aceitar(id, rota)
	await _esperar(1.0)
	var antes := _c.transmissao.combustivel
	var t := await _dirigir(_pontos(), limite, kmh)
	await _parar()
	print("       %s: %.0f s, %.1f L, avaria %.0f%%, a bordo %d/%d, em %s, zona %d" % [id, t, antes - _c.transmissao.combustivel, Carreira.dano * 100.0,
		_c.carroceria.a_bordo(), _c.carroceria.total(), _c.global_position.round(), _j.zona])
	return _j.entregar()


func _t_regras() -> void:
	_conferir(Carreira.liberada("cafe") and not Carreira.liberada("telhas") and not Carreira.liberada("gerador"), "só a primeira entrega começa aberta")
	Carreira.aceitar("cafe", 0, 50.0)
	Carreira.dano = 0.5
	var c := Carreira.recibo(3, 6, 40.0)
	_conferir(c["frete"] == 900 and c["perda"] == 450 and c["avaria"] == 135 and c["total"] == 315 and is_equal_approx(c["diesel"], 10.0),
		"recibo desconta o que faltou e o que quebrou (%s)" % c["total"])
	Carreira.concluir(c)
	_conferir(Carreira.dinheiro == 665 and Carreira.liberada("telhas") and Carreira.atual == "", "recebe e abre a próxima")
	_conferir(Carreira.frete("cafe") == 630, "repetida paga menos")
	_conferir(not Carreira.comprar("motor") and Carreira.dinheiro == 665, "sem dinheiro a oficina não vende")
	Carreira.pagar(5000)
	_conferir(Carreira.dinheiro == -4335 and not Carreira.pode_fiado(1), "resgate vale fiado; diesel tem limite")
	_conferir(Carreira.reais(1234567) == "R$ 1.234.567" and Carreira.reais(-450) == "− R$ 450" and Carreira.reais(0) == "R$ 0", "dinheiro escrito à brasileira")


func _t_frota() -> void:
	_conferir(Carreira.frota.keys() == ["tropeiro"] and not Carreira.liberada("feira") and not Carreira.liberada("toras"), "começa só com o Tropeiro, serviços extras fechados")
	_conferir(not Carreira.comprar_veiculo("mutuca") and not Carreira.trocar("boiadeiro"), "sem dinheiro não compra, sem comprar não usa")
	Carreira.dinheiro = 20000
	Carreira.comprar("pneu")
	var preco := Carreira.preco_melhoria("motor")
	Carreira.aceitar("cafe", 0, 50.0)
	_conferir(not Carreira.comprar_veiculo("mutuca"), "com carga a bordo não troca")
	Carreira.desistir()
	var antes := Carreira.dinheiro
	_conferir(Carreira.comprar_veiculo("mutuca") and Config.veiculo == "mutuca" and Carreira.dinheiro == antes - Carreira.preco_veiculo("mutuca"), "comprou a Mutuca e saiu com ela")
	_conferir(not Carreira.tem("pneu") and Carreira.preco_melhoria("motor") < preco, "as peças são de cada um, e na leve custam menos (%d contra %d)" % [Carreira.preco_melhoria("motor"), preco])
	_conferir(Carreira.liberada("feira") and Carreira.cabe("feira") and not Carreira.cabe("gerador") and Carreira.frete("cafe") == 300, "leva a feira, não leva o gerador, café paga por saca")
	Carreira.comprar("motor")
	_conferir(Carreira.comprar_veiculo("boiadeiro") and Carreira.frete("cafe") == 1500 and Carreira.melhorias.is_empty(), "Boiadeiro leva dez sacas e recebe por dez")
	_conferir(not Carreira.todas_feitas(), "extras não contam para o fim")
	Carreira.feitas = {"cafe": 1, "telhas": 1, "gerador": 1}
	_conferir(Carreira.todas_feitas(), "as três do quadro contam")
	Carreira.trocar("mutuca")
	Carreira.salvar()
	Carreira.nova()
	_conferir(Carreira.carregar() and Config.veiculo == "mutuca" and Carreira.tem("motor") and Carreira.frota.size() == 3 and Carreira.frota["tropeiro"]["melhorias"] == ["pneu"],
		"frota inteira volta do disco")
	# Carreira gravada na versão de um caminhão só.
	Carreira.apagar()
	var f := FileAccess.open(Carreira.arquivo, FileAccess.WRITE)
	f.store_string(JSON.stringify({"versao": 1, "dinheiro": 1234, "melhorias": ["motor"], "feitas": {"cafe": 2}, "atual": "", "mundo": {"diesel": 41.5, "sujeira": 0.3}}))
	f.close()
	_conferir(Carreira.carregar() and Carreira.dinheiro == 1234 and Config.veiculo == "tropeiro" and Carreira.tem("motor") and is_equal_approx(Carreira.frota["tropeiro"]["diesel"], 41.5),
		"carreira salva antiga abre com tudo")


## Oficina, bombas e pátio no mapa de verdade.
func _t_patio() -> void:
	Carreira.dinheiro = 9000
	await _abrir()
	_conferir(_estacionados() == 2, "dois veículos à venda no pátio")
	_config(false, false, false)
	# Da cooperativa ao posto e do posto à oficina, dirigindo.
	_c.cmd_freio_mao = false
	var t := await _dirigir(_caminho_ate("bomba_vereda"), 90, 14)
	await _parar()
	_conferir(t > 0.0 and _j.zona == Jornada.Zona.BOMBA and _j.bomba == "vereda" and _j.pode_interagir(), "para na bomba do Vereda (%s, %s)" % [_c.global_position.round(), _j.convite()])
	var litros := _c.transmissao.combustivel
	_j.abastecer(50.0, _j.bomba)
	_conferir(is_equal_approx(_c.transmissao.combustivel, litros + 50.0) and Carreira.dinheiro == 9000 - 310, "50 L por R$ 310")
	_conferir(Carreira.preco_diesel(50.0, "vila") == 355, "na vila é mais caro")
	t = await _dirigir(_caminho_ate("oficina"), 120, 14)
	await _parar()
	_conferir(t > 0.0 and _j.zona == Jornada.Zona.OFICINA and _j.pode_interagir(), "chega na oficina (%s, %s)" % [_c.global_position.round(), _j.convite()])
	litros = _c.transmissao.combustivel
	_conferir(_j.usar_veiculo("boiadeiro"), "compra o Boiadeiro")
	await _esperar(1.5)
	_conferir(_c.rodas.size() == 6 and _c.mass > 8000.0 and _j.zona == Jornada.Zona.OFICINA and _c.global_basis.y.y > 0.98 and _estacionados() == 2, "sai de 6x6 do pátio, com o Tropeiro estacionado")
	_conferir(_c.transmissao.fracao_combustivel() > 0.35 and is_equal_approx(Carreira.frota["tropeiro"]["diesel"], litros), "cada tanque com o seu diesel")
	_conferir(_j.usar_veiculo("tropeiro") and absf(_c.transmissao.combustivel - litros) < 0.1, "volta para o Tropeiro")
	await _esperar(1.0)
	# Os dois têm de sair do pátio sem bater em nada.
	for id: String in ["tropeiro", "boiadeiro"]:
		if id != Carreira.veiculo:
			_j.usar_veiculo(id)
		await _esperar(1.0)
		t = await _dirigir([Vector2(-172, 172), Vector2(-185, 173), Vector2(-205, 173)], 60, 12)
		_conferir(t > 0.0, "%s sai da oficina para o asfalto em %.0f s" % [id, t])
		await _parar()


## Freio até parar e então o de mão: segurar o pedal com o caminhão parado engata a ré.
func _parar() -> void:
	_c.cmd_acelerar = 0.0
	_c.cmd_volante = 0.0
	for i in 480:
		_c.cmd_frear = 1.0 if _c.velocidade > 0.4 else 0.0
		_c.cmd_freio_mao = _c.velocidade <= 0.4
		await get_tree().physics_frame
	_c.cmd_freio_mao = false


func _estacionados() -> int:
	for no in _mundo.get_children():
		if no is Patio:
			return no.get_child_count()
	return -1


func _caminho_ate(secao: String) -> Array:
	var alvo := Vector2(Carreira.numero(secao, "x"), Carreira.numero(secao, "z"))
	var aqui := Vector2(_c.global_position.x, _c.global_position.z)
	# Pela faixa de asfalto e daí para dentro do pátio.
	return [Vector2(lerpf(aqui.x, alvo.x, 0.35), 173), Vector2(alvo.x + (9.0 if alvo.x < aqui.x else -9.0), 174), alvo]


func _com(veiculo: String) -> void:
	Carreira.dinheiro = 20000
	Carreira.comprar_veiculo(veiculo)
	await _abrir()
	_c.transmissao.encher_tanque()


func _t_feira() -> void:
	await _com("mutuca")
	_config(false, false, false)
	var r := await _fazer("feira", 0, 32, 260)
	_conferir(not r.is_empty() and r["total"] > 1000, "Mutuca leva a feira à praça: R$ %s" % r.get("total", "—"))


func _t_feira_vau() -> void:
	await _com("mutuca")
	_config(true, true, true)
	var r := await _fazer("feira", 1, 16, 300)
	_conferir(not r.is_empty(), "Mutuca passa vau e brejo com a feira: R$ %s" % r.get("total", "—"))


func _t_toras() -> void:
	await _com("boiadeiro")
	_config(true, false, false)
	var r := await _fazer("toras", 0, 24, 300)
	_conferir(not r.is_empty() and r["perdidos"] == 0, "Boiadeiro atravessa a ponte com 14 toras: R$ %s" % r.get("total", "—"))


func _t_toras_vau() -> void:
	await _com("boiadeiro")
	_config(true, true, true)
	var r := await _fazer("toras", 1, 16, 600)
	_conferir(not r.is_empty(), "Boiadeiro dá a volta por cima com as toras: R$ %s" % r.get("total", "—"))


func _t_cafe_mutuca() -> void:
	await _com("mutuca")
	_config(false, false, false)
	var r := await _fazer("cafe", 0, 32, 260)
	_conferir(not r.is_empty(), "Mutuca entrega duas sacas: R$ %s" % r.get("total", "—"))


func _t_cafe_boiadeiro() -> void:
	await _com("boiadeiro")
	_config(true, false, false)
	var r := await _fazer("cafe", 0, 24, 300)
	_conferir(not r.is_empty(), "Boiadeiro entrega dez sacas no vilarejo: R$ %s" % r.get("total", "—"))


func _t_arquivo() -> void:
	Carreira.dinheiro = 777
	Carreira.salvar()
	Carreira.dinheiro = 888
	Carreira.salvar()
	Carreira.dinheiro = 0
	_conferir(Carreira.carregar() and Carreira.dinheiro == 888, "salva e carrega")
	var f := FileAccess.open(Carreira.arquivo, FileAccess.WRITE)
	f.store_string("{\"versao\": 2, \"dinh")
	f.close()
	_conferir(Carreira.carregar() and Carreira.dinheiro == 777, "arquivo cortado no meio: volta ao anterior")
	Carreira.apagar()
	_conferir(not Carreira.existe() and not Carreira.carregar(), "apagada não carrega")


func _t_melhorias() -> void:
	var forca := Config.numero("guincho", "forca_max")
	var arquivo := FileAccess.get_file_as_string(Config.CAMINHO)
	Carreira.dinheiro = 9000
	for id in Carreira.lista("melhoria"):
		_conferir(Carreira.comprar(id), "%s instalado" % Carreira.melhoria(id, "nome"))
		var efeitos: Dictionary = Carreira.melhoria(id, "efeitos")
		for chave: String in efeitos:
			if not is_equal_approx(Config.numero(chave.get_slice("/", 0), chave.get_slice("/", 1)),
					Config.base(chave.get_slice("/", 0), chave.get_slice("/", 1)) * float(efeitos[chave])):
				_conferir(false, "efeito de %s não valeu" % chave)
	_conferir(is_equal_approx(Config.numero("guincho", "forca_max"), forca * 1.5) and Config.base("guincho", "forca_max") == forca, "guincho puxa 50% mais, arquivo intacto")
	await _abrir()
	_conferir(is_equal_approx(_c.guincho.forca_max(), forca * 1.5) and is_equal_approx(_c.transmissao.get("_p")["potencia"], 1.3), "caminhão do mapa usa as melhorias")
	_conferir(FileAccess.get_file_as_string(Config.CAMINHO) == arquivo, "fisica.cfg não foi tocado")
	Carreira.desativar()
	_conferir(is_equal_approx(_c.guincho.forca_max(), forca), "fora da carreira volta ao original")


func _t_cafe() -> void:
	await _abrir()
	_conferir(_j.zona == Jornada.Zona.COOPERATIVA and _j.pode_interagir(), "começa parado na cooperativa")
	_config(false, false, false)
	var r := await _fazer("cafe", 0, 30, 260)
	_conferir(not r.is_empty() and r["total"] > 850, "café entregue em 4x2 pela ponte: R$ %s" % r.get("total", "—"))
	_conferir(Carreira.liberada("telhas") and _c.carroceria.tipo == "", "descarregou e abriu as telhas")
	_j.dormir()
	await _esperar(0.5)
	_conferir(_j.zona == Jornada.Zona.COOPERATIVA and _c.transmissao.combustivel > 5.0, "dorme e acorda na cooperativa com %.0f L" % _c.transmissao.combustivel)


func _t_cafe_vau() -> void:
	await _abrir()
	_config(true, true, true)
	var r := await _fazer("cafe", 1, 16, 280)
	_conferir(not r.is_empty(), "café entregue pelo vau: R$ %s" % r.get("total", "—"))


func _t_telhas() -> void:
	Carreira.feitas = {"cafe": 1}
	await _abrir()
	_c.transmissao.encher_tanque()
	_config(true, true, true)
	var r := await _fazer("telhas", 0, 16, 420)
	_conferir(not r.is_empty() and r["total"] > 1100, "telhas na capela sem quebrar muito: R$ %s (avaria %.0f%%)" % [r.get("total", "—"), 100.0 * float(r.get("dano", 0.0))])


func _t_gerador() -> void:
	Carreira.feitas = {"cafe": 1, "telhas": 1}
	await _abrir()
	_c.transmissao.encher_tanque()
	_config(true, true, false)
	var r := await _fazer("gerador", 0, 18, 500)
	_conferir(not r.is_empty(), "gerador no posto, de noite e com temporal, sem melhoria: R$ %s" % r.get("total", "—"))
	_conferir(r.get("fim", false), "vale atendido")


func _t_gerador_vau() -> void:
	Carreira.feitas = {"cafe": 1, "telhas": 1}
	Carreira.dinheiro = 9000
	for id in Carreira.lista("melhoria"):
		Carreira.comprar(id)
	await _abrir()
	_c.transmissao.encher_tanque()
	_config(true, true, true)
	var r := await _fazer("gerador", 1, 16, 420)
	print("       pelo vau com tudo instalado: %s" % ["chegou" if not r.is_empty() else "pede guincho"])


func _t_resgate() -> void:
	await _abrir()
	_j.aceitar("cafe", 1)
	_config(false, false, false)
	await _esperar(0.5)
	var t := await _dirigir(_pontos(), 160, 20)
	_conferir(t < 0.0, "de 4x2 atola no brejo")
	var atolado := _c.global_position
	var antes := Carreira.dinheiro
	_j.resgatar("estrada")
	await _esperar(2.0)
	var piso := 0.0
	for r in _c.rodas:
		piso = maxf(piso, r.piso.lama)
	_conferir(_c.global_position.distance_to(atolado) > 15.0 and piso < 0.25 and _c.global_basis.y.y > 0.9,
		"reboque põe em chão firme, a %.0f m (lama %.2f)" % [_c.global_position.distance_to(atolado), piso])
	_conferir(Carreira.dinheiro == antes - 260 and Carreira.resgates == 260 and _c.carroceria.presos() == 6, "cobra e traz a carga")
	_c.global_rotation.z = 1.7
	_c.reposicionar(_c.global_transform)
	await _esperar(1.0)
	_conferir(_c.global_basis.y.y < 0.5, "tombado")
	_j.resgatar("desvirar")
	await _esperar(1.5)
	_conferir(_c.global_basis.y.y > 0.9, "de pé de novo")
	_c.transmissao.combustivel = 0.0
	_j.resgatar("galao")
	_conferir(is_equal_approx(_c.transmissao.combustivel, 25.0), "galão de 25 L")
	_j.resgatar("cooperativa")
	await _esperar(1.0)
	_conferir(_j.zona == Jornada.Zona.COOPERATIVA and Carreira.dinheiro < 0, "volta rebocado, devendo %d" % -Carreira.dinheiro)
	_j.desistir()
	_conferir(Carreira.atual == "" and _c.carroceria.tipo == "", "devolve a carga")


func _t_salvar() -> void:
	await _abrir()
	_j.aceitar("cafe", 0)
	_config(true, false, false)
	await _esperar(0.5)
	await _seguir(_pontos().slice(0, 14), 90, 24)
	_c.carroceria.soltar_cintas()
	_c.cmd_acelerar = 0.0
	_c.cmd_frear = 1.0
	await _esperar(3.0)
	Carreira.dano = 0.2
	var pos := _c.global_position
	var atras := _c.to_global(Vector3(0.98, 0, 6.0))
	var sulco := 0.0
	var onde := Vector2.ZERO
	for i in 400:
		var p := _c.to_global(Vector3(-1.6 + 0.02 * (i % 160), 0, 4.0 + floorf(i / 160.0) * 2.0))
		if _terreno.sulcos.fundo(p.x, p.z) > sulco:
			sulco = _terreno.sulcos.fundo(p.x, p.z)
			onde = Vector2(p.x, p.z)
	var litros := _c.transmissao.combustivel
	var inicio := Time.get_ticks_msec()
	_j.salvar_ja()
	var levou := Time.get_ticks_msec() - inicio
	print("       gravou em %d ms, chão %d KB, atrás %s" % [levou, FileAccess.get_file_as_bytes(Carreira.arquivo + ".chao").size() / 1024, atras.round()])
	await _fechar()
	Carreira.desativar()
	Carreira.dinheiro = 0
	_conferir(Carreira.carregar(), "carrega do disco")
	await _abrir()
	_conferir(_c.global_position.distance_to(pos) < 0.3 and absf(_c.transmissao.combustivel - litros) < 0.2, "caminhão no mesmo lugar (%.2f m), mesmo diesel" % _c.global_position.distance_to(pos))
	_conferir(Carreira.atual == "cafe" and is_equal_approx(Carreira.dano, 0.2) and _c.carroceria.total() == 6 and _c.carroceria.presos() == 0 and _c.carroceria.a_bordo() == 6,
		"mesma entrega, avaria e carga solta na carroceria (%d a bordo)" % _c.carroceria.a_bordo())
	_conferir(sulco > 0.005 and absf(_terreno.sulcos.fundo(onde.x, onde.y) - sulco) < 0.003, "o sulco continua no chão (%.1f cm)" % (sulco * 100.0))
	_conferir(_c.transmissao.quatro_por_quatro, "4x4 continua engatado")
