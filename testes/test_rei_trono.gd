extends RefCounted

# O rei e o trono: a luta é no meio da clareira, e ele volta para o assento sem ficar preso.
# A cena é a mesma de test_rei_goblin.gd.
var _base: RefCounted = load("res://testes/test_rei_goblin.gd").new()

func _longe_do_trono() -> float:
	return _base._rei.global_position.distance_to(_base._clareira.global_position)

func test_luta_fora_do_trono_e_volta() -> bool:
	await _base._preparar()
	var rei: ReiGoblin = _base._rei
	var resultado := true
	for vez in 2:
		_base._jogador.global_position = Vector3(0.0, 0.0, -14.0)
		await _base._avancar(1.0)
		var desceu: bool = _longe_do_trono() > 6.5 and absf(rei.global_position.y) < 0.1 and rei.estado == "rugindo"
		var solido: bool = rei.trono not in rei.get_collision_exceptions()
		# Fugir no meio devolve o rei ao assento, onde o corpo do trono não o empurra.
		_base._jogador.global_position = Vector3(0.0, 0.0, -40.0)
		await _base._avancar(0.5)
		var sentou: bool = rei.estado == "trono" and _longe_do_trono() < 0.05
		if not (desceu and solido and sentou):
			print("vez ", vez, " desceu ", desceu, " sólido ", solido, " sentou ", sentou, " em ", rei.global_position)
			resultado = false
	await _base._destruir()
	return resultado

func test_fugir_durante_o_salto_devolve_ao_trono() -> bool:
	await _base._preparar()
	_base._jogador.global_position = Vector3(0.0, 0.0, -14.0)
	await _base._avancar(0.3)
	var no_ar: bool = _base._rei.global_position.y > 1.0
	_base._jogador.global_position = Vector3(0.0, 0.0, -40.0)
	await _base._avancar(1.0)
	var resultado: bool = no_ar and _base._rei.estado == "trono" and _longe_do_trono() < 0.05
	await _base._destruir()
	return resultado

func test_salto_nao_cai_em_cima_do_jogador() -> bool:
	await _base._preparar()
	_base._jogador.global_position = Vector3(0.0, 0.0, -ReiGoblin.FRENTE_DO_TRONO)
	var resultado := true
	for i in 60:
		await _base._avancar(1.0 / 60.0)
		if absf(_base._jogador.global_position.y) > 0.2:
			resultado = false
	resultado = resultado and _base._rei.global_position.distance_to(_base._jogador.global_position) > 3.0
	await _base._destruir()
	return resultado

func test_cai_para_tras() -> bool:
	await _base._preparar()
	await _base._comecar_luta()
	var rei: ReiGoblin = _base._rei
	await _base._matar()
	await _base._avancar(2.0)
	var cabeca: Vector3 = rei._pecas["cabeca"].global_position - rei.global_position
	var resultado := cabeca.y < 1.0 and cabeca.dot(rei.global_basis.z) < -0.5
	if not resultado:
		print("cabeça em ", cabeca, " frente ", rei.global_basis.z)
	await _base._destruir()
	return resultado
