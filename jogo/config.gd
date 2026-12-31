class_name Config
extends RefCounted
## Opções do jogador, iguais para todas as partidas. Ficam em `user://config.cfg`.

const CAMINHO := "user://config.cfg"
const SENSIBILIDADE_MINIMA := 0.2
const SENSIBILIDADE_MAXIMA := 3.0

static var musica: float = 1.0
static var efeitos: float = 1.0
static var sensibilidade: float = 1.0
static var tela_cheia: bool = true


## Arquivo ausente ou estragado: fica o que já estava. Valor fora da faixa é trazido para dentro.
static func carregar(caminho: String = CAMINHO) -> void:
	var arquivo := ConfigFile.new()
	if arquivo.load(caminho) != OK:
		return
	musica = clampf(float(arquivo.get_value("som", "musica", musica)), 0.0, 1.0)
	efeitos = clampf(float(arquivo.get_value("som", "efeitos", efeitos)), 0.0, 1.0)
	sensibilidade = clampf(float(arquivo.get_value("mouse", "sensibilidade", sensibilidade)), SENSIBILIDADE_MINIMA, SENSIBILIDADE_MAXIMA)
	tela_cheia = bool(arquivo.get_value("tela", "cheia", tela_cheia))


static func gravar(caminho: String = CAMINHO) -> void:
	var arquivo := ConfigFile.new()
	arquivo.set_value("som", "musica", musica)
	arquivo.set_value("som", "efeitos", efeitos)
	arquivo.set_value("mouse", "sensibilidade", sensibilidade)
	arquivo.set_value("tela", "cheia", tela_cheia)
	arquivo.save(caminho)


static func aplicar_volume() -> void:
	Som.definir_volume(Som.MUSICA, musica)
	Som.definir_volume(Som.EFEITOS, efeitos)


## Tela cheia sem borda, ou janela maximizada: nos dois casos nada fica atrás da barra do Windows.
static func aplicar_tela() -> void:
	var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia else DisplayServer.WINDOW_MODE_MAXIMIZED
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != modo:
		DisplayServer.window_set_mode(modo)
