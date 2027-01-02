extends SceneTree
## Mede o tempo de cada quadro em 1920x1080, sem sincronização vertical. Precisa de janela:
##   godot --path . -s testes/medir_quadros.gd -- floresta|praca|guilda|cidade [segundos]
## "cidade" mede a praça e depois a guilda na mesma execução: com 45 segundos, leva uns dois minutos.
## "floresta": 8 monstros atacando o herói no fundo da floresta. "praca": a praça à noite, com os
## moradores que houver. "guilda": o meio do salão, também à noite. A câmera dá voltas para pegar todos os lados.
## Sem os tipos do jogo aqui: este script é lido antes de o autoload Jogo existir, e eles dependem dele.

const TAMANHO := Vector2i(1920, 1080)
const META_MS := 1000.0 / 60.0
const AQUECIMENTO := 10.0 # uma volta inteira: sombreadores e texturas do primeiro olhar não contam
const VOLTA := 20.0 # segundos por volta da câmera
const MONSTROS := ["goblin", "goblin", "goblin", "bruto", "goblin", "goblin", "goblin", "bruto"] # coelho não tem rota na mata
const DENTRO_DA_MATA := 30.0 # metros além do começo do fundo da floresta
const NA_PRACA := Vector3(0.0, 0.0, 8.0)
const RAIO := 6.0
const MEIO_DA_NOITE := 960.0

var _monstros: Array[Node] = []
var _sempre_ativos: Array[Node] = []
var _minimo_ativos := 0
## Tempo de desenho de cada quadro da última medida, em ms.
var _gpu := PackedFloat64Array()
var _cpu := PackedFloat64Array()


func _initialize() -> void:
	var argumentos := OS.get_cmdline_user_args()
	var modo := argumentos[0] if argumentos.size() > 0 else "floresta"
	var segundos := float(argumentos[1]) if argumentos.size() > 1 else 60.0
	if modo not in ["floresta", "praca", "guilda", "cidade"] or segundos <= 0.0 or DisplayServer.get_name() == "headless":
		printerr("Uso, com janela: -s testes/medir_quadros.gd -- floresta|praca|guilda|cidade [segundos]")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = TAMANHO
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	root.add_child(mundo)
	await process_frame
	for lugar: String in ["praca", "guilda"] if modo == "cidade" else [modo]:
		await _medir(mundo, lugar, segundos)
	quit()


func _medir(mundo: Node3D, modo: String, segundos: float) -> void:
	var jogador: Node3D = mundo.get_node("Jogador")
	jogador.invulneravel = true
	jogador.teletransportar(_no_chao(mundo, Vector3(0.0, 0.0, mundo.Z_FUNDO + DENTRO_DA_MATA) if modo == "floresta" else NA_PRACA))
	if modo == "guilda":
		jogador.teletransportar(mundo.get_node("Firstia/Postos/recepcionista").global_transform * Vector3(-1.5, 0.0, -4.5))
	if modo == "floresta":
		_cercar(mundo, jogador.global_position)
	else:
		root.get_node("Jogo").partida.relogio.segundos = MEIO_DA_NOITE
	var pivo := jogador.find_child("CameraPivot", true, false) as Node3D
	await _rodar(pivo, AQUECIMENTO, AQUECIMENTO)
	_sempre_ativos = _monstros.filter(_ativo)
	_minimo_ativos = _sempre_ativos.size()
	_relatar(modo, await _rodar(pivo, segundos, VOLTA))


func _no_chao(mundo: Node3D, ponto: Vector3) -> Vector3:
	return Vector3(ponto.x, mundo.altura_em(ponto.x, ponto.z), ponto.z)


func _ativo(monstro: Node) -> bool:
	return monstro.estado not in ["parado", "voltando", "morto"]


## Por Grupo, como no jogo: é ele que limita a distância visível e as sombras das peças pequenas.
func _cercar(mundo: Node3D, centro: Vector3) -> void:
	var grupo: Node3D = load("res://mundo/grupo.gd").new()
	grupo.ids.assign(MONSTROS)
	grupo.raio = RAIO
	grupo.position = centro
	mundo.add_child(grupo)
	_monstros = grupo.get_children()


## Duração de cada quadro, em ms.
func _rodar(pivo: Node3D, segundos: float, volta: float) -> PackedFloat64Array:
	var tempos := PackedFloat64Array()
	var tela := root.get_viewport_rid()
	_gpu.clear()
	_cpu.clear()
	var antes := Time.get_ticks_usec()
	var fim := antes + int(segundos * 1e6)
	while antes < fim:
		await process_frame
		var agora := Time.get_ticks_usec()
		tempos.append((agora - antes) / 1000.0)
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(tela))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(tela) + RenderingServer.get_frame_setup_time_cpu())
		pivo.rotation.y += TAU * (agora - antes) / 1e6 / volta
		_minimo_ativos = mini(_minimo_ativos, _monstros.filter(_ativo).size())
		_sempre_ativos = _sempre_ativos.filter(_ativo)
		antes = agora
	return tempos


func _relatar(modo: String, tempos: PackedFloat64Array) -> void:
	var total := _soma(tempos)
	var acima := 0
	for t in tempos:
		acima += int(t > META_MS)
	tempos.sort()
	var p99 := tempos[ceili(tempos.size() * 0.99) - 1]
	print("%s, %s, %dx%d" % [modo, RenderingServer.get_video_adapter_name(), root.size.x, root.size.y])
	print("monstros ativos do começo ao fim: %d de %d (mínimo ao mesmo tempo: %d); moradores: %d" % [_sempre_ativos.size(), _monstros.size(), _minimo_ativos, get_nodes_in_group("moradores").size()])
	print("%d quadros em %.1f s; média %.2f ms; pior %.2f ms" % [tempos.size(), total / 1000.0, total / tempos.size(), tempos[-1]])
	var piores := tempos.slice(floori(tempos.size() * 0.99))
	print("média do pior 1%%: %.2f ms; desenho por quadro: GPU %.2f ms, CPU %.2f ms" % [_soma(piores) / piores.size(), _soma(_gpu) / _gpu.size(), _soma(_cpu) / _cpu.size()])
	print("99%% dos quadros em até %.2f ms (meta %.1f): %s; acima da meta: %.2f%%" % [p99, META_MS, "cumpre" if p99 <= META_MS else "NÃO cumpre", 100.0 * acima / tempos.size()])


func _soma(valores: PackedFloat64Array) -> float:
	var total := 0.0
	for valor in valores:
		total += valor
	return total
