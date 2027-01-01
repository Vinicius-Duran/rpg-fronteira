extends "res://ferramentas/transferir_animacoes.gd"
## Grava as animações dos moradores em `modelos/animacoes/moradores.res`, com a mesma conta das do
## herói. Os corpos dos moradores têm o mesmo esqueleto; a diferença de altura fica por conta de
## `Skeleton3D.motion_scale` (ver atores/morador.gd).
##
## Rodar com: godot --headless --path . --script ferramentas/transferir_animacoes_moradores.gd -- <pasta dos modelos baixados>

const SAIDA := "res://modelos/animacoes/moradores.res"
const DOS_MORADORES := [
	["parado", "Idle_Loop", 1], ["conversando", "Idle_Talking_Loop", 1], ["bracos_cruzados", "Idle_FoldArms_Loop", 2],
	["lanterna", "Idle_Lantern_Loop", 2], ["balcao", "Idle_Rail_Loop", 2], ["escudo", "Idle_Shield_Loop", 2],
	["tocha", "Idle_Torch_Loop", 1], ["andando", "Walk_Formal_Loop", 1], ["andando_solto", "Walk_Loop", 1],
	["consertando", "Fixing_Kneeling", 1], ["sentado", "Sitting_Idle_Loop", 1], ["colhendo", "Farm_Harvest", 2],
	["martelando", "TreeChopping_Loop", 2], ["lanca", "Idle_Lantern_Loop", 2],
]
## A espera de origem é de quem vai lutar: pernas abertas e punhos cerrados. Estas ficam à vontade:
## a perna e os dedos voltam esta fração para o repouso do esqueleto.
const A_VONTADE := ["parado", "conversando", "bracos_cruzados", "lanca"]
const RELAXA_PERNA := 0.65
const RELAXA_DEDO := 0.55

func _initialize() -> void:
	var pasta: String = OS.get_cmdline_user_args()[0]
	_cenas_origem[1] = _carregar_origem(pasta.path_join(CAMINHO_LIB1.get_file()))
	_cenas_origem[2] = _carregar_origem(pasta.path_join(CAMINHO_LIB2.get_file()))
	var heroi: Node3D = (load(CAMINHO_HEROI) as PackedScene).instantiate()
	root.add_child(heroi)
	_skel_heroi = heroi.find_children("*", "Skeleton3D", true, false)[0]
	_caminho_skel_heroi = heroi.get_path_to(_skel_heroi)
	var biblioteca := AnimationLibrary.new()
	for linha in DOS_MORADORES:
		var animacao := await _gravar_animacao(linha[1], linha[2], true)
		if linha[0] in A_VONTADE:
			_por_a_vontade(animacao)
		biblioteca.add_animation(linha[0], animacao)
		print("gravada ", linha[0], " ", biblioteca.get_animation(linha[0]).length)
	var erro := ResourceSaver.save(biblioteca, SAIDA)
	print("salvo ", SAIDA, " erro=", erro, " esqueleto em ", _caminho_skel_heroi)
	quit(0 if erro == OK else 1)


func _por_a_vontade(animacao: Animation) -> void:
	for trilha in animacao.get_track_count():
		var osso := String(animacao.track_get_path(trilha).get_concatenated_subnames())
		if animacao.track_get_type(trilha) == Animation.TYPE_POSITION_3D:
			var repouso := _skel_heroi.get_bone_rest(_skel_heroi.find_bone(osso)).origin
			for i in animacao.track_get_key_count(trilha):
				animacao.track_set_key_value(trilha, i, (animacao.track_get_key_value(trilha, i) as Vector3).lerp(repouso, RELAXA_PERNA * 1.1))
			continue
		var fracao := 0.0
		if osso.contains("Leg") or osso.contains("Foot"):
			fracao = RELAXA_PERNA
		elif ["Thumb", "Index", "Middle", "Ring", "Little"].any(func(d: String) -> bool: return osso.contains(d)):
			fracao = RELAXA_DEDO
		if fracao > 0.0:
			for i in animacao.track_get_key_count(trilha):
				animacao.track_set_key_value(trilha, i, (animacao.track_get_key_value(trilha, i) as Quaternion).slerp(Quaternion.IDENTITY, fracao))
