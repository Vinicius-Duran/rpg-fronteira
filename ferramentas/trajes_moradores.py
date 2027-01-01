"""Pinta as roupas dos moradores sobre as texturas dos corpos e gera as peças soltas (capa, barba,
ombreira, lança, saia longa). Roda depois de converter_vrm.py.

Uso: python -I ferramentas/trajes_moradores.py <modelos/moradores> <pasta com Knight.glb e Mage.glb>

Knight.glb e Mage.glb são do KayKit Adventurers (CC0, ver CREDITOS.md): deles saem só o elmo, o
chapéu, o escudo e a espada.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PASTA = Path(sys.argv[1])
KAYKIT = Path(sys.argv[2])
N = 1024


def cor(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255


def ler(nome):
    im = Image.open(PASTA / f"{nome}.png").convert("RGBA")
    a = np.asarray(im, np.float32) / 255
    return a[..., :3].copy(), a[..., 3:].copy()


def luz(rgb):
    return (rgb @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]


def gravar(nome, rgb, alfa):
    Image.fromarray((np.concatenate([rgb, alfa], -1).clip(0, 1) * 255).astype(np.uint8), "RGBA").save(PASTA / f"{nome}.png", optimize=True)


def mascara(formas, borrar=1.5, tamanho=(N, N)):
    """formas: ("ret", x0, y0, x1, y1) ou ("pol", [(x, y), ...]) ou ("lin", [(x, y)...], largura) ou ("cir", x, y, r); em fração."""
    m = Image.new("L", tamanho, 0)
    d = ImageDraw.Draw(m)
    w, h = tamanho
    for f in formas:
        if f[0] == "ret":
            d.rectangle([f[1] * w, f[2] * h, f[3] * w, f[4] * h], fill=255)
        elif f[0] == "pol":
            d.polygon([(x * w, y * h) for x, y in f[1]], fill=255)
        elif f[0] == "lin":
            d.line([(x * w, y * h) for x, y in f[1]], fill=255, width=int(f[2] * w), joint="curve")
        elif f[0] == "cir":
            d.ellipse([(f[1] - f[3]) * w, (f[2] - f[3]) * h, (f[1] + f[3]) * w, (f[2] + f[3]) * h], fill=255)
    return np.asarray(m.filter(ImageFilter.GaussianBlur(borrar)), np.float32)[..., None] / 255


def pintar(rgb, sombra, formas, h, contorno=None):
    """Cobre as formas com a cor, mantendo o sombreado do tecido por baixo; contorno mais escuro."""
    if contorno:
        m = mascara(formas, 5)
        borda = np.clip(m * (1 - mascara(formas, 0.8)) * 3, 0, 1)
        rgb = rgb * (1 - borda * 0.45)
    m = mascara(formas)
    return rgb * (1 - m) + cor(h) * sombra * m


def espelho(formas):
    saida = list(formas)
    for f in formas:
        if f[0] == "pol":
            saida.append(("pol", [(1 - x, y) for x, y in f[1]]))
        elif f[0] == "lin":
            saida.append(("lin", [(1 - x, y) for x, y in f[1]], f[2]))
        elif f[0] == "ret":
            saida.append(("ret", 1 - f[3], f[2], 1 - f[1], f[4]))
        elif f[0] == "cir":
            saida.append(("cir", 1 - f[1], f[2], f[3]))
    return saida


# --- Colete com camisa (corpos rapaz, moca e longa: o mesmo recorte) ---

def colete(base, nome, camisa, pano, cinto="#4a2f1d", detalhe=None):
    rgb, alfa = ler(f"roupa_{base}")
    l = luz(rgb)
    eh_camisa = np.clip((l - 0.32) / 0.12, 0, 1)
    eh_camisa[int(0.52 * N):] = 0
    sombra_camisa = np.clip(0.35 + l * 0.75, 0, 1.05)
    topo = np.percentile(l[int(0.55 * N):int(0.9 * N), 200:800], 92)
    sombra_pano = np.clip(0.35 + 0.65 * l / topo, 0.2, 1.15)
    saida = cor(camisa) * sombra_camisa * eh_camisa + cor(pano) * sombra_pano * (1 - eh_camisa)
    saida = pintar(saida, sombra_pano, [("ret", 0, 0.905, 1, 1)], cinto, True)
    saida = pintar(saida, np.ones_like(l), [("ret", 0.475, 0.912, 0.525, 0.962)], "#c9a24a", True)
    saida = pintar(saida, np.ones_like(l) * 0.8, [("ret", 0.487, 0.923, 0.513, 0.951)], cinto)
    if detalhe:
        saida = detalhe(saida, sombra_pano)
    gravar(f"roupa_{nome}", saida, alfa)


def cordao(x, y0, y1, n, largura=0.022, h="#e8d6a8"):
    passos = np.linspace(y0, y1, n)
    linhas = []
    for a, b in zip(passos[:-1], passos[1:]):
        linhas += [("lin", [(x - largura, a), (x + largura, b)], 0.005), ("lin", [(x + largura, a), (x - largura, b)], 0.005)]
    return linhas


def couro(rgb, s):
    rgb = pintar(rgb, s, espelho([("lin", [(0.36, 0.40), (0.40, 0.90)], 0.006)]), "#2c1a10")
    return pintar(rgb, np.ones_like(s), cordao(0.5, 0.53, 0.86, 7), "#e8d6a8", True)


def avental(rgb, s):
    rgb = pintar(rgb, s, [("pol", [(0.37, 0.50), (0.63, 0.50), (0.72, 0.91), (0.28, 0.91)])], "#7a4a26", True)
    rgb = pintar(rgb, s, espelho([("lin", [(0.385, 0.51), (0.36, 0.37)], 0.022)]), "#5a3419", True)
    rgb = pintar(rgb, s, [("lin", [(0.385, 0.515), (0.615, 0.515)], 0.006), ("lin", [(0.42, 0.72), (0.42, 0.83), (0.58, 0.83), (0.58, 0.72), (0.42, 0.72)], 0.005)], "#d6a765")
    return pintar(rgb, np.ones_like(s), espelho([("cir", 0.385, 0.525, 0.009)]), "#c9a24a", True)


def bordado(rgb, s):
    rgb = pintar(rgb, s, espelho([("lin", [(0.445, 0.50), (0.445, 0.90)], 0.014)]), "#d9b45a", True)
    return pintar(rgb, np.ones_like(s), [("cir", 0.5, y, 0.008) for y in np.linspace(0.54, 0.86, 6)], "#f0d58a", True)


def couraca(faixa):
    """Peitoral de aço com tabardo da cidade: faixa de cor e a torre de Firstia em dourado."""
    def f(rgb, s):
        aco = np.clip(0.55 + s * 0.5, 0, 1.15)
        rgb = pintar(rgb, aco, [("ret", 0.0, 0.372, 1, 0.905)], "#a9b4c0")
        rgb = pintar(rgb, aco, [("lin", [(0, y), (1, y)], 0.006) for y in (0.66, 0.745, 0.825)], "#5c6672")
        rgb = pintar(rgb, s, [("pol", [(0.41, 0.36), (0.59, 0.36), (0.60, 0.91), (0.40, 0.91)]), ("ret", 0.0, 0.36, 0.09, 0.91), ("ret", 0.91, 0.36, 1, 0.91)], faixa, True)
        rgb = pintar(rgb, s, [("lin", [(0.415, 0.37), (0.405, 0.905)], 0.007), ("lin", [(0.585, 0.37), (0.595, 0.905)], 0.007)], "#e0b95c")
        torre = [("ret", 0.470, 0.60, 0.530, 0.72), ("ret", 0.460, 0.575, 0.540, 0.605), ("ret", 0.460, 0.555, 0.475, 0.58),
                 ("ret", 0.4925, 0.555, 0.5075, 0.58), ("ret", 0.525, 0.555, 0.540, 0.58)]
        rgb = pintar(rgb, np.ones_like(s), torre, "#f2cf73", True)
        return pintar(rgb, np.ones_like(s), [("pol", [(0.488, 0.72), (0.488, 0.675), (0.5, 0.66), (0.512, 0.675), (0.512, 0.72)])], faixa)
    return f


# --- Túnica de capuz (corpo capuz) ---

def tunica(nome, pano, barra, cinto="#4a2f1d", detalhe=None):
    rgb, alfa = ler("roupa_capuz")
    s = np.clip(0.30 + 0.75 * luz(rgb) / 0.95, 0.2, 1.08)
    saida = cor(pano) * s
    saida = pintar(saida, s, espelho([("ret", 0, 0.375, 0.305, 0.50)]) + [("ret", 0.31, 0.885, 1, 1), ("ret", 0.0, 0.885, 0.31, 1)], barra, True)
    saida = pintar(saida, s, [("ret", 0.09, 0.735, 0.91, 0.785)], cinto, True)
    saida = pintar(saida, np.ones_like(s), [("ret", 0.475, 0.728, 0.525, 0.792)], "#c9a24a", True)
    saida = pintar(saida, np.ones_like(s) * 0.8, [("ret", 0.487, 0.742, 0.513, 0.778)], cinto)
    if detalhe:
        saida = detalhe(saida, s)
    gravar(f"roupa_{nome}", saida, alfa)


# --- Vestido liso (corpo dama) ---

def vestido(nome, saia, corpete, manga, barra, avental_cor=None):
    rgb, alfa = ler("roupa_dama")
    s = np.clip(0.30 + 0.75 * luz(rgb) / 0.95, 0.2, 1.05)
    saida = cor(manga) * s
    saida = pintar(saida, s, [("ret", 0.26, 0.34, 0.74, 0.505)], corpete, True)
    saida = pintar(saida, s, [("ret", 0, 0.505, 1, 1)], saia)
    saida = pintar(saida, s, [("ret", 0, 0.895, 1, 0.925)], barra, True)
    saida = pintar(saida, s, [("cir", x, 0.878, 0.006) for x in np.arange(0.02, 1, 0.04)], barra)
    saida = pintar(saida, np.ones_like(s), cordao(0.5, 0.36, 0.49, 5, 0.016), "#f1e3c0", True)
    if avental_cor:
        saida = pintar(saida, s, [("pol", [(0.41, 0.53), (0.59, 0.53), (0.65, 0.80), (0.61, 0.85), (0.39, 0.85), (0.35, 0.80)])], avental_cor, True)
        saida = pintar(saida, s, [("lin", [(0.37, 0.80), (0.40, 0.83), (0.60, 0.83), (0.63, 0.80)], 0.006)], barra)
    saida = pintar(saida, s, [("ret", 0, 0.505, 1, 0.535)], "#4a2f1d" if not avental_cor else avental_cor, True)
    gravar(f"roupa_{nome}", saida, alfa)


# --- Troca de matiz (corpos criada, nobre e agil: o desenho já é bom) ---

def matiz(peca, base, nome, trocas):
    rgb, alfa = ler(f"{peca}_{base}")
    gravar(f"{peca}_{nome}", trocar_matiz(rgb, trocas), alfa)


def trocar_matiz(rgb, trocas):
    """trocas: (matiz_de, matiz_até, cor nova). A cor nova dá o tom; o claro e escuro vêm do original."""
    hsv = np.asarray(Image.fromarray((rgb * 255).astype(np.uint8)).convert("HSV"), np.float32)
    h, sat, v = hsv[..., :1] * 360 / 255, hsv[..., 1:2] / 255, hsv[..., 2:] / 255
    saida = rgb
    for de, ate, nova in trocas:
        m = ((h >= de) & (h <= ate)) if de <= ate else ((h >= de) | (h <= ate))
        m = np.clip((sat - 0.06) / 0.10, 0, 1) * m
        alvo = cor(nova)
        forca = np.clip(sat / 0.55, 0, 1)
        tom = (alvo / max(alvo.max(), 0.01)) * forca + (1 - forca)
        saida = saida * (1 - m) + tom * v * (alvo.max() * forca + (1 - forca)) * 1.05 * m
    return saida


def tecido(peca, base, nome, h, claro=0.92):
    """Peça lisa (calça, saia, sapato): só o sombreado do original, na cor pedida."""
    rgb, alfa = ler(f"{peca}_{base}")
    l = luz(rgb)
    topo = max(np.percentile(l[alfa[..., 0] > 0.5], 95), 0.03)
    gravar(f"{peca}_{nome}", cor(h) * np.clip(0.38 + claro * 0.62 * l / topo, 0.25, 1.25), alfa)


def pele(base, nome, perna=None, cano=None, braco=None, cano_y=0.77):
    """Pinta calça justa e cano de bota nas pernas, e braçadeira no antebraço, direto na pele."""
    rgb, alfa = ler(f"pele_{base}")
    s = np.clip(0.45 + 0.6 * luz(rgb), 0, 1.05)
    lisa = np.ones_like(s) * 0.92
    colunas = lambda y0, y1: [("ret", 0, y0, 0.236, y1), ("ret", 0.764, y0, 1, y1)]
    pes = [("pol", [(0.236, 0.63), (0.31, 0.57), (0.5, 0.62), (0.69, 0.57), (0.764, 0.63), (0.70, 0.79), (0.30, 0.79)])]
    if perna:
        rgb = pintar(rgb, s, colunas(0.49, 1.0), perna)
        rgb = pintar(rgb, s, [("ret", 0.236, 0.46, 0.764, 0.62)], perna)
        alfa = np.maximum(alfa, mascara(colunas(0.49, 1.0)))
    if cano:
        rgb = pintar(rgb, lisa, colunas(cano_y, 1.0) + pes, cano)
        rgb = pintar(rgb, lisa, colunas(cano_y, cano_y + 0.022), "#2c1a10", True)
        rgb = pintar(rgb, lisa, colunas(0.90, 0.915), "#2c1a10", True)
    if braco:
        rgb = pintar(rgb, lisa, colunas(0.33, 0.475), braco, True)
        rgb = pintar(rgb, lisa, colunas(0.335, 0.345) + colunas(0.455, 0.465), "#2c1a10" if braco < "#9" else "#5c6672")
    gravar(f"pele_{nome}", rgb, alfa)


# --- Peças soltas ---

def glb(caminho, partes):
    """partes: [(nome, cor, posições, índices)], com normais suaves calculadas aqui."""
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [],
         "accessors": [], "bufferViews": [], "buffers": [{}]}
    dados = bytearray()
    def acesso(a, tipo, comp, extra=None):
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(dados), "byteLength": a.nbytes})
        dados.extend(a.tobytes())
        j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": comp, "count": len(a), "type": tipo, **(extra or {})})
        return len(j["accessors"]) - 1
    for nome, h, pos, ind in partes:
        pos, ind = np.asarray(pos, np.float32), np.asarray(ind, np.uint32).reshape(-1, 3)
        face = np.cross(pos[ind[:, 1]] - pos[ind[:, 0]], pos[ind[:, 2]] - pos[ind[:, 0]])
        nor = np.zeros_like(pos)
        for k in range(3):
            np.add.at(nor, ind[:, k], face)
        # vértices repetidos na emenda dividem a mesma normal
        chave = {}
        for i, p in enumerate(np.round(pos, 5)):
            chave.setdefault(tuple(p), []).append(i)
        for grupo in chave.values():
            nor[grupo] = nor[grupo].sum(0)
        nor /= np.maximum(np.linalg.norm(nor, axis=1, keepdims=True), 1e-9)
        linear = np.where(cor(h) <= 0.04045, cor(h) / 12.92, ((cor(h) + 0.055) / 1.055) ** 2.4)
        j["materials"].append({"name": nome, "doubleSided": True, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, linear), 1.0]}})
        prim = {"attributes": {"POSITION": acesso(pos, "VEC3", 5126, {"min": pos.min(0).tolist(), "max": pos.max(0).tolist()}),
                               "NORMAL": acesso(nor.astype(np.float32), "VEC3", 5126)},
                "indices": acesso(ind.reshape(-1, 1), "SCALAR", 5125), "material": len(j["materials"]) - 1}
        j["meshes"].append({"name": nome, "primitives": [prim]})
        j["nodes"].append({"name": nome, "mesh": len(j["meshes"]) - 1})
        j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    escrever(caminho, j, dados)


def escrever(caminho, j, dados):
    j["buffers"][0] = {"byteLength": len(dados)}
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    dados = bytes(dados) + b"\0" * (-len(dados) % 4)
    caminho.write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(t) + len(dados), len(t), 0x4E4F534A) + t + struct.pack("<II", len(dados), 0x004E4942) + dados)


def grade(f, nu, nv):
    """Superfície f(u, v) com u e v de 0 a 1, virada para fora."""
    pos = [f(u, v) for v in np.linspace(0, 1, nv) for u in np.linspace(0, 1, nu)]
    ind = []
    for a in range(nv - 1):
        for b in range(nu - 1):
            i = a * nu + b
            ind += [i, i + 1, i + nu, i + 1, i + nu + 1, i + nu]
    return pos, ind


def torno(perfil, lados=24):
    """perfil: [(raio, y)] de cima para baixo."""
    r, y = np.array(perfil).T
    t = np.linspace(0, 1, len(perfil))
    f = lambda u, v: (np.sin(u * 2 * np.pi) * np.interp(v, t, r), np.interp(v, t, y), np.cos(u * 2 * np.pi) * np.interp(v, t, r))
    return grade(f, lados + 1, len(perfil))


def saia_longa(nome, h, barra, comprimento=0.86, rx=(0.150, 0.33), rz=(0.125, 0.30), abertura=0.75):
    def f(faixa0, faixa1, folga=0.0):
        def g(u, v):
            v = faixa0 + (faixa1 - faixa0) * v
            a = u * 2 * np.pi
            prega = 1 + 0.055 * v * np.cos(a * 11) + 0.02 * v * np.cos(a * 5 + 1)
            abre = v ** abertura
            return (np.sin(a) * (rx[0] + (rx[1] - rx[0]) * abre + folga) * prega, 0.09 - comprimento * v - 0.09 * v, np.cos(a) * (rz[0] + (rz[1] - rz[0]) * abre + folga) * prega)
        return g
    glb(PASTA / f"{nome}.glb", [("pano", h, *grade(f(0, 0.93), 89, 12)), ("barra", barra, *grade(f(0.925, 1.0, 0.003), 89, 3)), ("cinto", "#4a2f1d", *grade(f(0.0, 0.045, 0.008), 89, 3))])


def capa(nome, h, forro_cor, comprimento=1.12):
    """Capa presa nos ombros, com pregas; origem no peito alto, costas em +Z."""
    def f(folga):
        def g(u, v):
            a = (u - 0.5) * np.pi * (1.02 - 0.12 * v)
            prega = 0.018 * v * np.cos(u * np.pi * 14)
            r = 0.205 + 0.10 * v ** 0.8 + prega + folga
            ombro = 0.055 * np.cos(a) ** 2 * (1 - v)
            return (np.sin(a) * r * (1.02 + 0.10 * v), 0.105 + ombro * 0.4 - comprimento * v - 0.02 * abs(np.sin(a)) * (1 - v), 0.02 + np.cos(a) * (0.115 + 0.13 * v ** 0.9 + prega + folga))
        return g
    pos, ind = grade(f(0), 57, 14)
    gola = grade(lambda u, v: (np.sin((u - 0.5) * 5.4) * (0.115 + 0.075 * v), 0.155 - 0.075 * v, 0.015 + np.cos((u - 0.5) * 5.4) * (0.095 + 0.055 * v)), 33, 5)
    glb(PASTA / f"{nome}.glb", [("pano", h, pos, ind), ("gola", forro_cor, *gola)])


def ombreira(nome, h, filete):
    """Duas lâminas curvas sobre o ombro; origem no osso do braço, +Y para cima."""
    partes = []
    for k, (raio, y) in enumerate([(0.098, 0.012), (0.090, -0.030)]):
        def f(u, v, raio=raio, y=y):
            a, b = u * 2 * np.pi, 0.02 + v * 1.45
            return (np.cos(a) * np.sin(b) * raio * 1.05, y + np.cos(b) * raio * 0.95, np.sin(a) * np.sin(b) * raio)
        partes.append(("aco%d" % k, h, *grade(f, 25, 8)))
        def aro(u, v, raio=raio, y=y):
            a, t = u * 2 * np.pi, v * 2 * np.pi
            r = np.sin(1.47) * raio + 0.006 * np.cos(t)
            return (np.cos(a) * r * 1.05, y + np.cos(1.47) * raio * 0.95 + 0.006 * np.sin(t), np.sin(a) * r)
        partes.append(("filete%d" % k, filete, *grade(aro, 25, 7)))
    glb(PASTA / f"{nome}.glb", partes)


def barba(nome, h, comprimento):
    """Mechas do queixo; origem no osso da cabeça, rosto em -Z."""
    def f(u, v):
        a = (u - 0.5) * np.pi * 0.98
        ponta = 1 - 0.55 * v ** 1.6
        mecha = 0.006 * np.cos(u * np.pi * 13) * (0.3 + v)
        topo = 0.012 + 0.055 * abs(np.sin(a)) ** 2.2
        fundo = -comprimento * (0.35 + 0.65 * np.cos(a) ** 1.5) - 0.008 * np.cos(u * np.pi * 13)
        return (np.sin(a) * (0.074 + mecha) * ponta, topo + (fundo - topo) * v, -0.004 - np.cos(a) * (0.092 + mecha + 0.02 * np.sin(v * np.pi)) * (1 - 0.18 * v))
    pos, ind = grade(f, 53, 12)
    bigode = grade(lambda u, v: ((u - 0.5) * 0.085, 0.030 - 0.022 * (2 * abs(u - 0.5)) ** 1.6 - 0.013 * v * (1 - (2 * abs(u - 0.5)) ** 3), -0.099 + 0.055 * (2 * abs(u - 0.5)) ** 2.4 * 0.5 - 0.006 * np.sin(v * np.pi)), 17, 5)
    glb(PASTA / f"{nome}.glb", [("barba", h, pos, ind), ("bigode", h, *bigode)])


def lanca():
    haste = torno([(0.0, 1.15), (0.014, 1.15), (0.016, 0.3), (0.016, -0.85), (0.0, -0.87)], 10)
    ponta = torno([(0.0, 1.50), (0.018, 1.42), (0.040, 1.27), (0.034, 1.22), (0.016, 1.19), (0.022, 1.13), (0.0, 1.10)], 4)
    laco = torno([(0.0, 1.13), (0.026, 1.12), (0.030, 1.06), (0.020, 1.00), (0.0, 0.99)], 10)
    achatar = [(x, y, z * 0.35) for x, y, z in ponta[0]]
    glb(PASTA / "lanca.glb", [("haste", "#6b4426", *haste), ("ponta", "#c3ccd6", achatar, ponta[1]), ("laco", "#a8322d", *laco)])


def cajado():
    """Galho torto com um cristal preso na ponta."""
    ys = np.linspace(1.0, -0.95, 16)
    def f(u, v):
        y = np.interp(v, np.linspace(0, 1, 16), ys)
        a = u * 2 * np.pi
        raio = 0.017 + 0.010 * max(y - 0.6, 0) / 0.4 + 0.003 * np.sin(y * 23)
        return (np.sin(a) * raio + 0.012 * np.sin(y * 4), y, np.cos(a) * raio + 0.010 * np.cos(y * 5))
    def garra(k):
        def g(u, v):
            a, t = u * 2 * np.pi, v * np.pi * 0.95
            c = k * 2 * np.pi / 3
            fora = 0.022 + 0.045 * np.sin(t)
            raio = 0.010 * (1 - 0.7 * v)
            return (np.cos(c) * (fora + np.cos(a) * raio) - 0.009, 0.99 + 0.17 * v + np.sin(a) * raio * 0.4, np.sin(c) * (fora + np.cos(a) * raio) + np.sin(a) * raio)
        return grade(g, 8, 10)
    cristal = torno([(0.0, 1.17), (0.030, 1.10), (0.026, 1.04), (0.0, 0.99)], 6)
    partes = [("haste", "#6a4a30", *grade(f, 11, 30)), ("cristal", "#5fd0c4", *cristal)]
    partes += [("garra%d" % k, "#5a3d27", *garra(k)) for k in range(3)]
    glb(PASTA / "cajado.glb", partes)


def extrair(arquivo, no_nome, saida, troca=None):
    """Um nó solto de um modelo do KayKit, sem o esqueleto e com a paleta reduzida ao mesmo PNG."""
    b = (KAYKIT / arquivo).read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j, dados = json.loads(b[20:20 + n]), b[28 + n:]
    no = next(x for x in j["nodes"] if x["name"] == no_nome)
    malha = j["meshes"][no["mesh"]]
    novo = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": saida, "mesh": 0}],
            "meshes": [malha], "accessors": [], "bufferViews": [], "buffers": [{}], "materials": [], "textures": [], "images": [], "samplers": [{}]}
    buf = bytearray()
    def vista(i):
        v = j["bufferViews"][i]
        while len(buf) % 4:
            buf.append(0)
        novo["bufferViews"].append({"buffer": 0, "byteOffset": len(buf), "byteLength": v["byteLength"]})
        buf.extend(dados[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
        return len(novo["bufferViews"]) - 1
    def acesso(i):
        a = dict(j["accessors"][i])
        a["bufferView"] = vista(a["bufferView"])
        novo["accessors"].append(a)
        return len(novo["accessors"]) - 1
    def imagem(i):
        if troca is None:
            return vista(i)
        v = j["bufferViews"][i]
        im = Image.open(io.BytesIO(dados[v["byteOffset"]:v["byteOffset"] + v["byteLength"]])).convert("RGB")
        saida_png = io.BytesIO()
        Image.fromarray((trocar_matiz(np.asarray(im, np.float32) / 255, troca).clip(0, 1) * 255).astype(np.uint8)).save(saida_png, "PNG")
        while len(buf) % 4:
            buf.append(0)
        novo["bufferViews"].append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(saida_png.getvalue())})
        buf.extend(saida_png.getvalue())
        return len(novo["bufferViews"]) - 1
    for p in malha["primitives"]:
        p["attributes"] = {k: acesso(v) for k, v in p["attributes"].items() if k in ("POSITION", "NORMAL", "TEXCOORD_0")}
        p["indices"] = acesso(p["indices"])
        im = j["images"][j["textures"][j["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]
        novo["images"].append({"name": Path(arquivo).stem.lower(), "mimeType": "image/png", "bufferView": imagem(im["bufferView"])})
        novo["textures"].append({"source": len(novo["images"]) - 1, "sampler": 0})
        novo["materials"].append({"name": "kaykit", "pbrMetallicRoughness": {"baseColorTexture": {"index": len(novo["textures"]) - 1}, "metallicFactor": 0}})
        p["material"] = len(novo["materials"]) - 1
    escrever(PASTA / f"{saida}.glb", novo, buf)


def main():
    colete("rapaz", "armeiro", "#efe6cf", "#2f5a46", detalhe=bordado)
    colete("rapaz", "ferreiro", "#8d8577", "#5b5148", detalhe=avental)
    colete("rapaz", "guarda", "#39424f", "#a9b4c0", detalhe=couraca("#24508a"))
    colete("rapaz", "capitao", "#2b2f3a", "#a9b4c0", detalhe=couraca("#9b2a2a"))
    colete("rapaz", "mercador", "#f0e4c4", "#b5652a", detalhe=bordado)
    colete("moca", "moca", "#f2ead6", "#7a4a2a", detalhe=couro)
    colete("longa", "longa", "#f2ead6", "#2c5f7c", detalhe=couro)
    colete("longa", "guarda_longa", "#39424f", "#a9b4c0", detalhe=couraca("#24508a"))
    tunica("anciao", "#6f7a86", "#d8c48a", "#6b4a2c")
    tunica("lenhador", "#7d8f4a", "#4d3a24")
    vestido("camponesa", "#b8583a", "#6a3a26", "#f3ead4", "#f0c869", "#f7f0de")
    vestido("dama_azul", "#3b6f9e", "#23425f", "#eef1f2", "#e7d9a6")
    matiz("roupa", "criada", "taverneira", [(60, 170, "#a5302f"), (10, 50, "#e8c79a")])
    matiz("roupa", "nobre", "alquimista", [(280, 359, "#1f8f86"), (15, 60, "#f0dca8")])
    matiz("sapato", "nobre", "alquimista", [(280, 359, "#1f6f68")])
    for peca in ("roupa", "pele", "sapato"):
        matiz(peca, "agil", "viajante", [(170, 280, "#7a3b24" if peca != "pele" else "#4a3426"), (100, 170, "#e8b45a")])
    for nome, h in (("marrom", "#5a3d28"), ("cinza", "#4b5260"), ("areia", "#a58a5e"), ("vinho", "#5c2630")):
        tecido("baixo", "rapaz", nome, h)
    tecido("baixo", "moca", "moca", "#5f6b3a")
    tecido("baixo", "longa", "longa", "#8a3b34")
    tecido("baixo", "longa", "guarda_longa", "#24508a")
    tecido("sapato", "rapaz", "couro", "#6b4426")
    tecido("sapato", "rapaz", "aco", "#8d98a5")
    tecido("sapato", "dama", "dama", "#7a4a2a")
    pele("viajante", "viajante", perna="#3a2a22")
    pele("rapaz", "bracadeira", braco="#6b4426")
    pele("rapaz", "manopla", braco="#a9b4c0")
    pele("moca", "moca", perna="#4a3b30", cano="#6b4426")
    pele("longa", "longa", perna="#ded3bd", cano="#6b4426")
    pele("longa", "guarda_longa", perna="#39424f", cano="#a9b4c0", braco="#a9b4c0")
    pele("dama", "dama", perna="#ded3bd", cano="#7a4a2a", cano_y=0.84)
    saia_longa("saia_anciao", "#5d6772", "#d8c48a")
    saia_longa("saia_alquimista", "#17524d", "#f0dca8", 0.84, (0.11, 0.34), (0.09, 0.31), 1.5)
    capa("capa_capitao", "#9b2a2a", "#e0b95c")
    capa("capa_viajante", "#3f4a3a", "#6b4426", 0.98)
    ombreira("ombreira", "#b7c1cc", "#7a5c26")
    barba("barba_longa", "#e6e6e2", 0.24)
    barba("barba_curta", "#3a2a20", 0.085)
    lanca()
    cajado()
    extrair("Mage.glb", "Mage_Hat", "chapeu", [(200, 330, "#1c6a64"), (0, 40, "#d9b45a")])
    for no, saida in (("Knight_Helmet", "elmo"), ("Badge_Shield", "escudo"), ("1H_Sword", "espada")):
        extrair("Knight.glb", no, saida)


main()
