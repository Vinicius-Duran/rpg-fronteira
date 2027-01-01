extends RefCounted

# Casos de borda da caçada de Lycaon. A cena é a mesma de test_lycaon.gd.
var _base: RefCounted = load("res://testes/test_lycaon.gd").new()

## Lycaon para na frente do jogador e arma o golpe.
func _armar(golpe: String) -> void:
	_base._lycaon.global_position = _base._jogador.global_position + Vector3(0.0, 0.0, 12.0)
	_base._lycaon.rotation.y = PI
	_base._lycaon._fila = []
	_base._lycaon._preparar(golpe)

func test_salto_mira_o_chao() -> bool:
	await _base._preparar()
	await _base._entrar()
	var jogador: Jogador = _base._jogador
	var lycaon: Lycaon = _base._lycaon
	jogador.invulneravel = true
	_armar("salto")
	var marca_alta := 0.0
	for i in 200:
		jogador.global_position.y = 2.5
		await _base._avancar(1.0 / 60.0)
		if lycaon._marca:
			marca_alta = maxf(marca_alta, lycaon._marca.global_position.y)
		if lycaon.estado == "atacando":
			break
	var pousou: bool = lycaon.estado == "atacando" and absf(lycaon.global_position.y) < 0.1
	if not pousou or marca_alta > 0.2:
		print("estado ", lycaon.estado, " altura ", lycaon.global_position.y, " marca ", marca_alta)
	await _base._destruir()
	return pousou and marca_alta > 0.0 and marca_alta < 0.2

func test_despedida_no_chao_com_jogador_no_ar() -> bool:
	await _base._preparar()
	await _base._entrar()
	_base._jogador.invulneravel = true
	_base._nevoa.encontro.tempo = EncontroLycaon.DURACAO - 0.01
	_base._jogador.global_position.y = 2.5
	await _base._avancar(0.05)
	var despedindo: bool = _base._nevoa.estado == "despedindo"
	var altura: float = _base._lycaon.global_position.y
	var camera: float = _base._arvore().root.get_camera_3d().global_position.y
	await _base._avancar(1.0)
	altura = maxf(altura, _base._lycaon.global_position.y)
	if altura > 0.1 or camera > 1.5:
		print("lobo a ", altura, " câmera a ", camera)
	await _base._destruir()
	return despedindo and altura < 0.1 and camera < 1.5

## O Kamehameha também afasta a câmera: dentro da névoa os recuos se somam, e fora dela tudo volta.
func test_kamehameha_ao_sair_da_nevoa_nao_prende_a_camera() -> bool:
	await _base._preparar()
	var jogador: Jogador = _base._jogador
	var braco := jogador._braco.spring_length
	jogador.invulneravel = true
	await _base._entrar()
	await _base._avancar(1.5)
	var na_nevoa := jogador._braco.spring_length
	await _base._entrar(Vector3(0.0, 0.0, -NevoaLycaon.RAIO - 5.0))
	await _base._avancar(0.2)
	var voltando := jogador._braco.spring_length
	var suprema: Habilidade = load("res://habilidades/kamehameha.tscn").instantiate()
	jogador.add_child(suprema)
	var usou := suprema.usar(jogador)
	await _base._avancar(2.0)
	var de_lado := jogador._braco.spring_length
	await _base._avancar(5.0)
	var fim := jogador._braco.spring_length
	var resultado := usou and voltando > braco + 0.5 and is_equal_approx(na_nevoa, braco + NevoaLycaon.RECUO_CAMERA) and is_equal_approx(de_lado, braco + suprema.RECUO_CAMERA) and is_equal_approx(fim, braco)
	if not resultado:
		print("usou ", usou, " base ", braco, " névoa ", na_nevoa, " voltando ", voltando, " de lado ", de_lado, " fim ", fim)
	await _base._destruir()
	return resultado

func test_cacada_que_amanhece_volta_na_noite_seguinte() -> bool:
	await _base._preparar()
	await _base._entrar()
	_base._jogador.invulneravel = true
	var relogio: Relogio = Jogo.partida.relogio
	relogio.segundos = Relogio.DURACAO_DIA - 0.5
	relogio.avancar(1.0)
	_base._nevoa.encontro.tempo = EncontroLycaon.DURACAO - 0.1
	await _base._avancar(16.0)
	var acabou: bool = _base._nevoa.estado == "encerrado" and Jogo.partida.feitos.contar("sobreviveu", "lycaon") == 1
	await _base._entrar(Vector3(0.0, 0.0, -40.0))
	relogio.dormir_ate("noite")
	await _base._entrar()
	var resultado: bool = acabou and _base._nevoa.estado == "cacando"
	await _base._destruir()
	return resultado

func test_mordida_aparada_mostra_o_recuo() -> bool:
	await _base._preparar()
	await _base._entrar()
	var jogador: Jogador = _base._jogador
	var lycaon: Lycaon = _base._lycaon
	_armar("mordida")
	for i in 120:
		jogador.estado = "aparando"
		jogador._tempo_estado = 0.0
		await _base._arvore().physics_frame
		if lycaon.estado != "preparando":
			break
	var recuou: bool = lycaon.estado == "recuando"
	var pose: bool = lycaon.corpo._para == CorpoLobo.NEUTRA.merged(CorpoLobo.POSES["recuar"], true)
	await _base._destruir()
	return recuou and pose

## Mordida e salto param com os dentes no jogador: o corpo dele não fica entre o jogador e a câmera.
func test_golpe_nao_passa_por_cima_do_jogador() -> bool:
	await _base._preparar()
	await _base._entrar()
	_base._jogador.invulneravel = true
	var resultado := true
	for golpe: String in ["mordida", "salto"]:
		_armar(golpe)
		while _base._lycaon.estado in ["preparando", "saltando"]:
			await _base._avancar(1.0 / 60.0)
		var distancia: float = _base._lycaon.global_position.distance_to(_base._jogador.global_position)
		if absf(distancia - Lycaon.ALCANCE_DENTES) > 1.5:
			print(golpe, " parou a ", distancia)
			resultado = false
	await _base._destruir()
	return resultado
