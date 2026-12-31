class_name Firstia
extends Node3D

## A cidade: muralha, portão e prédios.

const Z_PORTAO := Mundo.Z_PORTAO


func _ready() -> void:
	_construir_muralha()
	for segmento in SEGMENTOS_MURALHA_VISIVEL:
		Mundo.muro_invisivel(self, segmento[0], segmento[1], Mundo.ALTURA_MURO, 1 | Mundo.CAMADA_MURO_INVISIVEL)
	_construir_telhado_homeA()


# --- Muralha e portão de Firstia (visual KayKit + colisão invisível à parte) ---

const ESCALA_MURALHA := 4.0
const COMPRIMENTO_SEGMENTO := 2.0 * ESCALA_MURALHA
const LARGURA_PORTAO := 6.0

const CIDADE_MIN_X := -32.0
const CIDADE_MAX_X := 32.0
const CIDADE_MIN_Z := -24.0

const CENA_MURO := preload("res://modelos/construcoes/wall_straight.gltf")
const CENA_PORTAO := preload("res://modelos/construcoes/wall_straight_gate.gltf")
const CENA_QUINA := preload("res://modelos/construcoes/wall_corner_A_outside.gltf")

# Colisores da muralha de Firstia (visível, camadas 1+2 — ver CAMADA_MURO_INVISIVEL) + limites
# laterais da floresta (sem equivalente visual, só camada 2), pensados para barrar o pulo de 2 m do
# herói e um futuro pulo duplo (ver atores/jogador.gd).
## Cada trecho é um segmento alinhado a um eixo (_muro_invisivel só sabe fazer caixa reta); um
## trecho diagonal vira caixa alinhada ao eixo dominante e deixa vão de um lado e bloqueia chão
## válido do outro na transição — por isso toda largura muda em "L" (dois trechos retos) em vez
## de uma diagonal direta, e cada recuo (ver abaixo) é um "L" duplo (um nicho) em vez de alargar a
## trilha inteira.

## Os cinco trechos que coincidem com a malha visível da muralha de pedra (_construir_muralha):
## marcados explicitamente aqui (não deduzidos por coordenada) porque só eles precisam da camada 1 —
## a malha do KayKit não tem colisão própria, e sem isso a câmera atravessava pedra visível. Os dois
## últimos (z=40) são as duas alas do portão; o vão entre elas (x entre -3 e 3) fica sem colisor de
## propósito, para a câmera não travar no ar sobre o vão.
const SEGMENTOS_MURALHA_VISIVEL := [
	[Vector2(-32.0, -24.0), Vector2(32.0, -24.0)],
	[Vector2(32.0, -24.0), Vector2(32.0, 40.0)],
	[Vector2(-32.0, -24.0), Vector2(-32.0, 40.0)],
	[Vector2(-32.0, 40.0), Vector2(-3.0, 40.0)],
	[Vector2(3.0, 40.0), Vector2(32.0, 40.0)],
]


# --- Telhado alcançável de HomeA: colisão tirada da própria malha, não uma caixa inventada ---

## HomeA (a casa mais baixa de Firstia) é a única com um telhado de verdade pisável: medido a
## inclinação de cada face do topo contra a malha real (create_trimesh_shape), a maior parte do
## telhado fica entre 44,4° e 47,7° — em cima do floor_max_angle padrão (45°), que trataria parte
## dele como piso e parte como parede no mesmo caso, fazendo o herói escorregar/tremer ao pisar
## (ver Jogador._ready, onde floor_max_angle sobe para cobrir essa faixa real). A colisão em caixa
## simples (BoxShape3D_homeA, removida) dava uma AABB; esta troca pela malha de verdade, para os pés
## encostarem na telha visível e não numa caixa invisível por cima dela.
func _construir_telhado_homeA() -> void:
	var casa := get_node("HomeA")
	var resultado := Mundo.primeira_malha(casa)
	var malha: Mesh = resultado[0]
	if malha == null:
		return
	var corpo := StaticBody3D.new()
	corpo.name = "TelhadoHomeA"
	var colisao := CollisionShape3D.new()
	colisao.shape = malha.create_trimesh_shape()
	# _primeira_malha acumula a partir do próprio "casa" (não dos filhos dele), então o transform
	# devolvido já é relativo ao PAI de casa (_firstia) — por isso corpo entra em _firstia, não em
	# casa (se entrasse em casa, o transform de casa seria aplicado duas vezes: uma aqui, outra pela
	# própria árvore).
	colisao.transform = resultado[1]
	corpo.add_child(colisao)
	add_child(corpo)


func _construir_muralha() -> void:
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), 8)
	_linha_de_muro(Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), Vector2(CIDADE_MAX_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), Vector2(CIDADE_MIN_X, Z_PORTAO), 8)
	_linha_de_muro(Vector2(CIDADE_MIN_X, Z_PORTAO), Vector2(-4.0, Z_PORTAO), 4)
	_linha_de_muro(Vector2(4.0, Z_PORTAO), Vector2(CIDADE_MAX_X, Z_PORTAO), 4)
	_instanciar_portao(Vector3(0.0, 0.0, Z_PORTAO))
	for canto in [
		[Vector2(CIDADE_MIN_X, CIDADE_MIN_Z), 0.0],
		[Vector2(CIDADE_MAX_X, CIDADE_MIN_Z), PI / 2.0],
		[Vector2(CIDADE_MAX_X, Z_PORTAO), PI],
		[Vector2(CIDADE_MIN_X, Z_PORTAO), -PI / 2.0],
	]:
		_instanciar_muro(CENA_QUINA, Vector3(canto[0].x, 0.0, canto[0].y), canto[1])


func _linha_de_muro(a: Vector2, b: Vector2, quantidade: int) -> void:
	var ao_longo_de_x := absf(b.x - a.x) >= absf(b.y - a.y)
	var rotacao := 0.0 if ao_longo_de_x else PI / 2.0
	for i in quantidade:
		var t := (float(i) + 0.5) / float(quantidade)
		var centro := a.lerp(b, t)
		_instanciar_muro(CENA_MURO, Vector3(centro.x, 0.0, centro.y), rotacao)


func _instanciar_muro(cena: PackedScene, posicao: Vector3, rotacao_y: float) -> void:
	var peca := cena.instantiate()
	peca.scale = Vector3.ONE * ESCALA_MURALHA
	peca.rotation.y = rotacao_y
	peca.position = posicao
	add_child(peca)

const NOMES_FOLHA_PORTAO := ["wall_straight_gate_door_left", "wall_straight_gate_door_right"]
const ANGULO_PORTAO_ABERTO := 100.0 # graus; abre pra fora o bastante pra não sobrar madeira no vão

## O vão de colisão do portão (ver SEGMENTOS_MURALHA_VISIVEL) já deixa passagem livre; sem girar as
## folhas, a malha do gltf mostrava o portão fechado e o herói atravessava a madeira visualmente.
func _instanciar_portao(posicao: Vector3) -> void:
	var peca := CENA_PORTAO.instantiate()
	peca.scale = Vector3.ONE * ESCALA_MURALHA
	peca.position = posicao
	for nome in NOMES_FOLHA_PORTAO:
		var folha := peca.find_child(nome, true, false) as Node3D
		if folha == null:
			continue
		var sinal := -1.0 if nome.ends_with("left") else 1.0
		folha.rotation.y = sinal * deg_to_rad(ANGULO_PORTAO_ABERTO)
	add_child(peca)
