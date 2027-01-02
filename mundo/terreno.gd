class_name Terreno
extends Resource
## Grade de alturas de uma região. A mesma grade vira a malha e a colisão do chão, com a mesma diagonal:
## por isso `altura` devolve exatamente o chão em que se pisa.

@export var inicio := Vector2.ZERO # menor x e menor z
@export var passo: float = 2.0
## FORMAT_RF, uma casa por vértice: colunas em x, linhas em z.
@export var imagem: Image:
	set(valor):
		imagem = valor
		alturas = valor.get_data().to_float32_array() if valor else PackedFloat32Array()

var alturas := PackedFloat32Array()


static func criar(p_imagem: Image, p_inicio: Vector2, p_passo: float) -> Terreno:
	var novo := Terreno.new()
	novo.imagem = p_imagem
	novo.inicio = p_inicio
	novo.passo = p_passo
	return novo


func altura(x: float, z: float) -> float:
	return ler(alturas, x, z)


## Interpola uma grade deste tamanho pelos mesmos triângulos da malha.
func ler(grade: PackedFloat32Array, x: float, z: float) -> float:
	var colunas := imagem.get_width()
	var gx := clampf((x - inicio.x) / passo, 0.0, colunas - 1.001)
	var gz := clampf((z - inicio.y) / passo, 0.0, imagem.get_height() - 1.001)
	var k := int(gz) * colunas + int(gx)
	var fx := gx - int(gx)
	var fz := gz - int(gz)
	var b := grade[k + 1]
	var c := grade[k + colunas]
	if fx + fz <= 1.0:
		var a := grade[k]
		return a + (b - a) * fx + (c - a) * fz
	var d := grade[k + colunas + 1]
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)
