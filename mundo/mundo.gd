class_name Mundo
extends Node3D

## Mundo contínuo: Firstia, os campos, a floresta (borda/fundo/clareira) e o ciclo dia/noite.
## Decide o espaço de save ao abrir, guarda/restaura a partida ao alternar com a arena (F4),
## calcula em que região um ponto está e leva o herói de volta à pousada na derrota.

signal local_mudou(local: String)

const Z_PORTAO := 40.0
const Z_FLORESTA := 160.0
const Z_FUNDO := 270.0
const Z_CLAREIRA := 400.0
const Z_FIM := 470.0

const PONTO_PORTAO := Vector3(0.0, 0.0, Z_PORTAO)
const PONTO_CLAREIRA := Vector3(0.0, 0.0, 437.0)

# Onde cada começo de Personagem.origem(p).inicio acorda, na primeira vez. Os dois olham para a cidade.
const NASCIMENTOS := {
	"floresta": Vector3(-2.0, 0.0, 168.5), # na trilha, onde o chão é plano para quem acorda deitado, longe do primeiro goblin
	"estrada": Vector3(0.0, 0.0, 52.0), # diante do portão, do lado de fora
}

const LIMITE_QUEDA := -20.0

# Guardados entre a troca para a arena (F4) e a volta, no mesmo processo.
static var _partida_guardada: Partida = null
static var _espaco_guardado: int = -1

var local_atual: String = ""
var _ultima_posicao_segura: Vector3 = Vector3.ZERO
var _aviso_sem_salvamento: bool = false

@onready var _jogador: Jogador = %Jogador
@onready var _firstia: Node3D = $Firstia
@onready var _hud: HUD = $HUD


func _enter_tree() -> void:
	add_to_group("mundo") # antes dos filhos: o Grupo pergunta por ele ao nascer
	if get_tree().current_scene != self:
		return
	if _restaurar_guardada():
		return
	if Jogo.partida != null:
		return
	_decidir_espaco_inicial()


## A partida que ficou esperando a volta da arena, se houver.
static func _restaurar_guardada() -> bool:
	if _partida_guardada == null:
		return false
	Jogo.partida = _partida_guardada
	Jogo.espaco = _espaco_guardado
	_partida_guardada = null
	_espaco_guardado = -1
	return true


## Falso quando nada será gravado: treino, ou os três espaços ocupados.
static func tem_espaco() -> bool:
	return (Jogo.espaco if _partida_guardada == null else _espaco_guardado) >= Jogo.ESPACO_MINIMO


## Para voltar ao menu: vale também de dentro da arena, onde a partida de verdade está esperando.
## Falso se havia onde gravar e não deu: nada muda, e quem chamou decide. Com `mesmo_sem_gravar`, sai assim mesmo.
static func guardar_e_sair(mesmo_sem_gravar: bool = false) -> bool:
	var treino := Jogo.partida
	var espaco_treino := Jogo.espaco
	var da_arena := _restaurar_guardada()
	if Jogo.salvar() or mesmo_sem_gravar or not tem_espaco():
		return true
	if da_arena:
		_partida_guardada = Jogo.partida
		_espaco_guardado = Jogo.espaco
		Jogo.partida = treino
		Jogo.espaco = espaco_treino
	return false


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
## (espaço 0), com aviso na tela.
func _espaco_para_comecar(espacos_com_arquivo: Array[int]) -> int:
	for espaco in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		if espaco not in espacos_com_arquivo:
			return espaco
	return 0


func _ready() -> void:
	if _jogador:
		_jogador.caiu.connect(levar_para_pousada)
		_jogador.global_position = _ponto_pousada().global_position
		var nasceu := Jogo.nascendo and get_tree().current_scene == self
		if nasceu:
			_nascer()
		_ultima_posicao_segura = _jogador.global_position
		local_atual = local_de(_jogador.global_position)
		Jogo.partida.descobrir(local_atual)
		_hud.vincular(_jogador)
		# Sem isto, um jogo novo só seria salvo ao chegar à cidade, porque _physics_process só salva
		# numa mudança de local: fechar antes perderia quem acabou de ser criado.
		if (nasceu or local_atual == "firstia") and get_tree().current_scene == self:
			Jogo.salvar()
	if get_tree().current_scene == self:
		local_mudou.connect(_hud.mostrar_regiao)
		if Jogo.nascendo:
			_abrir_com_historia()
		else:
			_apresentar()
		if _aviso_sem_salvamento:
			_hud.avisar(Conversa.TEXTOS.avisos.sem_espaco, Conversa.TEXTOS.avisos.sem_espaco_texto)


func _apresentar() -> void:
	_hud.mostrar_regiao(local_atual)
	if Jogo.partida.progressao.nivel == 1:
		_hud.mostrar_teclas()


func _nascer() -> void:
	var ponto: Vector3 = NASCIMENTOS[Personagem.origem(Jogo.partida.personagem).inicio]
	ponto.y = altura_em(ponto.x, ponto.z)
	_jogador.global_position = ponto
	_jogador.get_node("Heroi").basis = Basis.IDENTITY # de frente para a cidade


func _abrir_com_historia() -> void:
	Jogo.nascendo = false
	var abertura := Abertura.new()
	abertura.acabou.connect(func() -> void:
		_apresentar()
		_hud.avisar(Conversa.TEXTOS.abertura.objetivo, Conversa.TEXTOS.abertura.objetivo_texto))
	add_child(abertura)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().current_scene != self:
		return
	if _jogador and _jogador.estado in ["caido", "assistindo"]:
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
		if Jogo.partida:
			Jogo.partida.descobrir(novo_local)
		local_mudou.emit(novo_local)
		if novo_local == "firstia":
			Jogo.salvar()


func local_de(ponto: Vector3) -> String:
	if ponto.z < Z_PORTAO:
		return "firstia"
	if ponto.z < Z_FLORESTA:
		return "campos"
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
	_hud.avisar(Conversa.TEXTOS.avisos.caiu, Conversa.TEXTOS.avisos.caiu_texto)


func _ponto_pousada() -> Marker3D:
	return _firstia.get_node("PontoPousada")


# --- Ajudantes comuns à cidade e à floresta ---

const ALTURA_MURO := 6.0


# Grade de alturas do lado de fora, calculada por `ferramentas/mundo/assar.gd`. A mesma grade vira a
# malha e a colisão do terreno: por isso `altura_em` devolve exatamente o chão em que se pisa.
const PASSO_TERRENO := 2.0
const COLUNAS_TERRENO := 151
const LINHAS_TERRENO := 321
const INICIO_TERRENO := Vector2(-150.0, -130.0)
const CAMINHO_ALTURAS := "res://mundo/terreno/alturas.res"

static var _alturas := PackedFloat32Array()


## Altura do chão no ponto. Zero na cidade, na área de Lycaon e na clareira.
static func altura_em(x: float, z: float) -> float:
	if _alturas.is_empty():
		_alturas = (load(CAMINHO_ALTURAS) as Image).get_data().to_float32_array()
	return ler_grade(_alturas, x, z)


## Interpola uma grade do terreno pelos mesmos triângulos da malha.
static func ler_grade(grade: PackedFloat32Array, x: float, z: float) -> float:
	var gx := clampf((x - INICIO_TERRENO.x) / PASSO_TERRENO, 0.0, COLUNAS_TERRENO - 1.001)
	var gz := clampf((z - INICIO_TERRENO.y) / PASSO_TERRENO, 0.0, LINHAS_TERRENO - 1.001)
	var k := int(gz) * COLUNAS_TERRENO + int(gx)
	var fx := gx - int(gx)
	var fz := gz - int(gz)
	var b := grade[k + 1]
	var c := grade[k + COLUNAS_TERRENO]
	if fx + fz <= 1.0:
		var a := grade[k]
		return a + (b - a) * fx + (c - a) * fz
	var d := grade[k + COLUNAS_TERRENO + 1]
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


# Camada 2, para os muros sem equivalente visual (SEGMENTOS_INVISIVEIS): o SpringArm3D da câmera
# (ver atores/jogador.gd) testa só a camada 1 por padrão; sem isolar esses muros numa camada à
# parte, a câmera encostava num obstáculo que não existe visualmente, andando colado nele. Os
# trechos que coincidem com a muralha de pedra visível (SEGMENTOS_MURALHA_VISIVEL) ficam também na
# camada 1 — ali a câmera deve mesmo encostar, como em qualquer parede sólida do jogo. Jogador e
# Monstro alargam o próprio collision_mask para travar nos dois tipos.
const CAMADA_MURO_INVISIVEL := 2


## Usada por firstia.gd e floresta.gd, cada uma com os próprios trechos.
static func muro_invisivel(pai: Node3D, a: Vector2, b: Vector2, altura: float = ALTURA_MURO, camada: int = CAMADA_MURO_INVISIVEL) -> void:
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
	pai.add_child(corpo)


## Devolve a malha e o transform acumulado até ela — os modelos usados hoje só têm um nó na raiz
## (identidade), mas ignorar a cadeia de transforms quebraria silenciosamente no dia em que um
## modelo chegasse com um nó intermediário deslocado/girado.
static func primeira_malha(no: Node, acumulado: Transform3D = Transform3D.IDENTITY) -> Array:
	var proximo := acumulado
	if no is Node3D:
		proximo = acumulado * (no as Node3D).transform
	if no is MeshInstance3D:
		return [(no as MeshInstance3D).mesh, proximo]
	for filho in no.get_children():
		var achado := primeira_malha(filho, proximo)
		if achado[0]:
			return achado
	return [null, Transform3D.IDENTITY]
