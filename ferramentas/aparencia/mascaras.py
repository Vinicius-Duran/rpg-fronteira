"""Máscaras do herói, desenhadas neste projeto: raposa, cervo e vigia. A casca acompanha o rosto de
heroi.glb, medido de frente; orelhas e galhadas são sólidos à parte. Saem em coordenadas do osso da cabeça.
Rodar na raiz do projeto: python ferramentas/aparencia/mascaras.py"""
import io
import json
import struct
import numpy as np
from PIL import Image, ImageDraw

HEROI = "modelos/personagens/heroi.glb"
DESTINO = "modelos/personagens/aparencia/mascara_%s.glb"
CABECA = np.array([0.0005, 1.5454, -0.00627])
LADO = 0.24  # a textura cobre um quadrado de 24 cm de frente para o rosto
TEXTO = 1024
FINO = 0.0025  # passo da medida do rosto
OLHO = (0.0325, 0.0635)


def rosto():
    """Profundidade do rosto visto de frente, em grade [y][x], relativa à cabeça."""
    dados = open(HEROI, "rb").read()
    n = struct.unpack("<I", dados[12:16])[0]
    j = json.loads(dados[20:20 + n])
    bloco = dados[28 + n:]

    def ler(i, tipo, colunas):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        inicio = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(bloco, tipo, a["count"] * colunas, inicio).reshape(-1, colunas)

    m = int(LADO / FINO) + 1
    fundo = np.full((m, m), np.inf)
    for p in next(x for x in j["meshes"] if x["name"].startswith("Face"))["primitives"]:
        pontos = ler(p["attributes"]["POSITION"], "<f4", 3) - CABECA
        largo = j["accessors"][p["indices"]]["componentType"] == 5125
        for t in ler(p["indices"], "<u4" if largo else "<u2", 1).reshape(-1, 3):
            a, b, c = pontos[t]
            for s in np.linspace(0, 1, 8):
                for r in np.linspace(0, 1 - s, 8):
                    q = a + (b - a) * s + (c - a) * r
                    x, y = int(round((q[0] + LADO / 2) / FINO)), int(round((q[1] + 0.045) / FINO))
                    if 0 <= x < m and 0 <= y < m:
                        fundo[y, x] = min(fundo[y, x], q[2])
    xs = np.linspace(-LADO / 2, LADO / 2, m)
    # Fora do rosto, e por cima das covas dos olhos, uma casca abaulada.
    casca = -0.098 + 7.0 * xs[None, :] ** 2 + 3.0 * (np.linspace(-0.045, LADO - 0.045, m)[:, None] - 0.075) ** 2
    fundo = np.minimum(fundo, casca)
    for _ in range(6):
        b = np.pad(fundo, 1, mode="edge")
        fundo = (b[:-2, 1:-1] + b[2:, 1:-1] + b[1:-1, :-2] + b[1:-1, 2:] + 2 * b[1:-1, 1:-1]) / 6
    return fundo


def medir(grade, x, y):
    gx, gy = (x + LADO / 2) / FINO, (y + 0.045) / FINO
    i, k = np.clip(int(gx), 0, grade.shape[1] - 2), np.clip(int(gy), 0, grade.shape[0] - 2)
    u, v = np.clip(gx - i, 0, 1), np.clip(gy - k, 0, 1)
    return (grade[k, i] * (1 - u) + grade[k, i + 1] * u) * (1 - v) + (grade[k + 1, i] * (1 - u) + grade[k + 1, i + 1] * u) * v


def uv(x, y):
    return [x / LADO + 0.5, 1 - (y + 0.045) / LADO]


class Malha:
    def __init__(self):
        self.p, self.n, self.t, self.i = [], [], [], []

    def grade(self, pontos, uvs, virar=False):
        """Remendo de pontos [a][b]; a normal sai da própria forma."""
        p = np.array(pontos, float)
        n = np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0))
        n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
        if virar:
            n = -n
        base, (a, b) = len(self.p), p.shape[:2]
        self.p += p.reshape(-1, 3).tolist()
        self.n += n.reshape(-1, 3).tolist()
        self.t += np.array(uvs, float).reshape(-1, 2).tolist()
        for r in range(a - 1):
            for c in range(b - 1):
                q = [base + r * b + c, base + r * b + c + 1, base + (r + 1) * b + c, base + (r + 1) * b + c + 1]
                f = [q[0], q[2], q[1], q[1], q[2], q[3]] if not virar else [q[0], q[1], q[2], q[1], q[3], q[2]]
                self.i += f

    def gravar(self, caminho, textura):
        # O sentido dos triângulos segue a normal.
        p, n, t = (np.array(x, "<f4") for x in (self.p, self.n, self.t))
        i = np.array(self.i, "<u4").reshape(-1, 3)
        frente = np.cross(p[i[:, 1]] - p[i[:, 0]], p[i[:, 2]] - p[i[:, 0]])
        trocar = (frente * n[i].sum(axis=1)).sum(axis=1) < 0
        i[trocar] = i[trocar][:, [0, 2, 1]]
        png = io.BytesIO()
        textura.save(png, "PNG", optimize=True)
        partes = [p.tobytes(), n.tobytes(), t.tobytes(), i.tobytes(), png.getvalue()]
        vistas, corpo = [], b""
        for parte in partes:
            vistas.append({"buffer": 0, "byteOffset": len(corpo), "byteLength": len(parte)})
            corpo += parte + b"\0" * (-len(parte) % 4)
        doc = {
            "asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
            "nodes": [{"name": "mascara", "mesh": 0}],
            "meshes": [{"name": "mascara", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
            "materials": [{"name": "mascara", "alphaMode": "MASK", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0}}],
            "textures": [{"source": 0}], "images": [{"name": "desenho", "mimeType": "image/png", "bufferView": 4}],
            "accessors": [
                {"bufferView": 0, "componentType": 5126, "count": len(p), "type": "VEC3", "min": p.min(0).tolist(), "max": p.max(0).tolist()},
                {"bufferView": 1, "componentType": 5126, "count": len(n), "type": "VEC3"},
                {"bufferView": 2, "componentType": 5126, "count": len(t), "type": "VEC2"},
                {"bufferView": 3, "componentType": 5125, "count": i.size, "type": "SCALAR"}],
            "bufferViews": vistas, "buffers": [{"byteLength": len(corpo)}],
        }
        texto = json.dumps(doc).encode()
        texto += b" " * (-len(texto) % 4)
        with open(caminho, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(texto) + len(corpo)))
            f.write(struct.pack("<II", len(texto), 0x4E4F534A) + texto)
            f.write(struct.pack("<II", len(corpo), 0x004E4942) + corpo)


def casca(malha, grade, meia, cima, baixo, relevo, folga=0.009):
    """`cima` e `baixo` dão a borda em função de s (-1 a 1); `relevo` avança a casca em metros."""
    linhas, mapa = [], []
    for s in np.linspace(-1, 1, 49):
        x = s * meia
        ys = np.linspace(baixo(s), cima(s), 33)
        linhas.append([[x, y, medir(grade, x, y) - folga - relevo(x, y)] for y in ys])
        mapa.append([uv(x, y) for y in ys])
    frente = np.array(linhas)
    fundo = frente + [0, 0, 0.005]
    malha.grade(frente, mapa)
    malha.grade(fundo, mapa, True)
    borda = lambda a: np.concatenate([a[:, 0], a[-1, 1:], a[::-1, -1][1:], a[0, ::-1][1:]])
    m = borda(np.array(mapa))
    centro = np.array(uv(0, 0.075))
    m = m + (centro - m) * 0.03
    malha.grade([borda(frente), borda(fundo)], [m, m])


def tubo(malha, pontos, raios, cor):
    pontos = np.array(pontos, float)
    linhas = []
    for k, (p, r) in enumerate(zip(pontos, raios)):
        d = pontos[min(k + 1, len(pontos) - 1)] - pontos[max(k - 1, 0)]
        d /= np.linalg.norm(d)
        a = np.cross(d, [0, 0, 1.0])
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        linhas.append([p + r * (a * np.cos(w) + b * np.sin(w)) for w in np.linspace(0, 2 * np.pi, 9)])
    # A normal tem de sair do eixo: confere com a primeira seção.
    p = np.array(linhas)
    n = np.cross(np.gradient(p, axis=1), np.gradient(p, axis=0))
    malha.grade(linhas, [[cor] * 9] * len(linhas), (n[1, 1] * (p[1, 1] - pontos[1])).sum() < 0)


def orelha(malha, lado):
    """Orelha de raposa: fora branca, dentro vermelha."""
    base = np.array([lado * 0.066, 0.150, -0.058])
    ponta = np.array([lado * 0.092, 0.262, -0.030])
    meio = []
    for t in np.linspace(0, 1, 9):
        largura = 0.034 * (1 - t) ** 0.75 * (1 + 0.5 * t)
        eixo = base + (ponta - base) * t + [lado * 0.006 * np.sin(np.pi * t), 0, 0]
        meio.append([eixo + [u * largura, 0, 0.012 * (1 - t) * (1 - u * u) - 0.004] for u in np.linspace(-1, 1, 9)])
    frente = np.array(meio)
    costas = frente.copy()
    costas[..., 2] += 0.014 * (1 - np.linspace(0, 1, 9)[:, None]) + 0.002
    dentro = [[BRANCO if abs(c - 4) > 2.5 or r > 7 else VERMELHO for c in range(9)] for r in range(9)]
    for folha, cores in ((frente, dentro), (costas, [[BRANCO] * 9] * 9)):
        n = np.cross(np.gradient(folha, axis=1), np.gradient(folha, axis=0))[4, 4, 2]
        malha.grade(folha, cores, (n > 0) == (folha is frente))
    lateral = lambda f: np.concatenate([f[:, 0], f[::-1, -1]])
    malha.grade([lateral(frente), lateral(costas)], [[BRANCO] * 18] * 2, True)


# Cores dos sólidos: quadrados nos cantos de cima da textura, que a casca não usa.
BRANCO = [0.03, 0.03]
VERMELHO = [0.97, 0.03]


def tela(fundo, canto_a, canto_b):
    im = Image.new("RGBA", (TEXTO, TEXTO), fundo)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 70, 70], fill=canto_a)
    d.rectangle([TEXTO - 70, 0, TEXTO, 70], fill=canto_b)
    return im, d


def px(x, y):
    u, v = uv(x, y)
    return (u * TEXTO, v * TEXTO)


def curva(d, pontos, cor, grossura):
    """Traço de pincel: afina nas pontas."""
    p = np.array(pontos, float)
    t = np.linspace(0, 1, 60)
    k = len(p) - 1
    from math import comb
    linha = sum(comb(k, i) * ((1 - t) ** (k - i) * t ** i)[:, None] * p[i] for i in range(k + 1))
    for q, s in zip(linha, t):
        r = grossura * (0.15 + 0.85 * np.sin(np.pi * s) ** 0.8)
        x, y = px(*q)
        d.ellipse([x - r, y - r, x + r, y + r], fill=cor)


def espelhar(d, pontos, cor, grossura):
    for lado in (1, -1):
        curva(d, [(lado * x, y) for x, y in pontos], cor, grossura)


def amendoa(d, cor, folga, subida):
    """Abertura dos olhos, puxada para cima por fora."""
    x0, y0 = OLHO
    for lado in (1, -1):
        cima, baixo = [], []
        for s in np.linspace(-1, 1, 30):
            x = x0 + s * (0.0195 + folga)
            y = y0 + subida * (s + 0.2)
            alto = (0.0125 + folga) * max(1 - s * s, 0) ** 0.6
            cima.append(px(lado * x, y + alto))
            baixo.append(px(lado * x, y - alto * 0.95))
        d.polygon(cima + baixo[::-1], fill=cor)


def raposa(grade):
    m = Malha()
    casca(m, grade, 0.083,
          lambda s: 0.158 - 0.040 * abs(s) ** 2.4,
          lambda s: 0.022 + 0.062 * abs(s) ** 0.75 - 0.004 * np.cos(s * np.pi),
          lambda x, y: 0.026 * np.exp(-(x / 0.016) ** 2 - ((y - 0.030) / 0.026) ** 2))
    for lado in (1, -1):
        orelha(m, lado)
    im, d = tela("#f1ede2", "#f1ede2", "#b9332f")
    sombra, rubro, ouro = "#d3cabb", "#b9332f", "#e0a63a"
    espelhar(d, [(0.080, 0.118), (0.062, 0.088), (0.040, 0.050), (0.012, 0.022)], sombra, 15)
    amendoa(d, rubro, 0.0062, 0.0052)
    espelhar(d, [(0.046, 0.074), (0.062, 0.086), (0.076, 0.108)], rubro, 15)
    espelhar(d, [(0.016, 0.060), (0.011, 0.044), (0.012, 0.030)], rubro, 7)
    for y, c in ((0.046, 0.066), (0.037, 0.050)):
        espelhar(d, [(0.030, y), (0.046, y + 0.004), (c, y + 0.016)], rubro, 7)
    curva(d, [(0, 0.098), (0, 0.120), (0, 0.150)], rubro, 15)
    espelhar(d, [(0.012, 0.106), (0.022, 0.122), (0.018, 0.144)], rubro, 9)
    x, y = px(0, 0.092)
    d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=ouro)
    x, y = px(0, 0.026)
    d.ellipse([x - 26, y - 18, x + 26, y + 22], fill="#2a2326")
    amendoa(d, (0, 0, 0, 0), 0.0, 0.0052)
    m.gravar(DESTINO % "raposa", im)


def cervo(grade):
    m = Malha()
    casca(m, grade, 0.082,
          lambda s: 0.150 - 0.034 * abs(s) ** 2.0 + 0.010 * np.exp(-(s / 0.18) ** 2),
          lambda s: 0.030 + 0.050 * abs(s) ** 1.1,
          lambda x, y: 0.010 * np.exp(-(x / 0.012) ** 2 - ((y - 0.045) / 0.05) ** 2))
    for lado in (1, -1):
        tronco = np.array([(0.040, 0.132, -0.082), (0.054, 0.170, -0.082), (0.082, 0.205, -0.070), (0.108, 0.240, -0.056), (0.112, 0.285, -0.048), (0.098, 0.318, -0.046)])
        tubo(m, tronco * [lado, 1, 1], [0.0085, 0.0078, 0.0068, 0.0058, 0.0042, 0.0008], BRANCO)
        for de, meio, ate in (((0.060, 0.178, -0.080), (0.050, 0.205, -0.094), (0.050, 0.232, -0.096)),
                              ((0.096, 0.224, -0.062), (0.122, 0.236, -0.062), (0.142, 0.262, -0.058)),
                              ((0.111, 0.262, -0.052), (0.128, 0.282, -0.050), (0.136, 0.306, -0.046))):
            tubo(m, np.array([de, meio, ate]) * [lado, 1, 1], [0.0058, 0.0046, 0.0006], BRANCO)
    im, d = tela("#5b3d2b", "#d8c7a2", "#5b3d2b")
    claro, escuro, osso = "#7b573c", "#40291d", "#e6d9b8"
    for k in range(9):  # veios da madeira
        x = 0.006 + k * 0.0095
        espelhar(d, [(x, 0.02), (x + 0.006, 0.07), (x - 0.004 + k * 0.0006, 0.155)], claro if k % 2 else escuro, 4 if k % 2 else 3)
    amendoa(d, escuro, 0.007, 0.002)
    espelhar(d, [(0.010, 0.050), (0.008, 0.080), (0.022, 0.100), (0.052, 0.098), (0.074, 0.084)], osso, 7)
    espelhar(d, [(0.018, 0.040), (0.040, 0.038), (0.066, 0.064)], osso, 6)
    curva(d, [(0, 0.030), (0, 0.060), (0, 0.108)], osso, 7)
    for x, y, r in ((0, 0.124, 15), (0.018, 0.118, 9), (-0.018, 0.118, 9), (0.033, 0.114, 7), (-0.033, 0.114, 7), (0.047, 0.108, 5), (-0.047, 0.108, 5)):
        a, b = px(x, y)
        d.polygon([(a, b - r * 1.5), (a + r, b), (a, b + r * 1.5), (a - r, b)], fill=osso)
    amendoa(d, (0, 0, 0, 0), 0.001, 0.002)
    m.gravar(DESTINO % "cervo", im)


def vigia(grade):
    m = Malha()
    casca(m, grade, 0.086,
          lambda s: 0.128 - 0.018 * abs(s) + 0.022 * max(0, 1 - abs(s) / 0.22),
          lambda s: 0.036 + 0.012 * min(1, abs(s) * 1.6) - 0.018 * max(0, 1 - abs(s) / 0.28),
          lambda x, y: 0.016 * max(0, 1 - abs(x) / 0.05), 0.011)
    im, d = tela("#4b555d", "#39424a", "#39424a")
    claro, escuro, holo, latao = "#77848d", "#2b3238", "#a9f0e6", "#b98a3c"
    d.polygon([px(-0.1, 0.16), px(0.1, 0.16), px(0.1, 0.100), px(0.0, 0.088), px(-0.1, 0.100)], fill="#5d6972")
    for lado in (1, -1):
        d.polygon([px(0, 0.050), px(lado * 0.1, 0.060), px(lado * 0.1, 0.02), px(0, 0.0)], fill="#3d464e")
        d.line([px(0, 0.088), px(lado * 0.1, 0.100)], fill=claro, width=7)
        d.line([px(0, 0.050), px(lado * 0.1, 0.060)], fill=escuro, width=7)
        d.line([px(lado * 0.010, 0.094), px(lado * 0.070, 0.1015)], fill=holo, width=5)
        for x, y in ((0.074, 0.094), (0.074, 0.056), (0.030, 0.042), (0.050, 0.044)):
            a, b = px(lado * x, y)
            d.ellipse([a - 9, b - 9, a + 9, b + 9], fill=escuro)
            d.ellipse([a - 6, b - 8, a + 6, b + 4], fill=latao)
    d.polygon([px(-0.012, 0.152), px(0.012, 0.152), px(0.006, 0.020), px(-0.006, 0.020)], fill=latao)
    d.polygon([px(-0.004, 0.152), px(0.004, 0.152), px(0.002, 0.020), px(-0.002, 0.020)], fill="#dcb165")
    for lado in (1, -1):  # duas fendas, com o nariz de metal no meio
        d.polygon([px(lado * 0.009, 0.075), px(lado * 0.058, 0.082), px(lado * 0.064, 0.073), px(lado * 0.054, 0.056), px(lado * 0.012, 0.053)], fill=escuro)
        d.polygon([px(lado * 0.012, 0.073), px(lado * 0.056, 0.079), px(lado * 0.061, 0.073), px(lado * 0.052, 0.058), px(lado * 0.014, 0.055)], fill=(0, 0, 0, 0))
    m.gravar(DESTINO % "vigia", im)


if __name__ == "__main__":
    medida = rosto()
    for fazer in (raposa, cervo, vigia):
        fazer(medida)
