extends RefCounted
# Shunpo, Chidori, Getsuga, Azul e Segunda Marcha, as teclas que as usam e a poção (issue 9).

var _base: Node3D
var _jogador: Jogador

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

## Chão de `lado` metros com o herói no centro, olhando para -Z, com `equipadas` nas casas.
func _preparar(equipadas: Array = [], lado: float = 60.0) -> void:
	_base = Node3D.new()
	_arvore().root.add_child(_base)
	_bloco(Vector3(0.0, -0.5, 0.0), Vector3(lado, 1.0, lado))
	Jogo.nova(0)
	for i in equipadas.size():
		Jogo.partida.equipadas[i] = equipadas[i]
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position.y = 0.05
	_base.add_child(_jogador)
	await _avancar(0.2)
	_jogador.energia.repor(1000.0)

func _bloco(centro: Vector3, tamanho: Vector3, camada: int = 1) -> void:
	var corpo := StaticBody3D.new()
	corpo.collision_layer = camada
	corpo.position = centro
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = tamanho
	corpo.add_child(colisao)
	_base.add_child(corpo)

func _goblin(x: float, z: float, vida: int = 1000) -> Monstro:
	var goblin: Monstro = load("res://atores/monstro.tscn").instantiate()
	goblin.position = Vector3(x, 0.05, z)
	_base.add_child(goblin)
	goblin.vida = vida
	goblin.paralisar(99.0)
	return goblin

func _destruir() -> void:
	_base.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _dano(mult: float) -> int:
	return Combate.dano(_jogador.dano_base, _jogador.nivel, mult)

func test_shunpo_anda_seis_metros_invulneravel_e_atravessa() -> bool:
	await _preparar(["shunpo"])
	var goblin := _goblin(0.0, -2.0)
	await _avancar(0.05)
	var usou := _jogador.usar_habilidade(0)
	var sumiu := not _jogador._visual.visible
	_jogador.receber_golpe(20, goblin)
	await _avancar(0.25)
	var resultado := usou and sumiu and _jogador._visual.visible and absf(_jogador.global_position.z + 6.0) < 0.1 and _jogador.vida == _jogador.vida_maxima and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_shunpo_para_na_parede() -> bool:
	await _preparar(["shunpo"])
	_bloco(Vector3(0.0, 1.0, -4.0), Vector3(6.0, 2.0, 0.4))
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	var z := _jogador.global_position.z
	var resultado := z > -3.8 and z < -3.0 # corpo inteiro para cá da face em -3,8
	await _destruir()
	return resultado

func test_deslocamento_para_na_nevoa_e_na_borda() -> bool:
	await _preparar([], 8.0) # o chão acaba em z = -4
	_jogador.mover_ate(Vector3(0.0, 0.0, -9.0))
	var na_borda := _jogador.global_position.z > -4.5 and _jogador.global_position.z < -3.0
	_jogador.global_position = Vector3(0.0, 0.05, 0.0)
	_bloco(Vector3(0.0, 1.0, -2.0), Vector3(8.0, 4.0, 0.2), Jogador.CAMADA_NEVOA)
	await _avancar(0.05)
	_jogador.mover_ate(Vector3(0.0, 0.0, -3.5))
	var na_nevoa := _jogador.global_position.z > -1.9 and _jogador.global_position.z < -1.0
	await _destruir()
	return na_borda and na_nevoa

func test_deslocamento_sobe_com_o_relevo() -> bool:
	await _preparar()
	for i in 12: # degraus de 10 cm a cada 40 cm
		_bloco(Vector3(0.0, 0.05 + i * 0.1, -4.2 - i * 0.2), Vector3(6.0, 0.1, 6.0 - i * 0.4 + 0.4))
	await _avancar(0.05)
	var fim := _jogador.mover_ate(Vector3(0.0, 0.0, -5.0))
	var resultado := absf(fim.z + 5.0) < 0.2 and fim.y > 0.7
	await _destruir()
	return resultado

func test_chidori_fere_so_o_primeiro_e_devolve_o_controle() -> bool:
	await _preparar(["chidori"])
	var perto := _goblin(0.0, -5.0)
	var longe := _goblin(0.0, -8.5)
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(1.5)
	var resultado := 1000 - perto.vida == _dano(3.0) and longe.vida == 1000 and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_chidori_para_na_parede() -> bool:
	await _preparar(["chidori"])
	_bloco(Vector3(0.0, 1.0, -4.0), Vector3(6.0, 2.0, 0.4))
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(1.5)
	var z := _jogador.global_position.z
	var resultado := z > -3.8 and z < -3.0 and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_getsuga_atravessa() -> bool:
	await _preparar(["getsuga"])
	var fila := [_goblin(0.0, -5.0), _goblin(0.0, -9.0)]
	var fora := _goblin(0.0, -20.0)
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(2.0)
	var resultado: bool = fila.all(func(g: Monstro) -> bool: return 1000 - g.vida == _dano(2.0)) and fora.vida == 1000 and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_getsuga_nao_atravessa_parede() -> bool:
	await _preparar(["getsuga"])
	_bloco(Vector3(0.0, 1.5, -4.0), Vector3(8.0, 3.0, 0.4))
	var goblin := _goblin(0.0, -7.0)
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(1.5)
	var resultado := goblin.vida == 1000
	await _destruir()
	return resultado

func test_azul_junta() -> bool:
	await _preparar(["azul"])
	var goblins := [_goblin(-4.0, -6.0), _goblin(4.0, -7.0), _goblin(0.0, -11.0)]
	var chefe := _goblin(3.0, -3.0)
	chefe._dados = chefe._dados.duplicate()
	chefe._dados["chefe"] = true
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(1.45)
	var ponto := Vector2(0.0, -6.0)
	var juntou := goblins.all(func(g: Monstro) -> bool: return Vector2(g.global_position.x, g.global_position.z).distance_to(ponto) <= 1.5)
	var chefe_ficou := Vector2(chefe.global_position.x, chefe.global_position.z).distance_to(Vector2(3.0, -3.0)) < 0.2
	await _avancar(0.4)
	var feriu := goblins.all(func(g: Monstro) -> bool: return 1000 - g.vida == _dano(1.0))
	var resultado: bool = juntou and chefe_ficou and feriu and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_segunda_marcha_acelera_fere_mais_e_acaba() -> bool:
	await _preparar(["segunda_marcha"])
	_jogador.atacar("leve") # o rastro que o golpe deixa sem malha interrompia a pintura da pele
	await _avancar(1.2)
	_jogador.usar_habilidade(0)
	await _avancar(0.6)
	var ativa := _jogador.vida == 85 and _jogador.estado == "livre" and is_equal_approx(_jogador.fator_velocidade, 1.3) \
		and _jogador.calcular_dano(1.0) == _dano(1.3)
	var peles: Array = _jogador.habilidades[0]._peles
	ativa = ativa and peles.size() > 0 and peles.all(func(p: ShaderMaterial) -> bool: return p.get_shader_parameter("cor_albedo") == _jogador.habilidades[0].COR_PELE)
	_jogador.habilidades[0]._resta = 0.01
	await _avancar(0.05)
	var acabou := _jogador.fator_velocidade == 1.0 and _jogador.fator_dano == 1.0
	await _destruir()
	return ativa and acabou

func test_segunda_marcha_nao_mata() -> bool:
	await _preparar(["segunda_marcha"])
	_jogador.vida = 1
	var usou := _jogador.usar_habilidade(0)
	var resultado := usou and _jogador.vida == 1
	await _destruir()
	return resultado

func test_trocar_de_casa_nao_zera_a_recarga() -> bool:
	await _preparar(["shunpo", "segunda_marcha"])
	_jogador.usar_habilidade(1)
	await _avancar(0.6)
	_jogador.usar_habilidade(0)
	await _avancar(0.3)
	Jogo.partida.equipadas = ["", "", "", ""]
	_jogador.reequipar()
	var vazias := _jogador.habilidades == [null, null, null, null]
	await _avancar(0.2)
	Jogo.partida.equipadas = ["", "", "shunpo", "segunda_marcha"]
	_jogador.reequipar()
	var resultado: bool = vazias and _jogador.habilidades[2].restante > 0.5 and _jogador.habilidades[2].restante < 1.7 \
		and _jogador.habilidades[3].restante > 20.0 and not _jogador.usar_habilidade(2) and _jogador.estado == "livre"
	_jogador.habilidades[3]._resta = 0.01
	await _avancar(0.05)
	resultado = resultado and _jogador.fator_dano == 1.0
	await _destruir()
	return resultado

func test_shunpo_nao_termina_dentro_do_chefe() -> bool:
	await _preparar(["shunpo"])
	var chefe := _goblin(0.0, -5.2)
	chefe._colisao.shape = chefe._colisao.shape.duplicate()
	chefe._colisao.shape.radius = 0.8 # o do Rei Goblin
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	var ate := _jogador.global_position - chefe.global_position
	var resultado := Vector2(ate.x, ate.z).length() >= 1.15
	await _destruir()
	return resultado

func test_getsuga_colada_na_parede_nao_atravessa() -> bool:
	await _preparar(["getsuga"])
	_bloco(Vector3(0.0, 1.5, -0.5), Vector3(8.0, 3.0, 0.2)) # a face fica a 0,4 m do centro do herói
	var goblin := _goblin(0.0, -1.2)
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	await _avancar(1.5)
	var resultado: bool = goblin.vida == 1000 and _jogador.habilidades[0]._lua == null and _jogador.estado == "livre"
	await _destruir()
	return resultado

func test_agua_executa_o_comando_guardado() -> bool:
	await _preparar(["respiracao_agua"])
	_jogador.usar_habilidade(0)
	var golpeou := false
	for i in 240:
		if _jogador.estado == "usando":
			_jogador.atacar("leve")
		golpeou = golpeou or _jogador.estado == "atacando"
		await _arvore().physics_frame
	await _destruir()
	return golpeou

func test_gastar_vida_nao_avisa_como_dano() -> bool:
	await _preparar(["segunda_marcha"])
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	_base.add_child(hud)
	hud.vincular(_jogador)
	await _avancar(0.05)
	_jogador.usar_habilidade(0)
	var esforco: bool = hud._aviso_dano.get_shader_parameter("cor") == HUD.COR_ESFORCO
	await _avancar(0.6)
	_jogador.receber_golpe(5, null)
	var dano: bool = hud._aviso_dano.get_shader_parameter("cor") == HUD.COR_DANO
	await _destruir()
	return esforco and dano

func test_so_usa_equipada() -> bool:
	await _preparar(["shunpo"])
	var evento := InputEventAction.new()
	evento.pressed = true
	evento.action = "hab2"
	_arvore().root.push_input(evento)
	var vazia := _jogador.global_position.z > -0.1 and _jogador.energia.atual == _jogador.energia.maximo
	evento.action = "hab1"
	_arvore().root.push_input(evento)
	var resultado := vazia and _jogador.global_position.z < -5.0 and not _jogador.usar_habilidade(4)
	await _destruir()
	return resultado

func test_apanhar_no_meio_nao_prende() -> bool:
	for id in ["chidori", "getsuga", "azul", "segunda_marcha", "respiracao_agua"]:
		await _preparar([id])
		_jogador.usar_habilidade(0)
		await _avancar(0.1)
		var usando := _jogador.estado == "usando"
		_jogador.receber_golpe(5, null)
		await _avancar(1.2)
		var livre := _jogador.estado == "livre" and _jogador._anim.speed_scale == 1.0
		await _destruir()
		if not usando or not livre:
			print("  preso: ", id)
			return false
	return true

func test_cena_e_suprema_nao_aceitam_comando() -> bool:
	await _preparar(["shunpo"])
	Jogo.partida.inventario.itens["pocao"] = 1
	_jogador.vida = 30
	var resultado := true
	for estado in ["assistindo", "usando", "ferido"]:
		_jogador.estado = estado
		var agiu := _jogador.usar_pocao() or _jogador.usar_habilidade(0) or _jogador.atacar("leve") or _jogador.atacar("pesado") \
			or _jogador.aparar(Vector3.ZERO) or _jogador.pular() or _jogador.esquivar(Vector3.FORWARD)
		await _arvore().physics_frame
		resultado = resultado and not agiu and _jogador.estado == estado and _jogador.vida == 30
	await _destruir()
	return resultado

func test_pocao_cura_e_gasta() -> bool:
	await _preparar()
	var bebidas := [0]
	_jogador.pocao_usada.connect(func() -> void: bebidas[0] += 1)
	Jogo.partida.inventario.itens["pocao"] = 2
	var cheia := _jogador.usar_pocao() # com a vida cheia não gasta
	_jogador.vida = 30
	var bebeu := _jogador.usar_pocao()
	var curou := _jogador.vida == 80
	_jogador.usar_pocao()
	var no_teto := _jogador.vida == 100
	_jogador.vida = 30
	var sem := _jogador.usar_pocao()
	var resultado: bool = not cheia and bebeu and curou and no_teto and not sem and _jogador.vida == 30 and bebidas[0] == 2
	await _destruir()
	return resultado
