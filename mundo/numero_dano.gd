class_name NumeroDano
extends Node3D

const DURACAO := 0.8
const VELOCIDADE_SUBIDA := 1.2
const CENA := preload("res://mundo/numero_dano.tscn")

@onready var _rotulo: Label3D = $Label3D

var _tempo: float = 0.0

## Instancia, posiciona e preenche o número flutuante — usada por quem causa dano (golpe de
## espada, habilidades) para não duplicar estas quatro linhas em cada chamador.
static func mostrar(raiz: Node, posicao: Vector3, dano: int, cor: Color = Color.WHITE, escala: float = 1.0, critico: bool = false) -> void:
	var numero := CENA.instantiate()
	raiz.add_child(numero)
	numero.global_position = posicao + Vector3(0.0, 2.0, 0.0)
	numero.definir(dano)
	numero._rotulo.modulate = cor
	numero.scale = Vector3.ONE * escala
	if critico:
		numero._destacar(escala)

## Crítico: maior, dourado com borda vermelha, e chega num estalo.
func _destacar(escala: float) -> void:
	_rotulo.text += "!"
	_rotulo.modulate = Color(1.0, 0.86, 0.25)
	_rotulo.outline_modulate = Color(0.72, 0.06, 0.05)
	_rotulo.outline_size = 22
	create_tween().tween_property(self, "scale", Vector3.ONE * escala * 1.7, 0.22).from(Vector3.ONE * escala * 3.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func definir(dano: int) -> void:
	_rotulo.text = str(dano)

func _process(delta: float) -> void:
	_tempo += delta
	position.y += VELOCIDADE_SUBIDA * delta
	_rotulo.modulate.a = clampf(1.0 - _tempo / DURACAO, 0.0, 1.0)
	_rotulo.outline_modulate.a = _rotulo.modulate.a
	if _tempo >= DURACAO:
		queue_free()
