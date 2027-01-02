extends RefCounted

# Chão, jogador e a clareira, sem o resto do mundo: a luta não depende de coordenada nenhuma.
var _cena: Node3D
var _jogador: Jogador
var _clareira: ClareiraRei
var _rei: ReiGoblin

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _correr(pressa: int) -> void:
	Engine.physics_ticks_per_second = 60 * pressa
	Engine.max_physics_steps_per_frame = 8 * pressa
	Engine.time_scale = pressa

func _preparar(distancia: float) -> void:
	_correr(8) # a cada vez: o herói que sai da cena devolve o tempo ao normal
	_cena = Node3D.new()
	_arvore().root.add_child(_cena)
	var chao := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(120.0, 0.2, 120.0)
	colisao.shape = forma
	colisao.position.y = -0.1
	chao.add_child(colisao)
	_cena.add_child(chao)
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position = Vector3(0.0, 0.0, -distancia)
	_cena.add_child(_jogador)
	_clareira = load("res://mundo/clareira_rei.tscn").instantiate()
	_cena.add_child(_clareira)
	_rei = _clareira.get_node("ReiGoblin")
	await _avancar(0.1)

func _destruir() -> void:
	Engine.time_scale = 1.0
	_cena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * 60.0):
		await _arvore().physics_frame

## Segundos do jogo: a câmera lenta do aparo encolhe o passo da física.


class HudFalso extends Node3D:
	var avisos := 0
	func avisar(_titulo: String, _texto: String) -> void:
		avisos += 1


## Com o arco, de costas para a saída. `trocas` conta quantas vezes a luta começou ou acabou.
func _atirar(segundos: float, conta: Dictionary) -> void:
	var antes := _clareira.estado
	for i in ceili(segundos * 60.0):
		if i % 12 in [0, 4]:
			var clique := InputEventAction.new()
			clique.action = "leve"
			clique.pressed = i % 12 == 0
			Input.parse_input_event(clique)
			Input.flush_buffered_events()
		await _arvore().physics_frame
		conta.trocas += int(_clareira.estado != antes)
		antes = _clareira.estado
		conta.cenas = maxi(conta.cenas, int(_clareira._camera_cena != null))


func _preparar_arqueiro(distancia: float, apresentado: bool) -> HudFalso:
	Jogo.nova(0)
	Jogo.partida.personagem = {"arma": "arco"}
	await _preparar(distancia)
	_clareira._apresentado = apresentado
	var hud := HudFalso.new()
	hud.name = "HUD"
	_cena.add_child(hud)
	_jogador._pivot.rotation.y = PI
	return hud


## Flecha de longe: ou a luta começa inteira, ou o Rei nem se mexe e um aviso diz por quê.
func test_flecha_de_longe_nao_estraga_a_entrada() -> bool:
	var ok := true
	for apresentado in [false, true]:
		for distancia: float in [20.0, 27.0, 29.0, 31.0, 33.0, 36.0, 40.0, 44.0]:
			var hud := await _preparar_arqueiro(distancia, apresentado)
			var conta := {"trocas": 0, "cenas": 0}
			await _atirar(8.0, conta)
			var perto := distancia < 28.0
			var certo: bool = conta.trocas == int(perto) and conta.cenas == int(perto and not apresentado) \
				and _clareira._apresentado == (apresentado or perto) and (hud.avisos > 0) == not perto and hud.avisos < 3
			certo = certo and (_rei.estado != "trono" if perto else _rei.estado == "trono" and _rei.vida == _rei.vida_maxima and _jogador.estado != "assistindo")
			# O tiro de longe não fica guardado: a luta não começa sozinha depois.
			if not perto:
				await _avancar(2.0) # o que ainda voa
				_jogador.global_position.z = -20.0
				await _avancar(1.0)
				certo = certo and _clareira.estado == "esperando"
			if not certo:
				print("  falhou: %d m, já apresentado %s: %s, %d avisos, %s, rei %s com %d" % [distancia, apresentado, conta, hud.avisos, _clareira.estado, _rei.estado, _rei.vida])
				ok = false
			await _destruir()
	Jogo.nova(0)
	_correr(1)
	return ok


## Recuando e atirando pela borda, a luta começa uma vez e acaba uma vez.
func test_recuar_atirando_nao_oscila_na_borda() -> bool:
	await _preparar_arqueiro(24.0, true)
	var conta := {"trocas": 0, "cenas": 0}
	Input.action_press("tras")
	await _atirar(8.0, conta)
	Input.action_release("tras")
	var longe := _jogador.global_position.distance_to(_clareira.global_position)
	var ok: bool = conta.trocas == 2 and _clareira.estado == "esperando" and longe > 33.0 and _rei.vida == _rei.vida_maxima
	if not ok:
		print("  falhou: %s, %s, a %.1f m" % [conta, _clareira.estado, longe])
	await _destruir()
	Jogo.nova(0)
	_correr(1)
	return ok
