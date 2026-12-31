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
@onready var _hud: HUD = $HUD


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
	if _carregar_primeiro_disponivel(Jogo.carregar):
		return
	var escolhido := _espaco_para_comecar(_espacos_com_arquivo())
	_aviso_sem_salvamento = escolhido == 0
	Jogo.nova(escolhido)

## Tenta carregar (via Jogo.carregar, que já tenta o .bak internamente — ver Salvamento.carregar)
## os espaços 1, 2 e 3 nessa ordem e para no primeiro que carregar. A versão antiga só tentava o
## espaço 1, e só quando o arquivo principal dele existia — ignorando tanto o .bak quanto os espaços
## 2 e 3. Callable injetado para o teste cobrir "1 ilegível com 2 bom" sem tocar em
## user://espaco_*.json real.
func _carregar_primeiro_disponivel(carregar: Callable) -> bool:
	for espaco in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		if carregar.call(espaco):
			return true
	return false

## Só roda depois que _carregar_primeiro_disponivel já falhou para os três — "tem arquivo" aqui já
## significa "ilegível" (principal e/ou .bak existem, mas nenhum carregou).
func _espacos_com_arquivo() -> Array[int]:
	var resultado: Array[int] = []
	for espaco in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		var caminho := Jogo.CAMINHO_SALVO % espaco
		if FileAccess.file_exists(caminho) or FileAccess.file_exists(caminho + ".bak"):
			resultado.append(espaco)
	return resultado

## Puro — nunca toca em disco, por isso é testável sem risco a um user://espaco_*.json real.
## Primeiro espaço sem nenhum arquivo (nem principal, nem .bak) começa um jogo novo sem risco de
## sobrescrever quem já existe; se os três têm algum arquivo, nenhum é seguro — joga sem salvar
## (espaço 0), com aviso na tela (ver _criar_rotulo_teclas).
func _espaco_para_comecar(espacos_com_arquivo: Array[int]) -> int:
	for espaco in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		if espaco not in espacos_com_arquivo:
			return espaco
	return 0


func _ready() -> void:
	add_to_group("mundo")
	_montar_navegacao()
	_construir_muralha()
	_construir_colisores_de_limite()
	_construir_telhado_homeA()
	_popular_vegetacao()
	if _jogador:
		_jogador.caiu.connect(levar_para_pousada)
		_jogador.global_position = _ponto_pousada().global_position
		_ultima_posicao_segura = _jogador.global_position
		local_atual = local_de(_jogador.global_position)
		_hud.vincular(_jogador)
		# O jogador sempre nasce na pousada (Firstia); sem isto, um jogo novo só seria salvo depois
		# de sair e voltar à cidade uma vez, porque _physics_process só salva numa mudança de local.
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


func _physics_process(delta: float) -> void:
	# Nada mais chamava Relogio.avancar — o dia nunca virava noite jogando de verdade (só nas
	# capturas de tela, que ajustam "segundos" na mão). Em _physics_process (passo fixo), não em
	# _process (passo variável), pelo mesmo motivo de
	# _avancar() em testes/test_mundo.gd usar physics_frame: delta de processo variável não dá pra
	# testar de forma confiável. Guardado por current_scene == self pela mesma razão do resto do
	# arquivo (F4, decisão de espaço): várias instâncias de Mundo podem existir ao mesmo tempo em
	# teste, sem nenhuma delas sendo a cena em jogo de verdade.
	if Jogo.partida != null and get_tree().current_scene == self:
		Jogo.partida.relogio.avancar(delta)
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
	# Canto inferior esquerdo: o HUD (ver interface/hud.gd) já ocupa o canto superior esquerdo com
	# as barras de Vida/Fôlego/Energia, e o inferior direito com as casas de habilidade. Offsets em
	# vez de "position" direto: com âncora não-padrão, só os offsets ficam corretos em qualquer
	# resolução (testado em 1920x1080 e 1280x720).
	rotulo.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	rotulo.offset_left = 12
	rotulo.offset_top = -70
	rotulo.offset_right = 620
	rotulo.offset_bottom = -8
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

# Camada 2, para os muros sem equivalente visual (SEGMENTOS_INVISIVEIS): o SpringArm3D da câmera
# (ver atores/jogador.gd) testa só a camada 1 por padrão; sem isolar esses muros numa camada à
# parte, a câmera encostava num obstáculo que não existe visualmente, andando colado nele. Os
# trechos que coincidem com a muralha de pedra visível (SEGMENTOS_MURALHA_VISIVEL) ficam também na
# camada 1 — ali a câmera deve mesmo encostar, como em qualquer parede sólida do jogo. Jogador e
# Monstro alargam o próprio collision_mask para travar nos dois tipos.
const CAMADA_MURO_INVISIVEL := 2

const CIDADE_MIN_X := -32.0
const CIDADE_MAX_X := 32.0
const CIDADE_MIN_Z := -24.0

const CENA_MURO := preload("res://modelos/construcoes/wall_straight.gltf")
const CENA_PORTAO := preload("res://modelos/construcoes/wall_straight_gate.gltf")
const CENA_QUINA := preload("res://modelos/construcoes/wall_corner_A_outside.gltf")

# Colisores da muralha de Firstia (visível, camadas 1+2 — ver CAMADA_MURO_INVISIVEL) + limites
# laterais da floresta (sem equivalente visual, só camada 2), pensados para barrar o pulo de 2 m do
# herói e um futuro pulo duplo (ver atores/jogador.gd).
## Cada trecho é um segmento alinhado a um eixo (_muro_invisivel só sabe fazer caixa reta); um
## trecho diagonal vira caixa alinhada ao eixo dominante e deixa vão de um lado e bloqueia chão
## válido do outro na transição — por isso toda largura muda em "L" (dois trechos retos) em vez
## de uma diagonal direta, e cada recuo (ver abaixo) é um "L" duplo (um nicho) em vez de alargar a
## trilha inteira.

## Os cinco trechos que coincidem com a malha visível da muralha de pedra (_construir_muralha):
## marcados explicitamente aqui (não deduzidos por coordenada) porque só eles precisam da camada 1 —
## a malha do KayKit não tem colisão própria, e sem isso a câmera atravessava pedra visível. Os dois
## últimos (z=40) são as duas alas do portão; o vão entre elas (x entre -3 e 3) fica sem colisor de
## propósito, para a câmera não travar no ar sobre o vão.
const SEGMENTOS_MURALHA_VISIVEL := [
	[Vector2(-32.0, -24.0), Vector2(32.0, -24.0)],
	[Vector2(32.0, -24.0), Vector2(32.0, 40.0)],
	[Vector2(-32.0, -24.0), Vector2(-32.0, 40.0)],
	[Vector2(-32.0, 40.0), Vector2(-3.0, 40.0)],
	[Vector2(3.0, 40.0), Vector2(32.0, 40.0)],
]

## Quatro trechos (RochaAlcancavel, BauTrilha, BauEscondido, BauVista/PlataformaVista) abrem um
## nicho real fora da trilha — a parede salta para fora, corre ao lado do ponto e volta, em vez de
## só alargar a faixa inteira — e cada nicho fica dentro do chão visual/colisão da própria região
## (ChaoBorda cobre ±13 m, ChaoFundo ±20 m: ver floresta.tscn), com folga para o raio do herói. Sem
## equivalente visual nenhum destes — só camada 2 (ver CAMADA_MURO_INVISIVEL).
const SEGMENTOS_INVISIVEIS := [
	# Borda (z 40-160): nicho da RochaAlcancavel (x=-10, z=110) à esquerda...
	[Vector2(-8.0, 40.0), Vector2(-8.0, 104.0)],
	[Vector2(-8.0, 104.0), Vector2(-13.0, 104.0)],
	[Vector2(-13.0, 104.0), Vector2(-13.0, 116.0)],
	[Vector2(-13.0, 116.0), Vector2(-8.0, 116.0)],
	[Vector2(-8.0, 116.0), Vector2(-8.0, 160.0)],
	# ...e nicho do BauTrilha (x=10, z=90) à direita.
	[Vector2(8.0, 40.0), Vector2(8.0, 84.0)],
	[Vector2(8.0, 84.0), Vector2(13.0, 84.0)],
	[Vector2(13.0, 84.0), Vector2(13.0, 96.0)],
	[Vector2(13.0, 96.0), Vector2(8.0, 96.0)],
	[Vector2(8.0, 96.0), Vector2(8.0, 160.0)],
	[Vector2(-8.0, 160.0), Vector2(-13.0, 160.0)],
	[Vector2(8.0, 160.0), Vector2(13.0, 160.0)],
	# Fundo (z 160-300): nicho do BauEscondido (x=-16, z=200) à esquerda...
	[Vector2(-13.0, 160.0), Vector2(-13.0, 196.0)],
	[Vector2(-13.0, 196.0), Vector2(-19.0, 196.0)],
	[Vector2(-19.0, 196.0), Vector2(-19.0, 204.0)],
	[Vector2(-19.0, 204.0), Vector2(-13.0, 204.0)],
	[Vector2(-13.0, 204.0), Vector2(-13.0, 300.0)],
	# ...e nicho do BauVista/PlataformaVista (x=17, z=260) à direita.
	[Vector2(13.0, 160.0), Vector2(13.0, 252.0)],
	[Vector2(13.0, 252.0), Vector2(19.5, 252.0)],
	[Vector2(19.5, 252.0), Vector2(19.5, 268.0)],
	[Vector2(19.5, 268.0), Vector2(13.0, 268.0)],
	[Vector2(13.0, 268.0), Vector2(13.0, 300.0)],
	[Vector2(-13.0, 300.0), Vector2(-35.0, 300.0)],
	[Vector2(13.0, 300.0), Vector2(35.0, 300.0)],
	[Vector2(-35.0, 300.0), Vector2(-35.0, 350.0)],
	[Vector2(35.0, 300.0), Vector2(35.0, 350.0)],
	[Vector2(-35.0, 350.0), Vector2(35.0, 350.0)],
]


func _construir_colisores_de_limite() -> void:
	for segmento in SEGMENTOS_MURALHA_VISIVEL:
		_muro_invisivel(segmento[0], segmento[1], ALTURA_MURALHA_COLISAO, 1 | CAMADA_MURO_INVISIVEL)
	for segmento in SEGMENTOS_INVISIVEIS:
		_muro_invisivel(segmento[0], segmento[1])


func _muro_invisivel(a: Vector2, b: Vector2, altura: float = ALTURA_MURALHA_COLISAO, camada: int = CAMADA_MURO_INVISIVEL) -> void:
	var corpo := StaticBody3D.new()
	corpo.collision_layer = camada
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


# --- Telhado alcançável de HomeA: colisão tirada da própria malha, não uma caixa inventada ---

## HomeA (a casa mais baixa de Firstia) é a única com um telhado de verdade pisável: medido a
## inclinação de cada face do topo contra a malha real (create_trimesh_shape), a maior parte do
## telhado fica entre 44,4° e 47,7° — em cima do floor_max_angle padrão (45°), que trataria parte
## dele como piso e parte como parede no mesmo caso, fazendo o herói escorregar/tremer ao pisar
## (ver Jogador._ready, onde floor_max_angle sobe para cobrir essa faixa real). A colisão em caixa
## simples (BoxShape3D_homeA, removida) dava uma AABB; esta troca pela malha de verdade, para os pés
## encostarem na telha visível e não numa caixa invisível por cima dela.
func _construir_telhado_homeA() -> void:
	var casa := _firstia.get_node("HomeA")
	var resultado := _primeira_malha(casa)
	var malha: Mesh = resultado[0]
	if malha == null:
		return
	var corpo := StaticBody3D.new()
	corpo.name = "TelhadoHomeA"
	var colisao := CollisionShape3D.new()
	colisao.shape = malha.create_trimesh_shape()
	# _primeira_malha acumula a partir do próprio "casa" (não dos filhos dele), então o transform
	# devolvido já é relativo ao PAI de casa (_firstia) — por isso corpo entra em _firstia, não em
	# casa (se entrasse em casa, o transform de casa seria aplicado duas vezes: uma aqui, outra pela
	# própria árvore).
	colisao.transform = resultado[1]
	corpo.add_child(colisao)
	_firstia.add_child(corpo)


func _construir_muralha() -> void:
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), 8)
	_linha_de_muro(Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MIN_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, Z_PORTAO), Vector2(-4.0, Z_PORTAO), 4)
	_linha_de_muro(Vector2(4.0, Z_PORTAO), Vector2(CIDADE_MAX_X, Z_PORTAO), 4)
	_instanciar_portao(Vector3(0.0, 0.0, Z_PORTAO))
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

const NOMES_FOLHA_PORTAO := ["wall_straight_gate_door_left", "wall_straight_gate_door_right"]
const ANGULO_PORTAO_ABERTO := 100.0 # graus; abre pra fora o bastante pra não sobrar madeira no vão

## O vão de colisão do portão (ver SEGMENTOS_MURALHA_VISIVEL) já deixa passagem livre; sem girar as
## folhas, a malha do gltf mostrava o portão fechado e o herói atravessava a madeira visualmente.
func _instanciar_portao(posicao: Vector3) -> void:
	var peca := CENA_PORTAO.instantiate()
	peca.scale = Vector3.ONE * ESCALA_MURALHA
	peca.position = posicao
	for nome in NOMES_FOLHA_PORTAO:
		var folha := peca.find_child(nome, true, false) as Node3D
		if folha == null:
			continue
		var sinal := -1.0 if nome.ends_with("left") else 1.0
		folha.rotation.y = sinal * deg_to_rad(ANGULO_PORTAO_ABERTO)
	_firstia.add_child(peca)


# --- Vegetação (árvores, pedras e plantas em MultiMeshInstance3D, sem colisão) ---

const ESCALA_NATUREZA := 1.6
const TAMANHO_FAIXA_VEGETACAO := 50.0 # ver comentário em _popular_especies

# ponytail: densidade/área fixas aqui; se precisar de mais variedade, mover para dados/.
# Densidade medida na prática: a meta é "parecer floresta cheia nas imagens de referência" (ver
# .tarefas/11/imagens) sem derrubar a taxa de quadros com 8 monstros ativos — ver IMPLEMENTACAO.md,
# "Verificação", para o número medido mais recente.
const ESPECIES := {
	"CommonTree_1": 38, "CommonTree_3": 31, "CommonTree_5": 28,
	"Pine_2": 28, "Pine_4": 22, "TwistedTree_2": 16, "DeadTree_3": 11,
	"Rock_Medium_1": 22, "Rock_Medium_2": 16, "Rock_Medium_3": 16,
	"Bush_Common": 44, "Fern_1": 38, "Grass_Common_Tall": 56,
	"Flower_3_Group": 28, "Clover_1": 28, "Pebble_Round_1": 22,
}

# Segunda fileira, fora de qualquer parede/muralha (trilha, fundo e clareira) — só pano de fundo,
# nunca pisável, pensada para esconder o chão acabando no vazio quando se olha para o lado. Poucas
# espécies e baixa densidade: é parede de fundo, não precisa da mesma variedade da trilha.
const ESPECIES_EXTERNAS := {
	"CommonTree_1": 18, "Pine_2": 14, "Pine_4": 10, "Bush_Common": 14, "DeadTree_3": 8,
}

var _rng := RandomNumberGenerator.new()


func _popular_vegetacao() -> void:
	_rng.seed = 11
	_popular_especies(ESPECIES, _ponto_de_vegetacao)
	_popular_especies(ESPECIES_EXTERNAS, _ponto_de_vegetacao_externa)


## Monta um MultiMeshInstance3D por (espécie, faixa de 50 m em z): visibility_range_end mede a
## distância até o centro da AABB do nó inteiro, não de cada instância do MultiMesh — um nó
## cobrindo os ~250 m da floresta inteira teria o centro longe de quase qualquer ponto real da
## própria floresta (ex.: na ponta da clareira, de costas para o fundo, as árvores mais próximas
## sumiam, porque o centro da malha inteira ficava a 150+ m). Agrupar por faixa de z mantém a AABB
## de cada nó pequena, então a distância até o centro se aproxima da distância até as árvores de
## verdade.
func _popular_especies(especies: Dictionary, gerar_ponto: Callable) -> void:
	for especie in especies:
		var quantidade: int = especies[especie]
		var cena: PackedScene = load("res://modelos/natureza/%s.gltf" % especie)
		var modelo := cena.instantiate()
		var resultado := _primeira_malha(modelo)
		var malha: Mesh = resultado[0]
		var transform_malha: Transform3D = resultado[1]
		modelo.queue_free()
		if malha == null:
			continue
		var pontos_por_faixa: Dictionary = {}
		for i in quantidade:
			var ponto: Vector3 = gerar_ponto.call()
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
			# neblina já apaga.
			instancia.visibility_range_end = 70.0
			instancia.visibility_range_end_margin = 10.0
			instancia.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_floresta.add_child(instancia)


## Devolve a malha e o transform acumulado até ela — os modelos usados hoje só têm um nó na raiz
## (identidade), mas ignorar a cadeia de transforms quebraria silenciosamente no dia em que um
## modelo chegasse com um nó intermediário deslocado/girado.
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


# Caixas aproximadas dos quatro recuos da muralha (ver SEGMENTOS_INVISIVEIS): a faixa normal de
# vegetação (_ponto_de_vegetacao) cobre justamente a largura que os recuos abrem para o baú/rocha
# fora da trilha — sem esta exclusão, uma árvore nascia bem em cima (ou na frente) de quem o recuo
# existe para liberar, como só ficou visível depois que o recuo passou a ser alcançável de verdade.
const RECUOS_VEGETACAO := [
	Rect2(8.0, 84.0, 5.0, 12.0), # BauTrilha
	Rect2(-13.0, 104.0, 5.0, 12.0), # RochaAlcancavel
	Rect2(-19.0, 196.0, 6.0, 8.0), # BauEscondido
	Rect2(13.0, 252.0, 6.5, 16.0), # BauVista/PlataformaVista
]

func _fora_dos_recuos(ponto: Vector3) -> bool:
	for caixa in RECUOS_VEGETACAO:
		if caixa.has_point(Vector2(ponto.x, ponto.z)):
			return false
	return true

func _ponto_de_vegetacao() -> Vector3:
	# Faixa a partir da borda da trilha até o limite de colisão, só na borda e no fundo — a malha
	# de navegação da clareira cobre o chão inteiro até a muralha (±35, sem faixa livre sobrando),
	# então qualquer árvore ali nasceria dentro da área jogável, sem colisão. A clareira fica vazia
	# de propósito, por dentro da muralha (ver "Decisões tomadas") — a fileira externa (ver
	# _ponto_de_vegetacao_externa) cobre a vista de fora dela.
	var ponto := Vector3.ZERO
	for tentativa in 20: # rejection sampling: mais barato que recortar a faixa em torno de cada recuo
		var z := _rng.randf_range(Z_PORTAO + 3.0, Z_CLAREIRA - 1.0)
		var largura_livre: float = 8.0 if z < Z_FUNDO else 13.0
		var limite: float = 12.0 if z < Z_FUNDO else 20.0
		var lado := 1.0 if _rng.randf() < 0.5 else -1.0
		var x := lado * _rng.randf_range(largura_livre, limite)
		ponto = Vector3(x, 0.0, z)
		if _fora_dos_recuos(ponto):
			break
	return ponto


## Fileira só decorativa, sempre fora de qualquer muro/muralha jogável (trilha, fundo e clareira
## juntos, num único passe) — por isso o limite interno muda com a região, mas nunca entra na área
## pisável.
func _ponto_de_vegetacao_externa() -> Vector3:
	var z := _rng.randf_range(Z_PORTAO + 3.0, Z_FIM - 1.0)
	var limite_interno: float
	if z < Z_FUNDO:
		limite_interno = 13.0 # além do nicho mais largo da borda (RochaAlcancavel/BauTrilha)
	elif z < Z_CLAREIRA:
		limite_interno = 20.0 # além do nicho mais largo do fundo (BauVista) e do chão visual
	else:
		limite_interno = 36.0 # além da muralha da clareira (±35)
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	var x := lado * _rng.randf_range(limite_interno, limite_interno + 25.0)
	return Vector3(x, 0.0, z)
