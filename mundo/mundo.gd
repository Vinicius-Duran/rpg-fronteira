class_name Mundo
extends Node3D

## Mundo contínuo: Firstia, a floresta (borda/fundo/clareira) e o ciclo dia/noite.
## Decide o espaço de save ao abrir, guarda/restaura a partida ao alternar com a arena (F4),
## calcula em que região um ponto está e leva o herói de volta à pousada na derrota.

signal local_mudou(local: String)

const Z_PORTAO := 40.0
const Z_FUNDO := 155.0
const Z_CLAREIRA := 295.0
const Z_FIM := 350.0

const PONTO_PORTAO := Vector3(0.0, 0.0, Z_PORTAO)
const PONTO_CLAREIRA := Vector3(0.0, 0.0, (Z_CLAREIRA + Z_FIM) / 2.0)

const LIMITE_QUEDA := -20.0

# Guardados entre a troca para a arena (F4) e a volta, no mesmo processo.
static var _partida_guardada: Partida = null
static var _espaco_guardado: int = -1

var local_atual: String = ""
var _ultima_posicao_segura: Vector3 = Vector3.ZERO
var _aviso_sem_salvamento: bool = false

@onready var _jogador: Jogador = %Jogador
@onready var _firstia: Node3D = $Firstia
@onready var _floresta: Node3D = $Floresta
@onready var _navegacao: NavigationRegion3D = $Navegacao


func _enter_tree() -> void:
	if get_tree().current_scene != self:
		return
	if _partida_guardada != null:
		Jogo.partida = _partida_guardada
		Jogo.espaco = _espaco_guardado
		_partida_guardada = null
		_espaco_guardado = -1
		return
	if Jogo.partida != null:
		return
	_decidir_espaco_inicial()


func _decidir_espaco_inicial() -> void:
	var espaco1_existe := FileAccess.file_exists(Jogo.CAMINHO_SALVO % Jogo.ESPACO_MINIMO)
	if espaco1_existe and Jogo.carregar(Jogo.ESPACO_MINIMO):
		return
	var espacos_livres: Array[int] = []
	for espaco in range(Jogo.ESPACO_MINIMO + 1, Jogo.ESPACO_MAXIMO + 1):
		if not FileAccess.file_exists(Jogo.CAMINHO_SALVO % espaco):
			espacos_livres.append(espaco)
	var escolhido := _espaco_para_comecar(espaco1_existe, espacos_livres)
	_aviso_sem_salvamento = escolhido == 0 and espaco1_existe
	Jogo.nova(escolhido)

## Puro — nunca toca em disco, por isso é testável sem risco a um user://espaco_*.json real. Só é
## chamado quando o espaço mínimo não existe (jogo novo) ou existe mas Jogo.carregar() já devolveu
## falso para ele (ilegível).
func _espaco_para_comecar(espaco1_existe: bool, espacos_livres: Array[int]) -> int:
	if not espaco1_existe:
		return Jogo.ESPACO_MINIMO
	if not espacos_livres.is_empty():
		return espacos_livres[0]
	# Ilegível e todos os espaços ocupados: nenhum é seguro para sobrescrever — Jogo.nova(espaco)
	# faria o próximo Jogo.salvar() apagar um save de verdade (achado do coordenador, 30/12/2026).
	# Joga sem salvar, como a arena, e avisa na tela (ver _criar_rotulo_teclas) em vez de arriscar.
	return 0


func _ready() -> void:
	add_to_group("mundo")
	_montar_navegacao()
	_construir_muralha()
	_construir_colisores_de_limite()
	_popular_vegetacao()
	if _jogador:
		_jogador.caiu.connect(levar_para_pousada)
		_jogador.global_position = _ponto_pousada().global_position
		_ultima_posicao_segura = _jogador.global_position
		local_atual = local_de(_jogador.global_position)
		# O jogador sempre nasce na pousada (Firstia); sem isto, um jogo novo só seria salvo depois
		# de sair e voltar à cidade uma vez, porque _physics_process só salva numa mudança de local
		# (achado ao verificar na prática, 30/12/2026).
		if local_atual == "firstia" and get_tree().current_scene == self:
			Jogo.salvar()
	if get_tree().current_scene == self:
		_criar_rotulo_teclas()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().current_scene != self:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		_partida_guardada = Jogo.partida
		_espaco_guardado = Jogo.espaco
		Jogo.partida = null
		get_tree().change_scene_to_file("res://mundo/arena.tscn")


func _physics_process(_delta: float) -> void:
	if _jogador == null:
		return
	# A queda é checada antes do chão, e não como "elif" dele: Mundo roda antes do Jogador em
	# cada quadro de física (pai antes do filho), então is_on_floor() aqui ainda é o resultado do
	# quadro anterior. Se a queda virasse "elif", um teleporte manual para debaixo do mapa herdava
	# esse is_on_floor() atrasado por um quadro inteiro, salvava a posição já caída como "segura" e
	# o resgate teleportava o jogador para o próprio buraco.
	if _jogador.global_position.y < LIMITE_QUEDA:
		_jogador.global_position = _ultima_posicao_segura
		_jogador.velocity = Vector3.ZERO
	elif _jogador.is_on_floor():
		_ultima_posicao_segura = _jogador.global_position
	var novo_local := local_de(_jogador.global_position)
	if novo_local != local_atual:
		local_atual = novo_local
		local_mudou.emit(novo_local)
		if novo_local == "firstia":
			Jogo.salvar()


func local_de(ponto: Vector3) -> String:
	if ponto.z < Z_PORTAO:
		return "firstia"
	if ponto.z < Z_FUNDO:
		return "borda"
	if ponto.z < Z_CLAREIRA:
		return "fundo"
	return "clareira"


func levar_para_pousada() -> void:
	if _jogador == null:
		return
	if Jogo.partida:
		Jogo.partida.inventario.penalidade_derrota()
	_jogador.curar_completamente()
	_jogador.global_position = _ponto_pousada().global_position
	_jogador.velocity = Vector3.ZERO
	_ultima_posicao_segura = _jogador.global_position


func _ponto_pousada() -> Marker3D:
	return _firstia.get_node("PontoPousada")


func _criar_rotulo_teclas() -> void:
	var camada := CanvasLayer.new()
	var rotulo := Label.new()
	rotulo.text = "WASD move · mouse mira câmera · Shift corre · Espaço pula\nCtrl esquiva · clique esquerdo/direito leve/pesado · E interage · F4 arena de treino"
	if _aviso_sem_salvamento:
		rotulo.text += "\n[sem save: todos os espaços ocupados — este progresso não será gravado]"
	rotulo.modulate = Color(1.0, 1.0, 1.0, 0.55)
	rotulo.add_theme_font_size_override("font_size", 12)
	rotulo.position = Vector2(12, 12)
	camada.add_child(rotulo)
	add_child(camada)


# --- Navegação (monstros nunca entram em Firstia; navmesh termina no portão) ---

func _montar_navegacao() -> void:
	var malha := NavigationMesh.new()
	var vertices := PackedVector3Array([
		Vector3(-8.0, 0.0, Z_PORTAO), Vector3(8.0, 0.0, Z_PORTAO),
		Vector3(8.0, 0.0, Z_FUNDO), Vector3(-8.0, 0.0, Z_FUNDO),
		Vector3(13.0, 0.0, Z_FUNDO + 5.0), Vector3(-13.0, 0.0, Z_FUNDO + 5.0),
		Vector3(13.0, 0.0, Z_CLAREIRA), Vector3(-13.0, 0.0, Z_CLAREIRA),
		Vector3(35.0, 0.0, Z_CLAREIRA + 5.0), Vector3(-35.0, 0.0, Z_CLAREIRA + 5.0),
		Vector3(35.0, 0.0, Z_FIM), Vector3(-35.0, 0.0, Z_FIM),
	])
	malha.vertices = vertices
	malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	malha.add_polygon(PackedInt32Array([3, 2, 4, 5]))
	malha.add_polygon(PackedInt32Array([5, 4, 6, 7]))
	malha.add_polygon(PackedInt32Array([7, 6, 8, 9]))
	malha.add_polygon(PackedInt32Array([9, 8, 10, 11]))
	_navegacao.navigation_mesh = malha


# --- Muralha e portão de Firstia (visual KayKit + colisão invisível à parte) ---

const ESCALA_MURALHA := 4.0
const COMPRIMENTO_SEGMENTO := 2.0 * ESCALA_MURALHA
const ALTURA_MURALHA_COLISAO := 6.0
const LARGURA_PORTAO := 6.0

const CIDADE_MIN_X := -32.0
const CIDADE_MAX_X := 32.0
const CIDADE_MIN_Z := -24.0

const CENA_MURO := preload("res://modelos/construcoes/wall_straight.gltf")
const CENA_PORTAO := preload("res://modelos/construcoes/wall_straight_gate.gltf")
const CENA_QUINA := preload("res://modelos/construcoes/wall_corner_A_outside.gltf")

# Colisores invisíveis: muralha de Firstia + limites laterais da floresta, pensados para
# barrar o pulo de 2 m do herói e um futuro pulo duplo (ver atores/jogador.gd).
## Cada trecho é um segmento alinhado a um eixo (_muro_invisivel só sabe fazer caixa reta); um
## trecho diagonal virava caixa alinhada ao eixo dominante e deixava vão de um lado e bloqueava
## chão válido do outro na transição (achado do coordenador, 30/12/2026) — por isso toda largura
## muda em "L" (dois trechos retos) em vez de uma diagonal direta.
const SEGMENTOS_COLISAO := [
	[Vector2(-32.0, -24.0), Vector2(32.0, -24.0)],
	[Vector2(32.0, -24.0), Vector2(32.0, 40.0)],
	[Vector2(-32.0, -24.0), Vector2(-32.0, 40.0)],
	[Vector2(-32.0, 40.0), Vector2(-3.0, 40.0)],
	[Vector2(3.0, 40.0), Vector2(32.0, 40.0)],
	[Vector2(-8.0, 40.0), Vector2(-8.0, 160.0)],
	[Vector2(8.0, 40.0), Vector2(8.0, 160.0)],
	[Vector2(-8.0, 160.0), Vector2(-13.0, 160.0)],
	[Vector2(8.0, 160.0), Vector2(13.0, 160.0)],
	[Vector2(-13.0, 160.0), Vector2(-13.0, 300.0)],
	[Vector2(13.0, 160.0), Vector2(13.0, 300.0)],
	[Vector2(-13.0, 300.0), Vector2(-35.0, 300.0)],
	[Vector2(13.0, 300.0), Vector2(35.0, 300.0)],
	[Vector2(-35.0, 300.0), Vector2(-35.0, 350.0)],
	[Vector2(35.0, 300.0), Vector2(35.0, 350.0)],
	[Vector2(-35.0, 350.0), Vector2(35.0, 350.0)],
]


func _construir_colisores_de_limite() -> void:
	for segmento in SEGMENTOS_COLISAO:
		_muro_invisivel(segmento[0], segmento[1])


func _muro_invisivel(a: Vector2, b: Vector2, altura: float = ALTURA_MURALHA_COLISAO) -> void:
	var corpo := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	var comprimento: float = maxf(a.distance_to(b), 1.0)
	var espessura := 1.0
	if absf(a.x - b.x) >= absf(a.y - b.y):
		forma.size = Vector3(comprimento, altura, espessura)
	else:
		forma.size = Vector3(espessura, altura, comprimento)
	colisao.shape = forma
	corpo.add_child(colisao)
	var centro := (a + b) / 2.0
	corpo.position = Vector3(centro.x, altura / 2.0, centro.y)
	add_child(corpo)


func _construir_muralha() -> void:
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), 8)
	_linha_de_muro(Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MIN_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, Z_PORTAO), Vector2(-4.0, Z_PORTAO), 4)
	_linha_de_muro(Vector2(4.0, Z_PORTAO), Vector2(CIDADE_MAX_X, Z_PORTAO), 4)
	_instanciar_muro(CENA_PORTAO, Vector3(0.0, 0.0, Z_PORTAO), 0.0)
	for canto in [
		[Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), 0.0],
		[Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), PI / 2.0],
		[Vector2(CIDADE_MAX_X, Z_PORTAO), PI],
		[Vector2(CIDADE_MIN_X, Z_PORTAO), -PI / 2.0],
	]:
		_instanciar_muro(CENA_QUINA, Vector3(canto[0].x, 0.0, canto[0].y), canto[1])


func _linha_de_muro(a: Vector2, b: Vector2, quantidade: int) -> void:
	var ao_longo_de_x := absf(b.x - a.x) >= absf(b.y - a.y)
	var rotacao := 0.0 if ao_longo_de_x else PI / 2.0
	for i in quantidade:
		var t := (float(i) + 0.5) / float(quantidade)
		var centro := a.lerp(b, t)
		_instanciar_muro(CENA_MURO, Vector3(centro.x, 0.0, centro.y), rotacao)


func _instanciar_muro(cena: PackedScene, posicao: Vector3, rotacao_y: float) -> void:
	var peca := cena.instantiate()
	peca.scale = Vector3.ONE * ESCALA_MURALHA
	peca.rotation.y = rotacao_y
	peca.position = posicao
	_firstia.add_child(peca)


# --- Vegetação (árvores, pedras e plantas em MultiMeshInstance3D, sem colisão) ---

const ESCALA_NATUREZA := 1.6
const TAMANHO_FAIXA_VEGETACAO := 50.0 # ver comentário em _popular_vegetacao

# ponytail: densidade/área fixas aqui; se precisar de mais variedade, mover para dados/.
# ~160 peças para 300 m ficava rala demais para "parecer Shangri-La Frontier, não protótipo
# cinza" (achado do coordenador, 30/12/2026). Densidade medida na prática: o triplo (valor abaixo)
# já parecia bem cheio nas imagens tiradas (ver .tarefas/11/imagens); o quádruplo chegava a ~10 fps
# no fundo da floresta com 8 monstros ativos mesmo sem sombra na vegetação e com
# visibility_range_end — este valor manteve ~87 fps médios (pior 1%: ~36 fps) nas mesmas condições.
const ESPECIES := {
	"CommonTree_1": 38, "CommonTree_3": 31, "CommonTree_5": 28,
	"Pine_2": 28, "Pine_4": 22, "TwistedTree_2": 16, "DeadTree_3": 11,
	"Rock_Medium_1": 22, "Rock_Medium_2": 16, "Rock_Medium_3": 16,
	"Bush_Common": 44, "Fern_1": 38, "Grass_Common_Tall": 56,
	"Flower_3_Group": 28, "Clover_1": 28, "Pebble_Round_1": 22,
}

var _rng := RandomNumberGenerator.new()


func _popular_vegetacao() -> void:
	_rng.seed = 11
	for especie in ESPECIES:
		var quantidade: int = ESPECIES[especie]
		var cena: PackedScene = load("res://modelos/natureza/%s.gltf" % especie)
		var modelo := cena.instantiate()
		var resultado := _primeira_malha(modelo)
		var malha: Mesh = resultado[0]
		var transform_malha: Transform3D = resultado[1]
		modelo.queue_free()
		if malha == null:
			continue
		# visibility_range_end usa a distância até o centro da AABB do NÓ inteiro, não de cada
		# instância do MultiMesh — um só nó cobrindo os ~250 m da floresta inteira faz o centro
		# ficar longe de quase qualquer ponto da própria floresta (achado medindo desempenho,
		# 30/12/2026: parado na clareira, de costas para o fundo, as árvores a 25 m sumiam porque
		# o centro da malha inteira estava a 150+ m). Agrupar por faixa de z mantém a AABB de cada
		# nó pequena, então a distância até o centro se aproxima da distância até as árvores de
		# verdade.
		var pontos_por_faixa: Dictionary = {}
		for i in quantidade:
			var ponto := _ponto_de_vegetacao()
			var faixa: int = floori(ponto.z / TAMANHO_FAIXA_VEGETACAO)
			if not pontos_por_faixa.has(faixa):
				pontos_por_faixa[faixa] = []
			(pontos_por_faixa[faixa] as Array).append(ponto)
		for faixa in pontos_por_faixa:
			var pontos: Array = pontos_por_faixa[faixa]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = malha
			multi.instance_count = pontos.size()
			for i in pontos.size():
				var t := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, _rng.randf() * TAU), pontos[i])
				t = t.scaled_local(Vector3.ONE * ESCALA_NATUREZA) * transform_malha
				multi.set_instance_transform(i, t)
			var instancia := MultiMeshInstance3D.new()
			instancia.multimesh = multi
			# A neblina (ver ceu.gd, DISTANCIA_NEBLINA_FIM) já esconde tudo visualmente depois de
			# 65 m; alinhar o alcance de visibilidade a isso faz o motor parar de desenhar o que a
			# neblina já apaga (medido: ~18 fps em Firstia e ~10 fps no fundo da floresta sem isso).
			instancia.visibility_range_end = 70.0
			instancia.visibility_range_end_margin = 10.0
			instancia.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_floresta.add_child(instancia)


## Devolve a malha e o transform acumulado até ela — os 16 modelos usados hoje só têm um nó na
## raiz (identidade), mas ignorar a cadeia de transforms quebraria silenciosamente no dia em que
## um modelo chegasse com um nó intermediário deslocado/girado (achado do coordenador,
## 30/12/2026).
func _primeira_malha(no: Node, acumulado: Transform3D = Transform3D.IDENTITY) -> Array:
	var proximo := acumulado
	if no is Node3D:
		proximo = acumulado * (no as Node3D).transform
	if no is MeshInstance3D:
		return [(no as MeshInstance3D).mesh, proximo]
	for filho in no.get_children():
		var achado := _primeira_malha(filho, proximo)
		if achado[0]:
			return achado
	return [null, Transform3D.IDENTITY]


func _ponto_de_vegetacao() -> Vector3:
	# Faixa a partir da borda da trilha até o limite de colisão, só na borda e no fundo — a malha
	# de navegação da clareira cobre o chão inteiro até a muralha (±35, sem faixa livre sobrando),
	# então qualquer árvore ali nascia dentro da área jogável, sem colisão (achado do coordenador,
	# 30/12/2026). A clareira fica vazia de propósito (ver "Decisões tomadas").
	var z := _rng.randf_range(Z_PORTAO + 3.0, Z_CLAREIRA - 1.0)
	var largura_livre: float
	var limite: float
	if z < Z_FUNDO:
		largura_livre = 8.0
		limite = 12.0
	else:
		largura_livre = 13.0
		limite = 20.0
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	var x := lado * _rng.randf_range(largura_livre, limite)
	return Vector3(x, 0.0, z)
