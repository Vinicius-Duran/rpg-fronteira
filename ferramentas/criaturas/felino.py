"""Executor Panther e Twinhead Tiger, esculpidos aqui (escultura.py) sobre a mesma anatomia de felino.
Correm, andam e caem com o movimento do Husky; patada, bote, salto e mordidas são feitos aqui.

blender ... --python felino.py -- <pasta dos modelos baixados> <pasta de saída> pantera|tigre"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comum import *
from escultura import *
from patas import *

ORIGEM, SAIDA, QUAL = argumentos()[:3]
TIGRE = QUAL == "tigre"
U = 0.55 if TIGRE else 0.47
G = 1.24 if TIGRE else 1.0  # grossura do corpo
ACO, FIO, DENTE, PELO, PELO2, CARNE, GARRA = range(1, 8)
LADO_CABECA = 0.47  # meia distância entre as cabeças do tigre
VIRA_CABECA = 20.0

LUGARES = {
    "b_Hip": (0, 1.05, 1.50), "b_Spine01": (0, 0.85, 1.68), "b_Spine02": (0, 0.30, 1.66), "b_Spine03": (0, -0.30, 1.62), "b_Neck": (0, -0.78, 1.66),
    "b_Head": (0, -1.30, 1.84), "b_Jaw": (0, -1.42, 1.70),
    "b_LeftUpperArm": (0.25, -0.70, 1.34), "b_LeftForeArm": (0.26, -0.50, 0.87), "b_LeftHand01": (0.26, -0.60, 0.28), "b_LeftHand02": (0.26, -0.68, 0.10), "b_LeftHand03": (0.26, -0.84, 0.05),
    "b_LeftLeg01": (0.22, 1.04, 1.44), "b_LeftLeg02": (0.26, 0.82, 0.96), "b_LeftFoot01": (0.25, 1.28, 0.53), "b_LeftFoot02": (0.25, 1.17, 0.12), "b_LeftFoot03": (0.25, 1.02, 0.05),
    "b_Tail01": (0, 1.42, 1.62), "b_Tail02": (0, 2.00, 1.40), "b_Tail03": (0, 2.62, 1.26), "b_Tail04": (0, 3.20, 1.36)}
OUTROS = {}
if TIGRE:
    LUGARES.update({"b_Neck": (0.22, -0.74, 1.66), "b_Head": (LADO_CABECA, -1.26, 1.96), "b_Jaw": (LADO_CABECA + 0.045, -1.38, 1.82)})
    OUTROS = {"c_Neck": ("b_Spine03", (-0.22, -0.74, 1.66)), "c_Head": ("c_Neck", (-LADO_CABECA, -1.26, 1.78)), "c_Jaw": ("c_Head", (-LADO_CABECA - 0.045, -1.38, 1.64))}


class Cabeca:
    """Uma cabeça de gato montada em torno do osso dela; `s` diz o lado, no tigre."""

    def __init__(self, letra, s):
        self.pescoco, self.osso, self.queixo = (letra + n for n in ("_Neck", "_Head", "_Jaw"))
        self.s = s
        self.o = Vector((s * LADO_CABECA, -1.26, 1.96 if s > 0 else 1.78)) if TIGRE else Vector((0, -1.30, 1.84))
        self.giro = s * VIRA_CABECA if TIGRE else 0.0
        self.r = Euler((0, 0, math.radians(self.giro))).to_matrix()
        self.t = 1.12 if TIGRE else 1.0

    def p(self, x, y, z):
        return self.o + self.r @ (Vector((x, y, z)) * self.t)

    def v(self, x, y, z):
        return self.r @ Vector((x, y, z))

    def esculpir(self, c, q):
        t = self.t
        ovo = lambda b, osso, p, r, giro=(0, 0, 0), **k: b.ovo(osso, self.p(*p), [i * t for i in r], (giro[0], giro[1], giro[2] + self.giro), **k)
        cone = lambda b, osso, a, d, ra, rb, k=0.08, **o: b.cone(osso, self.p(*a), self.p(*d), ra * t, rb * t, k, **o)
        base = (self.s * 0.17, -0.66, 1.60) if TIGRE else (0, -0.72, 1.58)
        c.cone(self.pescoco, base, self.p(0, 0.06, -0.06), 0.33 * G ** 0.5, 0.235 * t, 0.16)
        ovo(c, self.osso, (0, -0.10, 0.02), (0.26, 0.30, 0.245), k=0.08)
        cone(c, self.osso, (0, -0.25, 0.07), (0, -0.50, -0.02), 0.14, 0.095)
        ovo(c, self.osso, (0, -0.60, -0.04), (0.062, 0.055, 0.045), k=0.03)
        for x in (-1, 1):
            ovo(c, self.osso, (x * 0.075, -0.49, -0.11), (0.112, 0.145, 0.098), k=0.05)
            ovo(c, self.osso, (x * 0.18, -0.17, -0.08), (0.125, 0.19, 0.155))
            cone(c, self.osso, (x * 0.065, -0.37, 0.115), (x * 0.215, -0.20, 0.185), 0.04, 0.06, 0.05)
            ovo(c, self.osso, (x * 0.165, -0.345, 0.055), (0.07, 0.075, 0.045), k=0.03, tira=True)
            ovo(c, self.osso, (x * 0.20, 0.0, 0.27), (0.10 if TIGRE else 0.085, 0.05, 0.135 if TIGRE else 0.12), (-12, x * 22, 0), k=0.05)
            if not TIGRE:
                cone(c, self.osso, (x * 0.20, 0.01, 0.30), (x * 0.245, 0.03, 0.47), 0.075, 0.012, 0.05)
            ovo(c, self.osso, (x * 0.205, -0.055, 0.285), (0.065, 0.045, 0.10), (-12, x * 22, 0), k=0.02, tira=True)
        cone(q, self.queixo, (0, -0.10, -0.17), (0, -0.48, -0.235), 0.125, 0.07, 0.05)

    def pecas(self, m):
        t = self.t * U
        P = lambda *a: self.p(*a) * U
        cab, jaw = {self.osso: 1.0}, {self.queixo: 1.0}
        for x in (-1, 1):
            # Olho puxado, sob a testa.
            m.tubo([P(x * 0.095, -0.405, 0.022), P(x * 0.155, -0.372, 0.058), P(x * 0.235, -0.285, 0.098)], [(0, 0), (0.040 * t, 0.025 * t), (0, 0)], 0, cab, self.v(0, 0, 1), lados=6, mat=1)
            m.mecha(P(x * 0.085, -0.56, -0.15), self.v(0, -0.12, -1), (0.27 if TIGRE else 0.20) * t, 0.034 * t, DENTE, cab, 0.0, grossura=1.0)
            m.mecha(P(x * 0.06, -0.50, -0.20), self.v(0, -0.25, 1), 0.11 * t, 0.024 * t, DENTE, jaw, 0.0, grossura=1.0)
            # Suíças, só na borda do rosto.
            for y, z, tam in ((-0.02, -0.16, 0.30), (-0.08, -0.26, 0.26)):
                m.mecha(P(x * 0.24, y, z), self.v(x * 0.45, 0.55, -0.55), tam * t * (1.25 if TIGRE else 0.8), 0.10 * t, PELO2 if TIGRE else PELO, cab, 0.0, lateral=self.v(0, 0.7, 0.7), grossura=0.35)


CABECAS = [Cabeca("b", 1), Cabeca("c", -1)] if TIGRE else [Cabeca("b", 0)]


def esculpir():
    c, q = Barro(), Barro()
    c.ovo("b_Spine03", (0, -0.48, 1.42), (0.34 * G, 0.60, 0.45 * G ** 0.6), k=0.2)
    c.ovo("b_Spine02", (0, 0.25, 1.42), (0.28 * G, 0.72, 0.33 * G ** 0.6), k=0.22)
    c.ovo("b_Spine01", (0, 0.92, 1.45), (0.31 * G, 0.50, 0.37 * G ** 0.6), k=0.2)
    c.cone("b_Spine02", (0, -0.55, 1.68), (0, 0.95, 1.67), 0.16 * G, 0.15 * G, 0.15)
    if TIGRE:
        c.ovo("b_Spine03", (0, -0.66, 1.56), (0.54, 0.36, 0.40), k=0.2)
    c.cone({"b_LeftUpperArm": 0.6, "b_Spine03": 0.4}, (0.13, -0.60, 1.90), (0.25, -0.70, 1.34), 0.085 * G, 0.20 * G, 0.12, espelho=True)
    c.cone("b_LeftUpperArm", (0.25, -0.70, 1.34), (0.26, -0.50, 0.88), 0.205 * G, 0.135 * G, 0.1, espelho=True)
    c.cone("b_LeftForeArm", (0.26, -0.50, 0.88), (0.26, -0.60, 0.30), 0.135 * G, 0.085 * G, 0.07, espelho=True)
    c.cone("b_LeftHand01", (0.26, -0.60, 0.30), (0.26, -0.69, 0.10), 0.088 * G, 0.09 * G, 0.06, espelho=True)
    c.cone({"b_LeftLeg01": 0.75, "b_Spine01": 0.25}, (0.19, 1.02, 1.42), (0.26, 0.84, 0.98), 0.33 * G ** 0.7, 0.185 * G, 0.12, larg=0.72, espelho=True)
    c.cone("b_LeftLeg02", (0.26, 0.83, 0.97), (0.25, 1.28, 0.54), 0.165 * G, 0.085 * G, 0.08, espelho=True)
    c.cone("b_LeftFoot01", (0.25, 1.28, 0.54), (0.25, 1.17, 0.13), 0.082 * G, 0.076 * G, 0.06, espelho=True)
    for osso, x, y, t in (("b_LeftHand02", 0.26, -0.78, 1.0), ("b_LeftFoot02", 0.25, 1.06, 0.92)):
        c.ovo(osso, (x, y, 0.08), (0.118 * t * G, 0.18 * t, 0.08), k=0.05, espelho=True)
        for d, r in ((-0.078, 0.0), (-0.027, -0.035), (0.027, -0.035), (0.078, 0.0)):
            c.ovo(osso, (x + d * G * t, y - 0.155 * t + r, 0.055), (0.036 * G * t, 0.06, 0.048), k=0.02, espelho=True)
    cauda = [Vector(LUGARES[f"b_Tail0{k}"]) for k in range(1, 5)] + [Vector((0, 3.72, 1.62))]
    for k in range(4):
        c.cone(f"b_Tail0{k + 1}", cauda[k] - Vector((0, 0.12 if k == 0 else 0, 0)), cauda[k + 1], (0.095 - 0.012 * k) * G ** 0.5, (0.083 - 0.012 * k) * G ** 0.5, 0.05)
    for cab in CABECAS:
        cab.esculpir(c, q)
    return c, q


def garras(m):
    for s in (-1, 1):
        for osso, x, y, t in (("Hand02", 0.26, -0.78, 1.0), ("Foot02", 0.25, 1.06, 0.92)):
            for d, r in ((-0.078, 0.0), (-0.027, -0.035), (0.027, -0.035), (0.078, 0.0)):
                b = Vector((s * (x + d * G * t), y - 0.19 * t + r, 0.065)) * U
                m.mecha(b, (0, -1, -0.35), 0.10 * U, 0.018 * U, GARRA, {("b_Left" if s > 0 else "b_Right") + osso: 1.0}, 0.0, lateral=(1, 0, 0), grossura=1.2)


def lamina(m, pts, larg, peso, lateral):
    """Foice chata de dois tons: dorso escuro e fio claro, colados."""
    pts = [Vector(p) * U for p in pts]
    n = len(pts) - 1
    perfil = lambda k: larg * U * (0.62 + 0.6 * math.sin(math.pi * min(k / n * 1.25, 1))) * (1 - (k / n) ** 3)
    raio = [(perfil(k), 0.022 * U) if k < n else (0, 0) for k in range(n + 1)]
    m.tubo(pts, raio, ACO, peso, lateral, lados=4)
    lat = Vector(lateral).normalized()
    m.tubo([p + lat * perfil(k) * 0.62 for k, p in enumerate(pts)], [(r * 0.5, g * 0.7) for r, g in raio], FIO, peso, lateral, lados=4)


def pecas_da_pantera(m, achar, peso):
    L = lambda s: "Left" if s > 0 else "Right"
    for s in (-1, 1):
        # Lâminas: antebraço, ombro e ponta da cauda.
        fa = {f"b_{L(s)}ForeArm": 1.0}
        lamina(m, [(s * 0.34, -0.52, 0.52), (s * 0.40, -0.34, 0.70), (s * 0.45, -0.10, 0.90), (s * 0.47, 0.16, 1.18), (s * 0.45, 0.34, 1.52)], 0.10, fa, (0, 0.75, -0.65))
        om = {f"b_{L(s)}UpperArm": 0.6, "b_Spine03": 0.4}
        lamina(m, [(s * 0.20, -0.66, 1.78), (s * 0.34, -0.52, 2.00), (s * 0.44, -0.26, 2.20), (s * 0.48, 0.10, 2.32)], 0.085, om, (0, 0.4, -0.9))
        lamina(m, [(s * 0.13, -0.52, 1.84), (s * 0.20, -0.34, 1.99), (s * 0.25, -0.10, 2.09), (s * 0.27, 0.14, 2.13)], 0.06, om, (0, 0.3, -0.95))
    lamina(m, [(0, 3.62, 1.56), (0, 3.92, 1.74), (0, 4.10, 2.04), (0, 4.06, 2.40), (0, 3.88, 2.68)], 0.11, {"b_Tail04": 1.0}, (0, 0.9, -0.4))

    def marca(pontos, larg, s, eixo=0):
        """Risco aceso pousado na pele: cada ponto é procurado de fora para dentro."""
        pts = []
        for a, b in pontos:
            de, ate = (Vector((s * 3, a, b)), Vector((0, a, b))) if eixo == 0 else (Vector((s * a, b, 5)), Vector((s * a, b, 1.4)))
            p, n = achar(de * U, ate * U)
            if p:
                pts.append(p + n * 0.006 * U)
        if len(pts) < 3:
            return
        n = len(pts) - 1
        m.tubo(pts, [(larg * U * math.sin(math.pi * (0.08 + 0.84 * k / n)), 0.012 * U) if 0 < k < n else (0, 0) for k in range(n + 1)], 0, peso,
               lateral=[(pts[min(k + 1, n)] - pts[max(k - 1, 0)]).cross(Vector((s, 0, 0) if eixo == 0 else (0, 0, 1))) for k in range(n + 1)], lados=4, mat=2)
    for s in (-1, 1):
        for k, (y, z, tam) in enumerate(((-0.30, 1.66, 0.50), (0.02, 1.64, 0.44), (0.32, 1.62, 0.38))):  # garras no flanco
            marca([(y + tam * 0.9 * t, z - tam * (t + 0.35 * t * (1 - t))) for t in np.linspace(0, 1, 7)], 0.036, s)
        marca([(-0.66 + 0.21 * math.cos(a), 1.40 + 0.25 * math.sin(a)) for a in np.linspace(-0.6, 3.9, 11)], 0.034, s)  # laço no ombro
        marca([(-0.66 + 0.09 * math.cos(a), 1.41 + 0.11 * math.sin(a)) for a in np.linspace(3.4, 7.6, 8)], 0.028, s)
        marca([(0.78 + 0.30 * t, 1.66 - 0.62 * t + 0.12 * math.sin(t * 6)) for t in np.linspace(0, 1, 8)], 0.038, s)  # coxa
        marca([(1.10 + 0.14 * t, 1.58 - 0.46 * t + 0.08 * math.sin(t * 6)) for t in np.linspace(0, 1, 7)], 0.030, s)
        marca([(-0.60 - 0.03 * t, 0.84 - 0.44 * t) for t in np.linspace(0, 1, 5)], 0.026, s)  # antebraço
        marca([(-1.44 + 0.34 * t, 1.80 - 0.10 * t - 0.12 * t * t) for t in np.linspace(0, 1, 6)], 0.022, s)  # lágrima
        marca([(0.04 + 0.05 * t, -1.66 + 0.42 * t) for t in np.linspace(0, 1, 6)], 0.022, s, 1)  # testa


def pecas_do_tigre(m, achar, peso):
    sorte = np.random.default_rng(3)
    # Juba curta: só na nuca das duas cabeças e no babado do peito.
    for c in CABECAS:
        for k in range(7):
            a = math.radians(-105 + 35 * k)
            p = c.p(math.sin(a) * 0.24, 0.16, math.cos(a) * 0.24 - 0.04) * U
            m.mecha(p, c.v(math.sin(a) * 0.55, 0.9, math.cos(a) * 0.55), sorte.uniform(0.30, 0.40) * U, 0.12 * U, PELO if k % 2 else PELO2, {c.pescoco: 1.0}, 0.1, grossura=0.4)
    for x, z, tam in ((-0.24, 1.36, 0.34), (0.24, 1.36, 0.34), (0.0, 1.44, 0.44), (-0.12, 1.22, 0.32), (0.12, 1.22, 0.32)):
        p, n = achar(Vector((x, -3, z)) * U, Vector((x, 0, z)) * U)
        if p:
            m.mecha(p, (x * 0.6, -0.15, -1), tam * U, 0.14 * U, PELO2, peso(p), 0.0, lateral=(1, 0, 0), grossura=0.4, pele=n)


def pintar(t):
    P, N = t.P / U, t.N
    n1, n2, n3 = ruido(P * 1.6, 1), ruido(P * 4.5, 2), ruido(np.stack([P[:, 0] * 9, P[:, 1] * 2.2, P[:, 2] * 9], 1), 3)
    pal = [("ffffff", "ffffff")] * 8
    pal[ACO] = ("23252e", "4a4f5e"); pal[FIO] = ("9aa4b8", "f4f8ff"); pal[DENTE] = ("b7a684", "fffaf0"); pal[GARRA] = ("2a2328", "d8cdb8"); pal[CARNE] = ("5a2a34", "a05a62")
    # Coordenadas da cabeça mais próxima, para pintar o rosto.
    rosto = []
    for c in CABECAS:
        r = np.array(c.r)
        rosto.append((P - np.array(c.o)) @ r / c.t)
    f = rosto[0] if len(rosto) == 1 else np.where((P[:, 0] > 0)[:, None], rosto[0], rosto[1])
    cab = (f[:, 1] < 0.12) & (np.abs(f[:, 0]) < 0.42) & (f[:, 2] > -0.36) & (P[:, 1] < -0.98)
    ax = np.abs(f[:, 0])
    olho = np.sqrt((ax - 0.16) ** 2 + (f[:, 2] - 0.055) ** 2 * 1.6)
    if not TIGRE:
        # Preto liso: o brilho é desenhado em placas, como verniz, e nunca em fiapo.
        c = rgb("191820") * np.ones((len(P), 1))
        luz = N[:, 2] * 0.75 + np.abs(N[:, 0]) * 0.18 - N[:, 1] * 0.12 + (n1 - 0.5) * 0.35
        c[luz > 0.50] = rgb("2a2935"); c[luz > 0.74] = rgb("454356")
        c[(N[:, 2] < -0.35)] = rgb("100f16")
        c[cab & (olho < 0.10)] = rgb("08070b")
        c[cab & (f[:, 1] < -0.585) & (f[:, 2] > -0.085)] = rgb("4a3038")
        c[cab & (ax > 0.13) & (f[:, 2] > 0.20) & (N[:, 1] < -0.35)] = rgb("3a2530")
        pal[PELO] = ("121118", "343242"); pal[PELO2] = pal[PELO]
        return c, pal
    laranja, escuro, claro, preto = rgb("c4602a"), rgb("94401f"), rgb("ead9bd"), rgb("1f1719")
    c = laranja * np.ones((len(P), 1))
    c[(P[:, 2] > 1.72 + (n2 - 0.5) * 0.2) & ~cab] = escuro
    barriga = (P[:, 2] < 1.14 + (n3 - 0.5) * 0.26) & (np.abs(P[:, 0]) < 0.34) | (N[:, 2] < -0.55)
    interno = (N[:, 0] * np.sign(P[:, 0]) < -0.45) & (P[:, 2] < 1.15)
    c[(barriga | interno) & ~cab] = claro
    c[(P[:, 1] < -0.72) & (P[:, 2] < 1.52 + (n3 - 0.5) * 0.3) & (P[:, 2] > 0.95) & (np.abs(P[:, 0]) < 0.40)] = claro
    c[(P[:, 2] < 0.20 + (n2 - 0.5) * 0.12)] = claro
    # Listras: anéis tortos em torno do corpo, que afinam e se partem na barriga.
    onda = P[:, 1] * 3.4 + 0.9 * (n1 - 0.5) * 2 + np.abs(P[:, 0]) * 1.1 + 0.25 * np.sin(P[:, 2] * 5)
    fase = np.abs(np.mod(onda, 1) - 0.5)
    fina = 0.17 * np.clip((P[:, 2] - 0.92) / 0.5, 0.25, 1) * (0.55 + 0.9 * n2)
    perna = (P[:, 2] < 1.02) & (P[:, 1] < 1.5)
    fp = np.abs(np.mod(P[:, 2] * 4.6 + 0.7 * (n1 - 0.5) + P[:, 1] * 0.8, 1) - 0.5)
    risca = np.where(perna, (fp < 0.13 * (0.5 + n2)) & (N[:, 0] * np.sign(P[:, 0]) > -0.1) & (P[:, 2] > 0.24), fase < fina)
    cauda = P[:, 1] > 1.55
    risca = np.where(cauda, np.mod(P[:, 1] * 3.1, 1) < 0.38, risca)
    c[risca & ~cab] = preto
    c[P[:, 1] > 3.42] = preto
    # Rosto: máscara clara, testa riscada, nariz rosado.
    c[cab] = laranja
    c[cab & (f[:, 2] < -0.05 + (n3 - 0.5) * 0.10) & ((ax > 0.07) | (f[:, 1] < -0.42))] = claro
    c[cab & (np.hypot(ax - 0.13, f[:, 2] - 0.155) < 0.058)] = claro
    testa = cab & (f[:, 2] > 0.14) & (f[:, 1] < 0.02)
    c[testa & (np.mod(f[:, 2] * 11 - ax * 9 + 0.3, 1) < 0.36) & (ax < 0.17)] = preto
    lado = cab & (ax > 0.165) & (f[:, 1] > -0.36) & (f[:, 2] < 0.18)
    c[lado & (np.mod(f[:, 1] * 7.5 + f[:, 2] * 3.0, 1) < 0.34 + 0.1 * (n2 - 0.5))] = preto
    c[cab & (olho < 0.085)] = preto
    c[cab & (f[:, 1] < -0.60) & (f[:, 2] > -0.085) & (ax < 0.075)] = rgb("8f474f")
    # A da direita tem o olho cortado por uma cicatriz.
    risco = cab & (P[:, 0] < 0) & (np.abs(f[:, 0] + 0.17 + (f[:, 2] - 0.05) * 0.35) < 0.022) & (f[:, 2] > -0.16) & (f[:, 2] < 0.24) & (f[:, 1] < -0.1)
    c[cab & (ax < 0.014) & (f[:, 1] < -0.5) & (f[:, 2] < -0.08)] = preto
    bigode = cab & (f[:, 1] < -0.42) & (f[:, 2] < -0.07) & (f[:, 2] > -0.17) & (np.mod(f[:, 1] * 22, 1) < 0.34) & (np.mod(f[:, 2] * 24, 1) < 0.4) & (ax > 0.1)
    c[bigode] = preto; c[risco] = rgb("e3a08c")
    orelha = cab & (f[:, 2] > 0.215) & (ax > 0.09)
    c[orelha] = preto; c[orelha & (N[:, 1] < -0.3)] = rgb("c98a7a")
    pal[PELO] = ("7e371b", "cf6f31"); pal[PELO2] = ("bfa888", "f2e6cc")
    return c, pal


def animar(esq):
    husky, rep, acoes = ler_husky(ORIGEM)
    T = lambda nome, *r: transferir(esq, husky, rep, acoes[nome], *r)
    esq.clipes[CORRER] = T("Gallop", 0, 13, 0.52, True, 1.35, 6.0)
    esq.clipes[ANDAR] = T("Walk", 0, 25, 1.05, True, 1.1, 8.0)
    esq.clipes[DOR] = T("Idle_HitReact_Left", 0, 16, 0.5, False)
    esq.clipes[MORTE] = T("Death", 0, 25, 0.95, False)
    u = U
    guarda = {"alto": -0.10 * u, "inclinar": 2.0, "pescoco": 12.0, "cabeca": -8.0, "boca": 4.0, "abre": 0.8, "cauda": 8.0,
              "pescoco2": 8.0, "cabeca2": -4.0, "boca2": 8.0}

    def rondar(c, t):
        a = math.tau * t / 2.8
        c["alto"] += 0.02 * u * math.sin(a); c["lombo"] += 1.6 * math.sin(a); c["abanar"] += 20 * math.sin(a + 0.5); c["cauda"] += 8 * math.sin(2 * a)
        c["cabeca"] += 2 * math.sin(a - 0.6); c["virar"] += 8 * math.sin(a)
        # As duas não olham para o mesmo lugar ao mesmo tempo.
        c["cabeca2"] += 4 * math.sin(a + 2.0); c["virar2"] += 10 * math.sin(a + 2.3); c["boca2"] += 10 * max(math.sin(a + 1.0), 0)
        return c
    esq.clipes[IDLE] = clipe(esq, [(0, guarda)], 2.8, rondar)

    def tremer(c, t):
        k = suave(t / 0.3)
        c["abanar"] += 26 * math.sin(t * 9) * k; c["lombo"] += 1.0 * k * math.sin(t * 24); c["boca"] += 3 * k * math.sin(t * 38); c["boca2"] += 3 * k * math.sin(t * 33)
        return c
    bote = {"frente": -0.30 * u, "alto": -0.34 * u, "inclinar": 9.0, "lombo": -12.0, "pescoco": 6.0, "cabeca": -14.0, "boca": 24.0, "cauda": 34.0, "abre": 2.2,
            "pescoco2": 2.0, "cabeca2": -10.0, "boca2": 26.0}
    if not TIGRE:
        # Aviso: agachada, com a mão direita já armada no alto.
        arma = {**bote, "maoR": (-0.10 * u, 0.18 * u, 0.52 * u), "torcer": -10.0}
        esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.22, arma), (1.5, arma)], 1.5, tremer)
        esq.clipes[GOLPE] = clipe(esq, [
            (0.0, arma), (0.13, {"frente": 0.10 * u, "alto": 0.10 * u, "inclinar": -18.0, "lombo": 4.0, "pescoco": 18.0, "maoR": (-0.35 * u, 0.55 * u, 1.10 * u)}),
            (CONTATO, {"frente": 0.55 * u, "alto": -0.06 * u, "inclinar": -4.0, "lombo": 0.0, "pescoco": 16.0, "cabeca": -10.0, "torcer": 12.0, "boca": 30.0, "maos": (0, 0.45 * u, 0), "maoR": (0.55 * u, 0.75 * u, 0.42 * u), "pes": (0, 0.18 * u, 0)}),
            (0.40, {"maoR": (0.62 * u, 0.10 * u, 0.10 * u)}), (0.62, {"frente": 0.25 * u, "maos": (0, 0.2 * u, 0), "maoR": (0.1 * u, 0.0, 0.04 * u), "torcer": 0.0}), (1.0, {**NEUTRA, **guarda})], 1.0)
    else:
        # A da esquerda morde primeiro; a da direita arma enquanto ela volta, e morde depois.
        arma = {**bote, "pescoco": -16.0, "cabeca": -4.0, "boca": 38.0, "virar": -6.0, "pescoco2": 20.0, "cabeca2": -18.0, "boca2": 10.0, "virar2": -14.0}
        arma2 = {"frente": 0.10 * u, "alto": -0.20 * u, "inclinar": 2.0, "lombo": -4.0, "pescoco": 24.0, "cabeca": -16.0, "boca": 6.0, "virar": 16.0, "torcer": 0.0,
                 "pescoco2": -22.0, "cabeca2": -2.0, "boca2": 42.0, "virar2": 8.0, "torcer2": 0.0, "maos": (0, 0.25 * u, 0), "pes": (0, 0.1 * u, 0), "cauda": 20.0, "abre": 1.6}
        esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.25, arma), (1.5, arma)], 1.5, tremer)
        morde = {"frente": 0.60 * u, "alto": -0.10 * u, "inclinar": 2.0, "lombo": 2.0, "maos": (0, 0.55 * u, 0), "pes": (0, 0.2 * u, 0)}
        esq.clipes[GOLPE] = clipe(esq, [(0.0, arma), (0.14, {"frente": 0.20 * u, "pescoco": -8.0, "cabeca": -12.0, "boca": 50.0}),
            (CONTATO - 0.03, {**morde, "pescoco": 34.0, "cabeca": -22.0, "boca": 44.0, "virar": -20.0}), (CONTATO + 0.03, {"boca": 0.0, "torcer": 16.0}), (0.42, {"torcer": -12.0, "boca": 4.0}), (0.75, arma2)], 0.75)
        esq.clipes["Mordida2"] = clipe(esq, [(0.0, {**NEUTRA, **arma2}), (0.14, {"frente": 0.30 * u, "pescoco2": -12.0, "cabeca2": -12.0, "boca2": 52.0}),
            (CONTATO - 0.03, {**morde, "frente": 0.75 * u, "pescoco2": 34.0, "cabeca2": -22.0, "boca2": 44.0, "virar2": 20.0}), (CONTATO + 0.03, {"boca2": 0.0, "torcer2": -16.0}), (0.42, {"torcer2": 12.0}), (0.95, {**NEUTRA, **guarda})], 0.95)
    # Salto: encolhe, voa esticada, cai sobre as mãos. O jogo leva o corpo; aqui só a forma dele.
    esq.clipes["Salto"] = clipe(esq, [(0, bote),
        (0.12, {"frente": 0.1 * u, "alto": 0.10 * u, "inclinar": -24.0, "lombo": 8.0, "pescoco": 24.0, "cabeca": -18.0, "boca": 44.0, "cauda": -10.0, "maos": (0, 0.9 * u, 0.9 * u), "pes": (0, -0.35 * u, 0.0),
                "pescoco2": 24.0, "cabeca2": -18.0, "boca2": 44.0}),
        (0.30, {"alto": 0.20 * u, "inclinar": -4.0, "lombo": 0.0, "maos": (0.1 * u, 1.05 * u, 0.75 * u), "pes": (0, -0.75 * u, 0.55 * u)}),
        (0.46, {"alto": 0.10 * u, "inclinar": 16.0, "pescoco": 4.0, "maos": (0.05 * u, 0.80 * u, 0.20 * u), "pes": (0, -0.35 * u, 0.70 * u), "pescoco2": 4.0}),
        (0.56, {**bote, "frente": 0.20 * u, "alto": -0.30 * u, "maos": (0, 0.35 * u, 0), "pes": (0, 0.25 * u, 0), "cauda": 30.0}),
        (0.95, {**NEUTRA, **guarda})], 0.95)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["virar"] += 20 * math.sin(a); c["torcer"] += 20 * math.cos(a); c["inclinar"] += 2 * math.sin(2 * a)
        c["virar2"] -= 22 * math.sin(a + 0.6); c["torcer2"] += 18 * math.cos(a + 1.5)
        return c
    esq.clipes[TONTO] = clipe(esq, [(0, {"alto": -0.24 * u, "inclinar": 6.0, "pescoco": 24.0, "cabeca": 0.0, "boca": 20.0, "cauda": -20.0, "abre": 3.0, "pescoco2": 28.0, "boca2": 14.0})], 1.2, bambo)
    if TIGRE:
        for nome in (CORRER, ANDAR, DOR, MORTE):  # a segunda repete a primeira com atraso, espelhada
            poses = esq.clipes[nome]; n = len(poses) - 1
            atraso = 4
            for k, p in enumerate(poses):
                outra = poses[(k - atraso) % n] if nome in (CORRER, ANDAR) else poses[max(k - atraso, 0)]
                for a, b in (("c_Neck", "b_Neck"), ("c_Head", "b_Head"), ("c_Jaw", "b_Jaw")):
                    pai_b, pai_c = esq.pais[esq.i[b]], esq.pais[esq.i[a]]
                    local = outra.g[pai_b].inverted() @ outra.g[esq.i[b]]
                    base = esq.repouso[pai_c].inverted() @ esq.repouso[esq.i[a]]
                    r = local.to_quaternion()
                    r.y, r.z = -r.y, -r.z  # espelho em X
                    p.g[esq.i[a]] = p.g[pai_c] @ (Matrix.Translation(base.to_translation()) @ r.to_matrix().to_4x4())
        # Deitado de lado, uma cabeça entraria no chão e a outra ficaria no ar: os pescoços cedem até pousar.
        poses = esq.clipes[MORTE]
        for k, p in enumerate(poses):
            chao = p.em("b_Spine03").z - 0.46 * u
            for pescoco, cabeca in (("b_Neck", "b_Head"), ("c_Neck", "c_Head")):
                for _ in range(40):
                    alto = (p.em(cabeca).z - chao) / u
                    vai = 1 if alto < 0.30 else -1 if alto > 0.60 + 1.2 * (1 - k / (len(poses) - 1)) else 0
                    if not vai:
                        break
                    d = p.em(cabeca) - p.em(pescoco)
                    p.girar(pescoco, d.cross(Vector((0, 0, 1))), 3.0 * vai)
    passada(esq, QUAL)


bpy.ops.wm.read_factory_settings(use_empty=True)
esq = esqueleto_de_patas(LUGARES, U, OUTROS)
m = Malha()
corpo, queixo = esculpir()
por_na_malha(m, *corpo.pele(0.024, 5200 if TIGRE else 4300, lambda v: np.where(v[:, 1] < -1.15, 1.0, np.where(v[:, 2] < 0.25, 0.75, 0.2)), mistura=0.06), U)
ate = por_na_malha(m, *queixo.pele(0.022, 420 if TIGRE else 220), U)
m.uv = desdobrar(m, ate)
tela = Tela(m, m.uv, ate)
cores, paleta = pintar(tela)
achar, peso = raio_no_corpo(m), m.pesos_de(len(m.v))
for cab in CABECAS:
    cab.pecas(m)
garras(m)
(pecas_do_tigre if TIGRE else pecas_da_pantera)(m, achar, peso)
animar(esq)
assentar(esq, m, ate)
exportar(QUAL, esq, m, tela.fechar(cores, paleta, QUAL + "_tex", SAIDA), SAIDA, "ffd21f", None if TIGRE else "ff2440")
