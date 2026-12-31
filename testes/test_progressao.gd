extends RefCounted
func test_curva_total() -> bool:
	var soma := 0
	for n in range(1, 10): soma += Progressao.xp_para_subir(n)
	return soma == 2250 and Progressao.xp_para_subir(10) == 0
func test_sobe_varios_niveis_e_guarda_a_sobra() -> bool:
	var p := Progressao.new()
	return p.ganhar(160) == 2 and p.nivel == 3 and p.xp == 10
func test_para_no_nivel_10() -> bool:
	var p := Progressao.new()
	return p.ganhar(99999) == 9 and p.nivel == 10 and p.xp == 0 and p.ganhar(50) == 0
func test_vida() -> bool:
	return Progressao.vida_max(1) == 100 and Progressao.vida_max(10) == 235
