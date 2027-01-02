extends RefCounted
## Entra por toda porta de rua de Firstia e vai até o meio da sala. Separado de test_interiores.gd pelo tempo.

# test_secondil_casas.gd reaproveita este teste com os dados da outra cidade.
var cena_da_regiao := "res://mundo/mundo.tscn"
var arquivo := Firstia.DADOS
var total_de_portas := 33

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load(cena_da_regiao).instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	for i in 5:
		await _arvore().physics_frame
	return {"mundo": mundo, "jogador": _arvore().get_first_node_in_group("jogador")}

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _predios() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(arquivo))["predios"]

## x de cada porta da fachada, em coordenadas do prédio.
func _portas(ficha: Dictionary) -> Array[float]:
	var portas: Array[float] = []
	if ficha.has("frente"):
		var desenho: String = ficha["frente"][0]
		for i in desenho.length():
			if desenho[i] == "p":
				portas.append(-ficha["larg"] / 2.0 + 1.0 + i * 2.0)
		if desenho.begins_with("a"):
			portas.append(-1.0) # forja: fachada toda em arcos, entra pelo do meio
	if portas.is_empty():
		portas.append(Construtor.x_da_porta(ficha))
	return portas

func test_entra_andando_por_toda_porta_de_rua_ate_o_meio_da_sala() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.invulneravel = true
	var tudo := true
	var portas := 0
	for ficha: Dictionary in _predios():
		if not ficha.get("aberto", false):
			continue
		var casa := Construtor.lugar(ficha)
		for x in _portas(ficha):
			portas += 1
			jogador.global_position = casa * Vector3(x, 0.0, ficha["comp"] / 2.0 + 1.9)
			jogador.velocity = Vector3.ZERO
			(jogador.find_child("CameraPivot", true, false) as Node3D).rotation = Vector3(0.0, deg_to_rad(ficha.get("giro", 0.0)), 0.0)
			Input.action_press("frente")
			Input.action_press("correr")
			var onde := Vector3.ONE * 99.0
			for i in 360:
				await _arvore().physics_frame
				onde = casa.affine_inverse() * jogador.global_position
				if onde.z < 0.3:
					break
			Input.action_release("frente")
			Input.action_release("correr")
			var piso: float = ficha.get("base", 0.0)
			if onde.z >= 0.3 or absf(onde.x) > ficha["larg"] / 2.0 or absf(onde.y - piso) > 0.25:
				var batida := jogador.get_last_slide_collision()
				print("    %s, porta em x = %.1f: parou em %s, contra %s" % [ficha["nome"], x, onde, batida.get_collider() if batida else null])
				tudo = false
	await _destruir(cena["mundo"])
	return tudo and portas == total_de_portas
