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
	criacao.terminou.connect(func(p: Dictionary, _pontos: Dictionary) -> void: saidas.append(p.duplicate(true)))
	var esperadas := 0
	var ok := true
	for c: String in dados.classes:
		for s: String in dados.classes[c].subclasses:
			for o: String in dados.origens:
				for a: String in dados.classes[c].subclasses[s].armas:
					criacao.ir_para(Criacao.PASSOS.find("classe"))
					ok = ok and _apertar(criacao, dados.classes[c].subclasses[s].nome)
					ok = ok and _apertar(criacao, dados.origens[o].nome)
					criacao._seguir() # atributos: a sugestão já vem pronta
					ok = ok and criacao._cartoes.size() == dados.classes[c].subclasses[s].armas.size()
					ok = ok and _apertar(criacao, dados.armas[a])
					criacao.ir_para(Criacao.PASSOS.find("nome"))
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
	criacao.terminou.connect(func(p: Dictionary, _pontos: Dictionary) -> void: saidas.append(p))
	criacao.ir_para(Criacao.PASSOS.find("nome"))
	await _arvore().process_frame
	await _tecla(KEY_ENTER) # sem nome não começa
	var recusou := saidas.is_empty()
	for letra in "wasdeWASDEqr wasdewasde": # passa do limite de propósito
		await _tecla(OS.find_keycode_from_string(letra.to_upper()) if letra != " " else KEY_SPACE, letra.unicode_at(0))
	var nome: String = criacao.personagem.nome
	var no_campo: bool = criacao._campo.has_focus() and criacao.PASSOS[criacao._passo] == "nome" and saidas.is_empty()
	await _tecla(KEY_ENTER)
	criacao.free()
	return recusou and no_campo and nome == "wasdeWASDEqr was" and saidas.size() == 1


func test_mouse_sobre_o_botao_nao_tira_o_foco_do_nome() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var saidas := []
	criacao.terminou.connect(func(p: Dictionary, _pontos: Dictionary) -> void: saidas.append(p))
	criacao.ir_para(Criacao.PASSOS.find("nome"))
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
	menu._criacao.terminou.emit(_pessoa(origem), {"tecnica": 9, "vida": 6})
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
		"ouro": ouro, "pontos": Jogo.partida.pontos.duplicate(), "onde": jogador.global_position, "salvo": Salvamento.carregar(CAMINHO % 3),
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
	for raca: String in ["anao", "meio_gigante", "humano"]:
		for corpo: String in ["homem", "mulher"]:
			var medidas: Dictionary = Personagem.DADOS.racas[raca].corpo
			AparenciaHeroi.vestir(jogador.get_node("Heroi"), {"raca": raca, "aparencia": {"corpo": corpo}.merged(medidas)})
			jogador._anim.seek(jogador._anim.current_animation_length, true)
			r.folga = minf(r.folga, _folga_do_chao(esqueleto))
	abertura.pular()
	for i in 30:
		await _arvore().physics_frame
	r["solta"] = jogador.estado == "livre" and not is_instance_valid(abertura) and not jogador.invulneravel
	r["depois"] = jogador.global_position
	_arvore().current_scene = anterior
	mundo.free()
	_limpar()
	return r


func _folga_do_chao(esqueleto: Skeleton3D) -> float:
	var folga := INF
	for osso in ["J_Bip_C_Head", "J_Bip_C_Chest", "J_Bip_L_Hand", "J_Bip_R_Hand", "J_Bip_L_Foot", "J_Bip_R_Foot"]:
		var p := esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(osso)).origin
		folga = minf(folga, p.y - Mundo.altura_em(p.x, p.z))
	return folga


func test_andarilho_nasce_na_mata_e_os_outros_na_estrada() -> bool:
	var mata := await _nascer("andarilho")
	var nobre := await _nascer("sangue_nobre")
	var ok: bool = mata.onde.z > Mundo.Z_FLORESTA and mata.perto > 25.0 and nobre.onde.z > Mundo.Z_PORTAO and nobre.onde.z < 60.0
	for r: Dictionary in [mata, nobre]:
		ok = ok and r.presa and r.solta and not r.nascendo and r.salvo.get("personagem", {}).get("nome") == "Ana"
		ok = ok and r.onde.distance_to(r.depois) < 0.5 and r.pontos == {"tecnica": 9, "vida": 6}
		ok = ok and r.capsula.is_equal_approx(Vector3.ONE) and is_equal_approx(r.corpo, 1.06) # altura é só visual
	ok = ok and mata.folga > 0.0 and nobre.flutua < 0.1 and nobre.andou > 0.5
	if not ok or mata.ouro != 0 or nobre.ouro != 120:
		print(mata, nobre)
	return ok and mata.ouro == 0 and nobre.ouro == 120


## Herói criado do zero: a tela e o mapa mandam à guilda e calam sobre os coelhos até ele se apresentar.
func test_missao_so_aparece_depois_da_apresentacao() -> bool:
	var guilda := TelaMapa.uv_de(TelaMapa.DADOS.regiao_atual.guilda)
	var tudo := true
	for origem: String in Personagem.DADOS.origens:
		_apagar()
		var menu := await _menu()
		menu._comecar_do_zero(3)
		menu._criacao.terminou.emit(_pessoa(origem), {})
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


func _esqueleto(heroi: Node3D) -> Skeleton3D:
	return heroi.find_child("Skeleton3D", true, false)


func _pecas(heroi: Node3D) -> Array:
	return _esqueleto(heroi).get_children().filter(func(n: Node) -> bool: return n.is_in_group("aparencia")).map(func(n: Node) -> String: return n.name)


func test_vestir_de_novo_nao_acumula_pecas() -> bool:
	var heroi := AparenciaHeroi.corpo(_pessoa("andarilho"))
	var uma := _pecas(heroi)
	AparenciaHeroi.vestir(heroi, _pessoa("andarilho"))
	var outra := _pecas(heroi)
	AparenciaHeroi.vestir(heroi, {})
	var limpo := _pecas(heroi).is_empty() and _esqueleto(heroi).find_children("*", "MeshInstance3D", false, false).all(func(m: MeshInstance3D) -> bool: return m.visible)
	heroi.free()
	return uma.size() > 5 and uma == outra and limpo


## Cada peça das listas existe nos corpos que a oferecem, e os trajes prontos só usam o que há nelas.
func test_todo_traje_existe_no_corpo_que_o_veste() -> bool:
	var opcoes: Dictionary = Personagem.DADOS.aparencia
	var ok := true
	for corpo: String in opcoes.corpo:
		var modelo: Node3D = load(AparenciaHeroi.PASTA + "traje_%s.glb" % corpo).instantiate()
		var ha := {}
		for malha in modelo.find_children("*", "MeshInstance3D", true, false):
			ha[String(malha.name).get_slice("__", 0)] = true
		modelo.free()
		for lugar: String in AparenciaHeroi.LUGARES:
			for peca: String in opcoes[lugar]:
				if peca != "" and (corpo == "mulher" or not peca in opcoes.so_mulher) and not ha.has(lugar + "_" + peca):
					print("falta ", corpo, " ", lugar, " ", peca)
					ok = false
		var trajes: Array = opcoes.trajes.values().filter(func(t: Dictionary) -> bool: return corpo in t.corpos)
		ok = ok and trajes.size() >= 6
		for t: Dictionary in trajes:
			ok = ok and AparenciaHeroi.LUGARES.all(func(lugar: String) -> bool: return opcoes[lugar].has(t[lugar]))
			ok = ok and (corpo == "mulher" or not t.cima in opcoes.so_mulher)
	return ok


func test_cada_raca_mostra_os_proprios_tracos() -> bool:
	var ok := true
	for r: String in Personagem.DADOS.racas:
		var p := _pessoa("andarilho")
		p["raca"] = r
		p.aparencia["mascara"] = "" # a de raposa tem as próprias orelhas
		var heroi := AparenciaHeroi.corpo(p)
		var nomes: Array = _esqueleto(heroi).find_children("*", "MeshInstance3D", true, false).map(func(m: Node) -> String: return String(m.name).get_slice("__", 0))
		var tracos: Array = Personagem.raca(p).tracos
		ok = ok and (r == "humano" or not tracos.is_empty()) # só o humano não tem nada de seu
		for traco: String in ["orelhas_longas", "orelhas_fera", "cauda", "chifres", "presas", "chifres_pedra"]:
			ok = ok and (traco in nomes) == (traco in tracos)
		var rosto: MeshInstance3D = _esqueleto(heroi).get_node("Cabeca/rosto")
		var pintado := tracos.any(func(t: String) -> bool: return t in AparenciaHeroi.COUROS)
		ok = ok and (rosto.get_surface_override_material(0).get_shader_parameter("escamas") != null) == pintado
		heroi.free()
	return ok


func test_raca_poe_as_medidas_e_elas_continuam_ajustaveis() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var ok := true
	for r: String in Personagem.DADOS.racas:
		if r != criacao.personagem.raca:
			ok = ok and _apertar(criacao, Personagem.DADOS.racas[r].nome)
		for medida: String in Personagem.DADOS.racas[r].corpo:
			ok = ok and is_equal_approx(criacao.personagem.aparencia[medida], Personagem.DADOS.racas[r].corpo[medida])
	criacao.personagem.aparencia.peso = 0.9
	_apertar(criacao, Personagem.raca(criacao.personagem).nome) # apertar a mesma não repõe
	ok = ok and criacao.personagem.aparencia.peso == 0.9 and criacao._passo == 0
	criacao.free()
	return ok


func test_pontos_seguem_a_sugestao_ate_o_jogador_mexer() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	var soma := func() -> int: return criacao.pontos.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
	var ok := true
	for c: String in Personagem.DADOS.classes:
		for r: String in ["humano", "elfo"]:
			criacao._mudar({"raca": r, "classe": c, "subclasse": Personagem.DADOS.classes[c].subclasses.keys()[0]})
			ok = ok and soma.call() == (15 if r == "humano" else 10)
	criacao._mudar({"raca": "humano"})
	criacao.ir_para(Criacao.PASSOS.find("atributos"))
	var d: Distribuidor = criacao._conteudo.find_children("*", "Distribuidor", false, false)[0]
	for id: String in criacao.pontos.duplicate():
		d.definir(id, 0)
	d.definir("sorte", 15)
	ok = ok and criacao.pontos.sorte == 15
	criacao._mudar({"classe": "mago", "subclasse": "sabio"})
	ok = ok and criacao.pontos.sorte == 15 # a escolha dele fica
	criacao._mudar({"raca": "elfo"})
	ok = ok and criacao.pontos.sorte == 10 and soma.call() == 10 # o que sobrava sai
	criacao.free()
	return ok


func test_sorteio_so_da_o_que_o_corpo_veste() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao.ir_para(Criacao.PASSOS.find("aparencia"))
	var opcoes: Dictionary = Personagem.DADOS.aparencia
	var ok := true
	var vistos := {}
	for corpo: String in ["mulher", "homem"]:
		criacao.personagem.aparencia.corpo = corpo
		criacao._trocar_corpo(corpo)
		for i in 12:
			criacao._sortear()
			var a: Dictionary = criacao.personagem.aparencia
			vistos[str(a)] = true
			for parte in ["rosto", "penteado", "sobrancelha", "barba", "mascara", "pintura", "cicatriz", "cima", "baixo", "calcado", "maos", "extra"]:
				ok = ok and opcoes[parte].has(a[parte])
			ok = ok and (corpo == "mulher" or not a.cima in opcoes.so_mulher) and (corpo == "homem" or a.barba == "")
	criacao.free()
	return ok and vistos.size() > 20


func test_cor_livre_vale_e_esc_fecha_o_painel_antes_do_passo() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao.ir_para(Criacao.PASSOS.find("aparencia"))
	await _arvore().process_frame
	var linha: Seletor = criacao._conteudo.find_children("*", "Seletor", false, false).filter(func(s: Seletor) -> bool: return s.eh_cor())[0]
	linha.grab_focus()
	await _tecla(KEY_E)
	for i in 5:
		await _tecla(KEY_D)
	var cor: String = criacao.personagem.aparencia.olhos
	var mudou: bool = not cor in Personagem.DADOS.aparencia.olhos and Color.html_is_valid(cor)
	await _tecla(KEY_ESCAPE)
	var ok: bool = mudou and linha.has_focus() and not criacao._cor.visible and criacao.PASSOS[criacao._passo] == "aparencia"
	# Aberto com o foco ainda na linha, o Esc também só fecha; o seguinte volta de passo.
	criacao._mostrar_cor(linha)
	ok = ok and criacao._cor.visible
	await _tecla(KEY_ESCAPE)
	ok = ok and not criacao._cor.visible and criacao.PASSOS[criacao._passo] == "aparencia"
	await _tecla(KEY_ESCAPE)
	ok = ok and criacao.PASSOS[criacao._passo] != "aparencia"
	criacao.free()
	return ok


func test_peso_e_musculos_mudam_so_a_malha() -> bool:
	var larguras := []
	var alturas := []
	for v in [0.0, 1.0]:
		var p := _pessoa("andarilho")
		p.aparencia.merge({"peso": v, "musculos": v}, true)
		var heroi := AparenciaHeroi.corpo(p)
		var e := _esqueleto(heroi)
		var pele: MeshInstance3D = e.get_node("pele")
		for i in pele.skin.get_bind_count():
			if pele.skin.get_bind_name(i) == "J_Bip_C_Hips":
				larguras.append(pele.skin.get_bind_pose(i).basis.x.length())
		alturas.append(e.get_bone_global_rest(e.find_bone("J_Bip_C_Head")).origin.y)
		heroi.free()
	return larguras[1] > larguras[0] * 1.2 and is_equal_approx(alturas[0], alturas[1])


func test_corpo_escolhido_antes_da_raca_fica() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	await _arvore().process_frame
	var corpo: Seletor = criacao._conteudo.find_children("*", "Seletor", true, false)[0]
	corpo.grab_focus()
	await _tecla(KEY_D)
	var ok: bool = criacao.personagem.aparencia.corpo == "mulher"
	for b: Button in criacao._cartoes.duplicate():
		b.grab_focus() # só olhar
		ok = ok and criacao._vista.aparencia.corpo == "mulher" and _esqueleto(criacao._heroi).get_meta("corpo") == "mulher"
	for r: String in ["anao", "elfo", "meio_gigante"]:
		ok = ok and _apertar(criacao, Personagem.DADOS.racas[r].nome)
		ok = ok and criacao.personagem.raca == r and criacao.personagem.aparencia.corpo == "mulher" and criacao.personagem.aparencia.barba == ""
	criacao.free()
	return ok


## Corpo, roupa e cabeça no lugar: nada do que a aparência pede ficou sem malha.
func _vestido(personagem: Dictionary) -> bool:
	var heroi := AparenciaHeroi.corpo(personagem)
	var e := _esqueleto(heroi)
	var nomes := e.find_children("*", "MeshInstance3D", false, false).filter(func(m: MeshInstance3D) -> bool: return m.visible).map(func(m: Node) -> String: return String(m.name))
	var ok := "pele" in nomes and e.has_node("Cabeca/rosto")
	for lugar in ["cima_", "baixo_", "calcado_"]:
		ok = ok and nomes.any(func(n: String) -> bool: return n.begins_with(lugar))
	heroi.free()
	return ok


func test_aparencia_estragada_abre_vestida() -> bool:
	var boa := AparenciaHeroi.completa(_pessoa("andarilho"))
	var ok: bool = boa.corpo == "homem" and boa.mascara == "raposa" and boa.altura == 1.06 # o que presta fica
	var vestidas := {} # quase todo estrago acaba na mesma aparência: cada uma é montada uma vez só
	for campo: String in boa:
		for ruim: Variant in ["nao_existe", 7, null, [], {}, NAN, -50.0]:
			var p := _pessoa("andarilho")
			p.aparencia = boa.merged({campo: ruim}, true)
			var partida := Partida.new({}, [])
			partida.importar({"personagem": p})
			var a: Dictionary = partida.personagem.get("aparencia", {})
			var chave := var_to_str(a)
			if not chave in vestidas:
				vestidas[chave] = _vestido(partida.personagem)
			if a.get("corpo") != "homem" or a != AparenciaHeroi.completa(partida.personagem) or not vestidas[chave]:
				print("nu: ", campo, " = ", ruim)
				ok = false
	for ruim: Variant in ["nao_existe", 7, null, [], {}]:
		var p := _pessoa("andarilho")
		p.raca = ruim
		ok = ok and Personagem.valido(p) and _vestido(p)
	for cima: String in Personagem.DADOS.aparencia.so_mulher:
		var p := _pessoa("andarilho")
		p.aparencia.merge({"corpo": "homem", "cima": cima}, true)
		ok = ok and _vestido(p)
	return ok


func test_heroi_mais_alto_cabe_em_todo_quadro() -> bool:
	var ok := true
	var antes := 0.0
	for altura: float in [0.78, 1.0, 1.16, 1.2]:
		var p := _pessoa("andarilho")
		p.raca = "draconiano"
		p.aparencia.merge({"altura": altura, "mascara": "cervo"}, true)
		var heroi := AparenciaHeroi.corpo(p)
		var topo := AparenciaHeroi.topo(heroi)
		ok = ok and topo > antes and AparenciaHeroi.afastar(heroi, 1.95) >= 1.0
		antes = topo
		var palco := TelaInventario.montar_palco(heroi)
		_arvore().root.add_child(palco)
		await _arvore().process_frame
		var camera: Camera3D = palco.find_children("*", "Camera3D", true, false)[0]
		var ponta := camera.unproject_position(heroi.global_position + Vector3.UP * topo).y
		var pes := camera.unproject_position(heroi.global_position).y
		if ponta < 0.0 or pes > palco.size.y:
			print("fora do quadro: ", altura, " ", ponta, " ", pes, " de ", palco.size.y)
			ok = false
		palco.free()
	return ok


func test_arrastar_cor_e_altura_nao_remonta_o_heroi() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao._mostrar(criacao.personagem)
	var e := _esqueleto(criacao._heroi)
	var malhas := func() -> Array: return e.find_children("*", "MeshInstance3D", true, false).map(func(m: Node) -> int: return m.get_instance_id())
	var antes: Array = malhas.call()
	var ok := true
	var altura: Seletor = criacao._conteudo.find_children("*", "Seletor", true, false)[1]
	altura.mudou.emit(1.1)
	ok = ok and malhas.call() == antes and is_equal_approx(e.scale.y, 1.1)
	criacao.ir_para(Criacao.PASSOS.find("aparencia"))
	criacao._mostrar(criacao.personagem)
	antes = malhas.call()
	var linha: Seletor = criacao._conteudo.find_children("*", "Seletor", false, false).filter(func(s: Seletor) -> bool: return s.eh_cor())[0]
	linha.definir_cor(Color.RED)
	var rosto: MeshInstance3D = e.get_node("Cabeca/rosto")
	ok = ok and malhas.call() == antes and rosto.get_surface_override_material(0).get_shader_parameter("cor_olhos") == Color.RED
	criacao.free()
	return ok


func test_cor_livre_fecha_quando_o_foco_sai_da_linha() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao.ir_para(Criacao.PASSOS.find("aparencia"))
	await _arvore().process_frame
	var linha: Seletor = criacao._conteudo.find_children("*", "Seletor", false, false).filter(func(s: Seletor) -> bool: return s.eh_cor())[0]
	linha.grab_focus()
	var ok: bool = criacao._cor.visible
	var seguir: Button = criacao._conteudo.find_children("*", "Button", true, false)[-1]
	seguir.grab_focus()
	ok = ok and not criacao._cor.visible
	linha.grab_focus()
	ok = ok and criacao._cor.visible
	criacao.free()
	return ok


func test_adorno_corta_o_cabelo_e_sai_com_o_elmo() -> bool:
	var ok := true
	for penteado: String in Personagem.DADOS.aparencia.penteado:
		for mascara: String in ["chapeu", "capuz", "tiara"]:
			var p := _pessoa("andarilho")
			p.aparencia.merge({"penteado": penteado, "mascara": mascara}, true)
			var heroi := AparenciaHeroi.corpo(p)
			var adornos := _esqueleto(heroi).get_node("Cabeca").get_children().filter(func(n: Node) -> bool: return n.is_in_group("adorno"))
			ok = ok and adornos.size() == 1
			if mascara == "chapeu": # nada do cabelo passa da copa
				for m: MeshInstance3D in _esqueleto(heroi).get_node("Cabeca").find_children("*", "MeshInstance3D", true, false):
					if m.visible and m.name != "rosto" and not adornos[0].is_ancestor_of(m):
						for v: Vector3 in m.mesh.get_faces(): # a caixa da malha ainda conta os vértices sem uso
							ok = ok and v.y * m.get_parent().scale.y < 0.19
			heroi.free()
	return ok


## Com o capuz, o cabelo chega até debaixo da beira (y = 0,19) no alto da testa e nada sai pelo lado do pano.
func test_capuz_nao_deixa_testa_nua_nem_lasca_de_fora() -> bool:
	var ok := true
	for corpo: String in ["homem", "mulher"]:
		for penteado: String in Personagem.DADOS.aparencia.penteado:
			var p := _pessoa("andarilho")
			p.aparencia.merge({"corpo": corpo, "penteado": penteado, "mascara": "capuz"}, true)
			var heroi := AparenciaHeroi.corpo(p)
			var esqueleto := _esqueleto(heroi)
			var alto := -INF
			var lado := 0.0
			for m: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
				if not m.visible or not m.has_meta(AparenciaHeroi.SEM_CORTE):
					continue
				var para_cabeca := Transform3D.IDENTITY.scaled(m.get_parent().scale)
				if m.skin:
					for i in m.skin.get_bind_count():
						if m.skin.get_bind_name(i) == &"J_Bip_C_Head":
							para_cabeca = m.skin.get_bind_pose(i)
				for v: Vector3 in m.mesh.get_faces():
					v = para_cabeca * v
					lado = maxf(lado, absf(v.x))
					if absf(v.x) < 0.05 and v.z < -0.05:
						alto = maxf(alto, v.y)
			if alto < 0.19 or lado > 0.152:
				print("capuz com ", penteado, " em ", corpo, ": alto ", alto, ", lado ", lado)
				ok = false
			heroi.free()
	return ok


## Em toda animação do herói, o pano onde está o joelho subiu pelo menos o que a coxa subiu, na frente e atrás,
## mesmo com a perna cruzada para o outro lado, e a barra do manto não entra no chão
## com o herói de pé.
func test_perna_nao_atravessa_o_pano() -> bool:
	await _arvore().process_frame
	var p := _pessoa("andarilho")
	p.aparencia.merge({"cima": "manto"}, true)
	var heroi := TelaInventario.heroi_de_vitrine(AparenciaHeroi.completa(p).merged(p), 1)
	_arvore().root.add_child(heroi)
	var e := _esqueleto(heroi)
	var tocador: AnimationPlayer = heroi.find_children("*", "AnimationPlayer", false, false)[0]
	var manto: Array = e.find_children("cima_manto*", "MeshInstance3D", false, false)
	var canela: float = e.get_bone_global_rest(e.find_bone("J_Bip_L_LowerLeg")).origin.y
	var desce: float = canela - manto.reduce(func(menor: float, m: MeshInstance3D) -> float: return minf(menor, m.mesh.get_aabb().position.y), INF)
	var panos: Panos = e.find_children("*", "Panos", false, false)[0]
	var falta := 0.0
	var chao := INF
	var vinco := INF # negativo: abaixo do joelho o pano subiu por cima dele mesmo, e a anágua aparecia por fora
	var quadros := 0
	for anim in tocador.get_animation_list():
		tocador.play(anim)
		for i in 12:
			tocador.seek(tocador.get_animation(anim).length * i / 12.0, true)
			e.advance(0.1)
			await e.skeleton_updated
			var quadril := e.get_bone_global_pose(e.find_bone("J_Bip_C_Hips")).affine_inverse()
			var ponto := func(nome: String) -> Vector3: return quadril * e.get_bone_global_pose(e.find_bone("J_Bip_" + nome)).origin
			var fundo := func(nome: String) -> Vector3: # o pano na altura do joelho
				return quadril * e.get_bone_global_pose(e.find_bone("J_Bip_" + nome)) * e.get_bone_rest(e.find_bone("J_Bip_%s2" % nome)).origin
			for lado in ["L", "R"]:
				var joelho: Vector3 = ponto.call(lado + "_LowerLeg")
				var coxa: Vector3 = joelho - ponto.call(lado + "_UpperLeg")
				var esquerda := smoothstep(0.085, -0.085, joelho.x) # a mistura dos dois lados em trajes.py
				for parte: String in Panos.SENTIDOS:
					var s: float = Panos.SENTIDOS[parte]
					var pano: Vector3 = (fundo.call("R_" + parte) - ponto.call("R_UpperLeg")).lerp(fundo.call("L_" + parte) - ponto.call("L_UpperLeg"), esquerda)
					var subiu: float = atan2(coxa.z * s, -coxa.y) - panos.aberta[parte]
					if subiu > 0.0 and absf(coxa.z) > 0.05:
						falta = maxf(falta, minf(subiu, Panos.LIMITE) - atan2(pano.z * s, -pano.y))
					var dobra := e.get_bone_global_pose(e.find_bone("J_Bip_%s_%s2" % [lado, parte]))
					if quadril.affine_inverse().origin.y > 0.3: # sentado no rolamento, o pano fica debaixo do corpo
						var acima := e.get_bone_global_pose(e.find_bone("J_Bip_%s_%s" % [lado, parte]))
						var fora: float = s * panos.fundo(parte, coxa.length())
						var no_joelho := e.get_bone_rest(e.find_bone("J_Bip_%s_%s2" % [lado, parte])).origin + Vector3(0, 0.05, fora)
						vinco = minf(vinco, (acima * no_joelho - dobra * Vector3(0, -0.05, fora)).dot(acima.basis.y))
						chao = minf(chao, (dobra * Vector3(0, -desce, fora)).y)
			quadros += 1
			await _arvore().process_frame # sai de dentro do sinal do esqueleto antes de soltá-lo
	heroi.free()
	print("perna além do pano: ", falta, " rad; barra: ", chao, "; vinco: ", vinco, " em ", quadros, " quadros")
	return manto.size() > 0 and quadros >= 150 and falta < 0.25 and chao > -0.12 and vinco > 0.0


## Nestes golpes o pano sobe menos: o limite geral deixaria passar a saia que subia 0,18 m no chute.
const TETO_DO_PANO := {"Chute": 0.145, "OverhandThrow": 0.25}


## Em toda animação do herói, saia, manto e capa abrem e balançam, mas não viram do avesso: nenhum ponto do pano
## passa de 30 cm (menos nos golpes de `TETO_DO_PANO`) acima do quadril ou do joelho mais alto daquele lado, a barra não aponta para cima, e a coxa erguida segue coberta.
func test_saia_nao_vira_para_cima() -> bool:
	await _arvore().process_frame
	var ok := true
	var casos := []
	for peso in [0.5, 0.0, 1.0]:
		casos.append(["mulher", "cima", "vestido", peso])
		for corpo in ["homem", "mulher"]:
			for peca in [["cima", "manto"], ["cima", "casaco"], ["cima", "tunica"], ["baixo", "saia"], ["extra", "capa"]]:
				casos.append([corpo, peca[0], peca[1], peso])
	for caso: Array in casos:
		var p := _pessoa("andarilho")
		p.aparencia.merge({"corpo": caso[0], "cima": "camisa", "baixo": "justa", "extra": "", "peso": caso[3]}, true)
		p.aparencia[caso[1]] = caso[2]
		var heroi := TelaInventario.heroi_de_vitrine(AparenciaHeroi.completa(p).merged(p), 1)
		_arvore().root.add_child(heroi)
		var e := _esqueleto(heroi)
		var tocador: AnimationPlayer = heroi.find_children("*", "AnimationPlayer", false, false)[0]
		var pontos := _pontos_de_pano(e, "%s_%s__cor" % [caso[1], caso[2]])
		var pior := -INF
		var onde := ""
		var barra := -1.0 # para onde aponta o pano abaixo do joelho: -1 é para baixo, 1 é para cima
		var nua := INF
		for anim in tocador.get_animation_list():
			var vira: bool = anim == "Roll" or anim.begins_with("NinjaJump")
			if caso[3] != 0.5 and not vira: # no gordo e no magro, só os que viram o corpo
				continue
			var partes := 12 if vira else 4
			tocador.play(anim)
			for i in partes:
				tocador.seek(tocador.get_animation(anim).length * i / partes, true)
				e.advance(0.1)
				await e.skeleton_updated
				var quadril := e.get_bone_global_pose(e.find_bone("J_Bip_C_Hips")).affine_inverse()
				var poses := range(e.get_bone_count()).map(func(b: int) -> Transform3D: return quadril * e.get_bone_global_pose(b))
				var junta := func(nome: String) -> Vector3: return poses[e.find_bone("J_Bip_" + nome)].origin
				for osso in ["L_PanoFrente2", "R_PanoFrente2", "L_PanoAtras2", "R_PanoAtras2"]:
					if e.get_bone_global_pose(e.find_bone("J_Bip_" + osso)).origin.y > 0.3: # abaixo disso ele está estendido no chão
						barra = maxf(barra, -poses[e.find_bone("J_Bip_" + osso)].basis.y.y)
				var coxas := [junta.call("L_UpperLeg"), junta.call("R_UpperLeg")]
				var joelhos := [junta.call("L_LowerLeg"), junta.call("R_LowerLeg")]
				var teto := {-1.0: coxas[0].y, 1.0: coxas[0].y} # na frente e atrás
				for ponta: Vector3 in joelhos + [junta.call("L_Foot"), junta.call("R_Foot")]:
					teto[signf(ponta.z)] = maxf(teto[signf(ponta.z)], ponta.y)
				var coberta := [-INF, -INF] # quanto o pano passa por fora do meio de cada coxa erguida
				for ponto: Array in pontos:
					var v := Vector3.ZERO
					for par: Array in ponto[1]:
						v += par[1] * (poses[par[0]] * par[2])
					var passa: float = v.y - teto[-1.0 if ponto[0] else 1.0] - TETO_DO_PANO.get(anim, 0.3)
					if passa > pior and (quadril.affine_inverse() * v).y > 0.3:
						pior = passa
						onde = "%s %d" % [anim, i]
					for k in 2:
						var coxa: Vector3 = joelhos[k] - coxas[k]
						var meio: Vector3 = v - coxas[k].lerp(joelhos[k], 0.5)
						if ponto[0] and absf(meio.x) < 0.1 and absf(meio.dot(coxa.normalized())) < 0.1:
							coberta[k] = maxf(coberta[k], meio.dot(Vector3(0, -coxa.z, coxa.y).normalized()))
				for k in 2:
					if caso[2] in ["manto", "vestido"] and caso[3] == 0.5 and joelhos[k].z < coxas[k].z - 0.15:
						nua = minf(nua, coberta[k])
			await _arvore().process_frame
		heroi.free()
		print("pano ", caso, ": ", pior, " m além do limite em ", onde, "; coxa a ", nua, " m do pano; barra a ", barra, "; ", pontos.size(), " pontos")
		ok = ok and pontos.size() > 50 and pior < 0.0 and barra < 0.1 and nua > 0.05
	return ok


## Na criação o mesmo herói troca de traje: o pano tem de medir a roupa nova.
func test_pano_mede_a_roupa_trocada() -> bool:
	await _arvore().process_frame
	var p := _pessoa("andarilho")
	p.aparencia.merge({"corpo": "mulher", "cima": "manto"}, true)
	var heroi := TelaInventario.heroi_de_vitrine(AparenciaHeroi.completa(p).merged(p), 1)
	_arvore().root.add_child(heroi)
	var panos: Panos = _esqueleto(heroi).find_children("*", "Panos", false, false)[0]
	var medidas := []
	for cima in ["manto", "vestido", "manto"]:
		p.aparencia.cima = cima
		AparenciaHeroi.vestir(heroi, p)
		for i in 3:
			await _arvore().process_frame
		_esqueleto(heroi).advance(0.1)
		await _esqueleto(heroi).skeleton_updated
		medidas.append(panos.aberta.PanoFrente)
		await _arvore().process_frame
	heroi.free()
	return medidas[1] > medidas[0] + 0.2 and is_equal_approx(medidas[0], medidas[2])


## Uns 120 pontos do pano que pende dos ossos dele: se são da frente, e [osso, peso, lugar no osso] de cada um.
func _pontos_de_pano(e: Skeleton3D, peca: String) -> Array:
	var saida := []
	for m: MeshInstance3D in e.find_children(peca, "MeshInstance3D", false, false):
		for s in m.mesh.get_surface_count():
			var v := m.mesh.surface_get_arrays(s)
			var por: int = v[Mesh.ARRAY_BONES].size() / v[Mesh.ARRAY_VERTEX].size()
			for i in v[Mesh.ARRAY_VERTEX].size():
				var ponto: Vector3 = v[Mesh.ARRAY_VERTEX][i]
				var partes := []
				for k in por:
					var peso: float = v[Mesh.ARRAY_WEIGHTS][i * por + k]
					var osso := _osso_do_peso(m, v[Mesh.ARRAY_BONES][i * por + k], e)
					if peso > 0.0 and osso.contains("Pano"):
						partes.append([e.find_bone(osso), peso, m.skin.get_bind_pose(v[Mesh.ARRAY_BONES][i * por + k]) * ponto])
				if partes.reduce(func(soma: float, par: Array) -> float: return soma + par[1], 0.0) > 0.99:
					saida.append([ponto.z < 0.0, partes])
	var passo := maxi(1, saida.size() / 120)
	return range(0, saida.size(), passo).map(func(i: int) -> Array: return saida[i])


## Com o tronco e as pernas cobertos não sobra saia, e o elmo esconde o adorno; tirar devolve tudo.
func test_armadura_cobre_saia_e_adorno() -> bool:
	var ok := true
	for adorno: String in ["chapeu", "capuz", "tiara", "raposa"]:
		for conjunto: String in Armadura.DADOS.conjuntos:
			var p := _pessoa("andarilho")
			p.aparencia.merge({"corpo": "mulher", "cima": "vestido", "baixo": "saia", "extra": "capa", "mascara": adorno}, true)
			var heroi := AparenciaHeroi.corpo(p)
			var equipadas := Armadura.vazia()
			for lugar in Armadura.LUGARES:
				equipadas[lugar] = "%s_%s" % [conjunto, lugar]
			var visivel := func() -> bool:
				return _esqueleto(heroi).find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool:
					return m.visible and Armadura._traco(m, _esqueleto(heroi)) == "adorno")
			var de_pano := func() -> int:
				var total := 0
				for m: MeshInstance3D in _esqueleto(heroi).find_children("*", "MeshInstance3D", false, false):
					if m.visible and String(m.name).get_slice("_", 0) in ["cima", "baixo", "extra"]:
						var f := m.mesh.get_faces()
						for i in range(0, f.size(), 3):
							total += int((f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length() > 1e-9)
				return total
			var antes: int = de_pano.call()
			ok = ok and visivel.call()
			Armadura.vestir(heroi, p, equipadas)
			var sobra: int = de_pano.call()
			if sobra > antes * 0.05 or visivel.call():
				print("sobra sob ", conjunto, " com ", adorno, ": ", sobra, " de ", antes)
				ok = false
			Armadura.vestir(heroi, p, Armadura.vazia())
			ok = ok and visivel.call() and de_pano.call() == antes
			heroi.free()
	return ok


func _faces_sem_adorno(muda: Dictionary, elmo: String) -> int:
	var p := _pessoa("andarilho")
	p.aparencia.merge({"corpo": "mulher", "penteado": "nobre", "extra": "", "cima": "camisa"}, true)
	p.aparencia.merge(muda, true)
	var heroi := AparenciaHeroi.corpo(p)
	var equipadas := Armadura.vazia()
	equipadas.cabeca = elmo
	Armadura.vestir(heroi, p, equipadas)
	var total := 0
	for m: MeshInstance3D in _esqueleto(heroi).find_children("*", "MeshInstance3D", true, false):
		if m.visible and Armadura._traco(m, _esqueleto(heroi)) != "adorno":
			total += m.mesh.get_faces().size()
	heroi.free()
	return total


## O chapéu corta o cabelo acima da aba; com o elmo no lugar dele, o corte é o do elmo e mais nenhum.
func test_elmo_no_lugar_do_chapeu_nao_deixa_falha_no_cabelo() -> bool:
	var livre := _faces_sem_adorno({"mascara": ""}, "")
	var ok := livre > 0
	for adorno: String in ["chapeu", "capuz"]:
		ok = ok and _faces_sem_adorno({"mascara": adorno}, "") < livre
		for conjunto: String in Armadura.DADOS.conjuntos:
			var id := conjunto + "_cabeca"
			ok = ok and _faces_sem_adorno({"mascara": adorno}, id) == _faces_sem_adorno({"mascara": ""}, id)
	return ok


## Peça que só cabe com outra, ou sem ela: a manga acaba dentro da braçadeira e a correia segue a roupa.
func test_nome_da_malha_diz_com_que_roupa_ela_aparece() -> bool:
	var a := {"maos": "bracadeira", "cima": "manto", "extra": "", "baixo": "", "calcado": "", "mascara": ""}
	return not AparenciaHeroi._cabe("sem_bracadeira", a) and not AparenciaHeroi._cabe("sem_manto_casaco", a) \
		and AparenciaHeroi._cabe("so_manto", a) and not AparenciaHeroi._cabe("so_casaco", a) and AparenciaHeroi._cabe("", a)


## Com o foco fora dos cartões, herói e ficha mostram o escolhido, e não a última raça por onde se passou.
func test_previa_acaba_quando_o_foco_sai_do_cartao() -> bool:
	await _arvore().process_frame
	var criacao := Criacao.new()
	_arvore().root.add_child(criacao)
	criacao.ir_para(0)
	await _arvore().process_frame
	var ok := true
	for i in criacao._cartoes.size(): # desce até sair da lista
		await _tecla(KEY_DOWN)
		var foco := _arvore().root.gui_get_focus_owner()
		ok = ok and (foco is Button and foco in criacao._cartoes) != is_same(criacao._vista, criacao.personagem)
	ok = ok and _arvore().root.gui_get_focus_owner() is Seletor
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2.ONE
	var outra: Button = criacao._cartoes[-1]
	outra.gui_input.emit(mouse)
	ok = ok and outra.has_focus() and criacao._vista.raca != criacao.personagem.raca
	var altura: Seletor = criacao._conteudo.find_children("*", "Seletor", true, false).filter(func(s: Seletor) -> bool: return s._barra != null)[0]
	mouse.position = altura._barra.get_global_transform_with_canvas() * (altura._barra.size / 2.0) # em cima da barra, e não da beira da linha
	mouse.global_position = mouse.position
	_arvore().root.push_input(mouse, true)
	ok = ok and altura.has_focus() and is_same(criacao._vista, criacao.personagem)
	criacao.free()
	return ok


func test_adorno_toma_o_lugar_do_traco_que_atravessaria() -> bool:
	var ok := true
	for caso: Array in [["draconiano", "cervo", "chifres", false], ["draconiano", "raposa", "chifres", false], ["meio_gigante", "raposa", "chifres_pedra", false], ["fera", "cervo", "orelhas_fera", false], ["fera", "tiara", "orelhas_fera", true], ["draconiano", "tiara", "chifres", true], ["draconiano", "", "chifres", true]]:
		var p := _pessoa("andarilho")
		p["raca"] = caso[0]
		p.aparencia["mascara"] = caso[1]
		var heroi := AparenciaHeroi.corpo(p)
		ok = ok and _esqueleto(heroi).find_children(caso[2] + "__*", "MeshInstance3D", true, false).is_empty() != caso[3]
		heroi.free()
	return ok


func test_parte_da_peca_depende_do_que_mais_se_veste() -> bool:
	var a := {"cima": "gibao", "baixo": "larga", "calcado": "bota_alta", "maos": "", "extra": "capa"}
	var ok := AparenciaHeroi._cabe("so_perneira_bota_alta", a) and not AparenciaHeroi._cabe("sem_perneira_bota_alta", a)
	a.calcado = "bota_curta"
	return ok and AparenciaHeroi._cabe("", a) and AparenciaHeroi._cabe("sem_perneira_bota_alta", a) and not AparenciaHeroi._cabe("so_perneira_bota_alta", a)


## Larguras medidas na imagem do palco, no lado da barra do vestido: 0,70 m no corpo comum e 0,92 m no maior.
func test_roupa_larga_cabe_no_palco_do_inventario() -> bool:
	var ok := true
	for caso: Array in [[1.0, 0.5, 0.70], [1.2, 1.0, 0.92]]:
		var p := _pessoa("andarilho")
		p.aparencia.merge(AparenciaHeroi.traje("aldea").merged({"corpo": "mulher", "mascara": "", "altura": caso[0], "peso": caso[1]}), true)
		var palco := TelaInventario.montar_palco(TelaInventario.heroi_de_vitrine(p, 1))
		var camera: Camera3D = palco.find_children("*", "Camera3D", false, false)[0]
		ok = ok and camera.position.x + camera.position.z * tan(deg_to_rad(camera.fov / 2.0)) * 475.0 / 640.0 >= caso[2]
		palco.free()
	return ok


## As animações dobram a coluna toda no osso do peito: a roupa só não se atravessa se esse peso subir por
## igual e for o mesmo na pele, no pano e no cinto.
func test_tronco_curva_por_igual_em_todas_as_camadas() -> bool:
	var certo := true
	for corpo: String in ["homem", "mulher"]:
		var roupas: Node3D = load(AparenciaHeroi.PASTA + "traje_%s.glb" % corpo).instantiate()
		var esqueleto := _esqueleto(roupas)
		var baixo := esqueleto.get_bone_global_rest(esqueleto.find_bone("J_Bip_C_Hips")).origin.y
		var alto := esqueleto.get_bone_global_rest(esqueleto.find_bone("J_Bip_C_UpperChest")).origin.y
		for malha: MeshInstance3D in roupas.find_children("*", "MeshInstance3D", true, false):
			if malha.name != "pele" and not String(malha.name).begins_with("cima_"):
				continue
			var v := malha.mesh.surface_get_arrays(0)
			var pontos: PackedVector3Array = v[Mesh.ARRAY_VERTEX]
			for i in pontos.size():
				var p := pontos[i]
				if absf(p.x) > 0.08 or p.y < baixo or p.y > alto:
					continue
				var peso := 0.0
				for k in 4:
					if _osso_do_peso(malha, v[Mesh.ARRAY_BONES][i * 4 + k], esqueleto) == "J_Bip_C_UpperChest":
						peso += v[Mesh.ARRAY_WEIGHTS][i * 4 + k]
				var esperado := clampf((p.y - baixo - 0.05) / (alto - baixo + 0.025), 0.0, 1.0)
				if absf(peso - esperado) > 0.1:
					print("    %s %s: peso %.2f a %.2f m, esperado %.2f" % [corpo, malha.name, peso, p.y, esperado])
					certo = false
					break
		roupas.free()
	return certo


func _osso_do_peso(malha: MeshInstance3D, i: int, esqueleto: Skeleton3D) -> String:
	var nome := String(malha.skin.get_bind_name(i))
	return nome if nome != "" else esqueleto.get_bone_name(malha.skin.get_bind_bone(i))


func test_mecha_da_frente_acaba_antes_do_ombro() -> bool:
	for penteado in ["longa", "nobre"]:
		var p := _pessoa("corsaria")
		p.aparencia.merge({"corpo": "mulher", "penteado": penteado}, true)
		var heroi := AparenciaHeroi.corpo(p)
		var menor := 0.0
		for malha: MeshInstance3D in heroi.find_children("cabelo", "MeshInstance3D", true, false):
			for s in malha.mesh.get_surface_count():
				for v: Vector3 in malha.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
					if v.z < -0.05:
						menor = minf(menor, v.y)
		heroi.free()
		if menor > -0.03 or menor < -0.09:
			return false
	return true



## A frente do rosto, dos olhos à boca, é um plano para a luz: a borda da sombra não cruza a boca.
func test_luz_do_rosto_nao_tem_borda_na_boca() -> bool:
	var todos: Node3D = load(AparenciaHeroi.PASTA + "rostos.glb").instantiate()
	var ok := true
	for malha: MeshInstance3D in todos.find_children("*", "MeshInstance3D", true, false):
		var dados := malha.mesh.surface_get_arrays(0)
		for i in dados[Mesh.ARRAY_VERTEX].size():
			if dados[Mesh.ARRAY_VERTEX][i].z < -0.07:
				ok = ok and dados[Mesh.ARRAY_NORMAL][i].dot(Vector3.FORWARD) > 0.999
	todos.free()
	return ok


## Lado a lado, orelha, queixo, pescoço, braço e mão são a mesma pele da frente do rosto: nenhum canal foge 8%.
func test_rosto_pescoco_e_maos_tem_a_mesma_pele() -> bool:
	var ok := true
	for corpo: String in ["homem", "mulher"]:
		for rosto: String in Personagem.DADOS.aparencia.rosto:
			var heroi := AparenciaHeroi.corpo({"raca": "humano", "aparencia": {"corpo": corpo, "rosto": rosto}})
			var tons := {}
			for malha: MeshInstance3D in heroi.find_children("*", "MeshInstance3D", true, false):
				var material := malha.get_surface_override_material(0) as ShaderMaterial
				var zona: int = material.get_shader_parameter("zona") if material and material.get_shader_parameter("zona") else 0
				if zona != 1 and zona != 2:
					continue
				var folha: Image = (material.get_shader_parameter("textura_albedo") as Texture2D).get_image()
				if folha.is_compressed():
					folha.decompress()
				var dados := malha.mesh.surface_get_arrays(0)
				for i in dados[Mesh.ARRAY_VERTEX].size():
					var uv: Vector2 = dados[Mesh.ARRAY_TEX_UV][i]
					var onde := "" if zona == 2 or uv.y > 0.5 or dados[Mesh.ARRAY_VERTEX][i].z < -0.03 else "lado"
					if zona == 2:
						var osso: int = dados[Mesh.ARRAY_BONES][i * 4]
						onde = malha.skin.get_bind_name(osso) if malha.skin.get_bind_name(osso) else (malha.get_node(malha.skeleton) as Skeleton3D).get_bone_name(malha.skin.get_bind_bone(osso))
					if onde in ["lado", "J_Bip_C_Neck", "J_Bip_L_UpperArm", "J_Bip_L_Hand"]:
						var cor := folha.get_pixelv(Vector2(fposmod(uv.x, 1.0), fposmod(uv.y, 1.0)) * Vector2(folha.get_size() - Vector2i.ONE))
						if not tons.has(onde):
							tons[onde] = [[], [], []]
						for k in 3:
							tons[onde][k].append(cor[k])
			ok = ok and tons.size() == 4
			for onde: String in tons:
				for k in 3:
					tons[onde][k].sort()
					var meio: float = tons[onde][k][tons[onde][k].size() / 2]
					if absf(meio / (Color8(244, 222, 200)[k]) - 1.0) > 0.08:
						printerr("%s %s %s canal %d: %.3f" % [corpo, rosto, onde, k, meio])
						ok = false
			heroi.free()
	return ok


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
			for passo in [0, 1, 2, 3, 4]:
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
