extends RefCounted

# Chão, jogador e a névoa, sem o resto do mundo. O tempo corre 8 vezes mais rápido com o mesmo passo
# de física (1/60 s): a caçada é longa, e esperar por ela em tempo real não prova nada a mais.
const PRESSA := 8

var _cena: Node3D
var _jogador: Jogador
var _nevoa: NevoaLycaon
var _lycaon: Lycaon

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar(noite: bool = true) -> void:
	await _arvore().process_frame # no primeiro teste a árvore ainda não começou
	Engine.physics_ticks_per_second = 60 * PRESSA
	Engine.max_physics_steps_per_frame = 8 * PRESSA
	Engine.time_scale = PRESSA
	_cena = Node3D.new()
	_arvore().root.add_child(_cena)
	var chao := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(160.0, 0.2, 160.0)
	colisao.shape = forma
	colisao.position.y = -0.1
	chao.add_child(colisao)
	_cena.add_child(chao)
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position = Vector3(0.0, 0.0, -40.0)
	_cena.add_child(_jogador)
	Jogo.partida.relogio.segundos = Relogio.INICIO_NOITE + 10.0 if noite else 100.0
	Jogo.partida.encerrados = {} # a caçada vencida no teste anterior não conta aqui
	_nevoa = load("res://mundo/nevoa.tscn").instantiate()
	_cena.add_child(_nevoa)
	_nevoa._apresentado = true
	_lycaon = _nevoa.lycaon
	await _avancar(0.1)

func _destruir() -> void:
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	_cena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

## Segundos do jogo.
func _avancar(segundos: float) -> void:
	for i in ceili(segundos * 60.0):
		await _arvore().physics_frame

func _entrar(ponto: Vector3 = Vector3(0.0, 0.0, -10.0)) -> void:
	_jogador.global_position = ponto
	await _avancar(0.1)

func test_so_aparece_a_noite() -> bool:
	await _preparar(false)
	await _entrar()
	var de_dia := _nevoa.estado == "esperando" and not _lycaon.visible and not _lycaon.is_in_group("monstros") and _nevoa._forca == 0.0
	Jogo.partida.relogio.dormir_ate("noite")
	await _avancar(0.5)
	var de_noite := _nevoa.estado == "cacando" and _lycaon.visible and _lycaon.is_in_group("monstros") and _nevoa._forca > 0.0
	await _destruir()
	return de_dia and de_noite

func test_pausa_nao_conta_tempo() -> bool:
	await _preparar()
	await _entrar()
	await _avancar(1.0)
	var antes := _nevoa.encontro.tempo
	_arvore().paused = true
	await _avancar(3.0)
	var pausado := _nevoa.encontro.tempo
	_arvore().paused = false
	await _avancar(1.0)
	var resultado := antes > 0.5 and pausado == antes and _nevoa.encontro.tempo > antes + 0.5
	await _destruir()
	return resultado

func test_sobreviver_registra_e_libera() -> bool:
	await _preparar()
	await _entrar()
	_jogador.invulneravel = true
	_nevoa.encontro.tempo = EncontroLycaon.DURACAO - 2.0
	_nevoa.dividido = true # a divisão, aos 60 s, já teria passado
	await _avancar(1.0)
	var partida := Jogo.partida
	var antes_da_hora := partida.feitos.contar("sobreviveu", "lycaon") == 0
	await _avancar(1.5)
	var registrou := partida.feitos.contar("sobreviveu", "lycaon") == 1 and partida.suprema == "vazio_ilimitado" and _jogador.suprema_equipada is VazioIlimitado
	var assistindo := _jogador.estado == "assistindo"
	await _avancar(14.0)
	var foi_embora := _nevoa.estado == "encerrado" and _lycaon.estado == "ausente" and _jogador.estado == "livre" and not _jogador.invulneravel
	# Na mesma noite não volta; na seguinte, sim.
	await _entrar(Vector3(0.0, 0.0, -40.0))
	await _entrar()
	var noite_livre := _nevoa.estado == "esperando"
	partida.relogio.dormir_ate("noite")
	await _avancar(0.2)
	var resultado := antes_da_hora and registrou and assistindo and foi_embora and noite_livre and _nevoa.estado == "cacando"
	await _destruir()
	return resultado

func test_nao_morre() -> bool:
	await _preparar()
	await _entrar()
	_lycaon.receber_golpe(10000, _jogador, true)
	_lycaon.atordoar(2.0)
	var recuou := _lycaon.estado == "recuando"
	await _avancar(1.0)
	var resultado := recuou and _lycaon.vida > 0 and _lycaon.visible and _lycaon.estado not in ["morto", "ausente", "recuando", "atordoado"]
	await _destruir()
	return resultado

func test_alcanca_parado_em_qualquer_ponto() -> bool:
	await _preparar()
	var resultado := true
	for i in 8:
		var angulo := TAU * i / 8.0
		await _entrar(Vector3(0.0, 0.0, -40.0))
		_jogador.curar_completamente()
		var vida := _jogador.vida
		await _entrar(Vector3(sin(angulo), 0.0, cos(angulo)) * (NevoaLycaon.RAIO - 1.0 if i % 2 == 0 else 12.0))
		var levou := 0.0
		while _jogador.vida == vida and levou < 10.0:
			await _avancar(0.1)
			levou += 0.1
		if _jogador.vida == vida:
			print("não alcançou o ponto ", i)
			resultado = false
	await _destruir()
	return resultado

## Em cima de uma pedra alta, onde andando ele não chega.
func test_alcanca_no_alto() -> bool:
	await _preparar()
	var pedra := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = Vector3(5.0, 3.0, 5.0)
	pedra.add_child(colisao)
	pedra.position = Vector3(8.0, 1.5, 0.0)
	_cena.add_child(pedra)
	var vida := _jogador.vida
	await _entrar(Vector3(8.0, 3.05, 0.0))
	await _avancar(10.0)
	var resultado := _jogador.vida < vida
	await _destruir()
	return resultado

func test_amanhecer_nao_interrompe() -> bool:
	await _preparar()
	await _entrar()
	_jogador.invulneravel = true
	Jogo.partida.relogio.segundos = Relogio.DURACAO_DIA - 0.5
	Jogo.partida.relogio.avancar(1.0)
	await _avancar(2.0)
	var resultado := not Jogo.partida.relogio.eh_noite() and _nevoa.estado == "cacando" and _nevoa.encontro.tempo > 1.5 and _nevoa._forca > 0.5
	await _destruir()
	return resultado

func test_sair_da_nevoa_encerra() -> bool:
	await _preparar()
	await _entrar()
	await _avancar(1.0)
	await _entrar(Vector3(0.0, 0.0, -NevoaLycaon.RAIO - 1.0))
	await _avancar(1.0)
	var saiu := _nevoa.encontro == null and _lycaon.estado == "ausente" and Jogo.partida.feitos.contar("sobreviveu", "lycaon") == 0
	# Voltar começa outra caçada, do zero.
	await _entrar()
	var recomecou := _nevoa.estado == "cacando" and _nevoa.encontro.tempo < 0.5
	_jogador.receber_golpe(99999, _lycaon)
	await _avancar(0.1)
	var resultado := saiu and recomecou and _nevoa.estado == "encerrado"
	await _destruir()
	return resultado

func test_vazio_paralisa() -> bool:
	await _preparar()
	await _entrar()
	_jogador.invulneravel = true
	_lycaon.global_position = _jogador.global_position + Vector3(0.0, 0.0, 8.0)
	var goblin: Monstro = load("res://atores/monstro.tscn").instantiate()
	goblin.position = _jogador.global_position + Vector3(4.0, 0.0, 0.0)
	_cena.add_child(goblin)
	var longe: Monstro = load("res://atores/monstro.tscn").instantiate()
	longe.position = _jogador.global_position + Vector3(14.0, 0.0, 0.0)
	_cena.add_child(longe)
	var rei: ReiGoblin = load("res://atores/rei_goblin.tscn").instantiate()
	rei.position = _jogador.global_position + Vector3(-6.0, 0.0, 0.0)
	_cena.add_child(rei)
	rei.lutar()
	_nevoa._registrar_feitos(["sobreviveu"], "lycaon")
	var suprema := _jogador.suprema_equipada
	var tecla := InputEventAction.new()
	tecla.action = "suprema"
	tecla.pressed = true
	var mascara := _jogador._camera.cull_mask
	_jogador._unhandled_input(tecla)
	var usou := suprema.restante == 180.0
	var tempos := goblin._tempo_paralisia == 6.0 and rei._tempo_paralisia == 2.0 and _lycaon._tempo_paralisia == 0.0 and longe._tempo_paralisia == 0.0
	await _avancar(1.0)
	var livre := _jogador.estado == "livre" and _jogador._camera.cull_mask == VazioIlimitado.CAMADA
	await _avancar(1.3)
	var rei_acordou := rei._tempo_paralisia == 0.0 and goblin._tempo_paralisia > 0.0
	await _avancar(4.4)
	var acabou := goblin._tempo_paralisia == 0.0 and _jogador._camera.cull_mask == mascara and _jogador._camera.environment == null and suprema.restante > 170.0
	await _destruir()
	return usou and tempos and livre and rei_acordou and acabou

## Ele sai do chão e cai do céu em cima do jogador: o corpo dele não pode empurrá-lo para fora do mundo.
func test_nao_empurra_para_fora_do_chao() -> bool:
	await _preparar()
	await _entrar()
	_jogador.invulneravel = true
	var fundo := 0.0
	var topo := 0.0
	for i in 300:
		await _avancar(0.1)
		fundo = minf(fundo, _jogador.global_position.y)
		topo = maxf(topo, _jogador.global_position.y)
	var resultado := fundo > -0.2 and topo < 0.5 and _nevoa.estado == "cacando"
	if not resultado:
		print("altura do jogador foi de ", fundo, " a ", topo, " estado ", _nevoa.estado)
	await _destruir()
	return resultado

## Shunpo e Chidori (Jogador.mover_ate) param na névoa, dos dois lados; andando, atravessa. De dia não há parede.
func test_nevoa_barra_deslocamento() -> bool:
	await _preparar(false)
	_jogador.global_position = Vector3(0.0, 0.0, -37.0)
	await _avancar(0.2)
	var de_dia := _jogador.mover_ate(Vector3(0.0, 0.0, -27.0)).z > -28.0
	_jogador.global_position = Vector3(0.0, 0.0, -37.0)
	Jogo.partida.relogio.dormir_ate("noite")
	await _avancar(0.2)
	var para_dentro := _jogador.mover_ate(Vector3(0.0, 0.0, -27.0)).z < -32.0
	_jogador.global_position = Vector3(0.0, 0.0, -27.0)
	await _avancar(0.1)
	var para_fora := _jogador.mover_ate(Vector3(0.0, 0.0, -37.0)).z > -32.0
	Input.action_press("frente")
	await _avancar(3.0)
	Input.action_release("frente")
	var andando := _jogador.global_position.z < -32.5
	if not (de_dia and para_dentro and para_fora and andando):
		print("dia ", de_dia, " dentro ", para_dentro, " fora ", para_fora, " andando ", andando, " z ", _jogador.global_position.z)
	await _destruir()
	return de_dia and para_dentro and para_fora and andando

## Entrar e sair depressa não pode deixar a câmera noutro lugar.
func test_camera_volta_ao_lugar() -> bool:
	await _preparar()
	var braco := _jogador._braco.spring_length
	await _entrar()
	await _avancar(0.2)
	await _entrar(Vector3(0.0, 0.0, -NevoaLycaon.RAIO - 5.0))
	await _avancar(1.5)
	var resultado := is_equal_approx(_jogador._braco.spring_length, braco)
	await _destruir()
	return resultado

func test_cair_na_apresentacao_encerra() -> bool:
	await _preparar()
	_nevoa._apresentado = false
	var camera := _arvore().root.get_camera_3d()
	await _entrar()
	var abriu := _arvore().root.get_camera_3d() != camera
	_jogador.estado = "caido"
	await _avancar(6.0)
	var resultado := abriu and _nevoa.estado == "encerrado" and _lycaon.estado == "ausente" and _arvore().root.get_camera_3d() == camera and _jogador.estado == "caido"
	await _destruir()
	return resultado

## No mundo, quem cai renasce na pousada no mesmo instante: a névoa nunca vê o herói caído.
func test_cena_interrompida_volta_na_proxima() -> bool:
	await _preparar()
	_nevoa._apresentado = false
	var camera := _arvore().root.get_camera_3d()
	var vistas := []
	for corta: float in [1.0, 3.3, 7.0]: # na subida, no uivo e depois do fim
		await _entrar()
		var abriu := _arvore().root.get_camera_3d() != camera
		await _avancar(corta)
		_jogador.estado = "livre"
		await _entrar(Vector3(0.0, 0.0, -NevoaLycaon.RAIO - 20.0))
		await _avancar(6.0)
		vistas.append([abriu, _nevoa._apresentado, _nevoa.estado, _arvore().root.get_camera_3d() == camera])
	await _destruir()
	var certo := vistas == [[true, false, "esperando", true], [true, false, "esperando", true], [true, true, "esperando", true]]
	if not certo:
		print("    ", vistas)
	return certo

## Shunpo atravessando o lobo mexe nas exceções de colisão do herói; o corpo dele não pode voltar a pesar.
func test_lobo_nao_ocupa_camada() -> bool:
	await _preparar()
	await _entrar()
	_jogador.mover_ate(_jogador.global_position + Vector3(0.0, 0.0, 3.0), true)
	_lycaon.global_position = _jogador.global_position
	await _avancar(0.5)
	var resultado: bool = absf(_jogador.global_position.y) < 0.2 and _lycaon._dados["chefe"]
	await _destruir()
	return resultado
