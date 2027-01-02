extends RefCounted
# O mergulho contra um grupo de goblins. A cena e o robô são os de test_dano_das_armas.gd.

## Uma luta da espada rende de menos da metade a um quinto acima da média: ela joga o grupo longe e o
## mergulho seguinte pode cair no vazio. Com três lutas o teto estourava em 3% das vezes; com doze, em
## menos de 0,01%.
const LUTAS := 12

var _base: RefCounted = load("res://testes/test_dano_das_armas.gd").new()

func _terminar() -> void:
	_base._correr(1)
	Engine.max_physics_steps_per_frame = 8

## O mesmo teto do grupo parado com os goblins lutando: andam, cercam, batem e são jogados longe.
func test_mergulhos_seguidos_contra_grupo_vivo() -> bool:
	var ok := true
	for quantos: int in [3, 5]:
		var media := {}
		for arma: String in ["espada", "machado"]:
			media[arma] = 0.0
			for luta in LUTAS:
				seed(luta + 7)
				await _base._preparar(arma, range(quantos).map(func(i: int) -> float: return (i - quantos / 2) * 30.0), 1.8, true)
				media[arma] += await _base._medir_mergulho(-2.0) / LUTAS
				await _base._destruir()
		print("  %d goblins vivos, mergulhos seguidos: machado %.1f, espada %.1f, %.2f" % [quantos, media.machado, media.espada, media.machado / media.espada])
		if media.machado > media.espada * _base.TETO_EM_GRUPO or media.espada == 0.0:
			print("  falhou")
			ok = false
	_terminar()
	return ok

## A espada longa alcança mais longe; se não empurrasse mais longe também, pegaria de novo, mergulho
## após mergulho, o grupo que a espada já perdeu. Quanto cada uma joga além do próprio alcance:
func test_espada_longa_joga_o_grupo_para_fora_do_proprio_alcance() -> bool:
	var sobra := {}
	for arma: String in ["espada", "espada_longa"]:
		await _base._preparar(arma, [0.0, 72.0, 144.0, 216.0, 288.0], 1.8)
		var heroi: Jogador = _base._jogador
		heroi.invulneravel = true
		heroi.teletransportar(Vector3(0.0, 0.0, 2.0))
		for goblin: Monstro in _base._alvos: # empurrado, mas sem andar de volta
			goblin._dados = goblin._dados.duplicate()
			goblin._dados["velocidade"] = 0.0
			goblin.set_physics_process(true)
		await _base._tique(3)
		heroi.pular()
		await _base._tique(18)
		heroi.atacar("pesado")
		await _base._tique(90)
		var longe: float = _base._alvos.map(func(goblin: Monstro) -> float: return goblin.global_position.distance_to(heroi.global_position)).max()
		sobra[arma] = longe - float(heroi._golpes.mergulho.alcance)
		await _base._destruir()
	_terminar()
	print("  além do alcance: espada %.2f m, espada longa %.2f m" % [sobra.espada, sobra.espada_longa])
	return sobra.espada > 0.0 and sobra.espada_longa >= sobra.espada
