extends Node3D

## Põe cada morador no lugar que a região marcou com o nome dele, em qualquer irmão deste nó: os de loja e
## guarda em `Postos` e `PostosGuarda`, os passantes nos circuitos de `Rotas`. Sem marca, ele não aparece.


func _ready() -> void:
	for id: String in Morador.todos():
		for posto: Node3D in _achar("Postos/" + id) + _achar("PostosGuarda/" + id):
			var morador := Morador.criar(id)
			morador.transform = posto.global_transform
			if posto.has_meta("casa"):
				morador.add_to_group("dentro_" + posto.get_meta("casa"))
			add_child(morador)
		for circuito: Path3D in _achar("Rotas/" + id):
			var passante := Morador.criar(id)
			passante.rota = circuito.curve
			passante.percorrido = randf() * circuito.curve.get_baked_length()
			passante.position = circuito.curve.sample_baked(passante.percorrido)
			add_child(passante)
	_por_ponto("QuadroDeMissoes", "quadro")
	_por_ponto("Cama", "cama")


func _por_ponto(caminho: String, chave: String) -> void:
	for lugar: Node in _achar(caminho):
		var ponto := QuadroMissoes.new()
		ponto.chave = chave
		lugar.add_child(ponto)


func _achar(caminho: String) -> Array:
	return get_parent().get_children().map(func(irmao: Node) -> Node: return irmao.get_node_or_null(caminho)).filter(func(no: Node) -> bool: return no != null)
