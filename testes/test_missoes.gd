extends RefCounted
func _novas() -> Missoes:
	return Missoes.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/missoes.json")))
func test_so_entrega_quando_pronta() -> bool:
	var m := _novas()
	var f := Feitos.new()
	for i in 4: f.registrar("matou", "coelho", "borda", 1)
	var cedo := m.entregar(f)
	f.registrar("matou", "coelho", "borda", 1)
	return cedo.is_empty() and int(m.entregar(f).xp) == 60 and m.atual().id == "trilha"
func test_carroca_achada_antes_da_missao_conta() -> bool:
	var m := _novas()
	var f := Feitos.new()
	f.registrar("achou", "carroca", "fundo", 1)
	for i in 5: f.registrar("matou", "coelho", "borda", 1)
	f.registrar("venceu_grupo", "trilha", "borda", 1)
	for i in 3:
		if m.entregar(f).is_empty(): return false
	return m.atual().id == "javalis" and m.entregar(f).is_empty()
