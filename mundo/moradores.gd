extends Node3D

## Põe cada morador no lugar que a cidade e a floresta marcaram com o nome dele: os de loja e guarda
## em `Postos`, os passantes nos circuitos de `Rotas`. Sem marca, o morador não aparece.

const POSTOS := ["Firstia/Postos/%s", "Floresta/PostosGuarda/%s"]


func _ready() -> void:
	for id: String in Morador.todos():
		for caminho: String in POSTOS:
			var posto := get_parent().get_node_or_null(caminho % id) as Node3D
			if posto:
				var morador := Morador.criar(id)
				morador.transform = posto.global_transform
				if posto.has_meta("casa"):
					morador.add_to_group("dentro_" + posto.get_meta("casa"))
				add_child(morador)
				if posto.get_meta("da_rua", true):
					_da_rua(morador)
		var circuito := get_parent().get_node_or_null("Firstia/Rotas/" + id) as Path3D
		if circuito:
			var passante := Morador.criar(id)
			passante.rota = circuito.curve
			passante.percorrido = randf() * circuito.curve.get_baked_length()
			passante.position = circuito.curve.sample_baked(passante.percorrido)
			add_child(passante)
			_da_rua(passante)
	_por_ponto("Firstia/QuadroDeMissoes", "quadro")
	_por_ponto("Firstia/Cama", "cama")


func _da_rua(morador: Morador) -> void:
	for malha: GeometryInstance3D in morador.find_children("*", "GeometryInstance3D", true, false):
		malha.layers = Pecas.CAMADA_RUA


func _por_ponto(caminho: String, chave: String) -> void:
	var lugar := get_parent().get_node_or_null(caminho)
	if lugar:
		var ponto := QuadroMissoes.new()
		ponto.chave = chave
		lugar.add_child(ponto)
