class_name LoboJovem
extends Criatura
## Caça em bando: abrem-se em volta do herói, rondando, e só morde quem está fora da vista dele, um
## por vez. Encarar um lobo o segura; quem espera demais perde a paciência e vem de frente. Sozinho,
## luta como qualquer monstro.

const BANDO := 15.0
const RAIO_DA_RONDA := 3.8
const COMECA_A_RONDA := 7.0
const COSTAS := deg_to_rad(100.0) # a partir deste ângulo da frente do herói
const PASSO_DA_RONDA := 0.36 # da velocidade de corrida
const DESCANSO_ENTRE_BOTES := 0.9

var _mordendo := false
var _espera := 0.0


func _processar_perseguindo(delta: float) -> void:
	var bando := _companheiros(BANDO)
	var longe: bool = _jogador == null or global_position.distance_to(_jogador.global_position) > COMECA_A_RONDA
	if bando.is_empty() or longe or global_position.distance_to(_origem) > DESISTENCIA:
		_mordendo = false
		super(delta)
		return
	_espera += delta
	var de_frente := _espera >= float(_dados["paciencia"])
	if _mordendo and not (pelas_costas() or de_frente):
		_mordendo = false # o herói se virou a tempo: volta a rondar
	if not _mordendo and _espera >= DESCANSO_ENTRE_BOTES and (pelas_costas() or de_frente) and not bando.any(func(l: LoboJovem) -> bool: return l._no_bote()):
		_mordendo = true
	if _mordendo:
		super(delta)
		if estado == "preparando":
			_mordendo = false
			_espera = 0.0
	else:
		_rondar(bando)


func pelas_costas() -> bool:
	var daqui := global_position - _jogador.global_position
	daqui.y = 0.0
	return (_jogador as Jogador).direcao_frente().angle_to(daqui) >= COSTAS


func _no_bote() -> bool:
	return _mordendo or estado in ["preparando", "atacando"]


## O mais antigo dá a volta; os outros guardam distância igual a partir dele, e o círculo fecha.
func _rondar(bando: Array[Criatura]) -> void:
	bando.append(self)
	bando.sort_custom(func(a: Node, b: Node) -> bool: return a.get_instance_id() < b.get_instance_id())
	var centro := _jogador.global_position
	var do_primeiro := bando[0].global_position - centro
	var angulo := atan2(do_primeiro.x, do_primeiro.z) + TAU * bando.find(self) / bando.size()
	if bando[0] == self:
		angulo += 0.35
	var vaga := centro + Vector3(sin(angulo), 0.0, cos(angulo)) * RAIO_DA_RONDA
	# Contorna em vez de cortar pelo meio: nunca mira mais de um quarto de volta adiante.
	var daqui := global_position - centro
	var meu := atan2(daqui.x, daqui.z)
	var volta := wrapf(angulo - meu, -PI, PI)
	if absf(volta) > 0.9:
		vaga = centro + Vector3(sin(meu + signf(volta) * 0.9), 0.0, cos(meu + signf(volta) * 0.9)) * RAIO_DA_RONDA
	var falta := global_position.distance_to(vaga)
	if falta < 0.35:
		velocity.x = 0.0
		velocity.z = 0.0
		_olhar_para(centro)
		_tocar_animacao("Idle", true)
		return
	var salvo := fator_velocidade
	fator_velocidade *= 1.0 if falta > 2.0 else PASSO_DA_RONDA
	_mover_para(vaga)
	fator_velocidade = salvo
	_olhar_para(global_position + Vector3(velocity.x, 0.0, velocity.z))
