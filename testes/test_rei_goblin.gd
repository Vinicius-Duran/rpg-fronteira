extends RefCounted

# Chão, jogador e a clareira, sem o resto do mundo: a luta não depende de coordenada nenhuma.
var _cena: Node3D
var _jogador: Jogador
var _clareira: ClareiraRei
var _rei: ReiGoblin

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar(distancia: float = 25.0) -> void:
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
	_clareira._apresentado = true # a cena de entrada tem teste próprio
	_rei = _clareira.get_node("ReiGoblin")
	await _avancar(0.1)

func _destruir() -> void:
	Engine.time_scale = 1.0
	_cena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

## Entra na clareira e deixa o rei terminar o rugido, parado e sem escolher golpe sozinho.
func _comecar_luta() -> void:
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -10.0)
	await _avancar(0.1)
	_rei.lutar()
	_rei._espera = 999.0
	_rei._dados["velocidade"] = 0.0

func _matar() -> void:
	_rei.receber_golpe(99999, _jogador, false)
	_jogador.registrar_abate(_rei)
	await _avancar(0.1)

func test_segunda_fase_em_metade_da_vida() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.receber_golpe(449, _jogador, false)
	var ainda_primeira := _rei.vida == 451 and _rei.fase == 1
	_rei.receber_golpe(1, _jogador, false)
	var virou := _rei.vida == 450 and _rei.fase == 2 and _rei.estado == "rugindo" and is_equal_approx(_rei.ritmo, 1.25)
	await _avancar(1.0)
	var chamou_dois := _clareira._reforcos.size() == 2
	_rei.receber_golpe(100, _jogador, false)
	await _avancar(1.0)
	var uma_vez_so := _clareira._reforcos.size() == 2
	await _destruir()
	return ainda_primeira and virou and chamou_dois and uma_vez_so

func test_vitoria_sem_pocao_libera() -> bool:
	await _preparar()
	await _comecar_luta()
	await _matar()
	var partida := Jogo.partida
	var resultado := partida.feitos.contar("matou", "rei_goblin") == 1 and partida.feitos.contar("venceu_sem_pocao", "rei_goblin") == 1 \
		and partida.suprema == "kamehameha" and _jogador.suprema_equipada is Kamehameha
	await _destruir()
	return resultado

func test_vitoria_com_pocao_nao_libera() -> bool:
	await _preparar()
	await _comecar_luta()
	_jogador.pocao_usada.emit()
	await _matar()
	var partida := Jogo.partida
	var resultado := partida.feitos.contar("matou", "rei_goblin") == 1 and partida.feitos.contar("venceu_sem_pocao", "rei_goblin") == 0 \
		and partida.arvore.supremas_liberadas(partida.feitos).is_empty() and partida.suprema == ""
	await _destruir()
	return resultado

func test_fugir_recomeca_a_luta() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.receber_golpe(500, _jogador, false)
	await _avancar(1.0)
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -40.0)
	await _avancar(0.1)
	var voltou := _rei.vida == 900 and _rei.fase == 1 and _rei.estado == "trono" and _clareira.estado == "esperando" and _clareira._reforcos.is_empty()
	# Cair também devolve a vida, e o recomeço vale como luta nova.
	await _comecar_luta()
	_rei.receber_golpe(100, _jogador, false)
	_jogador.receber_golpe(99999, _rei)
	await _avancar(0.1)
	var cair_encerra := _rei.vida == 900 and _clareira.estado == "esperando"
	await _destruir()
	return voltou and cair_encerra

func test_volta_ao_dormir() -> bool:
	await _preparar()
	await _comecar_luta()
	await _matar()
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -40.0)
	await _avancar(0.2)
	var segue_morto := _rei.estado == "morto"
	Jogo.partida.relogio.dormir_ate("manha")
	await _avancar(0.1)
	var resultado := segue_morto and _rei.estado == "trono" and _rei.vida == 900 and _clareira.estado == "esperando"
	await _destruir()
	return resultado

func test_entrada_apresenta_e_devolve_o_controle() -> bool:
	await _preparar()
	_clareira._apresentado = false
	var camera := _arvore().root.get_camera_3d()
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -10.0)
	await _avancar(0.2)
	var assistindo := _jogador.estado == "assistindo" and _arvore().root.get_camera_3d() != camera and not _jogador.atacar("leve")
	Engine.time_scale = 5.0
	for i in 600:
		await _arvore().physics_frame
		if _jogador.estado == "livre":
			break
	var resultado := assistindo and _jogador.estado == "livre" and _arvore().root.get_camera_3d() == camera and _rei.estado != "trono"
	await _destruir()
	return resultado

func test_golpe_so_fere_dentro_da_marca() -> bool:
	await _preparar()
	await _comecar_luta()
	_jogador.global_position = _rei.global_position + Vector3(0.0, 0.0, -3.5)
	_rei.rotation.y = PI
	var vida := _jogador.vida
	_rei._iniciar_golpe("machadada")
	await _avancar(0.7)
	var avisou_antes := _jogador.vida == vida and _rei._marca != null
	await _avancar(0.2)
	var feriu := _jogador.vida == vida - 30
	_jogador.vida = vida
	_rei._cancelar_golpe()
	_rei._iniciar_golpe("machadada")
	await _avancar(0.6) # a direção já travou: sair de lado basta
	_jogador.global_position = _rei.global_position + Vector3(3.0, 0.0, -2.0)
	await _avancar(0.4)
	var escapou := _jogador.vida == vida
	await _destruir()
	return avisou_antes and feriu and escapou

func test_aparo_atordoa_por_oito_decimos() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei._iniciar_golpe("giro")
	var giro_nao_se_apara := not _rei.golpe_aparavel
	_rei._cancelar_golpe()
	_rei._iniciar_golpe("corte")
	var corte_se_apara := _rei.golpe_aparavel
	_rei.atordoar(2.0)
	await _avancar(0.7)
	var parado := _rei.estado == "atordoado"
	await _avancar(0.25)
	var voltou := _rei.estado != "atordoado"
	await _destruir()
	return giro_nao_se_apara and corte_se_apara and parado and voltou

func _novo_goblin(posicao: Vector3) -> Monstro:
	var goblin: Monstro = load("res://atores/monstro.tscn").instantiate()
	goblin.position = posicao
	_cena.add_child(goblin)
	goblin.vida = 100000
	goblin.paralisar(99.0)
	return goblin

func test_kamehameha_recarga() -> bool:
	await _preparar(40.0)
	var suprema: Habilidade = load("res://habilidades/kamehameha.tscn").instantiate()
	_jogador.add_child(suprema)
	var de := _jogador.global_position
	var frente := Vector3.FORWARD # para onde a câmera olha ao nascer
	var perto := _novo_goblin(de + frente * 6.0)
	var no_fim := _novo_goblin(de + frente * 19.0)
	var alem := _novo_goblin(de + frente * 23.0)
	var de_lado := _novo_goblin(de + frente * 6.0 + Vector3.RIGHT * 3.0)
	var usou := suprema.usar(_jogador)
	await _avancar(1.1)
	var carregando := perto.vida == 100000 and _jogador.estado == "usando"
	await _avancar(3.3)
	var total := 12 * Combate.dano(_jogador.dano_base, _jogador.nivel, 1.5)
	var acertou := perto.vida == 100000 - total and no_fim.vida == perto.vida and alem.vida == 100000 and de_lado.vida == 100000
	var livre := _jogador.estado == "livre" and not _jogador.invulneravel
	var recarrega := suprema.recarga == 180.0 and suprema.restante > 170.0 and not suprema.usar(_jogador)
	await _destruir()
	return usou and carregando and acertou and livre and recarrega

func test_kamehameha_para_na_parede() -> bool:
	await _preparar(40.0)
	var suprema: Habilidade = load("res://habilidades/kamehameha.tscn").instantiate()
	_jogador.add_child(suprema)
	var parede := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = Vector3(8.0, 6.0, 0.5)
	parede.add_child(colisao)
	parede.position = _jogador.global_position + Vector3(0.0, 0.0, -8.0)
	_cena.add_child(parede)
	var na_frente := _novo_goblin(_jogador.global_position + Vector3(0.0, 0.0, -5.0))
	var atras := _novo_goblin(_jogador.global_position + Vector3(0.0, 0.0, -12.0))
	suprema.usar(_jogador)
	await _avancar(2.0)
	var resultado := na_frente.vida < 100000 and atras.vida == 100000
	# Ser levado embora no meio (queda, derrota) não pode deixar o herói preso nem invulnerável.
	_jogador.curar_completamente()
	await _avancar(0.1)
	resultado = resultado and not _jogador.invulneravel and _jogador._anexo_mao.visible
	await _destruir()
	return resultado

## A segunda fase pode começar com ele tonto de um aparo: as estrelas não podem ficar para trás.
func test_segunda_fase_acaba_com_a_tontura() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.atordoar(2.0)
	var tonto := _rei._estrelas != null
	_rei.receber_golpe(450, _jogador, false)
	await _avancar(0.1)
	var resultado := tonto and _rei.estado == "rugindo" and _rei._estrelas == null
	await _destruir()
	return resultado
