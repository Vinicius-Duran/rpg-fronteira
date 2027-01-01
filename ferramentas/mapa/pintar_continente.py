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
cidades = [(px(c["pos"])[0] * E, px(c["pos"])[1] * E) for c in DADOS["cidades"]]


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

# Cidades: muralha, casas em volta de uma torre alta, e lavoura ao lado.
TELHAS = [(184, 84, 62), (204, 112, 70), (92, 116, 140), (170, 72, 60), (196, 140, 76)]
TORRE = {
    1: (79, 98, 140), 2: (178, 76, 60), 3: (66, 130, 136), 4: (90, 138, 96), 5: (206, 158, 66), 6: (158, 96, 62), 7: (214, 118, 72), 8: (122, 122, 138), 9: (70, 142, 84),
    10: (74, 96, 110), 11: (150, 156, 178), 12: (132, 150, 164), 13: (150, 60, 56), 14: (116, 80, 158), 15: (226, 184, 84),
}


def lavoura(x, y, s):
    cores = [(196, 176, 92), (142, 160, 76), (176, 148, 84), (116, 146, 78)]
    for i in range(3):
        for j in range(2):
            a, b = x + (i - 1.5) * s + j * s * .22, y + (j - 1) * s * .56
            T.poligono([(a, b), (a + s * .9, b), (a + s * 1.1, b + s * .48), (a + s * .2, b + s * .48)], r.choice(cores), (84, 92, 54), 3)
            for k in (.25, .5, .75):
                d.line((a + s * .9 * k, b + 3, a + s * (.9 * k + .2), b + s * .48 - 3), fill=(104, 108, 58), width=3)


def cidade(c):
    x, y = px(c["pos"])
    x, y, n = x * E, y * E, c["numero"]
    s, alcance = (40, 104) if n == 15 else (34, 84)
    for lado in (-1, 1):
        lavoura(x + lado * alcance * 1.02, y + alcance * .56, s * 1.1)
    arco = np.linspace(math.pi, 2 * math.pi, 15)
    for frente in (False, True):  # muralha de trás, as casas, e a muralha da frente por cima
        linha = [(x + math.cos(t) * alcance, y + 10 + math.sin(t) * alcance * .5 * (-1 if frente else 1)) for t in arco]
        if frente:
            _casas(x, y, s, alcance, n)
        else:
            T.poligono([(x + math.cos(t) * alcance, y + 10 + math.sin(t) * alcance * .5) for t in np.linspace(0, 2 * math.pi, 40)], (184, 166, 132))
        T.poligono(linha + [(a, b - 24) for a, b in linha[::-1]], (206, 198, 182) if frente else (150, 146, 138), (48, 42, 42), 3)
        for a, b in linha[::3]:
            T.torre(a, b + 3, 17, 40, TORRE[n], ponta=frente)
    d.rectangle((x - 13, y + 10 + alcance * .5 - 21, x + 13, y + 10 + alcance * .5), fill=(52, 40, 36))


def _casas(x, y, s, alcance, n):
    lugares = []
    for _ in range(140):
        a, b = r.uniform(-.8, .8) * alcance, r.uniform(-.36, .42) * alcance
        if (a / alcance) ** 2 + (b / alcance / .5) ** 2 < .72 and all(math.hypot(a - e, (b - f) * 1.7) > s * .92 for e, f in lugares):
            lugares.append((a, b))
    lugares.sort(key=lambda p: p[1])
    feita = False
    for a, b in lugares:
        if not feita and b > 0:
            feita = True
            T.torre(x - s * .7, y - 2, s * .7, s * 1.9, TORRE[n])
            T.torre(x + s * .6, y, s * .6, s * 1.5, TORRE[n])
            T.torre(x, y + 4, s * .95, s * 2.5, TORRE[n])
        if abs(a) > s * .9 or b > s * .3:
            T.casa(x + a, y + b + 8, s * r.uniform(.66, .86), r.choice(TELHAS))


for c in DADOS["cidades"]:
    por(c["pos"][1] * ALTURA * E + 60, cidade, c)


def navio(x, y, s, vela=(238, 230, 208)):
    d.ellipse((x - s, y - s * .06, x + s, y + s * .2), fill=(140, 200, 194, 150))
    T.poligono([(x - s * .72, y - s * .26), (x + s * .8, y - s * .3), (x + s * .5, y + s * .1), (x - s * .5, y + s * .1)], (112, 70, 48), (36, 26, 26), 4)
    for a, h in ((-.28, .9), (.24, 1.12)):
        d.line((x + a * s, y - s * .26, x + a * s, y - s * h - s * .16), fill=(56, 40, 34), width=5)
        T.poligono([(x + a * s - s * .22, y - s * h), (x + a * s + s * .26, y - s * h), (x + a * s + s * .34, y - s * .42), (x + a * s - s * .14, y - s * .38)], vela, (60, 50, 46), 3)
        T.poligono([(x + a * s + s * .12, y - s * h + 3), (x + a * s + s * .25, y - s * h + 3), (x + a * s + s * .33, y - s * .44), (x + a * s + s * .18, y - s * .42)], tom(vela, .78))


def porto():
    """Cais, farol e barcos de Fifticia."""
    x, y = px(CIDADE["fifticia"]["pos"])
    x, y = x * E, y * E
    for k in (-34, 12, 54):
        d.line((x - 96, y + k, x - 200, y + k + 12), fill=(60, 44, 38), width=16)
        d.line((x - 96, y + k - 3, x - 198, y + k + 9), fill=(158, 118, 80), width=9)
    T.torre(x - 122, y - 62, 24, 84, (196, 72, 58), (236, 228, 212))
    d.ellipse((x - 130, y - 160, x - 114, y - 144), fill=(255, 224, 130))


por(CIDADE["fifticia"]["pos"][1] * ALTURA * E + 40, porto)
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
alfa = Image.fromarray((128 + 127 * borrar(suave(-.006, .004, costa), 3)).astype(np.uint8))
pronta.putalpha(alfa)
destino = os.path.join(RAIZ, "interface", "mapas", "continente.webp")
pronta.save(destino, quality=90, method=6, exact=True)
print("gravou", os.path.normpath(destino), os.path.getsize(destino) // 1024, "KB")
