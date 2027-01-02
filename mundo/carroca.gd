class_name Carroca
extends Node3D

## O que uma missão pede para encontrar (dados/missoes.json): registra o feito "achou"/`id` só de o
## jogador chegar perto, uma vez só. A carroça perdida é a primeira; o batedor da Alvorada usa o mesmo.

@export var id: String = "carroca"

var _achada: bool = false

@onready var _area: Area3D = $Area3D


func _ready() -> void:
	add_to_group("carrocas")
	if Jogo.partida and Jogo.partida.feitos.contar("achou", id) > 0:
		_achada = true
	_area.body_entered.connect(_ao_entrar)


func _ao_entrar(corpo: Node3D) -> void:
	if _achada or not corpo.is_in_group("jogador") or Jogo.partida == null:
		return
	_achada = true
	var mundo := get_tree().get_first_node_in_group("mundo")
	var local: String = mundo.local_de(global_position) if mundo else "fundo"
	Jogo.partida.feitos.registrar("achou", id, local, Jogo.partida.relogio.dia)
