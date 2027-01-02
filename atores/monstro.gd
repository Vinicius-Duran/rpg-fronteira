class_name Monstro
extends CharacterBody3D

signal morreu(monstro: Monstro)
signal ferido
signal partiu(monstro: Monstro) ## deixa o grupo: reforço que foi embora, slime que acabou de virar dois

const CAMINHO_DADOS := "res://dados/monstros.json"
const PERCEPCAO := 12.0
const DESISTENCIA := 20.0
# Além da percepção, com folga, pra não ligar/desligar a animação bem na borda de despertar.
# Parado e sem jogador por perto, suspende a animação (AnimationPlayer.active = false): a checagem
# de distância em si já é barata, o caro é a pose do esqueleto sendo recalculada quadro a quadro
# para um monstro parado que ninguém está olhando.
const DISTANCIA_SONO := 25.0
const TEMPO_ATE_DORMIR := 0.3 # de Idle já tocado: congelar antes deixaria o corpo no meio da passada, ou sem pose
const ARCO_ATAQUE := deg_to_rad(90.0)
const DURACAO_FERIDO := 0.3
const DURACAO_FLASH := 0.1
# "No máximo dois atacam juntos; os demais cercam" (Tarefa 9) — contagem global, não por grupo: um
# bruto e um goblin avulsos também disputam a mesma vaga.
const MAX_ATACANTES_SIMULTANEOS := 2
# Cerca a uma distância um pouco maior que o alcance de ataque — fica perto o bastante para entrar
# assim que uma vaga abrir, sem já estar dentro do alcance (code review ciclo 1, achado 4).
const RAIO_CERCO_MULT := 1.4
# Outro monstro mais perto que isto empurra para abrir espaço ao cercar — é o que faz quem chega
# do mesmo lado se espalhar em ângulos diferentes em vez de empilhar.
const RAIO_SEPARACAO := 2.5
# Quão perto da própria origem conta como "chegou", ao voltar depois de desistir. Maior que dois
# corpos de bruto encostados (1,26 m): com alguém parado na origem, ele nunca alcançaria o ponto.
const DISTANCIA_CHEGADA := 2.0
# Pausa mínima antes de reclamar a vaga de ataque de novo, mas só quando há outro monstro cercando
# à espera dela — code review ciclo 1, achado 4, segunda parte: sem isso, os dois primeiros a travar
# a vaga nunca a soltavam de verdade (saíam de "atacando" e voltavam direto, no mesmo instante em
# que a vaga parecia livre), e quem chegasse depois nunca tinha vez. Solo, sem ninguém à espera, o
# combate continua imediato — a pausa só existe quando disputada.
const COOLDOWN_ENTRE_LUTAS := 1.0
# Quanto antes do dano a arma lampeja, avisando que é hora de aparar. Reagir leva uns 0,2 s e a
# janela do aparo dura 0,2 s: quem aperta ao ver o lampejo apara.
const ANTECEDENCIA_AVISO := 0.35
# Instante da animação de golpe em que a arma passa pela frente do corpo, medido pela velocidade
# dela: a animação começa antes do dano, para os dois coincidirem.
const CONTATO_DO_GOLPE := 0.27
const FREIO_EMPURRAO := 9.0

@export var id: String = "goblin"
# Nome do nó com o modelo 3D, dentro da cena (ver _visual/_anim). "Rogue" cobre o goblin; Bruto usa
# "Barbarian" (Tarefa 9) — Coelho tem script próprio e nunca passa por este export.
@export var nome_no_visual: String = "Rogue"

var vida: int
var vida_maxima: int
var estado: String = "parado"
var fator_velocidade: float = 1.0
## Falso enquanto o golpe em andamento não puder ser aparado (só chefes mudam).
var golpe_aparavel: bool = true

var _dados: Dictionary
var _origem: Vector3
var _tempo_estado: float = 0.0
var _quadro_da_rota: int = 0
var _vez_na_fila: int = -1 # tique reservado para refazer a rota; no passado = usado ou perdido
static var _proxima_vez: int = 0
var _tempo_paralisia: float = 0.0
var _tempo_desaceleracao: float = 0.0
var _tempo_atordoado: float = 0.0
## O atordoamento de agora veio de um mergulho, e outro mergulho não o aproveita.
var atordoado_por_mergulho: bool = false
var _aberto: bool = false # atordoado e ainda sem levar o primeiro golpe pesado
var _estrelas: Node3D
var _empurrao: Vector3 = Vector3.ZERO
var _tempo_congelado: float = 0.0
var _velocidade_anim_salva: float = 1.0
var _tempo_flash: float = 0.0
var _material_flash: StandardMaterial3D
var _malhas_visuais: Array[MeshInstance3D] = []
var _jogador: Node3D
var _gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")
# Alto o bastante para nunca bloquear o primeiro ataque — só importa depois da primeira vez que
# este monstro soltar a vaga.
var _tempo_desde_ataque: float = COOLDOWN_ENTRE_LUTAS

@onready var _nav: NavigationAgent3D = $NavigationAgent3D
# get_node_or_null (não $): Coelho monta o próprio visual em código e nunca tem um nó chamado
# "Rogue"/"Barbarian" — este onready ficaria null se fosse $. Code review ciclo 1, achado 8: o
# comentário antigo dizia que Coelho._ready() não chama super() — chama sim (ver coelho.gd); ele só
# monta o corpo ANTES do super, preenchendo _visual/_anim a tempo do resto de _ready() (que roda
# dentro do super) usá-los.
@onready var _visual: Node3D = get_node_or_null(nome_no_visual)
@onready var _anim: AnimationPlayer = _visual.get_node_or_null("AnimationPlayer") if _visual else null
@onready var _colisao: CollisionShape3D = $CollisionShape3D

static func _carregar_dados() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DADOS))

func _ready() -> void:
	add_to_group("monstros")
	# Ver jogador.gd: os muros invisíveis ficam na camada 2 (a câmera ignora, o corpo não pode).
	collision_mask |= Mundo.CAMADA_MURO_INVISIVEL
	_origem = global_position
	_dados = _carregar_dados()[id]
	vida_maxima = int(_dados["vida"])
	vida = vida_maxima
	_jogador = get_tree().get_first_node_in_group("jogador")
	if _visual:
		_montar_aparencia()
		for malha in _visual.find_children("*", "MeshInstance3D", true, false):
			_malhas_visuais.append(malha)
	if not self is Lycaon: # as patas dele são presas ao chão pelo lugar exato do corpo
		Jogador.interpolar(self)
	_preparar_flash()
	_tocar_animacao("Idle", true)

func _physics_process(delta: float) -> void:
	if _tempo_congelado > 0.0:
		_tempo_congelado = maxf(_tempo_congelado - delta, 0.0)
		if _tempo_congelado == 0.0:
			_anim.speed_scale = _velocidade_anim_salva
		return
	if _dormindo():
		return
	# "velocity.y <= 0": no quadro em que é erguido o corpo ainda está no chão.
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= _gravidade * delta

	_passar_lentidao(delta)

	if _empurrao != Vector3.ZERO:
		move_and_collide(_empurrao * delta)
		_empurrao = _empurrao.move_toward(Vector3.ZERO, (_empurrao.length() * FREIO_EMPURRAO + 1.0) * delta)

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
			_processar_perseguindo(delta)
		"voltando":
			_processar_voltando()
		"preparando":
			_processar_preparando(delta)
		"atacando":
			_processar_atacando(delta)
		"ferido":
			_processar_ferido(delta)
		"atordoado":
			_processar_atordoado(delta)
		"morto":
			velocity.x = 0.0
			velocity.z = 0.0
		_:
			_processar_outro(delta)
	move_and_slide()

func _passar_lentidao(delta: float) -> void:
	if _tempo_desaceleracao > 0.0:
		_tempo_desaceleracao = maxf(_tempo_desaceleracao - delta, 0.0)
		if _tempo_desaceleracao == 0.0:
			fator_velocidade = 1.0

## Estados que só um chefe tem (trono, rugido, investida...).
func _processar_outro(_delta: float) -> void:
	pass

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

var cortado := false # o golpe que chega é de lâmina; Jogador.ferir o define antes de bater
var morto_por: Node3D

func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if estado == "morto":
		return
	vida = maxi(vida - dano, 0)
	ferido.emit()
	Som.tocar(id + ("_morte" if vida == 0 else "_dor"), global_position)
	if vida == 0:
		_acabar_atordoamento()
		estado = "morto"
		morto_por = origem
		velocity = Vector3.ZERO
		_colisao.disabled = true
		# Morrer ainda congelado por um golpe anterior não pode deixar Death_A pausada para
		# sempre: a partir daqui _physics_process nunca mais roda (física desligada logo abaixo),
		# então ninguém mais restauraria o speed_scale.
		if _tempo_congelado > 0.0:
			_tempo_congelado = 0.0
			_anim.speed_scale = _velocidade_anim_salva
		set_physics_process(false) # sem isso, a gravidade acumula sem colisão e o corpo afunda
		_cair_ate_o_chao()
		_tocar_animacao("Death_A")
		morreu.emit(self)
		return
	# "voltando" entra aqui também (code review ciclo 1, achado 3): golpeado no caminho de volta
	# para a origem, reage (pisca, pausa e leva o Hit_A) em vez de só apanhar andando.
	if interrompe and bool(_dados.get("interrompivel", true)) and estado in ["preparando", "atacando", "voltando"]:
		estado = "ferido"
		_tempo_estado = 0.0
		_tocar_animacao("Hit_A")
	elif estado == "parado":
		acordar()
	elif estado == "voltando":
		# Quem não é interrompido (bruto, golpe leve) também revida; se ainda estiver além de
		# DESISTENCIA, _processar_perseguindo o manda de volta.
		estado = "perseguindo"

## Apanhou, ou viu o companheiro de grupo apanhar, sem ter percebido o herói: vem atrás dele.
func acordar() -> void:
	if estado == "parado":
		if _anim:
			_animar(true)
		estado = "perseguindo"

## Quem morre erguido no ar desce até o chão: a física já foi desligada, então a queda é por conta própria.
func _cair_ate_o_chao() -> void:
	var chao := raio_no_cenario(self, global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 40.0)
	if chao.is_empty() or global_position.y - chao.position.y < 0.05:
		return
	var tempo := sqrt(2.0 * (global_position.y - chao.position.y) / _gravidade)
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(self, "global_position:y", chao.position.y, tempo).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## O que o segmento encontra de parede ou chão; personagens não contam.
static func raio_no_cenario(no: Node3D, de: Vector3, ate: Vector3) -> Dictionary:
	var ignorados: Array[RID] = []
	for personagem: CollisionObject3D in no.get_tree().get_nodes_in_group("monstros") + no.get_tree().get_nodes_in_group("jogador"):
		ignorados.append(personagem.get_rid())
	return no.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, 1, ignorados))

func paralisar(segundos: float) -> void:
	_tempo_paralisia = maxf(_tempo_paralisia, segundos)
	_largar_ataque()

## Consequência de ter o golpe aparado pelo jogador. Chefes sobrescrevem com a própria duração.
func atordoar(segundos: float) -> void:
	if estado == "morto":
		return
	_largar_ataque()
	estado = "atordoado"
	_tempo_atordoado = minf(segundos, float(_dados.get("atordoa_no_maximo", segundos)))
	_aberto = true
	atordoado_por_mergulho = false
	_tocar_animacao("Hit_B")
	if _estrelas == null:
		_estrelas = EfeitosCombate.estrelas(self, altura() + 0.25, 0.22 + altura() * 0.12)

## Verdadeiro uma vez por atordoamento: o primeiro golpe pesado dói mais.
func aproveitar_atordoado() -> bool:
	var abriu := _aberto and estado == "atordoado"
	_aberto = false if abriu else _aberto
	return abriu

## Fora da luta: golpe nenhum o fere, e quem golpeia não ganha nada com isso.
func intocavel() -> bool:
	return false

## Chefes não: golpe nenhum tira a postura deles, só o aparo.
func interrompivel() -> bool:
	return bool(_dados.get("interrompivel", true))

## Deslize que perde força sozinho e para em parede. Quem não é interrompido por golpe mal se move.
func empurrar(impulso: Vector3) -> void:
	_empurrao = impulso if bool(_dados.get("interrompivel", true)) else impulso * 0.25

## Lançado para o alto até `metros` acima de onde está, para apanhar no ar junto com o herói.
func erguer(metros: float) -> void:
	if bool(_dados.get("interrompivel", true)):
		velocity.y = sqrt(2.0 * _gravidade * maxf(metros, 0.2))

func altura() -> float:
	return (_colisao.shape as CapsuleShape3D).height

func raio() -> float:
	return (_colisao.shape as CapsuleShape3D).radius

## Onde a espada de quem está em "de" encontra o corpo. Só um corpo enorme difere do próprio centro.
func ponto_perto(_de: Vector3) -> Vector3:
	return global_position

## Todos os lugares em que a arma pode encontrar o corpo, para quem é comprido demais para um só.
func pontos_do_corpo(de: Vector3) -> Array:
	return [ponto_perto(de)]

## Interrompe o golpe em curso e devolve a vaga de ataque aos outros.
func _largar_ataque() -> void:
	if estado in ["preparando", "atacando"]:
		estado = "perseguindo"
		_tempo_estado = 0.0

func _processar_atordoado(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_atordoado -= delta
	if _tempo_atordoado <= 0.0:
		_acabar_atordoamento()
		estado = "perseguindo"
		_tempo_estado = 0.0
		return
	if _anim and not _anim.is_playing():
		_tocar_animacao("Idle", true)
	# Corpo bambo: balança para os lados e para a frente em ritmos diferentes.
	_visual.rotation.z = sin(_tempo_atordoado * 6.5) * 0.3
	_visual.rotation.x = 0.12 + sin(_tempo_atordoado * 4.1) * 0.2

func _acabar_atordoamento() -> void:
	_aberto = false
	if _estrelas:
		_estrelas.queue_free()
		_estrelas = null
		_visual.rotation.z = 0.0
		_visual.rotation.x = 0.0

## Lampejo na arma: hora de aparar.
func _avisar_golpe() -> void:
	EfeitosCombate.aviso(self, to_local(_ponto_da_arma()), 0.7 + altura() * 0.3, ANTECEDENCIA_AVISO)

func _ponto_da_arma() -> Vector3:
	var esqueleto := _visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var mao := esqueleto.find_bone("handslot.r") if esqueleto else -1
	if mao < 0:
		return global_position + Vector3.UP * altura() * 0.7
	return esqueleto.global_transform * (esqueleto.get_bone_global_pose(mao) * Vector3(0.0, 0.5, 0.0))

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

## Arrastado até `ponto` enquanto isto for chamado a cada quadro, sem conseguir agir. Chefe não é puxado.
func puxar(ponto: Vector3) -> void:
	if estado == "morto" or bool(_dados.get("chefe", false)):
		return
	var direcao := ponto - global_position
	direcao.y = 0.0
	paralisar(0.1)
	_empurrao = direcao.limit_length(1.5) * 8.0

## Parado no chão, longe do herói e sem nada agindo sobre ele: o tique inteiro não mudaria nada.
func _dormindo() -> bool:
	return estado == "parado" and _anim and not _anim.active and is_on_floor() and velocity.y <= 0.0 \
		and _empurrao == Vector3.ZERO and _tempo_paralisia <= 0.0 and _tempo_desaceleracao <= 0.0 \
		and _jogador and global_position.distance_to(_jogador.global_position) > DISTANCIA_SONO

## Só parar o AnimationPlayer não basta: o Skeleton3D continuaria refazendo a pose inteira a cada quadro.
func _animar(ligado: bool) -> void:
	_anim.active = ligado
	_visual.process_mode = Node.PROCESS_MODE_INHERIT if ligado else Node.PROCESS_MODE_DISABLED

func _processar_parado() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	var distancia := global_position.distance_to(_jogador.global_position) if _jogador else -1.0
	if _jogador and distancia > DISTANCIA_SONO:
		if _anim and _anim.active:
			_tocar_animacao("Idle", true)
			# O coelho não tem Idle: o corpo dele não depende do AnimationPlayer.
			if _anim.current_animation != "Idle" or _anim.current_animation_position >= TEMPO_ATE_DORMIR:
				_animar(false)
		return
	if _anim:
		_animar(true)
	_tocar_animacao("Idle", true)
	if _jogador and distancia <= PERCEPCAO:
		estado = "perseguindo"

func _processar_perseguindo(delta: float) -> void:
	if _jogador == null:
		return
	_tempo_desde_ataque += delta
	# "Valores iniciais": desistem a 20 m do ponto de origem — não do jogador, que pode estar a
	# qualquer distância sem o monstro nunca ter se afastado da própria origem.
	if global_position.distance_to(_origem) > DESISTENCIA:
		# Code review ciclo 1, achado 3: ir direto para "parado" aqui virava estátua — a volta por
		# "parado" só nota o jogador de novo a partir da própria origem, então o monstro nunca
		# mais se mexia (nem voltava, nem perseguia) se ainda estivesse longe dela. Em vez disso,
		# anda de volta à origem (estado "voltando") e só reconsidera o jogador quando chegar lá —
		# sem checar proximidade no caminho, não há como oscilar entre os dois estados.
		estado = "voltando"
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var distancia := global_position.distance_to(_jogador.global_position)
	_olhar_para(_jogador.global_position)
	var alcance := float(_dados["alcance"])
	if distancia > alcance * RAIO_CERCO_MULT: # longe demais para a vaga importar: nem conta os ocupados
		_mover_para(_jogador.global_position)
		return
	var vaga_livre := _vaga_de_ataque_livre()
	# Vaga livre não basta disputada: sem o cooldown, o par que já lutava soltava e reclamava a
	# própria vaga no mesmo instante, antes de quem esperava cercando ter a chance de entrar.
	var pode_entrar := vaga_livre and (_tempo_desde_ataque >= COOLDOWN_ENTRE_LUTAS or not _alguem_esperando_vaga())
	if distancia <= alcance and pode_entrar:
		estado = "preparando"
		_tempo_estado = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if not pode_entrar:
		# "No máximo dois atacam juntos; os demais cercam, sem fila nem empilhar" (achado 4 do
		# ciclo 1): parado em Idle esperando a vez amontoava quem chegasse do mesmo lado. Agora
		# anda de lado ao redor do jogador, pronto para entrar assim que a vaga abrir.
		_mover_para(_ponto_de_cerco())
		return
	_mover_para(_jogador.global_position)

## Há outro monstro vivo, já perto o bastante do jogador para brigar, esperando a vaga de ataque
## abrir (estado "perseguindo" dentro do raio de cerco)? Decide se este monstro, ao soltar a
## própria vaga, deve dar a vez a ele em vez de reclamá-la de volta na hora.
func _alguem_esperando_vaga() -> bool:
	if _jogador == null:
		return false
	var limite := float(_dados["alcance"]) * RAIO_CERCO_MULT
	for outro in get_tree().get_nodes_in_group("monstros"):
		if outro == self or outro.estado != "perseguindo":
			continue
		if outro.global_position.distance_to(_jogador.global_position) <= limite:
			return true
	return false

func _processar_voltando() -> void:
	if global_position.distance_to(_origem) <= DISTANCIA_CHEGADA:
		estado = "parado"
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_olhar_para(_origem)
	_mover_para(_origem)

## Afastamento de outros monstros vivos e próximos (steering de separação): usado tanto para
## escolher o ponto de cerco quanto, com peso menor, para não empilhar em quem vai à frente na
## mesma rota física — code review ciclo 1, achado 4: com a vaga de ataque livre, o monstro de trás
## mirava o jogador direto e travava encostado no de frente, já que nada o desviava.
func _afastamento_de_outros() -> Vector3:
	var afastamento := Vector3.ZERO
	for outro in get_tree().get_nodes_in_group("monstros"):
		if outro == self or outro.estado == "morto":
			continue
		var delta: Vector3 = global_position - outro.global_position
		delta.y = 0.0
		var distancia_outro := delta.length()
		if distancia_outro > 0.01 and distancia_outro < RAIO_SEPARACAO:
			afastamento += delta.normalized() / distancia_outro
	return afastamento

## Mistura "direcao" (já normalizada, rumo ao alvo real) com o afastamento de outros monstros
## próximos. Normaliza o afastamento antes do peso — a soma bruta cresce sem limite quanto mais
## perto o outro está, e sem isso dominava a direção inteira e virava ela do avesso a cada quadro.
## Quando o afastamento cai quase em cima da mesma reta de "direcao" (vários monstros enfileirados
## na mesma direção, como os quatro chegando do mesmo lado), a separação sozinha não tem como
## sugerir um lado: sem o desvio lateral abaixo, quem vem atrás trava encostado em quem já chegou,
## sem nunca contornar. O lado é decidido pelo id da instância, para não oscilar quadro a quadro.
func _combinar_com_afastamento(direcao: Vector3) -> Vector3:
	var afastamento := _afastamento_de_outros()
	if afastamento.length() <= 0.01:
		return direcao
	var lateral := afastamento.normalized()
	if absf(lateral.dot(direcao)) > 0.9:
		var perpendicular := Vector3(-direcao.z, 0.0, direcao.x)
		lateral = (lateral + perpendicular * (1.0 if get_instance_id() % 2 == 0 else -1.0)).normalized()
	return (direcao + lateral * 0.6).normalized()

## Ponto no círculo de cerco ao redor do jogador (achado 4): mantém a distância de RAIO_CERCO_MULT
## e se afasta de quem já está perto (outro monstro cercando ou lutando), para quem chegar do
## mesmo lado se espalhar em ângulos diferentes em vez de empilhar no mesmo ponto.
func _ponto_de_cerco() -> Vector3:
	var centro := _jogador.global_position
	var direcao := global_position - centro
	direcao.y = 0.0
	if direcao.length() < 0.01:
		direcao = Vector3.FORWARD
	direcao = _combinar_com_afastamento(direcao.normalized())
	return centro + direcao * (float(_dados["alcance"]) * RAIO_CERCO_MULT)

## Anda em direção a "alvo" pela malha de navegação — usado tanto para perseguir o jogador quanto
## para cercar ou voltar à origem.
func _mover_para(alvo: Vector3) -> void:
	# Refazer a rota custa cerca de 1 ms no mapa inteiro: alvo a menos de 6 m do anterior espera um quarto de segundo.
	var tique := Engine.get_physics_frames()
	var desvio := alvo.distance_squared_to(_nav.target_position)
	if desvio > 36.0 or (desvio > 0.04 and tique >= _quadro_da_rota):
		# Uma rota por tique entre todos os monstros, por ordem de chegada: um grupo que acorda junto não trava o quadro.
		if _vez_na_fila < tique:
			_vez_na_fila = maxi(tique, _proxima_vez)
			_proxima_vez = _vez_na_fila + 1
		if tique == _vez_na_fila:
			_nav.target_position = alvo
			_quadro_da_rota = tique + 15
	var proximo := _nav.get_next_path_position()
	var direcao := proximo - global_position
	direcao.y = 0.0
	var velocidade := float(_dados["velocidade"]) * fator_velocidade
	if direcao.length() > 0.05:
		direcao = _combinar_com_afastamento(direcao.normalized())
		velocity.x = direcao.x * velocidade
		velocity.z = direcao.z * velocidade
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_tocar_animacao("Running_A", true)

func _processar_preparando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	var antes := _tempo_estado
	_tempo_estado += delta
	var aviso := float(_dados["preparacao"]) - ANTECEDENCIA_AVISO
	if antes < aviso and _tempo_estado >= aviso:
		_avisar_golpe()
	if _tempo_estado >= float(_dados["preparacao"]) - CONTATO_DO_GOLPE:
		_tocar_animacao("1H_Melee_Attack_Slice_Horizontal")
	else:
		_tocar_animacao("Block", true)
	if _tempo_estado >= float(_dados["preparacao"]):
		Som.tocar(id + "_ataque", global_position)
		if _jogador and global_position.distance_to(_jogador.global_position) <= float(_dados["alcance"]) and _no_cone(_jogador.global_position):
			_jogador.receber_golpe(int(_dados["dano"]), self)
		if estado == "preparando": # aparado, já está atordoado ou morto
			estado = "atacando"
			_tempo_estado = 0.0

func _processar_atacando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["intervalo"]):
		estado = "perseguindo"
		_tempo_estado = 0.0
		_tempo_desde_ataque = 0.0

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
		if monstro != self and monstro.estado in ["preparando", "atacando"] and monstro._tempo_paralisia <= 0.0:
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

## O alvo está dentro da marca que o golpe (dados/monstros.json, "golpes") desenha no chão a partir
## de "de"? Pular passa por cima dos golpes baixos ("altura").
func _na_marca(alvo: Node3D, golpe: Dictionary, de: Transform3D) -> bool:
	if alvo == null:
		return false
	var local := de.affine_inverse() * alvo.global_position
	if local.y > float(golpe["altura"]):
		return false
	var plano := Vector2(local.x, local.z)
	var tamanho: Array = golpe["tamanho"]
	if golpe["forma"] == "faixa":
		return absf(plano.x) <= tamanho[0] / 2.0 and plano.y >= -0.5 and plano.y <= tamanho[1]
	return plano.length() <= tamanho[0] / 2.0 and absf(atan2(plano.x, plano.y)) <= deg_to_rad(float(golpe["angulo"])) / 2.0

func _olhar_para(alvo_global: Vector3) -> void:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() > 0.05:
		look_at(global_position + direcao, Vector3.UP, true) # ver achado 1 em _no_cone

func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	if _anim == null or not _anim.has_animation(nome):
		return
	if not _anim.active: # golpeado de longe enquanto dormia
		_animar(true)
	if _anim.current_animation == nome and _anim.is_playing():
		return
	_anim.play(nome)
	var clipe := _anim.get_animation(nome)
	if clipe:
		clipe.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE

## Cada bicho pinta e veste o próprio corpo.
func _montar_aparencia() -> void:
	pass

func _preparar_flash() -> void:
	_material_flash = StandardMaterial3D.new()
	_material_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material_flash.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
