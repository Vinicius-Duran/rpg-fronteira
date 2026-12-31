class_name Floresta
extends Node3D

## Tudo o que fica fora da muralha: limites, navegação dos monstros e vegetação.

const Z_PORTAO := Mundo.Z_PORTAO
const Z_FUNDO := Mundo.Z_FUNDO
const Z_CLAREIRA := Mundo.Z_CLAREIRA
const Z_FIM := Mundo.Z_FIM

@onready var _navegacao: NavigationRegion3D = $"../Navegacao"


func _ready() -> void:
	_montar_navegacao()
	for segmento in SEGMENTOS_INVISIVEIS:
		Mundo.muro_invisivel(self, segmento[0], segmento[1])
	_popular_vegetacao()


# --- Navegação (monstros nunca entram em Firstia; navmesh termina no portão) ---

func _montar_navegacao() -> void:
	var malha := NavigationMesh.new()
	var vertices := PackedVector3Array([
		Vector3(-8.0, 0.0, Z_PORTAO), Vector3(8.0, 0.0, Z_PORTAO),
		Vector3(8.0, 0.0, Z_FUNDO), Vector3(-8.0, 0.0, Z_FUNDO),
		Vector3(13.0, 0.0, Z_FUNDO + 5.0), Vector3(-13.0, 0.0, Z_FUNDO + 5.0),
		Vector3(13.0, 0.0, Z_CLAREIRA), Vector3(-13.0, 0.0, Z_CLAREIRA),
		Vector3(35.0, 0.0, Z_CLAREIRA + 5.0), Vector3(-35.0, 0.0, Z_CLAREIRA + 5.0),
		Vector3(35.0, 0.0, Z_FIM), Vector3(-35.0, 0.0, Z_FIM),
	])
	malha.vertices = vertices
	malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	malha.add_polygon(PackedInt32Array([3, 2, 4, 5]))
	malha.add_polygon(PackedInt32Array([5, 4, 6, 7]))
	malha.add_polygon(PackedInt32Array([7, 6, 8, 9]))
	malha.add_polygon(PackedInt32Array([9, 8, 10, 11]))
	_navegacao.navigation_mesh = malha


## Quatro trechos (RochaAlcancavel, BauTrilha, BauEscondido, BauVista/PlataformaVista) abrem um
## nicho real fora da trilha — a parede salta para fora, corre ao lado do ponto e volta, em vez de
## só alargar a faixa inteira — e cada nicho fica dentro do chão visual/colisão da própria região
## (ChaoBorda cobre ±13 m, ChaoFundo ±20 m: ver floresta.tscn), com folga para o raio do herói. Sem
## equivalente visual nenhum destes — só camada 2 (ver CAMADA_MURO_INVISIVEL).
const SEGMENTOS_INVISIVEIS := [
	# Borda (z 40-160): nicho da RochaAlcancavel (x=-10, z=110) à esquerda...
	[Vector2(-8.0, 40.0), Vector2(-8.0, 104.0)],
	[Vector2(-8.0, 104.0), Vector2(-13.0, 104.0)],
	[Vector2(-13.0, 104.0), Vector2(-13.0, 116.0)],
	[Vector2(-13.0, 116.0), Vector2(-8.0, 116.0)],
	[Vector2(-8.0, 116.0), Vector2(-8.0, 160.0)],
	# ...e nicho do BauTrilha (x=10, z=90) à direita.
	[Vector2(8.0, 40.0), Vector2(8.0, 84.0)],
	[Vector2(8.0, 84.0), Vector2(13.0, 84.0)],
	[Vector2(13.0, 84.0), Vector2(13.0, 96.0)],
	[Vector2(13.0, 96.0), Vector2(8.0, 96.0)],
	[Vector2(8.0, 96.0), Vector2(8.0, 160.0)],
	[Vector2(-8.0, 160.0), Vector2(-13.0, 160.0)],
	[Vector2(8.0, 160.0), Vector2(13.0, 160.0)],
	# Fundo (z 160-300): nicho do BauEscondido (x=-16, z=200) à esquerda...
	[Vector2(-13.0, 160.0), Vector2(-13.0, 196.0)],
	[Vector2(-13.0, 196.0), Vector2(-19.0, 196.0)],
	[Vector2(-19.0, 196.0), Vector2(-19.0, 204.0)],
	[Vector2(-19.0, 204.0), Vector2(-13.0, 204.0)],
	[Vector2(-13.0, 204.0), Vector2(-13.0, 300.0)],
	# ...e nicho do BauVista/PlataformaVista (x=17, z=260) à direita.
	[Vector2(13.0, 160.0), Vector2(13.0, 252.0)],
	[Vector2(13.0, 252.0), Vector2(19.5, 252.0)],
	[Vector2(19.5, 252.0), Vector2(19.5, 268.0)],
	[Vector2(19.5, 268.0), Vector2(13.0, 268.0)],
	[Vector2(13.0, 268.0), Vector2(13.0, 300.0)],
	[Vector2(-13.0, 300.0), Vector2(-35.0, 300.0)],
	[Vector2(13.0, 300.0), Vector2(35.0, 300.0)],
	[Vector2(-35.0, 300.0), Vector2(-35.0, 350.0)],
	[Vector2(35.0, 300.0), Vector2(35.0, 350.0)],
	[Vector2(-35.0, 350.0), Vector2(35.0, 350.0)],
]


# --- Vegetação (árvores, pedras e plantas em MultiMeshInstance3D, sem colisão) ---

const ESCALA_NATUREZA := 1.6
const TAMANHO_FAIXA_VEGETACAO := 50.0 # ver comentário em _popular_especies

# ponytail: densidade/área fixas aqui; se precisar de mais variedade, mover para dados/.
# Densidade medida na prática: a meta é "parecer floresta cheia nas imagens de referência" (ver
# .tarefas/11/imagens) sem derrubar a taxa de quadros com 8 monstros ativos — ver IMPLEMENTACAO.md,
# "Verificação", para o número medido mais recente.
const ESPECIES := {
	"CommonTree_1": 38, "CommonTree_3": 31, "CommonTree_5": 28,
	"Pine_2": 28, "Pine_4": 22, "TwistedTree_2": 16, "DeadTree_3": 11,
	"Rock_Medium_1": 22, "Rock_Medium_2": 16, "Rock_Medium_3": 16,
	"Bush_Common": 44, "Fern_1": 38, "Grass_Common_Tall": 56,
	"Flower_3_Group": 28, "Clover_1": 28, "Pebble_Round_1": 22,
}

# Segunda fileira, fora de qualquer parede/muralha (trilha, fundo e clareira) — só pano de fundo,
# nunca pisável, pensada para esconder o chão acabando no vazio quando se olha para o lado. Poucas
# espécies e baixa densidade: é parede de fundo, não precisa da mesma variedade da trilha.
const ESPECIES_EXTERNAS := {
	"CommonTree_1": 18, "Pine_2": 14, "Pine_4": 10, "Bush_Common": 14, "DeadTree_3": 8,
}

var _rng := RandomNumberGenerator.new()


func _popular_vegetacao() -> void:
	_rng.seed = 11
	_popular_especies(ESPECIES, _ponto_de_vegetacao)
	_popular_especies(ESPECIES_EXTERNAS, _ponto_de_vegetacao_externa)


## Monta um MultiMeshInstance3D por (espécie, faixa de 50 m em z): visibility_range_end mede a
## distância até o centro da AABB do nó inteiro, não de cada instância do MultiMesh — um nó
## cobrindo os ~250 m da floresta inteira teria o centro longe de quase qualquer ponto real da
## própria floresta (ex.: na ponta da clareira, de costas para o fundo, as árvores mais próximas
## sumiam, porque o centro da malha inteira ficava a 150+ m). Agrupar por faixa de z mantém a AABB
## de cada nó pequena, então a distância até o centro se aproxima da distância até as árvores de
## verdade.
func _popular_especies(especies: Dictionary, gerar_ponto: Callable) -> void:
	for especie in especies:
		var quantidade: int = especies[especie]
		var cena: PackedScene = load("res://modelos/natureza/%s.gltf" % especie)
		var modelo := cena.instantiate()
		var resultado := Mundo.primeira_malha(modelo)
		var malha: Mesh = resultado[0]
		var transform_malha: Transform3D = resultado[1]
		modelo.queue_free()
		if malha == null:
			continue
		var pontos_por_faixa: Dictionary = {}
		for i in quantidade:
			var ponto: Vector3 = gerar_ponto.call()
			var faixa: int = floori(ponto.z / TAMANHO_FAIXA_VEGETACAO)
			if not pontos_por_faixa.has(faixa):
				pontos_por_faixa[faixa] = []
			(pontos_por_faixa[faixa] as Array).append(ponto)
		for faixa in pontos_por_faixa:
			var pontos: Array = pontos_por_faixa[faixa]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = malha
			multi.instance_count = pontos.size()
			for i in pontos.size():
				var t := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, _rng.randf() * TAU), pontos[i])
				t = t.scaled_local(Vector3.ONE * ESCALA_NATUREZA) * transform_malha
				multi.set_instance_transform(i, t)
			var instancia := MultiMeshInstance3D.new()
			instancia.multimesh = multi
			# A neblina (ver ceu.gd, DISTANCIA_NEBLINA_FIM) já esconde tudo visualmente depois de
			# 65 m; alinhar o alcance de visibilidade a isso faz o motor parar de desenhar o que a
			# neblina já apaga.
			instancia.visibility_range_end = 70.0
			instancia.visibility_range_end_margin = 10.0
			instancia.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(instancia)


# Caixas aproximadas dos quatro recuos da muralha (ver SEGMENTOS_INVISIVEIS): a faixa normal de
# vegetação (_ponto_de_vegetacao) cobre justamente a largura que os recuos abrem para o baú/rocha
# fora da trilha — sem esta exclusão, uma árvore nascia bem em cima (ou na frente) de quem o recuo
# existe para liberar, como só ficou visível depois que o recuo passou a ser alcançável de verdade.
const RECUOS_VEGETACAO := [
	Rect2(8.0, 84.0, 5.0, 12.0), # BauTrilha
	Rect2(-13.0, 104.0, 5.0, 12.0), # RochaAlcancavel
	Rect2(-19.0, 196.0, 6.0, 8.0), # BauEscondido
	Rect2(13.0, 252.0, 6.5, 16.0), # BauVista/PlataformaVista
]

func _fora_dos_recuos(ponto: Vector3) -> bool:
	for caixa in RECUOS_VEGETACAO:
		if caixa.has_point(Vector2(ponto.x, ponto.z)):
			return false
	return true

func _ponto_de_vegetacao() -> Vector3:
	# Faixa a partir da borda da trilha até o limite de colisão, só na borda e no fundo — a malha
	# de navegação da clareira cobre o chão inteiro até a muralha (±35, sem faixa livre sobrando),
	# então qualquer árvore ali nasceria dentro da área jogável, sem colisão. A clareira fica vazia
	# de propósito, por dentro da muralha (ver "Decisões tomadas") — a fileira externa (ver
	# _ponto_de_vegetacao_externa) cobre a vista de fora dela.
	var ponto := Vector3.ZERO
	for tentativa in 20: # rejection sampling: mais barato que recortar a faixa em torno de cada recuo
		var z := _rng.randf_range(Z_PORTAO + 3.0, Z_CLAREIRA - 1.0)
		var largura_livre: float = 8.0 if z < Z_FUNDO else 13.0
		var limite: float = 12.0 if z < Z_FUNDO else 20.0
		var lado := 1.0 if _rng.randf() < 0.5 else -1.0
		var x := lado * _rng.randf_range(largura_livre, limite)
		ponto = Vector3(x, 0.0, z)
		if _fora_dos_recuos(ponto):
			break
	return ponto


## Fileira só decorativa, sempre fora de qualquer muro/muralha jogável (trilha, fundo e clareira
## juntos, num único passe) — por isso o limite interno muda com a região, mas nunca entra na área
## pisável.
func _ponto_de_vegetacao_externa() -> Vector3:
	var z := _rng.randf_range(Z_PORTAO + 3.0, Z_FIM - 1.0)
	var limite_interno: float
	if z < Z_FUNDO:
		limite_interno = 13.0 # além do nicho mais largo da borda (RochaAlcancavel/BauTrilha)
	elif z < Z_CLAREIRA:
		limite_interno = 20.0 # além do nicho mais largo do fundo (BauVista) e do chão visual
	else:
		limite_interno = 36.0 # além da muralha da clareira (±35)
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	var x := lado * _rng.randf_range(limite_interno, limite_interno + 25.0)
	return Vector3(x, 0.0, z)
