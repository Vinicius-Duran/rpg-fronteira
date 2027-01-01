class_name NevoaLycaon
extends EncontroChefe
## A área de Lycaon: à noite a névoa cerca 32 m do fundo da floresta. Entrar começa a caçada, sair ou
## cair encerra, e quem aguenta até o fim é reconhecido. O tempo que falta nunca aparece em número:
## a névoa clareia, a lua se abre no meio dela e os olhos do lobo esfriam. No fim do primeiro minuto
## ele se divide, e um clone de sombra caça junto até o fim. Instanciada em
## Floresta/PontoLycaon; tudo é medido a partir daqui.

const RAIO := 32.0
const ALTURA := 18.0
const DURACAO_SURGIR := 2.5
# A câmera recua na caçada: ele é grande demais para o enquadramento de sempre.
const RECUO_CAMERA := 6.0
const COR_LYCAON := Color(0.45, 0.65, 1.0)
const NEVOA_ESCURA := [Color(0.07, 0.10, 0.21), Color(0.20, 0.27, 0.48)]
const NEVOA_CLARA := [Color(0.24, 0.32, 0.52), Color(0.66, 0.78, 1.0)]

var estado: String = "esperando" # esperando, chegando, cacando, dividindo, despedindo, encerrado
var encontro: EncontroLycaon
## Do instante em que o clone surge até o fim da caçada, por qualquer motivo.
var dividido: bool = false

var _apresentado: bool = false
var _divisao_apresentada: bool = false
var _dia_da_cacada: int = -1
var _dia_reconhecido: int = -1
var _forca: float = 0.0
var _dissipar: float = 0.0
var _camadas: Array[MeshInstance3D] = []
var _lua: SpotLight3D
var _parede: CollisionShape3D
var _recuo: float = 0.0
var _tween_braco: Tween

@onready var lycaon: Lycaon = $Lycaon
## Pronto desde o começo, e ausente: montar o corpo no meio da luta travaria um quadro.
@onready var clone: Lycaon = _criar_clone()

func _ready() -> void:
	super._ready()
	for lobo: Lycaon in [lycaon, clone]:
		lobo.centro = global_position
		lobo.raio_area = RAIO - 1.0
	_montar()

func _physics_process(delta: float) -> void:
	if _jogador == null or Jogo.partida == null:
		return
	var dentro := _distancia_do_jogador() <= RAIO
	var vivo := _jogador.estado != "caido"
	match estado:
		"esperando":
			if dentro and vivo and _ha_nevoa():
				_comecar()
		"chegando", "dividindo":
			if not vivo:
				_encerrar()
		"cacando":
			lycaon.ritmo = lerpf(1.0, float(lycaon._dados["ritmo_final"]), _progresso())
			clone.ritmo = lycaon.ritmo
			match encontro.avancar(delta, dentro, vivo):
				"encerrado":
					_encerrar()
				"sobreviveu":
					_reconhecer()
				_:
					# Espera o golpe em curso acabar: a divisão não é fuga nem surpresa.
					if not dividido and encontro.tempo >= float(lycaon._dados["clone_aos"]) and lycaon.estado == "espreitando":
						_dividir()
		"encerrado":
			if not dentro:
				estado = "esperando"
	if estado in ["chegando", "cacando", "dividindo", "despedindo"]:
		_espantar_outros()
	_atualizar_nevoa(delta)

## Nenhum outro monstro se mete na caçada dele.
func _espantar_outros() -> void:
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro is not Lycaon and monstro.estado in ["perseguindo", "preparando", "atacando"] and monstro.global_position.distance_to(global_position) < RAIO + 15.0:
			monstro.estado = "voltando"

func _recuar_camera(metros: float) -> void:
	if _tween_braco: # entrou e saiu depressa: a volta parte de onde a ida estava
		_tween_braco.kill()
	# O braço da câmera só muda no tique da física: no mesmo passo, os dois andam juntos em qualquer máquina.
	_tween_braco = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween_braco.tween_method(_por_recuo, _recuo, metros, 1.0).set_trans(Tween.TRANS_SINE)

func _por_recuo(metros: float) -> void:
	_recuo = metros
	_jogador.recuar_camera("nevoa", metros)

## Onde o jogador está no chão, mesmo no meio de um pulo.
func _pes_do_jogador() -> Vector3:
	var ponto := _jogador.global_position
	ponto.y = lycaon._chao(ponto, ponto.y)
	return ponto

## De noite, menos na noite em que ele já reconheceu o jogador. Uma caçada em curso atravessa o amanhecer.
func _ha_nevoa() -> bool:
	return Jogo.partida.relogio.eh_noite() and Jogo.partida.relogio.dia != _dia_reconhecido

func _progresso() -> float:
	return clampf(encontro.tempo / EncontroLycaon.DURACAO, 0.0, 1.0) if encontro else 0.0

func _comecar() -> void:
	encontro = EncontroLycaon.new()
	_dia_da_cacada = Jogo.partida.relogio.dia
	_recuar_camera(RECUO_CAMERA)
	Som.musica_de_luta("chefe")
	estado = "chegando"
	# Do outro lado da área, no fundo da névoa.
	var direcao := (global_position - _jogador.global_position).slide(Vector3.UP)
	direcao = direcao.normalized() if direcao.length() > 1.0 else Vector3.BACK
	var ponto := _jogador.global_position + direcao * 34.0
	ponto = global_position + (ponto - global_position).slide(Vector3.UP).limit_length(RAIO - 7.0)
	lycaon.aparecer(ponto)
	if not _apresentado:
		_apresentado = true
		await _apresentar(direcao)
		await _fechar_cena()
	else: # sem a cena, é o uivo que avisa que a caçada começou
		Som.tocar("lycaon_uivo", ponto)
	if estado == "chegando":
		estado = "cacando"
		lycaon.cacar()

## Primeiro os olhos no escuro, depois o tamanho dele.
func _apresentar(direcao: Vector3) -> void:
	var heroi := _pes_do_jogador()
	var lado := direcao.cross(Vector3.UP)
	_virar_heroi(lycaon.global_position)
	lycaon.andar_ate(heroi + direcao * 19.0, 5.0)
	_abrir_cena(heroi - direcao * 3.2 + lado * 1.1 + Vector3.UP * 1.0, heroi + direcao * 16.0 + Vector3.UP * 5.0, 56.0)
	await _mover_camera(heroi - direcao * 2.6 + lado * 1.3 + Vector3.UP * 0.8, heroi + direcao * 12.0 + Vector3.UP * 5.5, 2.6)
	if estado != "chegando":
		return
	_abrir_cena(heroi + direcao * 1.0 + lado * 14.0 + Vector3.UP * 0.8, lycaon.global_position + Vector3.UP * 5.5 - direcao * 6.0, 62.0)
	lycaon.corpo.ir("uivar", 0.5)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_cartaz(lycaon._dados["nome"], lycaon._dados["titulo"], 2.6, COR_LYCAON)
	Efeitos.onda(self, lycaon.global_position, 30.0, COR_LYCAON, 1.0)
	_tremer(3.0)
	await _mover_camera(heroi - direcao * 1.0 + lado * 15.5 + Vector3.UP * 1.0, lycaon.global_position + Vector3.UP * 6.0 - direcao * 6.0, 2.2, Tween.TRANS_CUBIC)

func _criar_clone() -> Lycaon:
	var novo: Lycaon = preload("res://atores/lycaon.tscn").instantiate()
	novo.sombra = true
	novo.par = lycaon
	lycaon.par = novo
	add_child(novo)
	return novo

## Ele uiva e um segundo lobo, de sombra, sai andando de dentro do corpo dele. Os dois voltam a caçar
## juntos. A primeira vez tem câmera própria; nas outras, a luta não para.
func _dividir() -> void:
	dividido = true
	var heroi := _pes_do_jogador()
	var direcao := (lycaon.global_position - heroi).slide(Vector3.UP).normalized()
	var lado := direcao.cross(Vector3.UP)
	if (global_position - lycaon.global_position).dot(lado) < 0.0: # para o lado em que há área
		lado = -lado
	var com_cena := not _divisao_apresentada
	_divisao_apresentada = true
	if com_cena:
		estado = "dividindo"
		_virar_heroi(lycaon.global_position)
		_abrir_cena(heroi - direcao * 9.0 - lado * 4.0 + Vector3.UP * 1.4, lycaon.global_position + Vector3.UP * 7.0, 66.0)
		lycaon.rotation.y = atan2(-direcao.x, -direcao.z) # o corte da câmera esconde o giro
	lycaon.assistir()
	lycaon.andar_ate(lycaon.global_position - direcao * 2.0, 1.5)
	lycaon.corpo.ir("uivar", 0.4)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	Efeitos.onda(self, lycaon.global_position, 30.0, COR_LYCAON, 1.0)
	_tremer(3.0)
	clone.aparecer(lycaon.global_position)
	clone.rotation.y = lycaon.rotation.y
	clone.corpo.ir("espreita", 0.6)
	clone.andar_ate(lycaon.global_position + lado * 14.0 - direcao * 6.0, 7.0)
	clone.create_tween().tween_method(clone.corpo.solidez, 0.0, CorpoLobo.SOLIDEZ_CLONE, 1.2)
	if com_cena:
		await _mover_camera(heroi - direcao * 15.0 + lado * 4.0 + Vector3.UP * 2.0, lycaon.global_position + lado * 8.0 + Vector3.UP * 6.0, 2.8)
		await _fechar_cena()
	else:
		await get_tree().create_timer(2.2, false, true).timeout
	if dividido and estado in ["dividindo", "cacando"]:
		estado = "cacando"
		lycaon.cacar()
		clone.cacar()

## O clone se desfaz na hora: nada dele passa do fim da caçada.
func _desfazer_clone() -> void:
	dividido = false
	if clone.estado == "ausente":
		return
	Efeitos.poeira(self, clone.global_position + Vector3.UP * 2.0, 8.0, 30, Color(0.10, 0.13, 0.24))
	clone.desaparecer()

func _encerrar() -> void:
	estado = "encerrado"
	_desfazer_clone()
	encontro = null
	_recuar_camera(0.0)
	Som.musica_de_luta("")
	lycaon.ir_embora()

## Ele para, chega perto, baixa a cabeça e uiva: a névoa se abre e a lua entra.
func _reconhecer() -> void:
	estado = "despedindo"
	Som.musica_de_luta("")
	_dia_reconhecido = _dia_da_cacada # pode ter amanhecido no meio
	var liberadas := _registrar_feitos(["sobreviveu"], lycaon.id)
	_desfazer_clone()
	lycaon.assistir()
	var heroi := _pes_do_jogador()
	var direcao := (global_position - heroi).slide(Vector3.UP)
	direcao = direcao.normalized() if direcao.length() > 1.0 else Vector3.BACK
	var lado := direcao.cross(Vector3.UP)
	# O corte da câmera esconde a troca de lugar.
	lycaon.global_position = heroi + direcao * 30.0
	lycaon.rotation.y = atan2(-direcao.x, -direcao.z)
	lycaon.corpo.ir("altiva", 0.0)
	lycaon.corpo.olhar = heroi + Vector3.UP * 1.5
	lycaon.andar_ate(heroi + direcao * 15.5, 5.0)
	_virar_heroi(lycaon.global_position)
	_abrir_cena(heroi - direcao * 3.4 - lado * 1.2 + Vector3.UP * 0.9, heroi + direcao * 16.0 + Vector3.UP * 5.0, 64.0)
	await _mover_camera(heroi - direcao * 2.6 - lado * 1.5 + Vector3.UP * 1.0, heroi + direcao * 12.0 + Vector3.UP * 7.0, 3.2)
	# Frente a frente, de perfil: os olhos passam do vermelho ao azul enquanto a cabeça desce.
	var meio := heroi + direcao * 7.0
	_abrir_cena(meio + lado * 19.0 + Vector3.UP * 2.0, meio + direcao * 2.0 + Vector3.UP * 6.0, 56.0)
	lycaon.corpo.olhar = null
	lycaon.corpo.ir("reverencia", 1.3)
	create_tween().tween_method(lycaon.corpo.cor_dos_olhos, CorpoLobo.COR_CACA, CorpoLobo.COR_PAZ, 1.4)
	await _mover_camera(meio + lado * 15.0 + Vector3.UP * 1.6, meio + Vector3.UP * 4.2, 2.8)
	lycaon.corpo.ir("uivar", 0.7)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_abrir_cena(heroi - lado * 11.0 - direcao * 4.0 + Vector3.UP * 0.8, heroi + direcao * 8.0 + Vector3.UP * 5.5, 64.0)
	_cartaz(lycaon._dados["nome"], lycaon._dados["reconhece"], 3.0, COR_LYCAON)
	create_tween().tween_property(self, "_dissipar", 1.0, 2.4)
	for i in 3:
		Efeitos.onda(self, lycaon.global_position, 26.0 + 8.0 * i, COR_LYCAON, 1.0 + 0.3 * i)
	_tremer(4.0)
	await _mover_camera(heroi - lado * 12.5 - direcao * 5.0 + Vector3.UP * 0.9, heroi + direcao * 8.5 + Vector3.UP * 6.0, 2.8)
	lycaon.corpo.ir("neutra", 0.6)
	lycaon.ir_embora()
	await get_tree().create_timer(0.9, false).timeout
	_recuar_camera(0.0)
	await _fechar_cena()
	estado = "encerrado"
	encontro = null
	_dissipar = 0.0
	_forca = 0.0
	liberadas.map(_anunciar_suprema)

func _virar_heroi(alvo: Vector3) -> void:
	var direcao := (alvo - _jogador.global_position).slide(Vector3.UP)
	_jogador._visual.basis = Basis.looking_at(direcao)

# --- Névoa ---

func _montar() -> void:
	var ruido := NoiseTexture2D.new()
	ruido.width = 256
	ruido.height = 256
	ruido.seamless = true
	ruido.noise = FastNoiseLite.new()
	ruido.noise.frequency = 0.012
	ruido.noise.fractal_octaves = 4
	for raio in [RAIO, RAIO + 2.5]:
		var muralha := CylinderMesh.new()
		muralha.top_radius = raio
		muralha.bottom_radius = raio
		muralha.height = ALTURA
		muralha.radial_segments = 48
		muralha.rings = 1
		muralha.cap_top = false
		muralha.cap_bottom = false
		_camada(muralha, ALTURA / 2.0 - 0.3, ruido, false)
	for altura in [0.35, 0.9]:
		var bruma := PlaneMesh.new()
		bruma.size = Vector2.ONE * RAIO * 2.0
		_camada(bruma, altura, ruido, true)
	# Barra Shunpo e Chidori; andando, o herói atravessa.
	var barreira := StaticBody3D.new()
	barreira.collision_layer = Jogador.CAMADA_NEVOA
	barreira.collision_mask = 0
	_parede = CollisionShape3D.new()
	_parede.shape = (_camadas[0].mesh as CylinderMesh).create_trimesh_shape()
	(_parede.shape as ConcavePolygonShape3D).backface_collision = true
	_parede.position.y = _camadas[0].position.y
	barreira.add_child(_parede)
	add_child(barreira)
	_lua = SpotLight3D.new()
	_lua.light_color = Color(0.72, 0.84, 1.0)
	_lua.spot_range = 45.0
	_lua.spot_angle = 48.0
	_lua.spot_attenuation = 0.4
	_lua.light_energy = 0.0
	add_child(_lua)
	_lua.look_at_from_position(global_position + Vector3(6.0, 26.0, 8.0), global_position)

func _camada(malha: Mesh, altura: float, ruido: Texture2D, rasteira: bool) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position.y = altura
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.visible = false
	no.material_override = Efeitos._material(preload("res://mundo/efeitos/nevoa.gdshader"))
	no.material_override.set_shader_parameter("ruido", ruido)
	no.material_override.set_shader_parameter("rasteira", rasteira)
	add_child(no)
	_camadas.append(no)

func _atualizar_nevoa(delta: float) -> void:
	var cacando := estado in ["chegando", "cacando", "dividindo", "despedindo"]
	_forca = move_toward(_forca, 1.0 if cacando or _ha_nevoa() else 0.0, delta / DURACAO_SURGIR)
	_parede.disabled = _forca == 0.0
	var p := _progresso()
	# De fora parece um banco de névoa; dentro da caçada ela fecha de vez, e só cede no fim.
	var densa := _forca * (lerpf(1.0, 0.8, p) if cacando else 0.75) * (1.0 - _dissipar)
	for camada in _camadas:
		camada.visible = densa > 0.01
		camada.material_override.set_shader_parameter("forca", densa)
		camada.material_override.set_shader_parameter("cor", NEVOA_ESCURA[0].lerp(NEVOA_CLARA[0], p))
		camada.material_override.set_shader_parameter("clara", NEVOA_ESCURA[1].lerp(NEVOA_CLARA[1], p))
	_lua.light_energy = _forca * float(cacando) * (1.7 + 2.0 * p * p + 1.5 * _dissipar)
	_lua.visible = _lua.light_energy > 0.0
	if estado == "cacando":
		lycaon.corpo.cor_dos_olhos(CorpoLobo.COR_CACA.lerp(Color(1.0, 0.62, 0.35), p * p))
