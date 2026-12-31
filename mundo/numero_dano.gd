class_name NumeroDano
extends Node3D

const DURACAO := 0.8
const VELOCIDADE_SUBIDA := 1.2
const CENA := preload("res://mundo/numero_dano.tscn")

@onready var _rotulo: Label3D = $Label3D

var _tempo: float = 0.0

## Instancia, posiciona e preenche o número flutuante — usada por quem causa dano (golpe de
## espada, habilidades) para não duplicar estas quatro linhas em cada chamador.
static func mostrar(raiz: Node, posicao: Vector3, dano: int, cor: Color = Color.WHITE, escala: float = 1.0) -> void:
	var numero := CENA.instantiate()
	raiz.add_child(numero)
	numero.global_position = posicao + Vector3(0.0, 2.0, 0.0)
	numero.definir(dano)
	numero._rotulo.modulate = cor
	numero.scale = Vector3.ONE * escala

func definir(dano: int) -> void:
	_rotulo.text = str(dano)

func _process(delta: float) -> void:
	_tempo += delta
	position.y += VELOCIDADE_SUBIDA * delta
	_rotulo.modulate.a = clampf(1.0 - _tempo / DURACAO, 0.0, 1.0)
	if _tempo >= DURACAO:
		queue_free()
