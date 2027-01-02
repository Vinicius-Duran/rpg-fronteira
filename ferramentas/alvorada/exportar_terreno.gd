extends Node
## Tira da Floresta da Alvorada, já assada, o que o mapa dela desenha.
## godot --headless --path . ferramentas/alvorada/exportar_terreno.tscn -- <saida.json>
## Depois: python ferramentas/mapa/pintar_alvorada.py <saida.json>

const Vale := preload("res://ferramentas/alvorada/relevo.gd")


func _ready() -> void:
	var vale := Vale.new()
	vale.calcular()
	var plantas := []
	var cenario: Node = load("res://mundo/regioes/alvorada/cenario.scn").instantiate()
	for lote: MultiMeshInstance3D in cenario.get_node("Vegetacao").get_children():
		var especie: String = lote.get_meta("especie")
		if not (especie.contains("Tree") or especie.contains("Pine") or especie.begins_with("Rock") or especie.begins_with("Bush")):
			continue
		for i in lote.multimesh.instance_count:
			var t := lote.transform * lote.multimesh.get_instance_transform(i)
			plantas.append([especie, snappedf(t.origin.x, 0.1), snappedf(t.origin.z, 0.1), snappedf(t.basis.get_scale().x, 0.01)])
	cenario.free()
	var arquivo := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({
		"alturas": Array(vale.alturas), "caminho": Array(vale.d_caminho), "agua": Array(vale.d_agua), "limite": Array(vale.d_limite),
		"cidade": Array(vale.d_cidade), "plantas": plantas,
	}))
	print("plantas: ", plantas.size())
	get_tree().quit()
