extends RefCounted

# F4 no meio da luta contra o Rei, com a troca de cena de verdade.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _f4() -> void:
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_F4
	tecla.pressed = true
	_arvore().current_scene._unhandled_input(tecla)
	await _avancar(0.3)

func _abrir_mundo() -> void:
	Jogo.nova(0) # espaço 0: nada é gravado
	var mundo: Node = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	_arvore().current_scene = mundo
	await _avancar(0.3)

func _fechar() -> void:
	Engine.time_scale = 1.0
	_arvore().unload_current_scene()
	await _avancar(0.1)
	Mundo._partida_guardada = null
	Mundo._espaco_guardado = -1

func _clareira() -> ClareiraRei:
	return _arvore().current_scene.find_children("*", "ClareiraRei", true, false)[0]

func test_f4_recusado_na_cena_e_caido() -> bool:
	await _abrir_mundo()
	var mundo := _arvore().current_scene
	var jogador: Jogador = mundo.get_node("Jogador")
	var resultado := true
	for estado in ["assistindo", "caido"]:
		jogador.estado = estado
		await _f4()
		if _arvore().current_scene != mundo or Jogo.partida == null:
			print("F4 aceito em ", estado)
			resultado = false
			break
	await _fechar()
	return resultado

func test_ir_a_arena_no_meio_da_luta_e_voltar() -> bool:
	await _abrir_mundo()
	var partida := Jogo.partida
	var clareira := _clareira()
	var jogador: Jogador = _arvore().current_scene.get_node("Jogador")
	clareira._apresentado = true
	jogador.invulneravel = true
	jogador.global_position = clareira.global_position + Vector3(0.0, 0.3, -12.0)
	await _avancar(3.0)
	clareira._rei.receber_golpe(clareira._rei.vida_maxima / 2, jogador, false)
	await _avancar(1.0)
	var lutava: bool = clareira.estado == "lutando" and clareira._rei.fase == 2 and clareira._reforcos.size() == 2 and Som._da_luta == "chefe"
	Engine.time_scale = 0.25 # câmera lenta em curso
	await _f4()
	var na_arena: bool = _arvore().current_scene.name == "Arena" and Som._da_luta == "" and Engine.time_scale == 1.0
	await _f4()
	clareira = _clareira()
	var rei := clareira._rei
	var limpo: bool = clareira.estado == "esperando" and clareira._reforcos.is_empty() and rei.estado == "trono" and rei.fase == 1 \
		and rei.vida == rei.vida_maxima and Som._da_luta == "" and Jogo.partida == partida \
		and _arvore().current_scene.get_node("Jogador").estado == "livre"
	if not (lutava and na_arena and limpo):
		print("lutava ", lutava, " arena ", na_arena, " limpo ", limpo, " fase ", rei.fase, " estado ", clareira.estado, " cena ", _arvore().current_scene.name)
	await _fechar()
	return lutava and na_arena and limpo
