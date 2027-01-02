class_name AparenciaHeroi
extends RefCounted
## Veste um modelo do herói com a aparência criada pelo jogador: corpo, rosto, cabelo, traços da raça e
## roupa peça por peça. Aparência vazia é o herói das partidas antigas, como o modelo veio. Pode ser
## chamada de novo no mesmo modelo; a criação de personagem faz isso a cada escolha.
## Tudo usa o esqueleto do herói: o corpo de mulher só muda o lugar de repouso dos ossos, e peso e
## músculos entram na pele das malhas. Cápsula, alcance e animações são iguais para todos.

const MODELO := "res://modelos/personagens/heroi.glb"
const PASTA := "res://modelos/personagens/aparencia/"
const MORADORES := "res://modelos/moradores/"
const LUGARES := ["cima", "baixo", "calcado", "maos", "extra"]
const OSSOS_DE_APOIO := {"Cabeca": "J_Bip_C_Head", "Cauda": "Cauda"}
## Altura do quadril do modelo que gravou as animações.
const ALTURA_QUADRIL := 1.008256
const CORES_FIXAS := {
	"linho": Color("#e6dcc4"), "couro": Color("#6b4529"), "metal": Color("#e3e8f2"), "chifre": Color("#a39380"), "pedra": Color("#8d8a84"), "dentro": Color("#d99a8c"),
	"osso": Color("#eee6cf"), "ouro": Color("#d9b45a"), "joia": Color("#7fd9cc"),
}
## A casca do capuz de ferramentas/aparencia/rostos.py: quanto do caminho, altura e raio.
const CAPUZ: Array[Vector3] = [Vector3(0.16, -0.06, 0.116), Vector3(0.34, 0.03, 0.143), Vector3(0.55, 0.125, 0.152), Vector3(0.7, 0.19, 0.138), Vector3(0.84, 0.235, 0.098), Vector3(0.94, 0.256, 0.05)]
const MASCARAS := ["raposa", "cervo", "vigia"]
const CORTAM_O_CABELO := ["chapeu", "capuz"]
## Adorno que toma o lugar de um traço da raça: galhada ou orelha com chifre vira um emaranhado.
const TOMAM_O_LUGAR := {"cervo": ["chifres", "chifres_pedra", "orelhas_fera"], "chapeu": ["chifres", "chifres_pedra", "orelhas_fera"], "raposa": ["chifres", "chifres_pedra", "orelhas_fera"]}
## Na malha de cabelo ou barba aparada: ela inteira. O elmo esconde o adorno e volta a contar com o pelo todo.
const SEM_CORTE := &"sem_corte"
## Feitos para cabeças um pouco menores que a dos rostos daqui.
const FOLGA_DO_PENTEADO := {"criada": 1.12, "dama": 1.05, "nobre": 1.05}
## Tom da pele nas texturas do rosto e do corpo, que a cor escolhida multiplica.
const COR_DA_PELE := Color(0.957, 0.87, 0.784)
## Traço que se pinta na pele: nome das texturas e cor.
const COUROS := {"escamas": Color("#5f8f86"), "pedra": Color("#9a958c")}
const LISTAS := ["rosto", "sobrancelha", "penteado", "barba", "mascara", "pintura", "cicatriz"]
const CORES := ["cabelo", "pele", "olhos", "cor_pintura", "cor_cima", "cor_baixo", "cor_calcado", "cor_detalhe"]
const MEDIDAS := ["peso", "musculos", "largura", "queixo", "abertura", "inclinacao"]

static var _aparados: Dictionary = {} # malha de pelo e o que a corta -> a malha cortada


static func altura(personagem: Dictionary) -> float:
	return completa(personagem).get("altura", 1.0)


## A aparência pronta para vestir: o que falta ou não presta (de outra versão, mexido à mão) vira o padrão.
## Nada daqui para a frente confere de novo. Vazia continua vazia.
static func completa(personagem: Dictionary) -> Dictionary:
	var crua: Variant = personagem.get("aparencia")
	if not crua is Dictionary or crua.is_empty():
		return {}
	var a: Dictionary = crua.duplicate()
	var opcoes: Dictionary = Personagem.DADOS.aparencia
	var padrao := traje(opcoes.trajes.keys()[0])
	padrao.merge({"cabelo": opcoes.cabelo[0], "pele": opcoes.pele[0], "olhos": opcoes.olhos[0], "cor_pintura": opcoes.pintura_cor[0]})
	if not a.get("corpo") in opcoes.corpo:
		a.corpo = "homem"
	for parte: String in LISTAS + LUGARES:
		if not a.get(parte) in opcoes[parte] or (a.corpo == "homem" and a[parte] in opcoes.so_mulher):
			a[parte] = padrao.get(parte, opcoes[parte].keys()[0])
	for parte: String in CORES:
		if not (a.get(parte) is String and Color.html_is_valid(a[parte])):
			a[parte] = padrao[parte]
	for parte: String in MEDIDAS + ["altura"]:
		var faixa: Array = opcoes.altura if parte == "altura" else [0.0, 1.0]
		var valor: Variant = a.get(parte)
		if not (valor is float or valor is int) or not is_finite(valor):
			valor = 1.0 if parte == "altura" else 0.5
		a[parte] = clampf(valor, faixa[0], faixa[1])
	return a


## Do chão ao ponto mais alto do que está na cabeça, em repouso: cabelo, chifre, galhada ou chapéu.
static func topo(modelo: Node3D) -> float:
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var cabeca := esqueleto.get_bone_global_rest(esqueleto.find_bone("J_Bip_C_Head")).origin.y
	var alto := 0.25
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if malha.skin == null and malha.visible and _na_cabeca(malha):
			alto = maxf(alto, malha.get_aabb().end.y)
	return (cabeca + alto) * esqueleto.scale.y


static func _na_cabeca(no: Node) -> bool:
	while no and not no is BoneAttachment3D:
		no = no.get_parent()
	return no != null and no.bone_name == "J_Bip_C_Head"


## A mesma conta para a ficha, o inventário, o menu e a criação. `posicao` e `alvo` mostram um herói até a
## altura `cabe`; quem passa disso afasta a câmera na mesma proporção, com os pés no mesmo lugar.
static func afastar(modelo: Node3D, cabe: float, minimo: float = 1.0) -> float:
	return maxf(topo(modelo) / cabe, minimo)


## Quantas vezes o herói, com a roupa, é mais largo que o de medidas normais. A saia engorda com a coxa.
static func largura(modelo: Node3D) -> float:
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	return esqueleto.scale.x * lerpf(1.0, esqueleto.get_meta("volumes", {}).get("L_UpperLeg", Vector3.ONE).x, 0.27)


## As peças e as cores de um traje pronto, no formato da aparência.
static func traje(id: String) -> Dictionary:
	var t: Dictionary = Personagem.DADOS.aparencia.trajes[id].duplicate()
	t.erase("nome")
	t.erase("corpos")
	return t


## O modelo do herói já vestido. Sem animações e sem arma: quem o usa põe as suas.
static func corpo(personagem: Dictionary) -> Node3D:
	var modelo: Node3D = load(MODELO).instantiate()
	vestir(modelo, personagem)
	return modelo


static func vestir(modelo: Node3D, personagem: Dictionary) -> void:
	var a := completa(personagem)
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	for velha in esqueleto.get_children():
		if velha.is_in_group("aparencia"):
			esqueleto.remove_child(velha)
			Aparencia.descartar(velha)
	var criado := not a.is_empty()
	var penteado := MORADORES + "cabelo_%s.glb" % a.get("penteado", "")
	var do_modelo: MeshInstance3D
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", false, false):
		Aparencia.aplicar(malha)
		var cabelo := "_Hair_" in malha.mesh.surface_get_material(0).resource_name
		malha.visible = not criado or (cabelo and not ResourceLoader.exists(penteado))
		if criado and cabelo:
			do_modelo = malha
	# No esqueleto, e não no modelo: o giro do corpo refaz a base do modelo e apagaria a escala.
	esqueleto.scale = Vector3.ONE * float(a.get("altura", 1.0))
	if not criado:
		return
	var roupas: Node3D = load(PASTA + "traje_%s.glb" % a.corpo).instantiate()
	var medidas: Skeleton3D = roupas.find_child("Skeleton3D", true, false)
	_ajustar_ossos(esqueleto, medidas, a)
	# Quem põe mais malhas no corpo, como a armadura, lê o corpo daqui e chama `dar_volume`.
	esqueleto.set_meta("corpo", a.corpo)
	esqueleto.set_meta("volumes", _volumes(a))
	var couro := ""
	for traco: String in Personagem.raca(personagem).tracos:
		if traco in COUROS:
			couro = traco
	for malha: MeshInstance3D in medidas.find_children("*", "MeshInstance3D", false, false):
		var nome := String(malha.name)
		var lugar := nome.get_slice("_", 0)
		if nome != "pele" and (nome.get_slice("__", 0) != "%s_%s" % [lugar, a.get(lugar, "")] or not _cabe(nome.get_slice("__", 2), a)):
			continue
		medidas.remove_child(malha)
		malha.owner = null
		malha.add_to_group("aparencia")
		dar_volume(malha, esqueleto)
		esqueleto.add_child(malha)
		malha.skeleton = NodePath("..")
		if nome == "pele":
			_pintar(malha, load(PASTA + "pele_%s.png" % a.corpo), "pele")
			_marcar(malha, {"zona": 2}.merged(_couro(couro, "corpo")))
		else:
			_pintar_peca(malha, nome.get_slice("__", 1), lugar)
			if lugar in ["cima", "baixo", "extra"]:
				deitar_no_chao(malha)
		# O contorno é a malha inflada: sem recuo, ele sai por dentro da peça de cima.
		malha.get_surface_override_material(0).next_pass.set_shader_parameter("recuo", 0.07)
	roupas.free()
	_montar_cabeca(esqueleto, personagem, a, penteado, couro)
	if do_modelo:
		_pintar(do_modelo, load(PASTA + "cabelo.png"), "cabelo")
		if do_modelo.visible and not _cortes(a).is_empty():
			do_modelo.hide()
			var cortado: MeshInstance3D = do_modelo.duplicate(0)
			cortado.add_to_group("aparencia")
			esqueleto.add_child(cortado)
			cortado.show()
			_pintar(cortado, load(PASTA + "cabelo.png"), "cabelo")
			_aparar(cortado, _cortes(a))
	recolorir(modelo, personagem)


## Altura, cores e formato do rosto de um herói já vestido, sem trocar malha nenhuma: é o que muda a cada
## passo enquanto o jogador arrasta um controle.
static func recolorir(modelo: Node3D, personagem: Dictionary) -> void:
	var a := completa(personagem)
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	esqueleto.scale = Vector3.ONE * float(a.altura)
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		if malha.has_meta("cor"):
			_marcar(malha, {"cor_albedo": _cor(a, malha.get_meta("cor")) * (malha.get_meta("base", Color.WHITE) as Color)})
		if malha.name == "rosto":
			_marcar(malha, {
				"formato": Vector4(_controle(a, "largura"), _controle(a, "queixo"), _controle(a, "abertura"), _controle(a, "inclinacao")),
				"cor_olhos": _cor(a, "olhos"), "cor_pelo": _cor(a, "cabelo"), "cor_pintura": _cor(a, "cor_pintura"),
			})


static func _cor(a: Dictionary, chave: String) -> Color:
	return CORES_FIXAS[chave] if chave in CORES_FIXAS else Color(String(a[chave]))


## `chave` é uma cor da aparência ou de CORES_FIXAS; quem a aplica é `recolorir`.
static func _pintar(malha: MeshInstance3D, textura: Texture2D, chave: String, base: Color = Color.WHITE) -> void:
	Aparencia.aplicar(malha, textura)
	malha.set_meta("cor", chave)
	malha.set_meta("base", base)


static func _marcar(malha: MeshInstance3D, valores: Dictionary) -> void:
	for i in malha.get_surface_override_material_count():
		for nome: String in valores:
			malha.get_surface_override_material(i).set_shader_parameter(nome, valores[nome])


## Roupa e armadura de quem cai: a barra fica estendida no chão, e não dentro dele.
static func deitar_no_chao(malha: MeshInstance3D) -> void:
	var rente := 0.02 if "__linho" in malha.name else 0.012
	_marcar(malha, {"rente": rente})
	for i in malha.get_surface_override_material_count():
		malha.get_surface_override_material(i).next_pass.set_shader_parameter("rente", rente)


static func _couro(couro: String, onde: String) -> Dictionary:
	return {"cor_escamas": COUROS.get(couro, Color.WHITE), "escamas": load(PASTA + "%s_%s.png" % [couro, onde]) if couro else null}


static func _pintar_peca(malha: MeshInstance3D, material: String, lugar: String) -> void:
	var chave := material if material in CORES_FIXAS else "cor_detalhe"
	if material == "cor" and lugar != "extra":
		chave = "cor_" + lugar
	_pintar(malha, load(PASTA + ("metal" if material == "metal" else ("couro" if material == "couro" or (lugar == "calcado" and material != "linho") else "pano")) + ".png"), chave)
	if material in ["couro", "metal"] and lugar in ["cima", "extra"]: # cinto, correia e fivela: o tronco dobrado os engoliria
		_marcar(malha, {"recuo": -0.012})


## Parte da peça que depende de outra: `so_X` só com a peça X, `sem_X_Y` sem nenhuma delas.
static func _cabe(quando: String, a: Dictionary) -> bool:
	var tem := LUGARES.any(func(lugar: String) -> bool: return a[lugar] != "" and "_%s_" % a[lugar] in quando + "_")
	return tem == quando.begins_with("so_")


# --- Corpo ---

## Comprimentos vêm do corpo escolhido; ombros abrem um pouco com músculos e peso.
static func _ajustar_ossos(esqueleto: Skeleton3D, medidas: Skeleton3D, a: Dictionary) -> void:
	var abre := 1.0 + 0.16 * (_controle(a, "musculos")) + 0.06 * _controle(a, "peso")
	for i in medidas.get_bone_count():
		var osso := esqueleto.find_bone(medidas.get_bone_name(i))
		if osso < 0: # os do pano e o da cauda, que o modelo não tem
			osso = esqueleto.add_bone(medidas.get_bone_name(i))
			esqueleto.set_bone_parent(osso, esqueleto.find_bone(medidas.get_bone_name(medidas.get_bone_parent(i))))
		var repouso := medidas.get_bone_rest(i)
		if medidas.get_bone_name(i).ends_with("UpperArm"):
			repouso.origin.x *= abre
		esqueleto.set_bone_rest(osso, repouso)
		esqueleto.set_bone_pose_position(osso, repouso.origin)
	if esqueleto.find_children("*", "Panos", false, false).is_empty():
		esqueleto.add_child(Panos.new())
	esqueleto.motion_scale = medidas.get_bone_rest(medidas.find_bone("J_Bip_C_Hips")).origin.y / ALTURA_QUADRIL


## De -1 a 1, com 0 no corpo do modelo.
static func _controle(a: Dictionary, nome: String) -> float:
	return clampf(float(a.get(nome, 0.5)), 0.0, 1.0) * 2.0 - 1.0


## Quanto cada osso engrossa, nos eixos do repouso: o braço é comprido em X; o tronco e a perna, em Y.
static func _volumes(a: Dictionary) -> Dictionary:
	var p := _controle(a, "peso")
	var m := _controle(a, "musculos")
	var tronco := func(largo: float, fundo: float) -> Vector3: return Vector3(1.0 + largo, 1.0, 1.0 + fundo)
	var braco := func(quanto: float) -> Vector3: return Vector3(1.0, 1.0 + quanto, 1.0 + quanto)
	var v := {
		"C_Hips": tronco.call(0.15 * p + 0.02 * m, 0.17 * p + 0.02 * m), "C_Spine": tronco.call(0.19 * p, 0.27 * p),
		"C_Chest": tronco.call(0.13 * p + 0.05 * m, 0.17 * p + 0.05 * m), "C_UpperChest": tronco.call(0.07 * p + 0.12 * m, 0.08 * p + 0.1 * m),
		"C_Neck": tronco.call(0.1 * p + 0.16 * m, 0.1 * p + 0.16 * m),
	}
	for lado in ["L_", "R_"]:
		v[lado + "Shoulder"] = braco.call(0.05 * p + 0.14 * m)
		v[lado + "UpperArm"] = braco.call(0.17 * p + 0.26 * m)
		v[lado + "LowerArm"] = braco.call(0.1 * p + 0.17 * m)
		v[lado + "Hand"] = braco.call(0.05 * p + 0.06 * m)
		v[lado + "UpperLeg"] = tronco.call(0.18 * p + 0.13 * m, 0.18 * p + 0.15 * m)
		for pano in ["PanoFrente", "PanoAtras", "PanoFrente2", "PanoAtras2"]:
			v[lado + pano] = v[lado + "UpperLeg"]
		v[lado + "LowerLeg"] = tronco.call(0.11 * p + 0.12 * m, 0.11 * p + 0.14 * m)
	return v


## Peso e músculos de um herói já vestido numa malha com pele, uma vez só por malha. Engrossa na ligação
## com o osso: não passa para os ossos filhos nem custa nada por quadro.
static func dar_volume(malha: MeshInstance3D, esqueleto: Skeleton3D) -> void:
	var volumes: Dictionary = esqueleto.get_meta("volumes", {})
	var pele := malha.skin
	var nova: Skin = pele.duplicate()
	for i in nova.get_bind_count():
		var escala: Vector3 = volumes.get(String(nova.get_bind_name(i)).trim_prefix("J_Bip_"), Vector3.ONE)
		nova.set_bind_pose(i, Transform3D(Basis.from_scale(escala), Vector3.ZERO) * pele.get_bind_pose(i))
	malha.skin = nova


# --- Cabeça e traços ---

static func _montar_cabeca(esqueleto: Skeleton3D, personagem: Dictionary, a: Dictionary, penteado: String, couro: String) -> void:
	var apoio := {}
	for nome: String in OSSOS_DE_APOIO:
		var anexo := BoneAttachment3D.new()
		anexo.name = nome
		anexo.bone_name = OSSOS_DE_APOIO[nome]
		anexo.add_to_group("aparencia")
		esqueleto.add_child(anexo)
		apoio[nome] = anexo
	var da_raca: Array = Personagem.raca(personagem).tracos
	_por_rosto(apoio.Cabeca, a, couro)
	if ResourceLoader.exists(penteado):
		var cabelo := _penteado(penteado)
		apoio.Cabeca.add_child(cabelo)
		for malha: MeshInstance3D in cabelo.find_children("*", "MeshInstance3D", true, false):
			_aparar(malha, _cortes(a) + (["solto", a.extra] if not "capa" in _cortes(a) else []))
	if a.barba != "":
		var pelos := _solto("barba_" + a.barba, apoio.Cabeca)
		if "barba_cheia" in da_raca:
			pelos.scale = Vector3(1.12, 1.15, 1.1)
		if a.extra in ["cachecol", "capa"]:
			for malha: MeshInstance3D in pelos.find_children("*", "MeshInstance3D", true, false):
				_aparar(malha, ["cachecol"])
	if a.mascara != "":
		# No grupo "adorno": quem cobre a cabeça, como o elmo, esconde o que estiver nele.
		_solto("mascara_" + a.mascara, apoio.Cabeca).add_to_group("adorno")
	var tracos := _solto("tracos", apoio.Cabeca)
	for malha: MeshInstance3D in tracos.find_children("*", "MeshInstance3D", true, false):
		var nome := String(malha.name)
		var traco := nome.get_slice("__", 0)
		if not traco in da_raca or traco in TOMAM_O_LUGAR.get(a.mascara, []):
			malha.get_parent().remove_child(malha)
			Aparencia.descartar(malha)
		elif nome.begins_with("cauda"):
			malha.owner = null
			malha.reparent(apoio.Cauda, false)


## Peça da pasta posta no osso. Malha `nome__cor` recebe a cor; sem isso, fica a textura que ela trouxe.
static func _solto(arquivo: String, osso: Node3D) -> Node3D:
	var peca: Node3D = load(PASTA + arquivo + ".glb").instantiate()
	for malha: MeshInstance3D in peca.find_children("*", "MeshInstance3D", true, false):
		var chave := String(malha.name).get_slice("__", 1) if "__" in malha.name else ""
		if chave == "":
			Aparencia.aplicar(malha)
		else:
			var textura := "cabelo" if arquivo.begins_with("barba") else ("couro" if chave == "couro" else "pano")
			_pintar(malha, null if chave in ["pele", "chifre", "pedra", "osso", "ouro", "joia"] else load(PASTA + textura + ".png"), chave, COR_DA_PELE if chave == "pele" else Color.WHITE)
		malha.get_surface_override_material(0).next_pass.set_shader_parameter("recuo", 0.05) # peças finas, umas sobre as outras
	osso.add_child(peca)
	return peca


## O que corta o cabelo deste herói.
static func _cortes(a: Dictionary) -> Array:
	var cortes := CORTAM_O_CABELO.filter(func(c: String) -> bool: return c == a.mascara)
	if a.penteado == "nobre" and (a.extra in ["capa", "cachecol"] or a.cima in ["manto", "casaco"]):
		cortes.append("capa")
	if a.mascara in MASCARAS:
		cortes.append("mascara")
	return cortes


## `p`, no espaço do osso da cabeça, atravessaria o adorno ou o pano?
static func _sobra(corte: String, p: Vector3) -> bool:
	match corte:
		"chapeu": # acima da aba, que cai um pouco dos lados (a curva é a de ferramentas/aparencia/rostos.py)
			var aba := clampf((Vector2(p.x, p.z - 0.008).length() - 0.126) / 0.1, 0.0, 1.0)
			return p.y > 0.14 - 0.02 * aba + (0.012 * cos(2.0 * atan2(p.x, 0.008 - p.z)) - 0.004) * aba * aba
		"capuz": # o que fica todo atrás do pano; o resto entra nele por _encapuzar
			return p.z > 0.03 or p.y > 0.225
		"capa": # já recolhido para dentro da gola
			return p.y < -0.1
		"cachecol": # a barba entra nele, em vez de sair por baixo
			return p.y < -0.075
	return false


## O cabelo que passaria do capuz encosta nele por dentro; no vão do rosto, a franja fica solta.
static func _encapuzar(p: Vector3) -> Vector3:
	var i := 1
	while i < CAPUZ.size() - 1 and p.y > CAPUZ[i].y:
		i += 1
	var q := CAPUZ[i - 1].lerp(CAPUZ[i], clampf(inverse_lerp(CAPUZ[i - 1].y, CAPUZ[i].y, p.y), 0.0, 1.0))
	var arco := 0.92 * sqrt(maxf(0.0, 1.0 - pow(q.x / 0.7, 4.0)))
	var fora := Vector2(p.x, (p.z - 0.012) / 1.07)
	var cabe := minf(1.0, (q.z - 0.01) / maxf(fora.length(), 0.001))
	fora *= lerpf(1.0, cabe, smoothstep(arco - 0.2, arco, absf(atan2(fora.x, -fora.y))))
	return Vector3(fora.x, p.y, fora.y * 1.07 + 0.012)


## A franja passa por cima da máscara, em vez de sair por ela em lascas.
static func _sobre_a_mascara(p: Vector3) -> Vector3:
	var fora := 0.016 * smoothstep(-0.02, -0.06, p.z) * smoothstep(0.2, 0.14, p.y) * smoothstep(0.0, 0.03, p.y)
	return p + Vector3(p.x, 0.0, p.z).normalized() * fora


## O cabelo comprido entra na gola ou no capuz arriado, em vez de atravessar o pano.
static func _recolher(p: Vector3) -> Vector3:
	var longe := Vector2(p.x, p.z).length()
	var fecha := lerpf(1.0, minf(1.0, 0.052 / maxf(longe, 0.001)), 1.0 - smoothstep(-0.07, 0.0, p.y))
	return Vector3(p.x * fecha, p.y, p.z * fecha)


## Tira do pelo os triângulos que sobram.
static func _aparar(malha: MeshInstance3D, cortes: Array) -> void:
	if cortes.is_empty():
		return
	var materiais := range(malha.get_surface_override_material_count()).map(func(i: int) -> Material: return malha.get_surface_override_material(i))
	var chave := " ".join(cortes) + malha.mesh.resource_path
	if not _aparados.has(chave):
		_aparados[chave] = _cortar(malha, cortes)
	malha.set_meta(SEM_CORTE, malha.mesh)
	malha.mesh = _aparados[chave]
	for i in malha.mesh.get_surface_count():
		malha.set_surface_override_material(i, materiais[i])


static func _cortar(malha: MeshInstance3D, cortes: Array) -> ArrayMesh:
	# A malha com pele está no espaço do esqueleto; a ligação com o osso a leva para o da cabeça.
	var para_cabeca := Transform3D.IDENTITY.scaled(malha.get_parent().scale if malha.skin == null else Vector3.ONE)
	if malha.skin:
		for i in malha.skin.get_bind_count():
			if malha.skin.get_bind_name(i) == &"J_Bip_C_Head":
				para_cabeca = malha.skin.get_bind_pose(i)
	var nova := ArrayMesh.new()
	for s in malha.mesh.get_surface_count():
		var dados := malha.mesh.surface_get_arrays(s)
		var fica := PackedByteArray()
		var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
		if "capa" in cortes:
			for i in pontos.size():
				pontos[i] = para_cabeca.affine_inverse() * _recolher(para_cabeca * pontos[i])
			dados[Mesh.ARRAY_VERTEX] = pontos
		elif "solto" in cortes: # cai por fora das costas: preso à cabeça, na corrida ele entraria na roupa
			for i in pontos.size():
				if pontos[i].z > 0.0:
					pontos[i].z += 0.045 * smoothstep(0.0, 0.05, pontos[i].z) * smoothstep(0.02, -0.12, pontos[i].y)
				elif pontos[i].y < -0.03: # e as mechas da frente encolhem inteiras: acabam antes do ombro
					var raiz := Vector3(pontos[i].x, -0.03, -0.055)
					pontos[i] = pontos[i].lerp(raiz + (pontos[i] - raiz) * 0.4, smoothstep(0.0, -0.04, pontos[i].z))
				if "ombreira" in cortes and pontos[i].x > 0.0: # a ponta furaria o metal
					pontos[i].x *= 1.0 - 0.45 * smoothstep(0.02, -0.1, pontos[i].y)
			dados[Mesh.ARRAY_VERTEX] = pontos
		if "capuz" in cortes:
			for i in pontos.size():
				pontos[i] = para_cabeca.affine_inverse() * _encapuzar(para_cabeca * pontos[i])
			dados[Mesh.ARRAY_VERTEX] = pontos
		if "mascara" in cortes:
			for i in pontos.size():
				pontos[i] = para_cabeca.affine_inverse() * _sobre_a_mascara(para_cabeca * pontos[i])
			dados[Mesh.ARRAY_VERTEX] = pontos
		for v: Vector3 in pontos:
			fica.append(int(not cortes.any(func(c: String) -> bool: return _sobra(c, para_cabeca * v))))
		var minimo := 2
		if "capuz" in cortes: # o triângulo do meio do caminho acaba na linha do corte: inteiro, seria um dente
			minimo = 1
			for i in pontos.size():
				pontos[i] = para_cabeca.affine_inverse() * (para_cabeca * pontos[i]).min(Vector3(INF, 0.225, 0.03))
			dados[Mesh.ARRAY_VERTEX] = pontos
		var antes: PackedInt32Array = dados[Mesh.ARRAY_INDEX]
		var indices := PackedInt32Array()
		for i in range(0, antes.size(), 3):
			if fica[antes[i]] + fica[antes[i + 1]] + fica[antes[i + 2]] >= minimo:
				indices.append_array(antes.slice(i, i + 3))
		if indices.is_empty(): # a superfície precisa existir: os materiais vão pelo número dela
			indices = PackedInt32Array([0, 0, 0])
		dados[Mesh.ARRAY_INDEX] = indices
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
		nova.surface_set_material(nova.get_surface_count() - 1, malha.mesh.surface_get_material(s))
	return nova


static func _por_rosto(cabeca: Node3D, a: Dictionary, couro: String) -> void:
	var todos: Node3D = load(PASTA + "rostos.glb").instantiate()
	var rosto: MeshInstance3D = todos.find_child(a.rosto, true, false)
	rosto.get_parent().remove_child(rosto)
	rosto.owner = null
	todos.free()
	rosto.name = "rosto"
	cabeca.add_child(rosto)
	_pintar(rosto, load(PASTA + "rosto_%s.png" % a.rosto), "pele")
	# Rosto, olhos e boca são uma malha só: o contorno sairia por dentro da boca.
	rosto.get_surface_override_material(0).next_pass = null
	var textura := func(tipo: String) -> Texture2D:
		return load(PASTA + "%s_%s.png" % [tipo, a[tipo]]) if a[tipo] != "" else null
	_marcar(rosto, {
		"zona": 1, "sobrancelhas": load(PASTA + "sobrancelhas.png"), "sobrancelha": float(Personagem.DADOS.aparencia.sobrancelha.keys().find(a.sobrancelha)),
		"pintura": textura.call("pintura"), "cicatriz": textura.call("cicatriz"),
	}.merged(_couro(couro, "rosto")))


## Os penteados são os dos moradores: cada peça traz a própria textura cinza.
static func _penteado(caminho: String) -> Node3D:
	var cabelo: Node3D = load(caminho).instantiate()
	var origem := caminho.get_file().trim_prefix("cabelo_").trim_suffix(".glb")
	for malha: MeshInstance3D in cabelo.find_children("*", "MeshInstance3D", true, false):
		if malha.name == "enfeite":
			malha.visible = false
			continue
		_pintar(malha, load(MORADORES + "%s_%s.png" % [malha.name, origem]), "cabelo")
	cabelo.scale = Vector3.ONE * float(FOLGA_DO_PENTEADO.get(origem, 1.0))
	return cabelo
