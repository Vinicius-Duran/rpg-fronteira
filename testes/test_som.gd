extends RefCounted
## Som: arquivos, volumes, música por lugar e hora, passos e portas. Nada aqui toca em user://espaco_*.json.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _som() -> Node:
	return _arvore().root.get_node("Som")

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _preparar_mundo() -> Node3D:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _avancar(0.1)
	return mundo

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

## Nomes dos efeitos começados desde a chamada, na ordem.
func _anotar() -> Array:
	var ouvidos := []
	_som().child_entered_tree.connect(func(filho: Node) -> void:
		if filho.bus == &"Efeitos":
			ouvidos.append(filho.stream.resource_path.get_file()))
	return ouvidos

func _parar_de_anotar() -> void:
	for ligacao in _som().child_entered_tree.get_connections():
		_som().child_entered_tree.disconnect(ligacao["callable"])

func test_todo_som_tem_arquivo_e_todo_arquivo_tem_som() -> bool:
	var esperados := []
	for nome: String in _som()._dados["efeitos"]:
		for arquivo: String in _som().arquivos(nome): # dois efeitos podem usar a mesma gravação
			if not esperados.has(arquivo):
				esperados.append(arquivo)
	for nome: String in _som()._dados["musicas"]:
		esperados.append("res://sons/musica/%s.ogg" % nome)
	var achados := []
	for pasta in ["efeitos", "musica"]:
		for arquivo in DirAccess.get_files_at("res://sons/" + pasta):
			if arquivo.ends_with(".ogg"):
				achados.append("res://sons/%s/%s" % [pasta, arquivo])
	esperados.sort()
	achados.sort()
	return esperados == achados and esperados.all(func(c: String) -> bool: return (load(c) as AudioStream).get_length() > 0.04)

func test_cada_habilidade_e_monstro_tem_som() -> bool:
	var efeitos: Dictionary = _som()._dados["efeitos"]
	var habilidades: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json"))
	for id: String in habilidades["comuns"].keys() + habilidades["supremas"].keys():
		if not efeitos.has(id):
			print("sem som: ", id)
			return false
	for id: String in JSON.parse_string(FileAccess.get_file_as_string("res://dados/monstros.json")):
		if not efeitos.has(id + "_ataque") or not efeitos.has(id + "_dor"):
			print("sem som: ", id)
			return false
	return true

func test_volumes_de_musica_e_efeitos_sao_separados() -> bool:
	var som := _som()
	som.definir_volume(som.MUSICA, 0.25)
	som.definir_volume(som.EFEITOS, 0.0)
	var ok: bool = is_equal_approx(som.volume(som.MUSICA), 0.25) and som.volume(som.EFEITOS) < 0.001
	som.definir_volume(som.MUSICA, 1.0)
	som.definir_volume(som.EFEITOS, 1.0)
	return ok and is_equal_approx(som.volume(som.EFEITOS), 1.0)

func test_efeito_toca_no_lugar_e_some_ao_acabar() -> bool:
	await _arvore().process_frame # no primeiro teste do arquivo a árvore ainda não começou
	var no_mundo: Node = _som().tocar("menu_voltar", Vector3(3.0, 1.0, 2.0))
	var no_menu: Node = _som().tocar("menu_abrir")
	var ok: bool = no_mundo is AudioStreamPlayer3D and no_mundo.global_position == Vector3(3.0, 1.0, 2.0) and no_menu is AudioStreamPlayer and no_menu.bus == &"Efeitos"
	await _arvore().create_timer(1.0).timeout
	return ok and not is_instance_valid(no_mundo) and not is_instance_valid(no_menu)

## A câmera fica a 4 m do herói, e a 8,8 m ou mais do lobo quando ele uiva; acima do teto de cada som, o volume dele em sons.json não vale nada.
func test_perto_da_camera_nenhum_efeito_bate_no_teto() -> bool:
	for nome: String in _som()._dados["efeitos"]:
		_som()._ultima_vez.clear()
		var som: AudioStreamPlayer3D = _som().tocar(nome, Vector3.ZERO)
		var de_perto := som.volume_db + linear_to_db(som.unit_size / (8.8 if nome == "lycaon_uivo" else 3.0))
		var teto := som.max_db
		som.free()
		if de_perto > teto:
			print("no teto: ", nome)
			return false
	return true

## O uivo avisa do perigo: a 17 m ainda chega mais alto que um golpe ao lado do herói.
func test_uivo_chega_longe() -> bool:
	_som()._ultima_vez.clear()
	var uivo: AudioStreamPlayer3D = _som().tocar("lycaon_uivo", Vector3.ZERO)
	var golpe: AudioStreamPlayer3D = _som().tocar("golpe_pesado", Vector3.ZERO)
	var ok := uivo.volume_db + linear_to_db(uivo.unit_size / 17.0) > golpe.volume_db + linear_to_db(golpe.unit_size / 4.0)
	uivo.free()
	golpe.free()
	return ok

func test_mesmo_som_nao_se_empilha() -> bool:
	_som()._ultima_vez.clear()
	var tocados := [_som().tocar("acerto", Vector3.ZERO), _som().tocar("acerto", Vector3.ONE), _som().tocar("golpe_leve", Vector3.ZERO), _som().tocar("rei_goblin_dor", Vector3.ZERO)]
	for nome: String in ["acerto", "rei_goblin_dor"]: # como se tivessem passado 0,25 s, sem depender da máquina
		_som()._ultima_vez[nome] = Time.get_ticks_msec() - 250
	tocados.append_array([_som().tocar("acerto", Vector3.ZERO), _som().tocar("rei_goblin_dor", Vector3.ZERO)])
	return tocados.map(func(som: Variant) -> bool: return som != null) == [true, false, true, true, true, false]

func test_pausa_para_o_mundo_e_nao_o_menu() -> bool:
	_som()._ultima_vez.clear()
	var do_mundo: AudioStreamPlayer3D = _som().tocar("lycaon_uivo", Vector3.ZERO)
	var do_menu: AudioStreamPlayer = _som().tocar("subir_nivel")
	await _arvore().create_timer(0.2).timeout
	_arvore().paused = true
	await _arvore().create_timer(0.2).timeout
	var antes := [do_mundo.get_playback_position(), do_menu.get_playback_position()]
	await _arvore().create_timer(0.3).timeout
	var depois := [do_mundo.get_playback_position(), do_menu.get_playback_position()]
	_arvore().paused = false
	await _arvore().create_timer(0.3).timeout
	var voltou := do_mundo.get_playback_position()
	do_mundo.free()
	return antes[0] == depois[0] and depois[1] > antes[1] and voltou > depois[0]

func test_musica_passa_suave_e_a_da_luta_vem_por_cima() -> bool:
	var som := _som()
	som.trocar_musica("cidade")
	var antiga: AudioStreamPlayer = som._tocando
	await _arvore().create_timer(3.0).timeout
	var cheia := antiga.volume_linear
	som.musica_de_luta("chefe")
	som.trocar_musica("floresta") # andar durante a luta não tira a música dela
	var nova: AudioStreamPlayer = som._tocando
	await _arvore().create_timer(1.25).timeout
	var no_meio := antiga.volume_linear > 0.0 and antiga.volume_linear < cheia and nova.volume_linear > 0.0
	var na_luta: String = som.musica_atual
	await _arvore().create_timer(2.0).timeout
	var sumiu := not is_instance_valid(antiga)
	som.musica_de_luta("")
	var depois: String = som.musica_atual
	som.trocar_musica("")
	return cheia > 0.1 and no_meio and sumiu and na_luta == "chefe" and depois == "floresta" and som.musica_atual == ""

func test_musica_por_lugar_e_hora() -> bool:
	var mundo := await _preparar_mundo()
	var relogio: Relogio = Jogo.partida.relogio
	relogio.segundos = 100.0
	await _avancar(0.1)
	var ouvidas := [_som().musica_atual]
	mundo.get_node("Jogador").global_position = Vector3(0.0, 0.0, 60.0)
	await _avancar(0.1)
	ouvidas.append(_som().musica_atual)
	relogio.segundos = Relogio.INICIO_NOITE + 1.0
	await _avancar(0.1)
	ouvidas.append(_som().musica_atual)
	await _destruir(mundo)
	ouvidas.append(_som().musica_atual)
	return ouvidas == ["cidade", "floresta", "noite", ""]

func test_chao_da_cidade_diz_o_que_se_pisa() -> bool:
	var mundo := await _preparar_mundo()
	var som: SomDoMundo = mundo.get_node("SomDoMundo")
	var pisos := [Vector3(0.0, 0.0, 30.0), Vector3(-9.0, 0.0, 15.7), Vector3(20.5, 0.0, -14.5), Vector3(-46.0, 0.0, -58.0), Vector3(0.0, 0.0, 100.0)].map(som._mundo.superficie)
	await _destruir(mundo)
	return pisos == ["pedra", "madeira", "pedra", "terra", "terra"]

func test_passos_acompanham_o_andar() -> bool:
	var mundo := await _preparar_mundo()
	var jogador: Jogador = mundo.get_node("Jogador")
	jogador.global_position = Vector3(0.0, 0.0, 30.0)
	await _avancar(0.3)
	var ouvidos := _anotar()
	await _avancar(1.0)
	var parado := ouvidos.size()
	Input.action_press("frente")
	await _avancar(2.1) # a 3,5 m/s, um passo a cada 0,48 s, o primeiro em 0,42
	Input.action_release("frente")
	_parar_de_anotar()
	await _destruir(mundo)
	var ok: bool = parado == 0 and ouvidos.size() == 4 and ouvidos.all(func(n: String) -> bool: return n.begins_with("passo_pedra"))
	if not ok:
		print("parado ", parado, " andando ", ouvidos)
	return ok

func test_passo_conta_a_volta_da_animacao() -> bool:
	return SomDoMundo.cruzou(0.6, 0.63, 0.62) and not SomDoMundo.cruzou(0.63, 0.65, 0.62) and SomDoMundo.cruzou(0.9, 0.03, 0.02) and SomDoMundo.cruzou(1.2, 0.01, 1.29) and not SomDoMundo.cruzou(0.9, 0.01, 0.48)

func test_porta_faz_som_ao_abrir_e_ao_fechar() -> bool:
	var porta := Porta.new()
	_arvore().root.add_child(porta)
	var heroi := Node3D.new()
	heroi.add_to_group("jogador")
	var ouvidos := _anotar()
	var morador := Node3D.new()
	porta._ao_mudar(morador, true) # só o herói abre
	porta._ao_mudar(heroi, true)
	porta._ao_mudar(heroi, false)
	_parar_de_anotar()
	heroi.free()
	morador.free()
	await _destruir(porta)
	return ouvidos.size() == 2 and ouvidos[0].begins_with("porta_abrir") and ouvidos[1].begins_with("porta_fechar")

func test_golpe_acerto_e_habilidade_fazem_som() -> bool:
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	await _avancar(0.3)
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	var goblin := _arvore().get_first_node_in_group("monstros") as Monstro
	goblin.global_position = jogador.global_position - jogador._visual.basis.z * 1.5
	var ouvidos := _anotar()
	jogador.atacar("leve")
	await _avancar(0.6)
	jogador.atacar("pesado")
	await _avancar(0.9)
	jogador.pular()
	await _avancar(1.5)
	jogador.esquivar(Vector3.BACK)
	await _avancar(1.0)
	jogador.energia.repor(1000.0)
	jogador._criar_habilidade("respiracao_agua").usar(jogador)
	_parar_de_anotar()
	await _destruir(arena)
	var tem := func(nome: String) -> int: return ouvidos.filter(func(n: String) -> bool: return n.begins_with(nome)).size()
	var ok: bool = tem.call("golpe_leve") == 1 and tem.call("golpe_pesado") == 1 and tem.call("acerto") >= 1 and tem.call("pulo") == 1 and tem.call("esquiva") == 1 and tem.call("respiracao_agua") == 1
	if not ok:
		print(ouvidos)
	return ok

func test_luta_com_o_rei_tem_musica_e_voz() -> bool:
	var cena := Node3D.new()
	_arvore().root.add_child(cena)
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	jogador.position = Vector3(0.0, 0.0, -60.0)
	cena.add_child(jogador)
	var clareira: ClareiraRei = load("res://mundo/clareira_rei.tscn").instantiate()
	cena.add_child(clareira)
	clareira._apresentado = true
	await _avancar(0.1)
	var rei: ReiGoblin = clareira.get_node("ReiGoblin")
	var ouvidos := _anotar()
	var musicas := []
	clareira._comecar()
	musicas.append(_som().musica_atual)
	clareira._abandonar()
	musicas.append(_som().musica_atual)
	clareira._comecar()
	rei.lutar()
	rei.receber_golpe(1, jogador, false)
	rei.golpeou.emit("corte")
	rei.rugiu.emit()
	rei.receber_golpe(99999, jogador, false)
	musicas.append(_som().musica_atual)
	_parar_de_anotar()
	Engine.time_scale = 1.0
	await _destruir(cena)
	var vozes := ouvidos.map(func(n: String) -> String: return n.get_basename().rstrip("_0123456789"))
	return musicas == ["chefe", "", ""] and vozes == ["rei_goblin_dor", "rei_goblin_ataque", "rei_goblin_rugido", "rei_goblin_morte"]

func test_cacada_do_lycaon_tem_musica_e_voz() -> bool:
	var cena := Node3D.new()
	_arvore().root.add_child(cena)
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	jogador.position = Vector3(0.0, 0.0, -60.0)
	cena.add_child(jogador)
	var nevoa: NevoaLycaon = load("res://mundo/nevoa.tscn").instantiate()
	cena.add_child(nevoa)
	nevoa._apresentado = true
	await _avancar(0.1)
	var ouvidos := _anotar()
	var musicas := []
	_som()._ultima_vez.clear()
	nevoa._comecar()
	musicas.append(_som().musica_atual)
	nevoa.lycaon.receber_golpe(1, jogador, false)
	nevoa.lycaon.golpeou.emit("mordida")
	nevoa._encerrar()
	musicas.append(_som().musica_atual)
	_som()._ultima_vez.clear()
	nevoa._comecar()
	Engine.time_scale = 4.0
	nevoa._reconhecer()
	musicas.append(_som().musica_atual)
	await _avancar(3.0) # 12 s da cena: o uivo vem aos 6
	_parar_de_anotar()
	Engine.time_scale = 1.0
	await _destruir(cena)
	var vozes := ouvidos.map(func(n: String) -> String: return n.get_basename().rstrip("_0123456789")).filter(func(n: String) -> bool: return n.begins_with("lycaon"))
	if musicas != ["chefe", "", ""] or vozes != ["lycaon_uivo", "lycaon_dor", "lycaon_ataque", "lycaon_uivo", "lycaon_uivo"]:
		print(musicas, ouvidos)
		return false
	return true

## Sair pelo menu troca de cena: o mundo sai da árvore no meio da caçada, às vezes no meio da apresentação.
func test_sair_no_meio_da_cacada_tira_a_musica_de_chefe() -> bool:
	var ouvidas := []
	for apresentado: bool in [false, true]:
		var mundo := await _preparar_mundo()
		Jogo.partida.relogio.segundos = Relogio.INICIO_NOITE + 10.0
		var nevoa := mundo.find_children("*", "NevoaLycaon", true, false)[0] as NevoaLycaon
		nevoa._apresentado = apresentado
		mundo.get_node("Jogador").global_position = nevoa.global_position + Vector3(0.0, 0.0, -10.0)
		await _avancar(0.3)
		ouvidas.append(_som().musica_atual)
		await _destruir(mundo)
		ouvidas.append(_som().musica_atual)
		await _avancar(0.5)
		Jogo.partida.relogio.segundos = 100.0
		mundo = await _preparar_mundo()
		ouvidas.append(_som().musica_atual)
		await _destruir(mundo)
	if ouvidas != ["chefe", "", "cidade", "chefe", "", "cidade"]:
		print(ouvidas)
		return false
	return true

func test_monstros_comuns_tem_voz() -> bool:
	for cena_de: Array in [["goblin", "monstro"], ["bruto", "bruto"], ["coelho", "coelho"]]:
		var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
		_arvore().root.add_child(arena)
		await _avancar(0.1)
		for outro in _arvore().get_nodes_in_group("monstros"):
			outro.free()
		var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
		jogador.invulneravel = true
		var monstro: Monstro = load("res://atores/%s.tscn" % cena_de[1]).instantiate()
		monstro.position = jogador.global_position + Vector3(0.0, 0.0, 1.5)
		arena.add_child(monstro)
		_som()._ultima_vez.clear()
		var ouvidos := _anotar()
		for i in 600:
			await _arvore().physics_frame
			if not ouvidos.is_empty():
				break
		monstro.receber_golpe(1, jogador, false)
		monstro.receber_golpe(99999, jogador, false)
		_parar_de_anotar()
		await _destruir(arena)
		var vozes := ouvidos.map(func(n: String) -> String: return n.get_basename().rstrip("_0123456789"))
		if vozes != [cena_de[0] + "_ataque", cena_de[0] + "_dor", cena_de[0] + "_morte"]:
			print(cena_de[0], vozes)
			return false
	return true
