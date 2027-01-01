extends RefCounted

# Como os golpes de Lycaon e do clone se comportam em volta do jogador. A cena é a de test_lycaon.gd.
var _base: RefCounted = load("res://testes/test_lycaon.gd").new()

var _nevoa: NevoaLycaon:
	get: return _base._nevoa
var _jogador: Jogador:
	get: return _base._jogador
var _lycaon: Lycaon:
	get: return _base._lycaon

func _cacando() -> void:
	await _base._preparar()
	await _base._entrar()
	_jogador.invulneravel = true

func _dupla_cacando() -> void:
	await _cacando()
	_nevoa._divisao_apresentada = true
	_nevoa.encontro.tempo = 60.0
	while not _nevoa.dividido:
		await _base._avancar(0.1)

## Parado, de frente para o jogador, com o focinho a "metros" dele.
func _posar(metros: float) -> void:
	await _base._preparar()
	_nevoa.set_physics_process(false)
	_lycaon.aparecer(Vector3(0.0, 0.0, Lycaon.ALCANCE_DENTES + metros))
	_lycaon.rotation.y = PI
	_jogador.global_position = Vector3.ZERO
	_jogador._visual.basis = Basis.looking_at(Vector3.BACK)
	_jogador._pivot.rotation.y = PI
	await _base._avancar(0.1)

## Debaixo do chão o corpo não está em lugar nenhum: só a poça pode ser acertada ou mirada.
func test_invisivel_nao_tem_corpo() -> bool:
	await _posar(2.0)
	_lycaon.set_physics_process(false)
	var visivel := _lycaon.ponto_perto(Vector3.ZERO).length() < 2.5
	var resultado := visivel
	for estado in ["sombra", "emergindo"]:
		_lycaon.estado = estado
		resultado = resultado and _lycaon.ponto_perto(Vector3.ZERO) == _lycaon.global_position
	await _base._destruir()
	return resultado

## Esperar a vez não é estar preso nem cansar: o golpe da vez continua sendo ele, e não vira sombras.
func test_esperar_a_vez_nao_troca_o_golpe() -> bool:
	await _dupla_cacando()
	await _base._avancar(2.5)
	_nevoa.set_physics_process(false)
	var clone := _nevoa.clone
	clone.set_physics_process(false)
	clone._golpe = clone._dados["golpes"]["mordida"]
	clone.estado = "preparando"
	clone._tempo_estado = 0.0
	_lycaon.set_physics_process(true)
	_lycaon._cancelar_golpe()
	_lycaon.global_position = _jogador.global_position + Vector3(0.0, 0.0, 14.0)
	_lycaon.rotation.y = PI
	_lycaon._fila = ["mordida"]
	_lycaon._proximo_golpe()
	await _base._avancar(4.0)
	var esperou := _lycaon.estado == "perseguindo" and _lycaon._fila == ["mordida"]
	clone.estado = "atacando"
	await _base._avancar(0.1)
	var armou: bool = _lycaon.estado == "preparando" and _lycaon._golpe["nome"] == "mordida"
	await _base._destruir()
	return esperou and armou

## A lentidão da esquiva perfeita acaba na hora também no ar e debaixo do chão, para os dois.
func test_lentidao_acaba_nas_sombras_e_no_salto() -> bool:
	await _dupla_cacando()
	await _base._avancar(2.5)
	_nevoa.set_physics_process(false)
	var resultado := true
	for golpe in ["sombras", "salto"]:
		_nevoa.clone._espreitar()
		if golpe == "sombras":
			_lycaon._mergulhar("sumindo")
		else:
			_lycaon._preparar("salto")
			_lycaon._saltar()
		_lycaon.desacelerar(0.3, 0.5)
		await _base._avancar(0.6)
		if _lycaon.fator_velocidade != 1.0 or _nevoa.clone.fator_velocidade != 1.0:
			print(golpe, ": ", _lycaon.fator_velocidade, " e ", _nevoa.clone.fator_velocidade, " em ", _lycaon.estado)
			resultado = false
	await _base._destruir()
	return resultado

## As patas do clone acompanham o caminho que ele faz saindo do corpo, que não é o da frente dele.
func test_clone_entra_sem_deslizar() -> bool:
	await _dupla_cacando()
	var clone := _nevoa.clone
	var pior := 0.0
	var andou := 0.0
	for i in 60:
		var antes := clone.global_position
		await _base._avancar(1.0 / 60.0)
		var passo := (clone.global_position - antes) * 60.0
		andou += passo.length() / 60.0
		pior = maxf(pior, passo.distance_to(clone.global_basis * clone.corpo.velocidade))
	await _base._destruir()
	if andou <= 3.0 or pior >= 0.5:
		print("andou ", andou, " pior diferença ", pior, " m/s")
	return andou > 3.0 and pior < 0.5

## A divisão não corta uma habilidade no meio: a recarga já foi gasta.
func test_divisao_espera_a_habilidade() -> bool:
	await _cacando()
	_nevoa.encontro.tempo = 60.0
	_jogador.estado = "usando"
	await _base._avancar(12.0)
	var esperou := not _nevoa.dividido and _jogador.estado == "usando"
	_jogador.estado = "livre"
	var levou := 0.0
	while not _nevoa.dividido and levou < 15.0:
		await _base._avancar(0.1)
		levou += 0.1
	await _base._destruir()
	return esperou and levou < 15.0

## O Vazio devolve o herói a "livre" logo no começo, e continua aberto por segundos.
func test_divisao_espera_o_vazio_fechar() -> bool:
	await _cacando()
	var vazio := _jogador._criar_habilidade("vazio_ilimitado")
	var usou := vazio.usar(_jogador)
	_nevoa.encontro.tempo = 60.0
	var cortou := false
	var levou := 0.0
	while vazio.aberta() and levou < 10.0:
		cortou = cortou or _nevoa.dividido
		await _base._avancar(0.1)
		levou += 0.1
	var inteiro := levou > 6.0 and levou < 10.0
	levou = 0.0
	while not _nevoa.dividido and levou < 15.0:
		await _base._avancar(0.1)
		levou += 0.1
	await _base._destruir()
	if not usou or cortou or not inteiro or levou >= 15.0:
		print("usou ", usou, " cortou ", cortou, " inteiro ", inteiro, " esperou mais ", levou)
	return usou and not cortou and inteiro and levou < 15.0

## Ganha a caçada, o reconhecimento espera a habilidade: ninguém fere, e cair ou sair não tira a vitória.
func test_reconhecimento_espera_a_habilidade() -> bool:
	var resultado := true
	for fim: String in ["fica", "cai", "sai"]:
		await _base._preparar()
		await _base._entrar(Vector3.ZERO)
		var feitos := Jogo.partida.feitos
		var antes: int = feitos.contar("sobreviveu", "lycaon")
		var vazio := _jogador._criar_habilidade("vazio_ilimitado")
		vazio.usar(_jogador)
		_lycaon._cancelar_golpe()
		_lycaon.global_position = Vector3(0.0, 0.0, 14.0)
		_lycaon.rotation.y = PI
		if fim == "fica": # no ar, o golpe já não para, mas não fere
			_lycaon._preparar("salto")
			_lycaon._saltar()
		else:
			_lycaon._preparar("mordida")
		_nevoa.encontro.tempo = EncontroLycaon.DURACAO - 0.01
		await _base._avancar(4.0)
		var esperou := _nevoa.estado == "vencendo" and vazio.aberta() and _jogador.estado == "livre" and _jogador.vida == _jogador.vida_maxima
		match fim:
			"cai":
				_jogador.estado = "caido"
			"sai":
				_jogador.global_position = Vector3(0.0, 0.0, -40.0)
			"fica":
				while vazio.aberta():
					await _base._avancar(0.1)
		await _base._avancar(0.1)
		var seguiu := _nevoa.estado == "despedindo" if fim == "fica" else _nevoa.estado in ["encerrado", "esperando"]
		await _base._avancar(16.0)
		var acabou: bool = _nevoa.encontro == null and _lycaon.estado == "ausente" and feitos.contar("sobreviveu", "lycaon") == antes + 1
		if not (esperou and seguiu and acabou):
			print(fim, ": esperou ", esperou, " seguiu ", seguiu, " acabou ", acabou, " névoa ", _nevoa.estado, " vida ", _jogador.vida)
			resultado = false
		await _base._destruir()
	return resultado

## Quem entra debaixo dele enquanto ele espera a vez é buscado pelas sombras: dali os dentes não chegam.
func test_entrar_embaixo_durante_a_espera() -> bool:
	await _dupla_cacando()
	await _base._avancar(2.5)
	_nevoa.set_physics_process(false)
	var clone := _nevoa.clone
	clone.set_physics_process(false)
	clone._golpe = clone._dados["golpes"]["mordida"]
	clone.estado = "preparando"
	clone._tempo_estado = 0.0
	_lycaon._cancelar_golpe()
	_lycaon.global_position = _jogador.global_position + Vector3(0.0, 0.0, 14.0)
	_lycaon.rotation.y = PI
	_lycaon._fila = ["mordida"]
	_lycaon._proximo_golpe()
	await _base._avancar(1.0)
	var esperava := _lycaon.estado == "perseguindo"
	_jogador.global_position = _lycaon.global_position + _lycaon.global_basis.z * 3.0
	await _base._avancar(0.1)
	clone.estado = "atacando"
	await _base._avancar(0.1)
	var mergulhou := _lycaon.estado == "sumindo"
	await _base._destruir()
	return esperava and mergulhou

func test_azul_pega_quem_esta_com_o_focinho_perto() -> bool:
	await _posar(2.0)
	_jogador.alvo = _lycaon
	var azul: Habilidade = load("res://habilidades/azul.tscn").instantiate()
	_jogador.add_child(azul)
	var usou := azul.usar(_jogador)
	await _base._avancar(0.3)
	var pegou: bool = _lycaon in azul._puxados
	var no_focinho: bool = azul._esfera != null and azul._esfera.global_position.z < 2.5
	await _base._destruir()
	if not (usou and pegou and no_focinho):
		print("usou ", usou, " pegou ", pegou, " no focinho ", no_focinho)
	return usou and pegou and no_focinho

func test_chidori_crava_de_dentro_do_corpo() -> bool:
	await _posar(2.0)
	var chidori: Habilidade = load("res://habilidades/chidori.tscn").instantiate()
	_jogador.add_child(chidori)
	chidori._jogador = _jogador
	chidori._direcao = Vector3.BACK
	var resultado := true
	for lugar: float in [0.0, 1.0]: # no eixo do corpo e ao lado dele
		_jogador.global_position = _lycaon.global_position + Vector3(lugar, 0.0, 1.0)
		resultado = resultado and chidori._alvo_na_mao() == _lycaon
	await _base._destruir()
	return resultado

func test_faisca_do_aparo_sai_da_boca() -> bool:
	await _posar(0.0)
	_lycaon.corpo.ir("morder", 0.0)
	await _base._avancar(0.5)
	var boca: Vector3 = _lycaon.corpo._mandibula.to_global(Vector3(0.8, 0.0, 0.0))
	var antes := _nevoa.get_children()
	_lycaon.estado = "atacando"
	_lycaon.atordoar(1.0)
	var perto := INF
	for no in _nevoa.get_children():
		if no not in antes and no is Node3D:
			perto = minf(perto, no.global_position.distance_to(boca))
	await _base._destruir()
	if perto > 0.5 * Lycaon.ESCALA:
		print("faísca a ", perto, " m da boca")
	return perto <= 0.5 * Lycaon.ESCALA

## O clarão do acerto é do próprio pelo, que se abre em pontos diante da câmera; por cima, taparia a tela.
func test_clarao_do_acerto_respeita_o_corpo_aberto() -> bool:
	await _posar(2.0)
	_lycaon.flash()
	_lycaon._process(0.01)
	var resultado: bool = _lycaon.corpo._pelos[0].get_shader_parameter("clarao") > 0.3
	for malha: MeshInstance3D in _lycaon._visual.find_children("*", "MeshInstance3D", true, false):
		resultado = resultado and malha.material_overlay == null
	await _base._avancar(1.0)
	await _base._arvore().process_frame
	resultado = resultado and _lycaon.corpo._pelos[0].get_shader_parameter("clarao") == 0.0
	await _base._destruir()
	return resultado

## Rondando, um dá passagem ao outro: quando um golpe os deixa cruzados, separam-se logo.
func test_os_dois_nao_se_atravessam_na_ronda() -> bool:
	await _dupla_cacando()
	await _base._avancar(2.5)
	var clone := _nevoa.clone
	var total := 0
	var cruzados := 0
	var seguidos := 0
	var pior := 0
	for i in 1200:
		var t := i * 0.1
		_jogador.global_position = Vector3(sin(t * 0.11), 0.0, cos(t * 0.17)) * 14.0
		await _base._avancar(0.1)
		var rondam := [_lycaon, clone].any(func(lobo: Lycaon) -> bool: return lobo.estado == "espreitando" and lobo._tempo_estado > 0.8)
		var no_chao := [_lycaon, clone].all(func(lobo: Lycaon) -> bool: return lobo.estado not in ["sombra", "emergindo", "saltando"])
		if not rondam or not no_chao:
			seguidos = 0
			continue
		total += 1
		var junto := _entre(_lycaon, clone) < _lycaon.raio() * 2.0
		cruzados += int(junto)
		seguidos = seguidos + 1 if junto else 0
		pior = maxi(pior, seguidos)
	await _base._destruir()
	var resultado := total >= 100 and pior <= 10 and cruzados < total * 0.4
	if OS.has_environment("MEDIR") or not resultado:
		print("cruzados ", cruzados, " de ", total, "; no máximo ", pior * 0.1, " s seguidos")
	return resultado

func _entre(a: Lycaon, b: Lycaon) -> float:
	var pontas := func(l: Lycaon) -> Array: return [l.global_position - l.global_basis.z * Lycaon.ATE_A_GARUPA, l.global_position + l.global_basis.z * Lycaon.ALCANCE_DENTES]
	var p: Array = pontas.call(a)
	var q: Array = pontas.call(b)
	var par := Geometry3D.get_closest_points_between_segments(p[0], p[1], q[0], q[1])
	return par[0].distance_to(par[1])
