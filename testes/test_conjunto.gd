extends RefCounted
# Arma, corpo e armadura juntos.

const ARMAS := ["espada", "laminas", "espada_longa", "machado", "lanca", "arco", "cajado", "punhos"]
const ABERTOS := ["couro", "manto", "malha"] # elmos que mostram a franja


class Erros extends Logger:
	var vistos := []

	func _log_error(_funcao: String, _arquivo: String, _linha: int, codigo: String, _motivo: String, _editor: bool, _tipo: int, _pilhas: Array[ScriptBacktrace]) -> void:
		vistos.append(codigo)


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _pessoa(corpo: String, mais: Dictionary = {}, arma: String = "espada") -> Dictionary:
	var p := {"nome": "Ana", "raca": "humano", "arma": arma, "aparencia": {"corpo": corpo}}
	p.aparencia.merge(mais, true)
	p.aparencia = AparenciaHeroi.completa(p)
	return p


func _conjunto(nome: String) -> Dictionary:
	var e := Armadura.vazia()
	for lugar in Armadura.LUGARES:
		e[lugar] = "%s_%s" % [nome, lugar]
	return e


func _peca(heroi: Node3D, id: String) -> MeshInstance3D:
	for m: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
		if m.get_meta("armadura", "") == id:
			return m
	return null


func _rente(m: MeshInstance3D) -> float:
	var valor: Variant = (m.get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("rente")
	return valor if valor != null else 0.0


## Herói na arena, com a partida pronta em Jogo.partida.
func _entrar(personagem: Dictionary, equipadas: Dictionary = Armadura.vazia()) -> Array:
	Jogo.nova(0)
	Jogo.partida.personagem = personagem
	Jogo.partida.armaduras = equipadas
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	await _arvore().process_frame
	return [arena, _arvore().get_first_node_in_group("jogador")]


func _sair(arena: Node3D) -> void:
	arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame
	Jogo.partida = null


## O casaco do Manto e a capa das Placas pendem dos ossos de pano, e a dobra é medida pelo que eles descem.
func test_pano_da_armadura_segue_os_ossos_de_pano() -> bool:
	await _arvore().process_frame
	var ok := true
	for corpo in ["homem", "mulher"]:
		var p := _pessoa(corpo, {"cima": "camisa", "baixo": "justa", "extra": ""})
		var heroi := AparenciaHeroi.corpo(p)
		_arvore().root.add_child(heroi)
		var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
		var panos: Panos = esqueleto.find_children("*", "Panos", false, false)[0]
		for nome in ["manto", "placas"]:
			Armadura.vestir(heroi, p, _conjunto(nome))
			var peca := _peca(heroi, nome + "_tronco")
			var dados := peca.mesh.surface_get_arrays(0)
			var no_pano := 0.0
			for i in dados[Mesh.ARRAY_BONES].size():
				if "_PanoAtras" in peca.skin.get_bind_name(dados[Mesh.ARRAY_BONES][i]):
					no_pano += dados[Mesh.ARRAY_WEIGHTS][i]
			panos._medir(esqueleto)
			if no_pano < 50.0 or peca.get_meta(Panos.VALE_POR, "") == "" or (nome == "manto" and panos._barra < 0.2):
				print("  ", nome, " em ", corpo, ": peso no pano ", no_pano, ", barra ", panos._barra)
				ok = false
		heroi.free()
	return ok


## O herói da 0.2.0 não tem ossos de pano: nele, a peça se prende às pernas e nenhuma ligação fica solta.
func test_armadura_no_heroi_antigo_nao_pede_osso_que_falta() -> bool:
	var heroi := AparenciaHeroi.corpo({})
	var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
	var ok := true
	for nome: String in Armadura.DADOS.conjuntos:
		Armadura.vestir(heroi, {}, _conjunto(nome))
		for lugar in Armadura.LUGARES:
			var pele := _peca(heroi, "%s_%s" % [nome, lugar]).skin
			for i in pele.get_bind_count():
				if esqueleto.find_bone(pele.get_bind_name(i)) < 0:
					print("  sem osso: ", nome, " ", lugar, " ", pele.get_bind_name(i))
					ok = false
	heroi.free()
	return ok


## Caído, o pano comprido fica estendido no chão, e o forro branco por cima da saia.
func test_pano_comprido_se_deita_no_chao() -> bool:
	var p := _pessoa("mulher", {"cima": "vestido", "extra": "capa"})
	var heroi := AparenciaHeroi.corpo(p)
	var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
	var saia: float = 0.0
	var forro: float = 0.0
	for m: MeshInstance3D in esqueleto.find_children("cima_vestido*", "MeshInstance3D", false, false):
		if "__linho" in m.name:
			forro = _rente(m)
		else:
			saia = maxf(saia, _rente(m))
	var ok := saia > 0.0 and forro > saia
	for nome in ["manto", "placas"]:
		Armadura.vestir(heroi, p, _conjunto(nome))
		ok = ok and _rente(_peca(heroi, nome + "_tronco")) > 0.0
	heroi.free()
	return ok


## Peça solta antes de aparecer, como ao passar depressa pelas opções da criação, não deixa o motor procurar o
## material que já foi embora ("Parameter material is null").
func test_descartar_antes_do_primeiro_quadro_nao_da_erro() -> bool:
	await _arvore().process_frame
	var erros := Erros.new()
	OS.add_logger(erros)
	var caixa := BoxMesh.new() # partilhada, como a dos modelos
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = caixa
		Aparencia.aplicar(m)
		_arvore().root.add_child(m)
		Aparencia.descartar(m)
		await _arvore().process_frame
	await _arvore().process_frame
	OS.remove_logger(erros)
	if not erros.vistos.is_empty():
		print("  erros: ", erros.vistos.size(), " ", erros.vistos[0])
	return erros.vistos.is_empty()


## O elmo corta o cabelo na altura da testa nos dois corpos: na mulher, mais baixa, ele cortava a franja no meio.
func test_franja_chega_ate_o_elmo_nos_dois_corpos() -> bool:
	var ok := true
	for corpo in ["homem", "mulher"]:
		for nome: String in ABERTOS:
			var p := _pessoa(corpo, {"penteado": ""})
			var heroi := AparenciaHeroi.corpo(p)
			Armadura.vestir(heroi, p, _conjunto(nome))
			var alto := -INF
			for m: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
				if not m.visible or m.skin == null or not m.has_meta(Armadura.INTEIRA):
					continue
				for s in m.mesh.get_surface_count():
					var material := m.mesh.surface_get_material(s)
					if material == null or not "hair" in material.resource_name.to_lower():
						continue
					var dados := m.mesh.surface_get_arrays(s)
					for i in m.skin.get_bind_count():
						if m.skin.get_bind_name(i) == &"J_Bip_C_Head":
							for v: int in dados[Mesh.ARRAY_INDEX]:
								if v > 0:
									alto = maxf(alto, (m.skin.get_bind_pose(i) * dados[Mesh.ARRAY_VERTEX][v]).y)
			var testa: float = Armadura.DADOS.conjuntos[nome].elmo.testa
			if alto < testa - 0.005:
				print("  ", nome, " em ", corpo, ": franja até ", alto, ", testa em ", testa)
				ok = false
			heroi.free()
	return ok


## No salto do arco os pés sobem para debaixo do corpo: o pano de trás abre em vez de ser furado por eles.
func test_pano_abre_para_o_pe_recolhido_no_salto() -> bool:
	await _arvore().process_frame
	var p := _pessoa("homem", {"extra": "capa"})
	var heroi := TelaInventario.heroi_de_vitrine(p, 1)
	_arvore().root.add_child(heroi)
	var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
	var panos: Panos = esqueleto.find_children("*", "Panos", false, false)[0]
	var tocador: AnimationPlayer = heroi.find_children("*", "AnimationPlayer", false, false)[0]
	tocador.play("NinjaJump_Idle_Loop")
	tocador.seek(0.1, true)
	esqueleto.advance(0.1)
	await esqueleto.skeleton_updated
	var abriu: float = maxf(panos._angulos.L_PanoAtras.x, panos._angulos.R_PanoAtras.x)
	await _arvore().process_frame
	heroi.free()
	return abriu > 0.25


## A arma escolhida na criação está na mão assim que o mundo abre, sem nada gravado.
func test_arma_da_criacao_ja_nasce_na_mao() -> bool:
	var ok := true
	for arma: String in ARMAS:
		var cena := await _entrar(_pessoa("mulher", {}, arma))
		var jogador: Jogador = cena[1]
		if jogador._arma != arma or jogador._pecas.is_empty() or not jogador._pecas.all(func(e: Espada) -> bool: return e.is_visible_in_tree()):
			print("  na mão: ", jogador._arma, ", escolhida: ", arma)
			ok = false
		await _sair(cena[0])
	return ok


func _como_na_ficha(jogador: Jogador) -> bool:
	var v := Distribuidor.valores(Jogo.partida, Jogo.partida.pontos)
	var iguais: bool = jogador.vida_maxima == int(v.vida) and absf(jogador.calcular_dano(10.0) - v.dano * 10.0) <= 6.0 \
		and is_equal_approx(jogador._fator_do_passo() * 100.0, v.velocidade)
	if not iguais:
		print("  ficha ", v, "; jogo: vida ", jogador.vida_maxima, ", dano x10 ", jogador.calcular_dano(10.0), ", passo ", jogador._fator_do_passo())
	return iguais


## Vida, dano e velocidade da ficha são os do herói no jogo: ao entrar, ao confirmar pontos e ao devolvê-los na pousada.
func test_ficha_e_jogo_com_os_mesmos_numeros() -> bool:
	var ok := true
	for caso: Array in [["cavaleiro", "guardiao", "espada", "placas"], ["mago", "sabio", "cajado", "manto"], ["guerreiro", "barbaro", "machado", ""]]:
		var p := _pessoa("homem", {}, caso[2])
		p.merge({"classe": caso[0], "subclasse": caso[1], "origem": "gente_comum"})
		var cena := await _entrar(p, _conjunto(caso[3]) if caso[3] else Armadura.vazia())
		var jogador: Jogador = cena[1]
		Jogo.partida.progressao.nivel = 9
		Jogo.partida.inventario.ouro = 1000
		jogador.atualizar_atributos()
		ok = ok and _como_na_ficha(jogador)
		var antes := jogador.vida_maxima
		var tela: TelaFicha = Tela.abrir_cena("res://interface/ficha.tscn")
		for id in ["vida", "agilidade", "forca"]:
			tela._distribuidor.definir(id, 5)
		tela._ao_confirmar()
		ok = ok and jogador.vida_maxima > antes and _como_na_ficha(jogador)
		tela.fechar()
		ok = ok and Pousada.devolver_pontos() == "" and jogador.vida_maxima == antes and _como_na_ficha(jogador)
		await _sair(cena[0])
	return ok


## Quem cai numa ladeira fica deitado nela: na horizontal, a cabeça boiava e os pés entravam na terra.
func test_caido_acompanha_a_ladeira() -> bool:
	var cena := await _entrar(_pessoa("homem"))
	var jogador: Jogador = cena[1]
	var rampa := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	(forma.shape as BoxShape3D).size = Vector3(20, 1, 20)
	rampa.add_child(forma)
	rampa.position = Vector3(0, 60, 0)
	rampa.rotation.x = deg_to_rad(25.0)
	cena[0].add_child(rampa)
	jogador.teletransportar(Vector3(0, 60.8, 0))
	for i in 30:
		await _arvore().physics_frame
	jogador.receber_golpe(999999, jogador)
	var caiu := jogador.estado == "caido"
	for i in 200:
		jogador._girar_corpo(0.02)
	var inclinado := jogador._esqueleto.global_basis.y.normalized().angle_to(rampa.global_basis.y)
	jogador.estado = "livre"
	for i in 200:
		jogador._girar_corpo(0.02)
	var de_pe := jogador._esqueleto.global_basis.y.normalized().angle_to(Vector3.UP)
	await _sair(cena[0])
	print("  caído a ", rad_to_deg(inclinado), " graus da ladeira; de pé a ", rad_to_deg(de_pe))
	return caiu and inclinado < 0.03 and de_pe < 0.03
