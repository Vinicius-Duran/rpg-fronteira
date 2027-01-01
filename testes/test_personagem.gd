extends RefCounted
func _todas() -> Array:
	var lista := []
	for c: String in Personagem.DADOS.classes:
		for s: String in Personagem.DADOS.classes[c].subclasses:
			for o: String in Personagem.DADOS.origens:
				lista.append({"nome": "Teste", "classe": c, "subclasse": s, "origem": o})
	return lista
func test_heroi_antigo_nao_muda() -> bool:
	return Personagem.atributos({}) == {"vida": 1.0, "energia": 1.0, "folego": 1.0, "dano": 1.0, "velocidade": 1.0, "defesa": 1.0, "sorte": 0.0} and Personagem.arma({}) == "espada"
func test_toda_combinacao_tem_forca_e_fraqueza_dentro_do_limite() -> bool:
	for p: Dictionary in _todas():
		var a := Personagem.atributos(p)
		var valores := a.values().slice(0, 6)
		var resistencia: float = a.vida * a.defesa
		if not Personagem.valido(p) or valores.min() >= 1.0 or (valores.max() <= 1.0 and a.sorte <= 0.0) or a.sorte > 0.3 or a.dano * resistencia < 0.7 or a.dano * resistencia > 1.7:
			print(p, a, a.dano * resistencia)
			return false
	return true
func test_arma_tem_que_combinar_com_a_subclasse() -> bool:
	var p := {"nome": "Ana", "classe": "mago", "subclasse": "sabio", "origem": "andarilho", "arma": "espada"}
	var errada := Personagem.valido(p)
	p.arma = "cajado"
	return not errada and Personagem.valido(p)
func test_cada_arma_tem_quem_comece_com_ela() -> bool:
	var usadas := {}
	for p: Dictionary in _todas():
		for a: String in Personagem.armas(p):
			usadas[a] = true
	return usadas.size() == Personagem.DADOS.armas.size() and Personagem.DADOS.armas.has_all(usadas.keys())
func test_personagem_vai_e_volta_no_save() -> bool:
	var habilidades: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json"))
	var a := Partida.new(habilidades, [])
	a.personagem = {"nome": "Ana", "classe": "mago", "subclasse": "sabio", "origem": "andarilho", "arma": "cajado", "aparencia": {"cabelo": "#2b2320"}}
	a.descobertos = ["firstia", "campos"]
	var b := Partida.new(habilidades, [])
	b.importar(JSON.parse_string(JSON.stringify(a.exportar())))
	var estragado := Partida.new(habilidades, [])
	estragado.importar({"nivel": 2, "personagem": {"nome": "X", "classe": "nenhuma"}})
	return b.personagem == a.personagem and b.descobertos == a.descobertos and estragado.personagem == {}
func test_ha_dez_classes_com_duas_subclasses() -> bool:
	return Personagem.DADOS.classes.size() >= 10 and Personagem.DADOS.classes.values().all(func(c: Dictionary) -> bool: return c.subclasses.size() >= 2)
