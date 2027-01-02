extends Regiao
## Região mínima para provar a passagem: um tabuleiro de 80 por 160 m com um morro e uma cidade no fim.
## Só existe para os testes: `registrar` a põe no jogo, `retirar` a tira.

const MAPA := {
	"nome": "Região de teste", "imagem": "firstia",
	"no_continente": {"liga": ["firstia", "secondil"], "de": [0, 0.5], "ate": [160, 0.85]},
	"oeste_em_z": 200, "norte_em_x": -75, "metros": [240, 150],
	"zonas": [
		{"id": "campo_teste", "de": -40, "ate": 100, "pos": [0, 40], "texto": ""},
		{"id": "vila_teste", "de": 100, "ate": 300, "pos": [0, 130], "texto": ""},
	],
	"marcos": [], "missoes": {},
}


static func registrar() -> void:
	Regiao.cenas["teste"] = "res://testes/regiao_teste.tscn"
	TelaMapa.DADOS.mapas["teste"] = MAPA
	Conversa.TEXTOS.regioes["campo_teste"] = ["Campo de teste", "Só para os testes"]
	Conversa.TEXTOS.regioes["vila_teste"] = ["Vila de teste", "Só para os testes"]


static func retirar() -> void:
	Regiao.cenas.erase("teste")
	TelaMapa.DADOS.mapas.erase("teste")
	Conversa.TEXTOS.regioes.erase("campo_teste")
	Conversa.TEXTOS.regioes.erase("vila_teste")


func _enter_tree() -> void:
	var imagem := Image.create_empty(41, 81, false, Image.FORMAT_RF)
	for j in 81:
		for i in 41:
			imagem.set_pixel(i, j, Color(4.0 * (1.0 - smoothstep(0.0, 20.0, Vector2(i * 2.0 - 40.0, j * 2.0 - 60.0).length())), 0, 0))
	terreno = Terreno.criar(imagem, Vector2(-40, 0), 2.0)
	_montar_chao()
	super()


func profundidade(ponto: Vector3) -> float:
	return 1.0 - smoothstep(20.0, 60.0, ponto.z)


func superficie(ponto: Vector3) -> String:
	return "pedra" if ponto.z > 100.0 else "terra"


func _montar_chao() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 81:
		for i in 41:
			s.add_vertex(Vector3(i * 2.0 - 40.0, terreno.alturas[j * 41 + i], j * 2.0))
	for j in 80:
		for i in 40:
			var a := j * 41 + i
			for indice in [a, a + 1, a + 41, a + 1, a + 42, a + 41]:
				s.add_index(indice)
	s.generate_normals()
	var malha := MeshInstance3D.new()
	malha.mesh = s.commit()
	var cor := StandardMaterial3D.new()
	cor.albedo_color = Color(0.45, 0.5, 0.3)
	malha.material_override = cor
	malha.create_trimesh_collision()
	add_child(malha)
