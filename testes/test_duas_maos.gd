extends RefCounted
# A pose de quem segura arma de duas mãos (issue 54).

var _base: RefCounted = load("res://testes/test_armas_na_luta.gd").new()

## Com arma de duas mãos o braço esquerdo passa à frente do peito, nunca por dentro dele, e a mão está
## mesmo no cabo: parado, correndo, carregando e em toda a sequência de golpes, em mais de um corpo.
func test_braco_esquerdo_passa_a_frente_do_peito() -> bool:
	var ok := true
	for arma: String in ["espada_longa", "machado", "lanca"]:
		for corpo: float in [1.0, 0.86]: # o segundo tem ombros e braços menores
			var j: Jogador = (await _base._preparar(arma))[0]
			var esqueleto: Skeleton3D = j._visual.find_child("Skeleton3D", true, false)
			for lado in ["L", "R"]:
				for osso in ["UpperArm", "LowerArm", "Hand"]:
					var i := esqueleto.find_bone("J_Bip_%s_%s" % [lado, osso])
					var repouso := esqueleto.get_bone_rest(i)
					repouso.origin *= corpo
					esqueleto.set_bone_rest(i, repouso)
					esqueleto.set_bone_pose_position(i, repouso.origin)
			var pior := {}
			esqueleto.skeleton_updated.connect(func() -> void: _medir_braco(j, esqueleto, pior))
			await _base._avancar(1.0)
			Input.action_press("frente")
			await _base._avancar(0.5)
			Input.action_press("correr")
			await _base._avancar(1.0)
			Input.action_release("correr")
			Input.action_release("frente")
			await _base._avancar(0.5)
			for n in 4:
				j.atacar("leve")
				await _base._avancar(0.45)
			await _base._ate(func() -> bool: return j.estado == "livre")
			_base._botao(true)
			await _base._avancar(1.2)
			_base._botao(false)
			await _base._ate(func() -> bool: return j.estado == "livre")
			print("  %s, corpo %.2f: %s" % [arma, corpo, pior])
			if _base._falhou(pior.size() >= 3, arma + " não passou por todos os estados"):
				ok = false
			for estado: String in pior:
				if _base._falhou(pior[estado].peito > 0.11 * corpo and pior[estado].mao < 0.03, "%s, corpo %.2f, %s" % [arma, corpo, estado]):
					ok = false
			await _base._destruir()
	return ok


## Guarda em `pior`, por estado, o ponto do antebraço menos à frente do peito e a maior folga da palma ao cabo.
func _medir_braco(j: Jogador, esqueleto: Skeleton3D, pior: Dictionary) -> void:
	var segura: DuasMaos = esqueleto.get_children().filter(func(n: Node) -> bool: return n is DuasMaos)[0]
	if segura.influence < 1.0:
		return
	var onde := func(osso: String) -> Transform3D: return esqueleto.get_bone_global_pose(esqueleto.find_bone("J_Bip_" + osso))
	var i := esqueleto.find_bone("J_Bip_C_UpperChest")
	var ombros: Array = [onde.call("L_UpperArm").origin, onde.call("R_UpperArm").origin]
	var tronco := Transform3D(esqueleto.get_bone_global_pose(i).basis * esqueleto.get_bone_global_rest(i).basis.inverse(), (ombros[0] + ombros[1]) / 2.0).affine_inverse()
	var p: Dictionary = pior.get_or_add(j.estado, {"peito": INF, "mao": 0.0})
	for n in 11:
		var ponto: Vector3 = tronco * (onde.call("L_LowerArm") as Transform3D).origin.lerp((onde.call("L_Hand") as Transform3D).origin, n / 10.0)
		if absf(ponto.x) < ombros[0].distance_to(ombros[1]) * 0.35 and ponto.y < 0.05:
			p.peito = minf(p.peito, -ponto.z)
	var mao: Transform3D = onde.call("L_Hand")
	var palma := mao.origin + mao.origin.direction_to((onde.call("L_Middle1") as Transform3D).origin) * DuasMaos.TAMANHO_DA_MAO
	var arma := (onde.call("R_Hand") as Transform3D) * j._espada.transform
	p.mao = maxf(p.mao, (palma - arma.origin).slide(arma.basis.y.normalized()).length())
