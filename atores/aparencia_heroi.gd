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
const OSSOS_DE_APOIO := {"Cabeca": "J_Bip_C_Head", "Quadril": "J_Bip_C_Hips"}
## Altura do quadril do modelo que gravou as animações.
const ALTURA_QUADRIL := 1.008256
const CORES_FIXAS := {
	"linho": Color("#e6dcc4"), "couro": Color("#6b4529"), "metal": Color("#b9bec9"), "chifre": Color("#a39380"), "dentro": Color("#d99a8c"),
}
## Feitos para cabeças um pouco menores que a dos rostos daqui.
const FOLGA_DO_PENTEADO := {"criada": 1.12, "dama": 1.05, "nobre": 1.05}
## Tom da pele nas texturas do rosto e do corpo, que a cor escolhida multiplica.
const COR_DA_PELE := Color(0.957, 0.87, 0.784)
const COR_ESCAMAS := Color("#5f8f86")


static func altura(personagem: Dictionary) -> float:
	var faixa: Array = Personagem.DADOS.aparencia.altura
	return clampf(float(personagem.get("aparencia", {}).get("altura", 1.0)), faixa[0], faixa[1])


## A aparência com o que faltar: corpo de homem e o primeiro traje. Vazia continua vazia.
static func completa(personagem: Dictionary) -> Dictionary:
	var a: Dictionary = personagem.get("aparencia", {})
	if a.is_empty():
		return a
	return {"corpo": "homem"}.merged(traje(Personagem.DADOS.aparencia.trajes.keys()[0])).merged(a, true)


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
	# No esqueleto, e não no modelo: o giro do corpo refaz a base do modelo e apagaria a escala.
	esqueleto.scale = Vector3.ONE * altura(personagem)
	for velha in esqueleto.get_children():
		if velha.is_in_group("aparencia"):
			esqueleto.remove_child(velha)
			velha.queue_free()
	var criado := not a.is_empty()
	var penteado := MORADORES + "cabelo_%s.glb" % a.get("penteado", "")
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", false, false):
		Aparencia.aplicar(malha)
		var cabelo := "_Hair_" in malha.mesh.surface_get_material(0).resource_name
		malha.visible = not criado or (cabelo and not ResourceLoader.exists(penteado))
		if criado and cabelo:
			_pintar(malha, load(PASTA + "cabelo.png"), _cor(a, "cabelo"))
	if not criado:
		return
	var roupas: Node3D = load(PASTA + "traje_%s.glb" % a.corpo).instantiate()
	var medidas: Skeleton3D = roupas.find_child("Skeleton3D", true, false)
	_ajustar_ossos(esqueleto, medidas, a)
	# Quem põe mais malhas no corpo, como a armadura, lê o corpo daqui e chama `dar_volume`.
	esqueleto.set_meta("corpo", a.corpo)
	esqueleto.set_meta("volumes", _volumes(a))
	var escamas: bool = "escamas" in Personagem.raca(personagem).tracos
	for malha: MeshInstance3D in medidas.find_children("*", "MeshInstance3D", false, false):
		var nome := String(malha.name)
		var lugar := nome.get_slice("_", 0)
		if nome != "pele" and nome.get_slice("__", 0) != "%s_%s" % [lugar, a.get(lugar, "")]:
			continue
		medidas.remove_child(malha)
		malha.owner = null
		malha.add_to_group("aparencia")
		dar_volume(malha, esqueleto)
		esqueleto.add_child(malha)
		malha.skeleton = NodePath("..")
		if nome == "pele":
			_pintar(malha, load(PASTA + "pele_%s.png" % a.corpo), _cor(a, "pele"))
			_marcar(malha, {"zona": 2, "cor_escamas": COR_ESCAMAS, "escamas": load(PASTA + "escamas_corpo.png") if escamas else null})
		else:
			_pintar_peca(malha, nome.get_slice("__", 1), lugar, a)
	roupas.free()
	_montar_cabeca(esqueleto, personagem, a, penteado, escamas)


static func _cor(a: Dictionary, parte: String) -> Color:
	return Color(String(a.get(parte, "#ffffff")))


static func _pintar(malha: MeshInstance3D, textura: Texture2D, cor: Color) -> void:
	Aparencia.aplicar(malha, textura)
	_marcar(malha, {"cor_albedo": cor})


static func _marcar(malha: MeshInstance3D, valores: Dictionary) -> void:
	for i in malha.get_surface_override_material_count():
		for nome: String in valores:
			malha.get_surface_override_material(i).set_shader_parameter(nome, valores[nome])


static func _pintar_peca(malha: MeshInstance3D, material: String, lugar: String, a: Dictionary) -> void:
	var cor: Color = CORES_FIXAS.get(material, _cor(a, "cor_detalhe"))
	if material == "cor":
		cor = _cor(a, "cor_detalhe" if lugar == "extra" else "cor_" + lugar)
	_pintar(malha, load(PASTA + ("couro" if material in ["couro", "metal"] or lugar == "calcado" else "pano") + ".png"), cor)
	malha.get_surface_override_material(0).next_pass.set_shader_parameter("recuo_contorno", 0.04)


# --- Corpo ---

## Comprimentos vêm do corpo escolhido; ombros abrem um pouco com músculos e peso.
static func _ajustar_ossos(esqueleto: Skeleton3D, medidas: Skeleton3D, a: Dictionary) -> void:
	var abre := 1.0 + 0.16 * (_controle(a, "musculos")) + 0.06 * _controle(a, "peso")
	for i in medidas.get_bone_count():
		var osso := esqueleto.find_bone(medidas.get_bone_name(i))
		if osso < 0:
			continue
		var repouso := medidas.get_bone_rest(i)
		if medidas.get_bone_name(i).ends_with("UpperArm"):
			repouso.origin.x *= abre
		esqueleto.set_bone_rest(osso, repouso)
		esqueleto.set_bone_pose_position(osso, repouso.origin)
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

static func _montar_cabeca(esqueleto: Skeleton3D, personagem: Dictionary, a: Dictionary, penteado: String, escamas: bool) -> void:
	var apoio := {}
	for nome: String in OSSOS_DE_APOIO:
		var anexo := BoneAttachment3D.new()
		anexo.name = nome
		anexo.bone_name = OSSOS_DE_APOIO[nome]
		anexo.add_to_group("aparencia")
		esqueleto.add_child(anexo)
		apoio[nome] = anexo
	var pelo := _cor(a, "cabelo")
	_por_rosto(apoio.Cabeca, a, escamas)
	if ResourceLoader.exists(penteado):
		apoio.Cabeca.add_child(_penteado(penteado, pelo))
	var barba := MORADORES + "barba_%s.glb" % a.get("barba", "")
	if ResourceLoader.exists(barba):
		var pelos: Node3D = load(barba).instantiate()
		for malha: MeshInstance3D in pelos.find_children("*", "MeshInstance3D", true, false):
			Aparencia.aplicar(malha)
			_marcar(malha, {"cor_albedo": pelo})
		if "barba_cheia" in Personagem.raca(personagem).tracos:
			pelos.scale = Vector3(1.45, 1.1, 1.15)
		apoio.Cabeca.add_child(pelos)
	var mascara := PASTA + "mascara_%s.glb" % a.get("mascara", "")
	if ResourceLoader.exists(mascara):
		var peca: Node3D = load(mascara).instantiate()
		for malha: MeshInstance3D in peca.find_children("*", "MeshInstance3D", true, false):
			Aparencia.aplicar(malha)
		apoio.Cabeca.add_child(peca)
	var tracos: Node3D = load(PASTA + "tracos.glb").instantiate()
	for malha: MeshInstance3D in tracos.find_children("*", "MeshInstance3D", true, false):
		var nome := String(malha.name)
		if not nome.get_slice("__", 0) in Personagem.raca(personagem).tracos:
			continue
		var material := nome.get_slice("__", 1)
		malha.get_parent().remove_child(malha)
		malha.owner = null
		apoio["Quadril" if nome.begins_with("cauda") else "Cabeca"].add_child(malha)
		_pintar(malha, load(PASTA + "pano.png") if material == "cabelo" else null, _cor(a, "pele") * COR_DA_PELE if material == "pele" else CORES_FIXAS.get(material, _cor(a, "cabelo")))
	tracos.free()


static func _por_rosto(cabeca: Node3D, a: Dictionary, escamas: bool) -> void:
	var opcoes: Dictionary = Personagem.DADOS.aparencia
	var id: String = a.get("rosto", "capuz")
	var todos: Node3D = load(PASTA + "rostos.glb").instantiate()
	var rosto: MeshInstance3D = todos.find_child(id, true, false)
	rosto.get_parent().remove_child(rosto)
	rosto.owner = null
	todos.free()
	rosto.name = "rosto"
	cabeca.add_child(rosto)
	_pintar(rosto, load(PASTA + "rosto_%s.png" % id), _cor(a, "pele"))
	# Rosto, olhos e boca são uma malha só: o contorno sairia por dentro da boca.
	rosto.get_surface_override_material(0).next_pass = null
	var textura := func(tipo: String) -> Texture2D:
		return load(PASTA + "%s_%s.png" % [tipo, a[tipo]]) if a.get(tipo, "") != "" else null
	_marcar(rosto, {
		"zona": 1, "formato": Vector4(_controle(a, "largura"), _controle(a, "queixo"), _controle(a, "abertura"), _controle(a, "inclinacao")),
		"cor_olhos": _cor(a, "olhos"), "cor_pelo": _cor(a, "cabelo"), "cor_pintura": _cor(a, "cor_pintura"), "cor_escamas": COR_ESCAMAS,
		"sobrancelhas": load(PASTA + "sobrancelhas.png"), "sobrancelha": float(opcoes.sobrancelha.keys().find(a.get("sobrancelha", "suave"))),
		"pintura": textura.call("pintura"), "cicatriz": textura.call("cicatriz"), "escamas": load(PASTA + "escamas_rosto.png") if escamas else null,
	})


## Os penteados são os dos moradores: cada peça traz a própria textura cinza.
static func _penteado(caminho: String, cor: Color) -> Node3D:
	var cabelo: Node3D = load(caminho).instantiate()
	var origem := caminho.get_file().trim_prefix("cabelo_").trim_suffix(".glb")
	for malha: MeshInstance3D in cabelo.find_children("*", "MeshInstance3D", true, false):
		if malha.name == "enfeite":
			malha.visible = false
			continue
		_pintar(malha, load(MORADORES + "%s_%s.png" % [malha.name, origem]), cor)
	cabelo.scale = Vector3.ONE * float(FOLGA_DO_PENTEADO.get(origem, 1.0))
	return cabelo
