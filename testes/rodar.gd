extends SceneTree
# Teste passa somente se devolver true: erro de execução aborta a função e devolve null.
func _initialize() -> void:
	var falhas := 0
	var total := 0
	for arq in DirAccess.get_files_at("res://testes"):
		if not (arq.begins_with("test_") and arq.ends_with(".gd")):
			continue
		var script = load("res://testes/" + arq)
		if script == null or not script.can_instantiate():
			print("FALHOU ", arq, " (nao compila)")
			falhas += 1
			continue
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"):
				continue
			total += 1
			var ok = await script.new().call(m.name)
			if ok != true:
				falhas += 1
				print("FALHOU ", arq, "::", m.name)
	print("%d testes, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 or total == 0 else 0)
