extends Node
## Progresso do jogador: dinheiro, serviços, frota com as peças de cada veículo, o que foi achado e o mundo guardado.
## Autoload "Carreira". Só cuida de dados e regras; quem mexe no mundo é scripts/mundo/jornada.gd.

signal mudou
## Entrou, saiu ou mudou de mão um veículo da frota.
signal frota_mudou

const CATALOGO := "res://config/entregas.cfg"
## 1: um caminhão só. 2: frota, um de cada vez. 3: a serra inteira, com todos os veículos no mapa.
const VERSAO := 3
const GRUPO_SALVAR := &"salvar_ao_sair"
## Casas do mapa que a neblina cobre, por lado.
const CASAS := 64
## Lado do mapa em metros (o mesmo de pista.json).
const LADO_MAPA := 2048.0

## Os testes apontam para outro arquivo, para não tocar no jogo de quem joga.
var arquivo := "user://carreira.json"
## Falso na pista de teste e no passeio livre: sem dinheiro e sem melhorias.
var ativa := false

var dinheiro := 0
## Veículo dirigido e, para cada um que é do jogador, {"melhorias": [...], "pecas": n, "galao": litros, "estado": {}}.
## "estado" é de scripts/mundo/comboio.gd: lugar, diesel, barro, avaria e carga. Vazio = ainda na garagem.
var veiculo := Config.PADRAO
var frota := {}
## Os números de cada veículo da frota, já com as peças dele: a mesma Ficha que o Caminhao do mapa usa.
var fichas := {}
## Melhorias do veículo em uso.
var melhorias: Array[String]:
	get:
		var lista_: Array[String] = []
		lista_.assign(frota.get(veiculo, {}).get("melhorias", []))
		return lista_
	set(v):
		frota[veiculo]["melhorias"] = Array(v)
		_vestir(veiculo)
## Vezes que cada serviço foi feito.
var feitas := {}
## Serviço em andamento ("" = nenhum), quem leva a carga, rota marcada no mapa e avaria da carga (0 a 1).
var atual := ""
var levando := ""
var rota := 0
var dano := 0.0
## Gastos desde que o serviço começou, para o recibo.
var diesel_no_inicio := 0.0
var diesel_posto := 0.0
var resgates := 0
## Obras concluídas ("ponte", "barreira").
var obras: Array = []
## Lugares conhecidos (aparecem no mapa) e os que já foram abertos: mirantes, esconderijos e carcaças.
var conhecidos: Array = []
var achados: Array = []
## Neblina do mapa: 255 = já visto. CASAS x CASAS, do canto noroeste.
var nevoa := PackedByteArray()
## Estado do mundo guardado (scripts/mundo/jornada.gd lê e escreve). Vazio = começo de carreira.
var mundo := {}

var _catalogo := ConfigFile.new()


func _enter_tree() -> void:
	var erro := _catalogo.load(CATALOGO)
	if erro != OK:
		push_error("Falha ao ler %s (erro %d)" % [CATALOGO, erro])


func valor(secao: String, chave: String) -> Variant:
	return _catalogo.get_value(secao, chave)


func numero(secao: String, chave: String) -> float:
	return float(_catalogo.get_value(secao, chave))


## Nomes curtos ("cafe", "pneu"...) na ordem do arquivo.
func lista(prefixo: String) -> Array[String]:
	var ids: Array[String] = []
	for secao in _catalogo.get_sections():
		if secao.begins_with(prefixo + "_"):
			ids.append(secao.trim_prefix(prefixo + "_"))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(valor(prefixo + "_" + a, "ordem")) < int(valor(prefixo + "_" + b, "ordem")))
	return ids


func chaves(secao: String) -> PackedStringArray:
	return _catalogo.get_section_keys(secao)


func entrega(id: String, chave: String) -> Variant:
	return valor("entrega_" + id, chave)


func melhoria(id: String, chave: String) -> Variant:
	return valor("melhoria_" + id, chave)


# ------------------------------------------------------------------ começo e fim

func nova() -> void:
	dinheiro = int(valor("economia", "dinheiro_inicial"))
	veiculo = Config.PADRAO
	frota = {}
	var tanques: Dictionary = valor("economia", "frota_inicial")
	for id: String in tanques:
		frota[id] = _novo_em_folha(tanques[id])
	feitas = {}
	obras = []
	conhecidos = []
	achados = []
	nevoa = PackedByteArray()
	nevoa.resize(CASAS * CASAS)
	for c: Array in valor("exploracao", "conhecido"):
		desvendar(Vector2(c[0], c[1]), c[2], LADO_MAPA)
	mundo = {}
	_zerar_servico()
	ativar()


func ativar() -> void:
	ativa = true
	fichas = {}
	for id: String in frota:
		_vestir(id)
	Config.assumir(fichas[veiculo])
	mudou.emit()


## Sai da carreira (passeio livre, pista de teste, menu): os veículos voltam ao original.
func desativar() -> void:
	if ativa:
		ativa = false
		Config.assumir(Ficha.new(Config.PADRAO))


# ------------------------------------------------------------------ serviços

func e_socorro(id: String) -> bool:
	return entrega(id, "tipo") == "socorro"


## Chave que nem todo serviço tem.
func entrega_ou(id: String, chave: String, senao: Variant) -> Variant:
	return _catalogo.get_value("entrega_" + id, chave, senao)


## Únicos veículos que servem (vazio = qualquer um onde a carga caiba).
func so(id: String) -> Array:
	return entrega_ou(id, "so", [])


func precisa(id: String) -> Array:
	return entrega_ou(id, "precisa", [])


func liberada(id: String) -> bool:
	return precisa(id).all(func(antes: String) -> bool: return vezes(antes) > 0)


## Obra e socorro acontecem uma vez só.
func unica(id: String) -> bool:
	return e_socorro(id) or entrega_ou(id, "abre", "") != ""


func disponivel(id: String) -> bool:
	return liberada(id) and not (unica(id) and vezes(id) > 0)


func do_quadro(base: String) -> Array[String]:
	return lista("entrega").filter(func(id: String) -> bool: return entrega(id, "de") == base)


## O veículo serve para este serviço? Para socorrer, qualquer um vai.
func cabe(id: String, quem := "") -> bool:
	if e_socorro(id):
		return true
	quem = veiculo if quem == "" else quem
	return (so(id).is_empty() or quem in so(id)) and not Carroceria.lugares(entrega(id, "carga"), quem).is_empty()


func vezes(id: String) -> int:
	return int(feitas.get(id, 0))


## Todo o quadro, menos o que é só para um tipo de veículo pequeno.
func todas_feitas() -> bool:
	return lista("entrega").all(func(id: String) -> bool: return vezes(id) > 0)


func frete(id: String) -> int:
	var cheio := float(entrega(id, "frete"))
	if not e_socorro(id) and so(id).is_empty():
		var carga: String = entrega(id, "carga")
		var quem := levando if levando != "" and id == atual else veiculo
		var no_padrao := Carroceria.lugares(carga, Config.PADRAO).size()
		if no_padrao > 0 and cabe(id, quem):
			cheio *= float(Carroceria.lugares(carga, quem).size()) / no_padrao
	return snappedi(roundi(cheio if vezes(id) == 0 else cheio * numero("economia", "frete_repetido")), 10)


func aceitar(id: String, qual_rota: int, litros: float) -> void:
	_zerar_servico()
	atual = id
	levando = "" if e_socorro(id) else veiculo
	rota = qual_rota
	diesel_no_inicio = litros
	mudou.emit()


func desistir() -> void:
	dinheiro -= int(valor("resgate", "desistir"))
	_zerar_servico()
	mudou.emit()


## Conta o que será pago, sem pagar. `inteiros` de `total` volumes a bordo (socorro: 1 de 1).
func recibo(inteiros: int, total: int, litros: float) -> Dictionary:
	var cheio := frete(atual)
	var perda := roundi(cheio * (1.0 - float(inteiros) / maxi(1, total)))
	var avaria := roundi((cheio - perda) * dano * numero("economia", "desconto_avaria"))
	return {"id": atual, "frete": cheio, "perdidos": total - inteiros, "perda": perda, "dano": dano, "avaria": avaria,
		"diesel": maxf(0.0, diesel_no_inicio + diesel_posto - litros), "resgates": resgates,
		"total": cheio - perda - avaria}


## Paga, registra e devolve os serviços que este abriu.
func concluir(conta: Dictionary) -> Array[String]:
	var antes := lista("entrega").filter(liberada)
	dinheiro += int(conta["total"])
	feitas[atual] = vezes(atual) + 1
	var obra: String = entrega_ou(atual, "abre", "")
	if obra != "" and not obras.has(obra):
		obras.append(obra)
	_zerar_servico()
	mudou.emit()
	return lista("entrega").filter(func(id: String) -> bool: return liberada(id) and not antes.has(id))


func _zerar_servico() -> void:
	atual = ""
	levando = ""
	rota = 0
	dano = 0.0
	resgates = 0
	diesel_posto = 0.0


# ------------------------------------------------------------------ dinheiro

func pode_fiado(preco: int) -> bool:
	return dinheiro - preco >= -int(valor("economia", "fiado_max"))


func pagar(preco: int) -> void:
	dinheiro -= preco
	mudou.emit()


func pagar_resgate(preco: int) -> void:
	if atual != "":
		resgates += preco
	pagar(preco)


## Preço de uma quantidade de diesel na bomba dada ("" = galão do resgate).
func preco_diesel(litros: float, bomba := "") -> int:
	return ceili(litros * preco_litro(bomba))


func preco_litro(bomba := "") -> float:
	return numero("economia", "preco_diesel") if bomba == "" else numero("bomba_" + bomba, "preco")


## O jogo inteiro escreve dinheiro assim: R$ 1.250.
static func reais(n: int) -> String:
	var t := str(absi(n))
	var i := t.length() - 3
	while i > 0:
		t = t.insert(i, ".")
		i -= 3
	return ("− R$ " if n < 0 else "R$ ") + t


# ------------------------------------------------------------------ melhorias

func tem(id: String) -> bool:
	return melhorias.has(id)


## Peça achada no mapa só entra na oficina depois do achado.
func conhecida(id: String) -> bool:
	return not _catalogo.get_value("melhoria_" + id, "achada", false) or achados.has("melhoria_" + id)


func comprar(id: String) -> bool:
	var preco := preco_melhoria(id)
	if tem(id) or not conhecida(id) or dinheiro < preco:
		return false
	(frota[veiculo]["melhorias"] as Array).append(id)
	dinheiro -= preco
	_vestir(veiculo)
	mudou.emit()
	return true


## Peça de caminhão grande custa mais: a ficha diz quanto.
func preco_melhoria(id: String) -> int:
	return snappedi(roundi(float(melhoria(id, "preco")) * float(Config.ficha("preco_melhoria", veiculo))), 10)


## Multiplicadores das peças de um veículo: "secao/chave" -> fator.
func _fatores(id: String) -> Dictionary:
	var fatores := {}
	for peca: String in frota[id]["melhorias"]:
		var efeitos: Dictionary = melhoria(peca, "efeitos")
		for chave: String in efeitos:
			fatores[chave] = float(fatores.get(chave, 1.0)) * float(efeitos[chave])
	return fatores


func _vestir(id: String) -> void:
	if fichas.has(id):
		(fichas[id] as Ficha).vestir(id, _fatores(id))
	else:
		fichas[id] = Ficha.new(id, _fatores(id))


# ------------------------------------------------------------------ frota

func _novo_em_folha(litros: float) -> Dictionary:
	return {"melhorias": [], "pecas": 1, "galao": 0.0, "estado": {"diesel": litros}}


func possui(id: String) -> bool:
	return frota.has(id)


func preco_veiculo(id: String) -> int:
	return int(Config.ficha("preco", id))


## À vista, como as melhorias.
func comprar_veiculo(id: String) -> bool:
	if possui(id) or dinheiro < preco_veiculo(id):
		return false
	dinheiro -= preco_veiculo(id)
	ganhar_veiculo(id, Config.de_outro(id, "combustivel", "tanque_litros") * numero("economia", "diesel_novo"))
	return true


## Comprado, ou achado no mato e posto para rodar.
func ganhar_veiculo(id: String, litros: float) -> void:
	frota[id] = _novo_em_folha(litros)
	_vestir(id)
	frota_mudou.emit()
	mudou.emit()


## Passa o volante. Quem muda a câmera e os comandos é scripts/mundo/jornada.gd.
func dirigir(id: String) -> bool:
	if not possui(id):
		return false
	veiculo = id
	Config.assumir(fichas[id])
	mudou.emit()
	return true


# ------------------------------------------------------------------ socorro

func cabem_pecas(id := "") -> int:
	return int((fichas[id if id != "" else veiculo] as Ficha).numero("apoio", "pecas"))


func cabe_galao(id := "") -> float:
	return (fichas[id if id != "" else veiculo] as Ficha).numero("apoio", "galao")


func pecas() -> int:
	return int(frota[veiculo]["pecas"])


func galao() -> float:
	return float(frota[veiculo]["galao"])


func por_pecas(n: int) -> int:
	var cabem := clampi(cabem_pecas() - pecas(), 0, n)
	frota[veiculo]["pecas"] = pecas() + cabem
	return cabem


func por_no_galao(litros: float) -> float:
	var entra := clampf(cabe_galao() - galao(), 0.0, litros)
	frota[veiculo]["galao"] = galao() + entra
	return entra


func usar_peca() -> bool:
	if pecas() <= 0:
		return false
	frota[veiculo]["pecas"] = pecas() - 1
	return true


func tirar_do_galao(litros: float) -> float:
	var saiu := minf(litros, galao())
	frota[veiculo]["galao"] = galao() - saiu
	return saiu


# ------------------------------------------------------------------ exploração

## Abre a neblina em volta de um ponto (m). Devolve se abriu alguma casa nova.
func desvendar(onde: Vector2, raio: float, lado: float) -> bool:
	var casa := lado / CASAS
	var c := (onde + Vector2.ONE * lado * 0.5) / casa
	var r := raio / casa
	var novo := false
	for z in range(maxi(0, floori(c.y - r)), mini(CASAS - 1, ceili(c.y + r)) + 1):
		for x in range(maxi(0, floori(c.x - r)), mini(CASAS - 1, ceili(c.x + r)) + 1):
			# A borda clareia aos poucos, para a neblina não ter degrau.
			var v := int(clampf((r - Vector2(x + 0.5, z + 0.5).distance_to(c)) / 1.2 + 0.5, 0.0, 1.0) * 255.0)
			var i := z * CASAS + x
			if v > nevoa[i]:
				novo = novo or (v > 127 and nevoa[i] <= 127)
				nevoa[i] = v
	return novo


func vista(onde: Vector2, lado: float) -> bool:
	var c := Vector2i(((onde / lado + Vector2.ONE * 0.5) * CASAS).floor()).clampi(0, CASAS - 1)
	return nevoa[c.y * CASAS + c.x] > 127


func explorado() -> float:
	var n := 0
	for v in nevoa:
		n += 1 if v > 127 else 0
	return float(n) / nevoa.size()


# ------------------------------------------------------------------ salvamento

func existe() -> bool:
	return FileAccess.file_exists(arquivo) or FileAccess.file_exists(arquivo + ".antes")


## Escreve num arquivo ao lado e só então troca: se a luz cair no meio, sobra o anterior.
func salvar() -> bool:
	if not ativa:
		return false
	var dados := {"versao": VERSAO, "dinheiro": dinheiro, "veiculo": veiculo, "frota": frota, "feitas": feitas, "atual": atual,
		"levando": levando, "obras": obras, "conhecidos": conhecidos, "achados": achados, "nevoa": Marshalls.raw_to_base64(nevoa), "rota": rota, "dano": dano, "diesel_no_inicio": diesel_no_inicio, "diesel_posto": diesel_posto, "resgates": resgates,
		"mundo": mundo}
	var novo := FileAccess.open(arquivo + ".novo", FileAccess.WRITE)
	if novo == null:
		push_error("Não foi possível gravar %s" % arquivo)
		return false
	var ok := novo.store_string(JSON.stringify(dados))
	novo.close()
	if not ok:
		push_error("Disco cheio? %s não foi gravado" % arquivo)
		return false
	if FileAccess.file_exists(arquivo):
		DirAccess.rename_absolute(arquivo, arquivo + ".antes")
	return DirAccess.rename_absolute(arquivo + ".novo", arquivo) == OK


## Lê o arquivo; se estiver estragado, tenta o anterior.
func carregar() -> bool:
	for caminho: String in [arquivo, arquivo + ".antes"]:
		if not FileAccess.file_exists(caminho):
			continue
		var leitor := JSON.new()
		if leitor.parse(FileAccess.get_file_as_string(caminho)) != OK or not leitor.data is Dictionary:
			push_warning("%s está estragado" % caminho)
			continue
		if _ler(leitor.data):
			ativar()
			return true
		push_warning("%s não é uma carreira válida" % caminho)
	return false


func _ler(d: Dictionary) -> bool:
	var versao := int(d.get("versao", 0))
	if versao < 1 or versao > VERSAO or not d.has("dinheiro"):
		return false
	if versao == 1:
		_para_frota(d)
	if versao <= 2:
		_para_serra(d)
	if not _ler_frota(d.get("frota", {}), d.get("veiculo", "")):
		return false
	dinheiro = int(d["dinheiro"])
	feitas = d.get("feitas", {})
	atual = d.get("atual", "")
	levando = d.get("levando", "")
	if not lista("entrega").has(atual) or (levando != "" and not frota.has(levando)):
		_zerar_servico()
	else:
		rota = int(d.get("rota", 0))
		dano = float(d.get("dano", 0.0))
		diesel_no_inicio = float(d.get("diesel_no_inicio", 0.0))
		diesel_posto = float(d.get("diesel_posto", 0.0))
		resgates = int(d.get("resgates", 0))
	obras = d.get("obras", [])
	conhecidos = d.get("conhecidos", [])
	achados = d.get("achados", [])
	nevoa = Marshalls.base64_to_raw(d["nevoa"]) if d.has("nevoa") else PackedByteArray()
	nevoa.resize(CASAS * CASAS)
	mundo = d.get("mundo", {})
	return true


## Carreira da versão 1: o caminhão dela vira o primeiro da frota.
static func _para_frota(d: Dictionary) -> void:
	var antes: Dictionary = d.get("mundo", {})
	d["veiculo"] = Config.PADRAO
	d["frota"] = {Config.PADRAO: {"melhorias": d.get("melhorias", []), "diesel": antes.get("diesel", 0.0), "sujeira": antes.get("sujeira", 0.0)}}


## Carreira da versão 2, do mapa pequeno: tudo que era do jogador continua dele, de volta à garagem, e a picape de apoio vem junto.
func _para_serra(d: Dictionary) -> void:
	for id: String in d["frota"]:
		var v: Dictionary = d["frota"][id]
		v["estado"] = {"diesel": v.get("diesel", 0.0), "sujeira": v.get("sujeira", 0.0)}
	var tanques: Dictionary = valor("economia", "frota_inicial")
	for id: String in tanques:
		if not d["frota"].has(id):
			d["frota"][id] = _novo_em_folha(tanques[id])
	d["atual"] = ""
	d["mundo"] = {}


func _ler_frota(lida: Dictionary, em_uso: String) -> bool:
	var conhecidos_ := Config.veiculos()
	var nova_frota := {}
	for id: String in lida:
		if not conhecidos_.has(id):
			continue
		var v: Dictionary = lida[id]
		nova_frota[id] = {"melhorias": Array(v.get("melhorias", [])).filter(func(m: String) -> bool: return lista("melhoria").has(m)),
			"pecas": int(v.get("pecas", 1)), "galao": float(v.get("galao", 0.0)), "estado": v.get("estado", {})}
	if not nova_frota.has(em_uso):
		return false
	frota = nova_frota
	veiculo = em_uso
	return true


func apagar() -> void:
	for fim: String in ["", ".antes", ".novo", ".chao"]:
		if FileAccess.file_exists(arquivo + fim):
			DirAccess.remove_absolute(arquivo + fim)
