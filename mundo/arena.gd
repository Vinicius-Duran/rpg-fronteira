extends Node3D
## Malha de navegação simples cobrindo o chão plano da arena, para o `NavigationAgent3D` dos
## monstros perseguirem o jogador. O chão é um único quadrado sem obstáculos, então um único
## polígono retangular já basta — não precisa da ferramenta de bake do editor.

const CENA_GOBLIN := preload("res://atores/monstro.tscn")
const CENA_COELHO := preload("res://atores/coelho.tscn")
const CENA_BRUTO := preload("res://atores/bruto.tscn")
const LIMITE_ARENA := 9.0
# F6 alterna entre estes dois jogos de habilidades, para testar todas sem comprar.
const EQUIPAMENTOS := [
	[["respiracao_agua", "shunpo", "chidori", "getsuga"], "kamehameha"],
	[["azul", "segunda_marcha", "shunpo", "chidori"], "vazio_ilimitado"],
]
const NIVEL_DE_TREINO := 6 # libera pulo duplo, ataque aéreo e pairar
const DISTANCIA_MINIMA_SPAWN := 4.0
const ESPACO_ENTRE_MONSTROS := 1.5 # dois corpos no mesmo ponto são arremessados pela física

@onready var _hud: HUD = $HUD

var _equipamento: int = -1
var _rotulo: Label

func _ready() -> void:
	var regiao := NavigationRegion3D.new()
	var malha := NavigationMesh.new()
	var limite := 9.5
	malha.vertices = PackedVector3Array([
		Vector3(-limite, 0.0, -limite), Vector3(limite, 0.0, -limite),
		Vector3(limite, 0.0, limite), Vector3(-limite, 0.0, limite),
	])
	malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	regiao.navigation_mesh = malha
	add_child(regiao)
	_hud.vincular(get_tree().get_first_node_in_group("jogador"))
	add_to_group("arena") # ver Tela.pode_abrir
	# Só quando a arena é a cena de verdade em jogo (run/main_scene, ou o jogo exportado) — nunca
	# quando um teste instancia a cena na mão (ver testes/test_golpes.gd, test_jogador.gd,
	# test_habilidades.gd): um goblin extra perseguindo o jogador sem ninguém chamar `paralisar()`
	# contaminaria as medições de dano, energia e tempo deles — e um teste de `test_arena.gd` que
	# conta "tudo que não é o goblin inicial" quebraria ao achar também estes extras.
	if get_tree().current_scene == self:
		var goblin_inicial := get_tree().get_first_node_in_group("monstros") as Monstro
		if goblin_inicial:
			goblin_inicial.morreu.connect(_chamar_tres_goblins)
		_criar_rotulo_teclas()
		_trocar_equipamento()

# Tarefa 9, code review do ciclo 1 (achados 1 e 2): colocar coelho/bruto/grupo fixos em
# arena.tscn quebrava de dois jeitos numa arena de 20x20 — um membro da formação (raio 3 m)
# nascia fora da parede (z=-11, parede em z=-10), e qualquer ponto fixo acabava dentro dos 12 m
# de PERCEPCAO do jogador assim que a luta se movia. Em vez de posição fixa, F1/F2/F3 invocam sob
# demanda, a uma distância segura do jogador NO MOMENTO da tecla (reaproveita `_posicao_spawn`,
# que já garante parede/canto/distância mínima) — o começo (1 goblin, depois 3) e o F5 continuam
# exatamente como eram.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_F1:
			_invocar_avulso(CENA_COELHO)
		KEY_F2:
			_invocar_avulso(CENA_BRUTO)
		KEY_F3:
			_invocar_grupo_de_teste()
		KEY_F7:
			_invocar_grupo_de_teste(["redcap", "redcap", "redcap"])
		KEY_F8:
			_invocar_grupo_de_teste(["lobo_jovem", "lobo_jovem", "lobo_jovem"])
		KEY_F9:
			_invocar_avulso(Grupo.cena_de("packhound"))
		KEY_F10:
			_invocar_avulso(Grupo.cena_de("javali"))
		KEY_F11:
			_invocar_avulso(Grupo.cena_de("pantera"))
		KEY_F12:
			_invocar_avulso(Grupo.cena_de("tigre"))
		KEY_KP_1:
			_invocar_avulso(Grupo.cena_de("slime_verde"))
		KEY_KP_2:
			_invocar_avulso(Grupo.cena_de("mantis"))
		KEY_KP_3:
			_invocar_grupo_de_teste(["serpente", "coelho", "coelho"])
		KEY_F6:
			_trocar_equipamento()
		KEY_F5:
			# F5 recomeça a arena (Tarefa 4, Step 4). Tecla fixa, fora do mapa de ações do jogo: é
			# um atalho de teste desta arena de demonstração, não uma ação formal.
			get_tree().reload_current_scene()
		KEY_F4:
			# Volta para o mundo contínuo (Tarefa 10). Mundo._enter_tree() guardou a partida de
			# verdade em variáveis estáticas antes de trocar para cá — aqui não há nada para
			# restaurar: a arena só precisa existir como destino do F5/treino, como sempre.
			get_tree().change_scene_to_file(Regiao.cena_da_partida())

func _invocar_avulso(cena: PackedScene) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	var monstro: Monstro = cena.instantiate()
	# "position" local, não "global_position" — mesma razão documentada em `_chamar_tres_goblins`.
	monstro.position = global_transform.affine_inverse() * _posicao_spawn(jogador.global_position, 0.0)
	add_child(monstro)

func _invocar_grupo_de_teste(ids: Array[String] = ["goblin", "goblin", "goblin", "goblin"]) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	var grupo := Grupo.new()
	grupo.ids = ids
	grupo.nome_grupo = "Bando da Arena"
	var centro := _posicao_spawn(jogador.global_position, PI, grupo.formacao())
	grupo.position = global_transform.affine_inverse() * centro
	add_child(grupo)

func _trocar_equipamento() -> void:
	_equipamento = (_equipamento + 1) % EQUIPAMENTOS.size()
	var partida := Jogo.partida
	partida.equipadas = EQUIPAMENTOS[_equipamento][0].duplicate()
	partida.suprema = EQUIPAMENTOS[_equipamento][1]
	partida.progressao.nivel = maxi(partida.progressao.nivel, NIVEL_DE_TREINO)
	partida.inventario.adicionar("pocao", Inventario.MAX_POCOES)
	var jogador := get_tree().get_first_node_in_group("jogador") as Jogador
	jogador._sincronizar_com_partida()
	jogador.reequipar()
	for habilidade: Habilidade in jogador._habilidades_criadas.values():
		habilidade.restante = 0.0
	jogador.curar_completamente()
	jogador.energia.repor(jogador.energia.maximo)
	_escrever_teclas(jogador)

func _escrever_teclas(jogador: Jogador) -> void:
	var nomes: Array[String] = []
	for i in jogador.habilidades.size():
		nomes.append("%d %s" % [i + 1, jogador.habilidades[i]._definicao.nome])
	if jogador.suprema_equipada != null:
		nomes.append("R " + jogador.suprema_equipada._definicao.nome)
	_rotulo.text = "F1 coelho · F2 bruto · F3 grupo de 4 · F4 volta ao mundo · F5 recomeça · F6 troca habilidades · F7 redcaps · F8 lobos · F9 packhound · F10 javali · F11 pantera · F12 tigre · Num1 slime · Num2 mantis · Num3 serpente\n%s · Q poção" % " · ".join(nomes)

func _criar_rotulo_teclas() -> void:
	var rotulo := Label.new()
	_rotulo = rotulo
	rotulo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rotulo.theme_type_variation = "SoltoRotulo"
	var camada := CanvasLayer.new()
	add_child(camada)
	camada.add_child(rotulo)
	rotulo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 32)

## "Arena com 1 goblin, depois 3" (Step 4) — leitura adotada: começa com o Goblin de `arena.tscn`
## (1,5 m do jogador); vencido ele, entram os três. Nunca colados no jogador (ver code review do
## ciclo 0, achado 6: nascer a 1,5 m de 3 goblins matava quem ficasse parado em 4,5 s): a 8 m,
## espalhados em três direções, cada um gasta pelo menos ~1,9 s perseguindo mais os 0,5 s de
## preparação antes de poder acertar — tempo de sobra para reagir.
func _chamar_tres_goblins(_goblin_morto: Monstro) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	for angulo_graus in [180.0, 135.0, 225.0]:
		var goblin: Monstro = CENA_GOBLIN.instantiate()
		var posicao_mundo := _posicao_spawn(jogador.global_position, deg_to_rad(angulo_graus))
		# "position" (local), não "global_position": antes de add_child o goblin ainda não está
		# na árvore, e global_position exige um Node3D em árvore para compor a transform (erro
		# "!is_inside_tree()"). Convertendo para o espaço local de "self" (que já está na árvore)
		# dá o mesmo resultado sem o erro. A posição precisa estar pronta ANTES de add_child
		# porque Monstro._ready() grava "_origem" em global_position assim que entra na árvore, e
		# add_child já dispara _ready() no mesmo quadro (observação do code review ciclo 1) — se a
		# posição só fosse ajustada depois, _origem ficava gravada em (0, 0, 0).
		goblin.position = global_transform.affine_inverse() * posicao_mundo
		add_child(goblin)

## Ponto a até 8 m do jogador, dentro das paredes, começando no ângulo pedido e girando até achar
## um lugar longe do jogador e livre de outros monstros. "formacao" são os pontos ocupados em volta
## do centro (um só, ou os membros de um Grupo). Sem lugar perfeito, fica com o melhor encontrado.
func _posicao_spawn(origem: Vector3, angulo: float, formacao: Array[Vector3] = [Vector3.ZERO]) -> Vector3:
	origem.y = 0.0 # o herói pode ter matado o primeiro goblin no ar
	var margem := 0.0
	for ponto in formacao:
		margem = maxf(margem, ponto.length())
	var limite := LIMITE_ARENA - margem
	var melhor := Vector3.ZERO
	var melhor_folga := -INF
	for i in 24:
		var direcao := angulo + TAU * i / 24.0
		var centro := origem + Vector3(sin(direcao), 0.0, cos(direcao)) * 8.0
		centro.x = clampf(centro.x, -limite, limite)
		centro.z = clampf(centro.z, -limite, limite)
		var folga := _folga(centro, formacao, origem)
		if folga >= 0.0:
			return centro
		if folga > melhor_folga:
			melhor = centro
			melhor_folga = folga
	return melhor

## Quanto sobra (negativo: falta) entre a formação e o que não pode estar perto dela.
func _folga(centro: Vector3, formacao: Array[Vector3], jogador: Vector3) -> float:
	var folga := INF
	for ponto in formacao:
		var posicao := centro + ponto
		folga = minf(folga, posicao.distance_to(jogador) - DISTANCIA_MINIMA_SPAWN)
		for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
			if monstro.estado != "morto":
				folga = minf(folga, posicao.distance_to(monstro.global_position) - ESPACO_ENTRE_MONSTROS)
	return folga
