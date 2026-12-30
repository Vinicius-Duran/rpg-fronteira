class_name RespiracaoAgua
extends Habilidade

# As 3 animações dos cortes são as mesmas do combo leve do jogador — reaproveitar Jogador.GOLPES
# evita duplicar aqui a janela de acerto e o "livre para agir" de cada uma (ver "Tempos dos
# golpes" no plano; os mesmos números já são validados em
# testes/test_golpes.gd::test_sequencia_de_tres). Code review ciclo 1, achado 2: antes, cada
# corte trocava de animação a cada 0,15 s fixos — antes da janela de acerto (0,22 a 0,28 s)
# sequer começar — e o 3º corte forçava "livre" no mesmo quadro em que começava, durando 1 quadro.
const CHAVES_CORTE := ["leve1", "leve2", "leve3"]
const DURACAO_FADE_FITA := 0.2
const MAX_AMOSTRAS_FITA := 60

var _jogador: Jogador
var _cortes_restantes: int = 0
var _indice_corte: int = 0
var _golpe_atual: Dictionary = {}
var _acertou_no_corte: bool = false
var _pos_anterior: float = 0.0

var _fita: MeshInstance3D
var _amostras_fita: Array = [] # cada item: [hilt: Vector3, ponta: Vector3], em posição global

func _process(delta: float) -> void:
	super._process(delta)
	if _cortes_restantes <= 0:
		return
	if _jogador.estado != "usando":
		# O jogador saiu de "usando" por conta própria (ferido ou derrubado no meio da sequência —
		# code review ciclo 0, achado 3): interrompe sem tocar mais cortes nem no estado. Forçar
		# "livre" aqui ressuscitava quem tinha morrido no meio da Água.
		_cortes_restantes = 0
		_apagar_fita_imediatamente()
		return
	_amostrar_fita()
	# Lido direto do AnimationPlayer, não acumulado por delta aqui: um relógio próprio
	# dessincroniza para sempre da animação de verdade assim que tocar_animacao_de_golpe é
	# chamado fora do laço normal de _process (ver nota em Jogador.posicao_na_animacao — code
	# review ciclo 1, achado 2). janela_de/ate/livre do GOLPES já estão no tempo original da
	# animação, então comparam direto com a posição, sem precisar descontar "inicio".
	var pos: float = _jogador.posicao_na_animacao()
	var janela_de: float = _golpe_atual["janela_de"]
	var janela_ate: float = _golpe_atual["janela_ate"]
	var livre: float = _golpe_atual["livre"]
	# "pos dentro da janela" sozinho perde o acerto se um quadro mais lento avançar de uma vez só
	# de antes de janela_de para depois de janela_ate (confirmado na captura de tela do ciclo 2: o
	# 3º corte, com a janela mais estreita, 0,05 s, falhou assim numa das capturas) — o teste
	# certo é "a janela ficou entre o quadro anterior e este", não "a posição está nela agora".
	if not _acertou_no_corte and pos >= janela_de and _pos_anterior <= janela_ate:
		_acertar()
		_acertou_no_corte = true
	_pos_anterior = pos
	if pos >= livre:
		_cortes_restantes -= 1
		_desvanecer_fita()
		if _cortes_restantes <= 0:
			# Só força "livre" se o jogador ainda estiver "usando" por conta da Água: devolver o
			# controle agora, e não 0,15 s antes do fim visual como no ciclo 1, é o que faz o
			# terceiro golpe aparecer por inteiro.
			if _jogador.estado == "usando":
				_jogador.estado = "livre"
		else:
			_iniciar_corte()

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_cortes_restantes = int(_definicao.get("golpes", 3))
	_indice_corte = 0
	jogador.estado = "usando"
	_iniciar_corte()

func _iniciar_corte() -> void:
	var chave: String = CHAVES_CORTE[_indice_corte % CHAVES_CORTE.size()]
	_golpe_atual = Jogador.GOLPES[chave]
	_indice_corte += 1
	_acertou_no_corte = false
	# Reseta para o início desta animação (não o fim da anterior): senão, se a anterior tiver
	# terminado acima de janela_ate deste novo corte, o cruzamento já nasceria "ultrapassado" e
	# _acertar() nunca dispararia neste corte.
	_pos_anterior = _golpe_atual["inicio"]
	_jogador.tocar_animacao_de_golpe(_golpe_atual["anim"], _golpe_atual["inicio"])
	_comecar_fita()

func _acertar() -> void:
	var alcance: float = float(_definicao.get("alcance", 3.0))
	var arco := deg_to_rad(float(_definicao.get("arco_graus", 180.0)))
	var mult: float = float(_definicao.get("multiplicador", 1.2))
	for monstro in _jogador.get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto":
			continue
		if _jogador.global_position.distance_to(monstro.global_position) > alcance:
			continue
		if not _jogador.no_arco_frontal(monstro.global_position, arco):
			continue
		var dano := Combate.dano(_jogador.dano_base, _jogador.nivel, mult)
		monstro.receber_golpe(dano, _jogador, false)
		if monstro.estado == "morto":
			_jogador.registrar_abate(monstro)
		monstro.flash()
		NumeroDano.mostrar(get_tree().root, monstro.global_position, dano)

func _exit_tree() -> void:
	_apagar_fita_imediatamente()

## Rastro real da lâmina: um `MeshInstance3D` novo por corte, reconstruído a cada quadro em
## `_amostrar_fita` a partir das posições globais reais da espada (`jogador.pontos_lamina`) — é
## filho de `get_tree().root`, não do osso da mão (code review ciclo 1, achado 3: presa ao osso,
## a fita só mostrava a forma instantânea da espada, nunca o arco que ela varre, e ficava de
## perfil/invisível da câmera do jogo). Posição global = local porque o pai (root) não é Node3D —
## mesmo truque de `NumeroDano.mostrar`.
func _comecar_fita() -> void:
	_fita = MeshInstance3D.new()
	_fita.material_override = _material_fita()
	get_tree().root.add_child(_fita)
	_amostras_fita.clear()
	_amostrar_fita()

func _amostrar_fita() -> void:
	if _fita == null:
		return
	_amostras_fita.append(_jogador.pontos_lamina())
	if _amostras_fita.size() > MAX_AMOSTRAS_FITA:
		_amostras_fita.pop_front()
	# Com 1 amostra só (2 vértices) o triangle strip não forma nenhum triângulo — o motor acusa
	# "Too few vertices" se a malha for atribuída assim; espera a 2ª amostra para montar a malha.
	if _amostras_fita.size() >= 2:
		_fita.mesh = _malha_rastro()

func _desvanecer_fita() -> void:
	if _fita == null:
		return
	var fita := _fita
	_fita = null
	var tween := fita.create_tween()
	tween.tween_property(fita, "transparency", 1.0, DURACAO_FADE_FITA).from(0.0)
	tween.tween_callback(fita.queue_free)

## ponytail: fade residual (acima) pode sobreviver um pouco à destruição da habilidade se ela for
## apagada durante o desvanecer; aceitável, pois se autolimpa em até DURACAO_FADE_FITA segundos.
func _apagar_fita_imediatamente() -> void:
	if _fita and is_instance_valid(_fita):
		_fita.queue_free()
	_fita = null
	_amostras_fita.clear()

## Cada amostra é o par [hilt, ponta] da lâmina naquele quadro; o triangle strip liga hilt/ponta
## de amostras consecutivas e vira a própria superfície que a espada varreu no mundo. Por o braço
## girar durante o golpe, essa superfície se torce no espaço — ao contrário de uma chapa rígida
## presa ao osso, ela tem largura visível de quase qualquer ângulo de câmera, não só de perfil.
## Alfa > 0 nas duas bordas (no ciclo 1, a borda azul tinha alfa 0 e não existia na tela); cor
## alterna azul/branco por amostra — "espuma" ao longo do tempo do golpe, não do comprimento fixo
## de uma chapa.
func _malha_rastro() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _amostras_fita.size():
		var pontos: Array = _amostras_fita[i]
		var espuma := i % 3 == 0
		st.set_color(Color(0.55, 0.8, 1.0, 0.35))
		st.add_vertex(pontos[0])
		st.set_color(Color(0.95, 0.98, 1.0, 0.95) if espuma else Color(0.3, 0.6, 1.0, 0.85))
		st.add_vertex(pontos[1])
	return st.commit()

func _material_fita() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
