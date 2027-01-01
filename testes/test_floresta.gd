extends RefCounted
## O mundo fora da muralha. Nada aqui toca em user://espaco_*.json (ver test_mundo.gd).

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	# A malha de navegação sincroniza com o NavigationServer em outra linha de execução.
	var mapa := jogador.get_world_3d().get_navigation_map()
	for i in 300:
		await _arvore().physics_frame
		if NavigationServer3D.map_get_closest_point(mapa, Mundo.PONTO_CLAREIRA).distance_to(Mundo.PONTO_CLAREIRA) < 2.0:
			break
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

func test_goblins_longe_do_portao() -> bool:
	# Pedido do autor: uma vila de verdade teria guarda. Goblin e bruto a 160 m ou mais do portão;
	# nos campos, só coelho, e a partir de z 100.
	var cena := await _preparar_mundo()
	var mundo: Mundo = cena["mundo"]
	var ok := true
	var quantos := 0
	for monstro: Monstro in _arvore().get_nodes_in_group("monstros"):
		if not mundo.is_ancestor_of(monstro):
			continue
		quantos += 1
		var z := monstro.global_position.z
		if monstro is Coelho:
			ok = ok and z >= 100.0 and mundo.local_de(monstro.global_position) == "campos"
		else:
			ok = ok and monstro.global_position.distance_to(Mundo.PONTO_PORTAO) >= 160.0 and z >= 200.0
	await _destruir(mundo)
	return ok and quantos > 25

func test_monstro_nao_passa_do_posto_da_guarda() -> bool:
	# Atraído até a barricada (a perseguição é religada a cada quadro, como se nunca desistisse), o
	# goblin não desce aos campos: a navegação dele acaba em z 160.
	var cena := await _preparar_mundo()
	var mundo: Mundo = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var goblin := _primeiro_monstro(mundo.get_node("Floresta/GrupoTrilha"))
	jogador.set_physics_process(false)
	jogador.global_position = _no_chao(1.0, 140.0)
	goblin.global_position = _no_chao(-4.0, 178.0)
	goblin._origem = goblin.global_position
	var andou := false
	var passou := false
	for i in 60 * 9:
		if goblin.estado != "morto":
			goblin.estado = "perseguindo"
		await _arvore().physics_frame
		andou = andou or goblin.global_position.z < 168.0
		passou = passou or goblin.global_position.z < 158.0
	await _destruir(mundo)
	return andou and not passou

func _primeiro_monstro(grupo: Node) -> Monstro:
	for filho in grupo.get_children():
		if filho is Monstro:
			return filho
	return null

func _no_chao(x: float, z: float) -> Vector3:
	return Vector3(x, Mundo.altura_em(x, z) + 0.05, z)

func test_monstro_da_trilha_percebe_jogador_sozinho() -> bool:
	# Grupo._ready() guarda _jogador uma vez só (get_first_node_in_group); com Firstia/Floresta
	# antes de Jogador na árvore de mundo.tscn, isso rodava antes do jogador existir, e todo monstro
	# nascia com _jogador nulo — perseguia sozinho só se alguém chamasse perseguir() na mão (como
	# este teste fazia antes). Aqui ninguém toca em "estado": o goblin precisa perceber e perseguir
	# por conta própria, e causar dano de verdade.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var grupo := mundo.get_node("Floresta/GrupoTrilha")
	var goblin: Monstro = null
	for filho in grupo.get_children():
		if filho is Monstro:
			goblin = filho
			break
	jogador.global_position = goblin.global_position + Vector3(5.0, 0.0, 0.0) # dentro de PERCEPCAO (12 m)
	var vida_antes := jogador.vida
	await _avancar(6.0)
	var perseguiu := goblin.estado in ["perseguindo", "preparando", "atacando"]
	var causou_dano := jogador.vida < vida_antes
	await _destruir(mundo)
	return perseguiu and causou_dano

func test_grupos_da_floresta_tem_jogador_valido() -> bool:
	# Mesma causa do teste acima: confirma que _jogador aponta pro jogador de verdade (não nulo,
	# não outra instância) em todo grupo que nasce dentro de Floresta, não só na trilha.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var ok := true
	for caminho in ["Floresta/GrupoCoelhos", "Floresta/GrupoGoblinsFundo", "Floresta/GrupoBrutosFundo"]:
		var grupo := mundo.get_node(caminho)
		var achou_algum := false
		for filho in grupo.get_children():
			if filho is Monstro:
				achou_algum = true
				if filho._jogador != jogador:
					ok = false
		if not achou_algum:
			ok = false
	await _destruir(mundo)
	return ok

func test_bau_abre_uma_vez() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var bau: Bau = mundo.get_node("Floresta/BauTrilha")
	var ouro_antes: int = Jogo.partida.inventario.ouro
	bau.abrir()
	var abriu_e_pagou := bau.aberto and Jogo.partida.inventario.ouro == ouro_antes + bau.ouro
	bau.abrir() # segunda vez na mesma sessão: não paga de novo
	var nao_pagou_de_novo := Jogo.partida.inventario.ouro == ouro_antes + bau.ouro
	# Salva e recarrega (sem tocar em espaco_*.json real — ver Partida.exportar/importar) e
	# confirma que um baú novo com o mesmo id nasce aberto e não paga de novo.
	var dados := Jogo.partida.exportar()
	var partida2 := Partida.new(
		JSON.parse_string(FileAccess.get_file_as_string(Jogo.CAMINHO_HABILIDADES)),
		JSON.parse_string(FileAccess.get_file_as_string(Jogo.CAMINHO_MISSOES))
	)
	partida2.importar(dados)
	Jogo.partida = partida2
	var ouro_apos_carregar: int = Jogo.partida.inventario.ouro
	var bau2: Bau = load("res://mundo/bau.tscn").instantiate()
	bau2.id = "trilha"
	mundo.add_child(bau2)
	await _arvore().process_frame
	var nasceu_aberto := bau2.aberto
	bau2.abrir()
	var nao_pagou_apos_carregar := Jogo.partida.inventario.ouro == ouro_apos_carregar
	await _destruir(mundo)
	return abriu_e_pagou and nao_pagou_de_novo and nasceu_aberto and nao_pagou_apos_carregar

func _evento_interagir() -> InputEventAction:
	var evento := InputEventAction.new()
	evento.action = "interagir"
	evento.pressed = true
	return evento

func test_bau_marca_interagir_como_tratado() -> bool:
	# Sem set_input_as_handled, o "E" de interagir podia vazar pra outros nós depois de abrir o baú.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var bau: Bau = mundo.get_node("Floresta/BauTrilha")
	bau._dentro = true
	bau._unhandled_input(_evento_interagir())
	var tratado := bau.get_viewport().is_input_handled()
	var abriu := bau.aberto
	await _destruir(mundo)
	return abriu and tratado

func test_abrir_bau_salva_a_partida() -> bool:
	# Troca o script do autoload por um que só conta as chamadas: nenhum espaço de save é tocado.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var original: Script = Jogo.get_script()
	var partida := Jogo.partida
	var espiao := GDScript.new()
	espiao.source_code = "extends \"res://jogo/jogo.gd\"\nvar vezes := 0\nfunc salvar() -> bool:\n\tvezes += 1\n\treturn true\n"
	espiao.reload()
	Jogo.set_script(espiao)
	Jogo.partida = partida
	(mundo.get_node("Floresta/BauTrilha") as Bau).abrir()
	var vezes: int = Jogo.get("vezes")
	Jogo.set_script(original)
	Jogo.partida = partida
	await _destruir(mundo)
	return vezes == 1

## Os testes dos chefes instanciam as cenas sozinhos: só este percebe se um deles sumir do mundo.
func test_chefes_estao_no_mundo_com_os_pes_no_chao() -> bool:
	var floresta: Node = load("res://mundo/floresta.tscn").instantiate()
	var ok := true
	for caso in [["PontoRei/ClareiraRei", "res://mundo/clareira_rei.tscn", 14.0], ["PontoLycaon/Nevoa", "res://mundo/nevoa.tscn", 28.0]]:
		var chefe := floresta.get_node_or_null(caso[0]) as Node3D
		if chefe == null or chefe.scene_file_path != caso[1]:
			print("  falta ", caso[0])
			ok = false
			continue
		var centro: Vector3 = (chefe.get_parent() as Node3D).position + chefe.position
		for i in 60: # onde o chefe luta é plano, na altura dele; a beira da névoa de Lycaon ondula um pouco
			var p := Vector2(centro.x, centro.z) + Vector2.from_angle(i * 2.4) * float(caso[2]) * sqrt(i / 60.0)
			if absf(Mundo.altura_em(p.x, p.y) - centro.y) > 0.05:
				print("  chão desnivelado em ", caso[0], ": ", p)
				ok = false
				break
	floresta.free()
	return ok

func test_sombra_das_arvores_usa_malha_leve() -> bool:
	# A sombra redesenha cada árvore em cada faixa do mapa: com a malha inteira, era o maior peso da placa.
	var cena := await _preparar_mundo()
	var triangulos := func(malha: Mesh) -> int: # 0 se alguma superfície ficou vazia
		var total := 0
		for i in malha.get_surface_count():
			var da_superficie: int = malha.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
			if da_superficie == 0:
				return 0
			total += da_superficie
		return total
	var ok := true
	var arvores := {}
	for lote: MultiMeshInstance3D in cena["mundo"].find_child("Vegetacao", true, false).get_children():
		var especie: String = lote.get_meta("especie")
		ok = ok and lote.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not Floresta._ficha(especie)["sombra"]:
			continue
		var sombra := lote.get_child(0) as MultiMeshInstance3D
		ok = ok and sombra.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
			and sombra.multimesh.instance_count == lote.multimesh.instance_count \
			and sombra.transform == Transform3D.IDENTITY \
			and not lote.multimesh.buffer.is_empty() and sombra.multimesh.buffer == lote.multimesh.buffer
		if not arvores.has(especie):
			arvores[especie] = [triangulos.call(lote.multimesh.mesh), triangulos.call(sombra.multimesh.mesh)]
			ok = ok and arvores[especie][1] > 0 and arvores[especie][1] <= arvores[especie][0] \
				and sombra.multimesh.mesh.get_surface_count() == lote.multimesh.mesh.get_surface_count()
	var inteiras := 0
	var leves := 0
	for par: Array in arvores.values():
		inteiras += par[0]
		leves += par[1]
	await _destruir(cena["mundo"])
	return ok and leves > 0 and leves < inteiras * 0.9
