class_name Serpente
extends Criatura
## Serpente Azul. Ferida, larga a luta e vai atrás de um coelho; sem herói por perto, caça por fome. Engolido o
## coelho, recupera vida. Um golpe que interrompe antes disso a faz cuspir. Números em "caca", em dados/monstros.json.

const PEGA := 0.36 # no clipe "Engolir": a boca fecha no coelho
const ENGOLE := 1.25 # e aqui ele já desceu
const FIM := 1.6

var _corpo: CorpoSerpente
var _presa: Coelho
var _descanso_caca := 0.0


func _ready() -> void:
	super()
	_nav.navigation_layers |= Floresta.NAVEGACAO_CAMPOS # é no campo que os coelhos moram


func _montar_aparencia() -> void:
	super()
	_corpo = CorpoSerpente.new()
	_esqueleto.add_child(_corpo)


func _process(delta: float) -> void:
	super(delta)
	if _corpo.caroco > -50.0:
		_corpo.caroco += delta * 3.5
		if _corpo.caroco > 18.0:
			_corpo.caroco = -99.0


func _physics_process(delta: float) -> void:
	_descanso_caca -= delta
	super(delta)


func _processar_parado() -> void:
	super()
	if estado == "parado" and _anim.active:
		_procurar_presa(float(_dados["caca"]["faro_parada"]))


func _processar_perseguindo(delta: float) -> void:
	super(delta)
	if estado == "perseguindo" and vida < vida_maxima * float(_dados["caca"]["ferida"]):
		_procurar_presa(float(_dados["caca"]["faro"]))


func _procurar_presa(faro: float) -> void:
	if _descanso_caca > 0.0:
		return
	_presa = null
	for outro in get_tree().get_nodes_in_group("monstros"):
		if outro is Coelho and outro.estado != "morto" and global_position.distance_to(outro.global_position) < faro and outro.global_position.distance_to(_origem) < DESISTENCIA:
			faro = global_position.distance_to(outro.global_position)
			_presa = outro
	if _presa:
		estado = "cacando"
		_tempo_estado = 0.0
		Som.tocar("serpente_caca", global_position)
	else:
		_descanso_caca = 1.0


func _processar_outro(delta: float) -> void:
	_tempo_estado += delta
	if estado == "cacando":
		if not is_instance_valid(_presa) or _presa.estado == "morto" or _tempo_estado > float(_dados["caca"]["desiste"]):
			_largar_presa()
			return
		_olhar_para(_presa.global_position)
		_mover_para(_presa.global_position)
		velocity.x *= float(_dados["caca"]["pressa"])
		velocity.z *= float(_dados["caca"]["pressa"])
		if global_position.distance_to(_presa.global_position) <= float(_dados["caca"]["alcance"]):
			estado = "engolindo"
			_tempo_estado = 0.0
			_tocar_animacao("Engolir")
			_presa.paralisar(PEGA + 0.1) # de pavor: coelho pula alto, e escaparia da boca
		return
	if estado != "engolindo":
		return
	velocity.x = 0.0
	velocity.z = 0.0
	var antes := _tempo_estado - delta
	if _tempo_estado < PEGA:
		if is_instance_valid(_presa):
			_olhar_para(_presa.global_position)
	elif antes < PEGA:
		if not is_instance_valid(_presa) or _presa.estado == "morto" or global_position.distance_to(_presa.global_position) > float(_dados["caca"]["alcance"]) + 0.8:
			_largar_presa() # escapou, ou o herói o matou antes
			return
		_presa.receber_golpe(_presa.vida, self, true)
	elif _presa and _tempo_estado < ENGOLE:
		var desce := smoothstep(PEGA, ENGOLE, _tempo_estado)
		var nuca := _esqueleto.global_transform * _esqueleto.get_bone_global_pose(_esqueleto.find_bone("cabeca")).origin
		var tamanho := lerpf(1.0, 0.35, desce)
		_presa.scale = Vector3.ONE * tamanho
		_presa.global_position = _ponto_da_arma().lerp(nuca, desce) - Vector3.UP * 0.3 * tamanho
	elif _presa:
		_presa.queue_free()
		_presa = null
		vida = mini(vida + roundi(vida_maxima * float(_dados["caca"]["cura"])), vida_maxima)
		_corpo.caroco = -7.0
		Som.tocar("serpente_engole", global_position)
		EfeitosCombate.cura(self)
	elif _tempo_estado >= FIM:
		_largar_presa()


func _largar_presa() -> void:
	if estado == "engolindo" and is_instance_valid(_presa) and _presa.estado == "morto":
		_presa.global_position = global_position + global_basis.z * 1.2 # cuspido
		_presa.scale = Vector3.ONE
	_presa = null
	_descanso_caca = float(_dados["caca"]["descanso"])
	if estado in ["cacando", "engolindo"]:
		estado = "perseguindo" if _jogador and global_position.distance_to(_jogador.global_position) <= PERCEPCAO else "voltando"
		_tempo_estado = 0.0


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if estado in ["cacando", "engolindo"] and (interrompe or dano >= vida):
		_largar_presa()
		if interrompe:
			estado = "preparando" # a base interrompe quem prepara
	super(dano, origem, interrompe)
	if estado == "morto":
		_corpo.caroco = -99.0
		create_tween().tween_property(_corpo, "agitacao", 0.45, 0.8)
		create_tween().tween_property(_corpo, "tombo", 1.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func atordoar(segundos: float) -> void:
	_largar_presa()
	super(segundos)


## O corpo todo apanha, e não só onde a cabeça se apoia.
func ponto_perto(de: Vector3) -> Vector3:
	return _corpo.mais_perto(de)


## A cabeça primeiro: com um anel ao lado do herói, golpear de frente a cabeça tem de acertar.
func pontos_do_corpo(_de: Vector3) -> Array:
	return [global_position] + Array(_corpo.que_apanham())
