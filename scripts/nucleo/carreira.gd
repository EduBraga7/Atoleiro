extends Node
## Progresso do jogador: dinheiro, entregas, frota com as melhorias de cada veículo e o mundo guardado. Autoload "Carreira".
## Só cuida de dados e regras; quem mexe no mundo é scripts/mundo/jornada.gd.

signal mudou
signal melhorou(id: String)
## Comprou ou trocou de veículo.
signal frota_mudou

const CATALOGO := "res://config/entregas.cfg"
## 1: um caminhão só. 2: frota.
const VERSAO := 2
const GRUPO_SALVAR := &"salvar_ao_sair"

## Os testes apontam para outro arquivo, para não tocar no jogo de quem joga.
var arquivo := "user://carreira.json"
## Falso na pista de teste e no passeio livre: sem dinheiro e sem melhorias.
var ativa := false

var dinheiro := 0
## Veículo em uso e, para cada um que é do jogador, {"melhorias": [...], "diesel": litros, "sujeira": 0 a 1}.
var veiculo := Config.PADRAO
var frota := {}
## Melhorias do veículo em uso.
var melhorias: Array[String]:
	get:
		var lista_: Array[String] = []
		lista_.assign(frota.get(veiculo, {}).get("melhorias", []))
		return lista_
	set(v):
		frota[veiculo]["melhorias"] = Array(v)
## Vezes que cada entrega foi feita.
var feitas := {}
## Entrega em andamento ("" = nenhuma), rota marcada no mapa e avaria da carga (0 a 1).
var atual := ""
var rota := 0
var dano := 0.0
## Gastos desde que a entrega começou, para o recibo.
var diesel_no_inicio := 0.0
var diesel_posto := 0.0
var resgates := 0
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


func entrega(id: String, chave: String) -> Variant:
	return valor("entrega_" + id, chave)


func melhoria(id: String, chave: String) -> Variant:
	return valor("melhoria_" + id, chave)


# ------------------------------------------------------------------ começo e fim

func nova() -> void:
	dinheiro = int(valor("economia", "dinheiro_inicial"))
	veiculo = Config.PADRAO
	frota = {veiculo: _novo_em_folha(numero("economia", "diesel_inicial"))}
	feitas.clear()
	mundo = {}
	_zerar_entrega()
	ativar()


func ativar() -> void:
	ativa = true
	_vestir()
	mudou.emit()


## Sai da carreira (passeio livre, pista de teste, menu): o caminhão volta ao original.
func desativar() -> void:
	ativa = false
	Config.multiplicar({})


# ------------------------------------------------------------------ entregas

## Veículo que um serviço extra exige ("" = entrega da carreira, qualquer um onde a carga caiba).
func exige(id: String) -> String:
	return _catalogo.get_value("entrega_" + id, "exige", "")


## A primeira está sempre aberta; cada uma libera a próxima. Serviço extra abre com o veículo certo na garagem.
func liberada(id: String) -> bool:
	if exige(id) != "":
		return possui(exige(id))
	var ids := lista("entrega")
	var n := ids.find(id)
	return n == 0 or vezes(ids[n - 1]) > 0


## O veículo em uso serve para esta entrega?
func cabe(id: String) -> bool:
	return exige(id) in ["", veiculo] and not Carroceria.lugares(entrega(id, "carga"), veiculo).is_empty()


func vezes(id: String) -> int:
	return int(feitas.get(id, 0))


func todas_feitas() -> bool:
	return lista("entrega").all(func(id: String) -> bool: return exige(id) != "" or vezes(id) > 0)


func frete(id: String) -> int:
	var cheio := float(entrega(id, "frete"))
	if exige(id) == "" and cabe(id):
		var carga: String = entrega(id, "carga")
		cheio *= float(Carroceria.lugares(carga, veiculo).size()) / Carroceria.lugares(carga, Config.PADRAO).size()
	return roundi(cheio if vezes(id) == 0 else cheio * numero("economia", "frete_repetido"))


func aceitar(id: String, qual_rota: int, litros: float) -> void:
	_zerar_entrega()
	atual = id
	rota = qual_rota
	diesel_no_inicio = litros
	mudou.emit()


func desistir() -> void:
	dinheiro -= int(valor("resgate", "desistir"))
	_zerar_entrega()
	mudou.emit()


## Conta o que será pago, sem pagar. `inteiros` de `total` volumes a bordo.
func recibo(inteiros: int, total: int, litros: float) -> Dictionary:
	var cheio := frete(atual)
	var perda := roundi(cheio * (1.0 - float(inteiros) / maxi(1, total)))
	var avaria := roundi((cheio - perda) * dano * numero("economia", "desconto_avaria"))
	return {"id": atual, "frete": cheio, "perdidos": total - inteiros, "perda": perda, "dano": dano, "avaria": avaria,
		"diesel": maxf(0.0, diesel_no_inicio + diesel_posto - litros), "resgates": resgates,
		"total": cheio - perda - avaria}


func concluir(conta: Dictionary) -> void:
	dinheiro += int(conta["total"])
	feitas[atual] = vezes(atual) + 1
	_zerar_entrega()
	mudou.emit()


func _zerar_entrega() -> void:
	atual = ""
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


## A bomba mais próxima de um lugar do mapa.
func bomba_perto(onde: Vector2) -> String:
	var ids := lista("bomba")
	ids.sort_custom(func(a: String, b: String) -> bool:
		return onde.distance_squared_to(Vector2(numero("bomba_" + a, "x"), numero("bomba_" + a, "z"))) \
			< onde.distance_squared_to(Vector2(numero("bomba_" + b, "x"), numero("bomba_" + b, "z"))))
	return ids[0]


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


func comprar(id: String) -> bool:
	var preco := preco_melhoria(id)
	if tem(id) or dinheiro < preco:
		return false
	(frota[veiculo]["melhorias"] as Array).append(id)
	dinheiro -= preco
	_vestir()
	mudou.emit()
	return true


## Peça de caminhão grande custa mais: a ficha diz quanto.
func preco_melhoria(id: String) -> int:
	return snappedi(roundi(float(melhoria(id, "preco")) * float(Config.ficha("preco_melhoria", veiculo))), 10)


func _vestir() -> void:
	var fatores := {}
	for id in melhorias:
		var efeitos: Dictionary = melhoria(id, "efeitos")
		for chave: String in efeitos:
			fatores[chave] = float(fatores.get(chave, 1.0)) * float(efeitos[chave])
	Config.vestir(veiculo, fatores)
	for id in lista("melhoria"):
		melhorou.emit(id)


# ------------------------------------------------------------------ frota

func _novo_em_folha(litros: float) -> Dictionary:
	return {"melhorias": [], "diesel": litros, "sujeira": 0.0}


func possui(id: String) -> bool:
	return frota.has(id)


func preco_veiculo(id: String) -> int:
	return int(Config.ficha("preco", id))


## Com carga a bordo ninguém troca de caminhão. Compra à vista, como as melhorias.
func comprar_veiculo(id: String) -> bool:
	if possui(id) or atual != "" or dinheiro < preco_veiculo(id):
		return false
	dinheiro -= preco_veiculo(id)
	frota[id] = _novo_em_folha(Config.de_outro(id, "combustivel", "tanque_litros") * numero("economia", "diesel_novo"))
	return trocar(id)


func trocar(id: String) -> bool:
	if not possui(id) or atual != "" or id == veiculo:
		return false
	veiculo = id
	_vestir()
	frota_mudou.emit()
	mudou.emit()
	return true


# ------------------------------------------------------------------ salvamento

func existe() -> bool:
	return FileAccess.file_exists(arquivo) or FileAccess.file_exists(arquivo + ".antes")


## Escreve num arquivo ao lado e só então troca: se a luz cair no meio, sobra o anterior.
func salvar() -> bool:
	if not ativa:
		return false
	var dados := {"versao": VERSAO, "dinheiro": dinheiro, "veiculo": veiculo, "frota": frota, "feitas": feitas, "atual": atual,
		"rota": rota, "dano": dano, "diesel_no_inicio": diesel_no_inicio, "diesel_posto": diesel_posto, "resgates": resgates,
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
	if not _ler_frota(d.get("frota", {}), d.get("veiculo", "")):
		return false
	dinheiro = int(d["dinheiro"])
	feitas = d.get("feitas", {})
	atual = d.get("atual", "")
	if not lista("entrega").has(atual):
		atual = ""
	rota = int(d.get("rota", 0))
	dano = float(d.get("dano", 0.0))
	diesel_no_inicio = float(d.get("diesel_no_inicio", 0.0))
	diesel_posto = float(d.get("diesel_posto", 0.0))
	resgates = int(d.get("resgates", 0))
	mundo = d.get("mundo", {})
	return true


## Carreira da versão 1: o caminhão dela vira o primeiro da frota.
static func _para_frota(d: Dictionary) -> void:
	var antes: Dictionary = d.get("mundo", {})
	d["veiculo"] = Config.PADRAO
	d["frota"] = {Config.PADRAO: {"melhorias": d.get("melhorias", []), "diesel": antes.get("diesel", 0.0), "sujeira": antes.get("sujeira", 0.0)}}


func _ler_frota(lida: Dictionary, em_uso: String) -> bool:
	var conhecidos := Config.veiculos()
	var nova_frota := {}
	for id: String in lida:
		if not conhecidos.has(id):
			continue
		var v: Dictionary = lida[id]
		nova_frota[id] = {"melhorias": Array(v.get("melhorias", [])).filter(func(m: String) -> bool: return lista("melhoria").has(m)),
			"diesel": float(v.get("diesel", 0.0)), "sujeira": float(v.get("sujeira", 0.0))}
	if not nova_frota.has(em_uso):
		return false
	frota = nova_frota
	veiculo = em_uso
	return true


func apagar() -> void:
	for fim: String in ["", ".antes", ".novo", ".chao"]:
		if FileAccess.file_exists(arquivo + fim):
			DirAccess.remove_absolute(arquivo + fim)
