extends RefCounted
const C := "user://teste_partida.json"
func _nova() -> Partida:
	return Partida.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json")), JSON.parse_string(FileAccess.get_file_as_string("res://dados/missoes.json")))
func test_salva_e_volta_igual() -> bool:
	var p := _nova()
	p.progressao.ganhar(700)
	p.arvore.comprar("shunpo", 5)
	p.equipar(2, "shunpo")
	p.feitos.registrar("sobreviveu", "lycaon", "fundo", 3)
	p.descobertos = ["firstia", "campos", "borda", "fundo"]
	p.equipar_suprema("vazio_ilimitado")
	p.inventario.ouro = 77
	p.inventario.adicionar("pocao", 2)
	p.missoes.indice = 1
	p.relogio.avancar(800.0)
	Salvamento.gravar(C, p.exportar())
	var q := _nova()
	q.importar(Salvamento.carregar(C))
	return q.exportar() == p.exportar() and q.suprema == "vazio_ilimitado" and q.equipadas == ["", "", "shunpo", ""]
func test_equipar() -> bool:
	var p := _nova()
	p.arvore.comprar("shunpo", 5)
	return not p.equipar(0, "chidori") and p.equipar(0, "shunpo") and p.equipar(3, "shunpo") and p.equipadas == ["", "", "", "shunpo"] and not p.equipar_suprema("kamehameha")
func test_devolver_pontos_cobra_e_desequipa() -> bool:
	var p := _nova()
	p.arvore.comprar("shunpo", 5)
	p.equipar(0, "shunpo")
	var sem_ouro := p.devolver_pontos(100)
	p.inventario.ouro = 100
	return not sem_ouro and p.devolver_pontos(100) and p.inventario.ouro == 0 and p.equipadas == ["", "", "", ""] and p.arvore.pontos_livres(5) == 4
