extends RefCounted
## O que se vê dentro das casas: o rosto de quem conversa e a sala, sem a folha da porta na frente.

const TAPA_DEMAIS := 0.4 # da tela
const COLADO := 0.6

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Node3D:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	await _tique(5)
	return mundo

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _tique(quantos: int) -> void:
	for i in quantos:
		await _arvore().physics_frame

## De qualquer lado que o herói chegue, o rosto de quem não sai do lugar fica virado para a câmera da conversa.
func test_rosto_aparece_na_conversa_de_quem_esta_sentado() -> bool:
	var mundo := await _preparar_mundo()
	var jogador: Jogador = _arvore().get_first_node_in_group("jogador")
	jogador.process_mode = Node.PROCESS_MODE_DISABLED
	mundo.get_node("Firstia").set_process(false) # com o herói atrás da parede, desligaria quem está dentro
	var tudo := true
	var quantos := 0
	for morador: Morador in mundo.get_node("Moradores").get_children():
		if morador._espera() not in ["sentado", "consertando"]:
			continue
		quantos += 1
		morador.visible = true
		morador.process_mode = Node.PROCESS_MODE_INHERIT
		var esqueleto := morador._olhar.get_skeleton()
		var cabeca := esqueleto.find_bone("J_Bip_C_Head")
		for lado in 8:
			jogador.global_position = morador.global_position + Vector3(1.3, 0.05, 0.0).rotated(Vector3.UP, TAU * lado / 8.0)
			await _tique(1)
			while morador._jogador == null: # no primeiro quadro dele, o morador acha o herói e mira nele; só depois vale a câmera
				await _arvore().process_frame
			var tela := Conversa.abrir(morador)
			for i in 3:
				morador._process(1.0)
				morador._anim.advance(0.5)
			var pose := [Transform3D.IDENTITY] # o giro dos ossos só vale durante o sinal
			var ler := func() -> void: pose[0] = esqueleto.global_transform * esqueleto.get_bone_global_pose(cabeca)
			esqueleto.skeleton_updated.connect(ler)
			await _arvore().process_frame
			await _arvore().process_frame
			esqueleto.skeleton_updated.disconnect(ler)
			var ate_camera: Vector3 = _arvore().root.get_camera_3d().global_position - pose[0].origin
			var graus := rad_to_deg((-pose[0].basis.z).angle_to(ate_camera))
			if graus > 45.0 or ate_camera.length() < 1.2:
				print("    %s, herói a %d graus: rosto a %.0f graus da câmera, a %.1f m" % [morador.dados.nome, lado * 45, graus, ate_camera.length()])
				tudo = false
			tela.fechar()
			await _arvore().process_frame
	await _destruir(mundo)
	return tudo and quantos == 6

## A folha aberta não tem colisão, e a câmera encosta nela: colada, some em vez de tapar a sala.
func test_porta_aberta_nao_tapa_a_camera() -> bool:
	var mundo := await _preparar_mundo()
	mundo.get_node("Moradores").free()
	var jogador: Jogador = _arvore().get_first_node_in_group("jogador")
	var tudo := true
	var some := 0
	for porta: Porta in mundo.get_node("Firstia").find_children("*", "Porta", true, false):
		for onde: Vector3 in [Vector3(0.0, 0.05, -1.2), Vector3(0.4, 0.05, -1.8)]:
			jogador.teletransportar(porta.global_transform * onde)
			await _tique(4)
			porta._giro.kill()
			porta._folha.rotation.y = deg_to_rad(Porta.ANGULO_ABERTO)
			for giro in 8:
				jogador._pivot.rotation = Vector3(deg_to_rad(-12.0), TAU * giro / 8.0, 0.0)
				await _tique(2)
				porta._process(1.0)
				some += int(not porta._folha.get_child(0).visible)
				var parte := _parte_tapada(jogador._camera, porta)
				if parte > TAPA_DEMAIS:
					print("    porta em %s, giro %d: a folha tapa %.0f%% da tela" % [porta.global_position, giro * 45, parte * 100.0])
					tudo = false
		jogador.teletransportar(porta.global_transform * Vector3(0.5, 0.05, 30.0))
		await _arvore().create_timer(Porta.DURACAO + 0.1).timeout
		var sumida := func() -> bool: return porta.aberta or porta._folha.get_children().any(func(malha: MeshInstance3D) -> bool: return not malha.visible or malha.transparency > 0.0)
		for i in 120: # com a máquina cheia, os quadros atrasam em relação ao relógio
			if sumida.call():
				await _arvore().process_frame
		if sumida.call():
			print("    porta em %s: fechou e continuou sumida" % porta.global_position)
			tudo = false
	await _destruir(mundo)
	return tudo and some > 20

## As folhas do portão da cidade ficam abertas, ao lado da Estalagem: a câmera para nelas em vez de entrar.
func test_portao_da_cidade_nao_tapa_a_camera() -> bool:
	var mundo := await _preparar_mundo()
	mundo.get_node("Moradores").free()
	var jogador: Jogador = _arvore().get_first_node_in_group("jogador")
	var tudo := true
	var espaco := mundo.get_world_3d().direct_space_state
	for lado: float in [-1.0, 1.0]:
		var toque := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.5, 36.5), Vector3(lado * 3.5, 1.5, 36.5), 1))
		if toque.is_empty():
			print("    a folha do lado %d não é sólida" % lado)
			tudo = false
	var folha := AABB(Vector3(2.75, 0.0, 35.5), Vector3(0.15, 5.5, 2.85))
	for vista: Array in [[5, 34, 14], [4, 33, 15], [4, 34, 15], [0, 33, 2]]: # x, z e giro em 16 avos de volta
		jogador.teletransportar(Vector3(vista[0], 0.05, vista[1]))
		jogador._pivot.rotation = Vector3(deg_to_rad(-12.0), TAU * vista[2] / 16.0, 0.0)
		await _tique(4)
		if folha.grow(0.2).has_point(jogador._camera.global_position) or folha.intersects_segment(jogador._pivot.global_position, jogador._camera.global_position) != null:
			print("    de %s a câmera entra na folha do portão" % [vista])
			tudo = false
	await _destruir(mundo)
	return tudo

## Fração da tela coberta pela folha a menos de COLADO metros da câmera.
func _parte_tapada(camera: Camera3D, porta: Porta) -> float:
	var tapados := 0
	var tela := camera.get_viewport().get_visible_rect().size
	for i in 144:
		var raio := camera.project_ray_normal(Vector2((i % 16 + 0.5) / 16.0, (i / 16 + 0.5) / 9.0) * tela)
		for malha: MeshInstance3D in porta._folha.get_children():
			if not malha.visible:
				continue
			var volta := malha.global_transform.affine_inverse()
			var toque := _malha_de(malha.mesh).intersect_ray(volta * camera.global_position, (volta.basis * raio).normalized())
			if not toque.is_empty() and (malha.global_transform * toque.position).distance_to(camera.global_position) < COLADO:
				tapados += 1
				break
	return tapados / 144.0

var _malhas := {}

func _malha_de(malha: Mesh) -> TriangleMesh:
	if not _malhas.has(malha):
		_malhas[malha] = malha.generate_triangle_mesh()
	return _malhas[malha]
