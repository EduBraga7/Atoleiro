class_name Qualidade
extends RefCounted
## Nível de imagem escolhido no menu, guardado em user://ajustes.cfg.

const ARQUIVO := "user://ajustes.cfg"
const GRUPO := "qualidade"
## escala = resolução 3D (abaixo de 1 entra o FSR); capim = fração das touceiras.
const NIVEIS := [
	{"nome": "Alta", "escala": 1.0, "ssr": true, "ssao": true, "nevoa": true, "capim": 1.0, "sombra": 4096, "sombra_ate": 140.0},
	{"nome": "Média", "escala": 0.85, "ssr": false, "ssao": true, "nevoa": true, "capim": 0.65, "sombra": 4096, "sombra_ate": 110.0},
	{"nome": "Baixa", "escala": 0.7, "ssr": false, "ssao": false, "nevoa": false, "capim": 0.35, "sombra": 2048, "sombra_ate": 75.0},
]

static var _nivel := -1


static func nivel() -> int:
	if _nivel < 0:
		var cfg := ConfigFile.new()
		# Na primeira vez o arquivo não existe: vale o padrão.
		var _erro := cfg.load(ARQUIVO)
		_nivel = clampi(int(cfg.get_value("imagem", "qualidade", _sugerido())), 0, NIVEIS.size() - 1)
	return _nivel


## Sem escolha salva: vídeo integrado (notebook) começa no nível leve, senão o próprio menu engasga antes da troca.
static func _sugerido() -> int:
	var integrado := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	return NIVEIS.size() - 1 if integrado else 0


static func atual() -> Dictionary:
	return NIVEIS[nivel()]


static func texto() -> String:
	return "Imagem: %s" % atual()["nome"]


static func proxima(arvore: SceneTree) -> void:
	_nivel = (nivel() + 1) % NIVEIS.size()
	var cfg := ConfigFile.new()
	var _erro := cfg.load(ARQUIVO)
	cfg.set_value("imagem", "qualidade", _nivel)
	cfg.save(ARQUIVO)
	arvore.call_group(GRUPO, "ajustar_qualidade")
