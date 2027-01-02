"""Serpente Azul, esculpida aqui (escultura.py). Os clipes só mexem no pescoço, na cabeça e no capelo; o corpo
atrás da origem fica reto e é o jogo que o arrasta e ondula (atores/corpo_serpente.gd). Metros, frente em -Y.

blender ... --python serpente.py -- <pasta dos modelos baixados> <pasta de saída> serpente"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comum import *
from escultura import *

SAIDA = argumentos()[1]
PRESA, LINGUA, CRISTA, BOCA = range(1, 5)
PASSO = 0.27      # entre ossos do pescoço
PESCOCO = 6
ANEL = 0.27       # entre ossos do corpo; o mesmo de corpo_serpente.gd
CORPO = 15
COMPRIDO = ANEL * CORPO
CAB = -PASSO * PESCOCO  # y da nuca


def raio(y):
    """y negativo é o pescoço, positivo o corpo."""
    if y < 0:
        return float(np.interp(y, [CAB, CAB * 0.6, CAB * 0.3, 0], [0.095, 0.105, 0.135, 0.170]))
    t = y / COMPRIDO
    return float(np.interp(t, [0, 0.22, 0.5, 0.75, 0.92, 1.0], [0.170, 0.205, 0.185, 0.115, 0.045, 0.012]))


alto = lambda y: raio(y) * 0.92
R = {"raiz": (None, (0, 0, 0))}
for k in range(PESCOCO):
    R[f"pescoco{k}"] = (f"pescoco{k - 1}" if k else "raiz", (0, -PASSO * k, alto(-PASSO * k)))
ZC = alto(CAB)
R["cabeca"] = (f"pescoco{PESCOCO - 1}", (0, CAB, ZC)); R["queixo"] = ("cabeca", (0, CAB - 0.02, ZC - 0.03)); R["lingua"] = ("queixo", (0, CAB - 0.20, ZC - 0.035))
for L, s in (("L", 1), ("R", -1)):
    R[f"capelo_{L}"] = ("pescoco4", (s * 0.05, CAB + PASSO * 1.25, alto(CAB + PASSO * 1.25)))
for k in range(CORPO):
    R[f"corpo{k}"] = ("raiz", (0, ANEL * (k + 0.5), alto(ANEL * (k + 0.5))))
CADEIA = [(R[n][1][1], n) for n in [f"pescoco{k}" for k in range(PESCOCO)][::-1]]
CENTROS = sorted([(-PASSO * (k + 0.5), f"pescoco{k}") for k in range(PESCOCO)] + [(ANEL * (k + 0.5), f"corpo{k}") for k in range(CORPO)])


def peso_em(y):
    for (a, na), (b, nb) in zip(CENTROS, CENTROS[1:]):
        if y <= a:
            return {na: 1.0}
        if y <= b:
            t = (y - a) / (b - a)
            return {na: 1 - t, nb: t}
    return {CENTROS[-1][1]: 1.0}


def esculpir_cabeca():
    c, q = Barro(), Barro()
    V = lambda x, y, z: (x, CAB + y, ZC + z)
    c.ovo("cabeca", V(0, -0.07, 0.02), (0.135, 0.17, 0.095), k=0.05)
    c.cone("cabeca", V(0, -0.12, 0.02), V(0, -0.38, 0.0), 0.095, 0.060, 0.05, larg=1.25)
    c.ovo("cabeca", V(0.10, 0.0, -0.005), (0.070, 0.12, 0.070), k=0.05, espelho=True)
    c.cone("cabeca", V(0.045, -0.24, 0.075), V(0.125, -0.06, 0.110), 0.022, 0.034, 0.03, espelho=True)
    c.ovo("cabeca", V(0.118, -0.175, 0.058), (0.030, 0.050, 0.026), k=0.015, espelho=True, tira=True)
    c.ovo("cabeca", V(0.035, -0.425, 0.030), (0.012, 0.018, 0.010), k=0.01, espelho=True, tira=True)
    for s, t in ((0.085, 0.16), (0.135, 0.12)):
        c.cone("cabeca", V(s, -0.02, 0.07), V(s * 1.5, 0.08 + t, 0.10 + t * 0.35), 0.026, 0.004, 0.02, espelho=True)
    c.cone("cabeca", V(0, 0, 0), V(0, 0.12, 0), 0.085, 0.085, 0.03)
    q.cone("queixo", V(0, -0.04, -0.055), V(0, -0.36, -0.050), 0.075, 0.042, 0.03, larg=1.2)
    return c, q


def capelo(m):
    """Duas abas finas, costeladas, que abrem dos lados do pescoço."""
    for L, s in (("L", 1), ("R", -1)):
        nn, mm = 9, 4
        for lado in (1, -1):
            base = len(m.v)
            for i in range(nn):
                t = i / (nn - 1); y = CAB + 0.10 + t * PASSO * 2.6; z = alto(y)
                aba = 0.40 * math.sin(math.pi * min(t * 1.25 + 0.02, 1)) ** 0.8 * (1 - 0.35 * t) + 0.05
                for j in range(mm):
                    u = j / (mm - 1)
                    p = np.array((s * (0.05 + u * aba), y - 0.05 * u * (1 - t), z + 0.012 * lado * (1 - u) + 0.07 * u * u - 0.02))
                    m.v.append(p)
                    w = peso_em(y); m.pesos.append({**{n: x * (1 - u) * 0.9 for n, x in w.items()}, f"capelo_{L}": 0.1 + 0.9 * u})
            for i in range(nn - 1):
                for j in range(mm - 1):
                    f = [base + i * mm + j, base + i * mm + j + 1, base + (i + 1) * mm + j + 1, base + (i + 1) * mm + j]
                    m._face(f if s * lado > 0 else f[::-1], [(0, 0)] * 4, 0)


def pecas(m):
    cab, q = {"cabeca": 1.0}, {"queixo": 1.0}
    V = lambda x, y, z: Vector((x, CAB + y, ZC + z))
    for s in (1, -1):
        m.tubo([V(s * 0.072, -0.235, 0.040), V(s * 0.112, -0.190, 0.062), V(s * 0.132, -0.125, 0.082)], [(0, 0), (0.024, 0.014), (0, 0)], 0, cab, (0, 0, 1), lados=6, mat=1)
        m.tubo([V(s * 0.045, -0.370, -0.015), V(s * 0.050, -0.395, -0.075), V(s * 0.046, -0.365, -0.150)], [(0.016, 0.016), (0.012, 0.012), (0, 0)], PRESA, cab, lados=5)
        m.mecha(V(s * 0.065, -0.27, -0.03), (0, 0, -1), 0.05, 0.010, PRESA, cab, 0.0, grossura=1.0)
        m.mecha(V(s * 0.035, -0.365, -0.04), (0, -0.2, 1), 0.06, 0.009, PRESA, q, 0.0, grossura=1.0)
        # Marca acesa do capelo: um olho falso em cada aba, visto por trás e pela frente.
        for lado in (1, -1):
            o = Vector((s * 0.225, CAB + 0.34, alto(CAB + 0.34) + 0.030 + lado * 0.012))
            pts = [o + Vector((0.062 * math.cos(a) * s, 0.095 * math.sin(a), 0.010 * math.cos(a))) for a in np.linspace(0.3, 5.9, 12)]
            m.tubo(pts, [(0.016 * math.sin(math.pi * (0.1 + 0.8 * k / 11)), 0.004) if 0 < k < 11 else (0, 0) for k in range(12)], 0, {f"capelo_{'L' if s > 0 else 'R'}": 1.0}, lateral=[(pts[min(k + 1, 11)] - pts[max(k - 1, 0)]).cross(Vector((0, 0, 1))) for k in range(12)], lados=4, mat=2)
    m.tubo([V(0, -0.20, -0.030), V(0, -0.36, -0.032), V(0, -0.44, -0.036)], [(0.012, 0.005), (0.010, 0.004), (0.008, 0.003)], LINGUA, {"lingua": 1.0}, lados=4)
    for s in (1, -1):
        m.tubo([V(0, -0.43, -0.036), V(s * 0.02, -0.50, -0.030), V(s * 0.045, -0.56, -0.018)], [(0.006, 0.003), (0.005, 0.003), (0, 0)], LINGUA, {"lingua": 1.0}, lados=4)
    m.tubo([V(0, -0.03, -0.022), V(0, -0.20, -0.026), V(0, -0.37, -0.022)], [(0.07, 0.012), (0.075, 0.012), (0.03, 0.01)], BOCA, cab, lados=6)
    # Crista de espinhos moles na espinha, maior no pescoço e na metade do corpo.
    y = CAB + 0.16
    while y < COMPRIDO * 0.93:
        t = (y - CAB) / (COMPRIDO - CAB)
        tam = 0.17 * (0.65 + 0.5 * math.sin(t * math.pi)) * (1 - 0.5 * t)
        m.mecha((0, y, alto(y) + raio(y) * 0.86), (0, 0.85, 1.0), tam, 0.055 * (1 - 0.4 * t), CRISTA, peso_em(y), 0.0, lateral=(0, 1, 0), grossura=0.22)
        y += 0.115


def pintar(t):
    P, N = t.P, t.N
    zc = np.array([alto(y) for y in np.clip(P[:, 1], CAB, COMPRIDO)])
    a = np.arctan2(P[:, 0], P[:, 2] - zc)  # 0 no dorso, pi no ventre
    n1 = ruido(P * 5, 1)
    fundo, azul, claro, ciano, creme = rgb("152a5c"), rgb("2456a8"), rgb("3f86d6"), rgb("7fe0f0"), rgb("e9e2c4")
    c = azul * np.ones((len(P), 1))
    # Escamas: losangos com a ponta escura; e sela de losangos grandes no dorso.
    u, v = P[:, 1] * 26, a * 6.5
    du, dv = np.abs(np.mod(u + v, 2) - 1), np.abs(np.mod(u - v, 2) - 1)
    escama = np.minimum(du, dv)
    c[np.abs(a) > 1.25] = claro
    c[escama < 0.14] = c[escama < 0.14] * 0.66
    w = np.abs(np.mod(P[:, 1] / 0.42, 1) - 0.5) * 2 + np.abs(a) / 1.15
    c[w < 1.0] = fundo; c[(w < 1.0) & (w > 0.80)] = ciano
    c[(w < 0.42)] = rgb("2f6cc4"); c[(w < 1.0) & (escama < 0.10) & ((w < 0.80))] = rgb("0e1c40")
    ventre = np.abs(a) + (n1 - 0.5) * 0.12 > 2.05
    c[ventre] = creme; c[ventre & (np.mod(P[:, 1] / 0.065, 1) < 0.20)] = rgb("a99f86")
    c[(np.abs(np.abs(a) - 2.0) < 0.07)] = rgb("1b3570")
    # Capelo: frente creme com costelas, costas azuis com borda ciano.
    aba = (np.abs(P[:, 0]) > 0.13) & (P[:, 1] > CAB + 0.08) & (P[:, 1] < CAB + PASSO * 2.8)
    c[aba] = fundo; c[aba & (np.mod(P[:, 1] / 0.075, 1) < 0.25)] = azul
    c[aba & (N[:, 2] < 0)] = rgb("d9cfa8"); c[aba & (N[:, 2] < 0) & (np.mod(P[:, 1] / 0.075, 1) < 0.25)] = rgb("b08a5a")
    c[aba & (np.abs(P[:, 0]) > 0.405)] = ciano
    # Cabeça.
    x, y, z = np.abs(P[:, 0]), P[:, 1] - CAB, P[:, 2] - ZC
    cab = y < 0.05
    c[cab] = azul; c[cab & (N[:, 2] > 0.45)] = fundo
    c[cab & (N[:, 2] > 0.45) & (np.abs(x - 0.045 - 0.10 * np.clip(-y - 0.05, 0, 1) * 0.2) < 0.012)] = ciano
    c[cab & (z < -0.018)] = creme; c[cab & (np.abs(z + 0.012) < 0.010)] = rgb("0e1c40")
    c[cab & (np.hypot((y + 0.18) * 0.7, (z - 0.06) * 1.2) < 0.045) & (x > 0.05)] = rgb("0a1230")
    c[cab & (x > 0.07) & (np.abs(z - 0.02 - (y + 0.15) * 0.15) < 0.012) & (y > -0.16)] = ciano
    c[cab & (y > 0.0) & (z > 0.06) & (x > 0.08)] = ciano
    dentro = (y < -0.05) & (z > -0.07) & (((N[:, 2] < -0.4) & (z < 0.0)) | ((N[:, 2] > 0.4) & (z < -0.005)))
    c[dentro] = rgb("b04a62")
    pal = [("ffffff", "ffffff")] * 5
    pal[PRESA] = ("d8c9a0", "fffdf2"); pal[LINGUA] = ("7c1830", "e0486a"); pal[CRISTA] = ("1f4f9c", "8ff0f4"); pal[BOCA] = ("b04a62", "d8788a")
    return c, pal


NEUTRA = {**{f"p{k}": 0.0 for k in range(PESCOCO)}, "cabeca": 0.0, "vira": 0.0, "torce": 0.0, "onda": 0.0, "fase": 0.0, "boca": 0.0, "capelo": 0.0, "lingua": -0.26, "avanca": 0.0}


def pose(esq, c):
    """`p0`..`p5`: graus de cada osso do pescoço, negativo ergue. `onda`: o pescoço serpenteia de lado. `capelo`: 0 fechado, 1 aberto."""
    p = esq.pose(); X, Z = (1, 0, 0), (0, 0, 1)
    for k in range(PESCOCO):
        p.girar(f"pescoco{k}", X, c[f"p{k}"]); p.girar(f"pescoco{k}", Z, c["vira"] / PESCOCO + c["onda"] * math.sin(c["fase"] - k * 1.0))
    p.mover("pescoco0", (0, -c["avanca"], 0))
    p.girar("cabeca", X, c["cabeca"]); p.girar("cabeca", Z, -c["onda"] * 0.8 * math.sin(c["fase"] - 5.0)); p.girar("cabeca", (0, 1, 0), c["torce"])
    p.girar("queixo", X, c["boca"]); p.mover("lingua", p.g[p.esq.i["queixo"]].to_3x3() @ Vector((0, -c["lingua"], 0)))
    eixo = p.g[p.esq.i["pescoco4"]].to_3x3() @ Vector((0, 1, 0))
    for L, s in (("L", 1), ("R", -1)):
        p.girar(f"capelo_{L}", eixo, s * 45 * (1 - c["capelo"]))
        i = p.esq.i[f"capelo_{L}"]  # fechado, encolhe rente ao pescoço
        p.g[i] = p.g[i] @ Matrix.Diagonal((0.12 + 0.88 * c["capelo"], 1, 1, 1))
    return p


def clipe(esq, chaves, duracao, tremor=None):
    chaves = [(t, {**(NEUTRA if k == 0 else {}), **c}) for k, (t, c) in enumerate(chaves)]
    saida = []
    for k in range(round(duracao * QPS) + 1):
        c = dict(entre_chaves(chaves, k / QPS))
        saida.append(pose(esq, tremor(c, k / QPS) if tremor else c))
    return saida


def angulos(*g):
    return {f"p{k}": float(x) for k, x in enumerate(g)}


def animar(esq):
    def lamber(c, t, quando):
        for q in quando:
            u = (t - q) / 0.30
            if 0 < u < 1:
                c["lingua"] = -0.26 + 0.28 * math.sin(math.pi * u) ** 0.6; c["cabeca"] += 2.5 * math.sin(u * 25); c["boca"] += 4
    guarda = {**angulos(-54, -36, 0, 8, 18, 30), "cabeca": 32.0, "capelo": 0.45}

    def balancar(c, t):
        a = math.tau * t / 3.0
        c["vira"] += 14 * math.sin(a); c["p1"] += 4 * math.sin(2 * a); c["p3"] -= 4 * math.sin(2 * a); c["torce"] += 4 * math.sin(a + 1)
        lamber(c, t, (0.5, 0.85, 2.1)); return c
    esq.clipes[IDLE] = clipe(esq, [(0, guarda)], 3.0, balancar)

    def deslizar(T, forca):
        def f(c, t):
            c["fase"] = -math.tau * t / T; c["onda"] = forca
            lamber(c, t, (T * 0.3,)); return c
        return f
    esq.clipes[CORRER] = clipe(esq, [(0, {**angulos(-22, -16, 4, 14, 12, 6), "cabeca": 2.0})], 0.9, deslizar(0.9, 13.0))
    arma = {**angulos(-70, -36, 2, 8, 14, 36), "cabeca": 42.0, "capelo": 1.0, "boca": 20.0, "avanca": -0.10}

    def chiar(c, t):
        k = suave(t / 0.25)
        c["vira"] += 3 * k * math.sin(t * 7); c["capelo"] -= 0.05 * k * (1 + math.sin(t * 40)); c["boca"] += 3 * k * math.sin(t * 31); lamber(c, t, (0.35, 0.8, 1.15)); return c
    esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.22, arma), (1.5, arma)], 1.5, chiar)
    esq.clipes[GOLPE] = clipe(esq, [(0, arma), (0.14, {**angulos(-76, -44, -4, 6, 16, 34), "cabeca": 24.0, "boca": 58.0, "avanca": -0.18}),
        (CONTATO - 0.03, {**angulos(-34, -8, 6, 14, 12, 4), "cabeca": -6.0, "boca": 66.0, "avanca": 0.30, "capelo": 0.6}), (CONTATO + 0.03, {"boca": 6.0, "avanca": 0.34}), (0.40, {"torce": 14.0}), (0.62, {**angulos(-46, -24, 0, 24, 26, 14), "torce": 0.0, "avanca": 0.05}), (0.95, {**NEUTRA, **guarda})], 0.95)
    esq.clipes[DOR] = clipe(esq, [(0, guarda), (0.08, {**angulos(-64, -46, -26, 26, 40, 30), "vira": 34.0, "torce": 20.0, "boca": 34.0, "capelo": 0.1}), (0.22, {"vira": -16.0}), (0.5, {**NEUTRA, **guarda})], 0.5)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["vira"] += 46 * math.sin(a); c["torce"] += 24 * math.cos(a); c["p2"] += 10 * math.sin(2 * a); return c
    esq.clipes[TONTO] = clipe(esq, [(0, {**angulos(-40, -26, 14, 34, 30, 22), "cabeca": 8.0, "capelo": 0.15, "boca": 26.0, "lingua": -0.02})], 1.2, bambo)
    chao = {**angulos(0, 2, 0, -1, 0, 0), "cabeca": 0.0, "vira": 62.0, "torce": 46.0, "boca": 30.0, "capelo": 0.25, "lingua": -0.03}
    esq.clipes[MORTE] = clipe(esq, [(0, guarda), (0.20, {**angulos(-80, -50, -24, 20, 20, 10), "cabeca": -30.0, "boca": 60.0, "capelo": 1.0}), (0.62, {**chao, **angulos(-4, 4, 2, 0, -2, -2)}), (0.72, {**angulos(-6, -3, 3, 4, 2, 0)}), (0.86, chao), (1.1, chao)], 1.1)
    # Engolir: bote no chão, cabeça para o alto, e dois trancos garganta abaixo.
    pega = {**angulos(-30, 8, 22, 20, 8, -4), "cabeca": -4.0, "boca": 64.0, "avanca": 0.12}
    ergue = {**angulos(-62, -30, -6, 6, 4, -4), "cabeca": -22.0}
    esq.clipes["Engolir"] = clipe(esq, [(0, guarda), (0.20, {**guarda, "boca": 50.0}), (0.36, pega), (0.46, {"boca": 34.0}), (0.80, {**ergue, "boca": 52.0, "avanca": 0.0}), (0.95, {"boca": 30.0, "p5": 6.0}), (1.08, {"boca": 44.0, "p5": -8.0}), (1.25, {"boca": 8.0, "p5": 4.0}), (1.6, {**NEUTRA, **guarda})], 1.6)


bpy.ops.wm.read_factory_settings(use_empty=True)
nomes = list(R)
esq = Esqueleto(nomes, [nomes.index(R[n][0]) if R[n][0] else None for n in nomes], [Matrix.Translation(R[n][1]) for n in nomes])
esq.escalam = ("capelo_L", "capelo_R")
m = Malha()
ys = list(np.linspace(CAB, 0, 15)) + list(np.linspace(0, COMPRIDO, 40))[1:]
m.tubo([(0, y, alto(y)) for y in ys[:-1]] + [(0, COMPRIDO + 0.1, 0.02)], [(raio(y), raio(y) * 0.94) for y in ys[:-1]] + [(0, 0)], 0, lambda p: peso_em(p.y), lateral=(1, 0, 0), lados=12)
cab, q = esculpir_cabeca()
por_na_malha(m, *cab.pele(0.0095, 1500, lambda v: np.where(v[:, 1] < CAB - 0.05, 1.0, 0.4)), 1.0)
por_na_malha(m, *q.pele(0.0095, 220), 1.0)
capelo(m)
ate = len(m.f)
m.uv = desdobrar(m, ate)
tela = Tela(m, m.uv, ate)
cores, paleta = pintar(tela)
pecas(m)
animar(esq)
assentar(esq, m, ate)
exportar("serpente", esq, m, tela.fechar(cores, paleta, "serpente_tex", SAIDA), SAIDA, "ffc21f", "5ff0ff")
