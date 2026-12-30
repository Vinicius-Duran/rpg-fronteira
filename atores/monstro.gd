class_name Monstro
extends CharacterBody3D

signal morreu(monstro: Monstro)

const CAMINHO_DADOS := "res://dados/monstros.json"
const PERCEPCAO := 12.0
const DESISTENCIA := 20.0
const ARCO_ATAQUE := deg_to_rad(90.0)
const DURACAO_FERIDO := 0.3
const DURACAO_FLASH := 0.1
const COR_PELE := Color(0.35, 0.55, 0.25)
# "No máximo dois atacam juntos; os demais cercam" (Tarefa 9) — contagem global, não por grupo: um
# bruto e um goblin avulsos também disputam a mesma vaga.
const MAX_ATACANTES_SIMULTANEOS := 2

@export var id: String = "goblin"
# Nome do nó com o modelo 3D, dentro da cena (ver _visual/_anim). "Rogue" cobre o goblin; Bruto usa
# "Barbarian" (Tarefa 9) — Coelho tem script próprio e nunca passa por este export.
@export var nome_no_visual: String = "Rogue"

var vida: int
var estado: String = "parado"
var fator_velocidade: float = 1.0

var _dados: Dictionary
var _origem: Vector3
var _tempo_estado: float = 0.0
var _tempo_paralisia: float = 0.0
var _tempo_desaceleracao: float = 0.0
var _tempo_congelado: float = 0.0
var _velocidade_anim_salva: float = 1.0
var _tempo_flash: float = 0.0
var _material_flash: StandardMaterial3D
var _malhas_visuais: Array[MeshInstance3D] = []
var _jogador: Node3D
var _gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _nav: NavigationAgent3D = $NavigationAgent3D
# get_node_or_null (não $): Coelho monta o próprio visual em código e nunca tem um nó chamado
# "Rogue"/"Barbarian" — ver Coelho._ready(), que não chama super() e preenche estes dois sozinho.
@onready var _visual: Node3D = get_node_or_null(nome_no_visual)
@onready var _anim: AnimationPlayer = _visual.get_node_or_null("AnimationPlayer") if _visual else null
@onready var _colisao: CollisionShape3D = $CollisionShape3D

static func _carregar_dados() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DADOS))

func _ready() -> void:
	add_to_group("monstros")
	_origem = global_position
	_dados = _carregar_dados()[id]
	vida = int(_dados["vida"])
	_jogador = get_tree().get_first_node_in_group("jogador")
	if _visual:
		for malha in _visual.find_children("*", "MeshInstance3D", true, false):
			_malhas_visuais.append(malha)
		_colorir_de_verde()
		if bool(_dados.get("orelhas", false)):
			_adicionar_orelhas()
		_ocultar_armas_extras()
		_aplicar_shader_desenho()
	_preparar_flash()
	_tocar_animacao("Idle", true)

func _physics_process(delta: float) -> void:
	if _tempo_congelado > 0.0:
		_tempo_congelado = maxf(_tempo_congelado - delta, 0.0)
		if _tempo_congelado == 0.0:
			_anim.speed_scale = _velocidade_anim_salva
		return
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravidade * delta

	if _tempo_desaceleracao > 0.0:
		_tempo_desaceleracao = maxf(_tempo_desaceleracao - delta, 0.0)
		if _tempo_desaceleracao == 0.0:
			fator_velocidade = 1.0

	if _tempo_paralisia > 0.0:
		_tempo_paralisia = maxf(_tempo_paralisia - delta, 0.0)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	match estado:
		"parado":
			_processar_parado()
		"perseguindo":
			_processar_perseguindo()
		"preparando":
			_processar_preparando(delta)
		"atacando":
			_processar_atacando(delta)
		"ferido":
			_processar_ferido(delta)
		"morto":
			velocity.x = 0.0
			velocity.z = 0.0
	move_and_slide()

func _process(delta: float) -> void:
	if _tempo_flash <= 0.0:
		return
	_tempo_flash = maxf(_tempo_flash - delta, 0.0)
	if _tempo_flash == 0.0:
		for malha in _malhas_visuais:
			malha.material_overlay = null
		return
	_material_flash.albedo_color.a = _tempo_flash / DURACAO_FLASH
	for malha in _malhas_visuais:
		malha.material_overlay = _material_flash

func flash() -> void:
	_tempo_flash = DURACAO_FLASH

func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if estado == "morto":
		return
	vida = maxi(vida - dano, 0)
	if vida == 0:
		estado = "morto"
		velocity = Vector3.ZERO
		_colisao.disabled = true
		# Morrer ainda congelado por um golpe anterior não pode deixar Death_A pausada para
		# sempre: a partir daqui _physics_process nunca mais roda (física desligada logo abaixo),
		# então ninguém mais restauraria o speed_scale.
		if _tempo_congelado > 0.0:
			_tempo_congelado = 0.0
			_anim.speed_scale = _velocidade_anim_salva
		set_physics_process(false) # sem isso, a gravidade acumula sem colisão e o corpo afunda
		_tocar_animacao("Death_A")
		morreu.emit(self)
		return
	if interrompe and bool(_dados.get("interrompivel", true)) and estado in ["preparando", "atacando"]:
		estado = "ferido"
		_tempo_estado = 0.0
		_tocar_animacao("Hit_A")

func paralisar(segundos: float) -> void:
	_tempo_paralisia = maxf(_tempo_paralisia, segundos)

func congelar(segundos: float) -> void:
	# Golpe que mata já desliga a física (ver receber_golpe) antes de chegar aqui — se ainda
	# congelasse, _tempo_congelado nunca mais decairia e a animação de morte travaria pausada.
	if estado == "morto":
		return
	if _tempo_congelado <= 0.0:
		_velocidade_anim_salva = _anim.speed_scale
	_tempo_congelado = maxf(_tempo_congelado, segundos)
	_anim.speed_scale = 0.0

func desacelerar(fator: float, segundos: float) -> void:
	fator_velocidade = fator
	_tempo_desaceleracao = segundos

func puxar(ponto: Vector3) -> void:
	# ponytail: puxão só dá um impulso na direção do ponto; sem trajetória própria.
	# A habilidade "Azul" (Tarefa 8) é quem vai precisar de algo mais elaborado, se precisar.
	var direcao := ponto - global_position
	direcao.y = 0.0
	if direcao.length() > 0.01:
		velocity.x = direcao.normalized().x * 10.0
		velocity.z = direcao.normalized().z * 10.0

func _processar_parado() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tocar_animacao("Idle", true)
	# Tarefa 9, achado do autor: sem este corte, um monstro que acabou de desistir (a mais de
	# DESISTENCIA da própria origem) e ainda tem o jogador perto (PERCEPCAO é medida dele até o
	# jogador, não até a origem) voltava a perseguir no quadro seguinte, caía de novo em "desistiu"
	# por não ter se movido, e oscilava "parado"/"perseguindo" a cada quadro, parado no lugar. Só
	# nota o jogador de novo quem já está dentro do próprio raio de desistência.
	if global_position.distance_to(_origem) > DESISTENCIA:
		return
	if _jogador and global_position.distance_to(_jogador.global_position) <= PERCEPCAO:
		estado = "perseguindo"

func _processar_perseguindo() -> void:
	if _jogador == null:
		return
	# "Valores iniciais": desistem a 20 m do ponto de origem — não do jogador, que pode estar a
	# qualquer distância sem o monstro nunca ter se afastado da própria origem.
	if global_position.distance_to(_origem) > DESISTENCIA:
		estado = "parado"
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var distancia := global_position.distance_to(_jogador.global_position)
	_olhar_para(_jogador.global_position)
	if distancia <= float(_dados["alcance"]):
		if not _vaga_de_ataque_livre():
			# "No máximo dois atacam juntos; os demais cercam, sem ficar parados em fila nem
			# empilhados" — cada um já chegou de um ângulo diferente (ver Grupo, formação em
			# círculo); segurar aqui, na borda do próprio alcance, já basta para não amontoar.
			velocity.x = 0.0
			velocity.z = 0.0
			_tocar_animacao("Idle", true)
			return
		estado = "preparando"
		_tempo_estado = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_nav.target_position = _jogador.global_position
	var proximo := _nav.get_next_path_position()
	var direcao := proximo - global_position
	direcao.y = 0.0
	var velocidade := float(_dados["velocidade"]) * fator_velocidade
	if direcao.length() > 0.05:
		direcao = direcao.normalized()
		velocity.x = direcao.x * velocidade
		velocity.z = direcao.z * velocidade
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_tocar_animacao("Running_A", true)

func _processar_preparando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tocar_animacao("Block", true)
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["preparacao"]):
		if _jogador and global_position.distance_to(_jogador.global_position) <= float(_dados["alcance"]) and _no_cone(_jogador.global_position):
			_jogador.receber_golpe(int(_dados["dano"]), self)
		estado = "atacando"
		_tempo_estado = 0.0
		_tocar_animacao("1H_Melee_Attack_Slice_Horizontal")

func _processar_atacando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["intervalo"]):
		estado = "perseguindo"
		_tempo_estado = 0.0

func _processar_ferido(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= DURACAO_FERIDO:
		estado = "perseguindo"
		_tempo_estado = 0.0

## Contagem viva (não reservada): a vaga libera sozinha quando quem ocupava morre, é interrompido
## ou termina o próprio intervalo — qualquer saída de "preparando"/"atacando" já conta menos no
## quadro seguinte, sem precisar avisar ninguém.
func _vaga_de_ataque_livre() -> bool:
	var ocupados := 0
	for monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro != self and monstro.estado in ["preparando", "atacando"]:
			ocupados += 1
	return ocupados < MAX_ATACANTES_SIMULTANEOS

func _no_cone(alvo_global: Vector3) -> bool:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() < 0.01:
		return true
	# `_olhar_para` chama `look_at(..., true)` (use_model_front), que alinha o +Z local ao alvo —
	# é +Z local que Rogue.glb (KayKit) usa como frente (medido pelos ossos dos pés: os dedos
	# ficam mais à frente que o tornozelo no eixo +Z — ver code review ciclo 2, achado 1). Antes,
	# sem use_model_front e com frente = -basis.z, o goblin perseguia/atacava de costas.
	var frente := global_transform.basis.z
	frente.y = 0.0
	return frente.normalized().angle_to(direcao.normalized()) <= ARCO_ATAQUE / 2.0

func _olhar_para(alvo_global: Vector3) -> void:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() > 0.05:
		look_at(global_position + direcao, Vector3.UP, true) # ver achado 1 em _no_cone

func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	if _anim == null or not _anim.has_animation(nome):
		return
	if _anim.current_animation == nome and _anim.is_playing():
		return
	_anim.play(nome)
	var clipe := _anim.get_animation(nome)
	if clipe:
		clipe.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE

## "textura_base"/"malhas_pele" vêm de dados/monstros.json (Tarefa 9: Bruto reaproveita este mesmo
## método com a paleta do Barbarian.glb, sem precisar de script próprio). Cada textura é uma
## paleta: 8 colunas x 4 linhas de amostras, cada uma com um degradê vertical de sombra/luz —
## medido com um script de inspeção descartável (apagado após o uso; ver "Decisões tomadas"). A
## célula (coluna 0, linha 0) é pele exposta nas duas texturas conferidas até aqui (Rogue e
## Barbarian). Só a célula da pele é recolorida, numa textura duplicada; o resto mantém a original.
## load() + get_image() usa o recurso importado (.ctex), que existe no jogo exportado; o PNG bruto
## (FileAccess) só existe no projeto em edição e sumia do .pck (ver code review ciclo 2 da Tarefa 3).
func _colorir_de_verde() -> void:
	var caminho_textura: String = _dados.get("textura_base", "")
	var malhas_pele: Array = _dados.get("malhas_pele", [])
	if caminho_textura == "" or malhas_pele.is_empty():
		return
	var textura_original := load(caminho_textura) as Texture2D
	if textura_original == null:
		return
	var imagem := textura_original.get_image()
	if imagem == null:
		return
	if imagem.is_compressed():
		imagem.decompress()
	var largura_celula := imagem.get_width() / 8
	var altura_celula := imagem.get_height() / 4
	for y in range(altura_celula):
		for x in range(largura_celula):
			var original := imagem.get_pixel(x, y)
			imagem.set_pixel(x, y, Color.from_hsv(COR_PELE.h, COR_PELE.s, original.v, original.a))
	var textura := ImageTexture.create_from_image(imagem)
	for nome in malhas_pele:
		var malha := _visual.find_child(nome, true, false) as MeshInstance3D
		Aparencia.aplicar(malha, textura)

## "malhas_ocultas" (dados/monstros.json): cada KayKit/Barbarian.glb traz várias armas no mesmo
## esqueleto (showcase do pacote); só a que condiz com a animação de golpe usada
## (1H_Melee_Attack_Slice_Horizontal, uma só mão) fica visível — as demais (crossbow, machado de
## duas mãos, caneca, escudo, chapéu, capa do Bruto) são ocultadas aqui.
func _ocultar_armas_extras() -> void:
	for nome in _dados.get("malhas_ocultas", []):
		var malha := _visual.find_child(nome, true, false) as MeshInstance3D
		if malha:
			malha.visible = false

func _aplicar_shader_desenho() -> void:
	# A pele (malhas_pele) já recebeu o shader com a textura recolorida em _colorir_de_verde(); as
	# armas ocultas (malhas_ocultas) ficam invisíveis, sem necessidade do shader.
	var malhas_pele: Array = _dados.get("malhas_pele", [])
	var malhas_ocultas: Array = _dados.get("malhas_ocultas", [])
	for malha in _malhas_visuais:
		if malha.name in malhas_pele or malha.name in malhas_ocultas:
			continue
		Aparencia.aplicar(malha)

func _preparar_flash() -> void:
	_material_flash = StandardMaterial3D.new()
	_material_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material_flash.albedo_color = Color(1.0, 1.0, 1.0, 0.0)

func _adicionar_orelhas() -> void:
	var skel := _visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	# A malha (CylinderMesh) não tem material próprio nem textura; a cor passa por
	# `material_override` só para `Aparencia.aplicar` a ler como superfície 0 e preservar a cor
	# — ela mesma remove o override depois, para o shader de faixas/contorno valer também aqui.
	var material := StandardMaterial3D.new()
	material.albedo_color = COR_PELE
	for lado in [-1.0, 1.0]:
		var anexo := BoneAttachment3D.new()
		anexo.bone_name = "head"
		skel.add_child(anexo)
		var orelha := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.04
		cone.height = 0.12
		orelha.mesh = cone
		orelha.material_override = material
		orelha.position = Vector3(lado * 0.09, 0.22, -0.02)
		orelha.rotation_degrees = Vector3(0.0, 0.0, lado * -20.0)
		anexo.add_child(orelha)
		Aparencia.aplicar(orelha)
