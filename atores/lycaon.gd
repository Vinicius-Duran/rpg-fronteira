class_name Lycaon
extends Monstro
## O Caçador da Noite. Não morre e não para: ronda, morde, salta e some nas sombras para sair debaixo
## do jogador, onde quer que ele esteja. Quem começa, encerra e conta o tempo é mundo/nevoa.gd.

## Quantas vezes o modelo de origem (7,9 m do focinho à cauda, 4 m de altura). Tudo o que é medida do
## corpo sai daqui; um corpo maior também se mexe mais devagar, na raiz da escala. A perna precisa
## ter ao menos 1/0,8 da altura do herói (test_lycaon_gigante.gd).
const ESCALA := 3.0
## Os metros e segundos de dados/monstros.json valem para este tamanho; em outro, acompanham.
const ESCALA_DOS_DADOS := 3.0
const AJUSTE := ESCALA / ESCALA_DOS_DADOS
const LENTO := sqrt(ESCALA)

const FRACAO_MIRANDO := 0.3 # depois disto a direção do golpe não muda mais: é a hora de sair
const GIRO_CACANDO := 7.0 / LENTO # rad/s
const INSTANTE_BOTE := 0.1 * LENTO # o bote começa antes, para os dentes chegarem quando a marca enche
const ANTECIPACAO_BRILHO := 0.32
const ALTURA_SALTO := 3.4 * ESCALA
const FUNDO := 4.6 * ESCALA # quanto o corpo desce para caber inteiro debaixo do chão
const DURACAO_MERGULHO := 0.5 * LENTO
const DURACAO_ERUPCAO := 0.16 * LENTO
const DURACAO_TOMBO := 0.5 * LENTO # sai da poça em pé e tomba para a frente
const EMPINO := 60.0
const DURACAO_RECUO := 0.5 * LENTO
const VELOCIDADE_RECUO := 10.0 * LENTO
const DISTANCIA_ARMAR := 5.0 * ESCALA # recua até aqui armando o golpe, para o jogador se ver
const DISTANCIA_EMBAIXO := 2.2 * ESCALA # debaixo da barriga os dentes não chegam: vai buscá-lo pelas sombras
const ALCANCE_DENTES := 3.6 * ESCALA # do meio do corpo à boca aberta: o golpe para com os dentes no jogador, sem passar por cima
const ATE_A_GARUPA := 2.0 * ESCALA # do meio do corpo às patas de trás
const FOLGA_DO_PAR := 3.0 * ESCALA # rondando, um não chega mais perto do outro que isto
const FOLGA_BORDA := 2.3 * ESCALA # o meio do corpo não chega mais perto da névoa que isto
const VELOCIDADE_ARMAR := 4.0 * LENTO
const ALCANCE_TREMOR := 14.0 * LENTO
const COR_SOMBRA := Color(0.35, 0.55, 1.0)
# Estados em que a posição é escrita aqui, sem gravidade nem colisão.
const SEM_FISICA := ["ausente", "saltando", "sumindo", "sombra", "emergindo", "assistindo"]

signal golpeou(nome: String)

## Sobe durante o encontro (nevoa.gd), até "ritmo_final".
var ritmo: float = 1.0
var centro: Vector3
var raio_area: float = 24.0
## Clone de sombra: o mesmo caçador, translúcido e de olhos apagados. Cada um conhece o outro para
## não acertarem juntos.
var sombra: bool = false
var par: Lycaon
## A caçada acabou e ele só ronda, à espera da cena: nada mais fere.
var manso: bool = false

var corpo: CorpoLobo
var _golpe: Dictionary = {}
var _fila: Array = []
var _indice: int = 0
var _marca: MeshInstance3D
var _base_golpe: Transform3D
var _brilhou: bool = false
var _bote: float = 0.0
var _sentido: float = 1.0
var _preso: float = 0.0
var _de: Vector3
var _ate: Vector3
var _poca: MeshInstance3D
var _visual_de_pe: Transform3D
var _destino: Vector3
var _passo_cena: float = 0.0

func _ready() -> void:
	_visual.transform = Transform3D(Basis.from_scale(Vector3.ONE * ESCALA), Vector3.ZERO) * _visual.transform
	_visual_de_pe = _visual.transform
	var capsula := _colisao.shape.duplicate() as CapsuleShape3D
	capsula.height *= ESCALA # antes do raio, que não passa da metade dela
	capsula.radius *= ESCALA
	_colisao.shape = capsula
	_colisao.position *= ESCALA
	super._ready()
	_dados = _na_escala(_dados)
	_malhas_visuais.clear() # o clarão de acerto dele é do pelo: uma chapa por cima taparia a tela
	_poca = Efeitos._chapa(self, preload("res://mundo/efeitos/sombra.gdshader"), Vector2.ONE * 4.65 * ESCALA)
	if sombra:
		_poca.material_override.set_shader_parameter("olho", CorpoLobo.COR_CLONE)
	_poca.top_level = true
	_poca.visible = false
	_anim.play("WolfArmature|Idle")
	_anim.get_animation("WolfArmature|Idle").loop_mode = Animation.LOOP_LINEAR
	desaparecer()
	golpeou.connect(func(_nome: String) -> void: Som.tocar("lycaon_ataque", global_position))

## O herói não anda mais depressa porque o lobo cresceu: o aviso de cada golpe aumenta tanto quanto a marca.
static func _na_escala(dados: Dictionary) -> Dictionary:
	dados = dados.duplicate(true)
	for parte: Dictionary in [dados] + (dados["golpes"] as Dictionary).values():
		for chave in ["alcance", "raio_espreita", "altura", "avanco", "preparacao", "voo"]:
			if parte.has(chave):
				parte[chave] *= AJUSTE
		for chave in ["velocidade", "recuperacao"]:
			if parte.has(chave):
				parte[chave] *= sqrt(AJUSTE)
		if parte.has("tamanho"):
			parte["tamanho"] = parte["tamanho"].map(func(metros: float) -> float: return metros * AJUSTE)
	return dados

func _montar_aparencia() -> void:
	corpo = CorpoLobo.vestir(self, _visual, ESCALA, sombra)

func _tocar_animacao(_nome: StringName, _loop: bool = false) -> void:
	pass # tudo além da respiração é do CorpoLobo

# --- Chegada e partida ---

func aparecer(ponto: Vector3) -> void:
	add_to_group("monstros")
	global_position = ponto
	_por_corpo()
	visible = true
	_animar(true)
	corpo.set_process(true)
	_colisao.disabled = false
	corpo.cor_dos_olhos(CorpoLobo.COR_CLONE if sombra else CorpoLobo.COR_CACA)
	corpo.soltar_fumaca(true)
	corpo.ir("espreita", 0.0)
	_indice = 3 if sombra else 0 # o clone começa pelas sombras
	estado = "assistindo"
	_destino = ponto
	if _jogador:
		# Ele nasce do chão e cai em cima do jogador: corpo contra corpo, o jogador saía voando.
		# Por isso também não ocupa camada nenhuma (lycaon.tscn).
		add_collision_exception_with(_jogador)
		_encarar(_jogador.global_position, TAU)

func cacar() -> void:
	manso = false
	_por_corpo()
	_colisao.disabled = false
	_espreitar()

func amansar() -> void:
	manso = true
	_fila.clear()
	if estado in ["perseguindo", "preparando"]:
		_cancelar_golpe()
		_espreitar()

func desaparecer() -> void:
	_cancelar_golpe()
	remove_from_group("monstros") # ausente, não pode ser mirado nem ocupar vaga de ataque
	estado = "ausente"
	visible = false
	_animar(false)
	corpo.set_process(false)
	if _jogador and _jogador.alvo == self:
		_jogador.alvo = null
	_colisao.disabled = true
	velocity = Vector3.ZERO
	corpo.velocidade = Vector3.ZERO
	corpo.soltar_fumaca(false)

## Dissolve no chão e some de vez.
func ir_embora() -> void:
	_mergulhar("indo")

## Larga tudo e passa a obedecer à cena.
func assistir() -> void:
	_cancelar_golpe()
	estado = "assistindo"
	_destino = global_position
	velocity = Vector3.ZERO
	corpo.velocidade = Vector3.ZERO

func andar_ate(ponto: Vector3, passo: float) -> void:
	_destino = ponto
	_passo_cena = passo

# --- O que não funciona com ele ---

## Os golpes acertam, mas não ferem.
func receber_golpe(_dano: int, origem: Node3D, _interrompe: bool) -> void:
	if estado in ["ausente", "sombra"] or origem == null:
		return
	Efeitos.poeira(get_parent(), ponto_perto(origem.global_position) + Vector3.UP * 0.5 * ESCALA, 0.8, 5, Color(0.10, 0.13, 0.24))
	Som.tocar("lycaon_dor", global_position)

func paralisar(_segundos: float) -> void:
	pass

## Parar ou atrasar só um dos dois desmancharia o intervalo entre os golpes: vale para a dupla.
func congelar(segundos: float) -> void:
	super.congelar(segundos)
	if par and par._tempo_congelado < segundos:
		par.congelar(segundos)

func desacelerar(fator: float, segundos: float) -> void:
	super.desacelerar(fator, segundos)
	if par and par._tempo_desaceleracao < segundos:
		par.desacelerar(fator, segundos)

## As patas e o focinho ficam longe do meio do corpo: a espada acerta o que estiver ao alcance.
## Debaixo do chão não há corpo, só a poça.
func ponto_perto(de: Vector3) -> Vector3:
	if estado in ["sombra", "emergindo"]:
		return global_position
	return _ponto_do_corpo(de)

func _ponto_do_corpo(de: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(de, global_position - global_basis.z * ATE_A_GARUPA, global_position + global_basis.z * ALCANCE_DENTES)

func puxar(_ponto: Vector3) -> void:
	pass

func empurrar(_impulso: Vector3) -> void:
	pass

## Aparado, recua de um salto, mas não fica aberto.
func atordoar(_segundos: float) -> void:
	if estado in ["ausente", "assistindo"]:
		return
	_cancelar_golpe()
	estado = "recuando"
	_tempo_estado = 0.0
	corpo.ir("recuar", 0.08)
	Efeitos.faiscas(get_parent(), corpo.boca(), 10.0, 22, Color(1.0, 0.9, 0.6))

# --- Caçada ---

func _process(delta: float) -> void:
	super._process(delta)
	corpo.clarao(_tempo_flash / DURACAO_FLASH)
	if visible and _jogador:
		corpo.abrir_vista(_jogador.global_position + Vector3.UP * 1.1)

func _physics_process(delta: float) -> void:
	corpo.parado = _tempo_congelado > 0.0
	corpo.ritmo = 1.0 if estado == "assistindo" else ritmo * fator_velocidade
	var antes := rotation.y
	if corpo.parado or estado not in SEM_FISICA:
		super._physics_process(delta)
	else:
		_passar_lentidao(delta)
		_processar_outro(delta)
	corpo.giro = angle_difference(antes, rotation.y) / delta
	corpo.riscar_olhos(estado == "saltando" or Vector2(velocity.x, velocity.z).length() > 5.0)

func _processar_outro(delta: float) -> void:
	var andar := delta * ritmo * fator_velocidade
	match estado:
		"espreitando":
			_processar_espreita(andar, delta)
		"saltando":
			_processar_salto(andar)
		"sumindo":
			_processar_mergulho(andar)
		"sombra":
			_processar_sombra(andar)
		"emergindo":
			_processar_emergindo(andar)
		"recuando":
			_tempo_estado += delta
			var forca := maxf(1.0 - _tempo_estado / DURACAO_RECUO, 0.0)
			_deslocar(-global_basis.z * VELOCIDADE_RECUO * forca)
			if _tempo_estado >= DURACAO_RECUO:
				_espreitar()
		"assistindo":
			_processar_cena(delta)

func _espreitar() -> void:
	estado = "espreitando"
	_tempo_estado = 0.0
	_fila.clear()
	_sentido = 1.0 if randf() < 0.5 else -1.0
	if par and par.estado != "ausente" and _jogador: # rodeia para o lado que o afasta do outro
		var dele := _plano(par.global_position - _jogador.global_position)
		_sentido = -1.0 if dele.signed_angle_to(_plano(global_position - _jogador.global_position), Vector3.UP) > 0.0 else 1.0
	corpo.ir("espreita", 0.35)

## Ronda de lado, sem tirar os olhos do jogador, até a hora do próximo golpe.
func _processar_espreita(andar: float, delta: float) -> void:
	if _jogador == null:
		return
	corpo.olhar = _jogador.global_position + Vector3.UP * 1.2
	_tempo_estado += andar
	var ate := _plano(_jogador.global_position - global_position)
	var fora := -ate.normalized()
	var tangente := Vector3(-fora.z, 0.0, fora.x) * _sentido
	var rumo := (tangente + fora * clampf((float(_dados["raio_espreita"]) - ate.length()) * 0.35, -1.0, 1.0)).normalized()
	var entre := _ate_o_par()
	var perto := clampf(2.0 - entre.length() / FOLGA_DO_PAR, 0.0, 1.0)
	var livre := entre.normalized() if entre.length() > 0.5 else _plano(global_position - par.global_position).normalized() # já cruzados, sai pelo meio
	rumo = (rumo + livre * perto * 2.0).normalized()
	if is_on_wall() or _plano(global_position + rumo * ESCALA - centro).length() > maxf(raio_area - FOLGA_BORDA, _plano(global_position - centro).length()):
		_sentido = -_sentido
		rumo = -rumo
	_encarar(global_position + rumo, GIRO_CACANDO * lerpf(0.45, 1.0, perto) * delta)
	var passo := global_basis.z * float(_dados["velocidade"]) * lerpf(0.42, 1.0, perto) * ritmo * fator_velocidade # abre caminho trotando
	if perto == 1.0:
		passo -= livre * minf(passo.dot(livre), 0.0)
	_deslocar(passo)
	# Só ataca depois de abrir distância: em cima do jogador, ninguém lê o golpe.
	var intervalo := float(_dados["intervalo"])
	if manso or _tempo_estado < intervalo or (ate.length() < DISTANCIA_ARMAR and _tempo_estado < intervalo * 2.0):
		return
	var sequencias: Array = _dados["sequencias"]
	_fila = (sequencias[_indice % sequencias.size()] as Array).duplicate()
	_indice += 1
	_proximo_golpe()

## Do corpo do outro ao deste, onde estão mais próximos; enorme quando o outro não está no chão.
func _ate_o_par() -> Vector3:
	if par == null or par.estado in ["ausente", "sombra", "emergindo", "saltando"]:
		return Vector3.RIGHT * 1000.0
	var ponta := par.global_position + par.global_basis.z * ALCANCE_DENTES
	if par.estado in ["perseguindo", "preparando"] and _jogador: # o caminho do bote também é dele
		ponta = Vector3(_jogador.global_position.x, ponta.y, _jogador.global_position.z)
	var meu := Geometry3D.get_closest_points_between_segments(global_position - global_basis.z * ATE_A_GARUPA, global_position + global_basis.z * ALCANCE_DENTES,
		par.global_position - par.global_basis.z * ATE_A_GARUPA, ponta)
	return _plano(meu[0] - meu[1])

func _proximo_golpe() -> void:
	if _fila.is_empty():
		_espreitar()
		return
	var embaixo := _jogador and _plano(_jogador.global_position - global_position).length() < DISTANCIA_EMBAIXO
	if _fila[0] == "sombras" or embaixo:
		_fila.pop_front()
		_mergulhar("sumindo")
		return
	estado = "perseguindo"
	_tempo_estado = 0.0
	_preso = 0.0
	corpo.ir("neutra", 0.25)

## Corre até a distância do golpe da vez. Barrado, ou cansado de correr atrás, vai pelas sombras.
func _processar_perseguindo(delta: float) -> void:
	if _jogador == null:
		return
	corpo.olhar = _jogador.global_position + Vector3.UP * 1.2
	var ate := _plano(_jogador.global_position - global_position)
	var virado := _encarar(_jogador.global_position, GIRO_CACANDO * delta)
	var chegou := ate.length() <= (10.0 * ESCALA if _fila[0] == "salto" else float(_dados["alcance"]) + 1.7 * ESCALA)
	var esperando := chegou and virado and not _pode_armar(_fila[0]) # a vez é do outro: isto não é estar preso nem cansar
	if not esperando:
		_tempo_estado += delta
	_deslocar(Vector3.ZERO if chegou else global_basis.z * float(_dados["velocidade"]) * ritmo * fator_velocidade)
	_preso = _preso + delta if not chegou and get_real_velocity().length() < 1.5 and _tempo_estado > 0.2 else 0.0
	var alto: bool = absf(_jogador.global_position.y - global_position.y) > 1.2 and _jogador.is_on_floor()
	if _tempo_estado > float(_dados["paciencia"]) or _preso > 0.35 or alto:
		_fila.clear()
		_mergulhar("sumindo")
	elif chegou and virado and not esperando:
		if ate.length() < DISTANCIA_EMBAIXO: # entrou debaixo dele durante a espera
			_mergulhar("sumindo")
		else:
			_preparar(_fila.pop_front())

## Segundos até o golpe em curso acertar; INF sem golpe a caminho.
func falta_para_acertar() -> float:
	if estado not in ["preparando", "saltando", "emergindo"]:
		return INF
	var falta := float(_golpe.get("voo", 0.0)) - _tempo_estado
	if estado != "saltando":
		falta += float(_golpe["preparacao"])
	return falta / (ritmo * fator_velocidade)

## Em dupla, um golpe só começa se for acertar longe do golpe do outro: dá para responder a cada um.
func _pode_armar(nome: String) -> bool:
	if par == null:
		return true
	var golpe: Dictionary = _dados["golpes"][nome]
	var meu := (float(golpe["preparacao"]) + float(golpe.get("voo", 0.0))) / (ritmo * fator_velocidade)
	# A lentidão é dos dois e acaba junto: o que conta é o intervalo que sobra sem ela.
	return absf(par.falta_para_acertar() - meu) * minf(fator_velocidade, 1.0) >= float(_dados["intervalo_da_dupla"])

func _preparar(nome: String) -> void:
	_golpe = _dados["golpes"][nome]
	_golpe["nome"] = nome
	golpe_aparavel = _golpe["aparavel"]
	estado = "preparando"
	_tempo_estado = 0.0
	_brilhou = false
	_marca = Efeitos.marca(self, _golpe["forma"], Vector2(_golpe["tamanho"][0], _golpe["tamanho"][1]), float(_golpe["angulo"]), golpe_aparavel)
	_marca.top_level = true
	corpo.ir("armar_salto" if nome == "salto" else "armar_mordida", 0.22)
	_mirar_marca()

func _processar_preparando(delta: float) -> void:
	var andar := delta * ritmo * fator_velocidade
	_tempo_estado += andar
	var preparacao := float(_golpe["preparacao"])
	var falta := preparacao - _tempo_estado
	var salto: bool = _golpe["nome"] == "salto"
	_encher_marca(_tempo_estado / (preparacao + (float(_golpe["voo"]) if salto else 0.0)))
	var no_bote := not salto and falta <= INSTANTE_BOTE
	var mirando := _tempo_estado < preparacao * FRACAO_MIRANDO
	# Perto demais, arma o golpe recuando; com a marca fixa, fica onde está.
	var distancia := _plano(_jogador.global_position - global_position).length() if _jogador else INF
	if not no_bote:
		_deslocar(-global_basis.z * VELOCIDADE_ARMAR if mirando and distancia < DISTANCIA_ARMAR else Vector3.ZERO)
	if mirando and _jogador:
		_encarar(_jogador.global_position, GIRO_CACANDO * delta)
		_mirar_marca()
	_brilhar(falta)
	if no_bote:
		if falta + andar > INSTANTE_BOTE:
			corpo.ir("morder", INSTANTE_BOTE)
			_bote = clampf(distancia - ALCANCE_DENTES, 0.0, float(_golpe["avanco"]))
		_deslocar(global_basis.z * _bote / INSTANTE_BOTE)
	if falta > 0.0:
		return
	if salto:
		_saltar()
	else:
		corpo.ir("fechar", 0.07)
		_bater() # por último: um aparo aqui dentro troca a pose

## A mordida sai de onde ele está; o salto marca onde vai cair.
func _mirar_marca() -> void:
	if _golpe["nome"] == "salto" and _jogador:
		_ate = _dentro_da_area(_jogador.global_position)
		_ate.y = _chao(_ate, _ate.y) # o jogador pode estar no ar
		_base_golpe = Transform3D(global_basis, _ate)
	else:
		_base_golpe = global_transform
	_por_marca()

func _por_marca() -> void:
	var escala := _marca.scale
	_marca.global_transform = _base_golpe.translated_local(Vector3.UP * Efeitos.ALTURA_CHAO)
	_marca.scale = escala

func _encher_marca(progresso: float) -> void:
	_marca.material_override.set_shader_parameter("progresso", clampf(progresso, 0.0, 1.0))

func _brilhar(falta: float) -> void:
	if _brilhou or falta > ANTECIPACAO_BRILHO:
		return
	_brilhou = true
	Efeitos.brilho(corpo.ponto_dos_olhos(), Vector3(3.9, 4.6, -0.31), Efeitos.COR_APARAVEL if golpe_aparavel else Efeitos.COR_PERIGO, 3.6)

func _bater() -> void:
	estado = "atacando"
	_tempo_estado = 0.0
	Efeitos.apagar_marca(_marca)
	_marca = null
	golpeou.emit(_golpe["nome"])
	# Por último: um aparo aqui dentro chama atordoar() e troca o estado.
	if not manso and _na_marca(_jogador, _golpe, _base_golpe):
		_jogador.receber_golpe(int(_golpe["dano"]), self)

func _processar_atacando(delta: float) -> void:
	_tempo_estado += delta * ritmo * fator_velocidade
	var tomba: bool = _golpe["nome"] == "sombras" and _tempo_estado < DURACAO_TOMBO
	_por_corpo(0.0, EMPINO * (1.0 - smoothstep(0.0, 1.0, _tempo_estado / DURACAO_TOMBO)) if tomba else 0.0)
	_deslocar(global_basis.z * ATE_A_GARUPA * ritmo * fator_velocidade / DURACAO_TOMBO if tomba else Vector3.ZERO)
	if _tempo_estado >= float(_golpe["recuperacao"]) * (0.45 if not _fila.is_empty() else 1.0):
		golpe_aparavel = true
		_proximo_golpe()

# --- Salto ---

func _saltar() -> void:
	estado = "saltando"
	_tempo_estado = 0.0
	_de = global_position
	_colisao.disabled = true
	corpo.velocidade = Vector3.ZERO
	corpo.ir("subir", 0.14)
	_tremer(1.0)
	Efeitos.poeira(get_parent(), global_position, 2.0 * ESCALA, 12)

func _processar_salto(andar: float) -> void:
	var antes := _tempo_estado
	_tempo_estado += andar
	var voo := float(_golpe["voo"])
	var t := minf(_tempo_estado / voo, 1.0)
	# Cai com a boca no meio da marca, não com a barriga.
	var pouso := _ate - global_basis.z * ALCANCE_DENTES
	global_position = _de.lerp(pouso, t) + Vector3.UP * ALTURA_SALTO * 4.0 * t * (1.0 - t)
	_encher_marca((float(_golpe["preparacao"]) + _tempo_estado) / (float(_golpe["preparacao"]) + voo))
	if antes < voo * 0.45 and _tempo_estado >= voo * 0.45:
		corpo.ir("cair", 0.18)
	if t < 1.0:
		return
	_colisao.disabled = false
	corpo.ir("pousar", 0.07)
	Efeitos.onda(get_parent(), _ate, 3.4 * ESCALA, Efeitos.COR_PERIGO, 0.45)
	Efeitos.poeira(get_parent(), _ate, 2.4 * ESCALA, 18)
	Efeitos.pedras(get_parent(), _ate, 7.0 * LENTO, 24)
	Efeitos.rachadura(get_parent(), _ate, Vector2.ONE * 4.2 * ESCALA, COR_SOMBRA, 5.0)
	_tremer(3.2)
	_bater()

# --- Sombras ---

## "depois": o estado do mergulho; "indo" mergulha para não voltar.
func _mergulhar(depois: String) -> void:
	_cancelar_golpe()
	estado = "sumindo"
	_golpe = {"indo": depois == "indo"}
	_tempo_estado = 0.0
	velocity = Vector3.ZERO
	corpo.velocidade = Vector3.ZERO
	corpo.ir("mergulhar", 0.2)
	_poca.visible = true
	_poca.global_position = global_position + Vector3.UP * (Efeitos.ALTURA_CHAO + 0.02)

func _processar_mergulho(andar: float) -> void:
	_tempo_estado += andar
	var t := clampf(_tempo_estado / DURACAO_MERGULHO, 0.0, 1.0)
	_abrir_poca(minf(t * 2.2, 1.0))
	_por_corpo(FUNDO * smoothstep(0.35, 1.0, t))
	if t < 1.0:
		return
	if _golpe["indo"]:
		_poca.visible = false
		desaparecer()
		return
	estado = "sombra"
	_tempo_estado = 0.0
	_colisao.disabled = true
	corpo.soltar_fumaca(false)
	_visual.visible = false

## A mancha corre pelo chão até debaixo do jogador: dá para vê-la chegando.
func _processar_sombra(andar: float) -> void:
	_tempo_estado += andar
	var alvo := _dentro_da_area(_jogador.global_position) if _jogador else global_position
	var falta := _plano(alvo - global_position)
	# Quanto mais demora, mais corre: fugir em linha reta adia, não evita.
	var passo := float(_dados["golpes"]["sombras"]["velocidade"]) * (1.0 + _tempo_estado * 0.5) * andar
	global_position += falta.limit_length(passo)
	global_position.y = move_toward(global_position.y, _chao(global_position, alvo.y), 12.0 * andar)
	_poca.global_position = global_position + Vector3.UP * (Efeitos.ALTURA_CHAO + 0.02)
	_poca.material_override.set_shader_parameter("rumo", Vector2(falta.x, falta.z).normalized())
	_abrir_poca(0.62)
	if falta.length() > passo or not _pode_armar("sombras"):
		return
	global_position.y = _chao(global_position, alvo.y)
	# Tomba para o meio da área: na borda, o corpo não fica atravessado na névoa.
	_encarar(global_position + _plano(centro - global_position) + Vector3(0.01, 0.0, 0.0), TAU)
	_golpe = _dados["golpes"]["sombras"]
	_golpe["nome"] = "sombras"
	golpe_aparavel = _golpe["aparavel"]
	estado = "emergindo"
	_tempo_estado = 0.0
	_brilhou = false
	_marca = Efeitos.marca(self, _golpe["forma"], Vector2(_golpe["tamanho"][0], _golpe["tamanho"][1]), float(_golpe["angulo"]), golpe_aparavel)
	_marca.top_level = true
	_base_golpe = global_transform
	_por_marca()
	corpo.ir("subir", 0.0)

func _processar_emergindo(andar: float) -> void:
	var preparacao := float(_golpe["preparacao"])
	_tempo_estado += andar
	_encher_marca(_tempo_estado / preparacao)
	var t := clampf(_tempo_estado / preparacao, 0.0, 1.0)
	_abrir_poca(0.62 + 0.38 * t + 0.03 * sin(_tempo_estado * 40.0) * t)
	if not _brilhou and preparacao - _tempo_estado <= ANTECIPACAO_BRILHO:
		_brilhou = true
		Efeitos.brilho(get_parent(), get_parent().global_transform.affine_inverse() * (global_position + Vector3.UP * 0.2 * ESCALA), Efeitos.COR_APARAVEL, 3.6 * ESCALA)
	_visual.visible = _tempo_estado >= preparacao - DURACAO_ERUPCAO
	_por_corpo(FUNDO * clampf((preparacao - _tempo_estado) / DURACAO_ERUPCAO, 0.0, 1.0), EMPINO)
	if _tempo_estado < preparacao:
		return
	_colisao.disabled = false
	corpo.soltar_fumaca(true)
	corpo.ir("pousar", 0.4)
	Efeitos.onda(get_parent(), global_position, 3.2 * ESCALA, COR_SOMBRA, 0.45)
	Efeitos.pedras(get_parent(), global_position, 10.0 * LENTO, 32, Color(0.12, 0.14, 0.24))
	Efeitos.poeira(get_parent(), global_position, 2.6 * ESCALA, 16, Color(0.14, 0.18, 0.34))
	_tremer(3.0)
	_fechar_poca()
	_bater()

func _abrir_poca(tamanho: float) -> void:
	_poca.material_override.set_shader_parameter("aberta", tamanho)

func _fechar_poca() -> void:
	var tween := _poca.create_tween()
	tween.tween_method(_abrir_poca, 1.0, 0.0, 0.5)
	tween.tween_callback(func() -> void: _poca.visible = estado in ["sumindo", "sombra", "emergindo"])

# --- Apoio ---

func _processar_cena(delta: float) -> void:
	var falta := _plano(_destino - global_position)
	var passo := _passo_cena if falta.length() > 0.1 else 0.0
	if passo > 0.0:
		_encarar(_destino, GIRO_CACANDO * 0.5 * delta)
		falta = falta.limit_length(passo * delta)
		global_position += falta
	corpo.velocidade = global_basis.inverse() * falta / delta if passo > 0.0 else Vector3.ZERO # nem sempre anda para a frente

func _cancelar_golpe() -> void:
	Efeitos.apagar_marca(_marca)
	_marca = null
	_fila.clear()
	golpe_aparavel = true
	corpo.olhar = null
	if _poca:
		_poca.visible = false
	_visual.visible = true
	_por_corpo()

## Corpo de pé, afundado "fundo" metros ou empinado sobre as patas de trás.
func _por_corpo(fundo: float = 0.0, empino: float = 0.0) -> void:
	var giro := deg_to_rad(empino)
	# Empinado, o dorso iria para trás: o corpo avança e sobe pelo meio da poça.
	_visual.transform = Transform3D(Basis(Vector3.RIGHT, -giro), Vector3(0.0, -fundo, sin(giro) * 1.7 * ESCALA)) * _visual_de_pe

## Move o corpo e conta ao CorpoLobo, para as patas acompanharem.
func _deslocar(plana: Vector3) -> void:
	var fora := _plano(global_position - centro)
	if fora.length() > raio_area - FOLGA_BORDA: # na borda, só anda para dentro ou ao longo dela
		plana -= fora.normalized() * maxf(plana.dot(fora.normalized()), 0.0)
	velocity.x = plana.x
	velocity.z = plana.z
	corpo.velocidade = global_basis.inverse() * Vector3(plana.x, 0.0, plana.z)

## Gira no máximo "passo" radianos; verdadeiro quando já está quase de frente.
func _encarar(alvo: Vector3, passo: float) -> bool:
	var direcao := _plano(alvo - global_position)
	if direcao.length() < 0.05:
		return true
	var falta := angle_difference(rotation.y, atan2(direcao.x, direcao.z))
	var virou := clampf(falta, -passo, passo)
	rotation.y += virou
	return absf(falta) < 0.25

func _plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func _dentro_da_area(ponto: Vector3) -> Vector3:
	var fora := _plano(ponto - centro).limit_length(raio_area)
	return Vector3(centro.x + fora.x, ponto.y, centro.z + fora.z)

## Chão debaixo do ponto; "alto" é a altura de quem ele procura (em cima de uma pedra, sai na pedra).
func _chao(ponto: Vector3, alto: float) -> float:
	var de := Vector3(ponto.x, maxf(alto, ponto.y) + 1.0, ponto.z)
	var raio := PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 12.0, 1, [get_rid()])
	for no: CollisionObject3D in get_tree().get_nodes_in_group("monstros") + [_jogador]:
		if no:
			raio.exclude += [no.get_rid()]
	var batida := get_world_3d().direct_space_state.intersect_ray(raio)
	return ponto.y if batida.is_empty() else batida["position"].y

func _tremer(forca: float) -> void:
	if _jogador and _jogador.has_method("tremer"):
		_jogador.tremer(forca * clampf(1.6 - global_position.distance_to(_jogador.global_position) / ALCANCE_TREMOR, 0.0, 1.0))
