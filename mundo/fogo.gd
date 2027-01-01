class_name Fogo
extends Node3D
## Fogueira ou tocha: chama, faíscas e luz que treme. `escala` 1 é uma fogueira de acampamento.

@export var escala: float = 1.0

@onready var _luz: OmniLight3D = $Luz

var _fase := randf() * 100.0


func _ready() -> void:
	$Chama.scale = Vector3.ONE * escala
	_luz.omni_range = 5.0 + 9.0 * escala
	_luz.position.y = 0.5 + 0.5 * escala


func _process(delta: float) -> void:
	_fase += delta
	_luz.light_energy = 2.6 + 0.5 * sin(_fase * 9.0) + 0.3 * sin(_fase * 23.0)
