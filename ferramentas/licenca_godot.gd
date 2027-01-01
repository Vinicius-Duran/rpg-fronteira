extends SceneTree
## Grava no caminho dado depois de "--" as licenças da Godot e do que vem dentro dela, que precisam
## acompanhar o jogo. Usado por ferramentas/exportar.sh.
func _initialize() -> void:
	var arquivo := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	arquivo.store_string("Este jogo usa a Godot Engine (godotengine.org).\n\n" + Engine.get_license_text())
	for parte: Dictionary in Engine.get_copyright_info():
		arquivo.store_string("\n%s\n" % parte.name)
		for trecho: Dictionary in parte.parts:
			arquivo.store_string("  %s\n  Licença: %s\n" % ["\n  ".join(trecho.copyright), trecho.license])
	var textos := Engine.get_license_info()
	for nome: String in textos:
		arquivo.store_string("\n--- %s ---\n\n%s\n" % [nome, textos[nome]])
	arquivo.close()
	quit()
