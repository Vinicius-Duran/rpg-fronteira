extends RefCounted
func test_dano() -> bool:
	return Combate.dano(12, 1, 1.0) == 12 and Combate.dano(26, 8, 1.4) == 49
func test_quatro_esquivas_seguidas() -> bool:
	var f := Recurso.new(100.0, 25.0)
	for i in 4:
		if not f.gastar(25.0): return false
	var quinta := f.gastar(25.0)
	f.avancar(1.0)
	return not quinta and f.gastar(25.0)
func test_nao_passa_do_maximo() -> bool:
	var e := Recurso.new(100.0, 5.0)
	e.avancar(60.0)
	return e.atual == 100.0
