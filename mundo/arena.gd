extends Node3D
## Malha de navegação simples cobrindo o chão plano da arena, para o `NavigationAgent3D` dos
## monstros perseguirem o jogador. O chão é um único quadrado sem obstáculos, então um único
## polígono retangular já basta — não precisa da ferramenta de bake do editor.

func _ready() -> void:
	var regiao := NavigationRegion3D.new()
	var malha := NavigationMesh.new()
	var limite := 9.5
	malha.vertices = PackedVector3Array([
		Vector3(-limite, 0.0, -limite), Vector3(limite, 0.0, -limite),
		Vector3(limite, 0.0, limite), Vector3(-limite, 0.0, limite),
	])
	malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	regiao.navigation_mesh = malha
	add_child(regiao)
