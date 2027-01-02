extends RefCounted
## Criação de personagem e nascimento (#56). Grava só em arquivos próprios.

const CAMINHO := "user://teste_criacao_%d.json"


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _apagar() -> void:
	for n in range(1, 4):
		for fim in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(CAMINHO % n + fim)


func _menu() -> Menu:
	await _arvore().process_frame
	Jogo.caminho_salvo = CAMINHO
	var menu: Menu = load("res://interface/menu.tscn").instantiate()
	menu.caminho = CAMINHO
	_arvore().root.add_child(menu)
	return menu


func _limpar(no: Node = null) -> void:
	if no:
		no.free()
	_apagar()
	Jogo.caminho_salvo = Jogo.CAMINHO_SALVO
	Jogo.tela_aberta = false
	Jogo.nascendo = false
	Jogo.partida = null
	Jogo.espaco = 0


func _tecla(codigo: Key, letra: int = 0) -> void:
	for apertada in [true, false]:
		var e := InputEventKey.new()
		e.keycode = codigo
		e.physical_keycode = codigo
		e.unicode = letra
		e.pressed = apertada
		_arvore().root.push_input(e)
	await _arvore().process_frame


func _apertar(criacao: Criacao, texto: String) -> bool:
	for b: Button in criacao._conteudo.find_children("*", "Button", true, false):
		if b.find_children("*", "Label", true, false).any(func(r: Label) -> bool: return r.text == texto):
			b.pressed.emit()
			return true
	return false


func _pessoa(origem: String) -> Dictionary:
	return {"nome": "Ana", "classe": "mago", "subclasse": "sabio", "origem": origem, "arma": "cajado", "aparencia": {"altura": 1.06, "mascara": "raposa", "penteado": "nobre", "cabelo": "#3f6fb5"}}


func test_toda_combinacao_passa_pelo_fluxo() -> bool:
	await _arvore().process_frame
	var dados := Personagem.DADOS
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var saidas := []
	criacao.terminou.connect(func(p: Dictionary) -> void: saidas.append(p.duplicate(true)))
	var esperadas := 0
	var ok := true
	for c: String in dados.classes:
		for s: String in dados.classes[c].subclasses:
			for o: String in dados.origens:
				for a: String in dados.classes[c].subclasses[s].armas:
					criacao.ir_para(0)
					ok = ok and _apertar(criacao, dados.classes[c].subclasses[s].nome)
					ok = ok and _apertar(criacao, dados.origens[o].nome)
					ok = ok and criacao._cartoes.size() == dados.classes[c].subclasses[s].armas.size()
					ok = ok and _apertar(criacao, dados.armas[a])
					criacao.ir_para(4)
					criacao.personagem.nome = "Ana"
					criacao._terminar()
					esperadas += 1
					var p: Dictionary = saidas[-1] if saidas.size() == esperadas else {}
					ok = ok and Personagem.valido(p) and p.classe == c and p.subclasse == s and p.origem == o and p.arma == a
			await _arvore().process_frame
	criacao.free()
	return ok and esperadas >= 80


func test_trocar_de_classe_depois_troca_a_arma_e_guarda_o_resto() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao._escolher({"classe": "mago", "subclasse": "sabio"})
	criacao._escolher({"origem": "filho_das_feras"})
	criacao.personagem.aparencia.cabelo = "#4c8a5a"
	criacao.ir_para(0)
	criacao._escolher({"classe": "lutador", "subclasse": "monge"})
	var p := criacao.personagem
	criacao.free()
	return p.arma == "punhos" and p.origem == "filho_das_feras" and p.aparencia.cabelo == "#4c8a5a"


func test_teclado_escreve_o_nome_sem_percorrer_a_tela() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var saidas := []
	criacao.terminou.connect(func(p: Dictionary) -> void: saidas.append(p))
	criacao.ir_para(4)
	await _arvore().process_frame
	await _tecla(KEY_ENTER) # sem nome não começa
	var recusou := saidas.is_empty()
	for letra in "wasdeWASDEqr wasdewasde": # passa do limite de propósito
		await _tecla(OS.find_keycode_from_string(letra.to_upper()) if letra != " " else KEY_SPACE, letra.unicode_at(0))
	var nome: String = criacao.personagem.nome
	var no_campo := criacao._campo.has_focus() and criacao._passo == 4 and saidas.is_empty()
	await _tecla(KEY_ENTER)
	criacao.free()
	return recusou and no_campo and nome == "wasdeWASDEqr was" and saidas.size() == 1


func test_mouse_sobre_o_botao_nao_tira_o_foco_do_nome() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var saidas := []
	criacao.terminou.connect(func(p: Dictionary) -> void: saidas.append(p))
	criacao.ir_para(4)
	await _arvore().process_frame
	await _tecla(KEY_P, "P".unicode_at(0))
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2.ONE
	for b: Button in criacao._conteudo.find_children("*", "Button", true, false):
		b.gui_input.emit(mouse)
	await _tecla(KEY_E, "e".unicode_at(0))
	var ok: bool = saidas.is_empty() and criacao.personagem.nome == "Pe"
	criacao.free()
	return ok


func test_cancelar_nao_toca_no_save() -> bool:
	_apagar()
	Jogo.nova(0)
	Jogo.partida.progressao.nivel = 7
	Salvamento.gravar(CAMINHO % 2, Jogo.partida.exportar())
	Jogo.partida = null
	var antes := FileAccess.get_file_as_string(CAMINHO % 2)
	var menu := await _menu()
	menu._comecar_do_zero(2)
	for passo in Criacao.PASSOS.size() - 1:
		menu._criacao._seguir()
	for passo in Criacao.PASSOS.size():
		await _tecla(KEY_ESCAPE)
	await _arvore().process_frame
	var ok: bool = menu._margem.visible and not is_instance_valid(menu._criacao) and Jogo.partida == null
	ok = ok and FileAccess.get_file_as_string(CAMINHO % 2) == antes and menu.is_processing_input()
	_limpar(menu)
	return ok


func test_partida_antiga_abre_sem_criacao() -> bool:
	_apagar()
	Jogo.nova(0)
	var antiga := Jogo.partida.exportar()
	antiga.erase("personagem")
	Salvamento.gravar(CAMINHO % 1, antiga)
	var menu := await _menu()
	var ok: bool = menu.carregar(1) and menu._criacao == null and Jogo.partida.personagem == {} and not Jogo.nascendo
	_limpar(menu)
	return ok


func _nascer(origem: String) -> Dictionary:
	_apagar()
	var menu := await _menu()
	menu._comecar_do_zero(3)
	menu._criacao.terminou.emit(_pessoa(origem))
	var ouro := Jogo.partida.inventario.ouro
	menu.free()
	Jogo.tela_aberta = false
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	var anterior := _arvore().current_scene
	# A cena em jogo só pode ser apontada depois de entrar na árvore; `_ready` precisa dela.
	mundo.tree_entered.connect(func() -> void: _arvore().current_scene = mundo)
	_arvore().root.add_child(mundo)
	var jogador: Jogador = mundo.get_node("%Jogador")
	var abertura: Abertura = mundo.find_children("*", "Abertura", false, false)[0]
	var r := {
		"ouro": ouro, "onde": jogador.global_position, "salvo": Salvamento.carregar(CAMINHO % 3),
		"presa": jogador.estado == "assistindo", "nascendo": Jogo.nascendo, "perto": INF,
		"capsula": (jogador.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).global_transform.basis.get_scale(),
		"corpo": (jogador.get_node("Heroi").find_child("Skeleton3D", true, false) as Node3D).scale.y,
	}
	for m: Node3D in _arvore().get_nodes_in_group("monstros"):
		r.perto = minf(r.perto, m.global_position.distance_to(r.onde))
	await _arvore().process_frame
	# Quem chega pela estrada pisa no chão durante a caminhada.
	r["flutua"] = 0.0
	if not abertura._na_mata:
		abertura._t = abertura.duracao() - Abertura.DURACAO_NASCER + 0.5
		for i in 20:
			await _arvore().physics_frame
		for i in 60:
			await _arvore().physics_frame
			var onde := jogador.global_position
			r.flutua = maxf(r.flutua, absf(onde.y - Mundo.altura_em(onde.x, onde.z)))
		r["andou"] = jogador.global_position.z - r.onde.z
	# Deitado, nenhum osso pode ficar dentro do chão.
	jogador._anim.play("Death01")
	jogador._anim.seek(jogador._anim.current_animation_length, true)
	var esqueleto: Skeleton3D = jogador.get_node("Heroi").find_child("Skeleton3D", true, false)
	r["folga"] = INF
	for osso in ["J_Bip_C_Head", "J_Bip_C_Chest", "J_Bip_L_Hand", "J_Bip_R_Hand", "J_Bip_L_Foot", "J_Bip_R_Foot"]:
		var p := esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(osso)).origin
		r.folga = minf(r.folga, p.y - Mundo.altura_em(p.x, p.z))
	abertura.pular()
	for i in 30:
		await _arvore().physics_frame
	r["solta"] = jogador.estado == "livre" and not is_instance_valid(abertura) and not jogador.invulneravel
	r["depois"] = jogador.global_position
	_arvore().current_scene = anterior
	mundo.free()
	_limpar()
	return r


func test_andarilho_nasce_na_mata_e_os_outros_na_estrada() -> bool:
	var mata := await _nascer("andarilho")
	var nobre := await _nascer("sangue_nobre")
	var ok: bool = mata.onde.z > Mundo.Z_FLORESTA and mata.perto > 25.0 and nobre.onde.z > Mundo.Z_PORTAO and nobre.onde.z < 60.0
	for r: Dictionary in [mata, nobre]:
		ok = ok and r.presa and r.solta and not r.nascendo and r.salvo.get("personagem", {}).get("nome") == "Ana"
		ok = ok and r.onde.distance_to(r.depois) < 0.5
		ok = ok and r.capsula.is_equal_approx(Vector3.ONE) and is_equal_approx(r.corpo, 1.06) # altura é só visual
	ok = ok and mata.folga > 0.0 and nobre.flutua < 0.1 and nobre.andou > 0.5
	if not ok or mata.ouro != 0 or nobre.ouro != 120:
		print(mata, nobre)
	return ok and mata.ouro == 0 and nobre.ouro == 120


## Herói criado do zero: a tela e o mapa mandam à guilda e calam sobre os coelhos até ele se apresentar.
func test_missao_so_aparece_depois_da_apresentacao() -> bool:
	var guilda := TelaMapa.uv_de(TelaMapa.DADOS.mapas.firstia.guilda)
	var tudo := true
	for origem: String in Personagem.DADOS.origens:
		_apagar()
		var menu := await _menu()
		menu._comecar_do_zero(3)
		menu._criacao.terminou.emit(_pessoa(origem))
		menu.free()
		Jogo.tela_aberta = false
		var p := Jogo.partida
		var vistos := []
		for passo in ["", "falou:guilda", "aceitou:coelhos"]:
			if passo != "":
				p.feitos.registrar(passo.get_slice(":", 0), passo.get_slice(":", 1), "firstia", 1)
			var hud: HUD = load("res://interface/hud.tscn").instantiate()
			_arvore().root.add_child(hud)
			hud._atualizar_missao()
			var mapa := Tela.abrir_cena("res://interface/mapa.tscn") as TelaMapa
			mapa.mostrar(true)
			await _arvore().process_frame
			var textos := hud._missao_nome.text + hud._missao_objetivo.text
			for r: Label in mapa.find_children("*", "Label", true, false):
				textos += "|" + r.text
			vistos.append([textos.to_lower().contains("coelho"), mapa.destino().pos == guilda, textos.contains(Conversa.TEXTOS.rastreador.apresentar)])
			mapa.fechar()
			hud.free()
			await _arvore().process_frame
		if vistos[0] != [false, true, true] or vistos[1].slice(1) != [true, false] or vistos[2] != [true, false, false]:
			print("    %s: %s" % [origem, vistos])
			tudo = false
		_limpar()
	return tudo


func test_abertura_dura_entre_30_e_50_segundos() -> bool:
	var falas: Dictionary = Conversa.TEXTOS.abertura.falas
	return Abertura.duracao() >= 30.0 and Abertura.duracao() <= 50.0 and falas.keys() == Personagem.DADOS.origens.keys()


func test_vestir_de_novo_nao_acumula_pecas() -> bool:
	var heroi: Node3D = load("res://modelos/personagens/heroi.glb").instantiate()
	AparenciaHeroi.vestir(heroi, _pessoa("andarilho"))
	AparenciaHeroi.vestir(heroi, _pessoa("andarilho"))
	var cabeca := heroi.find_child("Skeleton3D", true, false).get_node("Cabeca")
	var vestido := cabeca.get_child_count() == 2
	AparenciaHeroi.vestir(heroi, {})
	var limpo := cabeca.get_child_count() == 0
	heroi.free()
	return vestido and limpo


## Da ponta ao cabo, a arma cabe entre os dois painéis e abaixo da trilha de passos, em todo o balanço da espera.
func test_arma_inteira_fora_dos_paineis() -> bool:
	await _arvore().process_frame
	var tela := SubViewport.new()
	tela.size = Vector2i(1920, 1080)
	_arvore().root.add_child(tela)
	var criacao := Criacao.new()
	criacao.theme = load("res://interface/tema.tres")
	tela.add_child(criacao)
	var ok := true
	for opcao: Array in [["cavaleiro", "espada_longa", "espada_longa"], ["guerreiro", "barbaro", "machado"], ["lanceiro", "dragoeiro", "lanca"], ["mago", "feiticeiro", "cajado"], ["ladrao", "assassino", "laminas"], ["arqueiro", "cacador", "arco"]]:
		for altura: float in Personagem.DADOS.aparencia.altura:
			for passo in [0, 1, 2, 4]:
				criacao.personagem.merge({"classe": opcao[0], "subclasse": opcao[1], "arma": opcao[2]}, true)
				criacao.personagem.aparencia.altura = altura
				criacao.ir_para(passo)
				criacao._tween_camera.custom_step(1.0)
				var tocador: AnimationPlayer = criacao._heroi.find_children("*", "AnimationPlayer", false, false)[0]
				for i in 4:
					await _arvore().process_frame
				var livre := Rect2(criacao._conteudo.get_parent().get_global_rect().end.x, criacao._trilha.get_global_rect().end.y, 0.0, 0.0)
				livre.end = Vector2(criacao._ficha.get_global_rect().position.x, 1080.0)
				for momento in 8:
					tocador.play(tocador.current_animation, 0.0)
					tocador.seek(tocador.current_animation_length * momento / 8.0, true)
					await _arvore().process_frame
					await _arvore().process_frame
					for malha: MeshInstance3D in criacao._heroi.find_children("*", "MeshInstance3D", true, false):
						if not _da_arma(malha) or malha.top_level or not malha.mesh or not malha.is_visible_in_tree():
							continue
						for v: Vector3 in malha.mesh.get_faces():
							var ponto := criacao._camera.unproject_position(malha.global_transform * v)
							if not livre.has_point(ponto):
								print("  falhou: %s, altura %.2f, passo %d, momento %d: %s fora de %s" % [opcao[2], altura, passo, momento, ponto, livre])
								ok = false
								break
	tela.free()
	return ok


func _da_arma(no: Node) -> bool:
	while no:
		if no.has_meta(Arsenal.MARCA):
			return true
		no = no.get_parent()
	return false
