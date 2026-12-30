extends Node3D
## Malha de navegação simples cobrindo o chão plano da arena, para o `NavigationAgent3D` dos
## monstros perseguirem o jogador. O chão é um único quadrado sem obstáculos, então um único
## polígono retangular já basta — não precisa da ferramenta de bake do editor.

const CENA_GOBLIN := preload("res://atores/monstro.tscn")
const CENA_COELHO := preload("res://atores/coelho.tscn")
const CENA_BRUTO := preload("res://atores/bruto.tscn")
const LIMITE_ARENA := 9.0
const DISTANCIA_MINIMA_SPAWN := 4.0

@onready var _hud: HUD = $HUD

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
		KEY_F5:
			# F5 recomeça a arena (Tarefa 4, Step 4). Tecla fixa, fora do mapa de ações do jogo: é
			# um atalho de teste desta arena de demonstração, não uma ação formal.
			get_tree().reload_current_scene()

func _invocar_avulso(cena: PackedScene) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	var monstro: Monstro = cena.instantiate()
	# "position" local, não "global_position" — mesma razão documentada em `_chamar_tres_goblins`.
	monstro.position = global_transform.affine_inverse() * _posicao_spawn(jogador.global_position, 0.0)
	add_child(monstro)

func _invocar_grupo_de_teste() -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	var grupo := Grupo.new()
	grupo.ids = ["goblin", "goblin", "goblin", "goblin"]
	grupo.nome_grupo = "Bando da Arena"
	# Margem extra = raio da formação do Grupo: garante que nenhum dos 4 membros, espalhados em
	# círculo ao redor deste ponto, caia fora da parede (achado 1 do ciclo 1).
	var centro := _posicao_spawn(jogador.global_position, PI, Grupo.RAIO_FORMACAO)
	grupo.position = global_transform.affine_inverse() * centro
	add_child(grupo)

func _criar_rotulo_teclas() -> void:
	var rotulo := Label.new()
	rotulo.text = "F1 coelho · F2 bruto · F3 grupo de 4 · F5 recomeça"
	rotulo.modulate = Color(1.0, 1.0, 1.0, 0.55)
	rotulo.add_theme_font_size_override("font_size", 14)
	var camada := CanvasLayer.new()
	add_child(camada)
	camada.add_child(rotulo)
	rotulo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)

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

## 8 m do jogador no ângulo pedido, dentro dos limites da arena e nunca a menos de
## DISTANCIA_MINIMA_SPAWN do jogador. Code review ciclo 1, achado 4: perto de parede ou canto, o
## clamp simples trazia o goblin de volta para cima do jogador (medido a 0,40 m). Se o clamp
## aproximar demais, tenta o ângulo oposto (lado da arena livre da parede); se ainda ficar perto
## (canto, com duas paredes), empurra na direção do centro, que está sempre livre.
## "margem" reduz o limite efetivo da arena neste clamp — usado pelo Grupo (achado 1 do ciclo 1),
## cuja formação em círculo (raio `Grupo.RAIO_FORMACAO`) iria além da parede se o centro sozinho já
## estivesse no limite normal. Para um ponto só (coelho, bruto, segunda leva), margem fica 0.
func _posicao_spawn(origem: Vector3, angulo: float, margem: float = 0.0) -> Vector3:
	origem.y = 0.0 # o herói pode ter matado o primeiro goblin no ar
	var posicao := _spawn_no_angulo(origem, angulo, margem)
	if posicao.distance_to(origem) >= DISTANCIA_MINIMA_SPAWN:
		return posicao
	posicao = _spawn_no_angulo(origem, angulo + PI, margem)
	if posicao.distance_to(origem) >= DISTANCIA_MINIMA_SPAWN:
		return posicao
	var para_centro := Vector3(-origem.x, 0.0, -origem.z)
	if para_centro.length() < 0.01:
		para_centro = Vector3.FORWARD
	return _clampar(origem + para_centro.normalized() * 8.0, margem)

func _spawn_no_angulo(origem: Vector3, angulo: float, margem: float = 0.0) -> Vector3:
	return _clampar(origem + Vector3(sin(angulo), 0.0, cos(angulo)) * 8.0, margem)

func _clampar(posicao: Vector3, margem: float = 0.0) -> Vector3:
	var limite := LIMITE_ARENA - margem
	posicao.x = clampf(posicao.x, -limite, limite)
	posicao.z = clampf(posicao.z, -limite, limite)
	return posicao
