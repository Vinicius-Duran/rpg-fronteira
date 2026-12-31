extends Habilidade
## Passo relâmpago: some em riscos pretos e reaparece adiante, atravessando inimigos.

const COR := Color(0.02, 0.015, 0.04, 1.0)
const DURACAO_CAMERA := 0.18
const SUMIDO := 0.09
const POSE_CHEGADA := 0.28
const DURACAO_CHEGADA := 0.07
const VULTOS_NO_CAMINHO := 3

var _jogador: Jogador
var _tempo: float = -1.0

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_tempo = 0.0
	jogador.estado = "usando"
	jogador._tempo_protegido = float(_definicao["protegido"])
	var direcao := jogador._direcao_movimento_atual()
	jogador._visual.basis = Basis.looking_at(direcao, Vector3.UP)
	jogador._anim.play("Sprint", 0.0)
	jogador._anim.seek(0.2, true)
	var raiz := get_tree().root
	var de := jogador.global_position
	EfeitosCombate.riscos(raiz, de + Vector3.UP * 0.9, Vector3.UP * 5.0, 34, COR, 1.3, 0.32, false, 0.07)
	var ate := jogador.mover_ate(de + direcao * float(_definicao["distancia"]), true)
	jogador.velocity = Vector3.ZERO
	# A câmera corre atrás em vez de pular junto.
	var pivo := jogador._pivot
	var base := pivo.position
	pivo.global_position += de - ate
	pivo.create_tween().tween_property(pivo, "position", base, DURACAO_CAMERA).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for i in VULTOS_NO_CAMINHO:
		var parte := i / float(VULTOS_NO_CAMINHO)
		_vulto_em(jogador, de.lerp(ate, parte), 0.45 + 0.4 * parte)
	EfeitosCombate.riscos(raiz, (de + ate) / 2.0 + Vector3.UP * 0.9, direcao * 16.0, 26, COR, 2.4, 0.26, false, 0.06)
	jogador._visual.visible = false

func _physics_process(delta: float) -> void:
	if _tempo < 0.0:
		return
	_tempo += delta
	if not _jogador._visual.visible and (_tempo >= SUMIDO or _jogador.estado != "usando"):
		_reaparecer()
	if _jogador.estado != "usando":
		_tempo = -1.0
	elif _tempo >= SUMIDO + DURACAO_CHEGADA:
		_tempo = -1.0
		_jogador._liberar()

func _reaparecer() -> void:
	_jogador._visual.visible = true
	var ponto := _jogador.global_position
	EfeitosCombate.riscos(get_tree().root, ponto + Vector3.UP * 0.9, Vector3.UP * 5.0, 34, COR, 1.3, 0.35, false, 0.07)
	EfeitosCombate.poeira(get_tree().root, ponto, 0.4)
	if _jogador.estado == "usando":
		_jogador._anim.play("Jump_Land", 0.0)
		_jogador._anim.seek(POSE_CHEGADA, true)

func _exit_tree() -> void:
	if _tempo >= 0.0:
		_jogador._visual.visible = true

func _vulto_em(jogador: Jogador, ponto: Vector3, forca: float) -> void:
	var fica := jogador._visual.global_position
	jogador._visual.global_position = ponto
	EfeitosCombate.vulto(get_tree().root, jogador._visual, Color(COR, forca), 0.3)
	jogador._visual.global_position = fica
