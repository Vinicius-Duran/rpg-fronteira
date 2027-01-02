"""O que as duas pinturas de mapa usam: ruído, mistura de cor e os símbolos desenhados.

Tudo é desenhado no dobro do tamanho final e reduzido no fim, que é o que alisa as bordas.
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

LARGURA, ALTURA, DOBRO = 2560, 1600, 2
TINTA = (20, 34, 34)


def ruido(largura, altura, celula, oitavas=5, semente=0, ganho=0.5):
    """Ruído suave entre 0 e 1; `celula` é o tamanho, em pixels, da mancha maior."""
    gerador = np.random.default_rng(semente)
    total = np.zeros((altura, largura), np.float32)
    peso, soma = 1.0, 0.0
    for _ in range(oitavas):
        gx, gy = max(int(largura / celula) + 3, 4), max(int(altura / celula) + 3, 4)
        grade = Image.fromarray(gerador.random((gy, gx)).astype(np.float32))
        caixa = (0.5, 0.5, 0.5 + largura / celula, 0.5 + altura / celula)
        total += peso * np.asarray(grade.resize((largura, altura), Image.BICUBIC, box=caixa))
        soma += peso
        peso *= ganho
        celula = max(celula / 2.0, 2.0)
    total /= soma
    return 1.0 / (1.0 + np.exp((0.5 - total) * 6.4))  # mais contraste, sem os platôs que um corte daria


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def misturar(fundo, cor, quanto):
    return fundo + (np.asarray(cor, np.float32) - fundo) * quanto[..., None]


def borrar(m, raio):
    """Três médias móveis em cada direção: quase uma gaussiana, sem os degraus de uma imagem de 8 bits."""
    for eixo in (0, 1) * 3:
        m = np.pad(m, [(raio + 1, raio) if e == eixo else (0, 0) for e in (0, 1)], "edge")
        soma = np.cumsum(m, axis=eixo, dtype=np.float64)
        n = 2 * raio + 1
        m = (np.take(soma, range(n, soma.shape[eixo]), eixo) - np.take(soma, range(soma.shape[eixo] - n), eixo)) / n
    return m.astype(np.float32)


def luz_do_relevo(h, forca):
    """Sombreado com a luz vindo do alto, à esquerda. 1 é chão plano."""
    dy, dx = np.gradient(h)
    nx, ny = -dx * forca, -dy * forca
    n = np.sqrt(nx * nx + ny * ny + 1.0)
    return np.clip((-0.5 * nx - 0.6 * ny + 0.62) / n / 0.62, 0.35, 1.6)


def curva(pontos, trechos=16):
    """Passa por todos os pontos, como `suavizar` de ferramentas/mundo/relevo.gd."""
    p = [np.array(x, float) for x in pontos]
    saida = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for k in range(trechos):
            t = k / trechos
            saida.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return saida + [p[-1]]


def tom(cor, f):
    return tuple(max(0, min(255, int(c * f))) for c in cor[:3])


def mistura(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


class Tela:
    """Camada transparente, no dobro do tamanho, com as sombras guardadas à parte."""

    def __init__(self, semente):
        tamanho = (LARGURA * DOBRO, ALTURA * DOBRO)
        self.cores = Image.new("RGBA", tamanho, (*TINTA, 0))
        self.d = ImageDraw.Draw(self.cores)
        self.sombras = Image.new("L", tamanho, 0)
        self.ds = ImageDraw.Draw(self.sombras)
        self.r = random.Random(semente)

    def aplicar(self, chao, forca_sombra=0.42, borrao=5):
        """`chao`: matriz de cor do tamanho final. Devolve a imagem pronta."""
        base = Image.fromarray(np.clip(chao, 0, 255).astype(np.uint8)).resize(self.cores.size, Image.BICUBIC)
        sombra = self.sombras.filter(ImageFilter.GaussianBlur(borrao)).point(lambda v: int(v * forca_sombra))
        base.paste((12, 26, 30), (0, 0), sombra)
        base.paste(self.cores, (0, 0), self.cores)
        return base.resize((LARGURA, ALTURA), Image.LANCZOS)

    # --- peças ---

    def sombra(self, x, y, rx, ry):
        self.ds.ellipse((x - rx, y - ry, x + rx, y + ry), fill=255)

    def bola(self, x, y, r, cor):
        self.d.ellipse((x - r, y - r, x + r, y + r), fill=cor)

    def poligono(self, pontos, cor, contorno=None, largura=3):
        pontos = [tuple(p) for p in pontos]
        self.d.polygon(pontos, fill=cor)
        if contorno:
            self.d.line(pontos + [pontos[0]], fill=contorno, width=largura, joint="curve")

    def arvore(self, x, y, s, cor, tinta=None):
        """Copa redonda de folhas, vista de frente."""
        r = self.r
        tinta = tinta or tom(cor, 0.3)
        self.sombra(x + s * 0.25, y, s * 0.75, s * 0.28)
        self.d.rectangle((x - s * 0.09, y - s * 0.5, x + s * 0.09, y), fill=tom((92, 66, 48), 0.8))
        folhas = [(0, -1.0, 0.56), (-0.4, -0.72, 0.42), (0.42, -0.7, 0.42), (-0.12, -0.55, 0.4), (0.2, -0.5, 0.36)]
        folhas = [(x + (a + r.uniform(-0.07, 0.07)) * s, y + b * s, c * s * r.uniform(0.9, 1.1)) for a, b, c in folhas]
        for a, b, c in folhas:
            self.bola(a, b, c + s * 0.09, tinta)
        for a, b, c in folhas:
            self.bola(a, b, c, tom(cor, 0.68))
        for a, b, c in folhas[:3]:
            self.bola(a - c * 0.16, b - c * 0.16, c * 0.74, cor)
        for a, b, c in folhas[:3]:
            self.bola(a - c * 0.3, b - c * 0.36, c * 0.36, tom(cor, 1.32))

    def pinheiro(self, x, y, s, cor):
        tinta = tom(cor, 0.3)
        self.sombra(x + s * 0.25, y, s * 0.6, s * 0.22)
        self.d.rectangle((x - s * 0.07, y - s * 0.3, x + s * 0.07, y), fill=(70, 52, 40))
        for passo in (0, 1):
            for k, (base, alto, meia) in enumerate(((0.22, 0.7, 0.5), (0.62, 0.66, 0.4), (1.0, 0.66, 0.28))):
                g = s * 0.08 if passo == 0 else 0.0
                topo, pe = y - (base + alto) * s - g, y - base * s + g
                m = meia * s + g
                saia = [(x + m, pe), (x + m * 0.5, pe - s * 0.07), (x + m * 0.2, pe + s * 0.05), (x - m * 0.25, pe - s * 0.05), (x - m * 0.6, pe + s * 0.03), (x - m, pe)]
                self.poligono([(x, topo)] + saia, tinta if passo == 0 else tom(cor, 0.72))
                if passo:
                    self.poligono([(x, topo), (x + m * 0.05, pe - s * 0.04), (x - m * 0.5, pe), (x - m * 0.95, pe)], tom(cor, 1.15))

    def montanha(self, x, y, l, h, rocha, neve=0.0, pe=None, tinta=None):
        """Pico com a face esquerda na luz, a direita na sombra e fendas que descem da crista."""
        r = self.r
        tinta = tinta or tom(rocha, 0.28)
        n = 9

        def encosta(lado):
            linha = []
            for i in range(n + 1):
                t = i / n
                desvio = r.uniform(-0.05, 0.05) * l if 0 < i < n else 0
                linha.append((x + lado * l * 0.5 * (t ** 0.86) + desvio, y - h * (1 - t) + (r.uniform(-0.03, 0.03) * h if 0 < i < n else 0)))
            return linha
        esq, dir_ = encosta(-1), encosta(1)
        crista = [(x, y - h)]
        cx = x
        for i in range(1, 7):
            cx += r.uniform(-0.05, 0.085) * l
            crista.append((cx, y - h * (1 - i / 6.0) + (h * 0.05 if i == 6 else 0)))
        self.ds.polygon([(x, y - h * 0.5), (x + l * 0.95, y + h * 0.03), (x - l * 0.3, y + h * 0.06)], fill=255)
        self.poligono(esq + crista[::-1], tom(rocha, 1.14))
        self.poligono(dir_ + crista[::-1], tom(rocha, 0.56))
        # Fendas: na luz são riscos escuros, na sombra são lascas claras.
        for i in range(1, 6):
            a = crista[i]
            desce = h * r.uniform(0.2, 0.36)
            self.poligono([a, (a[0] - l * r.uniform(0.08, 0.17), a[1] + desce), (a[0] - l * 0.015, a[1] + desce * 0.5)], tom(rocha, 0.78))
            self.poligono([a, (a[0] + l * r.uniform(0.07, 0.15), a[1] + desce), (a[0] + l * 0.02, a[1] + desce * 0.45)], tom(rocha, 0.74))
        if neve > 0:
            k = max(2, int(n * neve))
            base = esq[k]
            dentes = [base]
            fim = dir_[k]
            for i in range(1, 8):
                t = i / 8
                dentes.append((base[0] + (fim[0] - base[0]) * t, base[1] + (h * 0.13 if i % 2 else -h * 0.05) * r.uniform(0.6, 1.2)))
            self.poligono(esq[:k + 1] + dentes[1:] + dir_[k::-1], (233, 242, 243))
            self.poligono(crista[:max(2, k - 1)] + [dentes[5], dentes[6]] + dir_[k::-1], (160, 187, 200))
        if pe:
            for i in range(16):
                t = i / 15
                self.bola(x - l * 0.52 + l * 1.04 * t, y + h * 0.035 + r.uniform(-1, 1) * h * 0.02, h * r.uniform(0.05, 0.095), (*pe, 255))
        self.d.line(esq[::-1] + dir_[1:], fill=tinta, width=max(3, int(h * 0.028)), joint="curve")
        self.d.line(crista[:5], fill=tom(rocha, 0.42), width=max(2, int(h * 0.016)), joint="curve")

    def casa(self, x, y, s, telha, parede=(226, 212, 186)):
        self.sombra(x + s * 0.3, y, s * 0.8, s * 0.22)
        tinta = (44, 34, 32)
        self.poligono([(x - s * 0.5, y), (x - s * 0.5, y - s * 0.5), (x + s * 0.5, y - s * 0.5), (x + s * 0.5, y)], parede, tinta, 3)
        self.d.rectangle((x + s * 0.12, y - s * 0.5, x + s * 0.5, y), fill=tom(parede, 0.74))
        self.poligono([(x - s * 0.64, y - s * 0.44), (x - s * 0.3, y - s * 1.02), (x + s * 0.3, y - s * 1.02), (x + s * 0.64, y - s * 0.44)], telha, tinta, 3)
        self.poligono([(x + s * 0.08, y - s * 0.46), (x + s * 0.06, y - s * 0.99), (x + s * 0.29, y - s * 0.99), (x + s * 0.6, y - s * 0.46)], tom(telha, 0.72))

    def torre(self, x, y, l, h, telha, parede=(206, 200, 188), ponta=True):
        tinta = (44, 38, 38)
        self.sombra(x + l * 0.8, y, l * 1.1, l * 0.3)
        self.poligono([(x - l / 2, y), (x - l / 2, y - h), (x + l / 2, y - h), (x + l / 2, y)], parede, tinta, 3)
        self.d.rectangle((x + l * 0.08, y - h + 2, x + l / 2 - 2, y - 2), fill=tom(parede, 0.7))
        self.d.rectangle((x - l * 0.2, y - h * 0.7, x - l * 0.02, y - h * 0.5), fill=(40, 44, 52))
        if ponta:
            self.poligono([(x - l * 0.72, y - h), (x, y - h - l * 1.5), (x + l * 0.72, y - h)], telha, tinta, 3)
            self.poligono([(x + l * 0.05, y - h - 2), (x, y - h - l * 1.42), (x + l * 0.62, y - h - 2)], tom(telha, 0.68))
        else:
            for k in (-0.5, -0.1, 0.3):
                self.d.rectangle((x + k * l, y - h - l * 0.28, x + (k + 0.2) * l, y - h), fill=parede, outline=tinta)

    def cristal(self, x, y, s, cor, giro=0.0):
        c, n = math.cos(giro), math.sin(giro)

        def p(a, b):
            return x + (a * c - b * n) * s, y + (a * n + b * c) * s
        contorno = [p(-0.2, 0), p(-0.26, -0.9), p(0, -1.35), p(0.24, -0.85), p(0.2, 0)]
        self.poligono(contorno, cor, tom(cor, 0.35), max(3, int(s * 0.07)))
        self.poligono([p(-0.02, 0), p(-0.02, -0.82), p(0, -1.3), p(0.22, -0.84), p(0.18, 0)], tom(cor, 0.66))
        self.poligono([p(-0.17, -0.1), p(-0.21, -0.86), p(-0.05, -1.16), p(-0.08, -0.8)], tom(cor, 1.4))
