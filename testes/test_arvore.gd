extends RefCounted
func _nova() -> Arvore:
	return Arvore.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json")))
func test_exige_pontos_gastos() -> bool:
	var a := _nova()
	return not a.comprar("chidori", 10) and a.comprar("shunpo", 10) and a.comprar("chidori", 10) and a.comprar("segunda_marcha", 10)
func test_nao_compra_sem_ponto_nem_repetida() -> bool:
	var a := _nova()
	return not a.comprar("shunpo", 1) and a.comprar("shunpo", 2) and not a.comprar("shunpo", 10)
func test_nivel_10_nao_compra_todas() -> bool:
	var a := _nova()
	for id in a.defs.comuns: a.comprar(id, 10)
	return a.compradas.size() == 5 and a.pontos_livres(10) == 1
func test_devolver() -> bool:
	var a := _nova()
	a.comprar("shunpo", 10)
	a.devolver()
	return a.pontos_livres(10) == 9
func test_suprema_nao_se_compra_e_sai_so_pelo_feito() -> bool:
	var a := _nova()
	var f := Feitos.new()
	f.registrar("matou", "rei_goblin", "clareira", 1)
	var antes := a.supremas_liberadas(f)
	f.registrar("venceu_sem_pocao", "rei_goblin", "clareira", 2)
	return not a.comprar("kamehameha", 10) and antes.is_empty() and a.supremas_liberadas(f) == ["kamehameha"]
