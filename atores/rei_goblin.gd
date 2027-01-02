class_name ReiGoblin
extends Monstro
## O Rei Goblin. Três golpes com preparação e marca no chão próprias, encadeados em sequências fixas
## (dados/monstros.json): quem presta atenção aprende a ordem. Aviso dourado se apara, vermelho não.
## Quem começa, abandona e termina a luta é mundo/clareira_rei.gd.

signal rugiu
## Golpe recebido enquanto está no trono: a clareira decide se começa a luta.
signal provocado
signal golpeou(nome: String)

const ANIMACOES := {"Idle": "2H_Melee_Idle", "Running_A": "Walking_B"}
const PARADO_EM_FURIA := &"Furia"
const GIRO_POR_SEGUNDO := 260.0
# Fração da preparação em que ele ainda acompanha o jogador; depois a direção trava e dá para sair.
const FRACAO_MIRANDO := 0.6
const DURACAO_DESCIDA := 0.14 # do machado erguido até o impacto
const ANTECIPACAO_BRILHO := 0.3
const DISTANCIA_INVESTIDA := 6.5
const RAIO_CONTATO := 1.9
const DURACAO_RUGIDO := 2.2
const INSTANTE_GRITO := 0.75
const DURACAO_DESCIDA_DO_TRONO := 0.6 # antes do grito, que sai com ele já no chão
const FRENTE_DO_TRONO := 7.0
const FRENTE_MAXIMA := 12.0
const LADO_DO_TRONO := 3.0 # por onde ele dá a volta: meia largura do trono mais o corpo dele
const TORCAO_GIRO := deg_to_rad(85.0)
const ANGULO_COSTAS := deg_to_rad(110.0)
const COR_LAMINA_CALMA := Color(1.0, 0.85, 0.6)
const COR_LAMINA_FURIA := Color(1.0, 0.3, 0.08)
const COR_FURIA := Color("ff2a14")
const COR_OLHOS := Color("ffc23a")
const GOLA := Vector3(0.0, 1.0, -0.12) # de onde o manto pende, no corpo em repouso
const COR_CICATRIZ := Color("2a1a1e")

var fase: int = 1
var ritmo: float = 1.0

var _golpe: Dictionary = {}
var _fila: Array = []
var _indice_sequencia: int = 0
var _recarga_investida: float = 0.0
var _espera: float = 0.0
var _marca: MeshInstance3D
var _brilhou: bool = false
var _gritou: bool = false
var _desceu: bool = false
var _acertou: bool = false
var _direcao_investida: Vector3
var _tempo_passo: float = 0.0
var _arrasto: float = 0.0
var _capa: ShaderMaterial
var _coroa: MeshInstance3D
var _coroa_caida: Node3D
var _machado: MeshInstance3D
var _esqueleto: Skeleton3D
var _cabeca: BoneAttachment3D
var _olhos: StandardMaterial3D
var _cicatrizes: StandardMaterial3D
var _manto: MeshInstance3D
var _manto_repouso: Transform3D
var _rastro: Rastro
var _aura: CPUParticles3D
var _descida: Tween
var _giro_de_origem: float

## O corpo sólido do trono (mundo/trono_rei.gd), que ele só atravessa enquanto está sentado.
var trono: PhysicsBody3D
var _luz_furia: OmniLight3D
var _fogo: MeshInstance3D

func _ready() -> void:
	super._ready()
	_giro_de_origem = rotation.y
	golpeou.connect(func(_nome: String) -> void: Som.tocar("rei_goblin_ataque", global_position))
	rugiu.connect(func() -> void: Som.tocar("rei_goblin_rugido", global_position))
	_vestir()
	_material_flash.albedo_color = Color(1.0, 0.95, 0.85, 0.0)
	recomecar()

# --- Aparência ---

func _montar_aparencia() -> void:
	_anim.playback_default_blend_time = 0.1
	_anim.get_animation("Running_A").loop_mode = Animation.LOOP_LINEAR
	_esqueleto = _visual.find_child("Skeleton3D", true, false)
	_machado = _visual.find_child("Machado", true, false)
	_manto = _visual.find_child("Manto", true, false)
	_olhos = AparenciaGoblin.luminoso(COR_OLHOS, 1.5)
	_cicatrizes = AparenciaGoblin.luminoso(COR_CICATRIZ, 1.0)
	for malha: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
		if malha not in [_machado, _manto]:
			malha.set_surface_override_material(1, _olhos)
			malha.set_surface_override_material(2, _cicatrizes)

func _vestir() -> void:
	_rastro = Rastro.criar(_machado, Vector3(0.12, 0.35, 0.0), Vector3(0.12, 1.0, 0.0), COR_LAMINA_CALMA)
	# Colado na câmera o machado some aos poucos, para não tapar a luta.
	_machado.visibility_range_begin = 2.5
	_machado.visibility_range_begin_margin = 3.0
	_machado.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# O clarão de acerto soma luz por cima da malha: no machado meio sumido, virava uma chapa branca.
	_malhas_visuais.erase(_machado)
	_cabeca = _prender("head")
	var ouro := Color(0.88, 0.60, 0.15)
	_coroa = AparenciaGoblin.peca(_cabeca, Malhas.coroa(Vector2(0.50, 0.54), 0.20, 0.72), ouro)
	_coroa.transform = _no_repouso("head", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-9.0), 0.0, deg_to_rad(4.0))).scaled(Vector3.ONE * 0.235), Vector3(0.0, 1.255, 0.155)))
	for i in 8:
		var angulo := TAU * (i + 0.5) / 8.0
		var pedra := SphereMesh.new()
		pedra.radius = 0.07
		pedra.height = 0.16
		pedra.radial_segments = 6
		pedra.rings = 3
		AparenciaGoblin.peca(_coroa, pedra, Color(0.75, 0.05, 0.1) if i % 2 == 0 else Color(0.1, 0.5, 0.3), Vector3(sin(angulo) * 0.51, 0.11, cos(angulo) * 0.55))
	_capa = ShaderMaterial.new()
	_capa.shader = preload("res://mundo/aparencia/capa.gdshader")
	_manto.material_override = _capa
	_manto_repouso = _manto.transform
	# Com a câmera dentro dele, o corpo sai da frente: encostado no herói, taparia a tela inteira.
	for malha: MeshInstance3D in _malhas_visuais + [_coroa] + _coroa.get_children():
		malha.visibility_range_begin = 1.9
		malha.visibility_range_begin_margin = 0.5
		malha.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func _prender(osso: String) -> BoneAttachment3D:
	var anexo := BoneAttachment3D.new()
	anexo.bone_name = osso
	_esqueleto.add_child(anexo)
	return anexo

## Um lugar medido no corpo em repouso, visto do osso que vai levá-lo.
func _no_repouso(osso: String, onde: Transform3D) -> Transform3D:
	return _esqueleto.get_bone_global_rest(_esqueleto.find_bone(osso)).affine_inverse() * onde

func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	super._tocar_animacao(PARADO_EM_FURIA if fase == 2 and nome == &"Idle" else ANIMACOES.get(String(nome), nome), loop)

func _process(delta: float) -> void:
	super._process(delta)
	var alvo := clampf(Vector2(velocity.x, velocity.z).length() / 9.0, 0.0, 1.0)
	_arrasto = lerpf(_arrasto, alvo, 1.0 - exp(-6.0 * delta))
	_capa.set_shader_parameter("arrasto", _arrasto * 0.7)
	# Pano pende para o chão: quando o peito se dobra, o manto desfaz quase toda a inclinação. Morto, deita com o corpo.
	var ombros := _visual.global_basis.inverse() * (_manto.get_parent() as Node3D).global_basis * _manto_repouso.basis
	var inclinado := atan2(ombros.y.z, ombros.y.y)
	var giro := Basis(Vector3.RIGHT, -inclinado * 0.8 if estado != "morto" else clampf(inclinado, -PI / 2.0, PI) - inclinado)
	_manto.transform = _manto_repouso * Transform3D(giro, GOLA - giro * GOLA)

# --- Começo, fim e volta ---

## Volta ao trono com a vida cheia: ao nascer, depois de uma fuga e depois de o jogador dormir.
func recomecar() -> void:
	_cancelar_golpe()
	estado = "trono"
	vida = vida_maxima
	fase = 1
	ritmo = 1.0
	_indice_sequencia = 0
	_recarga_investida = 0.0
	_espera = 0.0
	_tempo_paralisia = 0.0
	_acabar_atordoamento()
	_dados["velocidade"] = float(_carregar_dados()[id]["velocidade"])
	if _descida:
		_descida.kill()
	if trono:
		add_collision_exception_with(trono)
	global_position = _origem
	rotation.y = _giro_de_origem
	velocity = Vector3.ZERO
	_colisao.disabled = false
	set_physics_process(true)
	_pintar_furia(false)
	_coroa.visible = true
	if _coroa_caida:
		_coroa_caida.queue_free()
		_coroa_caida = null
	_animar(true)
	_anim.speed_scale = 1.0
	_visual.rotation = Vector3.ZERO
	_tocar_animacao("Sit_Chair_Idle", true)

func levantar() -> void:
	estado = "entrada"
	_anim.speed_scale = 1.0
	_tocar_animacao("Sit_Chair_StandUp")

func rugir() -> void:
	if estado in ["trono", "entrada"]:
		Efeitos.pedras(get_parent(), _machado.to_global(Vector3.DOWN * 0.55), 5.0, 8) # o pé do cabo arranca o chão
		_descer_do_trono()
	estado = "rugindo"
	_tempo_estado = 0.0
	_gritou = false
	_anim.speed_scale = 1.0
	_tocar_animacao("Spellcast_Raise")

## A luta é no meio da clareira: dos dois pontos à frente do trono, ele salta para o mais longe do jogador.
## Na cena de entrada o jogador está parado na borda e a câmera espera o salto curto.
func _descer_do_trono() -> void:
	var ponto := _origem + global_basis.z * FRENTE_DO_TRONO
	var longe := _origem + global_basis.z * FRENTE_MAXIMA
	if _jogador and _jogador.estado != "assistindo" and _jogador.global_position.distance_to(longe) > _jogador.global_position.distance_to(ponto):
		ponto = longe
	_descida = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_descida.tween_method(func(t: float) -> void:
		global_position = _origem.lerp(ponto, t) + Vector3.UP * 10.0 * t * (1.0 - t), 0.0, 1.0, DURACAO_DESCIDA_DO_TRONO)
	_descida.tween_callback(func() -> void:
		velocity = Vector3.ZERO
		if trono:
			remove_collision_exception_with(trono)
		Efeitos.poeira(get_parent(), global_position, 2.6, 20)
		_tremer(3.0))

func lutar() -> void:
	if _descida and _descida.is_running():
		_descida.custom_step(DURACAO_DESCIDA_DO_TRONO) # a luta só começa com ele no chão
	estado = "perseguindo"
	_espera = 0.4
	_anim.speed_scale = 1.0

# --- Luta ---

func _processar_outro(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	match estado:
		"rugindo":
			_tempo_estado += delta
			if not _gritou and _tempo_estado >= INSTANTE_GRITO:
				_gritou = true
				_gritar()
			if _tempo_estado >= DURACAO_RUGIDO:
				lutar()
		"investindo":
			_processar_investida(delta)

func _gritar() -> void:
	var cor := COR_FURIA if fase == 2 else Color(1.0, 0.8, 0.4)
	for i in 3:
		get_tree().create_timer(i * 0.16, false).timeout.connect(func() -> void:
			if is_inside_tree():
				Efeitos.onda(get_parent(), global_position, 7.0 + i * 3.0, cor, 0.7))
	Efeitos.poeira(get_parent(), global_position, 3.0, 24)
	_tremer(4.0)
	if fase == 2:
		_pintar_furia(true)
	rugiu.emit()

func _processar_parado() -> void:
	estado = "trono"

func _processar_perseguindo(delta: float) -> void:
	if _jogador == null:
		return
	_recarga_investida = maxf(_recarga_investida - delta, 0.0)
	_espera = maxf(_espera - delta * ritmo, 0.0)
	_virar(_jogador.global_position, delta)
	var distancia := global_position.distance_to(_jogador.global_position)
	if _espera == 0.0:
		var sequencia := _escolher(distancia)
		if not sequencia.is_empty():
			_fila = sequencia.duplicate()
			_iniciar_golpe(_fila.pop_front())
			return
	if distancia <= float(_dados["alcance"]):
		velocity.x = 0.0
		velocity.z = 0.0
		_anim.speed_scale = ritmo
		_tocar_animacao("Idle", true)
		return
	_mover_para(_contorno_do_trono(_jogador.global_position))
	_anim.speed_scale = 1.1 * ritmo * fator_velocidade
	_tempo_passo += delta * ritmo
	if _tempo_passo >= 0.5:
		_tempo_passo = 0.0
		Efeitos.poeira(get_parent(), global_position, 0.9, 5)
		if distancia < 9.0:
			_tremer(0.5)

## O trono não está na malha de rotas: com ele no meio do caminho, o rei sai pelo lado e só depois segue.
func _contorno_do_trono(alvo: Vector3) -> Vector3:
	if trono == null or raio_no_cenario(self, global_position + Vector3.UP * 0.5, alvo + Vector3.UP * 0.5).get("collider") != trono:
		return alvo
	var aqui := trono.to_local(global_position)
	var la := trono.to_local(alvo)
	var lado := 1.0 if (aqui.x if absf(aqui.x) > 0.3 else la.x) >= 0.0 else -1.0
	return trono.to_global(Vector3(lado * LADO_DO_TRONO, 0.0, la.z))

## Longe, investe; pelas costas, gira; de frente, segue a ordem das sequências da fase.
func _escolher(distancia: float) -> Array:
	if distancia >= DISTANCIA_INVESTIDA and _recarga_investida == 0.0:
		_recarga_investida = float(_dados["golpes"]["investida"]["recarga"])
		return ["investida"]
	if distancia > float(_dados["alcance"]):
		return []
	var direcao := _jogador.global_position - global_position
	direcao.y = 0.0
	if direcao.length() > 0.1 and global_basis.z.angle_to(direcao) > ANGULO_COSTAS:
		return ["giro"]
	var sequencias: Array = _dados["sequencias" if fase == 1 else "sequencias_fase_2"]
	_indice_sequencia += 1
	return sequencias[(_indice_sequencia - 1) % sequencias.size()]

func _iniciar_golpe(nome: String) -> void:
	_golpe = _dados["golpes"][nome]
	_golpe["nome"] = nome
	estado = "preparando"
	_tempo_estado = 0.0
	_brilhou = false
	_desceu = false
	golpe_aparavel = _golpe["aparavel"]
	var tamanho: Array = _golpe["tamanho"]
	_marca = Efeitos.marca(self, _golpe["forma"], Vector2(tamanho[0], tamanho[1]), float(_golpe["angulo"]), golpe_aparavel)
	_anim.play(_golpe["anim"], 0.15)
	_anim.seek(0.0)
	if not golpe_aparavel:
		_rastro.colorir(Efeitos.COR_PERIGO)

func _processar_preparando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	var andar := delta * ritmo * fator_velocidade
	_tempo_estado += andar
	var preparacao := float(_golpe["preparacao"])
	var progresso := clampf(_tempo_estado / preparacao, 0.0, 1.0)
	_marca.material_override.set_shader_parameter("progresso", progresso)
	if progresso < FRACAO_MIRANDO and _jogador:
		_virar(_jogador.global_position, delta)
	# Ergue rápido, segura no alto (é a parte que o jogador lê) e desce de uma vez.
	var ergue := float(_golpe["ergue"])
	var erguer_em := preparacao * 0.4
	var ritmo_anim := ergue / erguer_em
	if _tempo_estado >= preparacao - DURACAO_DESCIDA:
		if not _desceu:
			_desceu = true
			_anim.seek(ergue)
			_rastro.ativo = true
		ritmo_anim = (float(_golpe["impacto"]) - ergue) / DURACAO_DESCIDA
	elif _tempo_estado >= erguer_em:
		ritmo_anim = 0.03
	_anim.speed_scale = ritmo_anim * ritmo * fator_velocidade
	if _golpe["nome"] == "giro":
		# Torce o corpo inteiro para trás e se abaixa: de longe já não parece a machadada.
		_visual.rotation.y = -TORCAO_GIRO * minf(progresso / 0.45, 1.0) if not _desceu else 0.0
	if not _brilhou and _tempo_estado >= preparacao - ANTECIPACAO_BRILHO:
		_brilhou = true
		Efeitos.brilho(_machado, Vector3(0.0, 0.95, 0.0), Efeitos.COR_APARAVEL if golpe_aparavel else Efeitos.COR_PERIGO, 2.6)
	if _tempo_estado >= preparacao:
		_golpear()

func _golpear() -> void:
	_tempo_estado = 0.0
	_anim.speed_scale = ritmo
	var nome: String = _golpe["nome"]
	if nome == "investida":
		estado = "investindo"
		_acertou = false
		_direcao_investida = global_basis.z.slide(Vector3.UP).normalized()
		_marca.reparent(get_parent())
		_anim.play("Running_A", 0.1)
		_anim.speed_scale = 2.0
		_visual.rotation.x = deg_to_rad(16.0)
		Efeitos.poeira(get_parent(), global_position, 2.0, 14)
		return
	estado = "atacando"
	Efeitos.apagar_marca(_marca)
	_marca = null
	var frente := global_basis.z.slide(Vector3.UP).normalized()
	match nome:
		"machadada":
			var ponto := global_position + frente * 3.0
			var fendas := Vector2(5.0, 5.0) if fase == 1 else Vector2(7.5, 7.5)
			Efeitos.rachadura(get_parent(), ponto, fendas, COR_LAMINA_FURIA if fase == 2 else Color(1.0, 0.6, 0.25))
			Efeitos.onda(get_parent(), ponto, 3.6, Color(1.0, 0.8, 0.5), 0.4)
			Efeitos.poeira(get_parent(), ponto, 1.8, 16)
			Efeitos.pedras(get_parent(), ponto, 9.0, 14)
			_tremer(3.0)
		"corte":
			Efeitos.poeira(get_parent(), global_position + frente * 2.0, 1.4, 8)
			_tremer(1.2)
		"giro":
			Efeitos.onda(get_parent(), global_position, 5.2, Efeitos.COR_PERIGO, 0.45)
			Efeitos.poeira(get_parent(), global_position, 3.2, 22)
			_tremer(2.4)
	golpeou.emit(nome)
	# Por último: um aparo aqui dentro chama atordoar() e troca o estado.
	if _na_marca(_jogador, _golpe, global_transform):
		_jogador.receber_golpe(int(_golpe["dano"]), self)

func _processar_investida(delta: float) -> void:
	_tempo_estado += delta * ritmo * fator_velocidade
	var velocidade := float(_golpe["velocidade"]) * ritmo * fator_velocidade
	velocity.x = _direcao_investida.x * velocidade
	velocity.z = _direcao_investida.z * velocidade
	_tempo_passo += delta
	if _tempo_passo >= 0.07:
		_tempo_passo = 0.0
		Efeitos.poeira(get_parent(), global_position, 1.3, 5)
	if not _acertou and _jogador:
		var ate := _jogador.global_position - global_position
		var alto := ate.y
		ate.y = 0.0
		if ate.length() <= RAIO_CONTATO and alto <= float(_golpe["altura"]):
			_acertou = true
			_tremer(3.0)
			_jogador.receber_golpe(int(_golpe["dano"]), self)
			if estado != "investindo": # aparado no meio da corrida
				return
	var duracao: float = _golpe["tamanho"][1] / float(_golpe["velocidade"])
	if _tempo_estado >= duracao or (is_on_wall() and _tempo_estado > 0.1):
		estado = "atacando"
		_tempo_estado = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		_visual.rotation.x = 0.0
		Efeitos.apagar_marca(_marca)
		_marca = null
		_anim.play("2H_Melee_Attack_Slice", 0.08)
		_anim.seek(0.4)
		_anim.speed_scale = 0.8
		Efeitos.poeira(get_parent(), global_position + _direcao_investida * 1.5, 2.2, 18)
		Efeitos.pedras(get_parent(), global_position + _direcao_investida * 1.5, 6.0, 8)
		_tremer(2.0)
		golpeou.emit("investida")

func _processar_atacando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta * ritmo * fator_velocidade
	if _tempo_estado > 0.18:
		_rastro.ativo = false
	if _tempo_estado < float(_golpe["recuperacao"]):
		return
	golpe_aparavel = true
	_rastro.colorir(_cor_da_lamina())
	if not _fila.is_empty():
		_iniciar_golpe(_fila.pop_front())
		return
	estado = "perseguindo"
	_tempo_estado = 0.0
	_espera = float(_dados["intervalo"])

func _cancelar_golpe() -> void:
	Efeitos.apagar_marca(_marca)
	_marca = null
	_fila.clear()
	_rastro.ativo = false
	_rastro.colorir(_cor_da_lamina())
	_visual.rotation = Vector3.ZERO
	golpe_aparavel = true

func _cor_da_lamina() -> Color:
	return COR_LAMINA_FURIA if fase == 2 else COR_LAMINA_CALMA

func atordoar(_segundos: float) -> void:
	if estado in ["morto", "trono", "entrada", "rugindo"]:
		return
	super.atordoar(float(_dados["atordoamento"]))
	_ficar_atordoado("Hit_B")
	Efeitos.faiscas(get_parent(), global_position + Vector3.UP * 2.4 + global_basis.z * 1.2, 9.0, 18, Color(1.0, 0.9, 0.6))

func paralisar(segundos: float) -> void:
	if estado in ["morto", "trono", "entrada", "rugindo"]:
		return
	super.paralisar(minf(segundos, float(_dados["paralisia_maxima"])))
	_ficar_atordoado("Block_Hit")

func _processar_atordoado(delta: float) -> void:
	super._processar_atordoado(delta)
	if estado != "atordoado":
		lutar()

func _ficar_atordoado(animacao: String) -> void:
	_cancelar_golpe()
	estado = "atordoado"
	velocity.x = 0.0
	velocity.z = 0.0
	_anim.play(animacao, 0.08)
	_anim.speed_scale = 0.9

func intocavel() -> bool:
	return estado in ["trono", "entrada"]

func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if intocavel():
		provocado.emit()
		return
	if estado == "morto":
		return
	super.receber_golpe(dano, origem, interrompe)
	if estado == "morto":
		_morrer()
	elif fase == 1 and vida <= vida_maxima * float(_dados["fase_2"]["vida"]):
		_virar_fase()

func _virar_fase() -> void:
	fase = 2
	ritmo = float(_dados["fase_2"]["ritmo"])
	_dados["velocidade"] = float(_dados["velocidade"]) * ritmo
	_cancelar_golpe()
	_indice_sequencia = 0
	_tempo_paralisia = 0.0
	_acabar_atordoamento()
	rugir()

func _morrer() -> void:
	_cancelar_golpe()
	_anim.speed_scale = 1.0
	_pintar_furia(false)
	Efeitos.poeira(get_parent(), global_position, 2.6, 20)
	_derrubar_coroa()

## A coroa rola da cabeça: uma cópia solta cai, quica e fica no chão da clareira.
func _derrubar_coroa() -> void:
	var solta: Node3D = _coroa.duplicate()
	add_child(solta)
	solta.top_level = true
	solta.global_transform = _coroa.global_transform
	_coroa.visible = false
	_coroa_caida = solta
	# A base da malha fica em y = 0: assentada no chão e deitada na inclinação dele, não enterra nem flutua.
	var destino := to_global(Vector3(3.4, 0.0, 0.4))
	var chao := raio_no_cenario(self, destino + Vector3.UP * 3.0, destino + Vector3.DOWN * 40.0)
	var pouso := Basis(Vector3.UP, rotation.y + 3.6)
	if chao:
		destino = chao.position
		pouso = Basis(Quaternion(Vector3.UP, chao.normal)) * pouso
	var tween := solta.create_tween().set_parallel()
	tween.tween_property(solta, "global_position", destino, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.5)
	tween.tween_property(solta, "rotation", pouso.get_euler(), 1.1).set_ease(Tween.EASE_OUT).set_delay(0.5)

## A virada: as cicatrizes abrem em brasa, a coroa pega fogo, os olhos e a lâmina avermelham.
func _pintar_furia(ligada: bool) -> void:
	if ligada == (_aura != null):
		return
	_olhos.albedo_color = COR_FURIA * 1.8 if ligada else COR_OLHOS * 1.5
	_cicatrizes.albedo_color = Color(1.0, 0.42, 0.08) * 2.2 if ligada else COR_CICATRIZ
	_capa.set_shader_parameter("barra", Color(1.0, 0.30, 0.05) if ligada else Color(0.86, 0.62, 0.20))
	_rastro.colorir(_cor_da_lamina())
	if not ligada:
		_aura.queue_free()
		_aura = null
		_luz_furia.queue_free()
		_fogo.free() # já: a coroa que cai é uma cópia desta, e sairia acesa
		for malha in _malhas_visuais:
			_tingir(malha, Color.WHITE)
		_tingir(_machado, Color.WHITE)
		return
	_aura = Efeitos.aura(self, 0.9, 3.4, 34, Color(1.0, 0.24, 0.05), 0.20, true)
	_luz_furia = OmniLight3D.new()
	_luz_furia.light_color = COR_FURIA
	_luz_furia.light_energy = 0.8
	_luz_furia.omni_range = 6.0
	_luz_furia.position = Vector3(0.0, 2.2, 1.0)
	add_child(_luz_furia)
	_fogo = Efeitos.fogo(_coroa, Vector3(0.0, 0.1, 0.0), Vector2(2.2, 3.4)) # a coroa pega fogo: é o que se vê de longe
	for malha in _malhas_visuais:
		_tingir(malha, Color(0.72, 0.50, 0.40))
	_tingir(_machado, Color(1.5, 0.50, 0.20))

func _tingir(malha: MeshInstance3D, cor: Color) -> void:
	for i in malha.get_surface_override_material_count():
		var material := malha.get_surface_override_material(i) as ShaderMaterial
		if material:
			material.set_shader_parameter("tom", cor)

func _virar(alvo: Vector3, delta: float) -> void:
	var direcao := alvo - global_position
	direcao.y = 0.0
	if direcao.length() < 0.05:
		return
	var passo := deg_to_rad(GIRO_POR_SEGUNDO) * delta * ritmo * fator_velocidade
	rotation.y = rotate_toward(rotation.y, atan2(direcao.x, direcao.z), passo)

func _tremer(forca: float) -> void:
	if _jogador and _jogador.has_method("tremer"):
		_jogador.tremer(forca)
