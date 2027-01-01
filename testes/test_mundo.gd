extends RefCounted
## Cobre o essencial do mundo contínuo (Tarefa 10). Nenhum destes testes toca em
## user://espaco_*.json: a decisão real de espaço (Mundo._decidir_espaco_inicial) só roda quando
## get_tree().current_scene == self, o que nunca acontece aqui (ver mundo/arena.gd, mesma guarda,
## e testes/rodar.gd, que nunca chama change_scene_to_file) — por isso é verificada jogando de
## verdade (ver IMPLEMENTACAO.md, "Verificação"), não neste arquivo.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	# A malha de navegação (5 polígonos) sincroniza com o NavigationServer de forma assíncrona;
	# um único physics_frame bastava para o quadro único da arena, mas é curto demais aqui quando
	# a suíte inteira já está rodando há um tempo.
	for i in 5:
		await _arvore().physics_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	return {"mundo": mundo, "jogador": jogador}

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func test_local_de_identifica_regioes() -> bool:
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	var firstia_ok := mundo.local_de(Vector3(0.0, 0.0, 0.0)) == "firstia"
	var campos_ok := mundo.local_de(Vector3(0.0, 0.0, 80.0)) == "campos"
	var borda_ok := mundo.local_de(Vector3(0.0, 0.0, 200.0)) == "borda"
	var fundo_ok := mundo.local_de(Vector3(0.0, 0.0, 330.0)) == "fundo"
	var clareira_ok := mundo.local_de(Mundo.PONTO_CLAREIRA) == "clareira"
	mundo.free()
	return firstia_ok and campos_ok and borda_ok and fundo_ok and clareira_ok

func test_queda_volta_ao_chao() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	await _arvore().physics_frame # garante _ultima_posicao_segura já capturada no chão
	var segura: Vector3 = jogador.global_position
	var vida_antes := jogador.vida
	jogador.global_position.y = -25.0
	jogador.velocity = Vector3.ZERO
	await _arvore().physics_frame
	await _arvore().physics_frame
	var voltou := jogador.global_position.y > -1.0 and jogador.global_position.distance_to(segura) < 1.0
	# "Sem perder vida" do critério original não era verificado de fato — hoje nada causa dano de
	# queda, mas o teste não falharia se alguém adicionasse.
	var sem_perder_vida := jogador.vida == vida_antes
	await _destruir(mundo)
	return voltou and sem_perder_vida

func test_espaco_para_comecar_nunca_sobrescreve() -> bool:
	# Puro (Mundo._espaco_para_comecar), sem tocar em disco: cobre a decisão sem risco a nenhum
	# user://espaco_*.json real — Jogo.nova(ESPACO_MAXIMO) como último recurso apagaria um save de
	# verdade no próximo Jogo.salvar().
	var mundo: Mundo = Mundo.new()
	var novo_jogo := mundo._espaco_para_comecar([]) == Jogo.ESPACO_MINIMO
	var pula_ilegivel := mundo._espaco_para_comecar([1]) == 2
	# "Todos ilegíveis": os três têm algum arquivo (principal ou .bak) mas nenhum carregou — nenhum
	# espaço é seguro, toca sem salvar.
	var sem_salvamento := mundo._espaco_para_comecar([1, 2, 3]) == 0
	mundo.free()
	return novo_jogo and pula_ilegivel and sem_salvamento

func test_carrega_primeiro_disponivel_pula_ilegivel_e_para_no_bom() -> bool:
	# A versão antiga só tentava o espaço 1, e só se o arquivo principal dele existisse —
	# ignorando o .bak (Salvamento.carregar já cobre) e os espaços 2/3. Callable injetado em vez de
	# Jogo.carregar: cobre "só .bak" (carregar(1) simplesmente devolve
	# true, do jeito que Jogo.carregar/Salvamento.carregar já fariam de verdade) e "1 ilegível com 2
	# bom" sem tocar em nenhum user://espaco_*.json real.
	var mundo: Mundo = Mundo.new()
	var tentativas: Array[int] = []
	var carregar_1_ilegivel_2_bom := func(espaco: int) -> bool:
		tentativas.append(espaco)
		return espaco == 2
	var carregou := mundo._carregar_primeiro_disponivel(carregar_1_ilegivel_2_bom)
	var parou_no_2 := tentativas == [1, 2] # nunca tenta o 3 depois de achar o 2
	tentativas.clear()
	var so_bak := func(espaco: int) -> bool:
		tentativas.append(espaco)
		return espaco == 1 # "só .bak": carregar(1) já devolve true (Salvamento.carregar cobre)
	var carregou_so_bak := mundo._carregar_primeiro_disponivel(so_bak)
	var parou_no_1 := tentativas == [1]
	tentativas.clear()
	var todos_ilegiveis := func(_espaco: int) -> bool:
		tentativas.append(_espaco)
		return false
	var nenhum_carregou := not mundo._carregar_primeiro_disponivel(todos_ilegiveis)
	var tentou_os_tres := tentativas == [1, 2, 3]
	mundo.free()
	return carregou and parou_no_2 and carregou_so_bak and parou_no_1 and nenhum_carregou and tentou_os_tres

func test_relogio_avanca_jogando_de_verdade() -> bool:
	# Só o _physics_process de Mundo avança o relógio agora, e só quando current_scene == self
	# (mesma guarda do F4 e da decisão de espaço) — por isso o teste
	# precisa tornar o mundo a cena de verdade em vez de chamar relogio.avancar() direto.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var ceu := mundo.get_node("Ceu")
	Jogo.partida.relogio.segundos = Relogio.INICIO_NOITE - Ceu.TRANSICAO + 1.0 # zona sensível do fade
	Jogo.partida.relogio.dia = 1
	var segundos_antes: float = Jogo.partida.relogio.segundos
	var fator_antes: float = ceu._fator_noite(segundos_antes)
	var cena_anterior := _arvore().current_scene
	_arvore().current_scene = mundo
	await _avancar(2.0)
	_arvore().current_scene = cena_anterior
	var segundos_depois: float = Jogo.partida.relogio.segundos
	var fator_depois: float = ceu._fator_noite(segundos_depois)
	var tempo_passou := segundos_depois > segundos_antes + 1.5 # ~2 s de physics_frame, não um epsilon
	var fator_mudou := fator_depois > fator_antes
	await _destruir(mundo)
	return tempo_passou and fator_mudou

func test_relogio_nao_avanca_fora_da_cena_de_verdade() -> bool:
	# Controle negativo do teste acima: duas instâncias de Mundo em teste (nenhuma current_scene) —
	# nenhuma deveria avançar o relógio da mesma Partida compartilhada.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var antes := Jogo.partida.relogio.segundos
	await _avancar(1.0)
	var nao_avancou := Jogo.partida.relogio.segundos == antes
	await _destruir(mundo)
	return nao_avancou

func test_derrota_volta_a_pousada() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var hud: HUD = mundo.get_node("HUD")
	Jogo.partida.inventario.ouro = 100
	jogador.receber_golpe(9999, jogador)
	var ouro_ok := Jogo.partida.inventario.ouro == 90
	var vida_ok := jogador.vida == jogador.vida_maxima
	var pousada: Vector3 = mundo.get_node("Firstia/PontoPousada").global_position
	var posicao_ok := jogador.global_position.distance_to(pousada) < 0.5
	# Com o HUD vinculado, a barra de vida precisa voltar a cheia depois da derrota
	# (curar_completamente já emite vida_mudou — só faltava alguém escutando).
	await _arvore().process_frame
	var barra_cheia_ok := hud._barra_vida.value == hud._barra_vida.max_value
	await _destruir(mundo)
	return ouro_ok and vida_ok and posicao_ok and barra_cheia_ok

func test_hud_vinculado_ao_jogador_no_mundo() -> bool:
	# HUD.vincular() só era chamado em arena.gd — no mundo o HUD ficava com _jogador nulo pra
	# sempre (hud.gd:111-113), a barra de vida sempre cheia e o
	# clarão de dano nunca disparava, por mais que o jogador apanhasse de verdade.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var hud: HUD = mundo.get_node("HUD")
	await _arvore().process_frame # HUD._process lê jogador.vida/folego/energia a cada quadro
	var cheia_antes := hud._barra_vida.value == hud._barra_vida.max_value
	jogador.receber_golpe(20, jogador)
	await _arvore().process_frame
	var barra_caiu := hud._barra_vida.value == float(jogador.vida) and hud._barra_vida.value < hud._barra_vida.max_value
	var flash_disparou := hud._tween_dano != null
	await _destruir(mundo)
	return cheia_antes and barra_caiu and flash_disparou

## A câmera para de desenhar logo depois da neblina: antes disso sumiria coisa à vista; muito depois, é desperdício.
func test_camera_alcanca_so_ate_a_neblina() -> bool:
	var cena := await _preparar_mundo()
	var ceu: Ceu = cena["mundo"].get_node("Ceu")
	var camera := (cena["mundo"] as Node3D).get_viewport().get_camera_3d()
	var alcances: Array[float] = []
	var ok := true
	for z in [100.0, 330.0]: # campos e fundo da mata
		camera.global_position = Vector3(0.0, 5.0, z)
		ceu._atualizar(300.0)
		var fim: float = ceu._ambiente.environment.fog_depth_end
		ok = ok and camera.far > fim and camera.far < fim * 1.5
		alcances.append(camera.far)
	await _destruir(cena["mundo"])
	return ok and alcances[0] > 460.0 and alcances[1] < 150.0
