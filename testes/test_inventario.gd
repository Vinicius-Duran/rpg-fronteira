extends RefCounted
func test_ate_5_pocoes() -> bool:
	var i := Inventario.new()
	return i.adicionar("pocao", 3) == 3 and i.adicionar("pocao", 4) == 2 and i.itens.pocao == 5
func test_nao_gasta_nem_remove_o_que_nao_tem() -> bool:
	var i := Inventario.new()
	i.ouro = 50
	return not i.gastar(51) and not i.gastar(-10) and i.gastar(50) and i.ouro == 0 and not i.remover("pocao", 1)
func test_derrota_custa_10_por_cento() -> bool:
	var i := Inventario.new()
	i.ouro = 255
	i.penalidade_derrota()
	return i.ouro == 230
