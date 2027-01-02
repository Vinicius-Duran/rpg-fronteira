extends RefCounted
## Lojas, pousada, missões, conversa e moradores. Tudo no espaço 0: nada toca em save real.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _partida() -> Partida:
	Jogo.nova(0)
	return Jogo.partida

func _jogador() -> Jogador:
	_partida()
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	_arvore().root.add_child(jogador)
	await _arvore().process_frame # no primeiro teste a árvore ainda não começou
	return jogador

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame

func test_sexta_pocao_nao_cobra() -> bool:
	var inv := _partida().inventario
	inv.ouro = 1000
	for i in 5:
		if not Loja.comprar("pocao"):
			return false
	var antes := inv.ouro
	return not Loja.comprar("pocao") and inv.ouro == antes and antes == 1000 - 5 * 15 and inv.itens.pocao == 5

func test_espada_nao_regride() -> bool:
	var inv := _partida().inventario
	inv.ouro = 1000
	return Loja.comprar("espada_3") and not Loja.comprar("espada_2") and not Loja.comprar("espada_3") and inv.espada == 3 and inv.ouro == 650

func test_sem_ouro_nao_compra() -> bool:
	var inv := _partida().inventario
	inv.ouro = 119
	return not Loja.comprar("espada_2") and inv.espada == 1 and inv.ouro == 119

func test_vender_item() -> bool:
	var inv := _partida().inventario
	inv.adicionar("couro_bruto", 1)
	return Loja.vender("couro_bruto") and inv.ouro == 10 and not Loja.vender("couro_bruto") and not Loja.vender("pocao") and inv.ouro == 10

func test_reforco_cobra_para_no_maximo_e_e_por_espada() -> bool:
	var jogador := await _jogador()
	var inv := Jogo.partida.inventario
	inv.ouro = 155
	inv.adicionar("presa_vorpal", 3)
	inv.adicionar("ferro_torto", 5) # falta 1 para o terceiro reforço
	inv.adicionar("couro_bruto", 2)
	var dois := Loja.reforcar() and Loja.reforcar()
	var faltou := not Loja.reforcar() and inv.ouro == 90 and jogador.dano_base == 16
	inv.adicionar("ferro_torto", 1)
	var tres := Loja.reforcar() and inv.ouro == 0 and jogador.dano_base == 18 and Loja.motivo_reforco() == "reforco_maximo"
	inv.ouro = 120
	var nova_sem_reforco := Loja.comprar("espada_2") and jogador.dano_base == 18 and inv.reforco() == 0
	await _destruir(jogador)
	return dois and faltou and tres and nova_sem_reforco

func test_reforco_volta_do_save() -> bool:
	var p := _partida()
	p.inventario.reforcos = {"1": 2}
	var dados: Dictionary = JSON.parse_string(JSON.stringify(p.exportar()))
	var q := _partida()
	q.importar(dados)
	dados.erase("reforcos") # partida gravada antes de existir reforço
	var antiga := _partida()
	antiga.importar(dados)
	return q.inventario.reforco() == 2 and q.inventario.dano_da_espada(Loja.ITENS) == 16 and antiga.inventario.reforco() == 0

func test_saque_respeita_a_chance() -> bool:
	var inv := _partida().inventario
	inv.saquear({"couro_bruto": 0.8}, func() -> float: return 0.79)
	inv.saquear({"couro_bruto": 0.8}, func() -> float: return 0.8)
	return inv.itens == {"couro_bruto": 1}

func test_entregar_missao_paga_uma_vez() -> bool:
	var jogador := await _jogador()
	var p := Jogo.partida
	var cedo := QuadroMissoes.entregar()
	for i in 5:
		p.feitos.registrar("matou", "coelho", "campos", 1)
	var feita := QuadroMissoes.entregar()
	var de_novo := QuadroMissoes.entregar()
	await _destruir(jogador)
	return cedo.is_empty() and feita.id == "coelhos" and de_novo.is_empty() and p.inventario.ouro == 30 and p.progressao.nivel == 2 and p.progressao.xp == 10

func test_dormir_cura_e_salva() -> bool:
	# Num espaço de verdade, mas só dentro da pasta temporária que a suíte usa como APPDATA.
	if not OS.get_user_data_dir().to_lower().contains("temp") and not OS.get_user_data_dir().contains("tmp"):
		print("rode por ferramentas/suite.sh: este teste grava uma partida")
		return false
	var jogador := await _jogador()
	Jogo.espaco = 3
	Jogo.partida.inventario.ouro = 7
	jogador.vida = 1
	var pagou := Pousada.pagar_e_dormir("noite")
	var gravado := Salvamento.carregar(Jogo.CAMINHO_SALVO % 3)
	var sem_ouro := not Pousada.pagar_e_dormir("manha")
	Jogo.espaco = 0
	for fim in ["", ".bak"]:
		DirAccess.remove_absolute(Jogo.CAMINHO_SALVO % 3 + fim)
	var curado := jogador.vida == jogador.vida_maxima
	await _destruir(jogador)
	return pagou and sem_ouro and curado and Jogo.partida.relogio.eh_noite() and gravado.segundos == Relogio.INICIO_NOITE and gravado.ouro == 2

func test_devolver_pontos_so_cobra_se_ha_o_que_devolver() -> bool:
	var jogador := await _jogador()
	var p := Jogo.partida
	p.inventario.ouro = 100
	var nada := Pousada.devolver_pontos() == "sem_pontos" and p.inventario.ouro == 100
	p.arvore.comprar("shunpo", 5)
	var devolveu := Pousada.devolver_pontos() == "" and p.inventario.ouro == 0 and p.arvore.compradas.is_empty()
	await _destruir(jogador)
	return nada and devolveu

func test_falas_mudam_a_noite_e_com_missoes() -> bool:
	var p := _partida()
	var m := Morador.new()
	m.dados = Morador.todos().capitao
	var dia := m.falas_de_agora(p)
	p.relogio.dormir_ate("noite")
	var noite := m.falas_de_agora(p)
	p.missoes.indice = 2
	var depois := m.falas_de_agora(p)
	m.free()
	return dia.size() == 3 and noite[0] != dia[0] and depois[0] != noite[0]

func test_moradores_tem_modelo_falas_e_servico_valido() -> bool:
	for id: String in Morador.todos():
		var d: Dictionary = Morador.todos()[id]
		if d.falas.sempre.is_empty() or d.nome == "":
			return false
		if d.get("servico", "") != "" and not Conversa.TEXTOS.servicos.has(d.servico):
			return false
		var pecas: Array = ["corpo_%s.glb" % d.corpo]
		if d.has("cabelo"):
			pecas.append("cabelo_%s.glb" % d.cabelo)
		for peca: String in pecas:
			if not ResourceLoader.exists(Morador.PASTA + peca):
				return false
		for acessorio: Dictionary in d.get("acessorios", []):
			if not ResourceLoader.exists(acessorio.modelo):
				return false
	return true

func test_conversa_bloqueia_comandos_e_compra() -> bool:
	var jogador := await _jogador()
	Jogo.partida.inventario.ouro = 20
	var selene := Morador.criar("alquimista")
	selene.position = Vector3(0, 0, -2)
	_arvore().root.add_child(selene)
	await _arvore().process_frame
	var tela := Conversa.abrir(selene)
	var bloqueou := Jogo.tela_aberta and selene.conversando and Conversa.abrir(selene) == null
	var aos_poucos := tela.falando()
	var golpe := InputEventAction.new()
	golpe.action = "leve"
	golpe.pressed = true
	Input.action_press("frente")
	var antes := jogador.global_position
	var estado_antes := jogador.estado
	_arvore().root.push_input(golpe)
	for i in 10:
		await _arvore().physics_frame
	Input.action_release("frente")
	var andou := Vector2(jogador.global_position.x - antes.x, jogador.global_position.z - antes.z).length()
	bloqueou = bloqueou and jogador.estado == estado_antes and andou < 0.01
	tela.completar()
	tela._abrir_servico()
	(tela._opcoes.get_child(0) as Button).pressed.emit()
	(tela._opcoes.get_child(0) as Button).pressed.emit() # segunda: falta ouro
	tela.completar()
	var comprou: bool = Jogo.partida.inventario.itens.pocao == 1 and Jogo.partida.inventario.ouro == 5
	var recusou: bool = tela._texto.text == Conversa.TEXTOS.respostas.sem_ouro
	tela.fechar()
	var soltou := not Jogo.tela_aberta and not selene.conversando and jogador._camera.is_current()
	await _arvore().process_frame
	_arvore().root.push_input(golpe) # a mesma tecla volta a valer com a tela fechada
	soltou = soltou and jogador.estado != estado_antes
	await _destruir(selene)
	await _destruir(jogador)
	return bloqueou and aos_poucos and comprou and recusou and soltou

func test_conversa_fecha_se_quem_fala_some() -> bool:
	var jogador := await _jogador()
	var nina := Morador.criar("camponesa")
	_arvore().root.add_child(nina)
	Conversa.abrir(nina)
	await _destruir(nina)
	await _destruir(jogador)
	return not Jogo.tela_aberta

func test_morador_dorme_longe_e_acorda_perto() -> bool:
	var jogador := await _jogador()
	jogador.set_physics_process(false)
	var nina := Morador.criar("camponesa")
	_arvore().root.add_child(nina)
	var esqueleto: Skeleton3D = nina.find_children("*", "Skeleton3D", true, false)[0]
	var estados := []
	for distancia: float in [4.0, Morador.DISTANCIA_SONO + 5.0, 4.0]:
		jogador.global_position = nina.global_position + Vector3(distancia, 0.0, 0.0)
		for i in 3:
			await _arvore().process_frame
		estados.append([nina._anim.active, esqueleto.can_process()])
	nina.free()
	await _destruir(jogador)
	return estados == [[true, true], [false, false], [true, true]]

func test_morador_fora_da_tela_espera() -> bool:
	var jogador := await _jogador()
	jogador.set_physics_process(false)
	var nina := Morador.criar("camponesa")
	_arvore().root.add_child(nina)
	var frente: Vector3 = -jogador._camera.global_basis.z
	frente.y = 0.0
	var estados := []
	for lado: float in [1.0, -1.0, 1.0]:
		nina.global_position = jogador.global_position + frente.normalized() * 15.0 * lado
		for i in 3:
			await _arvore().process_frame
		estados.append(nina._anim.active)
	nina.free()
	await _destruir(jogador)
	return estados == [true, false, true]

## Fundir as peças leves só muda quantos desenhos são: cada triângulo continua lá, no mesmo lugar e na mesma cor.
func test_pecas_fundidas_mantem_tudo() -> bool:
	var medidas := []
	var esperada := AABB()
	for i in 4:
		for par: Array in [["vila/Wall_Plaster_Straight", Transform3D(Basis(Vector3.UP, i), Vector3(i * 3.0, 0.0, 1.0))], ["vila/Window_Wide_Flat1", Transform3D(Basis.IDENTITY, Vector3(i * 3.0, 0.0, 0.0))]]:
			for malha: Array in Pecas.malhas(par[0]):
				for ponto: Vector3 in (malha[0] as Mesh).get_faces():
					ponto = par[1] * malha[1] * ponto
					esperada = AABB(ponto, Vector3.ZERO) if esperada == AABB() else esperada.expand(ponto)
	for fundir: bool in [false, true]:
		var pai := Node3D.new()
		var pecas := Pecas.new()
		for i in 4:
			pecas.por("vila/Wall_Plaster_Straight", Transform3D(Basis(Vector3.UP, i), Vector3(i * 3.0, 0.0, 1.0)), {"reboco": ["ff0000", "00ff00"][i % 2]})
			pecas.por("vila/Window_Wide_Flat1", Transform3D(Basis.IDENTITY, Vector3(i * 3.0, 0.0, 0.0)), {"vidro": "aceso"})
		pecas.montar(pai, 0.0, true, [], fundir)
		var caixa := AABB()
		var triangulos := 0
		var desenhos := 0
		var cores := {}
		for no in pai.get_children():
			var malha: Mesh = no.multimesh.mesh if no is MultiMeshInstance3D else no.mesh
			var vezes: int = no.multimesh.instance_count if no is MultiMeshInstance3D else 1
			if fundir and no is MeshInstance3D: # sem tela o MultiMesh não guarda o lugar das peças
				caixa = malha.get_aabb() if caixa.size == Vector3.ZERO else caixa.merge(malha.get_aabb())
			desenhos += malha.get_surface_count()
			for i in malha.get_surface_count():
				var partes := malha.surface_get_arrays(i)
				triangulos += partes[Mesh.ARRAY_INDEX].size() / 3 * vezes
				var material := malha.surface_get_material(i) as StandardMaterial3D
				if material and material.vertex_color_use_as_albedo:
					for cor: Color in partes[Mesh.ARRAY_COLOR]:
						cores[cor.to_html(false)] = true
				elif material:
					cores[material.albedo_color.to_html(false)] = true
		medidas.append([triangulos, caixa, desenhos, cores])
		pai.free()
	var a: Array = medidas[0]
	var b: Array = medidas[1]
	if a[0] != b[0] or not esperada.grow(0.01).encloses(b[1]) or not b[1].grow(0.01).encloses(esperada) or b[2] >= a[2] or not b[3].has_all(a[3].keys()):
		print("    ", esperada, medidas)
		return false
	return true

func test_aviso_escolhe_o_mais_perto() -> bool:
	var jogador := await _jogador()
	var perto := Morador.criar("ferreiro")
	perto.position = Vector3(0, 0, 2)
	var longe := Morador.criar("armeiro")
	longe.position = Vector3(0, 0, -2.6)
	var aviso := Interacao.new()
	aviso.jogador = jogador
	for no: Node in [perto, longe, aviso]:
		_arvore().root.add_child(no)
	var escolheu := aviso.mais_perto() == perto
	perto.position.z = 9.0
	longe.position.z = -9.0
	var ninguem := aviso.mais_perto() == null
	for no: Node in [perto, longe, aviso, jogador]:
		await _destruir(no)
	return escolheu and ninguem

func test_hud_chefe_missao_e_fila_de_avisos() -> bool:
	var jogador := await _jogador()
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	_arvore().root.add_child(hud)
	hud.vincular(jogador)
	var chefe: Monstro = load("res://atores/bruto.tscn").instantiate()
	chefe.position = Vector3(0, 0, 30)
	_arvore().root.add_child(chefe)
	hud.mostrar_chefe("Teste", chefe)
	chefe.vida = 40
	await _arvore().process_frame
	var barra := hud._caixa_chefe.visible and hud._barra_chefe.value == 40.0
	await _destruir(chefe)
	await _arvore().process_frame
	var sumiu := not hud._caixa_chefe.visible
	for i in 5:
		Jogo.partida.feitos.registrar("matou", "coelho", "campos", 1)
	hud._atualizar_missao()
	hud._atualizar_missao()
	var avisou_uma_vez: bool = hud._aviso_texto.text == "Praga de coelhos" and hud._avisos.is_empty()
	hud.avisar("a", "b")
	var na_fila := hud._avisos.size() == 1
	await _destruir(hud)
	await _destruir(jogador)
	return barra and sumiu and avisou_uma_vez and na_fila

func test_cada_posto_tem_o_seu_morador() -> bool:
	_partida()
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	var ok := true
	for posto: Node3D in mundo.get_node("Firstia/Postos").get_children():
		var morador := mundo.get_node_or_null("Moradores/" + String(posto.name)) as Morador
		ok = ok and morador != null and morador.global_position.distance_to(posto.global_position) < 0.01
	await _destruir(mundo)
	return ok

func test_passantes_em_sentidos_opostos_nao_se_atravessam() -> bool:
	var jogador := await _jogador()
	jogador.position = Vector3(6, 0, 0)
	var ida := Curve3D.new()
	var volta := Curve3D.new()
	for z: float in [-9.0, 9.0]:
		ida.add_point(Vector3(0, 0, z))
		volta.add_point(Vector3(0, 0, -z))
	var passantes: Array[Morador] = []
	for curva: Curve3D in [ida, volta]:
		var m := Morador.criar("passante_%d" % (passantes.size() + 1))
		m.rota = curva
		m.percorrido = 6.0
		_arvore().root.add_child(m)
		passantes.append(m)
	var menor := INF
	for i in 5 * Engine.physics_ticks_per_second:
		await _arvore().physics_frame
		if i > Engine.physics_ticks_per_second: # depois de virar para o caminho
			menor = minf(menor, passantes[0].position.distance_to(passantes[1].position))
	var cruzaram := passantes[0].position.z > passantes[1].position.z
	for m in passantes:
		await _destruir(m)
	await _destruir(jogador)
	return cruzaram and menor > 0.6

func test_nao_conversa_pelos_fundos_da_loja() -> bool:
	_partida()
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	for i in 5:
		await _arvore().physics_frame
	var aviso: Interacao = mundo.get_node("HUD")._interacao
	var jogador: Jogador = mundo.get_node("%Jogador")
	for morador: Node in mundo.get_node("Moradores").get_children():
		if morador is Morador and morador.rota: # quem passa pela rua de trás é sorteado, e com ele se conversa
			morador.remove_from_group("interagiveis")
	var tudo := true
	for caso: Array in [["alquimista", 2.1], ["armeiro", 2.2]]: # distância até a rua de trás
		var dono: Morador = mundo.get_node("Moradores/" + caso[0])
		var frente := -dono.global_basis.z
		jogador.global_position = dono.global_position - frente * float(caso[1])
		tudo = tudo and aviso.mais_perto() == null
		jogador.global_position = dono.global_position + frente * 1.8 # do outro lado do balcão
		tudo = tudo and aviso.mais_perto() == dono
	await _destruir(mundo)
	return tudo

func test_camera_da_conversa_para_antes_da_parede() -> bool:
	var jogador := await _jogador()
	var nina := Morador.criar("camponesa")
	nina.position = Vector3(0, 0, -2)
	_arvore().root.add_child(nina)
	var parede := StaticBody3D.new() # entre os dois, a 1 m do rosto e larga para os dois lados
	parede.collision_layer = Mundo.CAMADA_MURO_INVISIVEL
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(8.0, 6.0, 0.2)
	parede.add_child(forma)
	parede.position = Vector3(0, 0, -0.9)
	_arvore().root.add_child(parede)
	for i in 3:
		await _arvore().physics_frame
	var tela := Conversa.abrir(nina)
	var z := _arvore().root.get_camera_3d().global_position.z
	tela.fechar()
	for no: Node in [parede, nina, jogador]:
		await _destruir(no)
	return z > -2.0 and z < -1.05

## Um poste rente à linha da câmera, sem cruzá-la, já tapa o rosto: ela troca de lado.
func test_camera_da_conversa_desvia_do_poste() -> bool:
	var jogador := await _jogador()
	var nina := Morador.criar("camponesa")
	nina.position = Vector3(0, 0, -2)
	_arvore().root.add_child(nina)
	for i in 3:
		await _arvore().physics_frame
	var tela := Conversa.abrir(nina)
	var livre := _arvore().root.get_camera_3d().global_position
	tela.fechar()
	var poste := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = CylinderShape3D.new()
	forma.shape.radius = 0.1
	forma.shape.height = 6.0
	poste.add_child(forma)
	poste.position = Vector3(livre.x, 0.0, livre.z) + Vector3.RIGHT * 0.2
	_arvore().root.add_child(poste)
	for i in 3:
		await _arvore().physics_frame
	tela = Conversa.abrir(nina)
	var agora := _arvore().root.get_camera_3d().global_position
	tela.fechar()
	for no: Node in [poste, nina, jogador]:
		await _destruir(no)
	return absf(livre.x) > 0.5 and absf(agora.x + livre.x) < 0.05 and absf(agora.z - livre.z) < 0.05

func test_quadro_e_cama_escondem_o_heroi() -> bool:
	var jogador := await _jogador()
	var tudo := true
	for chave in ["quadro", "cama"]:
		var ponto := QuadroMissoes.new()
		ponto.chave = chave
		_arvore().root.add_child(ponto)
		var tela := Conversa.abrir(ponto)
		tudo = tudo and not jogador.visible and not jogador._camera.is_current()
		tela.fechar()
		tudo = tudo and jogador.visible and jogador._camera.is_current()
		await _destruir(ponto)
	await _destruir(jogador)
	return tudo

func test_morador_barra_o_heroi_sem_espremer_a_camera() -> bool:
	var jogador := await _jogador()
	var nina := Morador.criar("camponesa")
	var braco: SpringArm3D = jogador._braco
	var ok := nina.collision_layer & jogador.collision_mask != 0 and nina.collision_layer & braco.collision_mask == 0
	nina.free()
	await _destruir(jogador)
	return ok

## O recuo pedido pela névoa ou pelo Kamehameha atravessa a conversa, e a parede continua encurtando a câmera.
func test_recuo_da_camera_convive_com_conversa_e_parede() -> bool:
	var jogador := await _jogador()
	var braco: SpringArm3D = jogador._braco
	var base := braco.spring_length
	jogador.recuar_camera("teste", 2.8)
	var nina := Morador.criar("camponesa")
	nina.position = Vector3(0, 0, -2)
	_arvore().root.add_child(nina)
	await _arvore().physics_frame
	var tela := Conversa.abrir(nina)
	var na_conversa := not jogador._camera.is_current() and is_equal_approx(braco.spring_length, base + 2.8)
	tela.fechar()
	var depois := jogador._camera.is_current() and is_equal_approx(braco.spring_length, base + 2.8)
	for i in 3:
		await _arvore().physics_frame
	var livre := braco.get_hit_length()
	var parede := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(20.0, 20.0, 0.5)
	parede.add_child(forma)
	_arvore().root.add_child(parede)
	parede.global_transform = Transform3D(braco.global_basis, braco.global_position + braco.global_basis.z * 2.5)
	for i in 3:
		await _arvore().physics_frame
	var apertada := braco.get_hit_length()
	jogador.recuar_camera("teste", 0.0)
	var voltou := is_equal_approx(braco.spring_length, base)
	await _destruir(parede)
	await _destruir(nina)
	await _destruir(jogador)
	if not (na_conversa and depois and voltou and livre > base and apertada < 2.5):
		print("conversa ", na_conversa, " depois ", depois, " voltou ", voltou, " livre ", livre, " apertada ", apertada)
		return false
	return true
