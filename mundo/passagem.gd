class_name Passagem
extends Area3D
## Onde se atravessa para outra região. Não tem aparência: o arco ou o túnel é da região que a usa.
## De perto, a outra região começa a carregar em segundo plano; pisar aqui leva até ela.

const PERTO := 55.0 # dá uns 8 s a quem vem correndo
const LONGE := 90.0

## Região do outro lado. Se ela não existe no jogo, a passagem não leva a lugar nenhum.
@export var destino: String = ""
## Nome do marcador em que se chega lá.
@export var chegada: String = ""

var _preparou: bool = false


func _ready() -> void:
	set_physics_process(Regiao.existe(destino))


func _physics_process(_delta: float) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Jogador
	if jogador == null:
		return
	var longe := global_position.distance_to(jogador.global_position)
	if longe < PERTO:
		_preparou = true
		Travessia.preparar(destino)
	elif _preparou and longe > LONGE:
		_preparou = false
		Travessia.desistir(destino)
	# Só "livre": no meio de um golpe, esquiva ou habilidade, atravessa assim que acabar.
	if jogador.estado == "livre" and not jogador.habilidade_em_curso() and overlaps_body(jogador):
		Travessia.ir(get_tree().get_first_node_in_group("mundo"), destino, chegada)
