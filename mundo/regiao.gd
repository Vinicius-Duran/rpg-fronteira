class_name Regiao
extends Node3D

## Uma região do continente, em cena própria: só uma fica na árvore por vez. A cena herda de
## `regiao_base.tscn` (herói, céu, telas e som) e mora em `mundo/regioes/<id>.tscn`; Firstia é `mundo.tscn`.
## Decide o espaço de save ao abrir, guarda/restaura a partida ao alternar com a arena (F4), diz em que
## local um ponto está e leva o herói de volta à pousada na derrota. Trocar de região é de `Travessia`.

signal local_mudou(local: String)

const INICIAL := "firstia"
const LIMITE_QUEDA := -20.0

## Onde estão as cenas que não seguem o caminho comum. Os testes acrescentam a deles.
static var cenas := {INICIAL: "res://mundo/mundo.tscn"}
## A que está na árvore; é por ela que `altura_em` responde.
static var aberta: Regiao = null

# Guardados entre a troca para a arena (F4) e a volta, no mesmo processo.
static var _partida_guardada: Partida = null
static var _espaco_guardado: int = -1

@export var id: String = ""
## Locais que são cidade: gravam ao chegar e têm a chegada "pousada_<cidade>".
@export var cidades: Array[String] = []
## Nulo é chão plano em y = 0.
@export var terreno: Terreno
## Local -> música de dia; o que não está aqui toca "floresta", e de noite é sempre "noite".
@export var musicas: Dictionary = {}
## Cor da neblina onde `profundidade` é 1.
@export var cor_mata_dia := Color(0.20, 0.33, 0.32)
@export var cor_mata_noite := Color(0.05, 0.09, 0.17)
## Multiplica a luz do sol e a do ambiente, de dia; some com a noite.
@export var cor_do_sol := Color.WHITE
## Início e fim da neblina, em metros, onde `profundidade` é 0.
@export var neblina_aberta := Vector2(60.0, 460.0)

var local_atual: String = ""
## Chegada pedida por uma travessia; vazio é quem acabou de abrir a partida, e acorda na pousada.
var _chegada: String = ""
var _veio_da_cena: bool = false # a travessia só a torna a cena atual depois de ela entrar na árvore
var _ultima_posicao_segura: Vector3 = Vector3.ZERO
var _aviso_sem_salvamento: bool = false

@onready var _jogador: Jogador = %Jogador
@onready var _hud: HUD = $HUD


func _enter_tree() -> void:
	add_to_group("mundo") # antes dos filhos: o Grupo pergunta por ele ao nascer
	aberta = self
	if _chegada != "":
		return
	if not em_jogo():
		return
	if _restaurar_guardada():
		return
	if Jogo.partida != null:
		return
	_decidir_espaco_inicial()


func _exit_tree() -> void:
	if aberta == self:
		aberta = null


## É a cena de verdade, e não uma montada por teste ou pelo menu.
func em_jogo() -> bool:
	return _veio_da_cena or get_tree().current_scene == self


# --- Qual região abrir ---

static func cena_de(qual: String) -> String:
	return cenas.get(qual, "res://mundo/regioes/%s.tscn" % qual)


static func existe(qual: String) -> bool:
	return qual != "" and ResourceLoader.exists(cena_de(qual))


## Onde a partida acorda: a região e a cidade em que o herói dormiu por último. Save sem isso, ou de uma
## versão com regiões que esta não tem, acorda em Firstia.
static func onde_acorda(partida: Partida) -> Dictionary:
	return partida.dormiu if partida and existe(partida.dormiu.regiao) else Partida.DORMIU_NO_COMECO


## A cena com que a partida em curso abre, contando a que espera a volta da arena.
static func cena_da_partida() -> String:
	return cena_de(onde_acorda(_partida_guardada if _partida_guardada else Jogo.partida).regiao)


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
		var nasceu := Jogo.nascendo and em_jogo()
		if _chegada != "":
			_por_na_chegada()
		else:
			_jogador.teletransportar(ponto_da_pousada().global_position)
		if nasceu:
			_nascer()
		_ultima_posicao_segura = _jogador.global_position
		local_atual = local_de(_jogador.global_position)
		Jogo.partida.descobrir(local_atual)
		_hud.vincular(_jogador)
		# Sem isto, um jogo novo só seria salvo ao chegar à cidade, porque _physics_process só salva
		# numa mudança de local: fechar antes perderia quem acabou de ser criado.
		if em_jogo() and (nasceu or _chegada != "" or eh_cidade(local_atual)):
			Jogo.salvar()
	if em_jogo():
		local_mudou.connect(_hud.mostrar_regiao)
		if Jogo.nascendo:
			_abrir_com_historia()
		elif _chegada == "":
			_apresentar()
		if _aviso_sem_salvamento:
			_hud.avisar(Conversa.TEXTOS.avisos.sem_espaco, Conversa.TEXTOS.avisos.sem_espaco_texto)


func _apresentar() -> void:
	_hud.mostrar_regiao(local_atual)
	if Jogo.partida.progressao.nivel == 1:
		_hud.mostrar_teclas()


## Onde começa quem acabou de ser criado. Só a região inicial tem isto.
func _nascer() -> void:
	pass


func _abrir_com_historia() -> void:
	Jogo.nascendo = false
	var abertura := Abertura.new()
	abertura.acabou.connect(func() -> void:
		_apresentar()
		_hud.avisar(Conversa.TEXTOS.abertura.objetivo, Conversa.TEXTOS.abertura.objetivo_texto))
	add_child(abertura)


func _unhandled_input(event: InputEvent) -> void:
	if not em_jogo():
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
	# testar de forma confiável. Guardado por ser a cena de verdade pela mesma razão do
	# resto do arquivo (F4, decisão de espaço): várias instâncias de Mundo podem existir ao mesmo tempo
	# em teste, sem nenhuma delas sendo a cena em jogo.
	if Jogo.partida != null and em_jogo():
		Jogo.partida.relogio.avancar(delta)
	if _jogador == null:
		return
	# A queda é checada antes do chão, e não como "elif" dele: Mundo roda antes do Jogador em
	# cada quadro de física (pai antes do filho), então is_on_floor() aqui ainda é o resultado do
	# quadro anterior. Se a queda virasse "elif", um teleporte manual para debaixo do mapa herdava
	# esse is_on_floor() atrasado por um quadro inteiro, salvava a posição já caída como "segura" e
	# o resgate teleportava o jogador para o próprio buraco.
	if _jogador.global_position.y < LIMITE_QUEDA:
		_jogador.teletransportar(_ultima_posicao_segura)
	elif _jogador.is_on_floor():
		_ultima_posicao_segura = _jogador.global_position
	var novo_local := local_de(_jogador.global_position)
	if novo_local != local_atual:
		local_atual = novo_local
		if Jogo.partida:
			Jogo.partida.descobrir(novo_local)
		local_mudou.emit(novo_local)
		if eh_cidade(novo_local):
			Jogo.salvar()


## O local em que o ponto está: as zonas de `mapas.<id>` em dados/continente.json, que são faixas em z.
func local_de(ponto: Vector3) -> String:
	var zonas: Array = TelaMapa.DADOS.mapas[id].zonas
	for zona: Dictionary in zonas:
		if ponto.z < zona.ate:
			return zona.id
	return zonas[-1].id


func eh_cidade(local: String) -> bool:
	return local in cidades


## Quanto o ponto está fechado pela mata, para o céu: 0 em campo aberto, 1 no fundo.
func profundidade(_ponto: Vector3) -> float:
	return 0.0


## Final do nome do som de passo.
func superficie(_ponto: Vector3) -> String:
	return "terra"


## Camada de navegação de quem nasce num Grupo.
func navegacao_de(_monstro: String) -> int:
	return 1


func levar_para_pousada() -> void:
	if _jogador == null:
		return
	if Jogo.partida:
		Jogo.partida.inventario.penalidade_derrota()
	_jogador.curar_completamente()
	var onde := onde_acorda(Jogo.partida)
	if onde.regiao != id:
		Travessia.ir(self, onde.regiao, "pousada_" + onde.cidade, true)
		return
	_jogador.teletransportar(ponto_da_pousada().global_position)
	_ultima_posicao_segura = _jogador.global_position
	avisar_queda()


func avisar_queda() -> void:
	_hud.avisar(Conversa.TEXTOS.avisos.caiu, Conversa.TEXTOS.avisos.caiu_texto)


# --- Chegadas ---

## Nulo se a região não tem esse ponto.
func chegada(nome: String) -> Marker3D:
	return get_node_or_null("Chegadas/" + nome) as Marker3D


## A cama da última cidade em que se dormiu, se for desta região; senão, a da primeira cidade dela.
## Região sem cidade só abre direto no editor, e aí serve qualquer chegada.
func ponto_da_pousada() -> Marker3D:
	var onde := onde_acorda(Jogo.partida)
	var ponto := chegada("pousada_" + onde.cidade) if onde.regiao == id else null
	if ponto == null and not cidades.is_empty():
		ponto = chegada("pousada_" + cidades[0])
	return ponto if ponto else $Chegadas.get_child(0)


## De frente para onde o marcador olha, com a câmera atrás.
func _por_na_chegada() -> void:
	var ponto := chegada(_chegada)
	if ponto == null:
		push_error("A região %s não tem a chegada %s" % [id, _chegada])
		ponto = ponto_da_pousada()
	_jogador.teletransportar(ponto.global_position)
	_jogador.virar_para(-ponto.global_basis.z)


# --- Ajudantes comuns à cidade e à floresta ---

const ALTURA_MURO := 6.0


## Altura do chão no ponto, na região aberta. Sem nenhuma (ferramentas, arena), a de Firstia.
static func altura_em(x: float, z: float) -> float:
	if aberta == null:
		return Mundo.terreno_de_firstia().altura(x, z)
	return aberta.terreno.altura(x, z) if aberta.terreno else 0.0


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
