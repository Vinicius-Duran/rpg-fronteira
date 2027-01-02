extends RefCounted
## Redcap, Lobo Jovem e Packhound: o que todos fazem e o que só cada um faz.

const NOVAS: Array[String] = ["redcap", "lobo_jovem", "packhound", "javali", "pantera", "tigre", "slime_verde", "mantis", "serpente"]

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> Dictionary:
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	await _arvore().process_frame
	arena.get_node("Goblin").free()
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	jogador.global_position = Vector3(0.3, 0.0, 0.0) # na origem exata coincide com o destino inicial do agente, e ninguém pede rota
	await _avancar(0.5) # a navegação da arena entra no mapa
	return {"jogador": jogador, "arena": arena}

func _criar(arena: Node3D, id: String, ponto: Vector3) -> Criatura:
	var criatura: Criatura = Grupo.cena_de(id).instantiate()
	criatura.position = ponto
	arena.add_child(criatura)
	return criatura

func _destruir(arena: Node) -> void:
	arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

## Espera até `segundos` pela condição; falso se ela não vier.
func _ate(condicao: Callable, segundos: float) -> bool:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		if condicao.call():
			return true
		await _arvore().physics_frame
	return condicao.call()

func _vira_heroi(jogador: Jogador, para: Vector3) -> void:
	jogador._visual.rotation.y = atan2(-para.x, -para.z)

func test_cada_uma_persegue_avisa_acerta_apanha_e_morre() -> bool:
	for id in NOVAS:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		var c := _criar(cena["arena"], id, Vector3(0, 0, 6))
		if c is Packhound:
			c.ja_uivou = true
		if c is Mantis:
			c.estado = "perseguindo"
		var correu := await _ate(func() -> bool: return c._anim.current_animation == "Running_A", 2.0)
		var avisou := await _ate(func() -> bool: return c._anim.current_animation == "Block", 4.0)
		var vida := jogador.vida
		var acertou := await _ate(func() -> bool: return jogador.vida < vida, 1.5)
		await _ate(func() -> bool: return c.estado == "preparando", 5.0)
		c.receber_golpe(5, jogador, true)
		var sentiu := c.estado == "ferido" and c._anim.current_animation == "Hit_A"
		c.receber_golpe(9999, jogador, true)
		var caiu := c.estado == "morto" and c._anim.current_animation == "Death_A"
		await _destruir(cena["arena"])
		if not (correu and avisou and acertou and sentiu and caiu):
			print(id, " correu ", correu, " avisou ", avisou, " acertou ", acertou, " sentiu ", sentiu, " caiu ", caiu)
			return false
	return true

func test_sair_do_lugar_depois_do_lampejo_livra_do_golpe() -> bool:
	for id in NOVAS:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		var c := _criar(cena["arena"], id, Vector3(0, 0, 1.7))
		if c is Packhound:
			c.ja_uivou = true
		if c is Mantis:
			c.estado = "perseguindo"
		c.rotation.y = PI
		var lampejo := func() -> bool: return c.estado == "preparando" and c._tempo_estado >= float(c._dados["preparacao"]) - 0.3
		var preparou := await _ate(lampejo, 4.0)
		var vida := jogador.vida
		jogador.global_position = c.global_position + c.global_basis.x * 2.2
		var golpeou := await _ate(func() -> bool: return c.estado == "atacando", 1.0)
		var ileso := jogador.vida == vida
		await _destruir(cena["arena"])
		if not (preparou and golpeou and ileso):
			print(id, " preparou ", preparou, " golpeou ", golpeou, " ileso ", ileso)
			return false
	return true

func test_cada_modelo_cabe_no_orcamento_e_tem_os_clipes() -> bool:
	for id in NOVAS:
		var c: Criatura = Grupo.cena_de(id).instantiate()
		var triangulos := 0
		for malha: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			triangulos += malha.mesh.get_faces().size() / 3
			var textura := (malha.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture
			if textura.get_width() > 1024 or textura.get_height() > 1024:
				return false
		var anim: AnimationPlayer = c.find_child("AnimationPlayer", true, false)
		var clipes := ["Idle", "Running_A", "Block", "1H_Melee_Attack_Slice_Horizontal", "Hit_A", "Hit_B", "Death_A"]
		var tem := clipes.all(func(n: String) -> bool: return anim.has_animation(n))
		c.free()
		if triangulos > 8000 or not tem:
			print(id, " ", triangulos, " ", tem)
			return false
	return true

func test_lobos_cercam_e_mordem_pelas_costas() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	_vira_heroi(jogador, Vector3(0, 0, 1))
	var lobos: Array[Criatura] = []
	for x in [-1.5, 0.0, 1.5]: # chegam os três pela frente
		lobos.append(_criar(cena["arena"], "lobo_jovem", Vector3(x, 0, 6.5)))
	var quem_morde := func() -> bool: return lobos.any(func(l: Criatura) -> bool: return l.estado == "preparando")
	var mordeu := await _ate(quem_morde, 5.5) # antes de a paciência acabar
	var por_tras := true
	var maior_vao := 0.0
	var angulos: Array[float] = []
	for l: LoboJovem in lobos:
		if l.estado == "preparando":
			por_tras = por_tras and l.pelas_costas()
		angulos.append(atan2(l.global_position.x, l.global_position.z))
	angulos.sort()
	for i in 3:
		maior_vao = maxf(maior_vao, angulos[(i + 1) % 3] - angulos[i] + (TAU if i == 2 else 0.0))
	await _destruir(cena["arena"])
	if not (mordeu and por_tras and maior_vao < deg_to_rad(215)):
		print("mordeu ", mordeu, " por trás ", por_tras, " vão ", rad_to_deg(maior_vao))
		return false
	return true

func test_encarar_o_lobo_segura_a_mordida() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var lobo := _criar(cena["arena"], "lobo_jovem", Vector3(0, 0, 4)) as LoboJovem
	var outro := _criar(cena["arena"], "lobo_jovem", Vector3(0.0, 0, 5.5)) as LoboJovem
	var mordeu := false
	for i in ceili(4.0 * Engine.physics_ticks_per_second):
		_vira_heroi(jogador, lobo.global_position - jogador.global_position)
		mordeu = mordeu or lobo.estado == "preparando"
		outro.estado = "parado" # só companhia
		await _arvore().physics_frame
	var impaciente := await _ate(func() -> bool:
		_vira_heroi(jogador, lobo.global_position - jogador.global_position)
		outro.estado = "parado"
		return lobo.estado == "preparando", 5.0)
	await _destruir(cena["arena"])
	return not mordeu and impaciente

func test_redcap_acelera_a_cada_companheiro_morto() -> bool:
	var cena := await _preparar()
	var trio: Array[Redcap] = []
	for x in [-6.0, 0.0, 6.0]:
		trio.append(_criar(cena["arena"], "redcap", Vector3(x, 0, 8)) as Redcap)
	var de_fora := _criar(cena["arena"], "lobo_jovem", Vector3(-8, 0, -8))
	var ritmos: Array[float] = [float(trio[2]._dados["velocidade"])]
	var preparos: Array[float] = [float(trio[2]._dados["preparacao"])]
	for i in 2:
		trio[i].receber_golpe(9999, cena["jogador"], true)
		trio[i].receber_golpe(9999, cena["jogador"], true) # o morto não conta duas vezes
		ritmos.append(float(trio[2]._dados["velocidade"]))
		preparos.append(float(trio[2]._dados["preparacao"]))
	var so_redcaps := is_equal_approx(float(de_fora._dados["velocidade"]), 5.6)
	for i in 5:
		trio[2].enfurecer()
	# Mesmo na fúria máxima o lampejo ainda cabe no aviso.
	var legivel := float(trio[2]._dados["preparacao"]) > Monstro.ANTECEDENCIA_AVISO and trio[2].furia == 3
	await _destruir(cena["arena"])
	return ritmos[0] < ritmos[1] and ritmos[1] < ritmos[2] and preparos[0] > preparos[1] and preparos[1] > preparos[2] and so_redcaps and legivel

func _matilha(arena: Node) -> int:
	return arena.get_children().filter(func(n: Node) -> bool: return n is Packhound).size()

func test_uivo_do_packhound_chama_a_matilha_uma_vez() -> bool:
	var cena := await _preparar()
	var c := _criar(cena["arena"], "packhound", Vector3(0, 0, 8)) as Packhound
	var uivou := await _ate(func() -> bool: return c.estado == "uivando", 1.0)
	await _avancar(1.0)
	var ainda_so := _matilha(cena["arena"]) == 1
	var veio := await _ate(func() -> bool: return _matilha(cena["arena"]) == 4, 3.0)
	await _avancar(3.0)
	var so_uma := _matilha(cena["arena"]) == 4
	for m: Node in cena["arena"].get_children(): # e quem veio nunca chama mais ninguém
		if m is Packhound and m != c:
			m.estado = "parado"
			m.acordar()
			so_uma = so_uma and m.estado == "perseguindo"
	await _destruir(cena["arena"])
	return uivou and ainda_so and veio and so_uma

func test_golpe_cala_o_uivo() -> bool:
	for como: String in ["golpe", "leve", "aparo"]:
		var cena := await _preparar()
		var c := _criar(cena["arena"], "packhound", Vector3(0, 0, 8)) as Packhound
		await _ate(func() -> bool: return c.estado == "uivando", 1.0)
		await _avancar(1.0)
		if como == "aparo":
			c.atordoar(0.5)
		else:
			c.receber_golpe(5, cena["jogador"], como == "golpe")
		await _avancar(3.5)
		var calado := _matilha(cena["arena"]) == 1 and not is_instance_valid(c._voz)
		await _destruir(cena["arena"])
		if not calado:
			print("não calou: ", como)
			return false
	return true

func test_investida_do_javali_e_reta_e_so_acerta_quem_fica() -> bool:
	for sai: bool in [true, false]:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		jogador.global_position = Vector3(0, 0, 3)
		var c := _criar(cena["arena"], "javali", Vector3(0, 0, -5)) as Javali
		c._descanso_investida = 0.0
		var investiu := await _ate(func() -> bool: return c.estado == "investindo", 4.0)
		var vida := jogador.vida
		if sai:
			jogador.global_position = Vector3(2.5, 0, 3)
		await _ate(func() -> bool: return c.estado != "investindo", 2.0)
		var certo := jogador.vida == vida if sai else jogador.vida < vida
		var reta := absf(c.global_position.x) < 0.3
		await _destruir(cena["arena"])
		if not (investiu and certo and reta):
			print("sai ", sai, " investiu ", investiu, " certo ", certo, " reta ", reta)
			return false
	return true

func test_javali_bate_na_parede_e_fica_tonto() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(0, 0, 8.5)
	var c := _criar(cena["arena"], "javali", Vector3(0, 0, 1)) as Javali
	c._descanso_investida = 0.0
	await _ate(func() -> bool: return c.estado == "investindo", 4.0)
	jogador.global_position = Vector3(3.0, 0, 8.5)
	var tonto := await _ate(func() -> bool: return c.estado == "atordoado", 2.0)
	var aberto := c.aproveitar_atordoado()
	await _destruir(cena["arena"])
	return tonto and aberto

func test_pantera_some_acende_os_olhos_pelas_costas_e_salta() -> bool:
	for sai: bool in [true, false]:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		_vira_heroi(jogador, Vector3(0, 0, 1))
		var c := _criar(cena["arena"], "pantera", Vector3(0, 0, 6)) as Pantera
		c._descanso_emboscada = 0.0
		var sumiu := await _ate(func() -> bool: return c.estado == "sombra", 2.0)
		var apagada: bool = c._malhas_visuais[0].get_instance_shader_parameter("presenca") < 0.05 and c._olhos.albedo_color.a < 0.05
		var avisou := await _ate(func() -> bool: return c.estado == "espreita", 4.0)
		var por_tras := (c.global_position - jogador.global_position).dot(jogador.direcao_frente()) < 0.0
		await _avancar(0.3)
		var acesa: bool = c._olhos.albedo_color.a == 1.0 and c._olhos.albedo_color.r > 2.0
		var saltou := await _ate(func() -> bool: return c.estado == "saltando", 1.5)
		var vida := jogador.vida
		if sai:
			jogador.global_position += c.global_basis.x * 3.0
		await _ate(func() -> bool: return c.estado != "saltando", 1.5)
		var certo := jogador.vida == vida if sai else jogador.vida < vida
		await _destruir(cena["arena"])
		if not (sumiu and apagada and avisou and por_tras and acesa and saltou and certo):
			print("sai ", sai, [sumiu, apagada, avisou, por_tras, acesa, saltou, certo])
			return false
	return true

func test_golpe_revela_a_pantera() -> bool:
	var cena := await _preparar()
	var c := _criar(cena["arena"], "pantera", Vector3(0, 0, 6)) as Pantera
	c._descanso_emboscada = 0.0
	await _ate(func() -> bool: return c.estado == "sombra", 2.0)
	c.receber_golpe(5, cena["jogador"], true)
	var visivel: bool = c._malhas_visuais[0].get_instance_shader_parameter("presenca") == 1.0
	var sentiu := c.estado == "ferido"
	await _destruir(cena["arena"])
	return visivel and sentiu

func test_cabecas_do_tigre_mordem_em_tempos_diferentes() -> bool:
	for calado: bool in [false, true]:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		var c := _criar(cena["arena"], "tigre", Vector3(0, 0, 2.2)) as Tigre
		c.rotation.y = PI
		var vida := jogador.vida
		var primeira := await _ate(func() -> bool: return jogador.vida < vida, 4.0)
		vida = jogador.vida
		await _avancar(0.3)
		var so_uma := jogador.vida == vida
		if calado:
			c.atordoar(1.2)
		var segunda := await _ate(func() -> bool: return jogador.vida < vida, 0.9)
		var ossos := c._esqueleto.find_bone("b_Head") >= 0 and c._esqueleto.find_bone("c_Head") >= 0
		await _destruir(cena["arena"])
		if not (primeira and so_uma and ossos and segunda != calado):
			print("calado ", calado, [primeira, so_uma, segunda, ossos])
			return false
	return true

func _slimes(arena: Node) -> Array:
	return arena.get_children().filter(func(n: Node) -> bool: return n is SlimeVerde and n.estado != "morto")

func test_slime_cortado_divide_se_uma_vez() -> bool:
	var cena := await _preparar()
	var c := _criar(cena["arena"], "slime_verde", Vector3(0, 0, 4)) as SlimeVerde
	cena["jogador"].ferir(c, 9999, true, Color.WHITE, 1.0, true)
	await _avancar(0.2)
	var menores := _slimes(cena["arena"])
	var dois := menores.size() == 2 and menores.all(func(s: SlimeVerde) -> bool: return s.id == SlimeVerde.FILHOTE and s.vida < 30 and s.raio() < c.raio())
	await _avancar(0.6)
	var separados: bool = dois and menores[0].global_position.distance_to(menores[1].global_position) > 1.0
	for s: SlimeVerde in menores:
		cena["jogador"].ferir(s, 9999, true, Color.WHITE, 1.0, true)
	await _avancar(0.2)
	var acabou := _slimes(cena["arena"]).is_empty()
	await _destruir(cena["arena"])
	if not (dois and separados and acabou):
		print([dois, separados, acabou])
	return dois and separados and acabou

## Golpe de verdade com cada arma, e magia com a espada na mão: só a lâmina que toca o corpo divide.
func test_so_lamina_divide_o_slime() -> bool:
	var ok := true
	for caso: Array in [["espada", "perto", 2], ["laminas", "perto", 2], ["espada_longa", "perto", 2], ["machado", "perto", 2], ["lanca", "perto", 0], ["punhos", "perto", 0], ["arco", "longe", 0], ["cajado", "longe", 0], ["espada", "magia", 0]]:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		var c := _criar(cena["arena"], "slime_verde", Vector3(0, 0, 4)) as SlimeVerde
		c.vida = 1
		jogador._arma = caso[0]
		if caso[1] == "magia":
			jogador.ferir(c, 50, true)
		else:
			jogador.acertar_monstro(jogador._golpes.leve1, 0.0, c, Vector3.BACK, c.global_position, caso[1] == "perto")
		await _avancar(0.2)
		var menores := _slimes(cena["arena"]).size()
		if menores != caso[2] or c.estado != "morto":
			print(caso, " filhotes: ", menores, " ", c.estado)
			ok = false
		await _destruir(cena["arena"])
	return ok

func test_borda_da_poca_do_slime_some() -> bool:
	var cena := await _preparar()
	var c := _criar(cena["arena"], "slime_verde", Vector3(0, 0, 4)) as SlimeVerde
	var antes: float = c._gel.get_shader_parameter("contorno")
	c.receber_golpe(9999, cena["jogador"], true)
	await _arvore().create_timer(0.8).timeout
	var depois: float = c._gel.get_shader_parameter("contorno")
	await _destruir(cena["arena"])
	return antes == 1.0 and depois == 0.0

func test_mantis_finge_ser_planta_ate_chegarem_perto() -> bool:
	for como: String in ["perto", "golpe"]:
		var cena := await _preparar()
		var jogador: Jogador = cena["jogador"]
		var c := _criar(cena["arena"], "mantis", Vector3(0, 0, 7)) as Mantis
		await _avancar(1.0)
		var fingiu := c.disfarcada() and c._anim.current_animation == "Planta" and c._olhos.albedo_color.a == 0.0 # já dentro da percepção dos outros
		if como == "perto":
			jogador.global_position = Vector3(0, 0, 3.6)
		else:
			c.receber_golpe(5, jogador, true)
		var saltou := await _ate(func() -> bool: return c._anim.current_animation == "Desperta" and c._olhos.albedo_color.a == 1.0, 0.5)
		var atacou := await _ate(func() -> bool: return c.estado == "preparando", 4.0)
		await _destruir(cena["arena"])
		if not (fingiu and saltou and atacou):
			print(como, [fingiu, saltou, atacou])
			return false
	return true

func test_serpente_ferida_engole_coelho_e_se_cura() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador.invulneravel = true if "invulneravel" in jogador else false
	var s := _criar(cena["arena"], "serpente", Vector3(0, 0, 5)) as Serpente
	var coelho: Coelho = Grupo.cena_de("coelho").instantiate()
	coelho.position = Vector3(6, 0, 6)
	cena["arena"].add_child(coelho)
	await _avancar(0.3)
	s.receber_golpe(s.vida_maxima / 2, jogador, false)
	var ferida := s.vida
	var cacou := await _ate(func() -> bool: return s.estado == "cacando", 2.0)
	var pegou := await _ate(func() -> bool: return is_instance_valid(coelho) and coelho.estado == "morto", 8.0)
	var curou := await _ate(func() -> bool: return s.vida > ferida and s._corpo.caroco > -8.0, 2.0)
	await _avancar(0.1)
	var sumiu := not is_instance_valid(coelho)
	await _destruir(cena["arena"])
	if not (cacou and pegou and curou and sumiu):
		print([cacou, pegou, curou, sumiu])
	return cacou and pegou and curou and sumiu

func test_golpe_faz_a_serpente_cuspir_o_coelho() -> bool:
	var cena := await _preparar()
	var s := _criar(cena["arena"], "serpente", Vector3(0, 0, 8)) as Serpente
	var coelho: Coelho = Grupo.cena_de("coelho").instantiate()
	coelho.position = Vector3(1.5, 0, 9)
	cena["arena"].add_child(coelho)
	await _avancar(0.2)
	s.vida = 50
	s.estado = "perseguindo"
	var pegou := await _ate(func() -> bool: return s.estado == "engolindo" and coelho.estado == "morto", 6.0)
	s.receber_golpe(5, cena["jogador"], true)
	var parou := s.estado == "ferido" and s.vida == 45
	await _avancar(1.5)
	var ficou := is_instance_valid(coelho) and s.vida == 45
	await _destruir(cena["arena"])
	return pegou and parou and ficou

func test_corpo_da_serpente_segue_o_caminho_e_apanha_inteiro() -> bool:
	var cena := await _preparar()
	var s := _criar(cena["arena"], "serpente", Vector3(0, 0, 9)) as Serpente
	await _avancar(1.2)
	await _arvore().process_frame
	var nos := s._corpo._nos
	var cauda := nos[nos.size() - 1]
	var inteiro := nos.size() == 16
	for k in nos.size() - 1:
		inteiro = inteiro and absf(nos[k].distance_to(nos[k + 1]) - CorpoSerpente.ANEL * s._esqueleto.global_basis.get_scale().x) < 0.01
	var atras := cauda.z > s.global_position.z + 0.8
	var perto := s.ponto_perto(cauda).distance_to(cauda) < 1.1
	await _destruir(cena["arena"])
	if not (inteiro and atras and perto):
		print([inteiro, atras, perto, cauda, s])
	return inteiro and atras and perto

## A cabeça dobra a ponta do muro; o corpo, que vem atrás cortando caminho, tem de dar a mesma volta.
func test_corpo_da_serpente_nao_atravessa_muro() -> bool:
	var cena := await _preparar()
	var muro := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(8.0, 3.0, 0.8)
	muro.add_child(forma)
	muro.position = Vector3(-4.0, 1.5, 12.0) # vai de x = -8 a 0
	cena["arena"].add_child(muro)
	var s := _criar(cena["arena"], "serpente", Vector3(-3, 0, 14)) as Serpente
	s.set_physics_process(false)
	await _avancar(0.2)
	var conta := {"dentro": 0, "medidas": 0}
	s._esqueleto.skeleton_updated.connect(func() -> void: # só aqui a pose já tem o corpo da corda
		for osso in s._corpo._ossos:
			var p: Vector3 = s._esqueleto.global_transform * s._esqueleto.get_bone_global_pose(osso).origin
			conta["medidas"] += 1
			if p.x < 0.0 and p.x > -8.0 and absf(p.z - 12.0) < 0.4:
				conta["dentro"] += 1)
	for alvo: Vector3 in [Vector3(0.6, 0, 13.2), Vector3(0.6, 0, 11.0), Vector3(-5, 0, 10.9)]:
		while s.global_position.distance_to(alvo) > 0.05:
			s.rotation.y = lerp_angle(s.rotation.y, atan2(alvo.x - s.global_position.x, alvo.z - s.global_position.z), 0.25)
			s.global_position = s.global_position.move_toward(alvo, 0.07)
			await _arvore().physics_frame
			await _arvore().process_frame
	await _destruir(cena["arena"])
	if conta["dentro"] > 0:
		print("anéis dentro do muro: ", conta)
	return conta["dentro"] == 0 and conta["medidas"] > 1000

## O combate com goblin e bruto já estava no ponto: trocar o modelo não pode mudar número, corpo nem tempo.
func test_goblin_e_bruto_mudam_de_cara_e_nao_de_luta() -> bool:
	var de_antes := {
		"goblin": {"numeros": {"vida": 55, "dano": 12, "velocidade": 4.2, "alcance": 1.8, "preparacao": 0.5, "intervalo": 1.5}, "corpo": Vector2(0.3, 1.35), "variantes": 3},
		"bruto": {"numeros": {"vida": 160, "dano": 28, "velocidade": 2.8, "alcance": 2.4, "preparacao": 0.9, "intervalo": 2.2, "atordoa_no_maximo": 1.2}, "corpo": Vector2(0.63, 2.83), "variantes": 2},
	}
	for id: String in de_antes:
		var esperado: Dictionary = de_antes[id]
		for i: int in esperado["variantes"]:
			var cena := await _preparar()
			var jogador: Jogador = cena["jogador"]
			var m: GoblinComum = Grupo.cena_de(id).instantiate()
			m.position = Vector3(0.3, 0, 1.5)
			m.variante = i
			cena["arena"].add_child(m)
			var ok := Vector2(m.raio(), m.altura()).is_equal_approx(esperado["corpo"])
			for chave: String in esperado["numeros"]:
				ok = ok and is_equal_approx(float(m._dados[chave]), float(esperado["numeros"][chave]))
			ok = ok and await _ate(func() -> bool: return m.estado == "preparando", 2.0)
			var vida := jogador.vida
			var antes := Engine.get_physics_frames()
			ok = ok and await _ate(func() -> bool: return jogador.vida < vida, 2.0)
			var levou := float(Engine.get_physics_frames() - antes) / Engine.physics_ticks_per_second
			ok = ok and absf(levou - float(esperado["numeros"]["preparacao"])) < 0.05 and m._anim.current_animation == "1H_Melee_Attack_Slice_Horizontal" and m._anim.speed_scale == 1.0
			await _destruir(cena["arena"])
			if not ok:
				print(id, " ", i, " levou ", levou)
				return false
	return true

func test_vizinhos_de_grupo_nunca_saem_iguais() -> bool:
	var cena := await _preparar()
	var ok := true
	for id: String in ["goblin", "bruto"]:
		var caras: Array[int] = []
		for i in 4:
			var m: GoblinComum = Grupo.cena_de(id).instantiate()
			m.position = Vector3(3.0 * i, 0, 9)
			cena["arena"].add_child(m)
			ok = ok and (caras.is_empty() or caras[-1] != m.variante)
			caras.append(m.variante)
	await _destruir(cena["arena"])
	return ok
