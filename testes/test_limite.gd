extends RefCounted
## Tenta sair do mapa em volta dele todo, com o herói de nível máximo: correndo com pulo duplo, planando
## e com Shunpo no chão e no alto do pulo. O tempo corre acelerado (ver test_terreno.gd).

const ACELERACAO := 16
const Relevo := preload("res://ferramentas/mundo/relevo.gd")
const FOLGA_PAREDAO := 5.0 # o paredão sobe em 9 m; escorregando no pé dele o herói chega a 4,2

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	# Aqui só interessa o terreno: sem monstro para matar o herói no caminho, nem passagem que o leve embora.
	for no in mundo.get_node("Floresta").get_children():
		if no is Grupo or no is Passagem:
			no.queue_free()
	var mapa := jogador.get_world_3d().get_navigation_map()
	for i in 300:
		await _arvore().physics_frame
		if NavigationServer3D.map_get_closest_point(mapa, Mundo.PONTO_CLAREIRA).distance_to(Mundo.PONTO_CLAREIRA) < 2.0:
			break
	Engine.time_scale = ACELERACAO
	Engine.physics_ticks_per_second = 60 * ACELERACAO
	Engine.max_physics_steps_per_frame = 8 * ACELERACAO
	return {"mundo": mundo, "jogador": jogador, "mapa": mapa}

func _destruir(no: Node) -> void:
	for acao in ["frente", "correr"]:
		Input.action_release(acao)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _no_chao(x: float, z: float) -> Vector3:
	return Vector3(x, Mundo.altura_em(x, z) + 0.05, z)

## Vazio se o ponto está dentro do mapa: na cidade ou onde o desenho do terreno deixa andar, com chão.
func _fora(relevo: Relevo, p: Vector3) -> String:
	var plano := Vector2(p.x, p.z)
	if p.y < Mundo.altura_em(p.x, p.z) - 1.0:
		return "abaixo do chão"
	if Relevo.CIDADE.grow(0.6).has_point(plano):
		return ""
	if p.z < Mundo.Z_PORTAO - 2.5: # a rocha que encosta na muralha tem 2 m de rampa
		return "atrás da muralha"
	# Na área de Lycaon o pé do paredão recua até 38 m do centro.
	var alem := minf(relevo.limite(plano), plano.distance_to(Relevo.LYCAON) - 38.0)
	# O desfiladeiro da saída é chão de andar até o breu do túnel.
	if plano.x < Relevo.BOCA.x + 8.0:
		alem = minf(alem, relevo.desfiladeiro(plano) - 3.6)
	return "no paredão" if alem > FOLGA_PAREDAO else ""

## Quatro segundos empurrando para `graus` (0 = norte, 90 = leste); devolve o motivo de ter saído.
func _forcar_saida(jogador: Jogador, relevo: Relevo, inicio: Vector3, graus: float, com_shunpo: bool) -> String:
	jogador.global_position = inicio
	jogador.velocity = Vector3.ZERO
	jogador._pivot.rotation.y = -deg_to_rad(graus)
	for acao in ["frente", "correr"]:
		Input.action_press(acao)
	var motivo := ""
	for i in 60 * 4:
		jogador.folego.atual = jogador.folego.maximo
		jogador.energia.atual = jogador.energia.maximo
		if com_shunpo and i % 40 == 25:
			jogador.habilidades[0].restante = 0.0
			jogador.usar_habilidade(0)
		elif jogador.is_on_floor() or jogador.velocity.y < 1.0:
			jogador.pular()
		await _arvore().physics_frame
		motivo = _fora(relevo, jogador.global_position)
		if motivo != "":
			motivo += " em %s, saindo de %s para %d graus%s" % [jogador.global_position, inicio, graus, " com Shunpo" if com_shunpo else ""]
			print("  ", motivo)
			break
	for acao in ["frente", "correr"]:
		Input.action_release(acao)
	return motivo

## Metade dos casos pulando, metade misturando Shunpo; `os_dois` repete cada caso dos dois jeitos.
func _tentar(casos: Array, os_dois: bool = false) -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.nivel = 10
	Jogo.partida.equipadas[0] = "shunpo"
	jogador.reequipar()
	var relevo := Relevo.new()
	var ok := jogador.habilidades[0] != null
	for i in casos.size():
		var caso: Array = casos[i]
		var inicio := NavigationServer3D.map_get_closest_point(cena["mapa"], _no_chao(caso[0], caso[1])) + Vector3.UP * 0.2
		if absf(caso[0]) < 57.0 and caso[1] == 42.0: # rente à muralha, onde a navegação não chega
			inicio = _no_chao(caso[0], caso[1])
		for com_shunpo in ([false, true] if os_dois else [i % 4 in [1, 2]]):
			if await _forcar_saida(jogador, relevo, inicio, caso[2], com_shunpo) != "":
				ok = false
	await _destruir(cena["mundo"])
	return ok

## Pontos a 2 m do paredão, dos dois lados, empurrando para fora.
func _beirada(de: float, ate: float, passo: float) -> Array:
	var relevo := Relevo.new()
	var casos := []
	var z := de
	while z <= ate:
		for lado: float in [-1.0, 1.0]:
			var x := 0.0
			while relevo.limite(Vector2(x, z)) < -2.0:
				x += lado * 0.5
			casos.append([x, z, 90.0 * lado])
		z += passo
	return casos

func test_cantos_da_muralha_fechados() -> bool:
	var casos := []
	for lado: float in [-1.0, 1.0]:
		for x: float in [48.6, 49.0, 49.6, 50.5, 52.0, 56.0]:
			casos.append([x * lado, 42.0, 0.0])
		casos.append([49.0 * lado, 42.0, 20.0 * lado])
	return await _tentar(casos, true)

func test_beirada_dos_campos_segura() -> bool:
	return await _tentar(_beirada(46.0, 158.0, 14.0))

func test_beirada_da_floresta_segura() -> bool:
	return await _tentar(_beirada(170.0, 390.0, 20.0))

func test_beirada_da_clareira_segura() -> bool:
	var casos := [[5, 398, 90], [-5, 398, -90]]
	for i in 12:
		var d := Vector2.from_angle(TAU * (i + 0.5) / 12.0)
		if d.y > -0.9: # a entrada fica ao norte
			casos.append([d.x * 31.0, 437.0 + d.y * 31.0, rad_to_deg(atan2(d.x, -d.y))])
	return await _tentar(casos)

func test_desfiladeiro_seguro() -> bool:
	var casos := []
	for x: float in [62.0, 68.0, 74.0, 80.0, 86.0]:
		for graus: float in [0.0, 60.0, 90.0, 120.0, 180.0]:
			casos.append([x, 352.0 if x < 66.0 else 355.0, graus])
	return await _tentar(casos, true)
