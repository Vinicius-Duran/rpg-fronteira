class_name TronoRei
extends Node3D
## O cenário do Rei Goblin: trono de madeira e presas, estandartes, saque amontoado, caldeirões
## acesos e as espadas de quem tentou antes. Frente do trono = -Z, para onde o rei olha sentado.

const PASTA := "res://modelos/objetos/%s.gltf"
const COR_OSSO := Color(0.88, 0.82, 0.68)
const COR_MADEIRA := Color(0.27, 0.18, 0.12)
const COR_FOGO := Color(1.0, 0.45, 0.08)
const ESCALA_SAQUE := 4.0

var corpo: StaticBody3D = StaticBody3D.new()

func _ready() -> void:
	_trono()
	for lado in [-1.0, 1.0]:
		_estandarte(lado)
		_fogueira(Vector3(lado * 4.6, 0.0, -1.2))
	_saque()
	_espadas()

func _trono() -> void:
	var cadeira := _objeto("Chair_1", Vector3(0.0, 0.0, 0.75), Vector3(3.6, 1.55, 2.6), 180.0)
	cadeira.name = "Cadeira"
	# Presas enormes abraçam o encosto e um leque de estacas fecha atrás.
	for lado in [-1.0, 1.0]:
		AparenciaGoblin.peca(self, Malhas.tubo([Vector3(lado * 1.1, 0.0, 1.0), Vector3(lado * 1.75, 1.3, 1.1), Vector3(lado * 1.7, 2.8, 1.0), Vector3(lado * 1.05, 4.1, 0.75)],
			[Vector2(0.30, 0.30), Vector2(0.27, 0.27), Vector2(0.18, 0.18), Vector2.ZERO], Vector3.BACK, 10), COR_OSSO)
		AparenciaGoblin.peca(self, Malhas.tubo([Vector3(lado * 1.2, 0.0, -0.4), Vector3(lado * 1.55, 0.7, -0.9), Vector3(lado * 1.35, 1.2, -1.5)],
			[Vector2(0.17, 0.17), Vector2(0.13, 0.13), Vector2.ZERO], Vector3.BACK, 8), COR_OSSO.darkened(0.12))
	for i in 7:
		var x := (i - 3) * 0.38
		var alto := 3.9 - absf(i - 3) * 0.42
		AparenciaGoblin.peca(self, Malhas.tubo([Vector3(x, 0.0, 1.5), Vector3(x * 1.15, alto * 0.8, 1.6), Vector3(x * 1.3, alto, 1.65)],
			[Vector2(0.19, 0.16), Vector2(0.16, 0.14), Vector2.ZERO], Vector3.RIGHT, 6), COR_MADEIRA.lightened(0.05 * (i % 3)))
	_solido(Vector3(3.6, 1.0, 1.6), 0.15) # assento
	_solido(Vector3(3.6, 3.6, 1.0), 1.45) # encosto
	add_child(corpo)
	# Parede invisível sobre o encosto: lá em cima nenhum golpe do rei alcançaria.
	Mundo.muro_invisivel(self, Vector2(-1.8, 1.45), Vector2(1.8, 1.45), 12.0)

func _solido(tamanho: Vector3, z: float) -> void:
	var colisao := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	colisao.shape = caixa
	colisao.position = Vector3(0.0, tamanho.y / 2.0, z)
	corpo.add_child(colisao)

func _estandarte(lado: float) -> void:
	var x := lado * 3.1
	AparenciaGoblin.peca(self, Malhas.tubo([Vector3(x, 0.0, 1.4), Vector3(x + lado * 0.05, 2.6, 1.4), Vector3(x, 5.1, 1.4), Vector3(x, 5.6, 1.4)],
		[Vector2(0.11, 0.11), Vector2(0.09, 0.09), Vector2(0.08, 0.08), Vector2.ZERO], Vector3.BACK, 7), COR_MADEIRA)
	AparenciaGoblin.peca(self, Malhas.tubo([Vector3(x - 0.85, 4.75, 1.3), Vector3(x, 4.8, 1.3), Vector3(x + 0.85, 4.75, 1.3)],
		[Vector2(0.05, 0.05), Vector2(0.06, 0.06), Vector2(0.05, 0.05)], Vector3.BACK, 6), COR_MADEIRA)
	_objeto("Banner_1_Cloth", Vector3(x, 4.75, 1.22), Vector3(1.8, 1.55, 1.8), 180.0)

func _fogueira(posicao: Vector3) -> void:
	_objeto("Cauldron", posicao, Vector3.ONE * 1.25, 0.0)
	Efeitos.fogo(self, posicao + Vector3.UP * 0.75, Vector2(1.3, 1.9)).visibility_range_end = 60.0
	var brasas := Efeitos.aura(self, 0.25, 0.6, 9, COR_FOGO, 0.13, true)
	brasas.position = posicao + Vector3.UP * 1.3
	brasas.visibility_range_end = 40.0
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.55, 0.22)
	luz.light_energy = 1.6
	luz.omni_range = 8.0
	luz.position = posicao + Vector3.UP * 1.7
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 40.0
	add_child(luz)

func _saque() -> void:
	_objeto("Chest_Wood", Vector3(2.35, 0.0, 0.1), Vector3.ONE * 1.1, 160.0)
	_objeto("Barrel", Vector3(-2.5, 0.0, 0.5), Vector3.ONE * 1.2, 0.0)
	_objeto("Barrel", Vector3(-2.05, 0.0, -0.55), Vector3.ONE, 40.0)
	_objeto("Shield_Wooden", Vector3(-2.35, 0.55, -0.95), Vector3.ONE * 1.6, 200.0)
	var sorteio := RandomNumberGenerator.new()
	sorteio.seed = 14
	for i in 14:
		var lado := -1.0 if i % 2 else 1.0
		_objeto("Coin_Pile" if i % 3 else "Coin_Pile_2", Vector3(lado * sorteio.randf_range(1.6, 3.2), 0.0, sorteio.randf_range(-1.6, -0.3)),
			Vector3.ONE * ESCALA_SAQUE * sorteio.randf_range(0.7, 1.3), sorteio.randf() * 360.0)

## Armas de quem perdeu, fincadas em volta da clareira.
func _espadas() -> void:
	var sorteio := RandomNumberGenerator.new()
	sorteio.seed = 7
	for i in 11:
		var angulo := TAU * i / 11.0 + sorteio.randf_range(-0.2, 0.2)
		var distancia := sorteio.randf_range(9.5, 14.0)
		var espada := _objeto("Sword_Bronze", Vector3(sin(angulo) * distancia, 0.62, cos(angulo) * distancia), Vector3.ONE * 1.15, 0.0)
		espada.rotation_degrees = Vector3(180.0 + sorteio.randf_range(-22.0, 22.0), sorteio.randf() * 360.0, sorteio.randf_range(-18.0, 18.0))

func _objeto(nome: String, posicao: Vector3, escala: Vector3, giro: float) -> Node3D:
	var no: Node3D = (load(PASTA % nome) as PackedScene).instantiate()
	no.position = posicao
	no.scale = escala
	no.rotation_degrees.y = giro
	add_child(no)
	for malha: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false) + ([no] if no is MeshInstance3D else []):
		malha.visibility_range_end = 70.0
	return no
