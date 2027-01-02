"""Goblins comuns e brutos, sobre o mesmo corpo do redcap (goblin do cdmir, OpenGameArt, CC0), sem gorro: cada
variante tem pele, rosto, cabelo, roupa e arma próprios. Os ossos saem com os nomes do modelo antigo
(foot.l, toes.l, handslot.r), que o jogo e os testes já conhecem.

blender ... --python goblins.py -- <pasta dos modelos baixados> <pasta de saída> goblin_1|goblin_2|goblin_3|bruto_1|bruto_2"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from redcap import *

QUEM = argumentos()[2]
CABELO, PANO, PANO2, LAMINA, CABO, COURO, OSSO, METAL, ESCURO, PELO, OURO = (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12)  # o 11 é a correia da bota, de redcap.py
CAB = {"head": 1.0}

VARIANTES = {
    "goblin_1": dict(pele=("7f9f45", "55702f", "a6bf62"), camisa="6b4a30", calca="4a3524", pano=("8a5f22", "d09a3c"), pano2=("54391f", "7d5a34"), cabelo=("1f1a18", "4a3a30"),
                     olhos="ffd23c", orelha=1.0, nariz=1.45, queixo=1.0, cabeca=1.26, presa=0.42),
    "goblin_2": dict(pele=("a09a48", "6f6a2e", "c6bd6c"), camisa="5d3a3e", calca="3a2f35", pano=("5a2c34", "8f4a4c"), pano2=("3a2a30", "5c4247"), cabelo=("7a2412", "d2561e"),
                     olhos="ffb02e", orelha=1.35, nariz=0.55, queixo=1.28, cabeca=1.28, presa=0.85),
    "goblin_3": dict(pele=("7aa36c", "4f7551", "a5c68c"), camisa="57503a", calca="3b3a2c", pano=("34483c", "6f8a68"), pano2=("26302c", "40544a"), cabelo=("8d8878", "d4cdb4"),
                     olhos="f4ff5a", orelha=0.72, nariz=1.1, queixo=0.9, cabeca=1.24, presa=0.34),
    "bruto_1": dict(pele=("66853f", "445a2c", "8ba55a"), camisa=None, calca="4b3323", pano=("4b3323", "7a5636"), pano2=("2e2018", "4c3626"), cabelo=("1c1714", "3e3028"),
                    olhos="ffb02e", orelha=0.62, nariz=0.75, queixo=1.5, cabeca=0.98, presa=1.25),
    "bruto_2": dict(pele=("5b7566", "3c4f48", "80998a"), camisa=None, calca="3f3038", pano=("5c2420", "96403a"), pano2=("301a1c", "54302e"), cabelo=("5a3418", "a8672c"),
                    olhos="ff8a2e", orelha=0.50, nariz=0.95, queixo=1.35, cabeca=0.96, presa=0.9),
    # O Rei tem gerador próprio (rei_goblin.py), sobre o corpo grande do bruto.
    "rei_goblin": dict(pele=("5d8a3f", "3b5c33", "a3bf62"), camisa=None, calca="3a2230", pano=("6e0e18", "a81c26"), pano2=("3d0a14", "6a101c"), cabelo=("9a958c", "f2ecdc"),
                       olhos="ffc23a", orelha=1.6, caida=0.62, nariz=2.5, queixo=1.45, cabeca=1.2, presa=0.85, ombro=0.95, pança=1.95, largura=0.62, perna=1.55),
}
V = VARIANTES[QUEM]
BRUTO = QUEM.startswith(("bruto", "rei"))
OMBRO = V.get("ombro", 0.85) * U  # quanto o ombro do bruto sai para o lado


# --- Golpes ---

GUARDA_B = {**GUARDA, "alto": -0.9, "curva": 20.0, "torcer": -6.0, "cab_x": -22.0, "maoR": (1.1, 0.7, -2.4), "maoL": (1.2, 1.0, -2.3), "cabo": (-0.2, -0.80, 0.45), "fio": (0.5, -0.5, -0.6), "peL": (0.7, 0.6, 0), "peR": (0.8, -0.5, 0)}
ARMADO_B = {**GUARDA_B, "frente": -0.9, "alto": -1.5, "curva": -16.0, "torcer": -24.0, "tombar": 5.0, "cab_x": 4.0, "cab_y": -6.0,
            "maoR": (0.6, -0.4, 2.9), "maoL": (1.3, 2.0, 1.2), "cabo": (-0.35, 0.85, 0.45), "fio": (0.1, -0.5, 0.85), "peL": (0.8, 1.5, 0), "peR": (0.9, -1.5, 0)}
MARRETADA = [(0.17, {"frente": 0.5, "alto": 0.0, "curva": 6.0, "torcer": -6.0, "maoR": (0.3, 1.7, 2.6), "cabo": (-0.1, -0.35, 0.95), "fio": (0.1, -0.9, -0.3), "maoL": (1.5, 0.5, 0.4), "peR": (0.8, 0.4, 0.6)}),
             (CONTATO, {"frente": 1.9, "alto": -2.0, "curva": 46.0, "torcer": 20.0, "cab_x": -36.0, "maoR": (-0.5, 2.6, -1.2), "cabo": (0.12, -0.93, -0.30), "fio": (0.1, -0.3, -0.95), "maoL": (2.0, -0.9, 0.2), "peR": (0.7, 2.2, 0)}),
             (0.36, {"alto": -2.3, "curva": 52.0, "maoR": (-0.5, 2.3, -1.7), "cabo": (0.15, -0.90, -0.38)}), (0.66, {"alto": -2.2})]


PASSO, CICLO = 2.1, 0.8  # o pé vai e volta isto, em U, e em quantos segundos


def marchar(c, t):
    """Passo pesado do bruto: o corpo tomba para a perna que apoia e a arma balança atrás."""
    for l, fase in (("L", 0.0), ("R", 0.5)):
        u = (t / CICLO + fase) % 1.0
        y, z = (PASSO * (1 - 4 * u), 0.0) if u < 0.5 else (PASSO * (-1 + 2 * suave((u - 0.5) * 2)), 1.25 * math.sin(math.pi * (u - 0.5) * 2))
        c["pe" + l] = Vector((0.55, y + (-0.1 if l == "L" else 0.5), z))
    a = math.tau * t / CICLO
    c["alto"] += 0.28 * math.sin(2 * a - 0.6); c["tombar"] += 7 * math.sin(a); c["torcer"] -= 13 * math.cos(a); c["cab_y"] -= 5 * math.sin(a)
    c["maoL"] = Vector(c["maoL"]) + Vector((0.1, -1.3 * math.cos(a), 0.3)); c["maoR"] = Vector(c["maoR"]) + Vector((0, 0.6 * math.cos(a), 0.15 * math.sin(2 * a)))
    return c


# --- Corpo ---

def crescer(m, esq):
    """Estica o que dá cara a cada um, e faz do bruto um bruto. Os ossos do tronco não saem do lugar."""
    v = np.array(m.v); r = lambda n: np.array(esq.repouso[esq.i[n]].to_translation())
    w = lambda *nomes: np.array([sum(x for n, x in p.items() if n in nomes) / (sum(p.values()) or 1) for p in m.pesos])
    c = r("head"); wc = w("head")
    v = c + (v - c) * (1 + (V["cabeca"] - 1) * wc)[:, None]
    olho = v[[i for f in m.f[m.olhos:] for i in f]]
    fx, fy, fz = np.abs(olho[:, 0]).mean(), olho[:, 1].min(), olho[:, 2].mean()
    k = V["cabeca"] / 1.34
    fora = np.clip(np.abs(v[:, 0]) - 1.72 * U * k, 0, None) * (wc > 0.5)  # orelha
    v[:, 0] += np.sign(v[:, 0]) * fora * (V["orelha"] - 1); v[:, 2] += fora * (V["orelha"] - 1) * 0.35 - fora * V.get("caida", 0.0)
    meio = np.exp(-(v[:, 0] / (0.55 * U * k)) ** 2) * (wc > 0.5)
    ponta = np.clip(fy - 0.10 * U - v[:, 1], 0, None) * meio * (v[:, 2] > fz - 1.5 * U * k)
    v[:, 1] -= ponta * (V["nariz"] - 1); v[:, 2] -= ponta * max(V["nariz"] - 1, 0) * 0.45
    baixo = np.clip((fz - 0.95 * U * k - v[:, 2]) / (0.8 * U * k), 0, 1) * (wc > 0.5) * (np.abs(v[:, 0]) < 1.8 * U * k)  # queixo
    v[:, 0] *= 1 + baixo * (V["queixo"] - 1); v[:, 1] -= baixo * (V["queixo"] - 1) * 0.9 * U
    if BRUTO:
        def engordar(a, b, nomes, k):
            pa, pb = r(a), r(b); d = (pb - pa) / np.linalg.norm(pb - pa)
            perto = pa + ((v - pa) @ d)[:, None] * d
            return (v - perto) * (w(*nomes) * (k - 1))[:, None]
        mais = np.zeros_like(v)
        for l in "LR":
            mais += engordar("upperarm_" + l, "forearm_" + l, ("upperarm_" + l,), 1.75) + engordar("forearm_" + l, "hand_" + l, ("forearm_" + l,), 1.85)
            mais += engordar("upperleg_" + l, "lowerleg_" + l, ("upperleg_" + l,), V.get("perna", 1.45)) + engordar("lowerleg_" + l, "foot_" + l, ("lowerleg_" + l,), 1.45)
        tronco = w("spine2", "spine3", "spine4"); eixo = r("spine3")[1]
        mais[:, 0] += v[:, 0] * tronco * V.get("largura", 0.55); mais[:, 1] += (v[:, 1] - eixo) * tronco * 0.45
        quadril = w("spine1"); mais[:, 0] += v[:, 0] * quadril * 0.35; mais[:, 1] += (v[:, 1] - eixo) * quadril * 0.3
        z = r("spine2")[2]
        pança = np.exp(-((v[:, 2] - z + 0.1 * U) / (1.15 * U)) ** 2 - (v[:, 0] / (1.5 * U)) ** 2) * (v[:, 1] < eixo) * np.clip(tronco + quadril, 0, 1)
        mais[:, 1] -= pança * V.get("pança", 1.05) * U
        v += mais
        for l, s in (("L", 1), ("R", -1)):
            ramo = [esq.nomes[k] for k in esq.ramo[esq.i["upperarm_" + l]]]
            v[:, 0] += s * OMBRO * w(*ramo)
            maos = [n for n in ramo if n.split("_")[0] in ("hand", "index", "pinky", "thumb")]
            cm = r("hand_" + l) + (s * OMBRO, 0, 0)
            v = cm + (v - cm) * (1 + 0.32 * w(*maos))[:, None]
            for n in ramo:
                p = esq.repouso[esq.i[n]].to_translation() + Vector((s * OMBRO, 0, 0))
                if n in maos:
                    p = Vector(cm) + (p - Vector(cm)) * 1.32
                esq.repouso[esq.i[n]] = Matrix.Translation(p) @ esq.repouso[esq.i[n]].to_quaternion().to_matrix().to_4x4()
    m.v = list(v)


def abrir_ombros(p):
    """A mesma largura de ombro nas poses que vêm da origem."""
    lado = (p.em("upperarm_L") - p.em("upperarm_R")).normalized()
    p.mover("upperarm_L", lado * OMBRO); p.mover("upperarm_R", lado * -OMBRO)


# --- Armas: o cabo segue `a`, o fio olha para `b` ---

def lamina(m, o, a, b, pontos, cor, grosso=0.055):
    """`pontos`: (ao longo do cabo, para o lado do fio, meia largura)."""
    m.tubo([o + (a * x + b * y) * U for x, y, _ in pontos], [(l * U, grosso * U if l else 0) for _, _, l in pontos], cor, {"hand_R": 1.0}, lateral=b, lados=6)


def haste(m, o, a, b, de, ate, r0, r1, cor=CABO):
    m.tubo([o + a * x * U for x in (de, de + 0.12, (de + ate) / 2, ate - 0.1, ate)], [(k * U, k * U) for k in (r0 * 1.25, r0, (r0 + r1) / 2, r1, r1 * 0.8)], cor, {"hand_R": 1.0}, lateral=b, lados=7, fecha=True)


def armar(m, o, a, b):
    """Devolve até onde a arma vai, em U."""
    c = a.cross(b)
    if QUEM == "goblin_1":  # facão de açougue, lascado
        haste(m, o, a, b, -0.8, 0.75, 0.13, 0.13)
        lamina(m, o, a, b, [(0.7, 0.05, 0.16), (0.9, 0.16, 0.34), (1.7, 0.20, 0.42), (2.6, 0.24, 0.50), (3.3, 0.26, 0.50), (3.55, 0.10, 0.28), (3.75, -0.12, 0)], LAMINA)
        for x in (1.5, 2.3, 2.9):
            m.mecha(o + (a * x + b * 0.66) * U, b, 0.16 * U, 0.12 * U, LAMINA, {"hand_R": 1.0}, 0.0, lateral=a, grossura=0.25)
        return 3.6
    if QUEM == "goblin_2":  # espada curta, com guarda torta
        haste(m, o, a, b, -0.9, 0.7, 0.12, 0.12)
        m.tubo([o + (a * 0.85 - b * 0.62) * U, o + (a * 0.70) * U, o + (a * 0.80 + b * 0.62) * U], [(0.10 * U, 0.10 * U), (0.15 * U, 0.15 * U), (0.10 * U, 0.10 * U)], METAL, {"hand_R": 1.0}, lateral=c, lados=6, fecha=True)
        m.tubo([o - a * 0.9 * U, o - a * 1.05 * U, o - a * 1.25 * U], [(0.12 * U, 0.12 * U), (0.2 * U, 0.2 * U), (0.08 * U, 0.08 * U)], METAL, {"hand_R": 1.0}, lateral=b, lados=6, fecha=True)
        lamina(m, o, a, b, [(0.75, 0, 0.27), (2.0, 0.02, 0.25), (3.0, 0.08, 0.27), (3.6, 0.06, 0.2), (4.1, 0.0, 0)], LAMINA, 0.07)
        return 4.0
    if QUEM == "goblin_3":  # machadinha
        haste(m, o, a, b, -1.3, 2.9, 0.12, 0.13)
        m.tubo([o + (a * 2.45 + b * y) * U for y in (-0.38, -0.12, 0.25, 0.72, 1.12, 1.22)], [(k * U, g * U) for k, g in ((0.18, 0.13), (0.24, 0.17), (0.25, 0.12), (0.52, 0.07), (0.86, 0.03), (0.80, 0.0))], LAMINA, {"hand_R": 1.0}, lateral=a, lados=6, fecha=True)
        for x in (2.2, 2.7):
            m.tubo([o + a * (x - 0.07) * U, o + a * (x + 0.07) * U], [(0.19 * U, 0.19 * U)] * 2, COURO, {"hand_R": 1.0}, lateral=b, lados=6, fecha=True)
        return 2.9
    if QUEM == "bruto_1":  # clava de tronco com cravos e aro de ferro
        m.tubo([o + a * x * U for x in (-1.0, -0.9, 0.3, 1.2, 1.9, 2.7, 3.4, 3.8, 3.95)], [(k * U, k * U * 0.95) for k in (0.16, 0.20, 0.17, 0.27, 0.46, 0.56, 0.60, 0.48, 0.22)], CABO, {"hand_R": 1.0}, lateral=b, lados=9, fecha=True)
        for x, k in ((1.75, 0.47), (2.75, 0.60)):
            m.tubo([o + a * (x - 0.13) * U, o + a * (x + 0.13) * U], [(k * U, k * U)] * 2, METAL, {"hand_R": 1.0}, lateral=b, lados=9, fecha=True)
        for j in range(12):
            ang = math.radians(60 * j + (30 if j >= 6 else 0)); d = b * math.cos(ang) + c * math.sin(ang); x = 2.28 if j < 6 else 3.25
            m.mecha(o + (a * x + d * 0.50) * U, d + a * 0.15, 0.46 * U, 0.13 * U, LAMINA, {"hand_R": 1.0}, 0.0, lateral=a, grossura=1.0)
        return 3.7
    haste(m, o, a, b, -1.5, 4.0, 0.15, 0.17)  # machado de uma folha enorme, com contrapeso em bico
    m.tubo([o + (a * (3.15 - 0.10 * y) + b * y) * U for y in (-0.30, 0.05, 0.45, 1.05, 1.60, 1.78)], [(k * U, g * U) for k, g in ((0.30, 0.20), (0.36, 0.22), (0.36, 0.14), (0.80, 0.09), (1.38, 0.04), (1.30, 0.0))], LAMINA, {"hand_R": 1.0}, lateral=a, lados=6, fecha=True)
    m.tubo([o + (a * (3.15 + z) + b * y) * U for y, z in ((-0.15, 0), (-0.6, 0.05), (-1.15, -0.18))], [(0.24 * U, 0.16 * U), (0.15 * U, 0.11 * U), (0, 0)], METAL, {"hand_R": 1.0}, lateral=a, lados=5)
    for x in (2.6, 3.7):
        m.tubo([o + a * (x - 0.1) * U, o + a * (x + 0.1) * U], [(0.24 * U, 0.24 * U)] * 2, COURO, {"hand_R": 1.0}, lateral=b, lados=6, fecha=True)
    return 3.8


# --- Roupa e rosto ---

class Alfaiate:
    def __init__(self, m, esq, corpo, centro):
        self.m, self.esq, self.centro = m, esq, centro
        # Roupa pousa no corpo, e não na mão que pende ao lado dele.
        mao = [any(n.split("_")[0] in ("forearm", "hand", "index", "pinky", "thumb") for n in p) for p in m.pesos]
        so_corpo = type("", (), {"v": m.v, "f": [f for f in m.f if not any(mao[i] for i in f)]})
        self.achar = raio_no_corpo(so_corpo); self.peso = m.pesos_de(len(m.v)); self.sorte = np.random.default_rng(sum(map(ord, QUEM)))

    def osso(self, n):
        return self.esq.repouso[self.esq.i[n]].to_translation()

    def volta(self, osso, n, dz, cor, tam, larg, abre=0.5, cai=1.1, arco=(0, 360), peso=None, sai=0.06):
        """Anel de tiras em volta do corpo na altura do osso. Arco em graus, com 0 na frente."""
        o = self.osso(osso) + Vector((0, 0, dz)) * U
        for k in range(n):
            a = math.radians(arco[0] + (arco[1] - arco[0]) * (k + 0.5) / n); d = Vector((math.sin(a), -math.cos(a), -0.05))
            p, nn = self.achar(o + d * 7 * U, o)
            if p:
                self.m.mecha(p + nn * sai * U, nn * 0.35 + Vector((d.x * abre, d.y * abre, -cai)), self.sorte.uniform(*tam) * U, larg * U, cor[k % len(cor)], peso(d) if peso else self.peso(p), 0.0, lateral=(d.y, -d.x, 0), grossura=0.28, pele=nn)

    def saia(self, cor, tam=(1.2, 2.1), larg=0.42, n=16):
        self.volta("spine1", n, 0.15, cor, tam, larg, 0.25, 1.0, peso=lambda d: {"spine1": 1.0} if abs(d.x) < 0.5 else {"spine1": 0.5, "upperleg_L" if d.x > 0 else "upperleg_R": 0.5})

    def faixa(self, pontos, larg, cor, grosso=0.07, sai=0.05, peso=None, reto=(0, 0, 1)):
        """Tira colada na pele: `pontos` são pares (de fora, para dentro), em U a partir da coluna do peito."""
        o = self.osso("spine3"); pts = []
        for fora, dentro in pontos:
            p, nn = self.achar(o + Vector(fora) * U, o + Vector(dentro) * U)
            if p:
                pts.append(p + nn * sai * U)
        if len(pts) > 1:
            self.m.tubo(pts, [(larg * U, grosso * U)] * len(pts), cor, peso or (lambda p: self.peso(p)), lateral=reto, lados=4, fecha=True)

    def tiracolo(self, s, cor, larg=0.24):
        """Do ombro `s` à anca do outro lado, pela frente e pelas costas."""
        alto, baixo = self.osso("spine4").z + 0.9 * U - self.osso("spine3").z, self.osso("spine1").z + 0.3 * U - self.osso("spine3").z
        for y in (-7, 7):
            self.faixa([((s * (1.5 - 3.0 * t), y, (alto + (baixo - alto) * t) / U), (s * (1.5 - 3.0 * t) * 0.8, 0, (alto + (baixo - alto) * t) / U)) for t in np.linspace(0, 1, 9)], larg, cor, reto=(s * 0.7, 0, 0.7))

    def cinto(self, cor, larg=0.28, fivela=True):
        z = self.osso("spine1").z + 0.25 * U - self.osso("spine3").z
        self.faixa([((math.sin(a) * 7, -math.cos(a) * 7, z / U), (0, 0, z / U)) for a in np.linspace(0, math.tau, 17)], larg, cor, 0.10, peso={"spine1": 1.0})
        o = self.osso("spine1") + Vector((0, 0, 0.25)) * U
        p, n = self.achar(o + Vector((0, -7, 0)) * U, o)
        if p and fivela:
            k = larg / 0.28
            self.m.tubo([p + n * 0.05 * U, p + n * 0.26 * U], [(0.42 * k * U, 0.34 * k * U), (0.36 * k * U, 0.28 * k * U)], OURO, {"spine1": 1.0}, lateral=(1, 0, 0), lados=4 if k < 1.3 else 8, fecha=True)

    def ombreira(self, l, cor, r=0.9, cravos=0, corc=LAMINA):
        s = 1 if l == "L" else -1
        o = self.osso("upperarm_" + l); w = {"upperarm_" + l: 0.55, "spine4": 0.45}
        e = Vector((s * 0.72, -0.05, 0.70)).normalized()
        self.m.tubo([o + e * x * U for x in (-0.15 * r, 0.25 * r, 0.62 * r, 0.88 * r, 0.98 * r)], [(k * r * U, k * r * U) for k in (1.10, 1.12, 0.88, 0.5, 0.12)], cor, w, lateral=(0, 1, 0), lados=9, fecha=True)
        self.m.tubo([o + e * x * U for x in (-0.20 * r, -0.02 * r)], [(1.18 * r * U, 1.18 * r * U)] * 2, METAL if cravos else COURO, w, lateral=(0, 1, 0), lados=9)
        for j in range(cravos):
            g = math.tau * j / max(cravos - 1, 1); q = e if j == 0 else (e + (Vector((0, 1, 0)) * math.cos(g) + e.cross(Vector((0, 1, 0))) * math.sin(g)) * 0.85).normalized()
            self.m.mecha(o + q * 0.82 * r * U, q, 0.75 * r * U, 0.17 * r * U, corc, w, 0.0, grossura=1.0)

    # Cabeça: pontos do crânio por ângulo, com 0 na frente.
    def na_cabeca(self, a, z, raio=7):
        d = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0)); o = self.centro + Vector((0, 0.45, z)) * U
        return self.achar(o + d * raio * U, o)

    def crista(self, n, tam, larg, cor, de=-22, ate=150, cai=0.15):
        o = self.centro + Vector((0, 0.35, -0.2)) * U
        for k in range(n):
            a = math.radians(de + (ate - de) * k / (n - 1)); d = Vector((0, -math.cos(a), math.sin(a))) if False else Vector((0, -math.cos(math.radians(40) + a * 0.85), math.sin(math.radians(40) + a * 0.85)))
            p, nn = self.achar(o + d * 7 * U, o)
            if p:
                t = k / (n - 1); alto = tam * (0.65 + 0.6 * math.sin(math.pi * min(t * 1.2 + 0.1, 1))) * self.sorte.uniform(0.85, 1.15)
                self.m.mecha(p - nn * 0.05 * U, d + Vector((0, 0.45, 0.1)), alto * U, larg * U, cor, CAB, cai, lateral=(0, 1, 0.3), grossura=0.42)

    def presas(self, tam, abre=0.62, n=1):
        """Boca riscada e presas que sobem do queixo."""
        k = V["cabeca"] / 1.34; pts = []
        for j in range(9):
            t = j / 8 * 2 - 1; x, z = t * 0.95 * k * (0.5 + V["queixo"] * 0.5), (-1.30 + 0.22 * t * t) * k
            p, nn = self.achar(self.centro + Vector((x * 1.3, -6, z)) * U, self.centro + Vector((x * 0.55, 0, z)) * U)
            if p:
                pts.append(p + nn * 0.02 * U)
        if len(pts) > 4:
            self.m.tubo(pts, [(0 if j in (0, len(pts) - 1) else 0.11 * U, 0.06 * U) for j in range(len(pts))], ESCURO, CAB, lateral=(0, 0, 1), lados=5)
            meio = len(pts) // 2
            for s in (-1, 1):
                for j in range(n):
                    q = pts[meio + s * max(1, round((len(pts) // 2) * abre) - j * 2)]
                    f = tam * (1 - 0.45 * j) * U
                    self.m.tubo([q + Vector((0, -0.02 * U, -0.10 * U)), q + Vector((s * 0.10 * f, -0.22 * f, 0.45 * f)), q + Vector((s * 0.02 * f, -0.14 * f, f))], [(0.15 * U * min(tam + 0.4, 1.2), 0.13 * U * min(tam + 0.4, 1.2)), (0.11 * U * min(tam + 0.4, 1.2), 0.10 * U * min(tam + 0.4, 1.2)), (0, 0)], OSSO, CAB, lados=5)


def vestir_variante(m, esq, corpo, centro, olhos):
    f = Alfaiate(m, esq, corpo, centro); S = f.sorte
    w1 = {"spine1": 1.0}
    if QUEM == "goblin_1":  # lenço mostarda no pescoço, bolsas no cinto, coque
        f.volta("spine4", 12, 0.35, (PANO,), (0.9, 1.3), 0.46, 0.6); f.volta("spine4", 9, 0.0, (PANO, PANO2), (1.1, 1.7), 0.42, 0.5)
        f.saia((PANO2, PANO2, COURO)); f.cinto(COURO)
        for a in (55, -70):
            o = f.osso("spine1") + Vector((0, 0, 0.0)) * U; d = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0))
            p, nn = f.achar(o + d * 7 * U, o)
            if p:
                m.tubo([p + d * 0.15 * U + Vector((0, 0, z)) * U for z in (0.30, 0.22, -0.25, -0.55, -0.62)], [(k * U, k * 0.7 * U) for k in (0.12, 0.34, 0.42, 0.34, 0.1)], COURO, w1, lateral=(d.y, -d.x, 0), lados=7, fecha=True)
        topo, _ = f.achar(centro + Vector((0, 0.6, 7)) * U, centro + Vector((0, 0.6, 0)) * U)
        m.tubo([topo + Vector((0, y, z)) * U for y, z in ((0, -0.1), (0.05, 0.18), (0.10, 0.34))], [(0.30 * U, 0.30 * U), (0.24 * U, 0.24 * U), (0.24 * U, 0.24 * U)], PANO, CAB, lados=8)
        for k in range(9):
            a = math.tau * k / 9
            m.mecha(topo + Vector((0.1 * math.sin(a), 0.10 + 0.1 * math.cos(a), 0.28)) * U, (math.sin(a) * 0.75, 0.45 + math.cos(a) * 0.6, 0.9), S.uniform(0.9, 1.5) * U, 0.24 * U, CABELO, CAB, 0.55, grossura=0.6)
        f.presas(V["presa"])
    elif QUEM == "goblin_2":  # moicano ruivo, colete de couro, ombreira com cravos, pintura de guerra
        f.crista(13, 1.25, 0.34, CABELO); f.ombreira("L", COURO, 0.80, 5); f.tiracolo(1, COURO)
        f.volta("spine4", 11, 0.25, (PANO2, PANO), (0.5, 0.8), 0.36, 0.7)
        f.saia((PANO, PANO2), (1.1, 1.7)); f.cinto(COURO, 0.32)
        f.presas(V["presa"], 0.6, 2)
    elif QUEM == "goblin_3":  # caolho grisalho, capa curta rasgada, colar de dentes
        for volta, tam in ((0.30, (1.0, 1.5)), (-0.25, (2.0, 2.9))):
            f.volta("spine4", 11, volta, (PANO, PANO, PANO2), tam, 0.50, 0.42, 1.2, (70, 290))
        f.volta("spine4", 9, 0.25, (PANO,), (0.6, 0.9), 0.42, 0.7, 1.0, (-70, 70))
        f.volta("spine4", 7, -0.35, (OSSO,), (0.45, 0.65), 0.13, 0.2, 1.2, (-38, 38), sai=0.16)
        f.saia((PANO2, COURO), (0.9, 1.5)); f.cinto(COURO)
        for s in (-1, 1):  # tufos grisalhos atrás das orelhas
            for k in range(6):
                p, nn = f.na_cabeca(s * (112 + 11 * k), -0.15 - 0.10 * k)
                if p:
                    m.mecha(p, nn + Vector((s * 0.5, 0.5, -0.4)), S.uniform(0.7, 1.15) * U, 0.26 * U, CABELO, CAB, 0.5, grossura=0.5)
        for k in range(11):  # o que sobrou no alto da cabeça
            a = math.tau * k / 11; o = centro + Vector((0, 0.5, 0.2)) * U
            p, nn = f.achar(o + Vector((math.sin(a) * 0.45, 0.35 + math.cos(a) * 0.5, 1)) * 7 * U, o)
            if p:
                m.mecha(p, nn + Vector((math.sin(a) * 0.5, 0.9, -0.1)), S.uniform(0.7, 1.3) * U, 0.17 * U, CABELO, CAB, 0.5, grossura=0.5)
        e = olhos[olhos[:, 0] > 0]; c = Vector(e.mean(0)); c.y = e[:, 1].min()
        m.tubo([c + Vector((0.02, y, 0)) * U for y in (0.10, -0.10, -0.17)], [(0.50 * U, 0.42 * U), (0.46 * U, 0.38 * U), (0.15 * U, 0.12 * U)], COURO, CAB, lateral=(1, 0, 0), lados=8, fecha=True)
        tira = []
        for k in range(17):  # a tira cruza a testa e passa por cima da outra orelha
            a = 22 + 360 * k / 16; p, nn = f.na_cabeca(a, (c.z - centro.z) / U + 0.62 - 0.66 * math.cos(math.radians(a - 22)))
            if p and (p - centro).length < 2.3 * U:
                tira.append(p)
        m.tubo(tira, [(0.075 * U, 0.035 * U)] * len(tira), COURO, CAB, lateral=(0, 0, 1), lados=4)
        f.presas(V["presa"], 0.75)
    elif QUEM == "bruto_1":  # gola de pele, cinturão, clava; osso atravessado no coque
        for dz, tam, larg in ((0.75, (0.9, 1.4), 0.5), (0.25, (1.2, 1.8), 0.56)):
            f.volta("spine4", 18, dz, (PELO, PELO, CABELO), tam, larg, 0.85, 0.8, sai=0.02)
        f.ombreira("R", PELO, 0.95)
        for k in range(12):
            a = math.tau * k / 12; o = f.osso("upperarm_R"); d = Vector((-0.6 + 0.4 * math.sin(a), 0.9 * math.cos(a), 0.35 + 0.5 * math.sin(a))).normalized()
            m.mecha(o + d * 0.85 * U, d + Vector((-0.3, 0, -0.8)), S.uniform(0.9, 1.4) * U, 0.42 * U, PELO if k % 3 else CABELO, {"upperarm_R": 0.55, "spine4": 0.45}, 0.3, grossura=0.5)
        f.cinto(COURO, 0.52); f.saia((PELO, PANO, PANO2), (1.3, 2.1), 0.52, 18)
        topo, _ = f.achar(centro + Vector((0, 0.5, 7)) * U, centro + Vector((0, 0.5, 0)) * U)
        for k in range(8):
            a = math.tau * k / 8
            m.mecha(topo + Vector((0.16 * math.sin(a), 0.16 * math.cos(a), -0.05)) * U, (math.sin(a) * 0.5, 0.5 + math.cos(a) * 0.4, 1.0), S.uniform(0.9, 1.3) * U, 0.25 * U, CABELO, CAB, 0.4, grossura=0.7)
        o = topo + Vector((0, 0.06, 0.22)) * U
        m.tubo([o + Vector((x, 0, 0)) * U for x in (-0.95, -0.80, -0.62, 0.62, 0.80, 0.95)], [(k * U, k * U) for k in (0.10, 0.20, 0.10, 0.10, 0.20, 0.10)], OSSO, CAB, lateral=(0, 0, 1), lados=6, fecha=True)
        f.presas(V["presa"], 0.62)
    else:  # bruto_2: barba trançada, placa de ferro no ombro, saiote vermelho, machado
        f.ombreira("L", METAL, 1.15, 4, LAMINA); f.tiracolo(1, COURO, 0.34); f.cinto(COURO, 0.50)
        f.saia((PANO, PANO, PANO2), (1.6, 2.5), 0.54, 18)
        for k in range(11):
            x = -1.0 + 2.0 * k / 10
            p, nn = f.achar(centro + Vector((x * 1.25, -6, -1.75)) * U, centro + Vector((x * 0.7, 0, -1.75)) * U)
            if p:
                m.mecha(p - nn * 0.03 * U, nn * 0.55 + Vector((0, 0, -1)), (1.5 - 0.7 * abs(x)) * U, 0.27 * U, CABELO, CAB, 0.1, lateral=(1, 0, 0), grossura=0.6)
        for s in (-1, 1):
            p, nn = f.achar(centro + Vector((s * 0.35, -6, -1.9)) * U, centro + Vector((s * 0.2, 0, -1.9)) * U)
            if p:
                q = [p + Vector((s * 0.05 * k, -0.12 - 0.03 * k, -0.35 * k)) * U for k in range(7)]
                m.tubo(q, [(r * U, r * U) for r in (0.20, 0.15, 0.20, 0.15, 0.19, 0.12, 0.0)], CABELO, CAB, lados=6)
                m.tubo([q[4] + Vector((0, 0, -0.16)) * U, q[4] + Vector((0, 0, -0.34)) * U], [(0.19 * U, 0.19 * U)] * 2, METAL, CAB, lados=6, fecha=True)
        f.crista(7, 0.8, 0.30, CABELO, 50, 150)
        f.presas(V["presa"], 0.7)
    a, b = corpo.cabo, corpo.fio
    k = 1.22 if BRUTO else 1.0  # a mão do bruto é maior, e a arma também
    base = len(m.v)
    ponta = armar(m, Vector(corpo.palma), a, b)
    for i in range(base, len(m.v)):
        m.v[i] = np.array(corpo.palma) + (m.v[i] - np.array(corpo.palma)) * k
    return Vector(corpo.palma) + a * ponta * k * U


def pintar_variante(t, velha, partes, esq, centro, olhos):
    P, N = t.P / U, t.N; lum = velha.mean(1)
    pele, sombra, luz = map(rgb, V["pele"])
    n1 = ruido(P * 1.3, 1); n2 = ruido(P * 4.0, 2); n3 = ruido(P * np.array([6, 6, 1.5]), 3)
    c = pele * np.ones((len(P), 1)); ax = np.abs(P[:, 0])
    c[lum + (n2 - 0.5) * 0.06 < 0.34] = sombra
    corpo = t.F < partes[0][2]; tronco = np.zeros(len(P), bool)
    larg = 2.2 if BRUTO else 1.45
    c[(N[:, 1] < -0.35) & (P[:, 2] > 5.6) & (P[:, 2] < 8.4) & (ax < larg * 0.8 + (n2 - 0.5) * 0.5)] = luz
    c[corpo & (n1 > 0.80) & (P[:, 2] > 5.5)] = sombra  # manchas de idade e sujeira
    braco = corpo & (P[:, 2] < 8.8) & (P[:, 2] > 4.6) & (ax > larg + 0.9)
    desl = OMBRO / U if BRUTO else 0.0
    if V["camisa"]:
        cor = rgb(V["camisa"]); z = P[:, 2] + (n3 - 0.5) * 0.5
        tronco = corpo & (z > 5.2) & (P[:, 2] < 8.75) & (ax < 1.95 + (n3 - 0.5) * 0.4)
        gola = (N[:, 1] < 0) & (P[:, 2] > 8.1 - 0.0 * ax) & (ax < (P[:, 2] - 7.3) * 0.7)
        tronco &= ~gola
        c[tronco] = cor; c[tronco & (n1 > 0.60)] = cor * 0.72; c[tronco & (N[:, 2] > 0.35)] = np.minimum(cor * 1.3, 1)
        c[tronco & (ax > 1.72 + (n3 - 0.5) * 0.4)] = cor * 0.5
        remendo = tronco & (np.abs(P[:, 0] - 0.65) < 0.42) & (np.abs(P[:, 2] - 6.5) < 0.42) & (N[:, 1] < 0)
        c[remendo] = np.minimum(cor * 1.5, 1); c[remendo & ((np.abs(P[:, 0] - 0.65) > 0.34) | (np.abs(P[:, 2] - 6.5) > 0.34)) & (np.mod((P[:, 0] + P[:, 2]) * 4, 1) < 0.5)] = rgb("e2d3a8")
        faixa = braco & (ax > 2.9) & (ax < 3.9)
        c[faixa] = rgb("b8a88a"); c[faixa & (np.mod(ax * 2.6 + P[:, 1] * 0.7, 1.0) < 0.16)] = rgb("6b5c48")
    else:
        # Peito nu do bruto: cicatrizes claras e braçadeira de couro.
        for x0, z0, dx, dz in ((-0.9, 7.9, 0.75, -0.9), (-0.5, 8.0, 0.75, -0.9), (1.1, 6.6, -0.8, 0.5)):
            u = ((P[:, 0] - x0) * dx + (P[:, 2] - z0) * dz) / (dx * dx + dz * dz); d = np.hypot(P[:, 0] - x0 - dx * np.clip(u, 0, 1), P[:, 2] - z0 - dz * np.clip(u, 0, 1))
            c[corpo & (N[:, 1] < 0) & (d < 0.11)] = sombra; c[corpo & (N[:, 1] < 0) & (d < 0.055)] = rgb("cdbb90")
        faixa = braco & (ax - desl > 2.95) & (ax - desl < 4.25)
        c[faixa] = rgb("4b3121"); c[faixa & (np.abs(np.mod((ax - desl) * 2.3, 1.0) - 0.5) < 0.10)] = rgb("8f6f4c")
    c[braco & (ax - desl > 4.5 + (n3 - 0.5))] = sombra * 0.85
    z = P[:, 2] + (n3 - 0.5) * 0.9; calca = corpo & (z < 5.5) & (z > 2.5) & (ax < 3.0)
    cor = rgb(V["calca"]); c[calca] = cor; c[calca & (n1 > 0.58)] = cor * 0.75; c[calca & (z < 2.9)] = cor * 0.5
    pintar_couro(c, t, partes, n1, n2, n3)
    k = V["cabeca"] / 1.34
    cab = pintar_rosto(c, t, partes, centro, olhos, sombra, lum, (V["pele"][0], "9a6a52"), "a8604e")
    o = olhos / U
    if QUEM == "goblin_2":  # faixa vermelha de guerra por cima dos olhos
        f = cab & (np.abs(P[:, 2] - o[:, 2].mean() - 0.02 + (n3 - 0.5) * 0.25) < 0.42) & (ax < 1.75) & (P[:, 1] < 0.4)
        c[f & (c.mean(1) > 0.2)] = rgb("a8301f")
    if QUEM == "bruto_2":  # três riscos brancos na testa e no nariz
        for x in (-0.45, 0.0, 0.45):
            c[cab & (np.abs(P[:, 0] - x - (n3 - 0.5) * 0.08) < 0.10) & (P[:, 2] > o[:, 2].mean() + 0.25) & (P[:, 1] < 0.3)] = rgb("ddd6c2")
    if QUEM in ("goblin_3", "bruto_1"):  # cicatriz atravessando o rosto
        s = -1 if QUEM == "goblin_3" else 1; d = np.abs((P[:, 0] - s * 0.75) + (P[:, 2] - o[:, 2].mean() + 0.35) * 0.35 * s)
        r = cab & (N[:, 1] < 0) & (np.abs(P[:, 2] - o[:, 2].mean() + 0.5) < 0.95 * k)
        c[r & (d < 0.10)] = sombra; c[r & (d < 0.05)] = rgb("d8b49a")
    for nome, a, b in partes[1:]:
        f = (t.F >= a) & (t.F < b); cor = {"Belt": V["pano2"][0], "Cloth": V["pano"][0], "Tooth": "e9dcb8", "Ear": "d9a441"}.get(nome)
        if cor:
            c[f] = rgb(cor)
    pal = [("1c0a0e", "1c0a0e")] * 13
    pal[OURO] = ("6e4a1c", "d9a441"); pal[CABELO] = V["cabelo"]; pal[PANO] = V["pano"]; pal[PANO2] = V["pano2"]; pal[LAMINA] = ("6d7680", "dfe6ea") if QUEM != "goblin_1" else ("6b4a3a", "cfcabb"); pal[CABO] = ("33231d", "6b4a33"); pal[COURO] = ("3a2619", "7c5838")
    pal[OSSO] = ("c9b585", "fff3cf"); pal[METAL] = ("4a4f5b", "8b94a0"); pal[PELO] = ("4a3524", "9a7448"); pal[11] = ("2b1a15", "4c3022")
    return c, pal


def antigos(n):
    """Nome do osso no modelo que estes substituem."""
    if n[-2:] in ("_L", "_R"):
        n = n[:-2] + "." + n[-1].lower()
    return n.replace("toe.", "toes.")


def corpo_de_goblin():
    """Abre a origem, estica o corpo para a variante e o pinta; falta animar e vestir."""
    abrir(ORIGEM + "/oga_goblin-1/goblin-FINAL.blend")
    arm = bpy.data.objects["Armature"]
    esq = ler_esqueleto(arm, U, {"foot_L": "lowerleg_L", "foot_R": "lowerleg_R"})
    img = bpy.data.images["gobli-tex"]
    m = Malha(); partes = []
    for nome in ("Body", "Belt", "Cloth", "Tooth", "Ear"):
        if nome == "Belt":
            continue  # cada um tem o seu
        a = len(m.f); m.de_objeto(bpy.data.objects[nome], U, esq); partes.append((nome, a, len(m.f)))
    botas(m, esq, partes[0][2])
    a = len(m.f); calcar(m); partes.append(("Bota", a, len(m.f)))
    ate = m.olhos = len(m.f); m.de_objeto(bpy.data.objects["Eyes"], U, esq)
    for k in range(ate, len(m.f)):
        m.mat[k] = 1
    crescer(m, esq)
    antigas = m.uv[:ate]; novas = desdobrar(m, ate)
    tela = Tela(m, novas, ate, antigas)
    olhos = np.array([m.v[i] for f in m.f[ate:] for i in f])
    centro = Vector((0, esq.repouso[esq.i["head"]].to_translation().y - 0.25 * U, olhos[:, 2].max() + 0.42 * U * V["cabeca"] / 1.34))
    cores, paleta = pintar_variante(tela, tela.original(img), partes, esq, centro, olhos)
    m.uv[:ate] = novas
    return arm, Esqueleto(esq.nomes, esq.pais, esq.repouso), m, tela, cores, paleta, ate, centro, olhos


def gerar_variante():
    arm, esq, m, tela, cores, paleta, ate, centro, olhos = corpo_de_goblin()
    extra = dict(guarda=GUARDA_B, armado=ARMADO_B, golpe=MARRETADA, ajustar=abrir_ombros) if BRUTO else {}
    corpo = animar(esq, arm, QUEM, **extra)
    if BRUTO:
        esq.clipes[CORRER] = corpo.clipe([(0, {**GUARDA_B, "alto": -1.25, "curva": 26.0, "cab_x": -28.0, "maoR": (1.3, -0.3, -2.0), "cabo": (-0.35, 0.35, 0.85), "fio": (-0.2, 0.8, -0.5)})], CICLO, marchar)
        print(f"PASSADA {QUEM} {CORRER}: {4 * PASSO * U / CICLO:.2f} m/s")
    ponta = vestir_variante(m, esq, corpo, centro, olhos)
    correias(m)
    assentar(esq, m, ate)
    # handslot.r: meio metro acima dele, no eixo do cabo, fica a ponta da arma (Monstro._ponto_da_arma).
    slot = Matrix.Translation(ponta - corpo.cabo * 0.5) @ Vector((0, 0, 1)).rotation_difference(corpo.cabo).to_matrix().to_4x4()
    exportar(QUEM, com_mao(esq, m, slot), m, tela.fechar(cores, paleta, QUEM + "_tex", SAIDA), SAIDA, V["olhos"])


def com_mao(esq, m, slot):
    """O mesmo esqueleto com os nomes antigos e o osso `handslot.r`, que segue a mão direita a partir de `slot`."""
    mao = esq.i["hand_R"]
    nomes = [antigos(n) for n in esq.nomes] + ["handslot.r"]
    novo = Esqueleto(nomes, list(esq.pais) + [mao], list(esq.repouso) + [slot])
    local = esq.repouso[mao].inverted() @ slot
    for clipe, poses in esq.clipes.items():
        novo.clipes[clipe] = [Pose(novo, p.g + [p.g[mao] @ local]) for p in poses]
    m.pesos = [{antigos(n): x for n, x in p.items()} for p in m.pesos]
    return novo


if __name__ == "__main__":
    gerar_variante()
