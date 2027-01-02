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

## Segundos do jogo: a câmera lenta do aparo encolhe o passo da física.
func _avancar_jogo(segundos: float) -> void:
	while segundos > 0.0:
		await _arvore().physics_frame
		segundos -= _cena.get_physics_process_delta_time()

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
	var metade := _rei.vida_maxima / 2
	_rei.receber_golpe(metade - 1, _jogador, false)
	var ainda_primeira := _rei.vida == metade + 1 and _rei.fase == 1
	_rei.receber_golpe(1, _jogador, false)
	var virou := _rei.vida == metade and _rei.fase == 2 and _rei.estado == "rugindo" and is_equal_approx(_rei.ritmo, 1.25)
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
	var voltou := _rei.vida == _rei.vida_maxima and _rei.fase == 1 and _rei.estado == "trono" and _clareira.estado == "esperando" and _clareira._reforcos.is_empty()
	# Cair também devolve a vida, e o recomeço vale como luta nova.
	await _comecar_luta()
	_rei.receber_golpe(100, _jogador, false)
	_jogador.receber_golpe(99999, _rei)
	await _avancar(0.1)
	var cair_encerra := _rei.vida == _rei.vida_maxima and _clareira.estado == "esperando"
	await _destruir()
	return voltou and cair_encerra

func test_volta_ao_dormir() -> bool:
	await _preparar()
	await _comecar_luta()
	await _matar()
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -40.0)
	await _avancar(0.2)
	var segue_morto := _rei.estado == "morto"
	var caida := _rei._coroa_caida != null
	Jogo.partida.relogio.dormir_ate("manha")
	await _avancar(0.1)
	var coroa := _rei._coroa_caida
	var resultado := segue_morto and caida and coroa == null and _rei._coroa.visible and _rei.estado == "trono" and _rei.vida == _rei.vida_maxima and _clareira.estado == "esperando"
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

## Aparo de verdade: o golpe do rei encontra o jogador com a espada erguida.
func test_aparo_atordoa_por_oito_decimos() -> bool:
	await _preparar()
	await _comecar_luta()
	# O giro vermelho não se apara: fere mesmo com a espada erguida, e o rei não para.
	_jogador.global_position = _rei.global_position + Vector3(0.0, 0.0, -3.0)
	var inteira := _jogador.vida
	_rei._iniciar_golpe("giro")
	await _avancar_jogo(float(_rei._golpe["preparacao"]) - 0.1)
	var ergueu := _jogador.aparar(Vector3.ZERO)
	await _avancar_jogo(0.2)
	var resultado := ergueu and _jogador.vida == inteira - 28 and _rei.estado != "atordoado"
	for nome in ["machadada", "corte"]:
		_rei._cancelar_golpe()
		_rei.rotation.y = PI
		_jogador.global_position = _rei.global_position + Vector3(0.0, 0.0, -3.0)
		_jogador.estado = "livre"
		_jogador.folego.repor(100.0)
		var vida := _jogador.vida
		_rei._iniciar_golpe(nome)
		await _avancar_jogo(float(_rei._golpe["preparacao"]) - 0.1)
		var aparou := _jogador.aparar(Vector3.ZERO)
		await _avancar_jogo(0.3)
		aparou = aparou and _rei.estado == "atordoado" and _jogador.vida == vida and _rei._marca == null
		await _avancar_jogo(0.4)
		var parado := _rei.estado == "atordoado"
		await _avancar_jogo(0.35)
		_rei._espera = 999.0
		if not (aparou and parado and _rei.estado == "perseguindo" and _rei._estrelas == null):
			print(nome, ": aparou ", aparou, " parado ", parado, " estado ", _rei.estado)
			resultado = false
	await _destruir()
	return resultado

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
	_rei.receber_golpe(_rei.vida_maxima / 2, _jogador, false)
	await _avancar(0.1)
	var resultado := tonto and _rei.estado == "rugindo" and _rei._estrelas == null
	await _destruir()
	return resultado

## Entrar rolando ou no meio de um golpe com salto: a cena não pode deixar o herói invulnerável nem no ar.
func test_cena_encerra_esquiva_e_golpe() -> bool:
	await _preparar()
	var resultado := true
	for acao in ["esquiva", "salto"]:
		_jogador.estado = "livre"
		if acao == "esquiva":
			_jogador.esquivar(Vector3.FORWARD)
		else:
			_jogador._iniciar_golpe("leve5")
			for i in 60:
				await _arvore().physics_frame
				if _jogador._visual.position.y > 0.05:
					break
		var no_meio := _jogador.invulneravel if acao == "esquiva" else _jogador._visual.position.y > 0.05
		_clareira._abrir_cena(Vector3(0.0, 2.0, 5.0), Vector3.ZERO)
		var inteiro := _jogador._visual.position.y == 0.0 and _jogador.estado == "assistindo"
		var vida := _jogador.vida
		_jogador.receber_golpe(10, _rei)
		inteiro = inteiro and _jogador.vida == vida and _jogador.estado == "assistindo"
		await _clareira._fechar_cena(0.1)
		if not (no_meio and inteiro and _jogador.estado == "livre" and not _jogador.invulneravel):
			print(acao, ": no meio ", no_meio, " inteiro ", inteiro, " estado ", _jogador.estado)
			resultado = false
	await _destruir()
	return resultado

## Cair (do mundo, por exemplo) durante a apresentação devolve a câmera e deixa o rei no trono.
func test_cair_na_apresentacao_fecha_a_cena() -> bool:
	await _preparar()
	_clareira._apresentado = false
	var camera := _arvore().root.get_camera_3d()
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -10.0)
	await _avancar(0.3)
	var abriu := _arvore().root.get_camera_3d() != camera
	_jogador.estado = "caido"
	_jogador.caiu.emit()
	await _avancar(2.5)
	var resultado := abriu and _arvore().root.get_camera_3d() == camera and _rei.estado == "trono" and not _jogador.invulneravel and _jogador.estado == "caido"
	await _destruir()
	return resultado

## A luta começa uma vez só: o golpe que ele já armou quando a cena acaba não pode ser largado pela metade.
func test_apresentacao_nao_larga_golpe() -> bool:
	await _preparar()
	_clareira._apresentado = false
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -10.0)
	await _avancar(0.2)
	while _rei.estado != "perseguindo":
		await _arvore().physics_frame
	_rei._iniciar_golpe("machadada")
	_rei._golpe = _rei._golpe.duplicate()
	_rei._golpe["preparacao"] = 5.0
	while _clareira._camera_cena:
		await _arvore().physics_frame
	await _avancar(0.1)
	var resultado := _rei.estado == "preparando" and _rei._marca != null
	await _destruir()
	return resultado

## O feito entra no instante da morte, e o aviso só depois da cena.
func test_vitoria_registra_na_hora() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.receber_golpe(99999, _jogador, false)
	var partida := Jogo.partida
	var resultado := partida.feitos.contar("venceu_sem_pocao", "rei_goblin") == 1 and partida.suprema == "kamehameha"
	await _destruir()
	return resultado

## Azul de verdade, com os dados reais: o goblin ao lado é arrastado, o rei fica e termina o golpe.
func test_azul_nao_puxa_o_rei() -> bool:
	await _preparar()
	await _comecar_luta()
	Jogo.partida.equipadas[0] = "azul"
	_jogador.reequipar()
	_jogador.energia.repor(100.0)
	_jogador.invulneravel = true
	_jogador.global_position = _rei.global_position + Vector3(2.5, 0.0, -6.0)
	_jogador._visual.basis = Basis.looking_at(Vector3.BACK)
	var goblin := _novo_goblin(_rei.global_position + Vector3(5.0, 0.0, 0.0))
	await _avancar(0.1)
	var antes := _rei.global_position
	var de := goblin.global_position
	var golpes := []
	_rei.golpeou.connect(golpes.append)
	var usou := _jogador.usar_habilidade(0)
	await _avancar(0.5)
	_rei._iniciar_golpe("giro")
	await _avancar(1.1)
	var arrastou := goblin.global_position.distance_to(de) > 1.0
	var resultado: bool = usou and arrastou and golpes == ["giro"] and _rei.global_position.distance_to(antes) < 0.3
	if not resultado:
		print("usou ", usou, " goblin ", goblin.global_position.distance_to(de), " golpes ", golpes, " rei ", _rei.global_position.distance_to(antes))
	await _destruir()
	return resultado

func test_suprema_pela_tecla() -> bool:
	await _preparar()
	_clareira._registrar_feitos(["venceu_sem_pocao"], "rei_goblin")
	var tecla := InputEventAction.new()
	tecla.action = "suprema"
	tecla.pressed = true
	_jogador._unhandled_input(tecla)
	var resultado := _jogador.estado == "usando" and _jogador.suprema_equipada.restante == 180.0
	await _destruir()
	return resultado

## Somado ao machado meio sumido, o clarão devolvia uma chapa branca na frente da câmera.
func test_clarao_poupa_o_machado() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.flash()
	_rei._process(0.0)
	var corpo_acende := _rei._malhas_visuais.any(func(malha: MeshInstance3D) -> bool: return malha.material_overlay != null)
	var machado_nao := _rei._machado.material_overlay == null
	# Fora do clarão, ele continua recebendo a cor da fúria e voltando ao normal depois dela.
	var material := _rei._machado.get_surface_override_material(0) as ShaderMaterial
	_rei._pintar_furia(true)
	var em_furia: bool = material.get_shader_parameter("tom") != Color.WHITE
	_rei._pintar_furia(false)
	var normal: bool = material.get_shader_parameter("tom") == Color.WHITE
	await _destruir()
	return corpo_acende and machado_nao and em_furia and normal

func test_coroa_caida_repousa_no_chao() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.global_position.y = 2.0 # morto no meio do salto: a coroa vai ao chão, não à altura dele
	await _matar()
	await _avancar(2.0)
	var coroa := _rei._coroa_caida as MeshInstance3D
	var alturas: Array[float] = []
	for ponto: Vector3 in coroa.mesh.get_faces():
		alturas.append((coroa.global_transform * ponto).y)
	var base := alturas.filter(func(y: float) -> bool: return absf(y) < 0.03).size()
	var resultado: bool = alturas.min() > -0.01 and base > alturas.size() / 4
	await _destruir()
	return resultado

## O corpo novo é só aparência: vida, dano, tempos, alcance, colisão e velocidade seguem os do corpo antigo.
func test_aparencia_nao_muda_a_luta() -> bool:
	await _preparar()
	var d := _rei._dados
	var resultado: bool = [d["vida"], d["dano"], d["velocidade"], d["alcance"], d["preparacao"], d["intervalo"], d["atordoamento"], d["paralisia_maxima"]] == [2800.0, 30.0, 3.4, 3.0, 0.8, 1.6, 0.8, 2.0]
	resultado = resultado and d["fase_2"] == {"vida": 0.5, "ritmo": 1.25, "reforcos": 2.0}
	# preparação, dano, recuperação, ergue, impacto e tamanho da marca
	var golpes := {"machadada": [0.8, 30.0, 0.55, 0.54, 0.98, [2.6, 5.0]], "corte": [0.65, 24.0, 0.35, 0.37, 0.56, [8.4, 8.4]],
		"giro": [1.0, 28.0, 0.9, 0.4, 0.72, [9.6, 9.6]], "investida": [1.05, 34.0, 1.3, 0.27, 0.45, [2.8, 13.0]]}
	for nome: String in golpes:
		var g: Dictionary = d["golpes"][nome]
		if [g["preparacao"], g["dano"], g["recuperacao"], g["ergue"], g["impacto"], g["tamanho"]] != golpes[nome] or _rei._anim.get_animation(g["anim"]).length < float(g["impacto"]):
			print("golpe mudou: ", nome)
			resultado = false
	var capsula: CapsuleShape3D = (_rei.get_node("CollisionShape3D") as CollisionShape3D).shape
	resultado = resultado and is_equal_approx(capsula.radius, 0.8) and is_equal_approx(capsula.height, 3.5)
	await _comecar_luta()
	_jogador.invulneravel = true
	for nome in ["machadada", "corte", "giro"]:
		_rei._cancelar_golpe()
		_jogador.global_position = _rei.global_position + Vector3(0.0, 0.0, -3.5)
		_rei.rotation.y = PI
		var bateu := [false]
		_rei.golpeou.connect(func(_n: String) -> void: bateu[0] = true, CONNECT_ONE_SHOT)
		_rei._iniciar_golpe(nome)
		var tempo := 0.0
		while not bateu[0] and tempo < 2.0:
			await _arvore().physics_frame
			tempo += _cena.get_physics_process_delta_time()
		if absf(tempo - float(golpes[nome][0])) > 0.05:
			print(nome, " bateu em ", tempo)
			resultado = false
	await _destruir()
	return resultado

## No instante do impacto a lâmina está onde a marca diz: no chão à frente, ou varrendo a altura do herói.
func test_lamina_chega_com_o_golpe() -> bool:
	await _preparar()
	_rei.set_physics_process(false)
	var resultado := true
	for nome in ["machadada", "corte"]:
		var g: Dictionary = _rei._dados["golpes"][nome]
		_rei._anim.play(g["anim"], 0.0)
		_rei._anim.seek(float(g["impacto"]), true)
		await _arvore().process_frame
		await _arvore().process_frame
		var lamina := _rei.to_local(_rei._machado.to_global(Vector3(0.0, 0.66, 0.0)))
		if lamina.z < 2.0 or lamina.y > (1.0 if nome == "machadada" else 2.4) or lamina.y < -0.3:
			print(nome, ": lâmina em ", lamina)
			resultado = false
	await _destruir()
	return resultado

func test_furia_muda_o_corpo_e_a_morte_apaga() -> bool:
	await _preparar()
	await _comecar_luta()
	_rei.receber_golpe(_rei.vida_maxima / 2, _jogador, false)
	await _avancar(1.0)
	_rei._tocar_animacao("Idle", true)
	var acendeu := _rei._fogo != null and _rei._cicatrizes.albedo_color.r > 1.0 and _rei._anim.current_animation == "Furia"
	await _matar()
	var apagou := not is_instance_valid(_rei._fogo) and _rei._cicatrizes.albedo_color == ReiGoblin.COR_CICATRIZ and _rei._coroa_caida.find_children("*", "MeshInstance3D", true, false).size() == 8
	await _destruir()
	return acendeu and apagou

func test_cena_interrompida_volta_na_proxima() -> bool:
	await _preparar()
	_clareira._apresentado = false
	_jogador.global_position = _clareira.global_position + Vector3(0.0, 0.0, -10.0)
	await _avancar(0.3)
	_jogador.estado = "caido"
	_jogador.caiu.emit()
	await _avancar(2.5)
	var ok := not _clareira._apresentado
	await _destruir()
	return ok
