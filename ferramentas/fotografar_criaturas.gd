extends SceneTree
## Uma folha por criatura no mundo de verdade, ao lado do herói e de um goblin: em cima de dia, embaixo
## de noite; parado, correndo, armando o golpe, acertando e morto.
## Uso (com APPDATA temporário): godot --path . -s ferramentas/fotografar_criaturas.gd -- <pasta> [id ...]

const POSES := [["Idle", 0.4, 0.6], ["Running_A", 0.0, 1.35], ["Block", 0.5, 0.75], ["1H_Melee_Attack_Slice_Horizontal", 0.22, 0.9], ["Death_A", 9.0, 0.7]]
const LADO := Vector2i(640, 560)
const LUGAR := Vector2(0.0, 100.0) # na estrada, sem capim na frente


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var pasta := args[0]
	var ids := args.slice(1) if args.size() > 1 else PackedStringArray(["redcap", "lobo_jovem", "packhound"])
	root.size = LADO
	var cenas: Script = load("res://mundo/grupo.gd") # por caminho: os autoloads ainda não existem quando este arquivo compila
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	root.add_child(mundo)
	await _quadros(20)
	var jogador: Node = get_first_node_in_group("jogador")
	for camada: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		camada.visible = false
	var goblin: Node = cenas.cena_de("goblin").instantiate()
	mundo.add_child(goblin)
	var camera := Camera3D.new()
	camera.fov = 36
	mundo.add_child(camera)
	jogador.global_position = _chao(-1.5, -0.2)
	await _quadros(60)
	jogador.process_mode = Node.PROCESS_MODE_DISABLED
	jogador._visual.rotation.y = PI + 0.25
	_posar(goblin, _chao(1.75, -0.3), -0.35, "Idle", 0.3)
	camera.make_current()
	for id in ids:
		var folha := Image.create(LADO.x * POSES.size(), LADO.y * 2, false, Image.FORMAT_RGBA8)
		var criatura: Node = cenas.cena_de(id).instantiate()
		mundo.add_child(criatura)
		for noite in 2:
			root.get_node("Jogo").partida.relogio.segundos = 260.0 if noite == 0 else load("res://nucleo/relogio.gd").INICIO_NOITE + 60.0
			for i in POSES.size():
				var pose: Array = POSES[i]
				if i == 1 and criatura._anim.has_animation("Planta"):
					pose = ["Planta", 0.5, 0.3] # a mantis disfarçada diz mais que a corrida
				var comprida: bool = criatura._anim.has_animation("Engolir") # a serpente só cabe na folha quase de frente
				if comprida:
					criatura._corpo.tombo = float(i == 4)
				if "_gel" in criatura:
					criatura._gel.set_shader_parameter("contorno", float(i != 4))
				_posar(criatura, _chao(0.0 if comprida else 0.15, 0.5), pose[2] * (0.5 if comprida else 1.0), pose[0], pose[1])
				if criatura._anim.has_animation("Planta"):
					criatura._acender(float(i != 1), 1.0)
				var alvo := _chao(0.1, 0.0) + Vector3.UP * 0.8
				camera.global_position = alvo + Vector3(0.3, 0.9, 5.6)
				camera.look_at(alvo)
				await _quadros(25 if i == 0 else 6)
				var foto := root.get_texture().get_image()
				foto.convert(Image.FORMAT_RGBA8)
				foto.resize(LADO.x, LADO.y)
				folha.blit_rect(foto, Rect2i(Vector2i.ZERO, LADO), Vector2i(i, noite) * LADO)
		folha.save_png(pasta.path_join(id + ".png"))
		criatura.free()
	quit()


func _chao(x: float, z: float) -> Vector3:
	var p := LUGAR + Vector2(x, z)
	return Vector3(p.x, load("res://mundo/mundo.gd").altura_em(p.x, p.y), p.y)


func _posar(monstro: Node, ponto: Vector3, giro: float, clipe: String, instante: float) -> void:
	monstro.set_physics_process(false)
	monstro.global_position = ponto
	monstro.rotation = Vector3(0.0, giro, 0.0)
	monstro.reset_physics_interpolation()
	monstro._animar(true)
	monstro._anim.play(clipe, 0.0)
	monstro._anim.seek(minf(instante, monstro._anim.current_animation_length - 0.02), true)
	monstro._anim.speed_scale = 0.0


func _quadros(n: int) -> void:
	for i in n:
		await process_frame
