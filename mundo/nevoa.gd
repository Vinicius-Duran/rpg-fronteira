class_name NevoaLycaon
extends EncontroChefe
## A área de Lycaon: à noite a névoa cerca 32 m do fundo da floresta. Entrar começa a caçada, sair ou
## cair encerra, e quem aguenta até o fim é reconhecido. O tempo que falta nunca aparece em número:
## a treva se fecha, os olhos do lobo ardem mais e a lua só volta no reconhecimento (EscuridaoLycaon).
## No fim do primeiro minuto ele se divide, e um clone de sombra caça junto até o fim. Instanciada em
## Floresta/PontoLycaon; tudo é medido a partir daqui.

const RAIO := 32.0
const DURACAO_SURGIR := 2.5
# A câmera recua na caçada: ele é grande demais para o enquadramento de sempre.
const RECUO_CAMERA := 2.0 * Lycaon.ESCALA
const M := Lycaon.AJUSTE # as cenas foram enquadradas no tamanho dos dados
const COR_LYCAON := Color(0.45, 0.65, 1.0)

var estado: String = "esperando" # esperando, chegando, cacando, dividindo, vencendo, despedindo, encerrado
var encontro: EncontroLycaon
## Do instante em que o clone surge até o fim da caçada, por qualquer motivo.
var dividido: bool = false

var _apresentado: bool = false
var _divisao_apresentada: bool = false
var _dia_da_cacada: int = -1
var _dia_reconhecido: int = -1
var _forca: float = 0.0
var _dissipar: float = 0.0
var _escuridao: EscuridaoLycaon
var _parede: CollisionShape3D
var _recuo: float = 0.0
var _liberadas: Array = [] # supremas a anunciar no fim
var _tween_braco: Tween

@onready var lycaon: Lycaon = $Lycaon
## Pronto desde o começo, e ausente: montar o corpo no meio da luta travaria um quadro.
@onready var clone: Lycaon = _criar_clone()

func _ready() -> void:
	super._ready()
	for lobo: Lycaon in [lycaon, clone]:
		lobo.centro = global_position
		lobo.raio_area = RAIO - 1.0
	if Jogo.partida:
		_dia_reconhecido = Jogo.partida.encerrados.get(lycaon.id, -1)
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
			# Quem cai renasce na pousada no mesmo instante: aqui só se vê que ele não está mais na névoa.
			if not vivo or not dentro:
				_encerrar()
		"cacando":
			lycaon.ritmo = lerpf(1.0, float(lycaon._dados["ritmo_final"]), _progresso())
			clone.ritmo = lycaon.ritmo
			match encontro.avancar(delta, dentro, vivo):
				"encerrado":
					_encerrar()
				"sobreviveu":
					_vencer()
				_:
					# Espera o golpe em curso acabar, o dele e o do jogador: a divisão não é fuga nem surpresa, e a
					# cena cortaria no meio uma habilidade com a recarga já gasta.
					if not dividido and encontro.tempo >= float(lycaon._dados["clone_aos"]) and lycaon.estado == "espreitando" and not _jogador.habilidade_em_curso():
						_dividir()
		"vencendo":
			if not dentro or not vivo: # a vitória já está guardada; só a cena se perde
				_encerrar()
				_liberadas.map(_anunciar_suprema)
			elif not _jogador.habilidade_em_curso():
				_reconhecer()
		"encerrado":
			if not dentro:
				estado = "esperando"
	if estado in ["chegando", "cacando", "dividindo", "vencendo", "despedindo"]:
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
	var esta := encontro
	var ponto := _jogador.global_position + direcao * (RAIO + 2.0)
	ponto = global_position + (ponto - global_position).slide(Vector3.UP).limit_length(RAIO - Lycaon.FOLGA_BORDA)
	lycaon.aparecer(ponto)
	if not _apresentado:
		await _apresentar(direcao)
		_apresentado = encontro == esta # interrompida, ela volta na próxima
		await _fechar_cena()
	else: # sem a cena, é o uivo que avisa que a caçada começou
		Som.tocar("lycaon_uivo", ponto)
	if encontro == esta:
		estado = "cacando"
		lycaon.cacar()

## Primeiro os olhos no escuro, depois o tamanho dele.
func _apresentar(direcao: Vector3) -> void:
	var heroi := _pes_do_jogador()
	var lado := direcao.cross(Vector3.UP)
	_virar_heroi(lycaon.global_position)
	lycaon.andar_ate(heroi + direcao * 19.0 * M, 5.0 * M)
	_abrir_cena(heroi - direcao * 3.2 + lado * 1.1 + Vector3.UP * 1.0, heroi + direcao * 16.0 * M + Vector3.UP * 5.0 * M, 56.0)
	await _mover_camera(heroi - direcao * 2.6 + lado * 1.3 + Vector3.UP * 0.8, heroi + direcao * 12.0 * M + Vector3.UP * 5.5 * M, 2.6)
	if estado != "chegando":
		return
	_abrir_cena(heroi + direcao * 4.0 * M + lado * 12.0 * M + Vector3.UP * 1.0 * M, lycaon.global_position + Vector3.UP * 5.5 * M - direcao * 6.0 * M, 62.0)
	lycaon.corpo.ir("uivar", 0.5)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_cartaz(lycaon._dados["nome"], lycaon._dados["titulo"], 2.6, COR_LYCAON)
	Efeitos.onda(self, lycaon.global_position, RAIO - 2.0, COR_LYCAON, 1.0)
	_tremer(3.0)
	await _mover_camera(heroi + direcao * 3.0 * M + lado * 13.0 * M + Vector3.UP * 1.2 * M, lycaon.global_position + Vector3.UP * 6.0 * M - direcao * 6.0 * M, 2.2, Tween.TRANS_CUBIC)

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
	var longe := lycaon.global_position.distance_to(heroi)
	var lado := direcao.cross(Vector3.UP)
	if (global_position - lycaon.global_position).dot(lado) < 0.0: # para o lado em que há área
		lado = -lado
	var com_cena := not _divisao_apresentada
	if com_cena:
		estado = "dividindo"
		_virar_heroi(lycaon.global_position)
		_abrir_cena(heroi - direcao * maxf(21.0 * M - longe, 3.0) - lado * 2.0 + Vector3.UP * 1.2, lycaon.global_position + Vector3.UP * 7.0 * M, 66.0)
		lycaon.rotation.y = atan2(-direcao.x, -direcao.z) # o corte da câmera esconde o giro
	lycaon.assistir()
	lycaon.andar_ate(lycaon.global_position - direcao * 2.0 * M, 1.5 * M)
	lycaon.corpo.ir("uivar", 0.4)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	Efeitos.onda(self, lycaon.global_position, RAIO - 2.0, COR_LYCAON, 1.0)
	_tremer(3.0)
	clone.aparecer(lycaon.global_position)
	clone.rotation.y = lycaon.rotation.y
	clone.corpo.ir("espreita", 0.6)
	clone.andar_ate(lycaon.global_position + lado * 14.0 * M - direcao * 6.0 * M, 7.0 * M)
	clone.create_tween().tween_method(clone.corpo.solidez, 0.0, CorpoLobo.SOLIDEZ_CLONE, 1.2)
	if com_cena:
		await _mover_camera(heroi - direcao * maxf(25.0 * M - longe, 4.0) + lado * 3.0 + Vector3.UP * 1.6, lycaon.global_position + lado * 8.0 * M + Vector3.UP * 6.0 * M, 2.8)
		_divisao_apresentada = dividido # interrompida, ela também volta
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
	Efeitos.poeira(self, clone.global_position + Vector3.UP * 2.0 * M, 8.0 * M, 30, Color(0.10, 0.13, 0.24))
	clone.desaparecer()

func _encerrar() -> void:
	estado = "encerrado"
	_desfazer_clone()
	encontro = null
	_recuar_camera(0.0)
	Som.musica_de_luta("")
	lycaon.ir_embora()

## Aguentou até o fim. A cena espera a habilidade em curso, e até lá ninguém mais se fere.
func _vencer() -> void:
	estado = "vencendo"
	_dia_reconhecido = _dia_da_cacada # pode ter amanhecido no meio
	Jogo.partida.encerrados[lycaon.id] = _dia_reconhecido
	_liberadas = _registrar_feitos(["sobreviveu"], lycaon.id)
	_desfazer_clone()
	lycaon.amansar()

## Ele para, chega perto, baixa a cabeça e uiva: a névoa se abre e a lua entra.
func _reconhecer() -> void:
	estado = "despedindo"
	Som.musica_de_luta("")
	lycaon.assistir()
	var heroi := _pes_do_jogador()
	var direcao := (global_position - heroi).slide(Vector3.UP)
	direcao = direcao.normalized() if direcao.length() > 1.0 else Vector3.BACK
	var lado := direcao.cross(Vector3.UP)
	# O corte da câmera esconde a troca de lugar.
	lycaon.global_position = heroi + direcao * 30.0 * M
	lycaon.rotation.y = atan2(-direcao.x, -direcao.z)
	lycaon.corpo.apagar_riscos()
	lycaon.corpo.ir("altiva", 0.0)
	lycaon.corpo.olhar = heroi + Vector3.UP * 1.5
	lycaon.andar_ate(heroi + direcao * 15.5 * M, 5.0 * M)
	_virar_heroi(lycaon.global_position)
	_abrir_cena(heroi - direcao * 3.4 - lado * 1.2 + Vector3.UP * 0.9, heroi + direcao * 16.0 * M + Vector3.UP * 5.0 * M, 64.0)
	await _mover_camera(heroi - direcao * 2.6 - lado * 1.5 + Vector3.UP * 1.0, heroi + direcao * 12.0 * M + Vector3.UP * 7.0 * M, 3.2)
	# Frente a frente, de perfil: os olhos passam do vermelho ao azul enquanto a cabeça desce.
	var meio := heroi + direcao * 7.0 * M
	_abrir_cena(meio + lado * 19.0 * M + Vector3.UP * 2.0 * M, meio + direcao * 2.0 * M + Vector3.UP * 6.0 * M, 56.0)
	lycaon.corpo.olhar = null
	lycaon.corpo.ir("reverencia", 1.3)
	create_tween().tween_method(lycaon.corpo.cor_dos_olhos, CorpoLobo.COR_CACA, CorpoLobo.COR_PAZ, 1.4)
	await _mover_camera(meio + lado * 15.0 * M + Vector3.UP * 1.6 * M, meio + Vector3.UP * 4.2 * M, 2.8)
	lycaon.corpo.ir("uivar", 0.7)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_abrir_cena(heroi - lado * 11.0 * M - direcao * 4.0 * M + Vector3.UP * 0.8 * M, heroi + direcao * 8.0 * M + Vector3.UP * 5.5 * M, 64.0)
	_cartaz(lycaon._dados["nome"], lycaon._dados["reconhece"], 3.0, COR_LYCAON)
	create_tween().tween_property(self, "_dissipar", 1.0, 2.4)
	for i in 3:
		Efeitos.onda(self, lycaon.global_position, RAIO - 6.0 + 8.0 * i, COR_LYCAON, 1.0 + 0.3 * i)
	_tremer(4.0)
	await _mover_camera(heroi - lado * 12.5 * M - direcao * 5.0 * M + Vector3.UP * 0.9 * M, heroi + direcao * 8.5 * M + Vector3.UP * 6.0 * M, 2.8)
	lycaon.corpo.ir("neutra", 0.6)
	lycaon.ir_embora()
	await get_tree().create_timer(0.9, false).timeout
	_recuar_camera(0.0)
	await _fechar_cena()
	estado = "encerrado"
	encontro = null
	_dissipar = 0.0
	_forca = 0.0
	_liberadas.map(_anunciar_suprema)

func _virar_heroi(alvo: Vector3) -> void:
	var direcao := (alvo - _jogador.global_position).slide(Vector3.UP)
	_jogador._visual.basis = Basis.looking_at(direcao)

# --- Névoa ---

func _montar() -> void:
	_escuridao = EscuridaoLycaon.new(RAIO)
	add_child(_escuridao)
	# Barra Shunpo e Chidori; andando, o herói atravessa.
	var barreira := StaticBody3D.new()
	barreira.collision_layer = Jogador.CAMADA_NEVOA
	barreira.collision_mask = 0
	_parede = CollisionShape3D.new()
	_parede.shape = (_escuridao.camadas[0].mesh as CylinderMesh).create_trimesh_shape()
	(_parede.shape as ConcavePolygonShape3D).backface_collision = true
	_parede.position.y = _escuridao.camadas[0].position.y
	barreira.add_child(_parede)
	add_child(barreira)

func _atualizar_nevoa(delta: float) -> void:
	var cacando := estado in ["chegando", "cacando", "dividindo", "vencendo", "despedindo"]
	_forca = move_toward(_forca, 1.0 if cacando or _ha_nevoa() else 0.0, delta / DURACAO_SURGIR)
	_parede.disabled = _forca == 0.0
	var lobos := [lycaon, clone] if dividido else [lycaon]
	_escuridao.atualizar(delta, _forca, cacando, _progresso(), _dissipar, lobos, _jogador.global_position)
	if estado in ["chegando", "cacando", "dividindo", "vencendo"]:
		lycaon.corpo.cor_dos_olhos(_escuridao.brasa()) # só os dele ardem: os do clone são pálidos
