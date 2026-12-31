extends SceneTree
# Roda só os arquivos de teste passados após "--" (mesma lógica de testes/rodar.gd).
func _initialize() -> void:
	var alvos := OS.get_cmdline_user_args()
	var falhas := 0
	var total := 0
	for arq in alvos:
		var script = load("res://testes/" + arq)
		if script == null or not script.can_instantiate():
			print("FALHOU ", arq, " (nao compila)")
			falhas += 1
			continue
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"):
				continue
			total += 1
			root.get_node("Jogo").partida = null
			var ok = await script.new().call(m.name)
			if ok != true:
				falhas += 1
				print("FALHOU ", arq, "::", m.name)
	print("%d testes, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 or total == 0 else 0)
