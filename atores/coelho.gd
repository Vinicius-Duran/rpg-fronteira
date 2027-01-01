class_name Coelho
extends Monstro
## Sem modelo baixado (plano, "O que já foi verificado": "Não foi encontrado coelho... gratuito com
## animação"): corpo todo em formas primitivas, com o salto animado por Tween em vez de
## AnimationPlayer (ver "Interfaces" da Tarefa 9). Reaproveita o resto da máquina de estados de
## Monstro (percepção, desistência, vaga de ataque, flash/congelamento no impacto) sem alterá-la.

const COR_PELAGEM := Color(0.88, 0.86, 0.82)
const COR_LAMINA := Color(0.75, 0.76, 0.78)
const COR_OLHOS := Color(0.85, 0.05, 0.08)
const RAIO_TRONCO := 0.22

# Code review ciclo 1, achado 6c: quem decide o pouso é is_on_floor() (ver _processar_atacando),
# não mais um tempo fixo — um tempo fixo pousava (e causava dano) com o bote ainda no ar, porque
# 0,3 s era menor que o voo real sob a gravidade do projeto. TEMPO_MAXIMO_VOO é só uma rede de
# segurança para o caso raro de o bote nunca encostar o chão (preso contra alguma geometria).
const TEMPO_MAXIMO_VOO := 1.5
const ALTURA_VOO := 2.5
# "Saltar deve ser uma defesa que funciona" (o pulo do herói sobe 2 m): se a altura do jogador ao
# pousar o bote diferir mais que isso do coelho, o bote erra — o coelho pousa sempre à altura do
# chão, então um herói ainda no ar escapa.
const TOLERANCIA_ALTURA_POUSO := 1.0
# Alcance de mordida ao pousar — não é o alcance do bote (3 m, a distância que o salto percorre):
# o jogador pode ter se movido durante o voo, então quem decide o acerto é a distância real no
# pouso, como qualquer outro golpe corpo a corpo.
const ALCANCE_MORDIDA := 1.0

var _corpo: Node3D
var _voando: bool = false
var _tempo_voo: float = 0.0
var _tween_corpo: Tween

func _ready() -> void:
	_montar_corpo()
	super._ready()

func _montar_corpo() -> void:
	_corpo = Node3D.new()
	add_child(_corpo)
	var anim_vazia := AnimationPlayer.new() # ver Monstro._anim: vazio de propósito, só para congelar()/flash() acharem o nó
	anim_vazia.name = "AnimationPlayer" # nome explícito: get_node por string abaixo depende dele
	_corpo.add_child(anim_vazia)
	_visual = _corpo
	_anim = anim_vazia
	var tronco := _esfera(RAIO_TRONCO, COR_PELAGEM)
	tronco.position = Vector3(0.0, 0.32, 0.0)
	_corpo.add_child(tronco)
	var cabeca := _esfera(0.14, COR_PELAGEM)
	cabeca.position = Vector3(0.0, 0.55, 0.14)
	_corpo.add_child(cabeca)
	for lado in [-1.0, 1.0]: # olhos vermelhos: ameaça, e mostram para onde ele vai saltar
		var olho := _esfera(0.035, COR_OLHOS)
		olho.position = Vector3(lado * 0.06, 0.59, 0.255)
		_corpo.add_child(olho)
	for lado in [-1.0, 1.0]:
		var braco := _capsula(0.045, 0.24, COR_PELAGEM)
		braco.position = Vector3(lado * 0.2, 0.36, 0.12)
		braco.rotation_degrees.x = 90.0
		_corpo.add_child(braco)
	for lado in [-1.0, 1.0]:
		var perna := _capsula(0.07, 0.28, COR_PELAGEM)
		perna.position = Vector3(lado * 0.1, 0.14, 0.0)
		_corpo.add_child(perna)
	for lado in [-1.0, 1.0]: # orelhas longas
		var orelha := _capsula(0.035, 0.38, COR_PELAGEM)
		orelha.position = Vector3(lado * 0.06, 0.86, 0.1)
		orelha.rotation_degrees = Vector3(lado * -6.0, 0.0, 0.0)
		_corpo.add_child(orelha)
	var lamina := MeshInstance3D.new()
	var malha_lamina := BoxMesh.new()
	malha_lamina.size = Vector3(0.03, 0.09, 0.6)
	lamina.mesh = malha_lamina
	var material_lamina := StandardMaterial3D.new()
	material_lamina.albedo_color = COR_LAMINA
	material_lamina.metallic = 0.8
	material_lamina.roughness = 0.3
	lamina.material_override = material_lamina
	lamina.position = Vector3(0.2, 0.38, 0.5)
	_corpo.add_child(lamina)

func _esfera(raio: float, cor: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = raio
	mesh.height = raio * 2.0
	mi.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	mi.material_override = material
	return mi

func _capsula(raio: float, altura: float, cor: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = raio
	mesh.height = altura
	mi.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	mi.material_override = material
	return mi

## Sobrescreve a preparação da classe-base: o dano da base é checado na posição atual, antes de
# qualquer deslocamento — o bote do coelho precisa checar DEPOIS de pousar (ver _pousar), não aqui.
func _processar_preparando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _tempo_estado == 0.0:
		_agachar()
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["preparacao"]):
		_saltar()

func _tempo_ate_pousar() -> float:
	return 2.0 * ALTURA_VOO / _gravidade

func _ponto_da_arma() -> Vector3:
	return _corpo.global_transform * Vector3(0.2, 0.4, 0.75)

## Parado no meio do bote (aparado ou paralisado), cai ali mesmo e desfaz o achatado do corpo.
func _largar_ataque() -> void:
	super._largar_ataque()
	_voando = false
	velocity.x = 0.0
	velocity.z = 0.0
	_tocar_tween_corpo(Vector3.ONE, 0.1)

func _agachar() -> void:
	_tocar_tween_corpo(Vector3(1.2, 0.65, 1.2), float(_dados["preparacao"]) * 0.8)

## Direção e velocidade horizontal decididas aqui, uma única vez — o bote não se guia no ar atrás
## do jogador (code review ciclo 1, achado 6d: um passo para o lado durante o voo precisa escapar).
## Velocidade calibrada para cobrir o alcance inteiro até o pouso real: o tempo de voo sob a
## gravidade do projeto é 2 * ALTURA_VOO / gravidade (sobe e desce à mesma velocidade).
func _saltar() -> void:
	Som.tocar("coelho_ataque", global_position)
	estado = "atacando"
	_tempo_estado = 0.0
	_voando = true
	_tempo_voo = 0.0
	if _jogador:
		var direcao := _jogador.global_position - global_position
		direcao.y = 0.0
		if direcao.length() > 0.01:
			var velocidade_horizontal: float = float(_dados["alcance"]) / _tempo_ate_pousar()
			var plano := direcao.normalized() * velocidade_horizontal
			velocity.x = plano.x
			velocity.z = plano.z
	velocity.y = ALTURA_VOO
	_tocar_tween_corpo(Vector3(0.85, 1.25, 0.85), 0.1)

## Durante o voo, mantém a velocidade do bote (a base zeraria x/z a cada quadro); fora dele, volta
## ao comportamento normal de "atacando" (intervalo até a próxima perseguição).
func _processar_atacando(delta: float) -> void:
	_tempo_estado += delta
	if _voando:
		var antes := _tempo_voo
		_tempo_voo += delta
		var aviso := _tempo_ate_pousar() - ANTECEDENCIA_AVISO
		if antes < aviso and _tempo_voo >= aviso:
			_avisar_golpe()
		# is_on_floor() primeiro — é o pouso real (achado 6c); TEMPO_MAXIMO_VOO só entra se o
		# bote nunca encostar o chão.
		if is_on_floor() or _tempo_voo >= TEMPO_MAXIMO_VOO:
			_pousar()
		return
	velocity.x = 0.0
	velocity.z = 0.0
	if _tempo_estado >= float(_dados["intervalo"]):
		estado = "perseguindo"
		_tempo_estado = 0.0

## "Dano coerente com onde o coelho está" — checa no ponto de pouso real, não no início do bote; a
## colisão de CharacterBody3D já impede atravessar parede ou terminar dentro do herói (move_and_slide
## em _physics_process, herdado de Monstro, encosta e para nos dois como qualquer outro monstro).
func _pousar() -> void:
	_voando = false
	velocity.x = 0.0
	velocity.z = 0.0
	_tocar_tween_corpo(Vector3.ONE, 0.15, Tween.EASE_OUT)
	if _jogador == null:
		return
	var distancia := global_position.distance_to(_jogador.global_position)
	var diferenca_altura := absf(_jogador.global_position.y - global_position.y)
	if distancia <= ALCANCE_MORDIDA and diferenca_altura <= TOLERANCIA_ALTURA_POUSO and _no_cone(_jogador.global_position):
		_jogador.receber_golpe(int(_dados["dano"]), self)

## Agachar/saltar só mexem no próprio tween (nunca guardado antes) — sem isto, ser interrompido no
## meio de um dos dois (ver receber_golpe) deixava um tween antigo correndo por cima do que o
## reset de escala acabou de fazer.
func _tocar_tween_corpo(escala: Vector3, duracao: float, facilidade: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	if _tween_corpo:
		_tween_corpo.kill()
	_tween_corpo = create_tween()
	_tween_corpo.tween_property(_corpo, "scale", escala, duracao).set_trans(Tween.TRANS_SINE).set_ease(facilidade)

func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	var estava_vivo := estado != "morto"
	var estava_na_pose := estado in ["preparando", "atacando"]
	if interrompe and estado == "atacando":
		_voando = false # senão ficaria preso "voando" para sempre se o bote for interrompido no ar
	super.receber_golpe(dano, origem, interrompe)
	# Interrompido (ferido) ou morto vindo de agachado/saltando: só _pousar() desfaz a escala do
	# agachar/bote, e golpe que interrompe ou mata nunca chega lá — sem isto, o corpo ficava
	# achatado ou esticado para sempre (code review ciclo 1, achado 6b).
	if estava_vivo and estava_na_pose and estado in ["ferido", "morto"]:
		if _tween_corpo:
			_tween_corpo.kill()
		_corpo.scale = Vector3.ONE
	if estava_vivo and estado == "morto":
		# Monstro.receber_golpe desliga a física no mesmo golpe que mata: sem isto, o coelho morto
		# no ar ficaria flutuando.
		global_position.y = _altura_do_chao()
		# Tomba de lado; sobe um raio porque o pivô fica nos pés e o corpo entraria no chão.
		var tween := create_tween().set_parallel()
		tween.tween_property(_corpo, "rotation_degrees:z", 90.0, 0.3)
		tween.tween_property(_corpo, "position:y", RAIO_TRONCO, 0.3)

func _altura_do_chao() -> float:
	var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 20.0)
	var ignorados: Array[RID] = []
	for corpo in get_tree().get_nodes_in_group("monstros") + get_tree().get_nodes_in_group("jogador"):
		ignorados.append(corpo.get_rid())
	consulta.exclude = ignorados
	var acerto := get_world_3d().direct_space_state.intersect_ray(consulta)
	return acerto["position"].y if acerto else global_position.y
