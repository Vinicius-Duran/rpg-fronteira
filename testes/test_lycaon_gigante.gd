extends RefCounted

# O corpo três vezes maior e o clone de sombra. A cena é a mesma de test_lycaon.gd.
var _base: RefCounted = load("res://testes/test_lycaon.gd").new()

var _nevoa: NevoaLycaon:
	get: return _base._nevoa
var _jogador: Jogador:
	get: return _base._jogador
var _lycaon: Lycaon:
	get: return _base._lycaon

## Caçada com os dois em campo, a partir de um instante qualquer dela.
func _ate_dividir(com_cena: bool = false) -> void:
	_nevoa._divisao_apresentada = not com_cena
	_nevoa.encontro.tempo = 60.0
	while not _nevoa.dividido:
		await _base._avancar(0.1)

func _dupla_cacando() -> void:
	await _base._preparar()
	await _base._entrar()
	_jogador.invulneravel = true
	await _ate_dividir()
	await _base._avancar(2.5)

func _clone_sumiu() -> bool:
	var clone := _nevoa.clone
	return not _nevoa.dividido and clone.estado == "ausente" and not clone.visible and not clone.is_in_group("monstros") and clone._marca == null and not clone._poca.visible

func test_ao_menos_tres_vezes_o_modelo() -> bool:
	await _base._preparar()
	var esqueleto: Skeleton3D = _lycaon.corpo._esqueleto
	var modelo: Node3D = load("res://modelos/personagens/Wolf.fbx").instantiate()
	_base._cena.add_child(modelo)
	var original: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var tamanho := func(e: Skeleton3D) -> float:
		return (e.global_transform * e.get_bone_global_rest(e.find_bone("Bone.003")).origin).distance_to(e.global_transform * e.get_bone_global_rest(e.find_bone("Bone.007")).origin)
	var vezes: float = tamanho.call(esqueleto) / (tamanho.call(original) * 0.75) # 0,75 era a escala da cena
	var outro: Lycaon = _nevoa.clone
	var resultado := vezes > 2.95 and absf(vezes - Lycaon.ESCALA) < 0.05 and outro._visual.scale.is_equal_approx(_lycaon._visual.scale) and is_equal_approx(outro.altura(), _lycaon.altura())
	await _base._destruir()
	return resultado

## Quem vê a marca e sai correndo escapa de qualquer golpe, mesmo no ritmo do fim da caçada. Parado, apanha.
func test_da_para_sair_correndo_de_cada_golpe() -> bool:
	await _base._preparar()
	await _base._entrar()
	var resultado := true
	var perceber := {"mordida": 0.2, "salto": 0.4, "sombras": 0.4}
	for golpe: String in perceber:
		for foge: bool in [true, false]:
			_jogador.global_position = Vector3.ZERO
			_jogador.curar_completamente()
			_jogador.folego.atual = _jogador.folego.maximo
			_lycaon._cancelar_golpe()
			_lycaon.global_position = Vector3(0.0, 0.0, 12.0)
			_lycaon.rotation.y = PI
			_nevoa.encontro.tempo = 0.0
			_lycaon._dados["ritmo_final"] = 1.25
			_nevoa.set_physics_process(false)
			_lycaon.ritmo = 1.25
			if golpe == "sombras":
				_lycaon._mergulhar("sumindo")
			else:
				_lycaon._preparar(golpe)
			while _lycaon._marca == null:
				await _base._avancar(1.0 / 60.0)
			await _base._avancar(perceber[golpe]) # o tempo de perceber
			if foge:
				Input.action_press("direita")
				Input.action_press("correr")
			while _lycaon.estado != "atacando":
				await _base._avancar(1.0 / 60.0)
			Input.action_release("direita")
			Input.action_release("correr")
			if (_jogador.vida < _jogador.vida_maxima) == foge:
				print(golpe, " fugindo ", foge, " vida ", _jogador.vida, " em ", _jogador.global_position)
				resultado = false
	_nevoa.set_physics_process(true)
	await _base._destruir()
	return resultado

## Debaixo da barriga e atrás da cauda ele também acerta.
func test_sem_lugar_seguro_no_corpo() -> bool:
	await _base._preparar()
	var resultado := true
	for lugar: float in [3.0, -3.0, -10.0]:
		await _base._entrar(Vector3(0.0, 0.0, -40.0))
		_jogador.curar_completamente()
		await _base._entrar()
		var levou := 0.0
		while _jogador.vida == _jogador.vida_maxima and levou < 20.0:
			var alvo := _lycaon.global_position + _lycaon.global_basis.z * lugar
			_jogador.global_position = _jogador.global_position.move_toward(Vector3(alvo.x, 0.0, alvo.z), 0.1) # 6 m/s
			await _base._avancar(1.0 / 60.0)
			levou += 1.0 / 60.0
		if levou >= 20.0:
			print("ileso a ", lugar, " m do meio do corpo")
			resultado = false
	await _base._destruir()
	return resultado

## Com o jogador correndo rente à névoa, focinho e garupa só passam dela de raspão, e nunca da faixa limpa de 38 m.
func test_corpo_nao_fica_atravessado_na_nevoa() -> bool:
	await _dupla_cacando()
	var pior := 0.0
	var fora := 0
	var total := 0
	for i in 600:
		var angulo := i * 0.02
		_jogador.global_position = Vector3(sin(angulo), 0.0, cos(angulo)) * (NevoaLycaon.RAIO - 2.0)
		await _base._avancar(0.1)
		for lobo: Lycaon in [_lycaon, _nevoa.clone]:
			if lobo.estado in ["sombra", "emergindo"]:
				continue
			var ponta := maxf((lobo.global_position - lobo.global_basis.z * Lycaon.ATE_A_GARUPA).length(), (lobo.global_position + lobo.global_basis.z * Lycaon.ALCANCE_DENTES).length())
			pior = maxf(pior, ponta)
			fora += int(ponta > NevoaLycaon.RAIO + 1.0)
			total += 1
	var resultado := pior < 38.0 and fora < total * 0.05
	if not resultado:
		print("ponta do corpo a ", pior, " m do centro; fora ", fora, " de ", total)
	await _base._destruir()
	return resultado

func test_clone_surge_aos_60_s() -> bool:
	await _base._preparar()
	await _base._entrar()
	_jogador.invulneravel = true
	_nevoa.encontro.tempo = 58.0
	await _base._avancar(1.5)
	var cedo := _clone_sumiu()
	await _ate_dividir(true)
	var na_hora := _nevoa.encontro.tempo < 68.0 and _nevoa.estado == "dividindo" and _jogador.estado == "assistindo"
	await _base._avancar(5.0)
	var clone := _nevoa.clone
	var cacando := _nevoa.estado == "cacando" and _jogador.estado == "livre" and clone.visible and clone.is_in_group("monstros") and clone.estado != "assistindo" and _lycaon.estado != "assistindo"
	var distinto: bool = clone.corpo._pelos[0].get_shader_parameter("solidez") < 0.9 and clone.corpo._luz_olhos.light_energy == 0.0 and _lycaon.corpo._luz_olhos.light_energy > 0.0
	# A névoa afasta os outros monstros, não o clone.
	clone.estado = "perseguindo"
	_nevoa._espantar_outros()
	var fica := clone.estado == "perseguindo"
	clone.cacar()
	await _base._destruir()
	if not (cedo and na_hora and cacando and distinto and fica):
		print("cedo ", cedo, " na hora ", na_hora, " caçando ", cacando, " distinto ", distinto, " fica ", fica)
	return cedo and na_hora and cacando and distinto and fica

## Os dois atacam, e entre o golpe de um e o do outro há tempo para responder, mesmo com um atrasado.
func test_golpes_da_dupla_nao_chegam_juntos() -> bool:
	await _dupla_cacando()
	var golpes: Array = []
	var relogio := [0.0]
	for lobo: Lycaon in [_lycaon, _nevoa.clone]:
		lobo.golpeou.connect(func(nome: String) -> void: golpes.append([relogio[0], lobo, nome]))
	for i in 5400:
		if i % 600 == 300:
			_lycaon.desacelerar(0.3, 1.0) # a esquiva perfeita atrasa quem golpeou
		if i % 45 == 0:
			_nevoa.clone.congelar(0.06)
		await _base._avancar(1.0 / 60.0)
		relogio[0] += 1.0 / 60.0
	var menor := INF
	var vezes := {}
	var tipos := {"mordida": 0, "salto": 0, "sombras": 0}
	for i in golpes.size():
		tipos[golpes[i][2]] += 1
		vezes[golpes[i][1]] = vezes.get(golpes[i][1], 0) + 1
		if i > 0 and golpes[i][1] != golpes[i - 1][1]:
			menor = minf(menor, golpes[i][0] - golpes[i - 1][0])
	var resultado: bool = menor >= 0.8 and vezes.size() == 2 and vezes.values().min() >= 8
	# Quem espera a vez continua com o golpe que ia dar: a dupla não vive de sombras.
	resultado = resultado and tipos["mordida"] > tipos["sombras"] and tipos["salto"] >= golpes.size() * 0.1
	if OS.has_environment("MEDIR") or not resultado:
		print("menor intervalo ", menor, " golpes ", vezes.values(), " ", tipos)
	await _base._destruir()
	return resultado

func test_clone_some_quando_a_cacada_acaba() -> bool:
	var resultado := true
	for fim: String in ["fuga", "queda", "reconhecido"]:
		await _dupla_cacando()
		await _base._avancar(3.0)
		match fim:
			"fuga":
				await _base._entrar(Vector3(0.0, 0.0, -NevoaLycaon.RAIO - 1.0))
			"queda":
				_jogador.invulneravel = false
				_jogador.receber_golpe(99999, _nevoa.clone)
				await _base._avancar(0.1)
			"reconhecido":
				_nevoa.encontro.tempo = EncontroLycaon.DURACAO - 0.01
				await _base._avancar(0.1)
		if not _clone_sumiu() or _nevoa.estado == "cacando":
			print(fim, " deixou o clone ", _nevoa.clone.estado)
			resultado = false
		await _base._avancar(14.0)
		if not _clone_sumiu() or _lycaon.estado != "ausente":
			print(fim, ": depois, clone ", _nevoa.clone.estado, " lobo ", _lycaon.estado)
			resultado = false
		await _base._destruir()
	return resultado

## Acabar no meio da divisão, com e sem a cena, não traz o clone de volta; e a caçada seguinte começa com um só.
func test_acabar_no_meio_da_divisao() -> bool:
	var resultado := true
	for com_cena: bool in [true, false]:
		await _base._preparar()
		await _base._entrar()
		_jogador.invulneravel = true
		await _ate_dividir(com_cena)
		await _base._avancar(0.5)
		if com_cena:
			_jogador.estado = "caido"
		else:
			_jogador.global_position = Vector3(0.0, 0.0, -40.0)
		await _base._avancar(0.1)
		var acabou := _nevoa.estado in ["encerrado", "esperando"] and _clone_sumiu()
		await _base._avancar(5.0)
		acabou = acabou and _nevoa._divisao_apresentada != com_cena # interrompida, a cena volta na próxima
		acabou = acabou and _clone_sumiu() and _lycaon.estado == "ausente" and _base._arvore().root.get_camera_3d() == _jogador._camera
		await _base._entrar(Vector3(0.0, 0.0, -40.0))
		_jogador.curar_completamente()
		await _base._entrar()
		_jogador.invulneravel = true
		await _base._avancar(2.0)
		var recomecou := _nevoa.estado == "cacando" and _clone_sumiu() and _nevoa.encontro.tempo < 3.0
		await _ate_dividir()
		await _base._avancar(3.0)
		var dividiu := _nevoa.clone.visible and _nevoa.estado == "cacando"
		if not (acabou and recomecou and dividiu):
			print("cena ", com_cena, " acabou ", acabou, " recomeçou ", recomecou, " dividiu ", dividiu)
			resultado = false
		await _base._destruir()
	return resultado

## Trocar a partida (carregar, F4) no meio da dupla desmonta a cena sem deixar nada.
func test_trocar_de_cena_com_a_dupla() -> bool:
	await _dupla_cacando()
	var clone := _nevoa.clone
	await _base._destruir()
	return not is_instance_valid(clone) and _base._arvore().get_nodes_in_group("monstros").is_empty()

## A espada e a mira valem para a pata e o focinho, não só para o meio do corpo.
func test_espada_e_mira_alcancam_o_corpo() -> bool:
	await _base._preparar()
	await _base._entrar()
	_lycaon.assistir()
	_lycaon.global_position = _jogador.global_position + Vector3(0.0, 0.0, Lycaon.ALCANCE_DENTES + 1.5)
	_lycaon.rotation.y = PI
	_jogador._visual.basis = Basis.looking_at(Vector3.BACK)
	_jogador._pivot.rotation.y = PI
	var contador: int = _jogador._contador.total
	_jogador._frente_golpe = _jogador._visual.basis
	_jogador._tentar_acertar(Jogador.GOLPES["leve1"])
	var acertou: bool = _jogador._contador.total == contador + 1
	_lycaon.global_position.z += 9.0
	_lycaon._destino = _lycaon.global_position
	await _base._avancar(0.1)
	_jogador._travar_mira()
	var mirou := _jogador.alvo == _lycaon
	_lycaon.desaparecer()
	var largou := _jogador.alvo == null
	await _base._destruir()
	if not (acertou and mirou and largou):
		print("acertou ", acertou, " mirou ", mirou, " largou ", largou)
	return acertou and mirou and largou

## Pata apoiada fica parada no chão enquanto o corpo anda e gira ao mesmo tempo, em qualquer ritmo.
func test_pata_apoiada_nao_escorrega() -> bool:
	await _base._preparar()
	var corpo := _lycaon.corpo
	corpo.ir("neutra", 0.0)
	var resultado := true
	for caso: Array in [[4.2, 0.25, 1.0], [10.0, 0.0, 1.25]]: # m/s, rad/s, ritmo
		corpo.velocidade = Vector3(0.0, 0.0, caso[0])
		corpo.giro = caso[1]
		corpo.ritmo = caso[2]
		for i in 60:
			corpo._process(1.0 / 60.0)
		var apoiadas := 0
		var pior := 0.0
		for i in 240:
			var antes := _pisadas(corpo)
			corpo._process(1.0 / 60.0)
			var depois := _pisadas(corpo)
			for p in 4:
				if maxf(antes[p].y - corpo._descanso[p].y, depois[p].y - corpo._descanso[p].y) > 0.001:
					continue
				# O quanto andou no corpo, mais o quanto o corpo andou ali.
				var no_chao: Vector3 = (depois[p] - antes[p]) * Lycaon.ESCALA * 60.0 + corpo.velocidade + Vector3.UP.cross(antes[p] * Lycaon.ESCALA) * corpo.giro
				apoiadas += 1
				pior = maxf(pior, no_chao.length() / caso[0])
		if apoiadas <= 100 or pior > 0.15:
			print("apoiadas ", apoiadas, " pior deslize ", pior, " em ", caso)
			resultado = false
	await _base._destruir()
	return resultado

func _pisadas(corpo: CorpoLobo) -> Array:
	return CorpoLobo.PATAS.map(func(pata: Array) -> Vector3: return corpo._para_ossos.affine_inverse() * corpo._postura.alcancar[pata[0]][0])

## O herói de pé bate no máximo em 80% da perna dele, do chão à barriga: parado, rondando e armando a mordida.
func test_heroi_bate_no_maximo_em_80_por_cento_da_perna() -> bool:
	await _base._preparar()
	_lycaon.aparecer(Vector3(0.0, 0.0, 10.0))
	var heroi: float = (_jogador.get_node("CollisionShape3D").shape as CapsuleShape3D).height
	var resultado := Lycaon.ESCALA >= 3.0
	for pose: String in ["neutra", "espreita", "armar_mordida"]:
		_lycaon.corpo.ir(pose, 0.0)
		await _base._avancar(1.0)
		var perna: float = await _perna()
		if OS.has_environment("MEDIR") or heroi / perna > 0.8:
			print(pose, ": herói ", heroi, " perna ", perna, " proporção ", heroi / perna)
		resultado = resultado and perna < 10.0 and heroi / perna <= 0.8
	await _base._destruir()
	return resultado

## Do chão ao ponto mais baixo da barriga, entre as patas de trás e as da frente.
func _perna() -> float:
	var esqueleto := _lycaon.corpo._esqueleto
	var pontos: Array[Vector3] = []
	esqueleto.skeleton_updated.connect(func() -> void: pontos.assign(_pele(esqueleto)), CONNECT_ONE_SHOT) # só ali a pose está completa
	while pontos.is_empty():
		await _base._arvore().process_frame
	var perna := INF
	var atras: float = _lycaon.corpo._descanso[2].z * Lycaon.ESCALA
	var frente: float = _lycaon.corpo._descanso[0].z * Lycaon.ESCALA
	for i in range(0, pontos.size(), 3):
		for k in 3:
			var a := _lycaon.to_local(pontos[i + k])
			var b := _lycaon.to_local(pontos[i + (k + 1) % 3])
			if (a.x - 0.05) * (b.x - 0.05) < 0.0:
				var corte := a.lerp(b, (0.05 - a.x) / (b.x - a.x))
				if corte.z > atras and corte.z < frente + 0.5:
					perna = minf(perna, corte.y)
	return perna

## Vértices da malha com a pose aplicada, três a três, no mundo.
func _pele(esqueleto: Skeleton3D) -> Array[Vector3]:
	var pontos: Array[Vector3] = []
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if malha.skin == null:
			continue
		var ossos: Array[Transform3D] = []
		for i in malha.skin.get_bind_count():
			var osso := malha.skin.get_bind_bone(i)
			if osso < 0:
				osso = esqueleto.find_bone(malha.skin.get_bind_name(i))
			ossos.append(esqueleto.global_transform * esqueleto.get_bone_global_pose(osso) * malha.skin.get_bind_pose(i))
		for s in malha.mesh.get_surface_count():
			var v := malha.mesh.surface_get_arrays(s)
			var por := (v[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (v[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for i: int in v[Mesh.ARRAY_INDEX]:
				var ponto := Vector3.ZERO
				for o in por:
					ponto += ossos[v[Mesh.ARRAY_BONES][i * por + o]] * v[Mesh.ARRAY_VERTEX][i] * v[Mesh.ARRAY_WEIGHTS][i * por + o]
				pontos.append(ponto)
	return pontos
