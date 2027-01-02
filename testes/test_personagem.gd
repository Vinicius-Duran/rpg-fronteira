extends RefCounted
func _todas() -> Array:
	var lista := []
	for c: String in Personagem.DADOS.classes:
		for s: String in Personagem.DADOS.classes[c].subclasses:
			for o: String in Personagem.DADOS.origens:
				for r: String in Personagem.DADOS.racas:
					lista.append({"nome": "Teste", "raca": r, "classe": c, "subclasse": s, "origem": o})
	return lista
func test_heroi_antigo_nao_muda() -> bool:
	return Personagem.atributos({}) == {"vida": 1.0, "energia": 1.0, "folego": 1.0, "dano": 1.0, "velocidade": 1.0, "defesa": 1.0, "sorte": 0.0, "habilidade": 1.0} and Personagem.arma({}) == "espada"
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
	a.personagem.aparencia = AparenciaHeroi.completa(a.personagem) # o save guarda a aparência inteira, com o corpo
	return b.personagem == a.personagem and b.personagem.aparencia.cabelo == "#2b2320" and b.personagem.aparencia.corpo == "homem" and b.descobertos == a.descobertos and estragado.personagem == {}
func test_ha_dez_classes_com_duas_subclasses() -> bool:
	return Personagem.DADOS.classes.size() >= 10 and Personagem.DADOS.classes.values().all(func(c: Dictionary) -> bool: return c.subclasses.size() >= 2)
func _nova() -> Partida:
	var habilidades: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json"))
	return Partida.new(habilidades, [])
func test_pontos_livres_por_nivel_e_raca() -> bool:
	var p := _nova()
	var antiga := p.pontos_atributo_livres()
	p.progressao.nivel = 3
	var antiga_3 := p.pontos_atributo_livres()
	p.personagem = {"nome": "Ana", "raca": "humano", "classe": "mago", "subclasse": "sabio", "origem": "andarilho"}
	var humano := p.pontos_atributo_livres()
	p.personagem.raca = "elfo"
	return antiga == 0 and antiga_3 == 10 and humano == 25 and p.pontos_atributo_livres() == 20
func test_gastar_respeita_saldo_e_maximo() -> bool:
	var p := _nova()
	p.progressao.nivel = 10
	return p.gastar_ponto("forca", 30) and not p.gastar_ponto("forca") and not p.gastar_ponto("vida", 16) \
		and not p.gastar_ponto("nenhum") and not p.gastar_ponto("vida", -1) and p.pontos_atributo_livres() == 15
func test_atributo_da_arma_vale_mais_no_dano() -> bool:
	var mago := {"nome": "Ana", "classe": "mago", "subclasse": "sabio", "origem": "andarilho"}
	return Personagem.atributos({}, {"forca": 10}).dano > Personagem.atributos({}, {"destreza": 10}).dano \
		and Personagem.atributos(mago, {"tecnica": 10}).dano > Personagem.atributos(mago, {"forca": 10}).dano
func test_nenhuma_distribuicao_estoura_o_limite() -> bool:
	for p: Dictionary in _todas():
		for a: String in Personagem.DADOS.pontos.atributos:
			for b: String in Personagem.DADOS.pontos.atributos:
				if a == b:
					continue
				var t := Personagem.atributos(p, {a: 30, b: 25})
				if t.velocidade > 1.35 or t.sorte > 0.4 or t.dano * t.vida * t.defesa > 2.45:
					print(p, a, b, t)
					return false
	return true
func test_pontos_no_save_e_save_adulterado() -> bool:
	var a := _nova()
	a.progressao.nivel = 2
	a.gastar_ponto("vitalidade", 4)
	var b := _nova()
	b.importar(JSON.parse_string(JSON.stringify(a.exportar())))
	var c := _nova()
	c.importar({"nivel": 1, "pontos": {"forca": 999, "nada": 1}})
	return b.pontos == {"vitalidade": 4} and c.pontos == {}
