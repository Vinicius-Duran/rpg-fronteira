extends Node
## Ponto único do som: tocar um efeito, trocar a música e ajustar os dois volumes. Os nomes e o
## volume de cada som estão em dados/sons.json; os arquivos, em sons/.

const DADOS := "res://dados/sons.json"
const MUSICA := &"Musica"
const EFEITOS := &"Efeitos"

var musica_atual := ""
var _dados: Dictionary
var _ultima_vez: Dictionary = {} # nome -> quando tocou, em ms
var _efeitos: Dictionary = {} # nome -> Array[AudioStream]
var _musicas: Dictionary = {} # nome -> AudioStream
var _do_lugar := ""
var _da_luta := ""
var _tocando: AudioStreamPlayer
var _parou_em: Dictionary = {} # nome -> segundos, para a música continuar de onde estava


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # menus pausam o mundo, não o som
	_dados = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	for nome: String in _dados["efeitos"]:
		_efeitos[nome] = arquivos(nome).map(func(caminho: String) -> AudioStream: return load(caminho))
	for nome: String in _dados["musicas"]:
		var musica: AudioStreamOggVorbis = load("res://sons/musica/%s.ogg" % nome)
		musica.loop = true
		_musicas[nome] = musica


## "arquivo" na ficha reaproveita a gravação de outro efeito; "tom" a deixa mais grave ou mais aguda.
func arquivos(nome: String) -> Array:
	var ficha: Dictionary = _dados["efeitos"][nome]
	var variacoes := int(ficha.get("variacoes", 0))
	nome = ficha.get("arquivo", nome)
	if variacoes == 0:
		return ["res://sons/efeitos/%s.ogg" % nome]
	return range(1, variacoes + 1).map(func(i: int) -> String: return "res://sons/efeitos/%s_%d.ogg" % [nome, i])


## Com `ponto`, o som vem daquele lugar do mundo e para com o jogo pausado; sem ele, toca igual nos
## dois lados (menus, avisos). Nulo se o mesmo nome tocou há menos que o intervalo mínimo dele.
func tocar(nome: String, ponto: Variant = null) -> Node:
	if not _efeitos.has(nome):
		push_error("Som desconhecido: " + nome)
		return null
	var ficha: Dictionary = _dados["efeitos"][nome]
	var agora := Time.get_ticks_msec()
	if agora - _ultima_vez.get(nome, -INF) < 1000.0 * float(ficha.get("intervalo", _dados["intervalo"])):
		return null
	_ultima_vez[nome] = agora
	var som: Node
	if ponto is Vector3:
		som = AudioStreamPlayer3D.new()
		som.position = ponto
		som.unit_size = ficha.get("alcance", _dados["alcance"])
		som.process_mode = Node.PROCESS_MODE_PAUSABLE
	else:
		som = AudioStreamPlayer.new()
	som.stream = _efeitos[nome].pick_random()
	som.volume_db = ficha["volume"]
	som.pitch_scale = float(ficha.get("tom", 1.0)) * randf_range(1.0, 1.0 + float(ficha.get("variar_tom", 0.0)))
	som.bus = EFEITOS
	som.finished.connect(som.queue_free)
	add_child(som)
	som.play()
	return som


## Música do lugar e da hora. "" é silêncio.
func trocar_musica(nome: String) -> void:
	_do_lugar = nome
	_atualizar_musica()


## Vale por cima da música do lugar até ser chamada com "".
func musica_de_luta(nome: String) -> void:
	_da_luta = nome
	_atualizar_musica()


func _atualizar_musica() -> void:
	var nome := _da_luta if _da_luta != "" else _do_lugar
	if nome == musica_atual:
		return
	var passagem: float = _dados["passagem"]
	if _tocando:
		_parou_em[musica_atual] = _tocando.get_playback_position()
		var saindo := _tocando.create_tween()
		saindo.tween_property(_tocando, "volume_linear", 0.0, passagem)
		saindo.tween_callback(_tocando.queue_free)
		_tocando = null
	musica_atual = nome
	if nome == "":
		return
	_tocando = AudioStreamPlayer.new()
	_tocando.stream = _musicas[nome]
	_tocando.bus = MUSICA
	_tocando.volume_linear = 0.0
	add_child(_tocando)
	_tocando.play(_parou_em.get(nome, 0.0))
	_tocando.create_tween().tween_property(_tocando, "volume_linear", db_to_linear(_dados["musicas"][nome]["volume"]), passagem)


## De 0 (mudo) a 1, para MUSICA ou EFEITOS.
func definir_volume(barramento: StringName, valor: float) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(barramento), clampf(valor, 0.0, 1.0))


func volume(barramento: StringName) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(barramento))
