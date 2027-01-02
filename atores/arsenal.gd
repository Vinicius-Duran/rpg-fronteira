class_name Arsenal
extends RefCounted
## Monta a arma do herói num modelo dele: onde cada peça se prende e qual modelo veste em cada nível.
## Serve ao herói de verdade e ao que é só imagem (inventário, criação de personagem).

const MARCA := "arma"
# Ângulo entre o polegar e os dedos em que a lâmina sai do punho.
const INCLINACAO := deg_to_rad(30.0)
const COMPRIMENTO_SABRE := [0.64, 0.70, 0.76]
const COMPRIMENTO_MONTANTE := [1.32, 1.40, 1.48]
const COMPRIMENTO_MACHADO := [0.95, 1.05, 1.12]
const COMPRIMENTO_LANCA := [1.36, 1.42, 1.50]
## Distância do meio do soco ao osso da mão, e largura do risco que ele deixa.
const NO_DOS_DEDOS := 0.09
const MEIO_RISCO := 0.07


## As peças que golpeiam, a da mão direita primeiro. Monta de novo quem já tinha arma.
static func montar(modelo: Node3D, arma: String, nivel: int) -> Array[Espada]:
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	for antigo in esqueleto.get_children():
		if antigo.has_meta(MARCA):
			esqueleto.remove_child(antigo)
			Aparencia.descartar(antigo)
	var pecas: Array[Espada] = []
	match arma:
		"laminas":
			pecas = [_na_mao(esqueleto, 1.0), _na_mao(esqueleto, -1.0)]
			pecas[0].par = pecas[1]
		"espada_longa", "machado", "lanca", "cajado":
			pecas = [_na_mao(esqueleto, 1.0)]
			if arma == "cajado":
				esqueleto.add_child(_marcado(CajadoNoChao.new(pecas[0])))
			esqueleto.add_child(_marcado(DuasMaos.new(pecas[0], arma)))
		"arco":
			pecas = [Arco.new()]
			esqueleto.add_child(_marcado((pecas[0] as Arco).afasta))
			esqueleto.add_child(_marcado((pecas[0] as Arco).postura))
			_anexo(esqueleto, "J_Bip_L_Hand").add_child(pecas[0])
		"punhos":
			for lado: float in [1.0, -1.0]:
				pecas.append(_punho(esqueleto, lado))
			var pe := Espada.new()
			_risco_curto(pe)
			pe.rotation.z = PI / 2.0
			_anexo(esqueleto, "J_Bip_R_Foot").add_child(pe)
			pecas.append(pe)
		_:
			pecas = [_na_mao(esqueleto, 1.0)]
	for lado: String in {"laminas": ["L"], "arco": ["L"], "espada_longa": ["L", "R"], "machado": ["L", "R"], "lanca": ["L", "R"], "cajado": ["L", "R"]}.get(arma, []):
		esqueleto.add_child(_marcado(MaoFechada.new(lado, pecas[0])))
	vestir(pecas, arma, nivel)
	return pecas


static func vestir(pecas: Array[Espada], arma: String, nivel: int) -> void:
	match arma:
		"laminas":
			for peca in pecas:
				peca.vestir_forjada(Forja.sabre(nivel), COMPRIMENTO_SABRE[nivel - 1])
		"espada_longa":
			pecas[0].vestir_forjada(Forja.montante(nivel), COMPRIMENTO_MONTANTE[nivel - 1])
		"machado":
			pecas[0].vestir_forjada(Forja.machado(nivel), COMPRIMENTO_MACHADO[nivel - 1])
		"lanca":
			pecas[0].vestir_forjada(Forja.lanca(nivel), COMPRIMENTO_LANCA[nivel - 1])
		"cajado":
			pecas[0].vestir_forjada(Forja.cajado(nivel), Forja.ponta(nivel))
		"arco":
			(pecas[0] as Arco).montar(nivel)
		"punhos":
			pecas[0].vestir_forjada(_no_osso(Forja.manopla(nivel, 1.0), 1.0), MEIO_RISCO)
			pecas[1].vestir_forjada(_no_osso(Forja.manopla(nivel, -1.0), -1.0), MEIO_RISCO)
		_:
			pecas[0].vestir(Loja.ITENS.espadas[nivel - 1])


## Lâmina de luz na mão direita, para quem não tem com que cortar.
static func lamina_de_luz(modelo: Node3D) -> Espada:
	var peca := _na_mao(modelo.find_child("Skeleton3D", true, false), 1.0)
	peca.vestir_de_luz()
	return peca


## `lado` 1 é a direita. Na mão direita +X aponta para os dedos e -Z para o polegar; a esquerda é o
## espelho. A lâmina (+Y da peça) sai do punho pelo lado do polegar, com o fio para onde os dedos apontam.
static func _na_mao(esqueleto: Skeleton3D, lado: float) -> Espada:
	var peca := Espada.new()
	var lamina := Vector3(sin(INCLINACAO) * lado, 0.0, -cos(INCLINACAO))
	peca.basis = Basis(Vector3(cos(INCLINACAO) * lado, 0.0, sin(INCLINACAO)), lamina, Vector3.UP * lado)
	peca.position = Vector3(0.06 * lado, -0.02, 0.0) + lamina * 0.08
	_anexo(esqueleto, "J_Bip_R_Hand" if lado > 0.0 else "J_Bip_L_Hand").add_child(peca)
	return peca


## No soco o risco corre de um nó dos dedos ao outro, atravessado ao movimento.
static func _punho(esqueleto: Skeleton3D, lado: float) -> Espada:
	var peca := Espada.new()
	_risco_curto(peca)
	peca.basis = Basis(Vector3.RIGHT, -PI / 2.0)
	peca.position.x = NO_DOS_DEDOS * lado
	_anexo(esqueleto, "J_Bip_R_Hand" if lado > 0.0 else "J_Bip_L_Hand").add_child(peca)
	return peca


static func _risco_curto(peca: Espada) -> void:
	peca.comprimento = MEIO_RISCO
	peca.rastro_de = -MEIO_RISCO


## Desfaz o lugar da peça: a manopla é desenhada nas coordenadas do osso.
static func _no_osso(manopla: Node3D, lado: float) -> Node3D:
	manopla.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(NO_DOS_DEDOS * lado, 0.0, 0.0)).affine_inverse()
	return manopla


static func _anexo(esqueleto: Skeleton3D, osso: String) -> BoneAttachment3D:
	var anexo := BoneAttachment3D.new()
	anexo.bone_name = osso
	esqueleto.add_child(_marcado(anexo))
	return anexo


static func _marcado(no: Node) -> Node:
	no.set_meta(MARCA, true)
	return no
