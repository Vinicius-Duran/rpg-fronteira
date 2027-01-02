"""Peças das regiões vistas de cima, na escala dos mapas: 4 pixels por metro, oeste (+z) à esquerda.

Usado por pintar_regiao.py (Firstia) e pintar_alvorada.py. Tudo é desenhado na tela `T`, no dobro do tamanho.
"""
import math

from pincel import DOBRO, Tela, tom

METRO = 4
Z_ESQUERDA, X_ALTO = 510.0, -200.0
E = DOBRO
M = METRO * E


def ponto(x, z):
    """Metros do jogo para o desenho, que tem o dobro do tamanho."""
    return (Z_ESQUERDA - z) * M, (x - X_ALTO) * M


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


def barraca(x, z, raio, cor):
    a, b = ponto(x, z)
    bordas = [(a + math.cos(k * math.pi / 5) * raio * M, b + math.sin(k * math.pi / 5) * raio * M) for k in range(10)]
    sombra(bordas, 2.5)
    for k in range(10):
        t = (k + .5) * math.pi / 5
        T.poligono([(a, b), bordas[k], bordas[(k + 1) % 10]], tom(cor, 1.0 - .32 * (math.cos(t) + math.sin(t)) / 1.41))
    d.line(bordas + [bordas[0]], fill=(44, 32, 28), width=3, joint="curve")
    T.bola(a, b, 5, (44, 32, 28))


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
