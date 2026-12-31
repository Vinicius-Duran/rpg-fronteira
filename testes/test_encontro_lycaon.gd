extends RefCounted
func test_sobrevive_em_180s() -> bool:
	var e := EncontroLycaon.new()
	return e.avancar(179.0, true, true) == "ativo" and e.avancar(1.0, true, true) == "sobreviveu"
func test_sair_ou_morrer_encerra() -> bool:
	var a := EncontroLycaon.new()
	var b := EncontroLycaon.new()
	return a.avancar(200.0, false, true) == "encerrado" and a.avancar(200.0, true, true) == "encerrado" and b.avancar(200.0, true, false) == "encerrado"
