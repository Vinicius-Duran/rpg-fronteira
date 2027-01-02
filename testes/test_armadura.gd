extends RefCounted

const HABILIDADES := "res://dados/habilidades.json"


func _equipar(conjunto: String) -> Dictionary:
	var e := Armadura.vazia()
	for lugar in Armadura.LUGARES:
		e[lugar] = "%s_%s" % [conjunto, lugar]
	return e


func _partida() -> Partida:
	return Partida.new(JSON.parse_string(FileAccess.get_file_as_string(HABILIDADES)), [])


func _heroi(caminho: String = "res://modelos/personagens/heroi.glb") -> Node3D:
	var heroi: Node3D = load(caminho).instantiate()
	for malha: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
	return heroi


func _malhas(modelo: Node3D) -> Dictionary:
	var m := {}
	for malha: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		m[malha] = malha.mesh
	return m


func _pecas_no_corpo(modelo: Node3D) -> Array:
	var ids := []
	for malha: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		if malha.has_meta("armadura"):
			ids.append(malha.get_meta("armadura"))
	return ids


func test_cada_conjunto_tem_quatro_pecas_com_modelo_nos_dois_corpos_e_icone() -> bool:
	var ok: bool = Armadura.DADOS.conjuntos.size() >= 4 and Armadura.DADOS.pecas.size() == Armadura.DADOS.conjuntos.size() * 4
	for conjunto: String in Armadura.DADOS.conjuntos:
		for corpo in ["homem", "mulher"]:
			var cena: Node3D = load(Armadura.PASTA + "%s_%s.glb" % [conjunto, corpo]).instantiate()
			for lugar in Armadura.LUGARES:
				ok = ok and cena.find_child(lugar, true, false) is MeshInstance3D
			cena.free()
		for lugar in Armadura.LUGARES:
			var id := "%s_%s" % [conjunto, lugar]
			ok = ok and Armadura.peca(id).lugar == lugar and Casa.icone_de(id) != null and ResourceLoader.exists(Armadura.PASTA + id + ".png")
	return ok


func test_defesa_reduz_sem_anular() -> bool:
	var placas := _equipar("placas")
	return Armadura.reduzir(34, Armadura.vazia()) == 34 and Armadura.reduzir(34, placas) == 23 \
		and Armadura.reduzir(34, placas, 1.18) == 19 and is_equal_approx(Armadura.defesa(placas), 1.5) and Armadura.defesa(Armadura.vazia()) == 1.0 \
		and Armadura.reduzir(1, placas) == 1 and Armadura.reduzir(0, placas) == 0


## O melhor conjunto, no nível máximo, não pode passar de doze golpes do Rei nem de oito de Lycaon.
func test_chefes_continuam_perigosos() -> bool:
	var vida := float(Progressao.vida_max(10))
	for conjunto: String in Armadura.DADOS.conjuntos:
		var e := _equipar(conjunto)
		if ceili(vida / Armadura.reduzir(34, e)) > 12 or ceili(vida / Armadura.reduzir(45, e)) > 8:
			return false
	return true


func test_conjunto_de_nivel_maior_defende_mais_e_custa_mais() -> bool:
	var por_nivel := []
	for conjunto: String in Armadura.DADOS.conjuntos:
		var preco := 0
		for lugar in Armadura.LUGARES:
			preco += int(Armadura.peca("%s_%s" % [conjunto, lugar]).preco)
		por_nivel.append([int(Armadura.DADOS.conjuntos[conjunto].nivel), Armadura.pontos(_equipar(conjunto)), preco])
	por_nivel.sort()
	for i in range(1, por_nivel.size()):
		if por_nivel[i][1] <= por_nivel[i - 1][1] or por_nivel[i][2] <= por_nivel[i - 1][2]:
			return false
	return Armadura.velocidade(_equipar("placas")) < 1.0 and Armadura.velocidade(_equipar("couro")) == 1.0


func test_vestir_e_tirar_devolve_o_corpo_como_era() -> bool:
	var ok := true
	for caminho in ["res://modelos/personagens/heroi.glb", "res://modelos/moradores/corpo_longa.glb"]:
		var heroi := _heroi(caminho)
		var antes := _malhas(heroi)
		var pessoa := {"aparencia": {"corpo": "mulher" if "longa" in caminho else "homem"}}
		Armadura.vestir(heroi, pessoa, _equipar("placas"))
		var vestido := _pecas_no_corpo(heroi)
		var cortou := false
		for malha: MeshInstance3D in antes:
			cortou = cortou or malha.mesh != antes[malha]
		Armadura.vestir(heroi, {}, Armadura.vazia())
		ok = ok and vestido.size() == 4 and cortou and _malhas(heroi) == antes
		heroi.free()
	return ok


func test_elmo_escondido_nao_aparece_mas_defende() -> bool:
	var e := _equipar("malha")
	var inteira := Armadura.defesa(e)
	e.esconder_elmo = true
	var heroi := _heroi()
	Armadura.vestir(heroi, {}, e)
	var ids := _pecas_no_corpo(heroi)
	heroi.free()
	return ids.size() == 3 and not "malha_cabeca" in ids and Armadura.defesa(e) == inteira


## A arma está presa na mão, não na cabeça: nenhuma peça pode comê-la.
func test_armadura_nao_corta_a_arma() -> bool:
	var ok := true
	for arma: String in Personagem.DADOS.armas:
		var heroi := _heroi()
		var peca := Jogador.montar_arma(heroi, arma, 2)
		var antes := _malhas(peca)
		Armadura.vestir(heroi, {}, _equipar("placas"))
		if antes.is_empty() or _malhas(peca) != antes:
			print("  falhou: ", arma)
			ok = false
		heroi.free()
	return ok


## As malhas recortadas não se acumulam a cada arma e peça experimentada: ficam as últimas 40.
func test_recortes_guardados_tem_limite() -> bool:
	var heroi := _heroi()
	var maior := 0
	for volta in 4:
		for conjunto: String in Armadura.DADOS.conjuntos:
			for lugar in Armadura.LUGARES:
				var e := Armadura.vazia()
				e[lugar] = "%s_%s" % [conjunto, lugar]
				Jogador.montar_arma(heroi, "machado", volta % 3 + 1)
				Armadura.vestir(heroi, {}, e)
				maior = maxi(maior, Armadura._recortes.size())
	var em_uso := 0
	for malha: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
		if malha.has_meta(Armadura.INTEIRA):
			em_uso += int(malha.mesh in Armadura._recortes.values())
	heroi.free()
	return maior == 40 and em_uso > 0


func test_save_vai_e_volta_e_o_antigo_abre_sem_armadura() -> bool:
	var a := _partida()
	a.inventario.itens = {"couro_tronco": 1, "malha_cabeca": 1}
	a.armaduras.tronco = "couro_tronco"
	a.armaduras.cabeca = "malha_cabeca"
	a.armaduras.esconder_elmo = true
	var b := _partida()
	b.importar(JSON.parse_string(JSON.stringify(a.exportar())))
	var antiga := _partida()
	antiga.importar({"nivel": 5, "ouro": 40, "espada": 2})
	return b.armaduras == a.armaduras and antiga.armaduras == Armadura.vazia() and antiga.inventario.ouro == 40


func test_save_recusa_peca_errada() -> bool:
	var p := _partida()
	p.importar({"itens": {"couro_tronco": 1, "placas_pernas": 1}, "armaduras": {"cabeca": "couro_tronco", "tronco": "nada", "bracos": "couro_bracos", "pernas": "placas_pernas"}})
	return p.armaduras == {"cabeca": "", "tronco": "", "bracos": "", "pernas": "placas_pernas", "esconder_elmo": false}


func test_comprar_exige_nivel_e_ouro_e_veste_o_lugar_vazio() -> bool:
	Jogo.nova(0)
	var p := Jogo.partida
	p.inventario.ouro = 1000
	var cedo := Armadura.motivo_compra("placas_tronco")
	var ok := cedo == "nivel_baixo" and not Armadura.comprar("placas_tronco") and p.inventario.ouro == 1000
	p.progressao.nivel = 7
	ok = ok and Armadura.comprar("couro_tronco") and p.armaduras.tronco == "couro_tronco"
	ok = ok and Armadura.comprar("placas_tronco") and p.armaduras.tronco == "couro_tronco"
	ok = ok and p.inventario.ouro == 1000 - int(Armadura.peca("couro_tronco").preco) - int(Armadura.peca("placas_tronco").preco)
	ok = ok and Armadura.motivo_compra("placas_tronco") == "ja_tem"
	Armadura.alternar("placas_tronco")
	ok = ok and p.armaduras.tronco == "placas_tronco"
	Armadura.alternar("placas_tronco")
	Armadura.alternar("malha_tronco") # não comprou
	ok = ok and p.armaduras.tronco == ""
	p.inventario.ouro = 1
	ok = ok and Armadura.motivo_compra("couro_cabeca") == "sem_ouro"
	Jogo.partida = null
	return ok


func test_jogador_veste_na_compra_e_sofre_menos() -> bool:
	var arvore := Engine.get_main_loop() as SceneTree
	await arvore.process_frame
	Jogo.nova(0)
	Jogo.partida.progressao.nivel = 7
	Jogo.partida.inventario.ouro = 1000
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	arvore.root.add_child(jogador)
	var nu := _pecas_no_corpo(jogador).size()
	Armadura.comprar("placas_tronco")
	var ok := nu == 0 and _pecas_no_corpo(jogador) == ["placas_tronco"]
	var antes := jogador.vida
	jogador.receber_golpe(34, null)
	ok = ok and antes - jogador.vida == Armadura.reduzir(34, Jogo.partida.armaduras) and antes - jogador.vida < 34
	jogador.free()
	Jogo.partida = null
	return ok


func test_inventario_veste_compara_e_esconde_o_elmo() -> bool:
	await (Engine.get_main_loop() as SceneTree).process_frame
	Jogo.nova(0)
	for id in ["couro_tronco", "placas_tronco", "couro_cabeca"]:
		Jogo.partida.inventario.itens[id] = 1
	Jogo.partida.armaduras.tronco = "couro_tronco"
	Jogo.partida.armaduras.cabeca = "couro_cabeca"
	var tela: TelaInventario = Tela.abrir_cena("res://interface/inventario.tscn")
	tela._mostrar("placas_tronco")
	var ok := tela._diferenca.text == "+15" and (tela._lugares.tronco as Casa).id == "couro_tronco"
	tela._alternar("placas_tronco")
	ok = ok and tela._diferenca.text == Conversa.TEXTOS.armaduras.em_uso and tela._defesa.text == "22" and "placas_tronco" in _pecas_no_corpo(tela._heroi)
	tela._alternar_elmo()
	ok = ok and not "couro_cabeca" in _pecas_no_corpo(tela._heroi) and tela._defesa.text == "22"
	tela.fechar()
	Jogo.partida = null
	return ok


func test_ficha_mostra_a_armadura() -> bool:
	await (Engine.get_main_loop() as SceneTree).process_frame
	Jogo.nova(0)
	Jogo.partida.inventario.itens["malha_tronco"] = 1
	Jogo.partida.armaduras.tronco = "malha_tronco"
	var tela: TelaFicha = Tela.abrir_cena("res://interface/ficha.tscn")
	var ok := _pecas_no_corpo(tela._heroi) == ["malha_tronco"]
	tela.fechar()
	Jogo.partida = null
	return ok


## Orelha e chifre somem com o elmo e voltam sem ele; a cauda só some sob a capa.
func test_traco_da_raca_some_sob_a_peca_e_volta() -> bool:
	var heroi := _heroi()
	var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
	var tracos := []
	for par in [["J_Bip_C_Head", "chifres__chifre"], ["J_Bip_C_Hips", "cauda__cabelo"]]:
		var anexo := BoneAttachment3D.new()
		anexo.bone_name = par[0]
		esqueleto.add_child(anexo)
		var malha := MeshInstance3D.new()
		malha.name = par[1]
		var caixa := ArrayMesh.new()
		caixa.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
		malha.mesh = caixa
		anexo.add_child(malha)
		tracos.append(malha)
	Armadura.vestir(heroi, {}, _equipar("malha"))
	var ok: bool = not tracos[0].visible and tracos[1].visible
	Armadura.vestir(heroi, {}, _equipar("placas"))
	ok = ok and not tracos[0].visible and not tracos[1].visible
	var e := _equipar("malha")
	e.esconder_elmo = true
	Armadura.vestir(heroi, {}, e)
	ok = ok and tracos[0].visible and tracos[1].visible
	heroi.free()
	return ok


## Peso e músculos engrossam a ligação da pele com o osso: a peça precisa da mesma medida.
func test_peca_engrossa_com_o_corpo() -> bool:
	var heroi := _heroi("res://modelos/moradores/corpo_longa.glb")
	var pele: MeshInstance3D = heroi.find_child("pele", true, false)
	pele.skin = Armadura._com_volume(pele.skin, {&"J_Bip_C_Spine": Vector3(1.2, 1.0, 1.3)})
	Armadura.vestir(heroi, {}, _equipar("placas"))
	var ok := false
	for malha: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
		if malha.get_meta("armadura", "") == "placas_tronco":
			for i in malha.skin.get_bind_count():
				if malha.skin.get_bind_name(i) == &"J_Bip_C_Spine":
					ok = malha.skin.get_bind_pose(i).basis.get_scale().is_equal_approx(Vector3(1.2, 1.0, 1.3))
	heroi.free()
	return ok


func test_ficha_mostra_dano_recebido_e_velocidade_como_no_combate() -> bool:
	Jogo.nova(0)
	var nu := Distribuidor.valores(Jogo.partida, {})
	Jogo.partida.armaduras = _equipar("placas")
	var v := Distribuidor.valores(Jogo.partida, {"vitalidade": 30})
	var golpe := Armadura.reduzir(1000, Jogo.partida.armaduras, Personagem.atributos({}, {"vitalidade": 30}).defesa)
	Jogo.partida = null
	return nu.defesa == 100.0 and nu.velocidade == 100.0 and is_equal_approx(v.velocidade, 90.0) \
		and is_equal_approx(v.defesa, 100.0 / (1.5 * 1.18)) and roundi(v.defesa * 10.0) == golpe


## O corpo vem da escolha do jogador: ombro largo ou estreito não muda a peça.
func test_corpo_da_armadura_vem_da_aparencia() -> bool:
	var ok := Armadura.corpo_de({}) == "homem" and Armadura.corpo_de({"aparencia": {"altura": 1.1}}) == "homem"
	for corpo in ["homem", "mulher"]:
		var heroi := _heroi()
		var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
		for lado in ["L", "R"]:
			var osso := esqueleto.find_bone("J_Bip_%s_UpperArm" % lado)
			var repouso := esqueleto.get_bone_rest(osso)
			repouso.origin.x *= 0.78 if corpo == "homem" else 1.22
			esqueleto.set_bone_rest(osso, repouso)
		Armadura.vestir(heroi, {"aparencia": {"corpo": corpo}}, _equipar("couro"))
		var cena: Node3D = load(Armadura.PASTA + "couro_%s.glb" % corpo).instantiate()
		for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
			if malha.get_meta("armadura", "") == "couro_tronco":
				ok = ok and malha.mesh == (cena.find_child("tronco", true, false) as MeshInstance3D).mesh
		cena.free()
		heroi.free()
	return ok


func test_modelo_e_textura_usados_ficam_na_memoria() -> bool:
	var heroi := _heroi()
	Armadura.vestir(heroi, {}, _equipar("manto"))
	heroi.free()
	return ResourceLoader.has_cached(Armadura.PASTA + "manto_homem.glb") and ResourceLoader.has_cached(Armadura.PASTA + "manto_tronco.png")


## Com a cabeça coberta, nenhum fio passa da abertura do rosto, em nenhum penteado e em nenhum elmo.
func test_cabelo_nao_sobra_fora_do_elmo() -> bool:
	var ok := true
	for penteado: String in Personagem.DADOS.aparencia.penteado:
		for conjunto: String in Armadura.DADOS.conjuntos:
			var heroi := _heroi()
			AparenciaHeroi.vestir(heroi, {"aparencia": {"penteado": penteado}})
			Armadura.vestir(heroi, {}, {"cabeca": conjunto + "_cabeca"})
			for malha: MeshInstance3D in heroi.find_child("Cabeca", true, false).find_children("*", "MeshInstance3D", true, false):
				if not malha.visible:
					continue
				for s in malha.mesh.get_surface_count():
					var dados := malha.mesh.surface_get_arrays(s)
					var fora := 0
					for i: int in dados[Mesh.ARRAY_INDEX]:
						var p: Vector3 = dados[Mesh.ARRAY_VERTEX][i]
						fora += int(p.z > 0.05 or p.y < -0.06 or absf(p.x) > 0.15)
					ok = ok and fora <= 3 # a superfície vazia guarda um triângulo sem área
			heroi.free()
	return ok


func test_save_com_tipo_errado_abre_e_compra() -> bool:
	var ok := true
	for ruim: Variant in ["sim", 3.0, null, [], {"esconder_elmo": "sim"}, {"esconder_elmo": {}, "tronco": 7.0, "cabeca": []}]:
		Jogo.nova(0)
		Jogo.partida.importar({"nivel": 5, "ouro": 500, "armaduras": ruim, "descobertos": ["firstia"]})
		ok = ok and Jogo.partida.armaduras == Armadura.vazia() and "firstia" in Jogo.partida.descobertos
		ok = ok and Armadura.comprar("couro_tronco") and Jogo.partida.armaduras.tronco == "couro_tronco"
		Armadura.alternar_elmo()
		ok = ok and Jogo.partida.armaduras.esconder_elmo == true
	Jogo.partida = null
	return ok


func test_vulto_leva_a_armadura_e_nao_a_arma() -> bool:
	var raiz := (Engine.get_main_loop() as SceneTree).root
	var heroi := _heroi()
	raiz.add_child(heroi)
	Jogador.montar_arma(heroi, "machado", 2)
	Armadura.vestir(heroi, {}, _equipar("placas"))
	var esperadas := []
	for malha: MeshInstance3D in heroi.find_child("Skeleton3D", true, false).find_children("*", "MeshInstance3D", true, false):
		if malha.skin and malha.visible:
			esperadas.append(malha.mesh)
	var antes := raiz.get_child_count()
	EfeitosCombate.vulto(raiz, heroi, Color.RED, 0.2)
	var copia: Node3D = raiz.get_child(-1)
	var achadas := _malhas(copia).values()
	var ok := raiz.get_child_count() == antes + 1 and achadas == esperadas and achadas.size() > 4
	copia.free()
	heroi.free()
	return ok


## Na mochila e na ficha o herói aparece inteiro: nem a arma nem o penacho do elmo saem do quadro.
func test_arma_e_elmo_cabem_na_mochila_e_na_ficha() -> bool:
	var ok := true
	var arvore := Engine.get_main_loop() as SceneTree
	for arma: String in Personagem.DADOS.armas:
		for altura: float in Personagem.DADOS.aparencia.altura:
			Jogo.nova(0)
			Jogo.partida.personagem = {"nome": "Ana", "raca": "humano", "classe": "guerreiro", "subclasse": "barbaro", "origem": "gente_comum", "arma": arma, "aparencia": {"altura": altura}}
			Jogo.partida.armaduras = _equipar("placas")
			for nivel in [1, 2, 3]:
				Jogo.partida.inventario.espada = nivel
				for classe: GDScript in [TelaInventario, TelaFicha]:
					var janela := SubViewport.new()
					janela.size = Vector2i(1920, 1080)
					arvore.root.add_child(janela)
					var tela: Tela = classe.new()
					janela.add_child(tela)
					for i in 4:
						await arvore.process_frame
					var palco: SubViewport = tela.find_children("*", "SubViewport", true, false)[0]
					var fora := _fora_do_quadro(palco)
					if fora:
						print("  falhou: %s %d, altura %.2f, %s: %s de %s" % [arma, nivel, altura, classe.get_global_name(), fora, palco.size])
						ok = false
					janela.free()
	arvore.paused = false
	Jogo.partida = null
	return ok


func _fora_do_quadro(palco: SubViewport) -> String:
	var camera := palco.get_camera_3d()
	var quadro := Rect2(Vector2.ZERO, palco.size).grow(-6.0) # folga para o balanço da pose
	for malha: MeshInstance3D in palco.find_children("*", "MeshInstance3D", true, false):
		var de := malha.global_transform
		if malha.get_meta("armadura", "") == "placas_cabeca":
			var esqueleto: Skeleton3D = malha.get_parent()
			for i in malha.skin.get_bind_count():
				if malha.skin.get_bind_name(i) == Armadura.OSSO_CABECA:
					de = esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(Armadura.OSSO_CABECA)) * malha.skin.get_bind_pose(i)
		elif not _da_arma(malha) or malha.top_level or not malha.is_visible_in_tree():
			continue
		for v: Vector3 in malha.mesh.get_faces():
			if not quadro.has_point(camera.unproject_position(de * v)):
				return "%s em %s" % [malha.name, camera.unproject_position(de * v)]
	return ""


func _da_arma(no: Node) -> bool:
	while no and not no.has_meta(Arsenal.MARCA):
		no = no.get_parent()
	return no != null
