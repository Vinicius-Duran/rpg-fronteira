"""Gera os rostos, as sobrancelhas, as pinturas, as cicatrizes, as escamas e os traços de raça do herói.

Uso: python ferramentas/aparencia/rostos.py

Os rostos são os dos corpos VRoid (CC0) dos moradores, postos no espaço do osso da cabeça e com o tom
da pele igualado ao do corpo. Tudo o mais é desenhado aqui, no mapa que os sete rostos têm em comum.
"""
import json
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from trajes import MORADORES, SAIDA, Corpo, suave
from converter_vrm import Glb

ROSTOS = ["capuz", "rapaz", "nobre", "moca", "agil", "criada", "longa", "dama"]
N = 1024


def normal_de_desenho(p):
    """Para a luz, a frente do rosto é um plano só, dos olhos à boca, e a virada cabe na beira: a borda da
    sombra cai na lateral e sob o queixo, sem nunca cruzar a boca. A profundidade diz onde a frente acaba."""
    vira = suave(-0.066, 0.005, p[:, 2])[:, None]
    fora = p * [1, 1, 0] - [0, 0.03, 0]
    fora[:, 1] *= np.where(fora[:, 1] > 0, 0.4, 1.0)
    nor = np.array([0, 0, -1.0]) * (1 - vira) + fora / (np.linalg.norm(fora, axis=1, keepdims=True) + 1e-9) * vira
    return nor / np.linalg.norm(nor, axis=1, keepdims=True)


def rosto_de_morador(nome, nor):
    """Os moradores têm os mesmos rostos e a mesma luz: troca só as normais, no lugar."""
    arquivo = MORADORES / f"corpo_{nome}.glb"
    d = bytearray(arquivo.read_bytes())
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    a = j["accessors"][next(m for m in j["meshes"] if m["name"] == "rosto")["primitives"][0]["attributes"]["NORMAL"]]
    de = 28 + n + j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
    novo = nor.astype("<f4").tobytes()
    assert a["componentType"] == 5126 and a["count"] == len(nor) and "byteStride" not in j["bufferViews"][a["bufferView"]]
    d[de:de + len(novo)] = novo
    arquivo.write_bytes(d)


PELE = np.array([244.0, 222.0, 200.0])


def um_tom_so(a):
    """As folhas da VRoid são creme no meio do rosto e no peito e pêssego na orelha, no queixo, no pescoço e nas
    mãos: lado a lado parecem duas peles. Tudo vai para PELE e da pintura fica meia sombra e um resto de calor."""
    luz = (a @ [0.3, 0.59, 0.11])[..., None] / (PELE @ [0.3, 0.59, 0.11])
    return PELE * luz ** 0.5 * (a / PELE / np.maximum(luz, 0.01)) ** 0.25


def rostos():
    g = Glb()
    y, x = np.mgrid[:N, :N] / N
    feicoes = (suave(0.17, 0.25, x) * suave(0.83, 0.75, x) * suave(0.4, 0.46, y) * suave(0.84, 0.78, y))[..., None]
    limpa = np.asarray(Image.open(MORADORES / "rosto_criada.png").convert("RGBA"), np.float32)[:N]
    for nome in ROSTOS:
        c = Corpo(nome)
        m = c.malha("rosto")
        escala = 0.2377 / np.ptp(m.pos[:, 1])
        m.pos = (m.pos - c.onde["J_Bip_C_Head"]) * escala
        m.nor = normal_de_desenho(m.pos)
        rosto_de_morador(nome, m.nor)
        g.malha(nome, {"pos": m.pos.astype(np.float32), "nor": m.nor.astype(np.float32), "uv": m.uv.astype(np.float32), "ind": m.tri.ravel()}, True)
        a = np.asarray(Image.open(MORADORES / f"rosto_{nome}.png").convert("RGBA"), np.float32).copy()
        if nome == "agil":
            a[:N] = limpa  # o original traz um desenho pintado no rosto
        # Olhos, nariz, boca e corado ficam como no desenho, só levados ao mesmo tom.
        face = np.median(a[int(0.68 * N):int(0.73 * N), int(0.44 * N):int(0.48 * N), :3], (0, 1))  # sem corado
        a[:N, :, :3] = um_tom_so(a[:N, :, :3]) * (1 - feicoes) + a[:N, :, :3] * PELE / face * feicoes
        Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").save(SAIDA / f"rosto_{nome}.png", optimize=True)
    g.gravar(SAIDA / "rostos.glb")
    for sexo in ("homem", "mulher"):  # o corpo acompanha o tom do rosto
        p = np.asarray(Image.open(SAIDA / f"pele_{sexo}.png").convert("RGB"), np.float32).copy()
        pele = suave(90, 170, p.mean(-1))[..., None]  # a roupa de baixo fica
        q = um_tom_so(p) * pele + p * (1 - pele)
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

    def rosto_de_pedra(x, y):
        """A pedra toma mais do rosto que a escama: testa, bochecha e queixo, para se ver com qualquer cabelo."""
        lado = abs(x - 0.5)
        mandibula = np.clip((lado - 0.1) / 0.1, 0, 1) * np.clip((y - 0.68) / 0.06, 0, 1) * np.clip((0.98 - y) / 0.06, 0, 1)
        return max(rosto(x, y), mandibula, np.clip((lado - 0.16) / 0.08, 0, 1) * np.clip((y - 0.6) / 0.05, 0, 1) * np.clip((0.9 - y) / 0.08, 0, 1))

    def corpo(x, y):
        fora = min(abs(x - 0.118), abs(x - 0.882))
        braco = np.clip((0.085 - fora) / 0.03, 0, 1)
        return max(braco * (y < 0.14), braco * (0.27 < y < 0.49), braco * (0.68 < y < 0.96), (0.25 < x < 0.75) * (0.14 > y > 0.03) * np.clip((abs(x - 0.5) - 0.17) / 0.05, 0, 1))

    def pedra(passo, peso):
        """Placas quebradas: a célula de cada semente, com a fresta escura."""
        sorte = np.random.default_rng(8)
        n = N // passo + 2
        sementes = (np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1) + sorte.uniform(-0.1, 0.9, (n, n, 2)) - 0.5) * passo
        y, x = np.mgrid[0:N, 0:N]
        perto = np.full((N, N, 2), 1e9)
        dono = np.zeros((N, N), int)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                i, k = np.clip(y // passo + dy, 0, n - 1), np.clip(x // passo + dx, 0, n - 1)
                d = np.hypot(x - sementes[i, k, 0], y - sementes[i, k, 1])
                novo = d < perto[..., 0]
                perto[..., 1] = np.where(novo, perto[..., 0], np.minimum(perto[..., 1], np.where(d > perto[..., 0], d, 1e9)))
                dono = np.where(novo, i * n + k, dono)
                perto[..., 0] = np.where(novo, d, perto[..., 0])
        fica = np.array([peso(*np.clip(q / N, 0, 1)) > 0.15 for q in sementes.reshape(-1, 2)])[dono]
        tom = sorte.uniform(170, 235, n * n)[dono]
        beira = perto[..., 1] - perto[..., 0]
        cinza = np.where(beira < 3.5, 80, np.where(beira < 7, tom + 20, tom))
        return Image.fromarray(np.stack([cinza, fica * 255], -1).clip(0, 255).astype(np.uint8), "LA")

    pedra(44, rosto_de_pedra).save(SAIDA / "pedra_rosto.png", optimize=True)
    pedra(40, corpo).save(SAIDA / "pedra_corpo.png", optimize=True)
    telha(N, N, 30, rosto).save(SAIDA / "escamas_rosto.png", optimize=True)
    telha(N, N, 26, corpo).save(SAIDA / "escamas_corpo.png", optimize=True)


# --- traços em volume, no espaço do osso ---

def tubo(pts, raios, lados=12):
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
            n = a * np.cos(w) + b * np.sin(w)
            pos.append(p + n * r)
            nor.append(a * np.cos(w) + b * np.sin(w))
    for i in range(len(pts) - 1):
        for k in range(lados):
            q = (k + 1) % lados
            tri += [[i * lados + k, (i + 1) * lados + k, i * lados + q], [i * lados + q, (i + 1) * lados + k, (i + 1) * lados + q]]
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
    # Chifres: sobem da testa e só no alto vão para trás: o meio passa pela frente do rabo de cavalo.
    k = np.linspace(0, 1, 16)
    pts = np.stack([0.056 + 0.06 * np.sin(k * 2.1), 0.172 + 0.09 * k + 0.073 * k ** 2.2, -0.058 + 0.115 * k ** 2.6], 1)
    raio = 0.021 * (1 - k) ** 0.75 * (1 + 0.1 * (np.arange(16) % 2)) + 0.0008
    chifre = tubo(pts, raio, 10)
    por("chifres__chifre", chifre, espelhar(chifre))
    # Lascas do meio-gigante: pedra que rompe o couro cabeludo, da têmpora para trás. Somem sob o elmo como
    # os chifres, de quem levam o começo do nome.
    lascas = []
    for volta, y, longa, grossa in ((0.62, 0.168, 0.075, 0.019), (0.98, 0.185, 0.1, 0.024), (1.36, 0.176, 0.082, 0.021), (1.74, 0.15, 0.06, 0.017)):
        raiz = np.array([0.1 * np.sin(volta), y, 0.01 - 0.105 * np.cos(volta)])
        para = np.array([0.75 * np.sin(volta), 0.8, 0.45 - 0.35 * np.cos(volta)])
        para /= np.linalg.norm(para)
        pts = [raiz + para * longa * q for q in (0, 0.3, 0.62, 0.9, 1)]
        lasca = tubo(pts, [grossa, grossa * 1.1, grossa * 0.86, grossa * 0.34, 0.0008], 5)
        lascas += [lasca, espelhar(lasca)]
    por("chifres_pedra__pedra", *lascas)
    # Cauda, no espaço do osso dela: sai reto para trás, passa por fora da capa, cai e a ponta sobe.
    k = np.linspace(0, 1, 26)
    pts = np.stack([np.interp(k, *e) for e in (([0, 0.5, 1], [0, 0.02, -0.03]),
        ([0, 0.14, 0.28, 0.45, 0.62, 0.78, 0.9, 1], [0.02, 0.01, -0.02, -0.13, -0.28, -0.39, -0.38, -0.3]),
        ([0, 0.14, 0.28, 0.45, 0.62, 0.78, 0.9, 1], [-0.03, 0.08, 0.19, 0.27, 0.31, 0.36, 0.43, 0.48]))], 1)
    for _ in range(3):
        pts[1:-1] = (pts[:-2] + 2 * pts[1:-1] + pts[2:]) / 4
    raio = 0.02 + 0.045 * np.sin(np.clip(k * 1.05, 0, 1) * np.pi) ** 1.3 * (0.35 + k)
    raio[-3:] *= [0.8, 0.5, 0.03]
    por("cauda__cabelo", tubo(pts, raio, 12))
    # Presas do meio-gigante: saem do lábio de baixo, perto do canto da boca.
    presa = tubo([[0.019 + 0.007 * q, -0.02 + 0.042 * q, -0.081 - 0.022 * np.sin(q * 2.0)] for q in np.linspace(0, 1, 8)], 0.0078 * (1 - np.linspace(0, 1, 8) ** 2.2) + 0.0004, 8)
    por("presas__osso", presa, espelhar(presa))
    g.gravar(SAIDA / "tracos.glb")


# --- barbas e adornos, no mesmo espaço ---

def queixo(volta, y):
    """Ponto da pele na metade de baixo do rosto. `volta` em radianos, 0 na frente."""
    alturas = [-0.045, -0.03, -0.01, 0.01, 0.03, 0.06]
    meia, frente = np.interp(y, alturas, [0.026, 0.045, 0.061, 0.078, 0.096, 0.099]), np.interp(y, alturas, [-0.078, -0.09, -0.09, -0.094, -0.1, -0.1])
    return np.array([meia * np.sin(volta), y, -0.01 + (frente + 0.01) * np.cos(volta)])


def mecha(eixo, largura, fundo, fora, tom):
    """Fio grosso de pelo: seção em losango achatado, que incha no meio e acaba em ponta."""
    eixo = np.array(eixo, float)
    n = len(eixo)
    t = np.linspace(0, 1, n)
    v = np.gradient(eixo, axis=0)
    v /= np.linalg.norm(v, axis=1, keepdims=True)
    lado = np.cross(v, np.array(fora, float))
    lado /= np.linalg.norm(lado, axis=1, keepdims=True) + 1e-9
    alto = np.cross(lado, v)
    cheio = (0.5 + 0.5 * np.sin(np.pi * np.minimum(t * 1.5, 1) / 2)) * (1 - t ** 2.6) + 0.01
    secao = [(-1, 0), (-0.5, 0.75), (0, 1), (0.5, 0.75), (1, 0), (0, -0.6)]
    pos = np.array([[p + l * a * largura * c + h * b * fundo * c for a, b in secao] for p, l, h, c in zip(eixo, lado, alto, cheio)])
    nor = np.array([[l * a * 0.8 + h * b for a, b in secao] for l, h in zip(lado, alto)])
    uv = np.array([[[tom + 0.05 * a, 0.08 + 0.84 * q] for a, _ in secao] for q in t])
    tri = [[i * 6 + k, (i + 1) * 6 + k, i * 6 + (k + 1) % 6] for i in range(n - 1) for k in range(6)]
    tri += [[i * 6 + (k + 1) % 6, (i + 1) * 6 + k, (i + 1) * 6 + (k + 1) % 6] for i in range(n - 1) for k in range(6)]
    return pos.reshape(-1, 3), nor.reshape(-1, 3) / np.linalg.norm(nor.reshape(-1, 3), axis=1, keepdims=True), np.array(tri), uv.reshape(-1, 2)


def gravar_solto(caminho, **malhas):
    g = Glb()
    for nome, ms in malhas.items():
        base, tri = 0, []
        for m in ms:
            p, t = m[0], m[2]
            # O sentido do triângulo segue a normal: o contorno preto é o avesso da malha.
            face = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
            tri.append(np.where(((face * m[1][t].sum(1)).sum(1) < 0)[:, None], t[:, ::-1], t) + base)
            base += len(p)
        g.malha(nome, {"pos": np.concatenate([m[0] for m in ms]).astype(np.float32), "nor": np.concatenate([m[1] for m in ms]).astype(np.float32),
                       "uv": np.concatenate([m[3] if len(m) > 3 else np.full((len(m[0]), 2), 0.12) for m in ms]).astype(np.float32), "ind": np.concatenate(tri).ravel()}, False)
    g.gravar(SAIDA / caminho)


def barba(nome, comprido, cheia):
    """Camadas de mechas da costeleta ao queixo, a de baixo mais longa, e o bigode que desce até elas."""
    sorte = np.random.default_rng(3)
    fios = []
    camadas = [(-0.036, 1.0, 0.0), (-0.022, 0.8, 0.5), (-0.008, 0.55, 0.0)] if cheia else [(-0.034, 1.0, 0.0), (-0.02, 0.8, 0.5)]
    for c, (y0, parte, desvio) in enumerate(camadas):
        for i in range(-7, 8):
            volta = (i + desvio) * 0.2
            lado = abs(volta) / 1.5
            if lado > 1.0 or (c == 2 and lado < 0.32):  # a boca fica livre
                continue
            y = y0 + 0.075 * lado ** 1.6
            raiz = queixo(volta, y)
            fora = np.array([np.sin(volta), 0, -np.cos(volta)])
            longo = comprido * parte * (1 - 0.72 * lado ** 0.8) * sorte.uniform(0.86, 1.14)
            gordo = (0.016 if cheia else 0.007) * (1 - 0.45 * lado)
            eixo = []
            if not cheia and lado > 0.2:  # curta, ela deita pela mandíbula na direção do queixo
                for t in np.linspace(0, 1, 7):
                    v = volta * (1 - 0.5 * t)
                    eixo.append(queixo(v, y0 + 0.004 + 0.075 * (abs(v) / 1.5) ** 1.6) + np.array([np.sin(v), -0.35, -np.cos(v)]) * (0.001 + 0.008 * np.sin(np.pi * min(1, 0.25 + t * 0.6))))
                fios.append(mecha(eixo, 0.0135, 0.0055, fora, sorte.uniform(0.15, 0.85)))
                continue
            for t in np.linspace(0, 1, 9):
                p = raiz + fora * (-0.004 if cheia else 0.005) + fora * gordo * np.sin(np.pi * min(t * 1.25 + 0.12, 1)) * 1.4 + [0, -longo * t, 0]
                p[0] *= 1 - (0.5 if cheia else 0.25) * t ** 1.4  # fecha em ponta
                p[0] += 0.006 * np.sin(t * 5 + i * 1.7) * t * (comprido / 0.2)
                p[2] += (0.02 if cheia else 0.008) * t * t
                eixo.append(p)
            fios.append(mecha(eixo, (0.0165 if cheia else 0.0115) * (1 - 0.3 * lado), 0.011 if cheia else 0.005, fora, sorte.uniform(0.15, 0.85)))
    # Costeleta: liga a barba ao cabelo.
    for s in (-1, 1):
        for k in range(3):
            topo = queixo(s * (1.28 + 0.12 * k), 0.06)
            fundo = queixo(s * (1.02 + 0.16 * k), -0.008)
            fora = np.array([s * 0.96, 0, -0.28])
            fios.append(mecha([topo + (fundo - topo) * t + fora * (0.002 + (0.011 if cheia else 0.005) * np.sin(np.pi * min(t + 0.15, 1))) for t in np.linspace(0, 1, 7)], 0.012, 0.007 if cheia else 0.004, fora, 0.3 + 0.2 * k))
        # Bigode: três mechas do meio do lábio para o canto da boca, e a de fora desce até a barba.
        for k, (fim_x, fim_y) in enumerate(((0.024, -0.02), (0.036, -0.031), (0.046, -0.046 if cheia else -0.038))):
            a, c = np.array([s * (0.002 + 0.003 * k), 0.0 + 0.0015 * k, -0.096]), np.array([s * fim_x, fim_y, -0.082 if cheia else -0.079])
            b = np.array([s * (0.014 + 0.008 * k), 0.002 - 0.003 * k, -0.101])
            fios.append(mecha([a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t * t + [0, 0, -(0.006 if cheia else 0.002) * np.sin(np.pi * t)] for t in np.linspace(0, 1, 8)], 0.0068 if cheia else 0.005, 0.0055 if cheia else 0.0035, [0, 0.1, -1], 0.25 + 0.2 * k))
    gravar_solto(f"barba_{nome}.glb", barba__cabelo=fios)


def girar(perfil, n=40, fecha=True, de=0.0, ate=2 * np.pi, chapa=False):
    """Superfície em volta da cabeça: `perfil(ângulo)` devolve os pontos de baixo para cima.
    `chapa`: o perfil vai pela face de cima e volta pela de baixo."""
    ang = np.linspace(de, ate, n, endpoint=not fecha)
    p = np.array([perfil(a) for a in ang])
    a, b = p.shape[:2]
    tri = []
    for i in range(a if fecha else a - 1):
        for k in range(b - 1):
            q = [i * b + k, (i + 1) % a * b + k, i * b + k + 1, (i + 1) % a * b + k + 1]
            tri += [[q[0], q[1], q[2]], [q[2], q[1], q[3]]]
    tri, pos = np.array(tri), p.reshape(-1, 3)
    nor = np.zeros_like(pos)
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for k in range(3):
        np.add.at(nor, tri[:, k], face)
    if (nor.reshape(a, b, 3)[:, :b // 2, 1].sum() if chapa else (nor * (pos - [0, 0.08, 0.01])).sum()) < 0:
        nor = -nor
    u = np.repeat(np.abs(np.linspace(-1, 1, a)) * 0.2 + 0.015, b)
    return pos, nor / (np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9), tri, np.stack([u, np.tile(np.linspace(0.97, 0.55, b), a)], 1)


def adornos():
    def em(a, r, rz, y):
        return [r * np.sin(a), y, 0.008 - rz * np.cos(a)]

    # Chapéu de estrada: aba larga que cai dos lados, copa vincada e fita.
    def aba(a):
        cai = 0.012 * np.cos(2 * a) - 0.004  # a aba passa por cima da orelha longa
        linha = [em(a, 0.126 + 0.1 * t, 0.136 + 0.104 * t, 0.15 + cai * t * t - 0.006 * np.sin(np.pi * t)) for t in np.linspace(0, 1, 6)]
        return linha + [[x * 0.985, y - 0.009, z * 0.985] for x, y, z in linha[::-1]]

    def copa(a):
        linha = []
        for t in np.linspace(0, 1, 10):
            r = 1 - 0.2 * t if t < 0.8 else 0.84 * np.sqrt(max(0, 1 - ((t - 0.8) / 0.2) ** 2))
            vinco = 0.03 * np.exp(-(np.sin(a) * r / 0.28) ** 2) * suave_(0.6, 1, t)
            linha.append(em(a, 0.128 * r, 0.138 * r, 0.146 + 0.112 * min(1, t / 0.94) - vinco + 0.012 * t * np.cos(a)))
        return linha

    def suave_(a, b, x):
        q = min(1, max(0, (x - a) / (b - a)))
        return q * q * (3 - 2 * q)

    fita = lambda a: [em(a, 0.1315 - 0.0035 * t, 0.1415 - 0.0035 * t, 0.15 + 0.026 * t) for t in np.linspace(0, 1, 3)]
    pena = mecha([[0.126 + 0.012 * t, 0.165 + 0.11 * t, 0.03 + 0.1 * t + 0.03 * np.sin(t * 3)] for t in np.linspace(0, 1, 8)], 0.019, 0.003, [0.7, 0, -0.7], 0.2)
    gravar_solto("mascara_chapeu.glb", aba__couro=[girar(aba, chapa=True), girar(copa)], fita__cor_detalhe=[girar(fita), pena])

    # Capuz: casca com a abertura em arco no rosto, bico atrás e a barra caindo no pescoço.
    alturas = np.unique(np.concatenate([np.linspace(0, 1, 19), [0.59, 0.64, 0.68, 0.7]]))

    def capuz(u):  # u vai de -1 a 1, de um lado da abertura ao outro, por trás
        linha = []
        for t in alturas:
            arco = 0.92 * np.sqrt(max(0.0, 1 - (t / 0.7) ** 4)) * (0.8 + 0.2 * suave_(0, 0.25, t))
            a = np.pi + u * (np.pi - arco)
            marcos = [0, 0.16, 0.34, 0.55, 0.7, 0.84, 0.94, 1]
            y = np.interp(t, marcos, [-0.1, -0.06, 0.03, 0.125, 0.19, 0.235, 0.256, 0.262])
            r = np.interp(t, marcos, [0.104, 0.112, 0.143, 0.152, 0.138, 0.098, 0.05, 0.003])
            atras = max(0, -np.cos(a)) ** 3
            z = 0.012 - r * np.cos(a) * 1.07 + 0.05 * np.exp(-((y - 0.2) / 0.06) ** 2) * atras
            z -= 0.02 * suave_(0.35, 0.66, t) * (1 - suave_(0.7, 0.95, t)) * max(0, np.cos(a)) ** 2  # avança sobre a testa
            linha.append([r * np.sin(a), y + 0.04 * (1 - t) ** 6 * (1 - atras), z])
        return linha

    pano = girar(lambda a: capuz(a), 41, False, -1.0, 1.0)
    lados = [np.array(capuz(u))[alturas <= 0.701] for u in (-1.0, 1.0)]
    beira = np.concatenate([lados[0], lados[1][::-1]])
    gravar_solto("mascara_capuz.glb", capuz__cor_cima=[pano], beira__cor_detalhe=[tubo(beira[1:-1], [0.0055] * (len(beira) - 2), 8)])

    # Tiara: aro fino sobre o cabelo, folhas na testa e uma pedra.
    aro = [em(a, 0.129 - 0.03 * max(0, abs(a) - 0.9), 0.137, 0.112 + 0.05 * (1 - np.cos(a)) / 2) for a in np.linspace(-1.7, 1.7, 40)]  # as pontas entram no cabelo
    folhas = []
    for i in range(-4, 5):
        if i == 0:
            continue
        a = i * 0.2
        base = np.array(em(a, 0.13, 0.139, 0.114 + 0.05 * (1 - np.cos(a)) / 2))
        folhas.append(mecha([base + [0.012 * np.sign(i) * t, (0.036 - 0.005 * abs(i)) * t, 0.006 * t] for t in np.linspace(0, 1, 6)], 0.0075, 0.003, [np.sin(a), 0, -np.cos(a)], 0.2))
    pedra = tubo([[0, 0.112 + 0.034 * t, -0.134] for t in np.linspace(0, 1, 5)], [0.0008, 0.0085, 0.011, 0.007, 0.0008], 6)
    gravar_solto("mascara_tiara.glb", aro__ouro=[tubo(aro, [0.0036] * 40, 8), *folhas], pedra__joia=[pedra])


if __name__ == "__main__":
    rostos()
    sobrancelhas()
    pinturas()
    cicatrizes()
    escamas()
    tracos()
    barba("curta", 0.045, False)
    barba("longa", 0.19, True)
    adornos()
