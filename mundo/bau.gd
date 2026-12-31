class_name Bau
extends Node3D

## Baú de descoberta: abre uma vez (tecla "interagir", dentro da Area3D), dá ouro e poção, e
## registra o feito "abriu" para o `id` dele — ao carregar uma partida salva que já tenha esse
## feito, nasce aberto e não dá a recompensa de novo (test_bau_abre_uma_vez).

@export var id: String = ""
@export var ouro: int = 20
@export var pocoes: int = 1

var aberto: bool = false

var _dentro: bool = false

@onready var _tampa: Node3D = $Tampa
@onready var _area: Area3D = $Area3D


func _ready() -> void:
	add_to_group("baus")
	if Jogo.partida and Jogo.partida.feitos.contar("abriu", id) > 0:
		aberto = true
		_tampa.rotation_degrees.x = -100.0
	_area.body_entered.connect(_ao_entrar)
	_area.body_exited.connect(_ao_sair)


func _ao_entrar(corpo: Node3D) -> void:
	if corpo.is_in_group("jogador"):
		_dentro = true


func _ao_sair(corpo: Node3D) -> void:
	if corpo.is_in_group("jogador"):
		_dentro = false


func _unhandled_input(event: InputEvent) -> void:
	if aberto or not _dentro:
		return
	if event.is_action_pressed("interagir"):
		abrir()
		get_viewport().set_input_as_handled()


func abrir() -> void:
	if aberto:
		return
	aberto = true
	create_tween().tween_property(_tampa, "rotation_degrees:x", -100.0, 0.4)
	if Jogo.partida == null:
		return
	var mundo := get_tree().get_first_node_in_group("mundo")
	var local: String = mundo.local_de(global_position) if mundo else "fundo"
	Jogo.partida.feitos.registrar("abriu", id, local, Jogo.partida.relogio.dia)
	Jogo.partida.inventario.ouro += ouro
	Jogo.partida.inventario.adicionar("pocao", pocoes)
