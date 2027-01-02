class_name Armadura
extends RefCounted
## Armadura no corpo: quatro lugares, cada um com uma peça de dados/armaduras.json. As malhas vêm de
## ferramentas/armaduras/gerar.py, uma por corpo, com os pesos do esqueleto dele: dobram e alargam junto.
## O que a peça cobre da roupa, da pele e do cabelo sai do desenho, para nada furar em movimento.

const PASTA := "res://modelos/armaduras/"
const LUGARES: Array[String] = ["cabeca", "tronco", "bracos", "pernas"]
const INTEIRA := &"malha_inteira"
const OSSO_CABECA := "J_Bip_C_Head"
const ESCONDIDA := &"sob_a_armadura"
const CONTORNO := 0.006
## Abertura do rosto em qualquer elmo, a partir do osso da cabeça.
const MEIA_ABERTURA := 0.095
const QUEIXO := -0.01
const RECORTES_GUARDADOS := 40

static var DADOS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/armaduras.json"))
static var _recortes: Dictionary = {} # malha e peças -> a malha sem o que elas cobrem
static var _guardados: Dictionary = {} # modelos e texturas usados: soltos, sairiam da memória a cada troca


static func vazia() -> Dictionary:
	return {"cabeca": "", "tronco": "", "bracos": "", "pernas": "", "esconder_elmo": false}


## Dados de uma peça. Vazio se o id não existe.
static func peca(id: String) -> Dictionary:
	return DADOS.pecas.get(id, {})


## O que a mochila e a loja mostram: a soma dos pontos das peças.
static func pontos(equipadas: Dictionary) -> int:
	return _somar(equipadas, "defesa")


## Multiplicador a partir de 1,0, que multiplica com `Partida.atributos().defesa`.
static func defesa(equipadas: Dictionary) -> float:
	return 1.0 + pontos(equipadas) / float(DADOS.base_da_defesa)


static func _somar(equipadas: Dictionary, campo: String) -> int:
	var total := 0
	for lugar in LUGARES:
		total += int(peca(equipadas.get(lugar, "")).get(campo, 0))
	return total


## Parte do golpe que passa pelo corpo (`Partida.atributos().defesa`) e pela armadura: 1,0 é ele inteiro.
static func recebido(equipadas: Dictionary, do_corpo: float = 1.0) -> float:
	return 1.0 / (do_corpo * defesa(equipadas))


## Dano que o golpe tira da vida. Nada zera um golpe.
static func reduzir(dano: int, equipadas: Dictionary, do_corpo: float = 1.0) -> int:
	return maxi(roundi(dano * recebido(equipadas, do_corpo)), mini(dano, 1))


## Quanto da velocidade sobra com o peso do que se veste.
static func velocidade(equipadas: Dictionary) -> float:
	return 1.0 - _somar(equipadas, "peso") / 100.0


## Veste o modelo. Pode ser chamada de novo a cada troca: começa devolvendo tudo ao que era. Vem sempre
## depois de AparenciaHeroi.vestir, que troca a roupa e o cabelo que aqui se escondem.
static func vestir(modelo: Node3D, personagem: Dictionary, equipadas: Dictionary) -> void:
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if malha.has_meta("armadura"):
			malha.get_parent().remove_child(malha)
			Aparencia.descartar(malha)
		elif malha.has_meta(INTEIRA):
			malha.mesh = malha.get_meta(INTEIRA)
			malha.remove_meta(INTEIRA)
		if malha.has_meta(ESCONDIDA):
			malha.visible = true
			malha.remove_meta(ESCONDIDA)
	var vestidas: Array[String] = []
	for lugar in LUGARES:
		var id: String = equipadas.get(lugar, "")
		if peca(id).is_empty() or (lugar == "cabeca" and equipadas.get("esconder_elmo", false)):
			continue
		vestidas.append(id)
	if vestidas.is_empty():
		return
	var corpo := corpo_de(personagem)
	var somem := _somem(vestidas)
	var volumes := {}
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if not malha.visible or not malha.mesh is ArrayMesh:
			continue
		if _traco(malha, esqueleto) in somem:
			malha.set_meta(ESCONDIDA, true)
			malha.visible = false
			continue
		if "adorno" in somem and malha.has_meta(AparenciaHeroi.SEM_CORTE):
			malha.set_meta(INTEIRA, malha.mesh) # o corte era para o adorno, que sai
			malha.mesh = malha.get_meta(AparenciaHeroi.SEM_CORTE)
		if malha.name == "pele" and malha.skin:
			volumes = _volumes(malha.skin)
		_esconder(malha, esqueleto, vestidas)
	for id in vestidas:
		var dados := peca(id)
		var caminho := PASTA + "%s_%s.glb" % [dados.conjunto, corpo]
		var cena: Node3D = _guardado(caminho).instantiate()
		var malha: MeshInstance3D = cena.find_child(dados.lugar, true, false)
		malha.owner = null
		malha.get_parent().remove_child(malha)
		cena.free()
		malha.set_meta("armadura", id)
		esqueleto.add_child(malha)
		malha.skeleton = NodePath("..")
		malha.skin = _com_volume(_ligar(malha.skin, esqueleto), volumes)
		var pano: String = DADOS.conjuntos[dados.conjunto].get("pano", {}).get(dados.lugar, "")
		if pano:
			malha.set_meta(Panos.VALE_POR, pano)
		malha.transform = Transform3D.IDENTITY
		Aparencia.aplicar(malha, _guardado(PASTA + "%s_%s.png" % [dados.conjunto, dados.lugar]))
		if dados.lugar in ["cabeca", "tronco"]: # penacho, casaco e capa
			AparenciaHeroi.deitar_no_chao(malha)
		var material: ShaderMaterial = malha.get_surface_override_material(0)
		material.next_pass.set_shader_parameter("espessura_contorno", CONTORNO)


## O corpo escolhido na criação. Medir o esqueleto não serve: peso e músculos mudam os ombros.
static func corpo_de(personagem: Dictionary) -> String:
	return "mulher" if str(personagem.get("aparencia", {}).get("corpo", "")) == "mulher" else "homem"


static func _guardado(caminho: String) -> Resource:
	if not _guardados.has(caminho):
		_guardados[caminho] = load(caminho)
	return _guardados[caminho]


## Quanto o corpo engrossou em cada osso: AparenciaHeroi põe peso e músculos na ligação da pele com o osso.
static func _volumes(pele: Skin) -> Dictionary:
	var v := {}
	for i in pele.get_bind_count():
		v[pele.get_bind_name(i)] = pele.get_bind_pose(i).basis.get_scale()
	return v


## Casaco e capa compridos usam os ossos de pano, que só o herói criado tem: no da 0.2.0 eles vão com a perna.
static func _ligar(pele: Skin, esqueleto: Skeleton3D) -> Skin:
	if esqueleto.find_bone("J_Bip_L_PanoAtras") >= 0:
		return pele
	var nova: Skin = pele.duplicate()
	for i in nova.get_bind_count():
		var nome := String(nova.get_bind_name(i))
		if "_Pano" in nome:
			nova.set_bind_name(i, nome.left(8) + ("LowerLeg" if nome.ends_with("2") else "UpperLeg"))
	return nova


static func _com_volume(pele: Skin, volumes: Dictionary) -> Skin:
	if volumes.is_empty():
		return pele
	var nova: Skin = pele.duplicate()
	for i in nova.get_bind_count():
		var escala: Vector3 = volumes.get(nova.get_bind_name(i), Vector3.ONE)
		nova.set_bind_pose(i, Transform3D(Basis.from_scale(escala), Vector3.ZERO) * pele.get_bind_pose(i))
	return nova


# --- Loja e mochila ---
# A peça comprada mora em `Inventario.itens`, uma de cada. O que está no corpo, em `Partida.armaduras`.

static func nivel(id: String) -> int:
	return int(DADOS.conjuntos[peca(id).conjunto].nivel)


static func tem(id: String) -> bool:
	return Jogo.partida.inventario.itens.get(id, 0) > 0


## Como em `Loja`: a chave do texto de recusa, ou "" se dá para comprar.
static func motivo_compra(id: String) -> String:
	if tem(id):
		return "ja_tem"
	if Jogo.partida.progressao.nivel < nivel(id):
		return "nivel_baixo"
	return "" if Jogo.partida.inventario.ouro >= int(peca(id).preco) else "sem_ouro"


## A peça nova já sai vestida se o lugar dela está vazio.
static func comprar(id: String) -> bool:
	if motivo_compra(id) != "":
		return false
	Jogo.partida.inventario.gastar(int(peca(id).preco))
	Jogo.partida.inventario.itens[id] = 1
	if Jogo.partida.armaduras[peca(id).lugar] == "":
		Jogo.partida.armaduras[peca(id).lugar] = id
	Loja._concluir()
	return true


## Veste a peça, ou tira se é ela que está no corpo.
static func alternar(id: String) -> void:
	if peca(id).is_empty() or not tem(id):
		return
	var lugar: String = peca(id).lugar
	Jogo.partida.armaduras[lugar] = "" if Jogo.partida.armaduras[lugar] == id else id
	Loja._concluir()


static func alternar_elmo() -> void:
	Jogo.partida.armaduras.esconder_elmo = not Jogo.partida.armaduras.esconder_elmo
	Loja._concluir()


## O que veio do save, sem peça que não existe, está no lugar errado ou não é do jogador.
static func ler(salvo: Variant, itens: Dictionary) -> Dictionary:
	var lido := vazia()
	if not salvo is Dictionary:
		return lido
	for lugar in LUGARES:
		var id := str(salvo.get(lugar, ""))
		if peca(id).get("lugar", "") == lugar and itens.get(id, 0) > 0:
			lido[lugar] = id
	var esconder: Variant = salvo.get("esconder_elmo")
	lido.esconder_elmo = esconder is bool and esconder
	return lido


# --- O que a peça cobre ---

## Traços da raça e pelos que a peça não comporta: somem inteiros enquanto ela aparece.
static func _somem(vestidas: Array[String]) -> Array:
	var nomes := []
	for id in vestidas:
		nomes.append_array(DADOS.conjuntos[peca(id).conjunto].get("some", {}).get(peca(id).lugar, []))
		if peca(id).lugar == "cabeca":
			nomes.append("adorno") # chapéu, capuz, tiara ou máscara: nenhum elmo os comporta
	return nomes


## "orelhas", "chifres", "cauda", "barba" ou "adorno", ou o começo do nome da malha.
static func _traco(malha: MeshInstance3D, esqueleto: Skeleton3D) -> String:
	var no: Node = malha
	while no != esqueleto:
		if String(no.name).begins_with("barba"):
			return "barba"
		if no.is_in_group("adorno"):
			return "adorno"
		no = no.get_parent()
	return String(malha.name).get_slice("_", 0)


static func _esconder(malha: MeshInstance3D, esqueleto: Skeleton3D, vestidas: Array[String]) -> void:
	# O caminho, e não o número: a mesma roupa carregada de novo é outro objeto.
	var caminho := malha.mesh.resource_path
	var chave := "%s %s" % [caminho if caminho else str(malha.mesh.get_instance_id()), " ".join(vestidas)]
	var recorte: Mesh = _recortes[chave] if _recortes.has(chave) else _recortar(malha, esqueleto, vestidas)
	_recortes.erase(chave) # volta para o fim da fila: sai primeiro o que há mais tempo não se usa
	_recortes[chave] = recorte
	if _recortes.size() > RECORTES_GUARDADOS:
		_recortes.erase(_recortes.keys()[0])
	if recorte != malha.mesh:
		if not malha.has_meta(INTEIRA):
			malha.set_meta(INTEIRA, malha.mesh)
		malha.mesh = recorte


## Trechos de osso cobertos pelas peças vestidas: osso -> [de, até], em fração do comprimento dele.
static func _cobertura(vestidas: Array[String]) -> Dictionary:
	var total := {}
	for id in vestidas:
		var trechos: Dictionary = DADOS.cobre[peca(id).lugar]
		for osso: String in trechos:
			for lado: String in (["L", "R"] if "*" in osso else [""]):
				var nome := osso.replace("*", lado)
				var t: Array = trechos[osso]
				var antes: Array = total.get(nome, t)
				total[nome] = [minf(antes[0], t[0]), maxf(antes[1], t[1])]
	return total


static func _recortar(malha: MeshInstance3D, esqueleto: Skeleton3D, vestidas: Array[String]) -> Mesh:
	var original: ArrayMesh = malha.mesh
	var elmo := {}
	for id in vestidas:
		if peca(id).lugar == "cabeca":
			elmo = DADOS.conjuntos[peca(id).conjunto].elmo
	var cobertura := _cobertura(vestidas)
	var regras := _regras(malha, esqueleto, cobertura)
	# A barra da blusa desce do quadril, mas é do tronco: sai inteira com ele, e a peça das pernas não a corta.
	var da_blusa := cobertura.duplicate()
	for osso in ["J_Bip_C_Hips", "J_Bip_L_UpperLeg", "J_Bip_R_UpperLeg"]:
		if cobertura.has("J_Bip_C_UpperChest"):
			da_blusa[osso] = [0, 1]
		else:
			da_blusa.erase(osso)
	var regras_da_blusa := _regras(malha, esqueleto, da_blusa)
	var parte := String(malha.name).get_slice("_", 0)
	var barba := _traco(malha, esqueleto) == "barba"
	# Capa, cachecol e ombreira ficam por baixo do tronco; o rosto, por baixo do elmo fechado.
	var tudo: bool = (parte == "extra" and cobertura.has("J_Bip_C_UpperChest")) \
		or (parte in ["rosto", "Face"] and not elmo.is_empty() and float(elmo.testa) < -1.0)
	# Sem esqueleto próprio é coisa presa num osso. Na cabeça é penteado, e o elmo mexe nele; na mão, é arma.
	var ate_cabeca := Transform3D.IDENTITY
	var centro := esqueleto.get_bone_global_rest(esqueleto.find_bone(OSSO_CABECA)).origin
	if malha.skin: # o cabelo do modelo está na altura do corpo de homem, qualquer que seja o escolhido
		for i in malha.skin.get_bind_count():
			if malha.skin.get_bind_name(i) == OSSO_CABECA:
				centro = malha.skin.get_bind_pose(i).affine_inverse().origin
	else:
		var no: Node = malha
		while no != esqueleto:
			if no is BoneAttachment3D:
				if no.bone_name != OSSO_CABECA:
					return original
				ate_cabeca = Transform3D(Basis.IDENTITY, centro) * ate_cabeca
				break
			ate_cabeca = (no as Node3D).transform * ate_cabeca
			no = no.get_parent()
	var nova := ArrayMesh.new()
	var mudou := false
	for s in original.get_surface_count():
		var dados := original.surface_get_arrays(s)
		var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
		var nome := original.surface_get_material(s).resource_name.to_lower() if original.surface_get_material(s) else ""
		var coberto := PackedByteArray()
		coberto.resize(pontos.size())
		if tudo:
			coberto.fill(1)
		elif parte in ["rosto", "Face"]:
			pass
		elif malha.skin == null or "hair" in nome or "cabelo" in nome:
			if not elmo.is_empty():
				for v in pontos.size():
					coberto[v] = int(_no_elmo(ate_cabeca * pontos[v] - centro, elmo, barba))
		elif not regras.is_empty():
			_cobrir(coberto, pontos, dados[Mesh.ARRAY_BONES], dados[Mesh.ARRAY_WEIGHTS], regras_da_blusa if "tops" in nome or nome == "roupa" or parte == "cima" else regras)
		var indices: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
		var ficam := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			if coberto[indices[i]] + coberto[indices[i + 1]] + coberto[indices[i + 2]] < 3:
				ficam.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if ficam.size() < indices.size():
			mudou = true
			if ficam.is_empty(): # a superfície precisa existir: os materiais vão pelo número dela
				ficam = PackedInt32Array([0, 0, 0])
			dados[Mesh.ARRAY_INDEX] = ficam
		var formato := original.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados, [], {}, formato)
		nova.surface_set_material(s, original.surface_get_material(s))
	return nova if mudou else original


## Para cada osso da pele: [início, direção ao longo do osso, de, até] do trecho coberto, ou nulo.
static func _regras(malha: MeshInstance3D, esqueleto: Skeleton3D, cobertura: Dictionary) -> Array:
	if malha.skin == null:
		return []
	var regras := []
	# O lugar do osso vem da ligação da malha: o repouso do esqueleto muda com o corpo escolhido.
	var lugar := {}
	for i in malha.skin.get_bind_count():
		lugar[String(malha.skin.get_bind_name(i))] = malha.skin.get_bind_pose(i).affine_inverse().origin
	for i in malha.skin.get_bind_count():
		var osso := esqueleto.find_bone(malha.skin.get_bind_name(i)) if malha.skin.get_bind_name(i) != &"" else malha.skin.get_bind_bone(i)
		# Osso de saia, busto ou manga vale pelo osso do corpo em que está preso.
		while osso >= 0 and not esqueleto.get_bone_name(osso).begins_with("J_Bip"):
			osso = esqueleto.get_bone_parent(osso)
		if osso >= 0 and "_Pano" in esqueleto.get_bone_name(osso): # o pano da saia vale pela coxa (atores/panos.gd)
			osso = esqueleto.find_bone(esqueleto.get_bone_name(osso).left(8) + "UpperLeg")
		var nome := _sem_dedo(esqueleto.get_bone_name(osso)) if osso >= 0 else ""
		if not cobertura.has(nome):
			regras.append(null)
			continue
		var inicio: Vector3 = lugar.get(esqueleto.get_bone_name(osso), esqueleto.get_bone_global_rest(osso).origin)
		var eixo := Vector3.ZERO
		for filho in esqueleto.get_bone_children(osso):
			if esqueleto.get_bone_name(filho).begins_with("J_Bip"):
				eixo = lugar.get(esqueleto.get_bone_name(filho), esqueleto.get_bone_global_rest(filho).origin) - inicio
				break
		var trecho: Array = cobertura[nome]
		# Trecho que vai até a ponta cobre também o que passa dela.
		regras.append([inicio, eixo / maxf(eixo.length_squared(), 1e-6), -INF if trecho[0] <= 0.0 else trecho[0], INF if trecho[1] >= 1.0 else trecho[1]])
	return regras


## Os dedos contam como a mão.
static func _sem_dedo(nome: String) -> String:
	for dedo in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		if dedo in nome:
			return nome.left(8) + "Hand"
	return nome.trim_suffix("_end")


static func _cobrir(coberto: PackedByteArray, pontos: PackedVector3Array, ossos: PackedInt32Array, pesos: PackedFloat32Array, regras: Array) -> void:
	var por_ponto := ossos.size() / pontos.size()
	for v in pontos.size():
		var maior := 0
		for k in range(1, por_ponto):
			if pesos[v * por_ponto + k] > pesos[v * por_ponto + maior]:
				maior = k
		var regra: Variant = regras[ossos[v * por_ponto + maior]]
		if regra == null:
			continue
		var t: float = (pontos[v] - regra[0]).dot(regra[1])
		coberto[v] = int(t >= regra[2] and t <= regra[3])


## `p` a partir do osso da cabeça. Com a cabeça coberta, do cabelo só fica o que se vê pela abertura do
## rosto: a franja e as mechas da testa ao queixo. O resto, solto ou preso, está dentro do elmo. A barba
## que o elmo comporta perde só a costeleta: do queixo para baixo ela cai por fora.
static func _no_elmo(p: Vector3, elmo: Dictionary, barba: bool) -> bool:
	var na_abertura := absf(rad_to_deg(atan2(p.x, -p.z))) < float(elmo.abre) and absf(p.x) < MEIA_ABERTURA
	if p.y < QUEIXO:
		return not barba
	return not na_abertura or p.y > float(elmo.testa)
