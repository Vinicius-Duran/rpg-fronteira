extends RefCounted
## Andar pela cidade: entrar nas lojas, subir escada e telhado, ir do portão à pousada. Nada aqui toca em user://espaco_*.json (ver test_mundo.gd).

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	# A malha de navegação (5 polígonos) sincroniza com o NavigationServer de forma assíncrona;
	# um único physics_frame bastava para o quadro único da arena, mas é curto demais aqui quando
	# a suíte inteira já está rodando há um tempo.
	for i in 5:
		await _arvore().physics_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	return {"mundo": mundo, "jogador": jogador}

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func _olhar(jogador: Jogador, graus: float) -> void:
	(jogador.find_child("CameraPivot", true, false) as Node3D).rotation = Vector3(0.0, deg_to_rad(graus), 0.0)

## Anda para a frente (na direção em que a câmera olha) a partir de um ponto.
func _andar(jogador: Jogador, de: Vector3, graus: float, segundos: float) -> void:
	jogador.global_position = de
	jogador.velocity = Vector3.ZERO
	_olhar(jogador, graus)
	Input.action_press("frente")
	await _avancar(segundos)
	Input.action_release("frente")

func test_predios_bloqueiam_o_heroi() -> bool:
	# Casa do Portão: fachada em x = -5,6. Carroça da floresta: ver floresta.tscn.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	await _andar(jogador, Vector3(-3.5, 0.0, 33.5), 90.0, 1.5)
	var casa_ok := jogador.global_position.x > -5.6 and jogador.global_position.x < -4.5
	await _andar(jogador, Vector3(10.0, 0.0, 232.0), 180.0, 3.0)
	var carroca_ok := jogador.global_position.z < 234.5 # centro z=235, meio-comprimento 0,9
	await _destruir(mundo)
	return casa_ok and carroca_ok

func test_entra_andando_nas_quatro_lojas_ate_o_balcao() -> bool:
	# [posto, de onde parte na rua, direção, segundos]
	var visitas := [
		["taverneira", Vector3(-8.0, 0.0, 6.0), 180.0, 4.2],
		["armeiro", Vector3(10.0, 0.0, 6.0), 180.0, 3.6],
		["alquimista", Vector3(-14.0, 0.0, 3.6), 90.0, 3.0],
		["ferreiro", Vector3(14.0, 0.0, -11.6), -90.0, 2.0],
	]
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var tudo := true
	for visita: Array in visitas:
		await _andar(jogador, visita[1], visita[2], visita[3])
		var posto: Vector3 = mundo.get_node("Firstia/Postos/" + visita[0]).global_position
		var distancia := jogador.global_position.distance_to(posto)
		if distancia > 2.4 or jogador.global_position.y > 0.2:
			print("    %s: parou em %s, a %.1f m" % [visita[0], jogador.global_position, distancia])
			tudo = false
	await _destruir(mundo)
	return tudo

func test_escada_da_pousada_leva_ao_quarto() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	await _andar(jogador, Vector3(-11.85, 0.0, 12.9), 180.0, 2.4)
	var subiu := jogador.global_position.y > 2.9 and jogador.is_on_floor()
	# Do alto da escada até a cama: um passo para dentro do quarto e depois para o lado.
	await _andar(jogador, jogador.global_position, -90.0, 0.8)
	var cama: Vector3 = cena["mundo"].get_node("Firstia/Cama").global_position
	subiu = subiu and jogador.global_position.distance_to(cama) < 1.5
	await _destruir(cena["mundo"])
	return subiu

func test_caminho_do_portao_a_pousada() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	Input.action_press("correr")
	await _andar(jogador, Vector3(0.0, 0.0, 43.0), 0.0, 6.2)
	var na_praca := jogador.global_position
	await _andar(jogador, na_praca, 90.0, 1.4)
	Input.action_release("correr")
	var pousada: Vector3 = cena["mundo"].get_node("Firstia/PontoPousada").global_position
	var distancia := jogador.global_position.distance_to(pousada)
	if distancia > 2.0:
		print("    praça %s, fim %s" % [na_praca, jogador.global_position])
	await _destruir(cena["mundo"])
	return distancia <= 2.0

func test_telhado_do_tanoeiro_alcancavel_pulando() -> bool:
	# Rua -> caixote -> telhado, com um pulo simples de cada vez.
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(-18.55, 0.0, 26.6)
	jogador.velocity = Vector3.ZERO
	_olhar(jogador, 180.0)
	Input.action_press("frente")
	jogador.pular()
	await _avancar(0.38)
	Input.action_release("frente")
	await _avancar(0.7)
	var no_caixote := jogador.global_position.y > 0.8 and jogador.is_on_floor()
	jogador.pular()
	Input.action_press("frente")
	await _avancar(0.8)
	Input.action_release("frente")
	await _avancar(0.4)
	var no_telhado := jogador.global_position.y > 2.6 and jogador.is_on_floor()
	var antes := jogador.global_position
	await _avancar(1.0)
	var parado := jogador.global_position.distance_to(antes) < 0.05
	if not (no_caixote and no_telhado and parado):
		print("    caixote %s, telhado %s, fim %s" % [no_caixote, no_telhado, jogador.global_position])
	await _destruir(cena["mundo"])
	return no_caixote and no_telhado and parado
