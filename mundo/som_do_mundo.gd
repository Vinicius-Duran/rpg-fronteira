class_name SomDoMundo
extends Node
## Passos do herói conforme o chão e música conforme o lugar e a hora. Só observa: nada no jogo
## depende deste nó.

## Instantes de cada animação em que um pé encosta no chão, medidos nos ossos dos pés.
const PISADAS := {"Walk": [0.62, 1.29], "Trote": [0.42, 0.91], "Sprint": [0.01, 0.34]}
## Menos que isto sem chão é só o relevo, não uma queda.
const QUEDA := 0.15
const MUSICAS := {"firstia": "cidade"} # fora da cidade é sempre a floresta

@onready var _mundo: Mundo = get_parent()
@onready var _jogador: Jogador = _mundo.get_node("Jogador")
@onready var _firstia: Firstia = _mundo.get_node("Firstia")
@onready var _anim: AnimationPlayer = _jogador.find_children("*", "AnimationPlayer", true, false)[0]

var _animacao := ""
var _posicao := 0.0
var _no_ar := 0.0 # segundos sem chão


func _exit_tree() -> void:
	Som.musica_de_luta("")
	Som.trocar_musica("")


func _physics_process(delta: float) -> void:
	Som.trocar_musica(musica_para(_mundo.local_atual, Jogo.partida != null and Jogo.partida.relogio.eh_noite()))
	var no_chao := _jogador.is_on_floor()
	if no_chao and (_no_ar > QUEDA or _pisou()):
		var ponto := _jogador.global_position
		Som.tocar("passo_" + superficie(ponto), ponto)
	_no_ar = 0.0 if no_chao else _no_ar + delta


static func musica_para(local: String, noite: bool) -> String:
	return "noite" if noite else MUSICAS.get(local, "floresta")


func superficie(ponto: Vector3) -> String:
	return _firstia.superficie_em(ponto) if ponto.z < Mundo.Z_PORTAO else "terra"


func _pisou() -> bool:
	# Ao trocar de passada o ciclo continua de onde estava: nada foi cruzado ainda.
	var antes := _posicao if _anim.current_animation == _animacao else _anim.current_animation_position
	_animacao = _anim.current_animation
	if not PISADAS.has(_animacao):
		return false
	_posicao = _anim.current_animation_position
	return PISADAS[_animacao].any(func(t: float) -> bool: return cruzou(antes, _posicao, t))


## A animação passou por `t` desde a leitura anterior, contando a volta ao começo.
static func cruzou(antes: float, agora: float, t: float) -> bool:
	if agora >= antes:
		return antes < t and t <= agora
	return t > antes or t <= agora
