extends "res://testes/teste_rotas.gd"
## Joga a carreira sozinho no mapa de verdade: aceita, dirige, entrega, recebe, melhora, salva e pede resgate.
##   godot --headless --fixed-fps 120 --path . res://testes/teste_carreira.tscn [-- nome ...]

const ARQUIVO := "user://carreira_teste_%d.json"

var _j: Jornada


func _init() -> void:
	_casos = ["regras", "catalogo", "frota", "arquivo", "melhorias", "patio", "volante", "apoio", "vet", "carcaca", "explorar", "obras",
		"cafe", "cafe_vau", "telhas", "gerador", "feira", "toras", "remedio", "resgate", "salvar"]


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
	_terreno.amostrar(a, false, _sonda, _c.ficha)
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
	_c.jogador = false
	_c.descansa = false
	_c.acordar()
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
				print("       parou em %s, alvo %s | %s" % [_c.global_position.round(), alvo, _estado()])
				return -1.0
	_c.cmd_volante = 0.0
	return t


func _estado() -> String:
	var tr := _c.transmissao
	return "m%s %d rpm, 4x4 %s, freio %.1f mão %s gás %.1f vol %.1f, congelado %s, diesel %.0f, rodas %s, rampa %.0f°" % [tr.texto_marcha(), tr.rpm, tr.quatro_por_quatro, _c.cmd_frear, _c.cmd_freio_mao, _c.cmd_acelerar, _c.cmd_volante,
		_c.freeze, tr.combustivel, _c.rodas.map(func(r: Roda) -> String: return "%s %.2f %.0fkN s%.1f lama%.2f molh%.2f" % [r.piso.nome(), r.afundamento, r.carga / 1000.0, r.escorrega_long, r.piso.lama, _terreno.molhado]), rad_to_deg(asin(-_c.global_basis.z.y))]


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
	_conferir(Carreira.disponivel("cafe") and not Carreira.liberada("telhas") and not Carreira.liberada("gerador"), "no primeiro dia só o café está aberto na cooperativa")
	Carreira.aceitar("cafe", 0, 50.0)
	Carreira.dano = 0.5
	var c := Carreira.recibo(3, 6, 40.0)
	_conferir(c["frete"] == 900 and c["perda"] == 450 and c["avaria"] == 135 and c["total"] == 315 and is_equal_approx(c["diesel"], 10.0),
		"recibo desconta o que faltou e o que quebrou (%s)" % c["total"])
	var novos := Carreira.concluir(c)
	_conferir(Carreira.dinheiro == 665 and novos.has("telhas") and novos.has("vet") and Carreira.atual == "", "recebe e abre os próximos: %s" % ", ".join(novos))
	_conferir(Carreira.frete("cafe") == 630, "repetida paga menos")
	_conferir(not Carreira.comprar("motor") and Carreira.dinheiro == 665, "sem dinheiro a oficina não vende")
	_conferir(not Carreira.comprar("corrente") and not Carreira.conhecida("corrente"), "peça de achar não se compra antes de achada")
	Carreira.feitas["vet"] = 1
	_conferir(not Carreira.disponivel("vet") and Carreira.disponivel("cafe"), "socorro não se repete; frete, sim")
	Carreira.pagar(5000)
	_conferir(Carreira.dinheiro == -4335 and not Carreira.pode_fiado(1), "resgate vale fiado; diesel tem limite")
	_conferir(Carreira.reais(1234567) == "R$ 1.234.567" and Carreira.reais(-450) == "− R$ 450" and Carreira.reais(0) == "R$ 0", "dinheiro escrito à brasileira")


## O arquivo de serviços fecha: tudo que ele cita existe, cabe e dá para alcançar.
func _t_catalogo() -> void:
	await _abrir()
	var erros: Array[String] = []
	var todos := Carreira.lista("entrega")
	for id in todos:
		for chave: String in ["nome", "destino", "quem", "recado", "obrigado", "frete", "hora", "tempo"]:
			if Carreira.entrega_ou(id, chave, null) == null:
				erros.append("%s sem %s" % [id, chave])
		if not Carreira.lista("quadro").has(Carreira.entrega(id, "de")) or not _j.lugares.has(Carreira.entrega(id, "onde" if Carreira.e_socorro(id) else "para")):
			erros.append("%s: lugar que não existe" % id)
			continue
		for antes: String in Carreira.precisa(id):
			if not todos.has(antes):
				erros.append("%s precisa de %s" % [id, antes])
		var servem := Config.veiculos().filter(func(v: String) -> bool: return Carreira.cabe(id, v))
		if servem.is_empty() or (not Carreira.so(id).is_empty() and servem.size() != Carreira.so(id).size()):
			erros.append("%s: servem só %s" % [id, servem])
		for i in (Carreira.entrega(id, "rotas") as Array).size():
			for t: String in _j.trechos(id, i):
				if not (_dados["rotas"] as Dictionary).has(t.trim_prefix("-").get_slice("/", 0)):
					erros.append("%s: estrada %s" % [id, t])
			var pontos := _j.tracar(id, i)
			var litros := _j.estradas.litros(pontos)
			if pontos.size() < 4 or litros > 60.0:
				print("       %-12s rota %d: %5.0f m  %4.1f L   %s" % [id, i, Estradas.comprimento(pontos), litros, ", ".join(servem)])
			if pontos.size() < 4 or litros > 115.0:
				erros.append("%s: rota %d com %d pontos e %.0f L" % [id, i, pontos.size(), litros])
	# Dá para chegar ao fim fazendo só o que está aberto?
	var feitos := 1
	while feitos > 0:
		feitos = 0
		for id in todos:
			if Carreira.disponivel(id) and Carreira.vezes(id) == 0:
				Carreira.feitas[id] = 1
				feitos += 1
	if not Carreira.todas_feitas():
		erros.append("serviços que nunca abrem")
	var achaveis: Array[String] = []
	for lugar: String in _j.lugares:
		if _j.lugares[lugar]["tipo"] in ["esconderijo", "carcaca"]:
			if _j.lugares[lugar]["tipo"] == "carcaca" and Exploracao.carcaca(lugar)[0] == "veiculo":
				if not Config.veiculos().has(Exploracao.carcaca(lugar)[1]):
					erros.append("carcaça %s sem veículo" % lugar)
			else:
				var premio := Exploracao.premio(lugar)
				if premio[0] == "melhoria":
					achaveis.append(premio[1])
	for m in Carreira.lista("melhoria"):
		if not Carreira.conhecida(m) and not achaveis.has(m):
			erros.append("melhoria %s não está em lugar nenhum" % m)
	for oficina in Carreira.lista("oficina"):
		for v: String in Carreira.valor("oficina_" + oficina, "vende"):
			if not Config.veiculos().has(v):
				erros.append("à venda: %s" % v)
	_conferir(erros.is_empty(), "%d serviços conferidos: %s" % [todos.size(), "tudo certo" if erros.is_empty() else "; ".join(erros)])


func _t_frota() -> void:
	_conferir(Carreira.frota.keys() == ["tropeiro", "mutuca"] and Config.veiculo == "tropeiro", "começa com o Tropeiro e a Mutuca de apoio")
	_conferir(not Carreira.comprar_veiculo("boiadeiro") and not Carreira.dirigir("boiadeiro"), "sem dinheiro não compra, sem comprar não usa")
	Carreira.dinheiro = 30000
	Carreira.comprar("pneu")
	var preco := Carreira.preco_melhoria("motor")
	Carreira.dirigir("mutuca")
	_conferir(not Carreira.tem("pneu") and Carreira.preco_melhoria("motor") < preco, "as peças são de cada um, e na leve custam menos (%d contra %d)" % [Carreira.preco_melhoria("motor"), preco])
	Carreira.feitas = {"cafe": 1}
	_conferir(Carreira.cabe("feira") and not Carreira.cabe("gerador") and Carreira.frete("cafe") == 210, "leva a feira, não leva o gerador, café paga por saca (%d)" % Carreira.frete("cafe"))
	Carreira.comprar("motor")
	_conferir(Carreira.comprar_veiculo("boiadeiro") and Config.veiculo == "mutuca" and Carreira.dirigir("boiadeiro") and Carreira.melhorias.is_empty(), "comprou o Boiadeiro e passou para ele")
	_conferir(Carreira.frete("cafe") == 1050, "Boiadeiro leva dez sacas e recebe por dez")
	_conferir(Carreira.cabem_pecas("mutuca") > Carreira.cabem_pecas("tropeiro") and is_equal_approx((Carreira.fichas["mutuca"] as Ficha).numero("motor", "potencia"), 1.3)
		and is_equal_approx((Carreira.fichas["boiadeiro"] as Ficha).numero("motor", "potencia"), 1.0), "cada ficha com os seus números, ao mesmo tempo")
	Carreira.dirigir("mutuca")
	Carreira.obras.append("ponte")
	Carreira.achados.append("melhoria_corrente")
	Carreira.desvendar(Vector2(100, -300), 200, 2048.0)
	var visto := Carreira.explorado()
	Carreira.salvar()
	Carreira.nova()
	_conferir(Carreira.explorado() < visto - 0.02 and Carreira.carregar() and Config.veiculo == "mutuca" and Carreira.tem("motor") and Carreira.frota.size() == 3 and Carreira.frota["tropeiro"]["melhorias"] == ["pneu"],
		"frota inteira volta do disco")
	_conferir(Carreira.obras == ["ponte"] and Carreira.conhecida("corrente") and is_equal_approx(Carreira.explorado(), visto) and Carreira.vista(Vector2(100, -300), 2048.0)
		and not Carreira.vista(Vector2(700, 700), 2048.0), "obras, achados e neblina também (%.0f%% do mapa)" % (visto * 100.0))
	# Carreiras gravadas nas versões anteriores.
	for velha: Dictionary in [
			{"versao": 1, "dinheiro": 1234, "melhorias": ["motor"], "feitas": {"cafe": 2}, "atual": "", "mundo": {"diesel": 41.5, "sujeira": 0.3}},
			{"versao": 2, "dinheiro": 1234, "veiculo": "tropeiro", "frota": {"tropeiro": {"melhorias": ["motor"], "diesel": 41.5, "sujeira": 0.3}, "boiadeiro": {"melhorias": [], "diesel": 90, "sujeira": 0}},
				"feitas": {"cafe": 2}, "atual": "telhas", "rota": 0, "dano": 0.1, "mundo": {"onde": [0, 0, 0, 0, 0, 0, 1], "hora": 2}}]:
		Carreira.apagar()
		var f := FileAccess.open(Carreira.arquivo, FileAccess.WRITE)
		f.store_string(JSON.stringify(velha))
		f.close()
		_conferir(Carreira.carregar() and Carreira.dinheiro == 1234 and Config.veiculo == "tropeiro" and Carreira.tem("motor") and Carreira.vezes("cafe") == 2 and Carreira.atual == "" and Carreira.possui("mutuca"),
			"carreira salva na versão %d abre com tudo" % velha["versao"])
	await _abrir()
	_conferir(absf(_c.transmissao.combustivel - 41.5) < 0.1 and _j.zona == Jornada.Zona.QUADRO and _j.comboio.frota.size() == 3, "e o mapa novo abre com os três na cooperativa")


## Pátio e bomba no mapa de verdade.
func _t_patio() -> void:
	Carreira.dinheiro = 9000
	await _abrir()
	_conferir(_estacionados() == (Carreira.valor("oficina_oficina", "vende") as Array).size(), "%d à venda no pátio" % _estacionados())
	_config(false, false, false)
	# Da cooperativa ao posto e do posto à oficina, dirigindo.
	_c.cmd_freio_mao = false
	var t := await _dirigir(_caminho_ate("vereda"), 90, 14)
	await _parar()
	_conferir(t > 0.0 and _j.zona == Jornada.Zona.BOMBA and _j.lugar == "vereda" and _j.pode_interagir(), "para na bomba do Vereda (%s, %s)" % [_c.global_position.round(), _j.convite()])
	var litros := _c.transmissao.combustivel
	_j.abastecer(50.0, _j.lugar)
	_conferir(is_equal_approx(_c.transmissao.combustivel, litros + 50.0) and Carreira.dinheiro == 9000 - 310, "50 L por R$ 310")
	_j.abastecer(500.0, _j.lugar, true)
	_conferir(is_equal_approx(Carreira.galao(), Carreira.cabe_galao()), "galões cheios: %d L" % Carreira.galao())
	_conferir(Carreira.preco_diesel(50.0, "bomba_vila") == 355, "na vila é mais caro")
	t = await _dirigir(_caminho_ate("oficina"), 120, 14)
	await _parar()
	_conferir(t > 0.0 and _j.zona == Jornada.Zona.OFICINA and _j.pode_interagir(), "chega na oficina (%s, %s)" % [_c.global_position.round(), _j.convite()])
	_c.avaria = 0.5
	var custo := _j.custo_conserto()
	var antes := Carreira.dinheiro
	_j.consertar_na_oficina()
	_j.comprar_pecas(1)
	_conferir(_c.avaria == 0.0 and Carreira.pecas() == 2 and Carreira.dinheiro == antes - custo - 80, "conserta por %s e leva uma peça" % Carreira.reais(custo))
	var tropeiro := _c
	var vendidos := _estacionados()
	_conferir(_j.comprar_veiculo("boiadeiro"), "compra o Boiadeiro")
	_c = _j.caminhao()
	await _esperar(1.5)
	_conferir(_c != tropeiro and _c.rodas.size() == 6 and _c.mass > 8000.0 and _c.global_basis.y.y > 0.98 and _estacionados() == vendidos - 1 and tropeiro.global_position.distance_to(_c.global_position) > 5.0,
		"sai de 6x6 da vaga dele, com o Tropeiro ainda na oficina")
	# Os dois têm de sair do pátio sem bater em nada.
	for id: String in ["boiadeiro", "tropeiro"]:
		if id != Carreira.veiculo:
			_j.dirigir(id)
			_c = _j.caminhao()
			_c.jogador = false
		_c.cmd_freio_mao = false
		await _esperar(1.0)
		var saida := _j.estradas.caminho(_no_plano(_c), _j.onde_fica("capela"))
		var ate: Array = []
		for p in saida:
			if p.distance_to(_no_plano(_c)) > 16.0 and ate.size() < (7 if id == "boiadeiro" else 4):
				ate.append(p)
		t = await _dirigir(ate, 90, 12)
		_conferir(t > 0.0, "%s sai da oficina para a estrada em %.0f s" % [id, t])
		await _parar()


func _no_plano(c: Caminhao) -> Vector2:
	return Vector2(c.global_position.x, c.global_position.z)


## Todos os veículos existem ao mesmo tempo e o volante passa de um para o outro.
func _t_volante() -> void:
	Carreira.feitas = {"cafe": 1}
	await _abrir()
	var tropeiro := _c
	var mutuca: Caminhao = _j.comboio.frota["mutuca"]
	await _esperar(4.0)
	_conferir(mutuca.global_position.distance_to(tropeiro.global_position) > 4.0 and mutuca.global_basis.y.y > 0.98 and mutuca.freeze, "Mutuca espera ao lado, dormindo")
	_j.aceitar("telhas", 0)
	await _esperar(0.5)
	_conferir(_j.dirigir("mutuca") and _j.caminhao() == mutuca and Config.veiculo == "mutuca" and not mutuca.freeze, "passa para o volante da Mutuca")
	_conferir(mutuca.tem_motorista() and not tropeiro.tem_motorista(), "o motorista vai junto: cabine do Tropeiro vazia")
	_conferir(tropeiro.carroceria.total() == 4 and Carreira.levando == "tropeiro" and mutuca.carroceria.tipo == "", "a carga continua no Tropeiro")
	mutuca.jogador = false
	mutuca.cmd_freio_mao = false
	mutuca.cmd_acelerar = 0.6
	await _esperar(4.0)
	var andou := mutuca.velocidade_kmh()
	mutuca.cmd_acelerar = 0.0
	mutuca.cmd_frear = 1.0
	await _esperar(3.0)
	mutuca.cmd_frear = 0.0
	_conferir(andou > 8.0 and tropeiro.velocidade_total() < 0.05, "ela anda (%.0f km/h), ele não" % andou)
	_j.salvar_ja()
	var onde := mutuca.global_position
	await _fechar()
	Carreira.desativar()
	_conferir(Carreira.carregar(), "carrega")
	await _abrir()
	_conferir(Config.veiculo == "mutuca" and _c.global_position.distance_to(onde) < 0.3 and (_j.comboio.frota["tropeiro"] as Caminhao).carroceria.total() == 4 and Carreira.levando == "tropeiro",
		"volta ao volante da Mutuca, com as telhas no Tropeiro")
	_j.dirigir("tropeiro")
	_c = _j.caminhao()
	_c.jogador = false
	_por_em(_j.destino(), _c)
	await _esperar(1.5)
	_conferir(_j.zona == Jornada.Zona.DESTINO, "só quem leva a carga descarrega")
	_conferir(not _j.entregar().is_empty(), "e recebe")


## Perto de outro veículo: peça, diesel e cabo.
func _t_apoio() -> void:
	Carreira.dirigir("mutuca")
	Carreira.por_pecas(5)
	Carreira.por_no_galao(30.0)
	await _abrir()
	var t: Caminhao = _j.comboio.frota["tropeiro"]
	_por_em(_no_plano(t) + Vector2(4.5, 0.0), _c)
	t.avaria = 0.6
	t.transmissao.combustivel = 2.0
	await _esperar(1.5)
	_j.zona = Jornada.Zona.NENHUMA
	var perto := _j.comboio.perto(_c.global_position, 9.5, _c)
	_conferir(perto.has(t), "Tropeiro ao alcance")
	_conferir(_j.consertar(t) and is_equal_approx(t.avaria, 0.26) and Carreira.pecas() == 5, "uma peça tira 34% de avaria")
	_conferir(is_equal_approx(_j.passar_diesel(t, 20.0), 20.0) and absf(t.transmissao.combustivel - 22.0) < 0.1 and is_equal_approx(Carreira.galao(), 10.0), "20 L do galão para o tanque dele")
	var meu := _c.transmissao.combustivel
	_conferir(is_equal_approx(_j.passar_diesel(t, 25.0), 25.0) and absf(_c.transmissao.combustivel - meu + 15.0) < 0.1, "acabou o galão: o resto sai do tanque")


## Socorro inteiro: vai de Mutuca, prende o cabo no veterinário, puxa e recebe.
func _t_vet() -> void:
	Carreira.feitas = {"cafe": 1}
	Carreira.dirigir("mutuca")
	await _abrir()
	_j.aceitar("vet", 0)
	var v := _j.socorrido()
	await _esperar(3.0)
	_conferir(v != null and v.ficha.id == "mutuca" and v.ficha != _c.ficha and _j.falta_socorro().size() > 0, "veterinário atolado: falta %s" % ", ".join(_j.falta_socorro()))
	await _socorrer(v, 45.0)
	_conferir(_j.falta_socorro().is_empty(), "está livre (falta: %s)" % ", ".join(_j.falta_socorro()))
	_c.guincho.soltar()
	await _esperar(3.0)
	_por_em(_no_plano(v) + Vector2(3.6, 0.0), _c)
	await _esperar(1.0)
	_conferir(_j.zona == Jornada.Zona.RECEBER, "convite: %s" % _j.convite())
	var r := _j.entregar()
	_conferir(r.get("total", 0) == 650 and Carreira.vezes("vet") == 1 and _j.socorrido() == null, "recebe %s" % Carreira.reais(r.get("total", 0)))


## Sai puxando a si mesmo pela ancoragem ou árvore da frente.
func _sair_no_guincho(c: Caminhao) -> void:
	for i in c.guincho.amarras.pontos.size():
		var local := c.global_transform.affine_inverse() * c.guincho.amarras.pontos[i]
		if local.z < -9.0 and local.z > -38.0 and absf(local.x) < -local.z * 0.5 and c.guincho.prender(i):
			break
	c.guincho.comando = 1.0
	c.cmd_acelerar = 0.35
	await _esperar(20.0)
	c.guincho.comando = 0.0
	c.cmd_acelerar = 0.0
	c.guincho.soltar()


## Põe o carro de apoio adiante do atolado, no trecho firme, crava a sapata e recolhe; repete até ele sair.
func _socorrer(v: Caminhao, segundos: float) -> void:
	var inicio := _no_plano(v)
	for tentativa in 6:
		var frente := Vector2(-v.global_basis.z.x, -v.global_basis.z.z).normalized()
		var p := Vector2.INF
		var pontos := _j.estradas.caminho(_no_plano(v), _no_plano(v) + frente * 300.0)
		var alcance := _c.guincho.alcance() * 0.85
		for q in pontos:
			var d := q.distance_to(_no_plano(v))
			if d > 14.0 and d < alcance and (q - _no_plano(v)).dot(frente) > 0.0:
				_terreno.amostrar(Vector3(q.x, 0.0, q.y), false, _sonda, _c.ficha)
				if p == Vector2.INF or _sonda.lama < 0.25:
					p = q
		if p == Vector2.INF:
			p = _no_plano(v) + frente * alcance
		_por_em(p, _c)
		var longe := p + (p - _no_plano(v)).normalized() * 5.0
		_c.reposicionar(Transform3D(Basis(Vector3.UP, atan2(p.x - longe.x, p.y - longe.y)), Vector3(p.x, _terreno.altura(p.x, p.y) + 0.12, p.y)))
		await _esperar(1.0)
		_c.cmd_freio_mao = true
		if not _c.ancorado:
			_c.alternar_sapata()
		if not _c.guincho.prender_em(v, true):
			_conferir(false, "cabo não alcança (%.0f m)" % p.distance_to(_no_plano(v)))
			return
		var antes := _no_plano(v)
		_c.guincho.comando = 1.0
		await _esperar(segundos)
		_c.guincho.comando = 0.0
		print("       puxada %d: ele andou %.1f m, eu escorreguei %.1f m, lama %.2f, tensão %.1f t" % [tentativa + 1, antes.distance_to(_no_plano(v)), p.distance_to(_no_plano(_c)), v.rodas[0].piso.lama, _c.guincho.tensao / 9810.0])
		if _c.ancorado:
			_c.alternar_sapata()
		_c.guincho.soltar()
		_c.cmd_freio_mao = false
		if inicio.distance_to(_no_plano(v)) > 23.0 and Jornada._em_chao_firme(v):
			return


## Carcaça: chega, conserta, abastece e ela vira da frota.
func _t_carcaca() -> void:
	Carreira.dirigir("mutuca")
	await _abrir()
	for lugar: String in _j.lugares:
		if _j.lugares[lugar]["tipo"] != "carcaca" or Exploracao.carcaca(lugar)[0] != "veiculo":
			continue
		var id: String = Exploracao.carcaca(lugar)[1]
		var alvo: Caminhao = _j.comboio.outros[lugar]
		var antes := alvo.global_position
		await _esperar(2.0)
		_conferir(alvo.global_position.distance_to(antes) < 0.6 and alvo.global_basis.y.y > 0.95, "%s parado no mato (%.2f m)" % [id, alvo.global_position.distance_to(antes)])
		Carreira.por_pecas(6)
		Carreira.por_no_galao(80.0)
		# Ao lado, nunca na frente: parada ela é uma parede.
		_por_em(_no_plano(alvo) + Vector2(alvo.global_basis.x.x, alvo.global_basis.x.z).normalized() * 4.6, _c)
		await _esperar(1.0)
		var n := 0
		while _j.pecas_para_andar(alvo) > 0 and n < 6:
			_j.consertar(alvo)
			n += 1
		_conferir(not Carreira.possui(id), "sem diesel ainda não anda")
		_j.passar_diesel(alvo, 30.0)
		_conferir(Carreira.possui(id) and _j.comboio.frota.has(id) and not _j.comboio.outros.has(lugar), "%s entrou para a frota com %d %s" % [id, n, "peça" if n == 1 else "peças"])
		await _esperar(0.3)
		_conferir(_j.dirigir(id), "e já dirige")
		var c := _j.caminhao()
		c.jogador = false
		await _esperar(1.0)
		c.cmd_freio_mao = false
		c.transmissao.quatro_por_quatro = true
		c.transmissao.reduzida = true
		c.transmissao.bloqueio = true
		# Sem jogador ele dormiria atolado, com as rodas girando.
		c.descansa = false
		c.acordar()
		var daqui := c.global_position
		c.cmd_acelerar = 0.8
		await _esperar(6.0)
		c.cmd_acelerar = 0.0
		var andou := c.global_position.distance_to(daqui)
		var como := "sozinho"
		if andou < 2.0:
			como = "no próprio guincho"
			await _sair_no_guincho(c)
			andou = c.global_position.distance_to(daqui)
		_conferir(andou > 2.0, "anda %.1f m %s" % [andou, como])
		_j.dirigir("mutuca")


func _t_explorar() -> void:
	Carreira.dirigir("mutuca")
	await _abrir()
	await _esperar(1.0)
	var antes := Carreira.explorado()
	_conferir(antes > 0.03 and antes < 0.08, "começa vendo só o Vale (%.1f%%)" % (antes * 100.0))
	var dinheiro := Carreira.dinheiro
	var conhecia := Carreira.conhecidos.size()
	_por_em(_j.onde_fica("m_capela"), _c)
	await _esperar(1.0)
	_conferir(Carreira.achados.has("m_capela") and Carreira.dinheiro == dinheiro + 120 and Carreira.explorado() > antes + 0.08 and Carreira.conhecidos.size() > conhecia,
		"do mirante abre %.0f%% do mapa e marca %d lugares" % [Carreira.explorado() * 100.0, Carreira.conhecidos.size() - conhecia])
	for id: String in ["e_grota", "e_represa", "e_lago", "c_vau"]:
		_por_em(_j.onde_fica(id) + Vector2(3.4, 0.0), _c)
		await _esperar(1.2)
		_conferir(_j.zona == Jornada.Zona.ACHADO and _j.lugar == id, "%s ao alcance (%s)" % [id, _j.convite()])
		if _j.zona != Jornada.Zona.ACHADO:
			continue
		var a := _j.exploracao.abrir(id)
		print("       %s | %s | %s" % a)
		await _esperar(0.2)
		_conferir(Carreira.achados.has(id) and _j.exploracao.ao_alcance(_no_plano(_c)) == "", "aberto uma vez só")
	_conferir(Carreira.conhecida("respiro") and not Carreira.conhecida("tanque"), "o respiro já aparece na oficina")
	_j.salvar_ja()
	await _fechar()
	Carreira.desativar()
	Carreira.carregar()
	await _abrir()
	_conferir(not _j.exploracao.ao_alcance(_j.onde_fica("e_grota")) == "e_grota" and _j.exploracao.ao_alcance(_j.onde_fica("e_garimpo")) == "e_garimpo", "caixote aberto não volta")


func _t_obras() -> void:
	await _abrir()
	var cidade := _j.onde_fica("cidade")
	var fazenda := _j.onde_fica("fazenda")
	var volta := Estradas.comprimento(_j.estradas.caminho(cidade, fazenda))
	_por_em(_j.onde_fica("pedreira"), _c)
	_j.aceitar("brita", 0)
	_por_em(_j.destino(), _c)
	await _esperar(1.5)
	_conferir(not _j.entregar().is_empty() and Carreira.obras == ["ponte"], "brita entregue abre a Ponte Alta")
	var agora := Estradas.comprimento(_j.estradas.caminho(cidade, fazenda))
	_conferir(agora < volta * 0.6, "da cidade à fazenda: antes %.0f m, agora %.0f m" % [volta, agora])
	# De frente para a estrada, como quem chegou por ela.
	var pontos := Array(_j.estradas.caminho(_no_plano(_c), fazenda)).filter(func(p: Vector2) -> bool: return p.distance_to(_no_plano(_c)) > 14.0)
	_c.reposicionar(_j.comboio.no_chao(_c.global_position.x, _c.global_position.z, rad_to_deg(atan2(_c.global_position.x - pontos[0].x, _c.global_position.z - pontos[0].y))))
	await _esperar(0.5)
	_config(true, false, false)
	var t := await _dirigir(pontos, 160, 20)
	_conferir(t > 0.0, "e dá para passar por cima dela (%.0f s)" % t)


func _por_em(p: Vector2, c: Caminhao) -> void:
	c.reposicionar(_j.comboio.no_chao(p.x, p.y, rad_to_deg(c.global_rotation.y)))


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


func _caminho_ate(lugar: String) -> Array:
	var alvo := _j.onde_fica(lugar)
	var pontos := Array(_j.estradas.caminho(_no_plano(_c), alvo)).filter(func(p: Vector2) -> bool: return p.distance_to(_no_plano(_c)) > 13.0 and p.distance_to(alvo) > 9.0)
	return pontos + [alvo]


func _com(veiculo: String) -> void:
	Carreira.dinheiro = 20000
	Carreira.feitas = {"cafe": 1}
	if not Carreira.possui(veiculo):
		Carreira.comprar_veiculo(veiculo)
	Carreira.dirigir(veiculo)
	await _abrir()
	_c.transmissao.encher_tanque()


func _t_feira() -> void:
	await _com("mutuca")
	_config(true, false, false)
	var r := await _fazer("feira", 0, 32, 260)
	_conferir(not r.is_empty() and r["total"] > 1000, "Mutuca leva a feira à praça: R$ %s" % r.get("total", "—"))


func _t_toras() -> void:
	await _com("boiadeiro")
	_config(true, false, false)
	var r := await _fazer("toras", 0, 24, 300)
	_conferir(not r.is_empty() and r["perdidos"] == 0, "Boiadeiro atravessa a ponte com 14 toras: R$ %s" % r.get("total", "—"))


func _t_remedio() -> void:
	Carreira.feitas = {"cafe": 1}
	await _abrir()
	_c.transmissao.encher_tanque()
	_config(true, false, false)
	var r := await _fazer("remedio", 0, 30, 700)
	_conferir(not r.is_empty() and r["total"] > 900, "vacina em São Bento, a %.0f km: R$ %s" % [Estradas.comprimento(_j.tracar("remedio", 0)) / 1000.0, r.get("total", "—")])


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
		Carreira.achados.append("melhoria_" + id)
	# Várias mexem no mesmo número: o efeito é o produto de todas.
	var espera := {}
	for id in Carreira.lista("melhoria"):
		_conferir(Carreira.comprar(id), "%s instalado" % Carreira.melhoria(id, "nome"))
		var efeitos: Dictionary = Carreira.melhoria(id, "efeitos")
		for chave: String in efeitos:
			espera[chave] = float(espera.get(chave, 1.0)) * float(efeitos[chave])
			if not is_equal_approx(Config.numero(chave.get_slice("/", 0), chave.get_slice("/", 1)),
					Config.base(chave.get_slice("/", 0), chave.get_slice("/", 1)) * float(espera[chave])):
				_conferir(false, "efeito de %s não valeu" % chave)
	_conferir(is_equal_approx(Config.numero("guincho", "forca_max"), forca * 1.5 * 1.45) and Config.base("guincho", "forca_max") == forca, "guincho pesado e roldana somam, arquivo intacto")
	await _abrir()
	_conferir(is_equal_approx(_c.guincho.forca_max(), forca * 1.5 * 1.45) and is_equal_approx(_c.transmissao.get("_p")["potencia"], 1.3), "caminhão do mapa usa as melhorias")
	_conferir(FileAccess.get_file_as_string(Config.CAMINHO) == arquivo, "fisica.cfg não foi tocado")
	Carreira.desativar()
	_conferir(is_equal_approx(Config.numero("guincho", "forca_max"), forca), "fora da carreira volta ao original")


func _t_cafe() -> void:
	await _abrir()
	_conferir(_j.zona == Jornada.Zona.QUADRO and _j.pode_interagir(), "começa parado na cooperativa")
	_config(false, false, false)
	var r := await _fazer("cafe", 0, 30, 260)
	_conferir(not r.is_empty() and r["total"] > 850, "café entregue em 4x2 pela ponte: R$ %s" % r.get("total", "—"))
	_conferir(Carreira.liberada("telhas") and _c.carroceria.tipo == "", "descarregou e abriu as telhas")
	_j.dormir()
	await _esperar(0.5)
	_conferir(_j.zona == Jornada.Zona.QUADRO and _c.transmissao.combustivel > 5.0, "dorme e acorda na cooperativa com %.0f L" % _c.transmissao.combustivel)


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


func _t_resgate() -> void:
	await _abrir()
	_j.aceitar("cafe", 1)
	_config(false, false, false)
	await _esperar(0.5)
	var t := await _dirigir(_pontos(), 160, 20)
	_conferir(t < 0.0, "de 4x2 atola no brejo")
	var atolado := _c.global_position
	var antes := Carreira.dinheiro
	_c.cmd_acelerar = 0.0
	_j.resgatar("estrada")
	await _esperar(2.0)
	var piso := 0.0
	for r in _c.rodas:
		piso = maxf(piso, r.piso.lama)
	_conferir(_c.global_position.distance_to(atolado) > 15.0 and piso < 0.25 and _c.global_basis.y.y > 0.9,
		"reboque põe em chão firme, a %.0f m (lama %.2f)" % [_c.global_position.distance_to(atolado), piso])
	_conferir(Carreira.dinheiro == antes - 260 and Carreira.resgates == 260 and _c.carroceria.presos() == 6, "cobra e traz a carga")
	# De rodas para cima e um pouco no alto: deitado de lado, conforme o lugar, ele rolava de volta sozinho.
	_c.global_rotation.z = PI
	_c.global_position.y += 3.2
	_c.reposicionar(_c.global_transform)
	await _esperar(2.0)
	_conferir(_c.global_basis.y.y < 0.5, "tombado")
	_j.resgatar("desvirar")
	await _esperar(1.5)
	_conferir(_c.global_basis.y.y > 0.9, "de pé de novo")
	_c.transmissao.combustivel = 0.0
	_j.resgatar("galao")
	_conferir(is_equal_approx(_c.transmissao.combustivel, 25.0), "galão de 25 L")
	_j.resgatar("cooperativa")
	await _esperar(1.0)
	_conferir(_j.zona == Jornada.Zona.QUADRO and Carreira.dinheiro < 0, "volta rebocado, devendo %d" % -Carreira.dinheiro)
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
