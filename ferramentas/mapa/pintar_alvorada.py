"""Pinta a Floresta da Alvorada e Secondil, vistas de cima, em interface/mapas/alvorada.webp.

    python ferramentas/mapa/pintar_alvorada.py <saida de ferramentas/alvorada/exportar_terreno.gd>

Mesma escala e mesmas peças do mapa de Firstia (ver pintar_regiao.py); as cores são as da mata clara.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from pincel import ALTURA, LARGURA, borrar, luz_do_relevo, mistura, misturar, ruido, suave, tom
from vista_de_cima import M, METRO, T, X_ALTO, Z_ESQUERDA, barraca, caixa, copa, d, pinha, ponto, r, sombra, telha_de, telhado

RAIZ = os.path.join(os.path.dirname(__file__), "..", "..")
DADOS = json.load(open(sys.argv[1], encoding="utf-8"))
VILA = json.load(open(os.path.join(RAIZ, "dados", "secondil.json"), encoding="utf-8"))
COLUNAS, LINHAS, PASSO, X0, Z0 = 151, 321, 2.0, -150.0, -130.0

yy, xx = np.mgrid[0:ALTURA, 0:LARGURA].astype(np.float32)
z_de, x_de = Z_ESQUERDA - (xx + .5) / METRO, X_ALTO + (yy + .5) / METRO


def grade(nome):
    g = np.array(DADOS[nome], np.float32).reshape(LINHAS, COLUNAS)
    i = np.clip((x_de - X0) / PASSO, 0, COLUNAS - 1.001)
    j = np.clip((z_de - Z0) / PASSO, 0, LINHAS - 1.001)
    a, b = i.astype(int), j.astype(int)
    fx, fz = i - a, j - b
    return (g[b, a] * (1 - fx) + g[b, a + 1] * fx) * (1 - fz) + (g[b + 1, a] * (1 - fx) + g[b + 1, a + 1] * fx) * fz


def perto(x, z, dentro, fora):
    return suave(fora, dentro, np.hypot(x_de - x, z_de - z))


altura, caminho, agua, limite, vila = (borrar(grade(n), 3) for n in ("alturas", "caminho", "agua", "limite", "cidade"))
fora = np.maximum(np.abs(x_de) - 138, 0) + np.maximum(-118 - z_de, 0)
serra = ruido(LARGURA, ALTURA, 170, 6, 13, .5)
altura = altura + suave(0, 30, fora) * (serra - .35) * 34 + suave(6, 40, limite) * (serra - .5) * 16
limite = limite + fora
luz = np.maximum(luz_do_relevo(borrar(altura, 2) * METRO, .34), .5)
mancha, grao, miudo = ruido(LARGURA, ALTURA, 130, 5, 15), ruido(LARGURA, ALTURA, 9, 3, 16), ruido(LARGURA, ALTURA, 40, 4, 17)
sombra_da_mata = perto(-18, 190, 22, 50)
dourado = suave(225, 250, z_de + (mancha - .5) * 30) * suave(350, 325, z_de + (mancha - .5) * 30)

chao = np.zeros((ALTURA, LARGURA, 3), np.float32) + np.array((146, 182, 84), np.float32)
chao = misturar(chao, (186, 202, 102), suave(.45, .8, mancha))
chao = misturar(chao, (206, 190, 96), dourado * .45)
chao = misturar(chao, (56, 100, 70), sombra_da_mata * .85)
chao = misturar(chao, (134, 140, 84), suave(.6, .85, miudo) * .25)
dy, dx = np.gradient(borrar(altura, 3))
ladeira = np.hypot(dx, dy) * METRO
paredao = suave(-1, 7, limite)
chao = misturar(chao, (144, 156, 108), paredao * .75)
chao = misturar(chao, (170, 168, 152), paredao * suave(.45, .8, serra) * .7)
chao = misturar(chao, (142, 136, 126), suave(.5, 1.1, ladeira) * .9)
chao = misturar(chao, (176, 150, 104), suave(3, -4, vila + (miudo - .5) * 8) * .35)
chao = misturar(chao, (150, 116, 82), perto(68, 112, 12, 16) * .85)
chao *= (luz * (.92 + .16 * grao))[..., None]
nivel = altura / 4.0
falta = np.abs(nivel - np.round(nivel)) / np.maximum(np.hypot(*np.gradient(nivel)), 1e-3)
chao = misturar(chao, (40, 60, 44), suave(1.1, .3, falta) * .22 * suave(.02, .1, ladeira))
sinuoso = caminho + (miudo - .5) * 1.1
largo = 1.7 + 1.3 * suave(2, -4, vila)
chao = misturar(chao, (92, 74, 50), suave(largo + 1.1, largo + .3, sinuoso) * .7)
chao = misturar(chao, (214, 186, 132), suave(largo + .2, largo - .5, sinuoso) * .95)
# No alto da serra não há leito: a água do cálculo só vale dentro do vale.
a = agua + (miudo - .5) * .8 + suave(7, 12, limite) * 20
chao = misturar(chao, (206, 192, 140), suave(5.0, 3.4, a) * .7)
chao = misturar(chao, (34, 78, 84), suave(3.2, 2.6, a))
chao = misturar(chao, (70, 160, 168), suave(2.6, 2.0, a))
chao = misturar(chao, (42, 122, 142), suave(1.5, .2, a) * .8)

# --- Marcos da mata ---

# Portal de raízes e ponte.
for s in (-1, 1):
    for k in range(9):
        t = k / 8
        a, b = ponto(s * (9.5 - 15 * t), -86 - s * .5 + s * 1.6 * t)
        T.bola(a, b, (1.3 - .7 * t) * M, (74, 50, 38))
        T.bola(a - 2, b - 2, (1.0 - .55 * t) * M, (142, 96, 66))
for k in range(20):
    caixa(0, 156 + k * 1.05, 4.6, .95, 0, (176, 132, 88) if k % 2 else (156, 114, 74), (70, 50, 38), 2)
# Forte dos barretes: paliçada com duas entradas, barracas e fogueira.
for k in range(56):
    if 20 <= k < 24 or 32 <= k < 36:
        continue
    t = k * math.tau / 56
    q = ponto(68 + math.cos(t) * 15.5, 112 + math.sin(t) * 15.5)
    sombra([(q[0] - 6, q[1] - 6), (q[0] + 6, q[1] - 6), (q[0] + 6, q[1] + 6), (q[0] - 6, q[1] + 6)], 2.5)
    T.bola(*q, 8, (70, 40, 34))
    T.bola(q[0] - 2, q[1] - 2, 4, (176, 92, 70))
for graus, raio in ((40, 3.2), (-15, 2.6), (95, 2.7), (-75, 2.4)):
    barraca(68 + math.cos(math.radians(graus)) * 10, 112 + math.sin(math.radians(graus)) * 10, raio, (176, 84, 66))
# Acampamento dos caçadores e as três torres de tocaia.
barraca(35, 302, 2.8, (206, 190, 152))
barraca(28, 306, 2.8, (88, 120, 164))
for x, z in ((68, 112), (30, 300)):
    for raio, cor in ((1.3, (70, 60, 56)), (.9, (236, 120, 48)), (.5, (255, 214, 110))):
        T.bola(*ponto(x, z), raio * M, cor)
# Toca do tigre: lajes em volta da boca escura.
for dx, dz, raio in ((7, -7, 4.6), (7, 7, 4.6), (13, -4, 5), (13, 4, 5), (16, 0, 5.4)):
    a, b = ponto(62 + dx, 218 + dz)
    R = raio * M
    q = [(a + math.cos(k) * R * r.uniform(.8, 1), b + math.sin(k) * R * r.uniform(.7, .95)) for k in np.linspace(0, math.tau, 9)[:-1]]
    sombra(q, 4)
    T.poligono(q, (134, 134, 132), (50, 50, 52), 4)
    T.poligono([(x * .6 + a * .4 - R * .14, y * .6 + b * .4 - R * .16) for x, y in q], (178, 178, 170))
T.bola(*ponto(67, 218), 2.4 * M, (30, 28, 32))

# --- Secondil ---

for x1, z1, x2, z2, *_ in VILA["assoalhos"]:
    n = max(1, int((x2 - x1) / .8))
    for k in range(n):
        caixa(x1 + (k + .5) * (x2 - x1) / n, (z1 + z2) / 2, (x2 - x1) / n, z2 - z1, 0, r.choice(((172, 134, 94), (156, 118, 82), (164, 126, 88))))


def estacas(pontos, passo, raio, alto):
    for (x1, z1), (x2, z2) in zip(pontos, pontos[1:]):
        n = int(math.hypot(x2 - x1, z2 - z1) / passo)
        for k in range(n):
            a, b = ponto(x1 + (x2 - x1) * (k + .5) / n, z1 + (z2 - z1) * (k + .5) / n)
            R = raio * M
            sombra([(a - R, b - R), (a + R, b - R), (a + R, b + R), (a - R, b + R)], alto)
            T.bola(a, b, R, (72, 50, 36))
            T.bola(a - R * .2, b - R * .2, R * .62, (206, 168, 116))


for x1, z1, x2, z2 in VILA["arrimos"]:
    estacas([(x1, z1), (x2, z2)], .8, .42, 1.5)
a, b = ponto(0, 428)  # fogueira da praça
for raio, cor in ((2.6, (66, 60, 58)), (2.3, (196, 188, 174)), (1.6, (150, 72, 48)), (1.0, (240, 130, 50)), (.5, (255, 220, 120))):
    T.bola(a, b, raio * M, cor)
for p in VILA["predios"]:
    telhado(p["x"], p["z"], p["larg"] + .6, p["comp"] + .6, p["giro"], tom(telha_de(p["telha"]), 1.45), p["andares"])
estacas(VILA["palicada"], .95, .55, 5)
for x, z, giro, alto in VILA["torres"] + [[-30, 44, 120, 6], [-24, 296, 60, 7], [20, 148, 200, 6]]:
    telhado(x, z, 4.2, 4.2, giro, (150, 116, 78), 3)
for s in (-1, 1):
    T.bola(*ponto(s * 3.9, 374), .9 * M, (72, 50, 36))
    T.bola(*ponto(s * 3.9, 374), .6 * M, (214, 176, 122))
T.bola(*ponto(0, 373.4), 1.5 * M, (70, 62, 50))
T.bola(*ponto(0, 373.4), 1.2 * M, (236, 226, 198))

# --- Plantas ---

CORES = {"sol": (150, 192, 70), "ouro": (226, 178, 70), "betula": (176, 204, 88), "aurora": (232, 150, 112), "sombra": (48, 104, 84)}
plantas = [tuple(p) for p in DADOS["plantas"]]
casas = {}
for p in plantas:
    casas.setdefault((int(p[1] // 8), int(p[2] // 8)), []).append((p[1], p[2]))
for _ in range(26000):
    i, j = r.randrange(ALTURA), r.randrange(LARGURA)
    x, z = float(x_de[i, j]), float(z_de[i, j])
    if limite[i, j] < 14 or ladeira[i, j] > 1.0 or mancha[i, j] < .34 or vila[i, j] < 6:
        continue
    c = (int(x // 8), int(z // 8))
    if all(math.hypot(x - a, z - b) > 4.8 for m in (-1, 0, 1) for n in (-1, 0, 1) for a, b in casas.get((c[0] + m, c[1] + n), ())):
        casas.setdefault(c, []).append((x, z))
        plantas.append((r.choice(("Pine_1", "Pine_4", "CommonTree_1@sol", "CommonTree_2@betula")), x, z, r.uniform(1.3, 2.0)))
plantas.sort(key=lambda p: ({"Bush": 0, "Rock": 0}.get(p[0][:4], 1), p[1]))
for nome, x, z, escala in plantas:
    especie, _, tinta = nome.partition("@")
    cor = CORES.get(tinta, (126, 170, 66))
    if especie.startswith("Bush"):
        copa(x, z, 1.0 * escala, tom(cor, .95))
    elif especie.startswith("Rock"):
        a, b = ponto(x, z)
        R = 1.2 * M * min(escala, 2.2)
        q = [(a + math.cos(k) * R * r.uniform(.7, 1), b + math.sin(k) * R * r.uniform(.6, .9)) for k in np.linspace(0, math.tau, 8)[:-1]]
        sombra(q, 1.5)
        T.poligono(q, (160, 158, 150), (58, 56, 56), 3)
        T.poligono([(p[0] * .6 + a * .4 - R * .16, p[1] * .6 + b * .4 - R * .18) for p in q], (200, 198, 186))
    elif especie.startswith("Pine"):
        pinha(x, z, 1.5 * escala, (38, 92, 80) if tinta == "sombra" else (62, 134, 86))
    elif especie.startswith("Dead"):
        a, b = ponto(x, z)
        for k in range(6):
            t = k * math.tau / 6 + r.uniform(-.3, .3)
            d.line((a, b, a + math.cos(t) * 2.2 * M, b + math.sin(t) * 2.2 * M), fill=(96, 82, 72), width=5)
    else:
        raio = 5.0 * min(escala, 2.2) * .8 if especie.startswith("Twisted") and escala > 1.5 else 2.0 * min(escala, 2.0)
        copa(x, z, raio, mistura(cor, tom(cor, .82), r.random()))
copa(-3, 75, 9, CORES["sol"])  # a árvore oca
# Roda de cogumelos, por cima: no jogo ela também passa das moitas.
for k in range(13):
    if k in (0, 9):
        continue
    t = k * math.tau / 13
    a, b = ponto(-66 + math.cos(t) * 11, 104 + math.sin(t) * 11)
    R = r.uniform(1.5, 2.3) * M
    cor = ((222, 112, 84), (232, 160, 84), (212, 98, 118))[k % 3]
    sombra([(a - R, b - R), (a + R, b - R), (a + R, b + R), (a - R, b + R)], 2)
    T.bola(a, b, R + 3, (60, 34, 36))
    T.bola(a, b, R, cor)
    T.bola(a - R * .2, b - R * .2, R * .6, tom(cor, 1.18))

pronta = T.aplicar(chao, .5, 4)
pixels = misturar(np.asarray(pronta, np.float32), (30, 56, 54), suave(40, 130, limite) * .62)
pronta = Image.fromarray(np.clip(pixels, 0, 255).astype(np.uint8)).convert("RGBA")
destino = os.path.join(RAIZ, "interface", "mapas", "alvorada.webp")
pronta.save(destino, quality=90, method=6)
print("gravou", os.path.normpath(destino), os.path.getsize(destino) // 1024, "KB")
