"""Gera os rostos, as sobrancelhas, as pinturas, as cicatrizes, as escamas e os traços de raça do herói.

Uso: python ferramentas/aparencia/rostos.py

Os rostos são os dos corpos VRoid (CC0) dos moradores, postos no espaço do osso da cabeça e com o tom
da pele igualado ao do corpo. Tudo o mais é desenhado aqui, no mapa que os sete rostos têm em comum.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from trajes import MORADORES, SAIDA, Corpo
from converter_vrm import Glb

ROSTOS = ["capuz", "rapaz", "nobre", "moca", "agil", "criada", "longa", "dama"]
N = 1024


def rostos():
    g = Glb()
    alvo = np.array([244.0, 222.0, 200.0])
    limpa = np.asarray(Image.open(MORADORES / "rosto_criada.png").convert("RGBA"), np.float32)[:N]
    for nome in ROSTOS:
        c = Corpo(nome)
        m = c.malha("rosto")
        escala = 0.2377 / np.ptp(m.pos[:, 1])
        m.pos = (m.pos - c.onde["J_Bip_C_Head"]) * escala
        g.malha(nome, {"pos": m.pos.astype(np.float32), "nor": m.nor.astype(np.float32), "uv": m.uv.astype(np.float32), "ind": m.tri.ravel()}, True)
        a = np.asarray(Image.open(MORADORES / f"rosto_{nome}.png").convert("RGBA"), np.float32).copy()
        if nome == "agil":
            a[:N] = limpa  # o original traz um desenho pintado no rosto
        testa = a[int(0.2 * N):int(0.35 * N), int(0.35 * N):int(0.65 * N), :3].mean((0, 1))
        a[:N, :, :3] *= alvo / testa
        Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").save(SAIDA / f"rosto_{nome}.png", optimize=True)
    g.gravar(SAIDA / "rostos.glb")
    for sexo in ("homem", "mulher"):  # o corpo acompanha o tom do rosto
        p = np.asarray(Image.open(SAIDA / f"pele_{sexo}.png").convert("RGB"), np.float32).copy()
        peito = p[int(0.33 * N):int(0.4 * N), int(0.42 * N):int(0.58 * N)].mean((0, 1))
        escuro = p.mean(-1) < 90
        q = p * (alvo / peito)
        q[escuro] = p[escuro]
        Image.fromarray(q.clip(0, 255).astype(np.uint8)).save(SAIDA / f"pele_{sexo}.png", optimize=True)


def sobrancelhas():
    """Uma por faixa de 1024x128, na mesma ordem de dados/classes.json."""
    formas = {  # começo, meio e ponta (x de dentro para fora), grossura
        "suave": ([0.5, 0.36, 0.5], 0.16), "grossa": ([0.56, 0.36, 0.46], 0.34), "reta": ([0.44, 0.42, 0.44], 0.22),
        "arqueada": ([0.66, 0.2, 0.62], 0.16), "brava": ([0.78, 0.44, 0.2], 0.27), "falhada": ([0.56, 0.36, 0.46], 0.28),
    }
    im = Image.new("L", (N * 2, 256 * len(formas)), 0)
    d = ImageDraw.Draw(im)
    for i, (nome, (y, grossa)) in enumerate(formas.items()):
        for lado in (-1, 1):
            cima, baixo = [], []
            for t in np.linspace(0, 1, 40):
                x = 0.5 + lado * (0.045 + 0.37 * t)
                c = (1 - t) ** 2 * y[0] + 2 * t * (1 - t) * (2 * y[1] - (y[0] + y[2]) / 2) + t * t * y[2]
                g = grossa * (0.72 + 0.5 * t - 1.15 * t ** 3) * min(1, t * 9 + 0.35) / 2
                cima.append((x * N * 2, (i + c - g) * 256))
                baixo.append((x * N * 2, (i + c + g) * 256))
            d.polygon(cima + baixo[::-1], fill=255)
        if nome == "falhada":
            x = (0.5 - 0.3) * N * 2
            d.polygon([(x, i * 256), (x + 34, i * 256), (x - 16, (i + 1) * 256), (x - 50, (i + 1) * 256)], fill=0)
    im.resize((N, 128 * len(formas)), Image.LANCZOS).save(SAIDA / "sobrancelhas.png", optimize=True)


def marca(nome, desenhar, modo="L", borra=0.8, tamanho=N):
    g = 2
    im = Image.new(modo, (tamanho * g, tamanho * g), 0)
    desenhar(ImageDraw.Draw(im), lambda *p: [(x * tamanho * g, y * tamanho * g) for x, y in p], tamanho * g)
    im.resize((tamanho, tamanho), Image.LANCZOS).filter(ImageFilter.GaussianBlur(borra)).save(SAIDA / f"{nome}.png", optimize=True)


def dois(pts):
    return [pts, [(1 - x, y) for x, y in pts]]


def pinturas():
    """No mapa do rosto: olhos perto de (0,34 e 0,66; 0,54), nariz em 0,65 e boca em 0,76."""
    def guerra(d, p, n):
        for y in (0.6, 0.645):
            for q in dois([(0.2, y - 0.01), (0.43, y + 0.012), (0.42, y + 0.034), (0.21, y + 0.016)]):
                d.polygon(p(*q), fill=255)

    def faixa(d, p, n):
        d.polygon(p((0.1, 0.47), (0.5, 0.5), (0.9, 0.47), (0.9, 0.6), (0.62, 0.615), (0.5, 0.58), (0.38, 0.615), (0.1, 0.6)), fill=255)

    def presas(d, p, n):
        for q in dois([(0.25, 0.6), (0.3, 0.61), (0.315, 0.79)]) + dois([(0.33, 0.62), (0.37, 0.62), (0.365, 0.73)]):
            d.polygon(p(*q), fill=255)
        d.polygon(p((0.485, 0.79), (0.515, 0.79), (0.5, 0.88)), fill=255)

    def lua(d, p, n):
        d.ellipse(p((0.455, 0.3), (0.545, 0.39)), fill=255)
        d.ellipse(p((0.463, 0.287), (0.537, 0.361)), fill=0)
        for x in (0.4, 0.43, 0.57, 0.6):
            r = 0.007 if x in (0.4, 0.6) else 0.01
            d.ellipse(p((x - r, 0.36 - r), (x + r, 0.36 + r)), fill=255)
        for q in dois([(0.3, 0.615), (0.345, 0.625), (0.325, 0.7)]):
            d.polygon(p(*q), fill=255)

    def lagrima(d, p, n):
        for q in dois([(0.33, 0.6), (0.35, 0.6), (0.346, 0.84), (0.334, 0.84)]):
            d.polygon(p(*q), fill=255)
        d.polygon(p((0.49, 0.28), (0.51, 0.28), (0.506, 0.5), (0.494, 0.5)), fill=255)

    for f in (guerra, faixa, presas, lua, lagrima):
        marca("pintura_" + f.__name__, f)


def cicatrizes():
    def traco(d, p, n, pts, grossa):
        pts = np.array(pts)
        t = np.linspace(0, 1, len(pts))
        v = np.gradient(pts, axis=0)
        nor = np.stack([-v[:, 1], v[:, 0]], 1) / np.linalg.norm(v, axis=1, keepdims=True)
        g = (grossa * np.sin(np.pi * np.clip(t * 0.96 + 0.02, 0, 1)) ** 0.6)[:, None]
        d.polygon(p(*map(tuple, np.concatenate([pts + nor * g, (pts - nor * g)[::-1]]))), fill=255)

    def olho(d, p, n):
        traco(d, p, n, [(0.37, 0.37), (0.36, 0.44), (0.342, 0.53), (0.33, 0.62), (0.31, 0.7)], 0.0075)

    def nariz(d, p, n):
        traco(d, p, n, [(0.36, 0.615), (0.43, 0.603), (0.5, 0.612), (0.57, 0.6), (0.65, 0.618)], 0.0065)

    def garras(d, p, n):
        for k in range(3):
            traco(d, p, n, [(0.79 - 0.05 * k, 0.56 + 0.015 * k), (0.74 - 0.05 * k, 0.65 + 0.01 * k), (0.68 - 0.05 * k, 0.73 + 0.01 * k)], 0.0065)

    def boca(d, p, n):
        traco(d, p, n, [(0.44, 0.69), (0.435, 0.75), (0.442, 0.8), (0.425, 0.86)], 0.0065)

    for f in (olho, nariz, garras, boca):
        marca("cicatriz_" + f.__name__, f)


def escamas():
    """Alfa por zona: bochecha e testa no rosto; ombro, antebraço e canela no corpo."""
    def telha(largura, altura, passo, peso):
        im = Image.new("LA", (largura, altura), (0, 0))
        d = ImageDraw.Draw(im)
        r = passo * 0.62
        for i, y in enumerate(np.arange(altura + passo, -passo, -passo * 0.55)):
            for x in np.arange(-passo + (i % 2) * passo / 2, largura + passo, passo):
                w = peso(x / largura, y / altura)
                if w < 0.35:
                    continue
                k = r * min(1, w + 0.15)
                d.ellipse([x - k, y - k, x + k, y + k], fill=(70, 255))
                d.ellipse([x - k * 0.84, y - k * 0.95, x + k * 0.84, y + k * 0.72], fill=(int(170 + 50 * ((i * 7 + int(x)) % 3) / 2), 255))
        return im

    def rosto(x, y):
        lado = abs(x - 0.5)
        bochecha = np.clip((lado - 0.2) / 0.1, 0, 1) * np.clip((y - 0.5) / 0.06, 0, 1) * np.clip((0.86 - y) / 0.08, 0, 1)
        testa = np.clip((lado - 0.13) / 0.14, 0, 1) * np.clip((0.44 - y) / 0.06, 0, 1) * np.clip((y - 0.14) / 0.06, 0, 1)
        return max(bochecha, testa)

    def corpo(x, y):
        fora = min(abs(x - 0.118), abs(x - 0.882))
        braco = np.clip((0.085 - fora) / 0.03, 0, 1)
        return max(braco * (y < 0.14), braco * (0.27 < y < 0.49), braco * (0.68 < y < 0.96), (0.25 < x < 0.75) * (0.14 > y > 0.03) * np.clip((abs(x - 0.5) - 0.17) / 0.05, 0, 1))

    telha(N, N, 30, rosto).save(SAIDA / "escamas_rosto.png", optimize=True)
    telha(N, N, 26, corpo).save(SAIDA / "escamas_corpo.png", optimize=True)


# --- traços em volume, no espaço do osso ---

def tubo(pts, raios, lados=12, achata=1.0, ponta=True):
    pts = np.array(pts, float)
    v = np.gradient(pts, axis=0)
    v /= np.linalg.norm(v, axis=1, keepdims=True)
    ref = np.array([0.0, 0.0, 1.0])
    pos, nor, tri = [], [], []
    for p, t, r in zip(pts, v, raios):
        a = np.cross(t, ref)
        a /= np.linalg.norm(a) + 1e-9
        b = np.cross(a, t)
        for k in range(lados):
            w = 2 * np.pi * k / lados
            n = a * np.cos(w) + b * np.sin(w) * achata
            pos.append(p + n * r)
            nor.append(a * np.cos(w) * achata + b * np.sin(w))
    for i in range(len(pts) - 1):
        for k in range(lados):
            q = (k + 1) % lados
            tri += [[i * lados + k, i * lados + q, (i + 1) * lados + k], [i * lados + q, (i + 1) * lados + q, (i + 1) * lados + k]]
    return np.array(pos), np.array(nor), np.array(tri)


def folha(contorno, fundo, grossura):
    """Orelha: folha côncava de dois lados. `contorno`: (largura, avanço) ao longo de `fundo`."""
    eixo = np.array(fundo, float)
    pos, tri = [], []
    col = 7
    for (largura, oco), p in zip(contorno, eixo):
        for face in (0, 1):
            for t in np.linspace(-1, 1, col):
                pos.append(p + [0, 0, 0] + np.array(largura) * t + np.array(oco) * (1 - t * t) + np.array(grossura) * face * (1 - t * t))
    for i in range(len(eixo) - 1):
        for face in (0, 1):
            for k in range(col - 1):
                a, b = i * 2 * col + face * col + k, (i + 1) * 2 * col + face * col + k
                q = [[a, a + 1, b], [a + 1, b + 1, b]]
                tri += q if face else [t[::-1] for t in q]
    pos, tri = np.array(pos), np.array(tri)
    nor = np.zeros_like(pos)
    for t in tri:
        f = np.cross(pos[t[1]] - pos[t[0]], pos[t[2]] - pos[t[0]])
        for k in t:
            nor[k] += f
    return pos, nor / (np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9), tri


def espelhar(m):
    pos, nor, tri = m
    return pos * [-1, 1, 1], nor * [-1, 1, 1], tri[:, ::-1]


def tracos():
    g = Glb()

    def por(nome, *ms):
        base, tri = 0, []
        for m in ms:
            tri.append(m[2] + base)
            base += len(m[0])
        pos = np.concatenate([m[0] for m in ms])
        g.malha(nome, {"pos": pos.astype(np.float32), "nor": np.concatenate([m[1] for m in ms]).astype(np.float32),
                       "uv": np.full((len(pos), 2), 0.12, np.float32), "ind": np.concatenate(tri).ravel()}, False)

    # Orelha longa: sai da orelha do rosto (x 0,1; y 0,06), para fora e para trás.
    t = np.linspace(0, 1, 9)
    eixo = [[0.092 + 0.125 * k, 0.062 + 0.045 * k + 0.02 * k * k, 0.012 + 0.05 * k] for k in t]
    forma = [([0, 0.03 * (1 - k) ** 0.7 * (1 + 0.5 * np.sin(k * np.pi)) + 0.0008, 0.004], [0, 0, 0.01 * (1 - k)]) for k in t]
    longa = folha(forma, eixo, [0, 0, -0.011])
    por("orelhas_longas__pele", longa, espelhar(longa))
    # Orelha de fera: triângulo de pé no alto da cabeça.
    eixo = [[0.07 + 0.03 * k, 0.185 + 0.115 * k, 0.0 + 0.012 * k] for k in t]
    forma = [([0.046 * (1 - k) ** 0.8 + 0.0008, 0.012 * (1 - k), 0.012 * (1 - k)], [0, 0, 0.022 * (1 - k)]) for k in t]
    fera = folha(forma, eixo, [0, 0, 0.012])
    dentro = folha([([w[0] * 0.62, w[1] * 0.62, w[2] * 0.62], [0, 0, o[2] - 0.0045]) for w, o in forma[:8]], eixo[:8], [0, 0, 0.001])
    por("orelhas_fera__cabelo", fera, espelhar(fera))
    por("orelhas_fera__dentro", dentro, espelhar(dentro))
    # Chifres: sobem da testa, vão para trás e viram para cima.
    k = np.linspace(0, 1, 16)
    pts = np.stack([0.06 + 0.055 * np.sin(k * 2.1), 0.185 + 0.05 * k + 0.1 * k ** 2.2, -0.055 + 0.16 * k - 0.03 * k ** 3], 1)
    raio = 0.021 * (1 - k) ** 0.75 * (1 + 0.1 * (np.arange(16) % 2)) + 0.0008
    chifre = tubo(pts, raio, 10)
    por("chifres__chifre", chifre, espelhar(chifre))
    # Cauda, no espaço do quadril: desce, abre para trás e a ponta sobe.
    k = np.linspace(0, 1, 22)
    pts = np.stack([0.05 * np.sin(k * 4.0), 0.02 - 0.5 * np.sin(k * 1.9) + 0.22 * k ** 3, 0.1 + 0.34 * k + 0.1 * np.sin(k * 3.1)], 1)
    raio = 0.022 + 0.045 * np.sin(np.clip(k * 1.05, 0, 1) * np.pi) ** 1.3 * (0.4 + k)
    raio[-3:] *= [0.8, 0.5, 0.03]
    por("cauda__cabelo", tubo(pts, raio, 12))
    g.gravar(SAIDA / "tracos.glb")


if __name__ == "__main__":
    rostos()
    sobrancelhas()
    pinturas()
    cicatrizes()
    escamas()
    tracos()
