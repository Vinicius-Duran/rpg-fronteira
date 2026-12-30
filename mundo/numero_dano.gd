class_name NumeroDano
extends Node3D

const DURACAO := 0.8
const VELOCIDADE_SUBIDA := 1.2

@onready var _rotulo: Label3D = $Label3D

var _tempo: float = 0.0

func definir(dano: int) -> void:
	_rotulo.text = str(dano)

func _process(delta: float) -> void:
	_tempo += delta
	position.y += VELOCIDADE_SUBIDA * delta
	_rotulo.modulate.a = clampf(1.0 - _tempo / DURACAO, 0.0, 1.0)
	if _tempo >= DURACAO:
		queue_free()
