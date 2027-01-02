extends RefCounted
## As malhas de rotas do lado de fora, no mundo de verdade: altura sobre o chão e monstros andando nelas.
## O tempo corre acelerado, como em test_terreno.gd.

const ACELERACAO := 8

# test_alvorada_rotas.gd reaproveita tudo que não é do rei.
var cena_da_regiao := "res://mundo/mundo.tscn"
var fundo := Mundo.PONTO_CLAREIRA
var malhas := ["res://mundo/terreno/navegacao_campos.res", "res://mundo/terreno/navegacao_floresta.res"]

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load(cena_da_regiao).instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	# Cada teste põe os próprios monstros.
	for no in mundo.get_node("Floresta").get_children():
		if no is Grupo:
			no.queue_free()
	var mapa := jogador.get_world_3d().get_navigation_map()
	for i in 300:
		await _arvore().physics_frame
		if NavigationServer3D.map_get_closest_point(mapa, fundo).distance_to(fundo) < 2.0:
			break
	Engine.time_scale = ACELERACAO
	Engine.physics_ticks_per_second = 60 * ACELERACAO
	Engine.max_physics_steps_per_frame = 8 * ACELERACAO
	return {"mundo": mundo, "jogador": jogador, "mapa": mapa}

func _no_chao(x: float, z: float) -> Vector3:
	return Vector3(x, Mundo.altura_em(x, z) + 0.05, z)

func _plano(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _destruir(no: Node) -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

## Na malha de verdade: alta demais sobre o chão, quem persegue corre parado embaixo do primeiro ponto.
func test_rei_e_reforcos_alcancam_o_jogador() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var clareira: ClareiraRei = cena["mundo"].get_node("Floresta/PontoRei/ClareiraRei")
	var ponto := clareira.global_position + Vector3(0.0, 0.05, -9.0)
	clareira._apresentado = true # sem a cena de entrada
	clareira._rei.fase = 2
	clareira._comecar()
	clareira._ao_rugir()
	var faltam: Array[Monstro] = [clareira._rei]
	faltam.append_array(clareira._reforcos)
	var ok := faltam.size() > 1
	for i in 60 * 12:
		jogador.global_position = ponto
		jogador.vida = jogador.vida_maxima
		await _arvore().physics_frame
		faltam = faltam.filter(func(monstro: Monstro) -> bool: return monstro.global_position.distance_to(ponto) > 4.0)
		if faltam.is_empty():
			break
	for monstro in faltam:
		print("  %s ficou a %.1f m do jogador" % [monstro.id, monstro.global_position.distance_to(ponto)])
		ok = false
	await _destruir(cena["mundo"])
	return ok

## Vale para toda a malha, no plano, na ladeira, na ponte e na rampa.
func test_malha_de_rotas_encosta_no_chao() -> bool:
	var cena := await _preparar_mundo()
	var espaco := (cena["jogador"] as Jogador).get_world_3d().direct_space_state
	var ok := true
	for nome: String in malhas:
		var altos := 0
		var vertices := (load(nome) as NavigationMesh).get_vertices()
		for v in vertices:
			var toque := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(v + Vector3.UP * 0.2, v + Vector3.DOWN * 3.0, 1))
			if toque and v.y - toque["position"].y > 0.15:
				altos += 1
		if altos > vertices.size() / 100:
			print("  %s: %d de %d vértices acima do chão" % [nome, altos, vertices.size()])
			ok = false
	await _destruir(cena["mundo"])
	return ok

## O motor recusa a terceira aresta que cai na mesma célula, e a rota se rompe ali.
func test_malha_de_rotas_sem_aresta_disputada() -> bool:
	var cena := await _preparar_mundo()
	var mapa: RID = cena["mapa"]
	var celula := NavigationServer3D.map_get_cell_size(mapa) * NavigationServer3D.map_get_merge_rasterizer_cell_scale(mapa)
	var ok := true
	for nome: String in malhas:
		var malha: NavigationMesh = load(nome)
		var vertices := malha.get_vertices()
		var usos := {}
		for i in malha.get_polygon_count():
			var poligono := malha.get_polygon(i)
			for j in poligono.size():
				var a := Vector3i((vertices[poligono[j]] / celula).floor())
				var b := Vector3i((vertices[poligono[(j + 1) % poligono.size()]] / celula).floor())
				var aresta := [a, b] if a < b else [b, a]
				usos[aresta] = usos.get(aresta, 0) + 1
				if usos[aresta] == 3:
					print("  %s: aresta disputada em %s" % [nome, vertices[poligono[j]]])
					ok = false
	await _destruir(cena["mundo"])
	return ok

## Entre um vértice e outro a malha se afasta do chão. Solta um monstro de cada lado dos piores trechos
## aonde se chega andando, e de trechos íngremes sorteados, e espera que cada um atravesse.
func test_monstros_atravessam_os_piores_trechos() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var espaco := (cena["jogador"] as Jogador).get_world_3d().direct_space_state
	var malha: NavigationMesh = load(malhas[-1])
	var vertices := malha.get_vertices()
	var trechos := [] # [desvio do chão, meio da aresta, inclinação]
	for i in malha.get_polygon_count():
		var poligono := malha.get_polygon(i)
		for j in poligono.size():
			var a := vertices[poligono[j]]
			var b := vertices[poligono[(j + 1) % poligono.size()]]
			var meio := (a + b) / 2.0
			var toque := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(meio + Vector3.UP, meio + Vector3.DOWN * 2.0, 1))
			if toque:
				trechos.append([absf(meio.y - toque["position"].y), meio, absf(a.y - b.y) / maxf(_plano(a).distance_to(_plano(b)), 0.5)])
	trechos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var ingremes := trechos.filter(func(t: Array) -> bool: return t[2] > 0.4)
	seed(21)
	ingremes.shuffle()
	var andando: Array[Monstro] = []
	var usados: Array[Vector3] = []
	_soltar(mundo, cena["mapa"], trechos, 15, andando, usados)
	_soltar(mundo, cena["mapa"], ingremes, 30, andando, usados)
	var ok := andando.size() == 30
	for i in 60 * 12:
		await _arvore().physics_frame
		andando = andando.filter(func(monstro: Monstro) -> bool: return monstro.estado == "voltando")
		if andando.is_empty():
			break
	for monstro in andando:
		print("  %s parou em %s, a %.1f m do destino" % [monstro.id, monstro.global_position, monstro.global_position.distance_to(monstro._origem)])
		ok = false
	await _destruir(mundo)
	return ok

## Monstros de Grupo voltando para a origem por cima de cada trecho, até haver "total" andando.
func _soltar(mundo: Node3D, mapa: RID, trechos: Array, total: int, andando: Array[Monstro], usados: Array[Vector3]) -> void:
	for trecho in trechos:
		if andando.size() == total:
			return
		var meio: Vector3 = trecho[1]
		if usados.any(func(p: Vector3) -> bool: return p.distance_to(meio) < 12.0):
			continue
		# No alto dos paredões há malha, mas ninguém chega lá.
		var chegada := NavigationServer3D.map_get_path(mapa, fundo, meio, true)
		if chegada.is_empty() or chegada[-1].distance_to(meio) > 0.5:
			continue
		for i in 8:
			var lado := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 5.0
			var de := NavigationServer3D.map_get_closest_point(mapa, _no_chao(meio.x + lado.x, meio.z + lado.z))
			var ate := NavigationServer3D.map_get_closest_point(mapa, _no_chao(meio.x - lado.x, meio.z - lado.z))
			var rota := NavigationServer3D.map_get_path(mapa, de, ate, true)
			if _plano(de).distance_to(_plano(ate)) < 9.0 or rota[-1].distance_to(ate) > 0.5 or not _passa_por(rota, meio):
				continue
			var grupo := Grupo.new()
			grupo.ids = ["bruto" if andando.size() % 2 else "goblin"]
			grupo.raio = 0.0
			grupo.position = _no_chao(de.x, de.z)
			mundo.add_child(grupo)
			var monstro := grupo.get_child(0) as Monstro
			monstro._origem = _no_chao(ate.x, ate.z)
			monstro.estado = "voltando"
			andando.append(monstro)
			usados.append(meio)
			break

func _passa_por(rota: PackedVector3Array, ponto: Vector3) -> bool:
	for i in range(1, rota.size()):
		if Geometry3D.get_closest_point_to_segment(ponto, rota[i - 1], rota[i]).distance_to(ponto) < 0.5:
			return true
	return false
