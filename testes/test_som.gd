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
		esperados.append_array(_som().arquivos(nome))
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
		if not efeitos.has(id) and not efeitos.has(id + "_carga"):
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
	var no_menu: Node = _som().tocar("menu_voltar")
	var ok: bool = no_mundo is AudioStreamPlayer3D and no_mundo.global_position == Vector3(3.0, 1.0, 2.0) and no_menu is AudioStreamPlayer and no_menu.bus == &"Efeitos"
	await _arvore().create_timer(1.0).timeout
	return ok and not is_instance_valid(no_mundo) and not is_instance_valid(no_menu)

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
	var pisos := [Vector3(0.0, 0.0, 30.0), Vector3(-9.0, 0.0, 15.7), Vector3(20.5, 0.0, -14.5), Vector3(-46.0, 0.0, -58.0), Vector3(0.0, 0.0, 100.0)].map(som.superficie)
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
	await _avancar(2.8) # passos em 0,62 1,29 1,95 2,62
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
