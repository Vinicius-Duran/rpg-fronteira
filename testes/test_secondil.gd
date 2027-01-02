extends RefCounted
## Secondil por fora: postos e rotas livres, prédios que não se atravessam, paliçada sem vão e as ruas que
## sobem os três patamares. Usa as provas de test_firstia.gd que valem para qualquer cidade.

const Alvorada := preload("res://testes/test_alvorada.gd")


func _cidade() -> RefCounted:
	var t: RefCounted = load("res://testes/test_firstia.gd").new()
	t.cena_da_regiao = "res://mundo/regioes/alvorada.tscn"
	t.cidade = "Secondil"
	t.arquivo = Secondil.DADOS
	t.pousada = "Chegadas/pousada_secondil"
	t.na_rua = 5
	t.separacao = 1.0 # Astrid e Arne dividem uma mesa, um de cada lado
	t.passantes = 4
	t.longe = Vector3(0.0, 9.0, -100.0)
	return t


func test_postos_livres_e_separados() -> bool:
	return await _cidade().test_postos_livres_e_separados()


func test_rotas_dos_passantes_livres_e_fechadas() -> bool:
	return await _cidade().test_rotas_dos_passantes_livres_e_fechadas()


func test_predios_nao_se_atravessam() -> bool:
	var t := _cidade()
	var dados: Dictionary = t._dados()
	var muro := PackedVector2Array()
	for p: Array in dados["palicada"]:
		muro.append(Vector2(p[0], p[1]))
	var tudo := true
	var areas := []
	for ficha: Dictionary in dados["predios"]:
		for area: Rect2 in t._areas(ficha, true):
			for canto: Vector2 in [area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
				if not Geometry2D.is_point_in_polygon(canto, muro):
					print("    %s sai da paliçada" % ficha["nome"])
					tudo = false
			for outra: Array in areas:
				if outra[0] != ficha["nome"] and area.intersects(outra[1]):
					print("    %s atravessa %s" % [ficha["nome"], outra[0]])
					tudo = false
			areas.append([ficha["nome"], area])
	return tudo and dados["predios"].size() >= 20


## De dentro para fora, a cada meio metro do contorno e em três alturas: só o portão deixa passar.
func test_palicada_sem_vao() -> bool:
	var t := _cidade()
	var cena: Dictionary = await t._preparar_mundo()
	var espaco: PhysicsDirectSpaceState3D = cena["mundo"].get_world_3d().direct_space_state
	var pontos: Array = t._dados()["palicada"]
	var vaos := 0
	var portao := 0
	for i in pontos.size():
		var a := Vector2(pontos[i][0], pontos[i][1])
		var b := Vector2(pontos[(i + 1) % pontos.size()][0], pontos[(i + 1) % pontos.size()][1])
		var fora := (b - a).normalized().orthogonal()
		if fora.dot((a + b) / 2.0 - Vector2(0, 428)) < 0.0:
			fora = -fora
		for k in int(a.distance_to(b) / 0.5):
			var p := a.lerp(b, (k + 0.5) * 0.5 / a.distance_to(b))
			for altura: float in [0.5, 2.5, 7.8]:
				var y := Secondil.chao(p) + altura
				var de := Vector3(p.x - fora.x * 2.5, y, p.y - fora.y * 2.5)
				var ate := Vector3(p.x + fora.x * 2.5, y, p.y + fora.y * 2.5)
				if espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, Mundo.CAMADA_MURO_INVISIVEL | 1)).is_empty():
					if i == pontos.size() - 1 and absf(p.x) < Secondil.MEIO_PORTAO:
						portao += 1
					else:
						vaos += 1
						print("    vão em %s, a %.1f m do chão" % [p, altura])
	await t._destruir(cena["mundo"])
	return vaos == 0 and portao >= 12


## Da praça a cada porta aberta e a cada ponto das ruas de cima e de baixo, correndo como quem joga.
func test_ruas_levam_a_toda_parte() -> bool:
	var t: RefCounted = Alvorada.caminhada()
	var cena: Dictionary = await t._preparar_mundo()
	cena["mundo"].get_node("Moradores").queue_free()
	var jogador: Jogador = cena["jogador"]
	var voltas := [
		[Vector2(0, 380), Vector2(0, 394.3), Vector2(-29, 394.3), Vector2(-45, 394.3)], # curtume
		[Vector2(0, 394.3), Vector2(29, 394.3), Vector2(39, 394.3)],
		[Vector2(0, 394.3), Vector2(0, 421), Vector2(-7, 428.5), Vector2(-23, 428.5), Vector2(-44, 429)], # pousada
		[Vector2(7, 428.5), Vector2(20, 430), Vector2(44, 430)],
		[Vector2(0, 436), Vector2(0, 458), Vector2(-25, 459), Vector2(25, 459)], # posto da guilda
	]
	var ok := true
	for volta: Array in voltas:
		jogador.global_position = t._no_chao(volta[0].x, volta[0].y)
		jogador.velocity = Vector3.ZERO
		await jogador.get_tree().physics_frame
		var pontos := PackedVector3Array()
		for p: Vector2 in volta:
			pontos.append(t._no_chao(p.x, p.y))
		ok = await t._percorrer(jogador, pontos, 1.0) == "" and ok
	await t._destruir(cena["mundo"])
	return ok
