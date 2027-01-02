extends SceneTree
## Grava as animações do herói em `modelos/animacoes/heroi.res`.
##
## As animações de origem vêm de dois pacotes gratuitos (Universal Animation Library 1 e 2,
## Quaternius, CC0 — ver CREDITOS.md) que usam esqueletos diferentes do herói. Para cada quadro, a
## pose do osso de origem é lida em relação ao seu próprio repouso, girada 180° em Y (o herói olha
## para -Z e a origem olha para +Z) e aplicada sobre o repouso do osso correspondente do herói; o
## quadril também recebe a posição, na proporção da altura dos dois esqueletos. A conta é a mesma
## validada em `.ferramentas/modelos-baixados/transferencia_exemplo.gd`, só que repetida quadro a
## quadro (30 por segundo) para gravar uma animação inteira em vez de uma única pose.
##
## Rodar com: Godot_v4.8-stable_win64_console.exe --headless --path . --script ferramentas/transferir_animacoes.gd

const QUADROS_POR_SEGUNDO := 30.0

# Uma pasta de trabalho separada não tem ".ferramentas": aponte MODELOS_BAIXADOS para a da pasta principal.
var PASTA := OS.get_environment("MODELOS_BAIXADOS") if OS.has_environment("MODELOS_BAIXADOS") else "res://.ferramentas/modelos-baixados"
const CAMINHO_HEROI := "res://modelos/personagens/heroi.glb"
const CAMINHO_SAIDA := "res://modelos/animacoes/heroi.res"

# Osso de origem -> osso de destino no herói (sem o prefixo "J_Bip_"), por esqueleto de origem.
# 1 = AnimationLibrary_Godot_Standard.gltf ("DEF-..."). 2 = UAL2_Standard.glb ("pelvis", "clavicle_l"...).
# 3 = Rogue.glb, do KayKit ("hips", "upperarm.l"...), sem dedos.
# A ordem importa: cada osso precisa vir depois do pai, porque a pose do pai já processado é usada
# para converter a pose do filho de global para local.
const MAPA_OSSOS := {
	1: {
		"DEF-hips": "C_Hips", "DEF-spine.001": "C_Spine", "DEF-spine.003": "C_UpperChest",
		"DEF-neck": "C_Neck", "DEF-head": "C_Head",
		"DEF-shoulder.L": "L_Shoulder", "DEF-upper_arm.L": "L_UpperArm", "DEF-forearm.L": "L_LowerArm", "DEF-hand.L": "L_Hand",
		"DEF-thigh.L": "L_UpperLeg", "DEF-shin.L": "L_LowerLeg", "DEF-foot.L": "L_Foot",
		"DEF-thumb.01.L": "L_Thumb1", "DEF-thumb.02.L": "L_Thumb2", "DEF-thumb.03.L": "L_Thumb3",
		"DEF-f_index.01.L": "L_Index1", "DEF-f_index.02.L": "L_Index2", "DEF-f_index.03.L": "L_Index3",
		"DEF-f_middle.01.L": "L_Middle1", "DEF-f_middle.02.L": "L_Middle2", "DEF-f_middle.03.L": "L_Middle3",
		"DEF-f_ring.01.L": "L_Ring1", "DEF-f_ring.02.L": "L_Ring2", "DEF-f_ring.03.L": "L_Ring3",
		"DEF-f_pinky.01.L": "L_Little1", "DEF-f_pinky.02.L": "L_Little2", "DEF-f_pinky.03.L": "L_Little3",
		"DEF-shoulder.R": "R_Shoulder", "DEF-upper_arm.R": "R_UpperArm", "DEF-forearm.R": "R_LowerArm", "DEF-hand.R": "R_Hand",
		"DEF-thigh.R": "R_UpperLeg", "DEF-shin.R": "R_LowerLeg", "DEF-foot.R": "R_Foot",
		"DEF-thumb.01.R": "R_Thumb1", "DEF-thumb.02.R": "R_Thumb2", "DEF-thumb.03.R": "R_Thumb3",
		"DEF-f_index.01.R": "R_Index1", "DEF-f_index.02.R": "R_Index2", "DEF-f_index.03.R": "R_Index3",
		"DEF-f_middle.01.R": "R_Middle1", "DEF-f_middle.02.R": "R_Middle2", "DEF-f_middle.03.R": "R_Middle3",
		"DEF-f_ring.01.R": "R_Ring1", "DEF-f_ring.02.R": "R_Ring2", "DEF-f_ring.03.R": "R_Ring3",
		"DEF-f_pinky.01.R": "R_Little1", "DEF-f_pinky.02.R": "R_Little2", "DEF-f_pinky.03.R": "R_Little3",
	},
	2: {
		"pelvis": "C_Hips", "spine_01": "C_Spine", "spine_03": "C_UpperChest",
		"neck_01": "C_Neck", "Head": "C_Head",
		"clavicle_l": "L_Shoulder", "upperarm_l": "L_UpperArm", "lowerarm_l": "L_LowerArm", "hand_l": "L_Hand",
		"thigh_l": "L_UpperLeg", "calf_l": "L_LowerLeg", "foot_l": "L_Foot",
		"thumb_01_l": "L_Thumb1", "thumb_02_l": "L_Thumb2", "thumb_03_l": "L_Thumb3",
		"index_01_l": "L_Index1", "index_02_l": "L_Index2", "index_03_l": "L_Index3",
		"middle_01_l": "L_Middle1", "middle_02_l": "L_Middle2", "middle_03_l": "L_Middle3",
		"ring_01_l": "L_Ring1", "ring_02_l": "L_Ring2", "ring_03_l": "L_Ring3",
		"pinky_01_l": "L_Little1", "pinky_02_l": "L_Little2", "pinky_03_l": "L_Little3",
		"clavicle_r": "R_Shoulder", "upperarm_r": "R_UpperArm", "lowerarm_r": "R_LowerArm", "hand_r": "R_Hand",
		"thigh_r": "R_UpperLeg", "calf_r": "R_LowerLeg", "foot_r": "R_Foot",
		"thumb_01_r": "R_Thumb1", "thumb_02_r": "R_Thumb2", "thumb_03_r": "R_Thumb3",
		"index_01_r": "R_Index1", "index_02_r": "R_Index2", "index_03_r": "R_Index3",
		"middle_01_r": "R_Middle1", "middle_02_r": "R_Middle2", "middle_03_r": "R_Middle3",
		"ring_01_r": "R_Ring1", "ring_02_r": "R_Ring2", "ring_03_r": "R_Ring3",
		"pinky_01_r": "R_Little1", "pinky_02_r": "R_Little2", "pinky_03_r": "R_Little3",
	},
	3: {
		"hips": "C_Hips", "spine": "C_Spine", "chest": "C_UpperChest", "head": "C_Head",
		"upperarm.l": "L_UpperArm", "lowerarm.l": "L_LowerArm", "hand.l": "L_Hand",
		"upperleg.l": "L_UpperLeg", "lowerleg.l": "L_LowerLeg", "foot.l": "L_Foot",
		"upperarm.r": "R_UpperArm", "lowerarm.r": "R_LowerArm", "hand.r": "R_Hand",
		"upperleg.r": "R_UpperLeg", "lowerleg.r": "R_LowerLeg", "foot.r": "R_Foot",
	},
}

# Nome final em heroi.res, nome na biblioteca de origem, qual esqueleto de origem (1 a 3), se repete.
const ANIMACOES := [
	["Sword_Idle", "Sword_Idle", 1, true],
	["Walk", "Walk_Loop", 1, true],
	["Jog_Fwd", "Jog_Fwd_Loop", 1, true],
	["Sprint", "Sprint_Loop", 1, true],
	["Roll", "Roll", 1, false],
	["Hit_Chest", "Hit_Chest", 1, false],
	["Death01", "Death01", 1, false],
	["Jump_Start", "Jump_Start", 1, false],
	["Jump_Loop", "Jump_Loop", 1, true],
	["Jump_Land", "Jump_Land", 1, false],
	["Sword_Attack", "Sword_Attack", 1, false],
	["Sword_Regular_A", "Sword_Regular_A", 2, false],
	["Sword_Regular_B", "Sword_Regular_B", 2, false],
	["Sword_Regular_C", "Sword_Regular_C", 2, false],
	["Sword_Dash_RM", "Sword_Dash_RM", 2, false],
	["Sword_Block", "Sword_Block", 2, false],
	["Melee_Hook", "Melee_Hook", 2, false],
	["OverhandThrow", "OverhandThrow", 2, false],
	["Shield_Dash_RM", "Shield_Dash_RM", 2, false],
	["NinjaJump_Start", "NinjaJump_Start", 2, false],
	["NinjaJump_Idle_Loop", "NinjaJump_Idle_Loop", 2, true],
	["Spell_Simple_Shoot", "Spell_Simple_Shoot", 1, false],
	["Idle", "Idle_Loop", 1, true],
	["Punch_Jab", "Punch_Jab", 1, false],
	["Punch_Cross", "Punch_Cross", 1, false],
	["Duas_Maos_Talho", "2H_Melee_Attack_Chop", 3, false],
	["Duas_Maos_Corte", "2H_Melee_Attack_Slice", 3, false],
	["Duas_Maos_Giro", "2H_Melee_Attack_Spin", 3, false],
	["Duas_Maos_Estocada", "2H_Melee_Attack_Stab", 3, false],
	["Duas_Maos_Espera", "2H_Melee_Idle", 3, true],
	["Laminas_Talho", "Dualwield_Melee_Attack_Chop", 3, false],
	["Laminas_Corte", "Dualwield_Melee_Attack_Slice", 3, false],
	["Laminas_Estocada", "Dualwield_Melee_Attack_Stab", 3, false],
	["Magia_Disparo", "Spellcast_Shoot", 3, false],
	["Magia_Erguer", "Spellcast_Raise", 3, false],
	["Magia_Longa", "Spellcast_Long", 3, false],
	["Chute", "Unarmed_Melee_Attack_Kick", 3, false],
]

var _giro := Quaternion(Vector3.UP, PI)
var _cenas_origem := {}
var _skel_heroi: Skeleton3D
var _caminho_skel_heroi: NodePath

func _initialize() -> void:
	_cenas_origem[1] = _carregar_origem(PASTA + "/AnimationLibrary_Godot_Standard.gltf")
	_cenas_origem[2] = _carregar_origem(PASTA + "/UAL2_Standard.glb")
	_cenas_origem[3] = _carregar_origem("res://modelos/personagens/Rogue.glb")
	var heroi: Node3D = (load(CAMINHO_HEROI) as PackedScene).instantiate()
	root.add_child(heroi)
	_skel_heroi = heroi.find_children("*", "Skeleton3D", true, false)[0]
	_caminho_skel_heroi = heroi.get_path_to(_skel_heroi)

	# Só grava o que ainda não existe. Para refazer uma, apague-a do arquivo antes.
	var biblioteca: AnimationLibrary = load(CAMINHO_SAIDA) if ResourceLoader.exists(CAMINHO_SAIDA) else AnimationLibrary.new()
	for linha in ANIMACOES:
		var destino: String = linha[0]
		if biblioteca.has_animation(destino):
			continue
		biblioteca.add_animation(destino, await _gravar_animacao(linha[1], linha[2], linha[3]))
		if linha[2] == 3:
			_fechar_dedos(biblioteca.get_animation(destino), biblioteca.get_animation("Punch_Jab"))
		print("gravada ", destino)

	if not biblioteca.has_animation("Trote"):
		biblioteca.add_animation("Trote", _misturar(biblioteca.get_animation("Walk"), 0.2, biblioteca.get_animation("Jog_Fwd"), 0.08, 0.5, 1.0))
		print("gravada Trote")

	if not biblioteca.has_animation("Guarda"):
		biblioteca.add_animation("Guarda", _respirar(biblioteca.get_animation("Punch_Jab"), biblioteca.get_animation("Idle")))
		print("gravada Guarda")

	DirAccess.make_dir_recursive_absolute(CAMINHO_SAIDA.get_base_dir())
	var erro := ResourceSaver.save(biblioteca, CAMINHO_SAIDA)
	print("salvo ", CAMINHO_SAIDA, " erro=", erro)
	quit(0 if erro == OK else 1)

func _carregar_origem(caminho: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var erro := doc.append_from_file(caminho, state)
	if erro != OK:
		push_error("Falha ao carregar %s: %s" % [caminho, error_string(erro)])
		return {}
	var cena: Node = doc.generate_scene(state, QUADROS_POR_SEGUNDO)
	root.add_child(cena)
	return {
		"skeleton": cena.find_children("*", "Skeleton3D", true, false)[0],
		"player": cena.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer,
	}

func _gravar_animacao(nome_origem: String, indice_esqueleto: int, repete: bool) -> Animation:
	var origem: Dictionary = _cenas_origem[indice_esqueleto]
	var esqueleto_origem: Skeleton3D = origem["skeleton"]
	var reprodutor_origem: AnimationPlayer = origem["player"]
	var mapa: Dictionary = MAPA_OSSOS[indice_esqueleto]
	var duracao: float = reprodutor_origem.get_animation(nome_origem).length

	var saida := Animation.new()
	saida.length = duracao
	saida.loop_mode = Animation.LOOP_LINEAR if repete else Animation.LOOP_NONE

	var trilhas := {}
	for osso_destino: String in mapa.values():
		var caminho_osso: String = "J_Bip_" + osso_destino
		if trilhas.has(caminho_osso) or _skel_heroi.find_bone(caminho_osso) < 0:
			continue
		var indice := saida.add_track(Animation.TYPE_ROTATION_3D)
		saida.track_set_path(indice, str(_caminho_skel_heroi) + ":" + caminho_osso)
		trilhas[caminho_osso] = indice
	var trilha_posicao := saida.add_track(Animation.TYPE_POSITION_3D)
	saida.track_set_path(trilha_posicao, str(_caminho_skel_heroi) + ":J_Bip_C_Hips")

	reprodutor_origem.play(nome_origem)
	var total_quadros := ceili(duracao * QUADROS_POR_SEGUNDO)
	for quadro in range(total_quadros + 1):
		var tempo := minf(quadro / QUADROS_POR_SEGUNDO, duracao)
		reprodutor_origem.seek(tempo, true)
		await process_frame # a pose só é aplicada ao esqueleto no quadro seguinte ao seek
		_aplicar_pose(esqueleto_origem, mapa)
		for osso_destino: String in mapa.values():
			var caminho_osso: String = "J_Bip_" + osso_destino
			if trilhas.has(caminho_osso):
				var indice_osso := _skel_heroi.find_bone(caminho_osso)
				saida.rotation_track_insert_key(trilhas[caminho_osso], tempo, _skel_heroi.get_bone_pose_rotation(indice_osso))
		var quadril := _skel_heroi.find_bone("J_Bip_C_Hips")
		var posicao := _skel_heroi.get_bone_pose_position(quadril)
		# Quem anda é o corpo do jogador (o avanço do golpe): o quadril só sobe e desce.
		if indice_esqueleto >= 2:
			posicao = Vector3(0.0, posicao.y, -0.01)
		saida.position_track_insert_key(trilha_posicao, tempo, posicao)
	reprodutor_origem.stop()
	return saida

## A primeira pose de `pose`, parada, com o balanço de respirar de `folego`.
func _respirar(pose: Animation, folego: Animation) -> Animation:
	var saida := Animation.new()
	saida.length = folego.length
	saida.loop_mode = Animation.LOOP_LINEAR
	for i in pose.get_track_count():
		var tipo := pose.track_get_type(i)
		var j := folego.find_track(pose.track_get_path(i), tipo)
		saida.add_track(tipo)
		saida.track_set_path(i, pose.track_get_path(i))
		for quadro in 26:
			var tempo := folego.length * quadro / 25.0
			if tipo == Animation.TYPE_ROTATION_3D:
				var balanco := folego.rotation_track_interpolate(j, 0.0).inverse() * folego.rotation_track_interpolate(j, tempo) if j >= 0 else Quaternion.IDENTITY
				saida.rotation_track_insert_key(i, tempo, pose.rotation_track_interpolate(i, 0.0) * balanco)
			else:
				saida.position_track_insert_key(i, tempo, pose.position_track_interpolate(i, 0.0) + folego.position_track_interpolate(j, tempo) - folego.position_track_interpolate(j, 0.0))
	return saida

## O esqueleto do KayKit não tem dedos: sem trilha para eles a mão ficaria como a animação anterior a deixou.
func _fechar_dedos(animacao: Animation, punho: Animation) -> void:
	for i in punho.get_track_count():
		var caminho := punho.track_get_path(i)
		if animacao.find_track(caminho, Animation.TYPE_ROTATION_3D) < 0 and punho.track_get_type(i) == Animation.TYPE_ROTATION_3D and str(caminho).right(1).is_valid_int():
			var nova := animacao.add_track(Animation.TYPE_ROTATION_3D)
			animacao.track_set_path(nova, caminho)
			animacao.rotation_track_insert_key(nova, 0.0, punho.rotation_track_interpolate(i, 0.0))

## Passada entre duas outras: o herói anda a 3,5 m/s, rápido demais para "Walk" e devagar demais para
## "Jog_Fwd" sem o pé patinar. `fase_*` é o ponto do ciclo (0 a 1) em que o mesmo pé está no meio do apoio.
func _misturar(a: Animation, fase_a: float, b: Animation, fase_b: float, peso: float, duracao: float) -> Animation:
	var saida := Animation.new()
	saida.length = duracao
	saida.loop_mode = Animation.LOOP_LINEAR
	var quadros := roundi(duracao * QUADROS_POR_SEGUNDO)
	for i in a.get_track_count():
		var tipo := a.track_get_type(i)
		var j := b.find_track(a.track_get_path(i), tipo)
		saida.add_track(tipo)
		saida.track_set_path(i, a.track_get_path(i))
		for quadro in quadros + 1:
			var em_a := fposmod(quadro / float(quadros) + fase_a, 1.0) * a.length
			var em_b := fposmod(quadro / float(quadros) + fase_b, 1.0) * b.length
			var tempo := duracao * quadro / quadros
			if tipo == Animation.TYPE_ROTATION_3D:
				saida.rotation_track_insert_key(i, tempo, a.rotation_track_interpolate(i, em_a).slerp(b.rotation_track_interpolate(j, em_b), peso))
			else:
				saida.position_track_insert_key(i, tempo, a.position_track_interpolate(i, em_a).lerp(b.position_track_interpolate(j, em_b), peso))
	return saida

## Aplica, no esqueleto do herói, a pose atual do esqueleto de origem (já avançado até o quadro
## desejado por `AnimationPlayer.seek`). Rotação: delta da pose em relação ao repouso da origem,
## girado 180° em Y, aplicado sobre o repouso do herói e convertido para espaço local do pai.
## Posição: só o quadril, na proporção da altura dos dois esqueletos.
func _aplicar_pose(esqueleto_origem: Skeleton3D, mapa: Dictionary) -> void:
	for osso_origem in mapa:
		var indice_origem := esqueleto_origem.find_bone(osso_origem)
		if indice_origem < 0:
			continue
		var indice_destino := _skel_heroi.find_bone("J_Bip_" + mapa[osso_origem])
		if indice_destino < 0:
			continue
		var delta := esqueleto_origem.get_bone_global_pose(indice_origem).basis.get_rotation_quaternion() \
			* esqueleto_origem.get_bone_global_rest(indice_origem).basis.get_rotation_quaternion().inverse()
		delta = _giro * delta * _giro.inverse()
		var alvo_global := delta * _skel_heroi.get_bone_global_rest(indice_destino).basis.get_rotation_quaternion()
		var indice_pai := _skel_heroi.get_bone_parent(indice_destino)
		var pai_global := _skel_heroi.get_bone_global_pose(indice_pai).basis.get_rotation_quaternion() if indice_pai >= 0 else Quaternion.IDENTITY
		_skel_heroi.set_bone_pose_rotation(indice_destino, (pai_global.inverse() * alvo_global).normalized())

	var primeiro_osso: String = mapa.keys()[0]
	var indice_quadril_origem := esqueleto_origem.find_bone(primeiro_osso)
	var indice_quadril_heroi := _skel_heroi.find_bone("J_Bip_C_Hips")
	var escala := _skel_heroi.get_bone_global_rest(indice_quadril_heroi).origin.y / esqueleto_origem.get_bone_global_rest(indice_quadril_origem).origin.y
	var deslocamento := (esqueleto_origem.get_bone_global_pose(indice_quadril_origem).origin - esqueleto_origem.get_bone_global_rest(indice_quadril_origem).origin) * escala
	_skel_heroi.set_bone_pose_position(indice_quadril_heroi, _skel_heroi.get_bone_rest(indice_quadril_heroi).origin + _giro * deslocamento)
