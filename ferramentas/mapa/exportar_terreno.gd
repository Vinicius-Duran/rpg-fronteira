extends Node
## Tira do terreno já assado o que o mapa da região desenha: alturas, caminhos, água e plantas.
## godot --headless --path . ferramentas/mapa/exportar_terreno.tscn -- <saida.json>
## Depois: python ferramentas/mapa/pintar_regiao.py <saida.json>

const Relevo := preload("res://ferramentas/mundo/relevo.gd")
const TRILHA_DE_LYCAON := 5


func _ready() -> void:
	var relevo := Relevo.new()
	# O covil não aparece no mapa: sai a trilha até ele, e as alturas são as de antes de nivelar a área.
	relevo._caminhos.remove_at(TRILHA_DE_LYCAON)
	relevo.calcular()
	for k in relevo.d_caminho.size(): # a saída para Alvorada se desenha como mais uma trilha
		relevo.d_caminho[k] = minf(relevo.d_caminho[k], relevo.d_desfiladeiro[k])
	var plantas := []
	var cenario: Node = load("res://mundo/terreno/cenario.scn").instantiate()
	for lote: MultiMeshInstance3D in cenario.get_node("Vegetacao").get_children():
		var especie: String = lote.get_meta("especie")
		if not (especie.contains("Tree") or especie.contains("Pine") or especie.begins_with("Rock") or especie.begins_with("Bush")):
			continue
		for i in lote.multimesh.instance_count:
			var t := lote.transform * lote.multimesh.get_instance_transform(i)
			plantas.append([especie, snappedf(t.origin.x, 0.1), snappedf(t.origin.z, 0.1), snappedf(t.basis.get_scale().x, 0.01)])
	cenario.free()
	var riacho := []
	for p: Vector2 in relevo.riacho()[0]:
		riacho.append([p.x, p.y])
	var arquivo := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({
		"alturas": Array(relevo.alturas_do_sorteio), "caminho": Array(relevo.d_caminho), "agua": Array(relevo.d_agua),
		"limite": Array(relevo.d_limite), "riacho": riacho, "plantas": plantas,
		"lycaon": [Relevo.LYCAON.x, Relevo.LYCAON.y], "lago": [Relevo.LAGO.x, Relevo.LAGO.y, Relevo.RAIO_LAGO.x, Relevo.RAIO_LAGO.y],
	}))
	print("plantas: ", plantas.size())
	get_tree().quit()
