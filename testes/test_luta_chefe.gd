extends RefCounted
func test_pocao_antes_da_luta_nao_conta() -> bool:
	var l := LutaChefe.new()
	l.pocao_usada()
	l.iniciar()
	return l.vencer() == ["matou", "venceu_sem_pocao"]
func test_pocao_durante_a_luta_conta() -> bool:
	var l := LutaChefe.new()
	l.iniciar()
	l.pocao_usada()
	return l.vencer() == ["matou"]
func test_nova_tentativa_zera() -> bool:
	var l := LutaChefe.new()
	l.iniciar()
	l.pocao_usada()
	l.abandonar()
	var fora := l.vencer()
	l.iniciar()
	return fora.is_empty() and l.vencer().size() == 2
