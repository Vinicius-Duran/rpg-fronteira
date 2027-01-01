"""Pinta Firstia e arredores, vistos de cima, em interface/mapas/firstia.webp.

    python ferramentas/mapa/pintar_regiao.py <saida de exportar_terreno.gd>

Escala real: 4 pixels por metro. O oeste fica à esquerda, e no jogo ele é +z (do portão para a mata), então
x da imagem = (510 - z) * 4 e y = (x + 200) * 4. Além do que o terreno calcula (x de -150 a 150), a imagem
continua a serra em volta, só para o mapa não acabar num corte.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from pincel import ALTURA, DOBRO, LARGURA, TINTA, Tela, borrar, luz_do_relevo, mistura, misturar, ruido, suave, tom

RAIZ = os.path.join(os.path.dirname(__file__), "..", "..")
DADOS = json.load(open(sys.argv[1], encoding="utf-8"))
CIDADE = json.load(open(os.path.join(RAIZ, "dados", "firstia.json"), encoding="utf-8"))
METRO = 4
Z_ESQUERDA, X_ALTO = 510.0, -200.0
COLUNAS, LINHAS, PASSO, X0, Z0 = 151, 321, 2.0, -150.0, -130.0
E = DOBRO
M = METRO * E


def ponto(x, z):
    """Metros do jogo para o desenho, que tem o dobro do tamanho."""
    return (Z_ESQUERDA - z) * M, (x - X_ALTO) * M


yy, xx = np.mgrid[0:ALTURA, 0:LARGURA].astype(np.float32)
z_de, x_de = Z_ESQUERDA - (xx + .5) / METRO, X_ALTO + (yy + .5) / METRO


def grade(nome):
    """A grade do terreno (2 em 2 m) em cada pixel da imagem."""
    g = np.array(DADOS[nome], np.float32).reshape(LINHAS, COLUNAS)
    i = np.clip((x_de - X0) / PASSO, 0, COLUNAS - 1.001)
    j = np.clip((z_de - Z0) / PASSO, 0, LINHAS - 1.001)
    a, b = i.astype(int), j.astype(int)
    fx, fz = i - a, j - b
    return (g[b, a] * (1 - fx) + g[b, a + 1] * fx) * (1 - fz) + (g[b + 1, a] * (1 - fx) + g[b + 1, a + 1] * fx) * fz


altura, caminho, agua, limite = (borrar(grade(n), 3) for n in ("alturas", "caminho", "agua", "limite"))
# O degrau que cola o morro na muralha (z = 40) some longe dela: esticado até a borda viraria um risco.
altura = altura + (borrar(altura, 70) - altura) * suave(40, 14, np.abs(z_de - 40)) * suave(52, 66, np.abs(x_de))
fora = np.maximum(np.abs(x_de) - 138, 0)
serra = ruido(LARGURA, ALTURA, 170, 6, 3, .5)
altura = altura + suave(0, 30, fora) * (serra - .35) * 34 + suave(6, 40, limite) * (serra - .5) * 16
limite = limite + fora
# O covil foi nivelado no jogo; aqui o chão segue ondulado, e a mata o cobre como cobre todo o resto.
lx, lz = DADOS["lycaon"]
covil = suave(50, 26, np.hypot(x_de - lx, z_de - lz))
altura = altura + covil * (ruido(LARGURA, ALTURA, 110, 4, 9) - .5) * 9

luz = np.maximum(luz_do_relevo(borrar(altura, 2) * METRO, .34), .5)
mancha, grao, miudo = ruido(LARGURA, ALTURA, 130, 5, 5), ruido(LARGURA, ALTURA, 9, 3, 6), ruido(LARGURA, ALTURA, 40, 4, 7)
mata = suave(146, 190, z_de + (mancha - .5) * 30)
fundo = suave(240, 330, z_de + (mancha - .5) * 40)

chao = np.zeros((ALTURA, LARGURA, 3), np.float32) + np.array((132, 168, 84), np.float32)
chao = misturar(chao, (166, 186, 96), suave(.45, .8, mancha))
chao = misturar(chao, (72, 118, 66), mata * .85)
chao = misturar(chao, (48, 88, 66), fundo * .8)
chao = misturar(chao, (128, 132, 80), suave(.6, .85, miudo) * .3)
# Penhasco: pedra onde é íngreme, capim ralo no alto.
dy, dx = np.gradient(borrar(altura, 3))
ladeira = np.hypot(dx, dy) * METRO
dentro_do_paredao = suave(-1, 7, limite)
chao = misturar(chao, (134, 146, 104), dentro_do_paredao * .75)
chao = misturar(chao, (160, 158, 144), dentro_do_paredao * suave(.45, .8, serra) * .7)
chao = misturar(chao, (132, 126, 116), suave(.5, 1.1, ladeira) * .9)
# Clareira do rei: chão batido.
rei = np.hypot(x_de, z_de - 437) + (miudo - .5) * 14
chao = misturar(chao, (150, 124, 86), suave(30, 20, rei) * .9)
chao = misturar(chao, (124, 98, 70), suave(13, 9, rei) * .5)
chao *= (luz * (.92 + .16 * grao))[..., None]
# Curvas de nível, de 4 em 4 metros.
nivel = altura / 4.0
falta = np.abs(nivel - np.round(nivel)) / np.maximum(np.hypot(*np.gradient(nivel)), 1e-3)
chao = misturar(chao, tom((40, 60, 44), 1), suave(1.1, .3, falta) * .22 * suave(.02, .1, ladeira))
# Estrada e trilhas.
sinuoso = caminho + (miudo - .5) * 1.1
largo = 2.3 - 1.0 * mata
chao = misturar(chao, (92, 74, 50), suave(largo + 1.1, largo + .3, sinuoso) * .7)
chao = misturar(chao, (214, 186, 132), suave(largo + .2, largo - .5, sinuoso) * .95)
chao = misturar(chao, (178, 148, 102), suave(.7, .2, np.abs(sinuoso - largo * .45)) * .35)
# Riacho e lago.
a = agua + (miudo - .5) * .8
cx, cz, rx, rz = DADOS["lago"]
lago = np.hypot((x_de - cx) / rx, (z_de - cz) / rz)
a = a + suave(1.25, 1.0, lago) * (ruido(LARGURA, ALTURA, 90, 4, 14) - .35) * 9 * suave(.6, .95, lago)
chao = misturar(chao, (206, 192, 140), suave(5.4, 3.6, a) * .7)
chao = misturar(chao, (34, 78, 84), suave(3.6, 3.0, a))
chao = misturar(chao, (62, 148, 158), suave(3.0, 2.4, a))
chao = misturar(chao, (38, 112, 130), suave(1.9, .2, a) * .8)
chao = misturar(chao, (22, 78, 100), suave(.85, .3, lago) * .85)
for anel in (.9, .8):
    chao = misturar(chao, (150, 216, 210), suave(.008, .002, np.abs(lago + (mancha - .5) * .12 - anel)) * .45)

T = Tela(8)
d, r = T.d, T.r


def caixa(x, z, larg, comp, giro, cor, contorno=None, largura=3, dx=0.0, dz=0.0):
    c, s = math.cos(math.radians(giro)), math.sin(math.radians(giro))
    cantos = []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        u, v = a * larg / 2 + dx, b * comp / 2 + dz
        cantos.append(ponto(x + u * c + v * s, z - u * s + v * c))
    if cor is not None:
        T.poligono(cantos, cor, contorno, largura)
    return cantos


def sombra(pontos, alto):
    """O sol vem do alto da imagem, à esquerda: a sombra cai para baixo e para a direita."""
    a = alto * M * .42
    for k in range(5):
        T.ds.polygon([(x + a * k / 4, y + a * k / 4) for x, y in pontos], fill=255)


def telhado(x, z, larg, comp, giro, telha, andares=1):
    """Duas águas com a cumeeira no comprido, fiadas de telha e beiral."""
    l, c = larg + 1.2, comp + 1.0
    sombra(caixa(x, z, l, c, giro, None), 2.2 + andares * 1.6)
    normal = math.radians(giro)
    for lado in (-1, 1):
        # Para onde esta água olha, no desenho: claro se for para o alto e a esquerda.
        nx, nz = lado * math.cos(normal), -lado * math.sin(normal)
        claro = (nz * .55 - nx * .83)
        cor = tom(telha, 1.02 + claro * .3)
        caixa(x, z, l / 2, c, giro, cor, None, dx=lado * l / 4)
        for k in range(1, int(l)):
            q = caixa(x, z, .01, c, giro, None, dx=lado * k * .5)
            d.line([q[0], q[2]], fill=tom(cor, .84), width=2)
    q = caixa(x, z, .01, c, giro, None)
    d.line([q[0], q[2]], fill=tom(telha, 1.55), width=5)
    b = caixa(x, z, l, c, giro, None)
    d.line(b + [b[0]], fill=(44, 32, 30), width=4, joint="curve")


def telha_de(texto):
    return tuple(int(texto[k:k + 2], 16) for k in (0, 2, 4))


# --- Campos ---

for x, z, l, c, tipo in ((17, 92, 30, 26, "trigo"), (14, 52, 14, 13, "horta"), (-38, 74, 24, 24, "trigo"), (-20, 46, 13, 11, "horta")):
    base = (222, 186, 92) if tipo == "trigo" else (122, 92, 62)
    caixa(x + l / 2, z + c / 2, l, c, 0, base, (96, 78, 46), 4)
    for k in range(int(l / 1.5) + 1):
        a, b = ponto(x + k * 1.5, z + .6), ponto(x + k * 1.5, z + c - .6)
        d.line((*a, *b), fill=(190, 148, 62) if tipo == "trigo" else (96, 140, 66), width=5)
    for _ in range(int(l * c * .5)):
        a, b = ponto(x + r.uniform(.6, l - .6), z + r.uniform(.6, c - .6))
        T.bola(a, b, r.uniform(2, 4), (246, 216, 126) if tipo == "trigo" else (132, 176, 82))

# --- Cidade ---

caixa(0, -10, 94, 98, 0, (172, 158, 124))
for _ in range(2600):
    x, z = r.uniform(-46, 46), r.uniform(-58, 38)
    a, b = ponto(x, z)
    T.bola(a, b, r.uniform(3, 11), r.choice(((150, 162, 96), (140, 154, 90), (162, 152, 112), (128, 146, 84))))
for tipo, x1, z1, x2, z2 in CIDADE["ruas"]:
    caixa((x1 + x2) / 2, (z1 + z2) / 2, x2 - x1, z2 - z1, 0, (196, 176, 136) if tipo == "terra" else (188, 184, 172))
for tipo, x1, z1, x2, z2 in CIDADE["ruas"]:
    if tipo == "pedra":
        for _ in range(int((x2 - x1) * (z2 - z1) * .9)):
            a, b = ponto(r.uniform(x1, x2), r.uniform(z1, z2))
            l, h = r.uniform(3, 6), r.uniform(2, 4)
            d.rectangle((a - l, b - h, a + l, b + h), fill=r.choice(((170, 166, 156), (202, 198, 186), (178, 172, 158))))
a, b = ponto(0, -6)  # chafariz da praça
sombra([(a - 24, b - 24), (a + 24, b - 24), (a + 24, b + 24), (a - 24, b + 24)], 1)
for raio, cor in ((3.3, (60, 56, 56)), (3.0, (214, 208, 194)), (2.5, (74, 166, 178)), (.9, (226, 220, 206)), (.45, (150, 214, 216))):
    T.bola(a, b, raio * M, cor)

predios = [(p["x"], p["z"], p["larg"], p["comp"], p["giro"], telha_de(p["telha"]), p["andares"]) for p in CIDADE["predios"]]
for p in predios:
    telhado(*p)

# Muralha com ameias, torres em cada quina e o portão.
MURO = [((-5, 39.2), (-46.6, 39.2)), ((5, 39.2), (46.6, 39.2)), ((-46.7, 39), (-46.7, -58.6)), ((46.7, 39), (46.7, -58.6)), ((-46.6, -58.7), (46.6, -58.7))]
for (x1, z1), (x2, z2) in MURO:
    meio = ((x1 + x2) / 2, (z1 + z2) / 2, abs(x2 - x1) + 2, abs(z2 - z1) + 2)
    sombra(caixa(*meio, 0, None), 6)
    caixa(*meio, 0, (196, 190, 176), (48, 44, 44), 4)
    n = int(max(meio[2], meio[3]) / 1.6)
    for k in range(n):
        t = (k + .5) / n
        for lado in (-.8, .8):
            x, z = x1 + (x2 - x1) * t, z1 + (z2 - z1) * t
            x, z = (x, z + lado) if meio[2] > meio[3] else (x + lado, z)
            caixa(x, z, .7, .7, 0, (226, 220, 206))
caixa(0, 39.2, 8, 3, 0, (150, 112, 74), (48, 40, 36), 4)
for p in CIDADE["torres"]:
    x, z, cor = p["x"], p["z"], telha_de(p["telha"])
    a, b = ponto(x, z)
    q = caixa(x, z, 5.2, 5.2, 0, None)
    sombra(q, 9)
    for k, f in enumerate((1.05, .6, .74, 1.3)):  # quatro águas: baixo-esquerda em diante
        T.poligono([q[k], q[(k + 1) % 4], (a, b)], tom(cor, f))
    d.line(q + [q[0]], fill=(38, 34, 38), width=4, joint="curve")

# --- Fora dos muros ---

for x, z, l, c, g, cor in ((36, 70, 6, 8, -90, (181, 121, 58)), (54, 86, 8, 12, 180, (150, 62, 48)), (-32, 56, 4, 6, 90, (168, 69, 44))):
    telhado(x, z, l, c, g, cor)
# Ponte, píer, posto da guarda.
for k in range(12):
    caixa(-3, 124.2 + k * .88, 4.6, .8, 0, (176, 132, 88) if k % 2 else (156, 114, 74), (70, 50, 38), 2)
for k in range(10):
    caixa(-45 - k * 1.1, 96.4, 1.0, 2.6, 0, (176, 132, 88) if k % 2 else (156, 114, 74), (70, 50, 38), 2)
for lado in (-1, 1):
    caixa(lado * 10.7, 160.4, 12.6, .9, 0, (126, 90, 60), (52, 38, 32), 3)
    for k in range(12):
        a, b = ponto(lado * (5 + k), 160.4)
        T.bola(a, b, 5, (176, 134, 92))
    q = caixa(lado * 6, 157.5, 3.4, 3.4, 0, None)
    sombra(q, 6)
    caixa(lado * 6, 157.5, 3.4, 3.4, 0, (140, 98, 64), (48, 36, 32), 4)
    d.line([q[0], q[2]], fill=(92, 64, 46), width=4)
    d.line([q[1], q[3]], fill=(92, 64, 46), width=4)
for x, z, cor in ((-8, 148, (196, 84, 62)), (8, 149, (80, 116, 150)), (-9, 154, (80, 116, 150))):
    q = caixa(x, z, 4, 4.6, 0, None)
    sombra(q, 2)
    a, b = ponto(x, z)
    for k, f in enumerate((1.1, .7, .8, 1.3)):
        T.poligono([q[k], q[(k + 1) % 4], (a, b)], tom(cor, f))
    d.line(q + [q[0]], fill=(44, 34, 34), width=3, joint="curve")
# Moinho.
a, b = ponto(63, 111)
sombra([(a - 24, b - 24), (a + 24, b - 24), (a + 24, b + 24), (a - 24, b + 24)], 8)
T.bola(a, b, 3.6 * M, (52, 44, 42))
T.bola(a, b, 3.3 * M, (168, 78, 56))
T.bola(a - 5, b - 5, 2.0 * M, (196, 104, 74))
for k in range(4):
    t = .5 + k * math.pi / 2
    p1 = (a + math.cos(t) * 6.6 * M, b + math.sin(t) * 6.6 * M)
    n = (-math.sin(t) * M * .9, math.cos(t) * M * .9)
    T.poligono([(a + math.cos(t) * 1.6 * M, b + math.sin(t) * 1.6 * M), p1, (p1[0] + n[0], p1[1] + n[1]), (a + math.cos(t) * 1.6 * M + n[0], b + math.sin(t) * 1.6 * M + n[1])], (240, 232, 212), (70, 54, 46), 3)
# Ruína: paredes caídas em volta de um pátio. Mirante: uma torre quebrada.
caixa(-39, 240, 17, 15, 12, (150, 150, 138))
for dx, dz, l, c in ((-8, 0, 1.4, 14), (8, -3, 1.4, 8), (-3, -7, 9, 1.4), (2, 7, 11, 1.4), (-2, 1, 1.2, 5)):
    sombra(caixa(-39, 240, l, c, 12, None, dx=dx, dz=dz), 2.5)
    caixa(-39, 240, l, c, 12, (206, 200, 184), (56, 52, 50), 3, dx=dx, dz=dz)
for _ in range(60):
    caixa(-39 + r.uniform(-11, 11), 240 + r.uniform(-10, 10), r.uniform(.4, 1.1), r.uniform(.4, .9), r.uniform(0, 90), (190, 184, 170), (70, 66, 62), 2)
sombra(caixa(38, 212, 3.6, 3.6, 0, None), 4)
caixa(38, 212, 3.6, 3.6, 0, (206, 200, 184), (52, 48, 48), 4)
caixa(38, 212, 1.9, 1.9, 0, (92, 88, 84))


# Acampamento dos goblins: barracas de couro em roda, fogueira e estacas.
def barraca(x, z, raio, cor):
    a, b = ponto(x, z)
    bordas = [(a + math.cos(k * math.pi / 5) * raio * M, b + math.sin(k * math.pi / 5) * raio * M) for k in range(10)]
    sombra(bordas, 2.5)
    for k in range(10):
        t = (k + .5) * math.pi / 5
        T.poligono([(a, b), bordas[k], bordas[(k + 1) % 10]], tom(cor, 1.0 - .32 * (math.cos(t) + math.sin(t)) / 1.41))
    d.line(bordas + [bordas[0]], fill=(44, 32, 28), width=3, joint="curve")
    T.bola(a, b, 5, (44, 32, 28))


a, b = ponto(36, 302)
T.bola(a, b, 12.5 * M, (134, 108, 78))
for k in range(40):
    t = k * math.pi / 20
    if k not in (29, 30, 31, 32):
        x, z = 36 + math.cos(t) * 13, 302 + math.sin(t) * 13
        q = ponto(x, z)
        sombra([(q[0] - 5, q[1] - 5), (q[0] + 5, q[1] - 5), (q[0] + 5, q[1] + 5), (q[0] - 5, q[1] + 5)], 1.5)
        T.bola(*q, 6, (88, 62, 46))
        T.bola(q[0] - 1, q[1] - 1, 3, (160, 122, 84))
for t, raio in ((.4, 2.6), (1.6, 3.0), (2.8, 2.5), (5.6, 2.8)):
    barraca(36 + math.cos(t) * 8, 302 + math.sin(t) * 8, raio, (162, 112, 76))
for raio, cor in ((1.3, (70, 60, 56)), (.9, (236, 120, 48)), (.5, (255, 214, 110))):
    T.bola(a, b, raio * M, cor)
# Trono e totens da clareira.
for k in range(14):
    t = .25 + k * math.tau / 14
    q = ponto(math.cos(t) * 25, 437 + math.sin(t) * 25)
    sombra([(q[0] - 7, q[1] - 7), (q[0] + 7, q[1] - 7), (q[0] + 7, q[1] + 7), (q[0] - 7, q[1] + 7)], 3)
    T.bola(*q, 9, (58, 44, 38))
    T.bola(*q, 6, (150, 74, 54))
sombra(caixa(0, 456, 6, 5, 0, None), 4)
caixa(0, 456, 6, 5, 0, (120, 112, 104), (40, 36, 36), 4)
caixa(0, 457, 3, 2, 0, (186, 140, 66), (40, 36, 36), 3)


# --- Plantas, cada uma onde está no jogo ---

def copa(x, z, raio, cor):
    a, b = ponto(x, z)
    R = raio * M
    T.ds.ellipse((a - R * .7, b - R * .7, a + R * 1.65, b + R * 1.65), fill=255)
    folhas = [(a + math.cos(t) * R * .5, b + math.sin(t) * R * .5, R * r.uniform(.5, .64)) for t in [k * math.tau / 6 + r.uniform(-.3, .3) for k in range(6)]] + [(a, b, R * .62)]
    for p, q, s in folhas:
        T.bola(p, q, s + 3.5, tom(cor, .34))
    for p, q, s in folhas:
        T.bola(p, q, s, tom(cor, .7))
    for p, q, s in folhas:
        T.bola(p - s * .2, q - s * .22, s * .68, cor)
    for p, q, s in folhas[2:]:
        T.bola(p - s * .34, q - s * .38, s * .3, tom(cor, 1.3))


def pinha(x, z, raio, cor):
    a, b = ponto(x, z)
    R, giro = raio * M, r.uniform(0, 1)
    T.ds.ellipse((a - R * .6, b - R * .6, a + R * 1.8, b + R * 1.8), fill=255)
    for k, (tamanho, f) in enumerate(((1.1, .34), (1.0, .66), (.72, .95), (.42, 1.3))):
        n = 9
        estrela = []
        for i in range(n * 2):
            t = giro + k * .3 + i * math.pi / n
            s = R * tamanho * (1.0 if i % 2 == 0 else .68)
            estrela.append((a - k * R * .06 + math.cos(t) * s, b - k * R * .06 + math.sin(t) * s))
        T.poligono(estrela, tom(cor, f))


plantas = [tuple(p) for p in DADOS["plantas"]]
casas = {}


def plantar(especie, x, z, escala, folga):
    """Acrescenta a planta se não houver outra a menos de `folga` metros."""
    i, j = int(x // 8), int(z // 8)
    vizinhas = [p for a in (-1, 0, 1) for b in (-1, 0, 1) for p in casas.get((i + a, j + b), ())]
    if any(math.hypot(x - a, z - b) < folga for a, b in vizinhas):
        return
    casas.setdefault((i, j), []).append((x, z))
    plantas.append((especie, x, z, escala))


for p in plantas:
    casas.setdefault((int(p[1] // 8), int(p[2] // 8)), []).append((p[1], p[2]))
CLAROS = ((-39, 240, 14), (37, 212, 8), (36, 302, 17), (0, 437, 34))
for _ in range(26000):
    i, j = r.randrange(ALTURA), r.randrange(LARGURA)
    x, z = float(x_de[i, j]), float(z_de[i, j])
    if limite[i, j] > 9:
        # No alto da serra o jogo não planta nada, porque ninguém chega lá.
        if ladeira[i, j] < 1.0 and mancha[i, j] > .34 and not (abs(x) < 52 and -66 < z < 44):
            plantar(r.choice(("Pine_1", "Pine_4", "CommonTree_1")), x, z, r.uniform(.75, 1.2), 4.6)
    elif z > 170 and limite[i, j] < 2 and caminho[i, j] > 4.2 and agua[i, j] > 6 and all(math.hypot(x - a, z - b) > c for a, b, c in CLAROS):
        # A mata de verdade vista de cima: fecha mais quanto mais fundo.
        plantar(r.choice(("CommonTree_3", "TwistedTree_2", "Pine_4", "CommonTree_5")), x, z, r.uniform(.8, 1.2), 7.5 - 3.0 * float(fundo[i, j]))
plantas.sort(key=lambda p: ({"Bush": 0, "Rock": 0}.get(p[0][:4], 1), p[1]))
for especie, x, z, escala in plantas:
    sombrio = float(np.clip((z - 230) / 120, 0, 1))
    if especie.startswith("Bush"):
        copa(x, z, 1.1 * escala, mistura((116, 160, 72), (70, 120, 74), sombrio))
    elif especie.startswith("Rock"):
        a, b = ponto(x, z)
        R = 1.5 * M * min(escala, 2.2)
        q = [(a + math.cos(k) * R * r.uniform(.7, 1), b + math.sin(k) * R * r.uniform(.6, .9)) for k in np.linspace(0, math.tau, 8)[:-1]]
        sombra(q, 1.5)
        T.poligono(q, (150, 148, 142), (58, 56, 56), 3)
        T.poligono([(p[0] * .6 + a * .4 - R * .16, p[1] * .6 + b * .4 - R * .18) for p in q], (190, 188, 178))
    elif especie.startswith("Pine"):
        pinha(x, z, 2.5 * escala, mistura((58, 128, 82), (38, 94, 82), sombrio))
    elif especie.startswith("Dead"):
        a, b = ponto(x, z)
        for k in range(6):
            t = k * math.tau / 6 + r.uniform(-.3, .3)
            d.line((a, b, a + math.cos(t) * 2.2 * M, b + math.sin(t) * 2.2 * M), fill=(96, 82, 72), width=5)
    else:
        torta = especie.startswith("Twisted")
        clara = mistura((126, 170, 66), (86, 146, 62), r.random())
        escura = mistura((60, 116, 84), (104, 92, 74) if r.random() < .22 else (74, 128, 78), r.random())
        copa(x, z, (4.2 if torta else 3.1) * min(escala, 1.5), mistura(clara, escura, max(sombrio, .7 if torta else 0)))

pronta = T.aplicar(chao, .5, 4)
# Serra adentro o desenho escurece: é onde o mapa acaba.
longe = suave(40, 130, limite)
pixels = misturar(np.asarray(pronta, np.float32), (26, 48, 52), longe * .62)
pronta = Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8)).convert("RGBA")
destino = os.path.join(RAIZ, "interface", "mapas", "firstia.webp")
pronta.save(destino, quality=90, method=6)
print("gravou", os.path.normpath(destino), os.path.getsize(destino) // 1024, "KB")
