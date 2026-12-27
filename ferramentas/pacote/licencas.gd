extends SceneTree
## Escreve as licenças da Godot e do que vem dentro dela: a MIT exige que o texto siga junto com o executável.
## Uso: godot --headless -s ferramentas/pacote/licencas.gd -- destino.txt


func _init() -> void:
	var texto := "GODOT ENGINE\n\n%s\n\nCOMPONENTES DE TERCEIROS DA GODOT\n" % Engine.get_license_text()
	for parte: Dictionary in Engine.get_copyright_info():
		texto += "\n%s\n" % parte["name"]
		for p: Dictionary in parte["parts"]:
			texto += "  (c) %s\n  Licença: %s\n" % ["\n  (c) ".join(PackedStringArray(p["copyright"])), p["license"]]
	var licencas: Dictionary = Engine.get_license_info()
	for nome: String in licencas:
		texto += "\n\n===== %s =====\n%s\n" % [nome, licencas[nome]]
	var arquivo := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	arquivo.store_string(texto)
	quit()
