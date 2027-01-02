class_name Grupo
extends Node3D
## Um conjunto de monstros que nasce, morre e reaparece junto (Tarefa 9). Sem .tscn próprio: basta
## um Node3D na cena do mundo com este script e `ids`/`nome_grupo` preenchidos no editor — monta os
## próprios filhos em `_ready()`, numa formação circular ao redor da posição onde foi colocado.

signal vencido(nome_grupo: String)

const CENAS := {
	"goblin": preload("res://atores/monstro.tscn"),
	"coelho": preload("res://atores/coelho.tscn"),
	"bruto": preload("res://atores/bruto.tscn"),
	"redcap": preload("res://atores/redcap.tscn"),
	"lobo_jovem": preload("res://atores/lobo_jovem.tscn"),
	"packhound": preload("res://atores/packhound.tscn"),
	"javali": preload("res://atores/javali.tscn"),
	"pantera": preload("res://atores/pantera.tscn"),
	"tigre": preload("res://atores/tigre.tscn"),
	"slime_verde": preload("res://atores/slime_verde.tscn"),
	"mantis": preload("res://atores/mantis.tscn"),
	"serpente": preload("res://atores/serpente.tscn"),
}
const DISTANCIA_REAPARECER := 40.0
const TEMPO_REAPARECER := 180.0
const ALCANCE_VISIVEL := 80.0 # mais longe que isto o monstro nem é desenhado
const SOMBRA_MINIMA := 0.25 # peça menor que isto (nariz, presa) não projeta sombra: a da cabeça já cobre

@export var ids: Array[String] = []
@export var nome_grupo: String = ""
@export var raio: float = 3.0

var _vivos: Array[Monstro] = []
var _transformacoes: Array[Transform3D] = []
var _jogador: Node3D
var _tempo_desde_morte: float = -1.0

func _ready() -> void:
	_jogador = get_tree().get_first_node_in_group("jogador")
	var no_mundo := get_tree().get_first_node_in_group("mundo") != null
	for ponto in formacao():
		if no_mundo: # fora da arena o chão tem relevo, e cada um nasce na altura do seu ponto
			var g := global_position + ponto
			ponto.y = Mundo.altura_em(g.x, g.z) - global_position.y
		_transformacoes.append(Transform3D(Basis(), ponto))
	child_entered_tree.connect(_receber)
	for i in ids.size():
		_spawnar(i)

## Onde cada membro nasce, em relação ao grupo.
func formacao() -> Array[Vector3]:
	var pontos: Array[Vector3] = []
	for i in ids.size():
		var angulo := TAU * i / float(ids.size())
		pontos.append(Vector3(sin(angulo), 0.0, cos(angulo)) * raio)
	return pontos

func _spawnar(indice: int) -> void:
	var monstro: Monstro = CENAS[ids[indice]].instantiate()
	monstro.transform = _transformacoes[indice]
	add_child(monstro)

## Todo monstro que entra no grupo, também o que nasce no meio da luta: filhote de slime, reforço de matilha.
func _receber(no: Node) -> void:
	var monstro := no as Monstro
	if monstro == null or monstro in _vivos or monstro.estado == "morto":
		return
	_vivos.append(monstro)
	monstro.morreu.connect(_ao_morrer)
	monstro.partiu.connect(_sair)
	monstro.ferido.connect(_acordar)
	if not monstro.is_node_ready():
		await monstro.ready
	# No relevo, o ponto da rota nunca fica exatamente na altura dos pés.
	var nav: NavigationAgent3D = monstro.get_node("NavigationAgent3D")
	nav.path_desired_distance = 1.0
	nav.path_search_max_polygons = 300 # alvo inalcançável não faz a busca varrer a mata inteira
	if monstro.id == "coelho":
		nav.navigation_layers = Floresta.NAVEGACAO_CAMPOS
	for malha: GeometryInstance3D in monstro.find_children("*", "GeometryInstance3D", true, false):
		malha.visibility_range_end = ALCANCE_VISIVEL
		var tamanho := (malha.get_aabb().size * malha.global_basis.get_scale()).abs()
		if tamanho[tamanho.max_axis_index()] < SOMBRA_MINIMA:
			malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Quem fere um de longe chama todos.
func _acordar() -> void:
	for monstro in _vivos:
		monstro.acordar()

## "Se quem ataca morre ou desiste, a vaga precisa ser liberada" é automático (Monstro conta vivos
## em preparando/atacando a cada quadro — ver Monstro._vaga_de_ataque_livre); aqui só cuida do
## grupo como um todo: quando o último cai, começa a contagem para reaparecer.
func _ao_morrer(monstro: Monstro) -> void:
	if not (monstro is SlimeVerde and monstro.se_divide): # este só sai quando os filhotes já entraram
		_sair(monstro)

func _sair(monstro: Monstro) -> void:
	_vivos.erase(monstro)
	if not _vivos.is_empty():
		return
	_tempo_desde_morte = 0.0
	if monstro.morto_por is Monstro: # o último foi caçado: reaparecem, mas a vitória não é do herói
		return
	# Registra a cada vitória, não só na primeira: code review do ciclo 1, achado 5 — uma missão
	# que peça `quantidade > 1` de "venceu_grupo" (ver Missoes.pronta) nunca completaria se o grupo
	# só contasse na primeira vez, e o grupo foi desenhado para ser vencido de novo após reaparecer.
	if Jogo.partida:
		Jogo.partida.feitos.registrar("venceu_grupo", nome_grupo, _local_atual(), Jogo.partida.relogio.dia)
	vencido.emit(nome_grupo)

## A arena não tem nó "mundo" — por isso o grupo continua funcionando lá com "arena" de sempre.
func _local_atual() -> String:
	var mundo := get_tree().get_first_node_in_group("mundo")
	return mundo.local_de(global_position) if mundo else "arena"

func _process(delta: float) -> void:
	if _tempo_desde_morte < 0.0:
		return
	_tempo_desde_morte += delta
	if _tempo_desde_morte < TEMPO_REAPARECER or not _pode_reaparecer():
		return
	_reaparecer()

## "Reaparece 180 s após a última morte se o jogador estiver a mais de 40 m e fora da vista" — as
## duas condições são independentes: perto mas de costas, ou longe mas olhando, ainda impedem.
## Checa os corpos (que vão sumir, talvez longe da formação) e os pontos da formação (onde os novos
## vão surgir): nenhum dos dois pode acontecer na frente do jogador.
func _pode_reaparecer() -> bool:
	if _jogador == null or not is_instance_valid(_jogador):
		return true
	var pontos: Array[Vector3] = []
	for transformacao in _transformacoes:
		pontos.append(global_transform * transformacao.origin)
	for filho in get_children():
		if filho is Monstro:
			pontos.append(filho.global_position)
	for ponto in pontos:
		if ponto.distance_to(_jogador.global_position) <= DISTANCIA_REAPARECER or _jogador.camera_ve(ponto):
			return false
	return true

func _reaparecer() -> void:
	_tempo_desde_morte = -1.0
	for filho in get_children():
		if filho is Monstro:
			filho.queue_free()
	_vivos.clear()
	for i in ids.size():
		_spawnar(i)
