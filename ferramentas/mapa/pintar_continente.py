"""Pinta o Velho Continente em interface/mapas/continente.webp.

    python ferramentas/mapa/pintar_continente.py

Lugares, regiões e estradas vêm de dados/continente.json: mudou lá, rode de novo. Costa, serras e rios
são desenho próprio deste projeto. O canal alfa guarda onde é terra, para a névoa da tela (mapa.gdshader)
cobrir só o continente.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
from pincel import ALTURA, DOBRO, LARGURA, TINTA, Tela, borrar, curva, luz_do_relevo, mistura, misturar, ruido, suave, tom

RAIZ = os.path.join(os.path.dirname(__file__), "..", "..")
DADOS = json.load(open(os.path.join(RAIZ, "dados", "continente.json"), encoding="utf-8"))
REGIAO = {r["id"]: r for r in DADOS["regioes"]}
CIDADE = {c["id"]: c for c in DADOS["cidades"]}
VISIVEIS = [r for r in DADOS["regioes"] if not r.get("secreta")]

# Massa de terra: x, y e raio, em frações da largura (x) e da altura (y); o raio é fração da largura.
# O autor pediu o continente em forma de tartaruga. Ela nada para oeste: a cabeça é Fifticia e o rabo, Firstia.
TERRA = [
    (.5, .5, .268), (.385, .5, .25), (.615, .5, .245), (.3, .5, .16), (.7, .5, .165), (.24, .5, .105), (.76, .5, .1),  # casco
    (.17, .5, .06), (.2, .385, .05), (.155, .43, .045), (.1, .5, .062),  # pescoço e cabeça
    (.83, .53, .075), (.875, .53, .055), (.91, .535, .04),  # rabo
    (.26, .24, .07), (.215, .17, .062), (.18, .11, .045),  # nadadeiras: noroeste
    (.26, .77, .07), (.22, .84, .06), (.18, .9, .045),  # sudoeste
    (.74, .25, .066), (.78, .17, .052), (.81, .115, .036),  # nordeste
    (.74, .76, .066), (.78, .84, .052), (.81, .895, .036),  # sudeste
]
MORDIDAS = [(.09, .29, .05), (.08, .73, .045), (.9, .33, .05), (.9, .74, .05)]
ILHAS = [(.045, .33, .013), (.03, .66, .012), (.07, .8, .015), (.09, .865, .01), (.055, .17, .014), (.885, .2, .018), (.93, .26, .01), (.955, .68, .014), (.66, .955, .013), (.34, .035, .012), (.62, .045, .012), (.03, .56, .008)]
# Lagos: centro e raios, nas mesmas frações.
LAGOS = [(.567, .435, .021, .017), (.45, .55, .036, .021)]

# Serras: pontos da crista, tamanho dos picos e neve.
SERRAS = [
    ([(.64, .165), (.59, .13), (.545, .15), (.53, .17)], .95, .4),
    ([(.545, .345), (.5, .335), (.44, .33), (.385, .345), (.345, .335)], 1.05, .45),
    ([(.7, .245), (.71, .31), (.725, .385)], .85, .34),
    ([(.395, .55), (.35, .535), (.3, .545)], .8, .3),
    ([(.655, .86), (.69, .8), (.735, .745), (.77, .66)], .9, .32),
    ([(.49, .75), (.44, .745), (.39, .755), (.33, .75)], .9, .34),
    ([(.265, .68), (.27, .73)], .6, .2),
]
# Da nascente ao mar.
RIOS = [
    [(.735, .39), (.742, .46), (.738, .56), (.72, .65), (.69, .72), (.68, .82), (.69, .9), (.7, .99)],
    [(.5, .345), (.515, .3), (.56, .2), (.55, .1), (.56, .0)],
    [(.5, .76), (.508, .82), (.505, .9), (.51, 1.0)],
    [(.34, .76), (.33, .81), (.335, .9), (.345, 1.0)],
]


def px(p):
    return p[0] * LARGURA, p[1] * ALTURA


yy, xx = np.mgrid[0:ALTURA, 0:LARGURA].astype(np.float32)


def bolhas(lista, k=.045):
    """União macia de círculos: positivo dentro, em frações da largura."""
    soma = np.zeros((ALTURA, LARGURA), np.float32)
    for x, y, r in lista:
        d = r - np.hypot(xx - x * LARGURA, yy - y * ALTURA) / LARGURA
        soma += np.exp(np.clip(d / (k * .35), -40, 40))
    return np.log(soma + 1e-12) * k * .35


def area_de(regiao, borda=.016, semente=1):
    campo = bolhas(regiao["area"], .03)
    campo += (ruido(LARGURA, ALTURA, 90, 4, semente) - .5) * .05
    return suave(-borda, borda, campo)


# --- Terra, mar e relevo ---

costa = bolhas(TERRA, .03) + (ruido(LARGURA, ALTURA, 300, 7, 11, .58) - .5) * .062
for x, y, r in MORDIDAS:
    costa = np.minimum(costa, np.hypot(xx - x * LARGURA, yy - y * ALTURA) / LARGURA - r + (ruido(LARGURA, ALTURA, 120, 5, 12) - .5) * .05)
ilhas = bolhas(ILHAS, .01) + (ruido(LARGURA, ALTURA, 60, 5, 13) - .5) * .022
costa = np.maximum(costa, ilhas)
contorno = costa.copy()  # sem os lagos
for x, y, rx, ry in LAGOS:
    lago = (np.hypot((xx / LARGURA - x) / rx, (yy / ALTURA - y) / ry / 1.6) - 1) * ry
    costa = np.minimum(costa, lago + (ruido(LARGURA, ALTURA, 60, 5, 14) - .5) * .014)
for c in DADOS["cidades"]:  # nenhuma cidade na água
    costa = np.maximum(costa, .02 - np.hypot(xx - c["pos"][0] * LARGURA, yy - c["pos"][1] * ALTURA) / LARGURA)
terra = suave(-.0006, .0006, costa)
seco = costa > 0
perto_da_costa = {r: borrar(terra, r) for r in (8, 22, 60, 120)}

relevo = ruido(LARGURA, ALTURA, 170, 6, 21, .42)
alto = np.zeros_like(relevo)
for crista, tamanho, _ in SERRAS:
    alto = 1 - (1 - alto) * (1 - np.exp(-np.minimum.reduce([np.hypot(xx - a[0] * LARGURA, yy - a[1] * ALTURA) for a in curva(crista, 10)]) ** 2 / (2 * (75 * tamanho) ** 2)))
altura = relevo * 42 + alto * 46 * (.6 + relevo) + suave(0, .03, costa) * 14
luz = luz_do_relevo(altura, .46)

# --- Cor do chão ---

grao = ruido(LARGURA, ALTURA, 10, 3, 31)
mancha = ruido(LARGURA, ALTURA, 240, 5, 32)
chao = np.zeros((ALTURA, LARGURA, 3), np.float32) + np.array((138, 164, 92), np.float32)
chao = misturar(chao, (176, 178, 104), suave(.45, .75, mancha))
chao = misturar(chao, (96, 142, 84), suave(.5, .25, mancha))
chao = misturar(chao, (150, 146, 122), alto * .75)

BIOMAS = {
    "floresta": (58, 110, 62), "pantano": (150, 132, 88), "gruta": (62, 124, 110), "ferro": (142, 112, 88),
    "desfiladeiro": (186, 164, 134), "ruinas": (206, 184, 116), "sombria": (62, 58, 62),
    "magma": (74, 64, 64), "cratera": (134, 142, 134), "areia": (206, 126, 84), "tundra": (222, 232, 236), "dourado": (224, 196, 112),
    "selva": (34, 104, 66), "cordilheira": (150, 152, 128), "herois": (164, 142, 96), "abismo": (62, 54, 82), "costa": (200, 188, 140),
    "planicie": (164, 182, 92), "estrelas": (116, 146, 158),
}
area = {}
for i, r in enumerate(VISIVEIS):
    area[r["id"]] = area_de(r, semente=40 + i)
    chao = misturar(chao, BIOMAS[r["bioma"]], area[r["id"]] * .92)
    chao = misturar(chao, tom(BIOMAS[r["bioma"]], .72), area[r["id"]] * suave(.5, .8, ruido(LARGURA, ALTURA, 70, 4, 60 + i)) * .6)

# Poças do pântano, garganta do desfiladeiro e lava da ruína sombria.
pantano = area["deserto_pantano_sombrio"]
poca = suave(.6, .64, ruido(LARGURA, ALTURA, 46, 3, 71)) * suave(.55, .95, pantano)
chao = misturar(chao, (92, 84, 58), suave(.54, .62, ruido(LARGURA, ALTURA, 46, 3, 71)) * pantano * .7)
chao = misturar(chao, (52, 74, 66), poca)
chao = misturar(chao, (110, 138, 118), poca * suave(.68, .74, ruido(LARGURA, ALTURA, 46, 3, 71)) * .6)
sombria = np.maximum(area["ruina_sombria_esteril"], area["terras_cinza_magma"])
veio = np.abs(ruido(LARGURA, ALTURA, 90, 5, 72) - .5)
chao = misturar(chao, (150, 52, 26), suave(.035, .008, veio) * suave(.5, .95, sombria) * .85)
chao = misturar(chao, (255, 176, 74), suave(.012, .002, veio) * suave(.6, 1., sombria))
fundo = np.minimum.reduce([np.hypot(xx - a[0] * LARGURA, yy - a[1] * ALTURA) for a in curva([(.545, .205), (.52, .2), (.5, .245), (.47, .18), (.445, .245), (.43, .25)], 24)])
fundo += (ruido(LARGURA, ALTURA, 30, 4, 73) - .5) * 26
garganta = area["desfiladeiro_almas_antigas"]
for raio, cor in ((46, (164, 132, 100)), (36, (138, 104, 78)), (26, (106, 78, 62)), (17, (64, 52, 50))):
    chao = misturar(chao, cor, suave(raio + 2, raio - 2, fundo) * suave(.1, .5, garganta))

# Ondulação da areia, e a rachadura do abismo, com uma luz roxa no fundo.
areia = area["deserto_areia_vermelha"]
chao = misturar(chao, (168, 88, 62), suave(.55, .9, .5 + .5 * np.sin(yy * .42 + ruido(LARGURA, ALTURA, 120, 3, 75) * 26)) * areia * .45)
abismo = area["abismo_sombras"]
racha = np.minimum.reduce([np.hypot(xx - a[0] * LARGURA, yy - a[1] * ALTURA) for a in curva([(.425, .6), (.4, .615), (.38, .6), (.355, .625), (.335, .605)], 24)])
racha += (ruido(LARGURA, ALTURA, 26, 4, 76) - .5) * 24
for raio, cor in ((30, (44, 38, 60)), (21, (28, 24, 42)), (11, (112, 72, 168)), (5, (186, 142, 232))):
    chao = misturar(chao, cor, suave(raio + 2, raio - 2, racha) * suave(.1, .5, abismo))

chao *= luz[..., None] * (.93 + .14 * grao)[..., None]

# Praia, e a escarpa escura onde a terra acaba.
chao = misturar(chao, (222, 206, 158), suave(.0075, .002, costa + (grao - .5) * .003) * .85)

fundo_mar = perto_da_costa[120] * .55 + perto_da_costa[60] * .45
mar = np.zeros_like(chao) + np.array((15, 45, 56), np.float32)
mar = misturar(mar, (24, 78, 88), suave(.0, .5, fundo_mar))
mar = misturar(mar, (52, 130, 130), suave(.3, .8, perto_da_costa[60]) * .8)
mar = misturar(mar, (128, 190, 176), suave(.2, .62, perto_da_costa[22]) * .65)
mar = misturar(mar, tom((18, 52, 62), .8), suave(.45, .8, ruido(LARGURA, ALTURA, 420, 5, 81)) * .5)
# Linhas de maré: cada uma segue a costa mais de longe, e com menos recorte.
longe = borrar(costa, 14)
for nivel, forca in ((-.006, .55), (-.0125, .34), (-.0205, .22), (-.03, .13)):
    onda = (costa if nivel > -.01 else longe) + (ruido(LARGURA, ALTURA, 120, 3, 82) - .5) * .004
    mar = misturar(mar, (190, 232, 222), suave(.0008, .0001, np.abs(onda - nivel)) * forca)
imagem = mar * (1 - terra[..., None]) + chao * terra[..., None]
imagem = misturar(imagem, TINTA, suave(.0013, .0003, np.abs(costa)) * .85)

# --- Desenhos ---

T = Tela(5)
d, r = T.d, T.r
E = DOBRO


def no_mapa(campo, x, y):
    i, j = int(y / E), int(x / E)
    return campo[i, j] if 0 <= i < ALTURA and 0 <= j < LARGURA else 0


for rio in RIOS:
    linha = curva([px(p) for p in rio], 30)
    torto = []
    for i, p in enumerate(linha):
        t = i / len(linha)
        q = (p[0] + math.sin(i * .35) * 5 + math.sin(i * .11 + 1) * 7, p[1] + math.cos(i * .29) * 5)
        if costa[min(int(q[1]), ALTURA - 1), min(int(q[0]), LARGURA - 1)] < -.002:
            torto.append((q[0] * E, q[1] * E, t))
            break
        torto.append((q[0] * E, q[1] * E, t))
    for folga, cor in ((5, (30, 62, 66)), (0, (66, 148, 158)), (-5, (126, 196, 196))):
        for a, b in zip(torto, torto[1:]):
            l = int(6 + 15 * a[2]) + folga
            if l > 1:
                d.line((a[0], a[1], b[0], b[1]), fill=cor, width=l)
                d.ellipse((b[0] - l / 2, b[1] - l / 2, b[0] + l / 2, b[1] + l / 2), fill=cor)
agua_doce = [(px(p)[0] * E, px(p)[1] * E) for rio in RIOS for p in curva(rio, 12)]

estradas = []
for c in DADOS["caminhos"]:
    a, b = CIDADE[c["liga"][0]]["pos"], CIDADE[c["liga"][1]]["pos"]
    estradas += [(px(p)[0] * E, px(p)[1] * E) for p in curva([a] + c["pontos"] + [b], 12)]
# A cidade é pintada acima do ponto dela, para o número e o nome da tela não a cobrirem.
ACIMA = 112
cidades = [(px(c["pos"])[0] * E, px(c["pos"])[1] * E - ACIMA * .7) for c in DADOS["cidades"]]


def livre(x, y, da_estrada=46, da_cidade=150, da_agua=34):
    return all(math.hypot(x - a, y - b) > da_estrada for a, b in estradas) and all(math.hypot(x - a, (y - b) * 1.3) > da_cidade for a, b in cidades) \
        and all(math.hypot(x - a, y - b) > da_agua for a, b in agua_doce) and no_mapa(costa, x, y) > .008


desenhos = []  # (y, função): o que está mais ao sul fica na frente


def por(y, f, *args):
    desenhos.append((y, f, args))


def espalhar(quantos, campo, minimo, distancia, **folga):
    """Pontos soltos, nunca mais perto que `distancia` um do outro, onde `campo` passa do mínimo."""
    casas, saida = {}, []
    ys, xs = np.where((campo > minimo) & seco)
    if not len(ys):
        return saida
    for _ in range(quantos):
        k = r.randrange(len(ys))
        x, y = (xs[k] + r.random()) * E, (ys[k] + r.random()) * E
        casa = (int(x / distancia), int(y / distancia))
        perto = [p for i in (-1, 0, 1) for j in (-1, 0, 1) for p in casas.get((casa[0] + i, casa[1] + j), [])]
        if any(math.hypot(x - a, y - b) < distancia for a, b in perto) or not livre(x, y, **folga):
            continue
        casas.setdefault(casa, []).append((x, y))
        saida.append((x, y))
    return saida


# Serras, do fundo para a frente: picos grandes na crista, menores em volta.
for crista, tamanho, neve in SERRAS:
    for p in curva(crista, 7):
        for k in range(3):
            x, y = px(p)
            x, y = (x + r.uniform(-34, 34)) * E, (y + r.uniform(-34, 34) + k * 14) * E
            h = r.uniform(105, 185) * tamanho * (1.0 if k == 0 else .66)
            if livre(x, y, 62, 165, 30) and livre(x, y - h * .5, 30, 120, 0):
                cor = mistura((138, 132, 124), (116, 124, 130), r.random())
                por(y, T.montanha, x, y, h * r.uniform(1.05, 1.35), h, cor, neve if h > 120 * tamanho else 0, tuple(int(v) for v in np.clip(imagem[int(min(y / E, ALTURA - 1)), int(min(x / E, LARGURA - 1))], 0, 255)))

nenhum = np.ones_like(costa)
for v in area.values():
    nenhum = nenhum * (1 - v)

# Floresta Desenfreada: mata tão fechada que as copas se tocam.
for x, y in espalhar(9000, area["floresta_desenfreada"], .45, 27, da_estrada=34, da_cidade=130, da_agua=26):
    cor = mistura((52, 112, 58), (104, 150, 62), r.random())
    if r.random() < .22:
        por(y, T.pinheiro, x, y, r.uniform(44, 62), (38, 92, 70))
    else:
        por(y, T.arvore, x, y, r.uniform(38, 58), cor)

# Gruta Prismática: copas azuladas, musgo aceso e cristais saindo da pedra.
gruta = area["gruta_floresta_prismatica"]
PRISMA = [(94, 222, 206), (240, 140, 168), (250, 206, 104), (126, 190, 246)]
for x, y in espalhar(5000, gruta, .5, 38, da_estrada=36, da_cidade=130):
    sorte = r.random()
    if sorte < .3:
        for k in (-1, 1, 0):
            por(y + k * .1, T.cristal, x + k * 17, y, r.uniform(24, 34) * (1.3 if k == 0 else .9), r.choice(PRISMA), k * .35)
    elif sorte < .48:
        por(y, T.montanha, x, y, r.uniform(70, 100), r.uniform(52, 76), (92, 110, 112), 0, (62, 110, 100))
    else:
        por(y, T.arvore, x, y, r.uniform(38, 54), mistura((48, 128, 116), (92, 176, 126), r.random()))


def boca_da_gruta(x, y, s):
    T.montanha(x, y, s * 2.3, s * 1.35, (98, 112, 116), 0, (62, 110, 100))
    for k, cor in ((.5, (22, 36, 40)), (.38, (40, 110, 106)), (.24, (150, 236, 214))):
        T.poligono([(x - s * k, y), (x - s * k * .95, y - s * k * .9), (x - s * k * .4, y - s * k * 1.55), (x + s * k * .4, y - s * k * 1.5), (x + s * k * .95, y - s * k * .85), (x + s * k, y)], cor)


por(.4 * ALTURA * E, boca_da_gruta, .662 * LARGURA * E, .41 * ALTURA * E, 84)


# Pântano: juncos, troncos mortos e dunas.
def tronco_morto(x, y, s):
    cor = (74, 62, 52)
    T.sombra(x + s * .2, y, s * .4, s * .12)
    d.line((x, y, x + s * .05, y - s * .9), fill=cor, width=max(4, int(s * .13)))
    for a, b, c, e in ((.02, -.5, -.36, -.86), (.04, -.66, .38, -1.02), (.05, -.85, -.16, -1.2), (-.17, -.67, -.4, -.62)):
        d.line((x + a * s, y + b * s, x + c * s, y + e * s), fill=cor, width=max(3, int(s * .07)))


def junco(x, y, s):
    for k in range(5):
        a = (k - 2) * .17 + r.uniform(-.05, .05)
        d.line((x + a * s * .6, y, x + a * s * 1.6, y - s * r.uniform(.7, 1.05)), fill=(86, 96, 54) if k % 2 else (120, 124, 66), width=4)


def duna(x, y, s):
    T.poligono([(x - s, y), (x - s * .4, y - s * .28), (x + s * .1, y - s * .42), (x + s * .35, y - s * .2), (x + s, y)], (190, 164, 108))
    T.poligono([(x + s * .1, y - s * .42), (x + s * .35, y - s * .2), (x + s, y), (x + s * .1, y), (x - s * .06, y - s * .16)], (142, 118, 78))


for x, y in espalhar(3200, pantano, .55, 52, da_estrada=36, da_cidade=130):
    sorte = r.random()
    if no_mapa(poca, x, y) > .3:
        por(y, junco, x, y, r.uniform(26, 38))
    elif sorte < .34:
        por(y, tronco_morto, x, y, r.uniform(40, 66))
    elif sorte < .62:
        por(y, duna, x, y, r.uniform(38, 60))
    else:
        por(y, junco, x, y, r.uniform(24, 34))


# Ruína de Ferro: torres partidas, engrenagens meio enterradas e vigas.
def engrenagem(x, y, s):
    cor = (150, 88, 54)
    T.sombra(x + s * .3, y, s, s * .25)
    pontos = []
    for k in range(25):
        a = math.pi * k / 24
        raio = s * (1.0 if k % 4 < 2 else .82)
        pontos.append((x + math.cos(a) * raio, y - math.sin(a) * raio))
    T.poligono(pontos, cor, (48, 32, 28), 4)
    T.poligono([(x + math.cos(math.pi * k / 12) * s * .68, y - math.sin(math.pi * k / 12) * s * .68) for k in range(13)], tom(cor, 1.25))
    T.poligono([(x + math.cos(math.pi * k / 12) * s * .5, y - math.sin(math.pi * k / 12) * s * .5) for k in range(13)], (58, 48, 46))
    for a in (.25, .5, .75):
        d.line((x, y, x + math.cos(math.pi * a) * s * .7, y - math.sin(math.pi * a) * s * .7), fill=cor, width=int(s * .16))


def torre_de_ferro(x, y, s):
    aco, tinta = (126, 124, 122), (42, 38, 40)
    T.sombra(x + s * .4, y, s * .7, s * .18)
    corpo = [(x - s * .3, y), (x - s * .24, y - s * 1.25), (x - s * .1, y - s * 1.5), (x + s * .02, y - s * 1.3), (x + s * .12, y - s * 1.66), (x + s * .24, y - s * 1.1), (x + s * .3, y)]
    T.poligono(corpo, aco, tinta, 4)
    T.poligono([(x + s * .04, y), (x + s * .03, y - s * 1.3), (x + s * .12, y - s * 1.62), (x + s * .22, y - s * 1.1), (x + s * .28, y)], tom(aco, .6))
    for k in (.3, .62, .94):
        d.line((x - s * .28, y - s * k, x + s * .28, y - s * k), fill=(158, 92, 56), width=int(s * .09))
    d.rectangle((x - s * .14, y - s * .84, x - s * .04, y - s * .72), fill=(118, 232, 220))
    d.line((x - s * .2, y - s * 1.1, x - s * .62, y - s * .84, x - s * .6, y - s * .6), fill=tinta, width=int(s * .07))


ferro = area["ruina_ferro_divindade"]
for x, y in espalhar(2200, ferro, .45, 68, da_estrada=44, da_cidade=140):
    sorte = r.random()
    if sorte < .36:
        por(y, torre_de_ferro, x, y, r.uniform(58, 92))
    elif sorte < .6:
        por(y, engrenagem, x, y, r.uniform(32, 54))
    else:
        por(y, T.montanha, x, y, r.uniform(54, 80), r.uniform(28, 44), (136, 108, 88), 0, (136, 108, 86))


# Desfiladeiro: mesas de camadas e lápides na borda.
def mesa(x, y, l, h):
    T.ds.polygon([(x, y - h * .4), (x + l * .9, y), (x - l * .2, y + h * .1)], fill=255)
    camadas = [(198, 170, 132), (172, 134, 98), (204, 178, 142), (152, 114, 86)]
    for k in range(4):
        a, b = k / 4, (k + 1) / 4
        la, lb = l * (.5 - .14 * a), l * (.5 - .14 * b)
        T.poligono([(x - la, y - h * a), (x - lb, y - h * b), (x + lb, y - h * b), (x + la, y - h * a)], camadas[k])
        T.poligono([(x + la * .1, y - h * a), (x + lb * .16, y - h * b), (x + lb, y - h * b), (x + la, y - h * a)], tom(camadas[k], .66))
    topo = l * .36
    T.poligono([(x - topo, y - h), (x - topo * .7, y - h * 1.14), (x + topo * .75, y - h * 1.12), (x + topo, y - h)], (222, 198, 160), (66, 50, 44), 3)
    d.line([(x - l * .5, y), (x - topo, y - h)], fill=(66, 50, 44), width=4)
    d.line([(x + topo, y - h), (x + l * .5, y)], fill=(66, 50, 44), width=4)


def lapide(x, y, s):
    T.sombra(x + s * .3, y, s * .5, s * .15)
    T.poligono([(x - s * .3, y), (x - s * .3, y - s * .6), (x - s * .12, y - s * .85), (x + s * .12, y - s * .85), (x + s * .3, y - s * .6), (x + s * .3, y)], (176, 184, 180), (52, 50, 52), 3)
    d.line((x, y - s * .68, x, y - s * .3), fill=(84, 90, 92), width=4)
    d.line((x - s * .14, y - s * .54, x + s * .14, y - s * .54), fill=(84, 90, 92), width=4)


for x, y in espalhar(2600, garganta, .45, 66, da_estrada=46, da_cidade=140):
    if no_mapa(fundo, x, y) < 40:
        continue
    if r.random() < .68:
        por(y, mesa, x, y, r.uniform(70, 124), r.uniform(44, 86))
    else:
        por(y, lapide, x, y, r.uniform(26, 38))


# Glórias Passadas: colunas, arcos e um aqueduto partido.
MARMORE = (232, 222, 194)


def coluna(x, y, s, inteira=True):
    h = s * (1.35 if inteira else .7)
    T.sombra(x + s * .25, y, s * .45, s * .13)
    T.poligono([(x - s * .24, y), (x - s * .24, y - s * .12), (x - s * .16, y - s * .12), (x - s * .15, y - h), (x + s * .15, y - h + (0 if inteira else s * .2)), (x + s * .16, y - s * .12), (x + s * .24, y - s * .12), (x + s * .24, y)], MARMORE, (70, 58, 44), 3)
    d.rectangle((x + s * .03, y - h + s * .2, x + s * .14, y - s * .12), fill=tom(MARMORE, .7))
    if inteira:
        T.poligono([(x - s * .27, y - h), (x - s * .22, y - h - s * .16), (x + s * .22, y - h - s * .16), (x + s * .27, y - h)], MARMORE, (70, 58, 44), 3)


def arcos(x, y, s, n):
    """Aqueduto: o último vão já caiu."""
    l = s * .82
    T.sombra(x + n * l * .5, y, n * l * .6, s * .14)
    for k in range(n + 1):
        h = s * (1.2 if k < n else .62)
        T.poligono([(x + k * l - s * .13, y), (x + k * l - s * .13, y - h), (x + k * l + s * .13, y - h + (0 if k < n else s * .14)), (x + k * l + s * .13, y)], MARMORE, (70, 58, 44), 3)
        d.rectangle((x + k * l + s * .02, y - h + s * .16, x + k * l + s * .11, y - 3), fill=tom(MARMORE, .7))
    for k in range(n - 1):
        a, b = x + k * l, x + (k + 1) * l
        meio, raio = (a + b) / 2, l / 2 - s * .13
        arco = [(meio + math.cos(t) * raio, y - s * 1.0 - math.sin(t) * raio * .8) for t in np.linspace(math.pi, 0, 9)]
        T.poligono([(a, y - s * 1.52), (b, y - s * 1.52), (b, y - s)] + arco[::-1] + [(a, y - s)], MARMORE, (70, 58, 44), 3)
        d.line((a, y - s * 1.4, b, y - s * 1.4), fill=tom(MARMORE, .74), width=4)


ruinas = area["ruinas_glorias_passadas"]
for x, y in espalhar(2600, ruinas, .45, 66, da_estrada=42, da_cidade=140):
    sorte = r.random()
    if sorte < .14:
        por(y, arcos, x, y, r.uniform(58, 78), r.choice((2, 3)))
    elif sorte < .62:
        por(y, coluna, x, y, r.uniform(50, 70), r.random() < .6)
    else:
        por(y, T.arvore, x, y, r.uniform(30, 42), (164, 156, 74))


# Ruína Sombria: agulhas de basalto, vulcões e árvores queimadas.
def vulcao(x, y, s):
    T.montanha(x, y, s * 1.9, s, (78, 68, 70), 0, (58, 54, 58), (22, 18, 22))
    T.poligono([(x - s * .2, y - s * .86), (x - s * .09, y - s * 1.0), (x + s * .1, y - s * 1.0), (x + s * .2, y - s * .84), (x + s * .05, y - s * .78)], (255, 178, 82), (70, 24, 18), 4)
    d.line([(x - s * .02, y - s * .82), (x + s * .05, y - s * .6), (x - s * .03, y - s * .42), (x + s * .07, y - s * .18)], fill=(240, 104, 44), width=int(s * .08), joint="curve")
    for k in range(26):  # fumaça levada pelo vento, mais rala quanto mais longe
        t = k / 25
        a, b = x + s * (.04 + 1.25 * t ** 1.25) + r.uniform(-.1, .1) * s * (.3 + t), y - s * (1.04 + .95 * t ** .8) + r.uniform(-.12, .12) * s * (.3 + t)
        raio = s * (.07 + .17 * t) * r.uniform(.8, 1.25)
        cinza = r.randint(128, 176)
        fumaca.append((a, b, raio, cinza, int(150 * (1 - t) ** .8) + 20))


fumaca = []
for x, y in espalhar(2600, sombria, .5, 58, da_estrada=42, da_cidade=140):
    if r.random() < .6:
        h = r.uniform(50, 104)
        por(y, T.montanha, x, y, h * r.uniform(.55, .8), h, (84, 76, 82), 0, (56, 52, 56), (22, 18, 24))
    else:
        por(y, tronco_morto, x, y, r.uniform(34, 52))
for x, y, s in ((.187, .372, 112), (.208, .425, 84), (.345, .155, 104), (.374, .135, 80)):
    por(y * ALTURA * E, vulcao, x * LARGURA * E, y * ALTURA * E, s)

# Biomas da lista C do autor.
NEVE = (226, 236, 240)


def pinheiro_nevado(x, y, s):
    T.pinheiro(x, y, s, (54, 96, 96))
    for base, alto, meia in ((.22, .7, .5), (.62, .66, .4), (1.0, .66, .28)):
        topo, pe, m = y - (base + alto) * s, y - base * s, meia * s * .82
        T.poligono([(x, topo), (x + m * .1, pe - s * .2), (x - m * .2, pe - s * .12), (x - m * .9, pe - s * .03)], NEVE)


def cacto(x, y, s):
    verde, tinta = (86, 130, 74), (36, 52, 36)
    T.sombra(x + s * .3, y, s * .5, s * .13)
    for folga, cor in ((6, tinta), (0, verde)):
        l = int(s * .2) + folga
        d.line((x, y, x, y - s), fill=cor, width=l)
        d.line((x, y - s * .35, x - s * .34, y - s * .35, x - s * .34, y - s * .7), fill=cor, width=l, joint="curve")
        d.line((x, y - s * .5, x + s * .32, y - s * .5, x + s * .32, y - s * .86), fill=cor, width=l, joint="curve")


def costela(x, y, s):
    T.sombra(x, y, s, s * .2)
    for k in range(5):
        a, h = x + (k - 2) * s * .36, s * (1.0 - abs(k - 2) * .16)
        d.arc((a - s * .22, y - h, a + s * .34, y + h * .5), 180, 290, fill=(54, 42, 38), width=11)
        d.arc((a - s * .22, y - h, a + s * .34, y + h * .5), 180, 290, fill=(238, 226, 200), width=6)


def espada_fincada(x, y, s):
    T.sombra(x + s * .3, y, s * .4, s * .1)
    g = r.uniform(-.22, .22)
    for folga, cor in ((6, (44, 36, 36)), (0, (190, 194, 190))):
        d.line((x, y, x + g * s, y - s * .8), fill=cor, width=7 + folga)
        d.line((x + g * s * .8 - s * .2, y - s * .66 - g * s * .1, x + g * s * .8 + s * .2, y - s * .66 + g * s * .1), fill=cor if folga else (150, 104, 62), width=7 + folga)
        d.line((x + g * s * .84, y - s * .7, x + g * s * 1.1, y - s * .94), fill=cor if folga else (104, 70, 50), width=7 + folga)


def estandarte(x, y, s, cor):
    T.sombra(x + s * .3, y, s * .4, s * .1)
    d.line((x, y, x, y - s * 1.3), fill=(60, 44, 38), width=7)
    T.poligono([(x, y - s * 1.28), (x + s * .62, y - s * 1.16), (x + s * .5, y - s * .96), (x + s * .66, y - s * .8), (x + s * .3, y - s * .74), (x + s * .24, y - s * .58), (x, y - s * .66)], cor, (44, 32, 32), 3)


def tenda(x, y, s, cor):
    T.sombra(x + s * .4, y, s * .8, s * .2)
    T.poligono([(x - s * .7, y), (x, y - s), (x + s * .1, y)], tom(cor, 1.15), (48, 36, 32), 3)
    T.poligono([(x + s * .1, y), (x, y - s), (x + s * .75, y - s * .08)], tom(cor, .7), (48, 36, 32), 3)
    T.poligono([(x - s * .36, y), (x - s * .12, y - s * .6), (x - s * .06, y)], (44, 34, 34))


def naufragio(x, y, s):
    T.sombra(x + s * .2, y, s, s * .22)
    T.poligono([(x - s, y - s * .5), (x - s * .5, y - s * .3), (x + s * .5, y - s * .42), (x + s * .9, y - s * .8), (x + s * .7, y), (x - s * .7, y + s * .08)], (110, 78, 58), (38, 28, 28), 4)
    for k in (-.55, -.2, .15, .48):
        d.line((x + k * s, y - s * .32, x + k * s * .9, y), fill=(62, 44, 38), width=5)
    d.line((x - s * .1, y - s * .34, x + s * .28, y - s * 1.2), fill=(62, 44, 38), width=8)
    T.poligono([(x + s * .2, y - s * 1.0), (x + s * .68, y - s * .86), (x + s * .4, y - s * .7), (x + s * .5, y - s * .52), (x + s * .1, y - s * .7)], (214, 206, 186), (60, 50, 46), 3)


def sortear(campo, distancia, pesos, quantos=3200, da_cidade=135):
    """Enche o bioma: cada peça é (peso, função do ponto)."""
    for x, y in espalhar(quantos, campo, .45, distancia, da_estrada=42, da_cidade=da_cidade):
        sorte = r.random() * sum(p[0] for p in pesos)
        for peso, faz in pesos:
            sorte -= peso
            if sorte <= 0:
                faz(x, y)
                break


u = r.uniform
sortear(areia, 62, [(3, lambda x, y: por(y, duna, x, y, u(36, 58))), (2, lambda x, y: por(y, cacto, x, y, u(34, 50))), (1, lambda x, y: por(y, costela, x, y, u(32, 46))),
    (2, lambda x, y: por(y, T.montanha, x, y, u(70, 110), u(44, 70), (190, 104, 70), 0, (196, 116, 78)))])
sortear(area["tundra_congelada"], 46, [(6, lambda x, y: por(y, pinheiro_nevado, x, y, u(40, 58))), (2, lambda x, y: por(y, T.montanha, x, y, u(80, 120), u(60, 100), (132, 148, 164), .7, NEVE)),
    (2, lambda x, y: por(y, T.cristal, x, y, u(22, 34), (150, 212, 238), u(-.3, .3)))])
sortear(area["lago_fortuna_cratera_morte"], 52, [(3, lambda x, y: por(y, T.montanha, x, y, u(60, 96), u(40, 74), (124, 130, 128), 0, (128, 136, 128))),
    (3, lambda x, y: por(y, T.cristal, x, y, u(26, 42), r.choice([(250, 206, 104), (126, 220, 226)]), u(-.35, .35))), (1, lambda x, y: por(y, tronco_morto, x, y, u(34, 48)))])
sortear(area["selva_esmeralda"], 32, [(5, lambda x, y: por(y, T.arvore, x, y, u(50, 86), mistura((22, 108, 62), (66, 160, 78), r.random()))), (2, lambda x, y: por(y, junco, x, y, u(30, 44))),
    (1, lambda x, y: por(y, T.arvore, x, y, u(36, 50), (196, 92, 116)))], 6000)
sortear(area["cordilheira_ventosa"], 66, [(5, lambda x, y: por(y, T.montanha, x, y, u(100, 150), u(84, 144), mistura((132, 130, 120), (120, 126, 134), r.random()), .3, (146, 150, 122))),
    (2, lambda x, y: por(y, T.pinheiro, x, y, u(38, 54), (74, 116, 84)))])
sortear(area["planicie_herois_caidos"], 54, [(5, lambda x, y: por(y, espada_fincada, x, y, u(38, 60))), (2, lambda x, y: por(y, estandarte, x, y, u(46, 62), r.choice([(150, 54, 50), (74, 88, 122), (120, 104, 72)]))),
    (1, lambda x, y: por(y, lapide, x, y, u(26, 36))), (1, lambda x, y: por(y, tronco_morto, x, y, u(38, 54)))])
sortear(abismo * (racha > 34), 54, [(5, lambda x, y: por(y, T.montanha, x, y, u(44, 74), u(60, 116), (80, 72, 98), 0, (56, 50, 74), (20, 16, 28))),
    (2, lambda x, y: por(y, T.cristal, x, y, u(24, 38), (164, 112, 226), u(-.3, .3))), (1, lambda x, y: por(y, tronco_morto, x, y, u(36, 54)))])
sortear(area["penhascos_dourados"], 60, [(4, lambda x, y: por(y, T.montanha, x, y, u(84, 130), u(62, 104), (216, 178, 92), 0, (216, 188, 108))), (2, lambda x, y: por(y, coluna, x, y, u(44, 58), r.random() < .7)),
    (2, lambda x, y: por(y, T.arvore, x, y, u(32, 44), (198, 156, 66)))])
sortear(area["costa_tempestades"], 64, [(2, lambda x, y: por(y, naufragio, x, y, u(46, 64))), (4, lambda x, y: por(y, T.montanha, x, y, u(50, 84), u(34, 64), (108, 118, 122), 0, (186, 178, 138))),
    (2, lambda x, y: por(y, junco, x, y, u(28, 40))), (2, lambda x, y: por(y, tronco_morto, x, y, u(36, 52)))])
sortear(area["planicie_secondil"], 70, [(2, lambda x, y: por(y, tenda, x, y, u(38, 52), r.choice([(150, 92, 62), (124, 98, 72)]))), (1, lambda x, y: por(y, estandarte, x, y, u(44, 58), (164, 52, 44))),
    (3, lambda x, y: por(y, junco, x, y, u(24, 34))), (3, lambda x, y: por(y, T.arvore, x, y, u(32, 46), (144, 168, 70)))])
sortear(area["planicie_estrelas"], 62, [(4, lambda x, y: por(y, T.cristal, x, y, u(28, 48), r.choice([(150, 190, 255), (196, 232, 255), (236, 222, 150)]), u(-.5, .5))), (2, lambda x, y: por(y, coluna, x, y, u(46, 60), r.random() < .5)),
    (3, lambda x, y: por(y, T.pinheiro, x, y, u(38, 54), (74, 112, 134)))])

# O resto do continente: bosques, morros e capões soltos.
bosque = suave(.52, .62, ruido(LARGURA, ALTURA, 150, 5, 91)) * (nenhum > .8) * (alto < .7)
for x, y in espalhar(9000, bosque, .5, 38, da_estrada=40, da_cidade=150):
    if r.random() < .4 or no_mapa(alto, x, y) > .2:
        por(y, T.pinheiro, x, y, r.uniform(38, 54), mistura((44, 100, 78), (70, 116, 74), r.random()))
    else:
        por(y, T.arvore, x, y, r.uniform(32, 48), mistura((82, 134, 66), (132, 160, 74), r.random()))
for x, y in espalhar(260, (nenhum > .85) * (1 - bosque) * (alto < .4), .5, 150, da_estrada=60, da_cidade=170):
    h = r.uniform(26, 44)
    por(y, T.montanha, x, y, h * 2.6, h, (150, 160, 102), 0, tuple(int(v) for v in np.clip(imagem[int(y / E), int(x / E)], 0, 255)), (74, 88, 60))

# Cidades: cada uma com o visual que o autor descreveu.
MADEIRA, ESCURA, BRANCO, TRACO = (150, 106, 68), (88, 62, 48), (238, 234, 222), (44, 34, 34)
PEDRA = (206, 198, 182)


def lavoura(x, y, s):
    cores = [(196, 176, 92), (142, 160, 76), (176, 148, 84), (116, 146, 78)]
    for i in range(3):
        for j in range(2):
            a, b = x + (i - 1.5) * s + j * s * .22, y + (j - 1) * s * .56
            T.poligono([(a, b), (a + s * .9, b), (a + s * 1.1, b + s * .48), (a + s * .2, b + s * .48)], r.choice(cores), (84, 92, 54), 3)
            for k in (.25, .5, .75):
                d.line((a + s * .9 * k, b + 3, a + s * (.9 * k + .2), b + s * .48 - 3), fill=(104, 108, 58), width=3)


def oval(x, y, l, h, cor, traco=TRACO):
    d.ellipse((x - l, y - h, x + l, y + h), fill=cor, outline=traco, width=4)


def bloco(x, y, l, h, cor):
    """Parede com a direita na sombra."""
    T.poligono([(x - l / 2, y), (x - l / 2, y - h), (x + l / 2, y - h), (x + l / 2, y)], cor, TRACO, 3)
    d.rectangle((x + l * .12, y - h + 3, x + l / 2 - 3, y - 3), fill=tom(cor, .72))


def murada(x, y, alcance, pedra, telha, altura=24, chao=(184, 166, 132), dentro=None, torres=3, quebrada=False):
    """Muralha de trás, o que há dentro, e a muralha da frente por cima."""
    T.ds.ellipse((x - alcance, y - alcance * .4, x + alcance * 1.25, y + alcance * .62), fill=255)
    oval(x, y, alcance, alcance * .5, chao)
    for frente in (False, True):
        t = np.linspace(math.pi, 2 * math.pi, 15)
        linha = [(x + math.cos(k) * alcance, y + math.sin(k) * alcance * .5 * (-1 if frente else 1)) for k in t]
        if frente and dentro:
            dentro()
        cor = tom(pedra, 1.0 if frente else .74)
        if quebrada:
            for i in range(0, 14, 3):
                h = altura * r.uniform(.5, 1.2)
                T.poligono([linha[i], linha[i + 1], linha[min(i + 2, 14)], (linha[min(i + 2, 14)][0], linha[min(i + 2, 14)][1] - h * .4), (linha[i + 1][0], linha[i + 1][1] - h), (linha[i][0], linha[i][1] - h * .7)], cor, TRACO, 3)
        else:
            T.poligono(linha + [(a, b - altura) for a, b in linha[::-1]], cor, TRACO, 3)
            for a, b in linha[::torres]:
                T.torre(a, b + 3, 17, altura + 18, telha, pedra, ponta=frente)
    if not quebrada:
        d.rectangle((x - 13, y + alcance * .5 - 22, x + 13, y + alcance * .5), fill=(52, 40, 36))


def casario(x, y, alcance, telhas, s=27, parede=(226, 212, 186), vago=.34):
    """Casas soltas em volta de um centro que fica livre para o que marca a cidade."""
    lugares = []
    for _ in range(160):
        a, b = r.uniform(-.84, .84) * alcance, r.uniform(-.34, .42) * alcance
        if (a / alcance) ** 2 + (b / alcance / .5) ** 2 < .74 and (abs(a) > alcance * vago or b > alcance * .2) and all(math.hypot(a - e, (b - f) * 1.7) > s * 1.1 for e, f in lugares):
            lugares.append((a, b))
    for a, b in sorted(lugares, key=lambda q: q[1]):
        T.casa(x + a, y + b + 8, s * r.uniform(.88, 1.1), r.choice(telhas), parede)


def moinho(x, y, s, giro):
    T.torre(x, y, s * .5, s, (150, 74, 54), BRANCO)
    for k in range(4):
        t = giro + k * math.pi / 2
        a, b, c, e = x, y - s * 1.1, math.cos(t), math.sin(t)
        T.poligono([(a, b), (a + c * s * .85, b + e * s * .85), (a + c * s * .85 - e * s * .2, b + e * s * .85 + c * s * .2), (a + c * s * .15 - e * s * .2, b + e * s * .15 + c * s * .2)], (246, 238, 216), (70, 54, 46), 3)


def palmeira(x, y, s):
    d.line((x, y, x + s * .12, y - s * .8), fill=(112, 82, 54), width=8)
    for k in (-2.9, -2.3, -1.6, -.9, -.2):
        d.line((x + s * .12, y - s * .8, x + s * .12 + math.cos(k) * s * .5, y - s * .8 + math.sin(k) * s * .34), fill=(40, 88, 54), width=12)
        d.line((x + s * .12, y - s * .8, x + s * .12 + math.cos(k) * s * .46, y - s * .82 + math.sin(k) * s * .34), fill=(86, 152, 78), width=6)


def barraca(x, y, s, cor):
    """Toldo listrado."""
    bloco(x, y, s * .9, s * .4, (196, 164, 120))
    for k in range(4):
        T.poligono([(x - s * .6 + k * s * .3, y - s * .34), (x - s * .4 + k * s * .2, y - s * .8), (x - s * .2 + k * s * .2, y - s * .8), (x - s * .3 + k * s * .3, y - s * .34)], cor if k % 2 else BRANCO, TRACO, 2)


def fogueira(x, y, s, cor=(250, 150, 60)):
    T.poligono([(x - s * .4, y), (x - s * .3, y - s * .6), (x, y - s * 1.3), (x + s * .3, y - s * .6), (x + s * .4, y)], cor, tom(cor, .4), 3)
    T.poligono([(x - s * .2, y), (x, y - s * .7), (x + s * .2, y)], tom(cor, 1.6))


def firstia(x, y):
    lavoura(x - 112, y + 44, 36)
    lavoura(x + 116, y + 44, 36)

    def dentro():
        casario(x, y, 92, [(184, 84, 62), (204, 112, 70), (92, 116, 140)])
        bloco(x, y - 4, 62, 42, (214, 190, 150))  # a guilda
        T.poligono([(x - 42, y - 42), (x - 22, y - 92), (x + 22, y - 92), (x + 42, y - 42)], (79, 98, 140), TRACO, 4)
        oval(x, y + 18, 15, 8, (110, 196, 204))
        estandarte(x + 4, y - 88, 34, (196, 72, 58))
    murada(x, y, 92, PEDRA, (79, 98, 140), 18, dentro=dentro)


def secondil(x, y):
    casario(x, y, 84, [(150, 92, 58), (126, 84, 58), (168, 116, 70)], parede=(188, 148, 104), vago=.2)
    for k in np.linspace(0, math.pi, 25):  # estacas na frente
        a, b = x + math.cos(k) * 94, y + math.sin(k) * 46
        T.poligono([(a - 6, b), (a - 6, b - 26), (a, b - 38), (a + 6, b - 26), (a + 6, b)], MADEIRA, ESCURA, 3)
    for a, b in ((-90, 4), (90, 4), (-6, -14)):  # torres de vigia sobre pernas
        for k in (-14, 14):
            d.line((x + a + k, y + b, x + a + k * .6, y + b - 66), fill=ESCURA, width=8)
        d.line((x + a - 12, y + b - 12, x + a + 9, y + b - 46, x + a - 9, y + b - 46, x + a + 12, y + b - 12), fill=ESCURA, width=5)
        bloco(x + a, y + b - 60, 36, 22, MADEIRA)
        T.poligono([(x + a - 28, y + b - 80), (x + a, y + b - 110), (x + a + 28, y + b - 80)], (178, 76, 60), TRACO, 3)


def thirdrema(x, y):
    def dentro():
        casario(x, y, 92, [(66, 130, 136), (84, 104, 150), (196, 140, 76)], vago=.3)
        for a, cor in ((-24, (66, 130, 136)), (26, (120, 90, 150))):
            T.torre(x + a, y - 2, 28, 72, cor)
    murada(x, y, 94, (196, 196, 188), (66, 130, 136), 20, dentro=dentro)
    for folga, cor in ((8, (40, 70, 76)), (0, (86, 186, 196))):  # os canais saem pela frente, em três
        for a in (-62, 0, 62):
            d.line((x + a * .4, y + 8, x + a * .7, y + 40, x + a, y + 74), fill=cor, width=15 + folga, joint="curve")
    d.arc((x - 24, y + 34, x + 24, y + 78), 180, 360, fill=TRACO, width=14)
    d.arc((x - 22, y + 36, x + 22, y + 76), 180, 360, fill=(222, 214, 196), width=8)


def fourfolkshire(x, y):
    sombria = (128, 130, 142)

    def dentro():
        casario(x, y, 84, [(74, 78, 96), (88, 84, 104)], parede=(160, 158, 164))
        bloco(x, y + 4, 50, 92, tom(sombria, 1.15))  # campanário
        T.poligono([(x - 34, y - 86), (x, y - 140), (x + 34, y - 86)], (74, 78, 96), TRACO, 4)
        d.rectangle((x - 15, y - 78, x + 15, y - 40), fill=(36, 36, 44))
        T.poligono([(x - 12, y - 46), (x - 8, y - 68), (x + 8, y - 68), (x + 12, y - 46)], (222, 160, 72), (90, 58, 30), 3)
    murada(x, y, 88, sombria, (74, 78, 96), 36, (118, 116, 116), dentro)


def fivelle(x, y):
    def dentro():
        casario(x, y, 112, [(206, 158, 66), (184, 84, 62), (150, 72, 84)], s=25, vago=.3)
        bloco(x, y + 4, 88, 50, (230, 212, 172))  # casa de leilão
        oval(x, y - 50, 40, 32, (222, 172, 70))
        d.rectangle((x - 44, y - 50, x + 44, y - 42), fill=(230, 212, 172))
        T.torre(x - 50, y + 4, 20, 76, (206, 158, 66))
        T.torre(x + 50, y + 4, 20, 76, (206, 158, 66))
    murada(x, y, 112, (222, 208, 178), (206, 158, 66), 24, dentro=dentro, torres=2)
    for a, cor in ((-78, (196, 72, 58)), (-40, (70, 120, 160)), (44, (214, 150, 60)), (82, (110, 140, 76))):
        barraca(x + a, y + 78 - abs(a) * .16, 32, cor)


def sixenveldt(x, y):
    for k, (l, h) in enumerate(((112, 40), (82, 34), (48, 30))):  # degraus de rocha
        b = y + 44 - k * 36
        T.poligono([(x - l, b), (x - l * .9, b - h), (x + l * .88, b - h), (x + l, b)], tom((158, 142, 122), 1 + k * .08), TRACO, 4)
        T.poligono([(x + l * .2, b), (x + l * .24, b - h + 4), (x + l * .86, b - h + 4), (x + l * .96, b - 2)], tom((158, 142, 122), .74))
        for a in np.arange(-l * .66, l * .7, 36):
            T.casa(x + a, b - h + 4, 25, r.choice([(158, 96, 62), (184, 84, 62)]))
    d.line([(x - 104 + k * 9, y - 6 + 16 * math.sin(k / 6 * math.pi)) for k in range(7)], fill=ESCURA, width=6)
    moinho(x - 86, y + 2, 62, .5)
    moinho(x + 84, y + 2, 62, .2)
    moinho(x + 2, y - 48, 76, .8)


def sevanseble(x, y):
    oval(x, y, 110, 50, (226, 190, 128), (150, 104, 70))
    arcos(x - 104, y - 18, 46, 4)
    oval(x + 8, y + 20, 46, 19, (74, 172, 180), (60, 110, 84))
    for a, b, cor in ((-76, 20, (214, 92, 72)), (-38, -4, (232, 178, 70)), (40, -6, (92, 120, 170)), (82, 14, (186, 84, 130)), (-44, 48, (80, 150, 140)), (56, 50, (214, 118, 72))):
        tenda(x + a, y + b, 38, cor)
    for a, b in ((-20, 12), (52, 20), (-96, 44), (98, 42)):
        palmeira(x + a, y + b, 52)


def eighthold(x, y):
    T.montanha(x, y + 46, 250, 150, (104, 96, 98), 0, (118, 108, 100), (30, 26, 30))
    oval(x, y - 34, 78, 32, (58, 48, 50))  # a cratera
    oval(x, y - 28, 64, 22, (120, 92, 80))
    casario(x, y - 28, 62, [(122, 122, 138), (96, 90, 100)], s=22, parede=(170, 150, 134), vago=.3)
    for a, h in ((-44, 66), (-14, 92), (18, 80), (46, 60)):
        bloco(x + a, y - 18, 17, h, (142, 104, 88))
        d.rectangle((x + a - 10, y - 24 - h, x + a + 10, y - 16 - h), fill=(74, 58, 54))
        for k in range(7):
            fumaca.append((x + a + k * 8, y - 30 - h - k * 11, 10 + k * 3.4, 120, 130 - k * 16))
    T.poligono([(x - 20, y + 46), (x - 20, y + 14), (x, y - 2), (x + 20, y + 14), (x + 20, y + 46)], (48, 36, 36), TRACO, 4)
    fogueira(x, y + 44, 22)


def neenesshill(x, y):
    copas = ((-78, 20, 150), (78, 24, 146), (0, 44, 176))
    for a, b, h in copas:
        T.sombra(x + a + 24, y + b, 60, 18)
        T.poligono([(x + a - 26, y + b), (x + a - 13, y + b - 30), (x + a - 11, y + b - h * .7), (x + a + 11, y + b - h * .7), (x + a + 13, y + b - 30), (x + a + 28, y + b)], (118, 84, 58), TRACO, 4)
        for k, l, e in ((-.36, 0, .8), (.36, 0, .8), (0, -.24, .96)):
            T.bola(x + a + k * 86, y + b - h * .76 + l * 86, 46 * e + 5, (18, 50, 34))
            T.bola(x + a + k * 86, y + b - h * .76 + l * 86, 46 * e, (46, 122, 68))
            T.bola(x + a + k * 86 - 9, y + b - h * .76 + l * 86 - 10, 31 * e, (84, 162, 82))
        T.casa(x + a, y + b - h * .36, 34, (196, 140, 76))
    for a, b in ((-62, 4), (62, 8)):
        d.line([(x + a * (1 - k / 6), y - 22 + (k / 6) * 8 + 16 * math.sin(k / 6 * math.pi)) for k in range(7)], fill=(226, 196, 140), width=7)
    for _ in range(26):
        T.bola(x + u(-120, 120), y + u(-120, 30), 4, (252, 236, 130))


def tenverdt(x, y):
    casario(x, y + 14, 92, [(74, 96, 110), (92, 72, 62)], parede=(140, 104, 76), vago=.1)
    for a in (-70, -24, 24, 70):  # docas para o lago, ao norte
        d.line((x + a, y - 20, x + a * 1.06, y - 82), fill=TRACO, width=18)
        d.line((x + a, y - 20, x + a * 1.06, y - 82), fill=MADEIRA, width=11)
    for a, lado in ((-48, -1), (50, 1)):  # guindastes
        d.line((x + a, y + 6, x + a, y - 96), fill=TRACO, width=14)
        d.line((x + a, y + 6, x + a, y - 96), fill=(176, 126, 74), width=8)
        d.line((x + a - lado * 22, y - 84, x + a + lado * 58, y - 122), fill=TRACO, width=12)
        d.line((x + a - lado * 22, y - 84, x + a + lado * 58, y - 122), fill=(176, 126, 74), width=6)
        d.line((x + a + lado * 56, y - 120, x + a + lado * 56, y - 74), fill=TRACO, width=4)
        bloco(x + a + lado * 56, y - 56, 22, 20, (196, 140, 76))
    navio(x, y - 92, 36)


def eleventar(x, y):
    cinza = (188, 192, 206)

    def dentro():
        casario(x, y, 92, [(96, 104, 134), (116, 120, 148)], parede=(204, 206, 214), vago=.5)
        for a, h in ((-38, 84), (38, 84), (-20, 112), (20, 112)):
            T.torre(x + a, y + 4, 19, h, (96, 104, 134), cinza)
        T.torre(x, y + 8, 32, 128, (96, 104, 134), tom(cinza, 1.1))
        oval(x, y - 50, 11, 11, (126, 200, 236))
    murada(x, y, 94, cinza, (96, 104, 134), 24, (150, 152, 160), dentro)
    bloco(x + 88, y + 52, 46, 28, cinza)  # observatório
    d.pieslice((x + 64, y - 2, x + 112, y + 46), 180, 360, fill=(116, 168, 186), outline=TRACO, width=4)
    d.line((x + 90, y + 14, x + 118, y - 16), fill=(60, 60, 76), width=10)


def twelvemuth(x, y):
    def dentro():
        for a, b, l in ((-50, -4, 60), (50, -2, 60), (0, 26, 92)):  # salões compridos
            bloco(x + a, y + b, l, 24, (132, 98, 72))
            T.poligono([(x + a - l * .62, y + b - 18), (x + a - l * .5, y + b - 62), (x + a + l * .5, y + b - 62), (x + a + l * .62, y + b - 18)], (104, 82, 70), TRACO, 4)
            T.poligono([(x + a - l * .55, y + b - 42), (x + a - l * .5, y + b - 62), (x + a + l * .5, y + b - 62), (x + a + l * .55, y + b - 42), (x + a + l * .2, y + b - 34), (x + a - l * .1, y + b - 44), (x + a - l * .3, y + b - 34)], NEVE)
            for k in (-1, 1):
                d.line((x + a + k * l * .5, y + b - 60, x + a + k * l * .64, y + b - 82), fill=ESCURA, width=8)
    murada(x, y, 98, (140, 148, 156), (132, 150, 164), 34, (206, 214, 218), dentro, torres=7)
    for a, b in ((-98, -32), (98, -32), (-50, 76), (50, 76)):
        fogueira(x + a, y + b, 27)


def thirteed(x, y):
    def dentro():
        casario(x, y, 90, [(150, 60, 56), (126, 110, 92)], parede=(178, 164, 140), vago=.34)
        T.poligono([(x - 30, y + 6), (x - 30, y - 84), (x - 12, y - 66), (x, y - 96), (x + 12, y - 52), (x + 30, y - 40), (x + 30, y + 6)], (176, 166, 146), TRACO, 4)
        d.rectangle((x + 4, y - 40, x + 26, y + 2), fill=(126, 118, 104))
        for k in (-44, -14):  # andaime da obra
            d.line((x + k, y + 8, x + k, y - 70), fill=MADEIRA, width=6)
        d.line((x - 50, y - 36, x - 8, y - 36), fill=MADEIRA, width=7)
    murada(x, y, 96, (176, 166, 146), (150, 60, 56), 38, (150, 132, 102), dentro, quebrada=True)
    for a, b in ((-92, 6), (92, 6), (-44, 58), (50, 58)):
        estandarte(x + a, y + b, 58, (164, 48, 46))


def fourtean(x, y):
    basalto = (70, 66, 82)
    for a, l, h in ((-84, 64, 118), (84, 64, 128), (-34, 62, 158), (34, 62, 170)):
        bloco(x + a, y + 46, l, h, tom(basalto, 1.1))
        for k in (-.3, 0, .3):
            d.line((x + a + k * l, y + 44, x + a + k * l, y + 50 - h), fill=tom(basalto, .6), width=4)
        for k in range(int(h / 42)):
            for lado in (-.22, .22):
                d.rectangle((x + a + lado * l - 5, y + 22 - k * 40, x + a + lado * l + 5, y + 36 - k * 40), fill=(206, 152, 250))
        T.torre(x + a, y + 48 - h, 24, 34, (116, 80, 158), tom(basalto, 1.3))
    for b in (-34, 4):  # pontes de corrente
        d.line([(x - 84 + k * 28, y + b + 18 * math.sin(k / 6 * math.pi)) for k in range(7)], fill=(24, 20, 30), width=11)
        d.line([(x - 84 + k * 28, y + b + 18 * math.sin(k / 6 * math.pi)) for k in range(7)], fill=(176, 172, 190), width=5)
    for a in (-104, 0, 104):
        fogueira(x + a, y + 54, 25, (170, 96, 236))


def fifticia(x, y):
    OURO = (226, 178, 72)
    for k in (-34, 12, 54):
        d.line((x - 110, y + k, x - 224, y + k + 12), fill=(60, 44, 38), width=18)
        d.line((x - 110, y + k - 3, x - 222, y + k + 9), fill=(176, 134, 90), width=11)
    T.torre(x - 148, y - 48, 27, 100, (196, 72, 58), BRANCO)
    d.ellipse((x - 158, y - 162, x - 138, y - 142), fill=(255, 224, 130))

    def dentro():
        casario(x, y, 126, [OURO, (214, 160, 84), (92, 140, 176)], s=26, parede=BRANCO, vago=.42)
        for a in (-46, 46):
            T.torre(x + a, y + 8, 25, 112, OURO, BRANCO)
        bloco(x, y + 10, 84, 68, BRANCO)  # catedral
        oval(x, y - 62, 38, 38, OURO)
        d.rectangle((x - 41, y - 60, x + 41, y - 50), fill=BRANCO)
        d.line((x, y - 98, x, y - 128), fill=TRACO, width=8)
        d.line((x - 10, y - 116, x + 10, y - 116), fill=TRACO, width=8)
        oval(x, y - 26, 13, 13, (110, 190, 220))
    murada(x, y, 128, BRANCO, OURO, 26, (222, 208, 176), dentro, torres=2)


for c in DADOS["cidades"]:
    a, b = px(c["pos"])
    por(c["pos"][1] * ALTURA * E + 20, globals()[c["id"]], a * E, b * E - ACIMA)


def navio(x, y, s, vela=(238, 230, 208)):
    d.ellipse((x - s, y - s * .06, x + s, y + s * .2), fill=(140, 200, 194, 150))
    T.poligono([(x - s * .72, y - s * .26), (x + s * .8, y - s * .3), (x + s * .5, y + s * .1), (x - s * .5, y + s * .1)], (112, 70, 48), (36, 26, 26), 4)
    for a, h in ((-.28, .9), (.24, 1.12)):
        d.line((x + a * s, y - s * .26, x + a * s, y - s * h - s * .16), fill=(56, 40, 34), width=5)
        T.poligono([(x + a * s - s * .22, y - s * h), (x + a * s + s * .26, y - s * h), (x + a * s + s * .34, y - s * .42), (x + a * s - s * .14, y - s * .38)], vela, (60, 50, 46), 3)
        T.poligono([(x + a * s + s * .12, y - s * h + 3), (x + a * s + s * .25, y - s * h + 3), (x + a * s + s * .33, y - s * .44), (x + a * s + s * .18, y - s * .42)], tom(vela, .78))


for x, y, s in ((.022, .49, 54), (.018, .6, 42), (.03, .4, 40), (.42, .975, 46), (.965, .5, 50), (.93, .12, 52), (.1, .06, 46)):
    por(y * ALTURA * E, navio, x * LARGURA * E, y * ALTURA * E, s)


# Ondas soltas no mar aberto.
for _ in range(900):
    x, y = r.uniform(0, LARGURA * E), r.uniform(0, ALTURA * E)
    if no_mapa(costa, x, y) < -.04:
        s = r.uniform(12, 24)
        d.arc((x - s, y - s * .5, x, y + s * .5), 200, 350, fill=(96, 158, 160, 130), width=4)
        d.arc((x, y - s * .5, x + s, y + s * .5), 200, 350, fill=(96, 158, 160, 130), width=4)


def rosa(x, y, s):
    claro, escuro = (226, 238, 226), (38, 84, 92)
    for raio in (1.0, .93, .5):
        d.ellipse((x - s * raio, y - s * raio, x + s * raio, y + s * raio), outline=(168, 212, 202), width=5)
    for k in range(32):
        a = k * math.pi / 16
        d.line((x + math.cos(a) * s * .93, y + math.sin(a) * s * .93, x + math.cos(a) * s, y + math.sin(a) * s), fill=(168, 212, 202), width=4)
    for volta, tamanho in ((math.pi / 4, .74), (0, 1.22)):
        for k in range(4):
            a = volta + k * math.pi / 2
            ponta = (x + math.cos(a) * s * tamanho, y + math.sin(a) * s * tamanho)
            for lado, cor in ((-1, claro), (1, escuro)):
                b = a + lado * math.pi / 4
                T.poligono([(x, y), ponta, (x + math.cos(b) * s * .2, y + math.sin(b) * s * .2)], cor, (20, 48, 54), 3)


rosa(.9 * LARGURA * E, .885 * ALTURA * E, 150)

for _, f, args in sorted(desenhos, key=lambda t: t[0]):
    f(*args)

pronta = T.aplicar(imagem)
nuvem = Image.new("RGBA", T.cores.size, (70, 66, 70, 0))
for a, b, raio, cinza, forca in fumaca:
    bola = Image.new("RGBA", (int(raio * 4), int(raio * 4)), (cinza, cinza - 4, cinza, 0))
    ImageDraw.Draw(bola).ellipse((raio, raio, raio * 3, raio * 3), fill=(cinza, cinza - 4, cinza, forca))
    nuvem.alpha_composite(bola.filter(ImageFilter.GaussianBlur(raio * .28)), (int(a - raio * 2), int(b - raio * 2)))
nuvem = nuvem.resize(pronta.size, Image.LANCZOS)
pronta.paste(nuvem, (0, 0), nuvem)
# O alfa diz à tela o que a névoa cobre: a terra, os lagos dela, e o cais, o farol e as copas que passam da beira.
pecas = np.asarray(T.cores.getchannel("A").resize(pronta.size, Image.BOX), np.float32) / 255
coberto = np.maximum(suave(-.006, .004, np.maximum(costa, contorno)), pecas * suave(.0, .06, perto_da_costa[60]))
alfa = Image.fromarray((128 + 127 * borrar(coberto, 3)).astype(np.uint8))
pronta.putalpha(alfa)
destino = os.path.join(RAIZ, "interface", "mapas", "continente.webp")
pronta.save(destino, quality=90, method=6, exact=True)
print("gravou", os.path.normpath(destino), os.path.getsize(destino) // 1024, "KB")
