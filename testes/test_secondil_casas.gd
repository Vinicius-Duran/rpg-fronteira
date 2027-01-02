extends RefCounted
## Secondil por dentro: portas, câmera e o que se alcança, com as provas das casas de Firstia.

const REGIAO := "res://mundo/regioes/alvorada.tscn"


func _casas() -> RefCounted:
	var t: RefCounted = load("res://testes/test_interiores.gd").new()
	t.cena_da_regiao = REGIAO
	t.cidade = "Secondil"
	t.arquivo = Secondil.DADOS
	t.minimo_de_pontos = 15
	return t


func test_entra_andando_por_toda_porta_de_rua_ate_o_meio_da_sala() -> bool:
	var t: RefCounted = load("res://testes/test_portas.gd").new()
	t.cena_da_regiao = REGIAO
	t.arquivo = Secondil.DADOS
	t.total_de_portas = 5
	return await t.test_entra_andando_por_toda_porta_de_rua_ate_o_meio_da_sala()


func test_camera_fica_dentro_da_sala_e_longe_do_heroi() -> bool:
	return await _casas().test_camera_fica_dentro_da_sala_e_longe_do_heroi()


func test_todo_ponto_e_morador_de_casa_se_alcanca_do_chao() -> bool:
	return await _casas().test_todo_ponto_e_morador_de_casa_se_alcanca_do_chao()
