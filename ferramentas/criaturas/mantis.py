"""Mimic Mantis, esculpida aqui (escultura.py): louva-a-deus de placas duras que se fecha em flor. As pétalas da
nuca e as folhas das costas têm osso próprio: abertas são a planta, deitadas são a couraça.
As pernas pisam por cinemática inversa; tudo é animado aqui. Medidas em metros, com a frente em -Y.

blender ... --python mantis.py -- <pasta dos modelos baixados> <pasta de saída> mantis"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comum import *
from escultura import *

SAIDA = argumentos()[1]
FOLHA, FOLHA2, PETALA, LAMINA, FIO, ESPINHO, TERRA = range(1, 8)
ANTENA = ESPINHO

R = {"raiz": (None, (0, 0.20, 0.86)), "abdomen": ("raiz", (0, 0.34, 0.86)), "abdomen2": ("abdomen", (0, 0.72, 0.84)),
     "torax": ("raiz", (0, 0.12, 0.90)), "cabeca": ("torax", (0, -0.40, 1.50))}
for s, L in ((1, "L"), (-1, "R")):
    R[f"ombro_{L}"] = ("torax", (s * 0.11, -0.30, 1.30))
    R[f"braco_{L}"] = (f"ombro_{L}", (s * 0.26, -0.44, 0.98))
    R[f"foice_{L}"] = (f"braco_{L}", (s * 0.28, -0.80, 1.34))
    for q, y, jo, pe in (("F", 0.06, (0.54, -0.20, 1.06), (0.66, -0.44, 0.0)), ("T", 0.30, (0.50, 0.66, 1.10), (0.66, 0.98, 0.0))):
        R[f"coxa{q}_{L}"] = ("raiz", (s * 0.10, y, 0.84)); R[f"perna{q}_{L}"] = (f"coxa{q}_{L}", (s * jo[0], jo[1], jo[2])); R[f"pe{q}_{L}"] = (f"perna{q}_{L}", (s * pe[0], pe[1], 0.02))
PETALAS = 7
for k in range(PETALAS):
    a = math.radians(-120 + 240 * k / (PETALAS - 1))
    R[f"petala{k}"] = ("torax", (0.10 * math.sin(a), -0.27 + 0.05 * math.cos(a), 1.36 + 0.05 * math.cos(a)))
FOLHAS = (("torax", 0.10, 0.02, 1.02, 1), ("torax", -0.10, 0.02, 1.02, -1), ("raiz", 0.10, 0.20, 0.96, 1), ("raiz", -0.10, 0.20, 0.96, -1), ("raiz", 0.05, 0.28, 0.98, 1), ("raiz", -0.05, 0.28, 0.98, -1))
for k, (pai, x, y, z, s) in enumerate(FOLHAS):
    R[f"folha{k}"] = (pai, (x, y, z))
TIP = {"L": (0.27, -0.78, 0.66), "R": (-0.27, -0.78, 0.66)}


def dir_petala(k):
    a = math.radians(-120 + 240 * k / (PETALAS - 1))
    return Vector((0.62 * math.sin(a), 0.62, 0.20 + 0.30 * math.cos(a))).normalized()


def dir_folha(k):
    s = FOLHAS[k][4]
    return Vector(((0.50, 0.34, 0.16)[k // 2] * s, 1.0, (0.02, 0.10, 0.20)[k // 2])).normalized()


def esculpir():
    c = Barro()
    V = lambda a, b, t: tuple(np.array(a) * (1 - t) + np.array(b) * t)
    # Tórax comprido: escudo com quilha e espinhos na borda.
    a, b = (0, 0.16, 0.88), (0, -0.34, 1.42)
    c.cone("torax", a, b, 0.105, 0.085, 0.03, larg=1.1)
    c.cone("torax", V(a, b, 0.52), (0, -0.37, 1.46), 0.12, 0.115, 0.03, larg=1.45)
    c.cone("torax", (0, 0.10, 1.02), (0, -0.28, 1.53), 0.03, 0.035, 0.03)
    for t in (0.45, 0.62, 0.80):
        p = np.array(V(a, b, t)) + (0.155, 0.02, 0.04)
        c.cone("torax", p, p + (0.085, 0.02, 0.05), 0.030, 0.004, 0.02, espelho=True)
    c.ovo("raiz", (0, 0.20, 0.88), (0.13, 0.20, 0.12), k=0.04)
    # Abdômen em anéis que se cobrem, cada um com a borda saltada.
    for k in range(6):
        t = k / 5
        o = Vector((0, 0.36 + 0.60 * t, 0.84 - 0.05 * math.sin(t * 2.6) + 0.05 * t * t)); r = 0.155 + 0.05 * math.sin(math.pi * min(t * 1.1 + 0.15, 1)) - 0.07 * t * t
        c.cone("abdomen" if k < 3 else "abdomen2", o, o + Vector((0, 0.13, 0.01)), r * 0.84, r, 0.012, larg=1.12)
    c.cone("abdomen2", (0, 1.06, 0.88), (0, 1.26, 1.00), 0.085, 0.012, 0.02)
    # Cabeça triangular, olhos saltados, mandíbulas.
    c.cone("cabeca", (0, -0.36, 1.46), (0, -0.42, 1.55), 0.045, 0.05, 0.03)
    c.ovo("cabeca", (0, -0.45, 1.58), (0.115, 0.075, 0.065), k=0.03)
    c.cone("cabeca", (0, -0.47, 1.56), (0, -0.56, 1.42), 0.065, 0.030, 0.03, larg=1.2)
    c.ovo("cabeca", (0.120, -0.465, 1.605), (0.055, 0.060, 0.072), (0, 24, 0), k=0.015, espelho=True)
    c.cone("cabeca", (0.02, -0.57, 1.43), (0.008, -0.585, 1.375), 0.016, 0.004, 0.01, espelho=True)
    c.cone("cabeca", (0, -0.43, 1.63), (0, -0.40, 1.72), 0.03, 0.006, 0.02)
    # Braços raptores: coxa, e o fêmur grosso que guarda a foice.
    c.cone("ombro_L", (0.10, -0.30, 1.30), (0.26, -0.44, 0.98), 0.045, 0.055, 0.02, espelho=True)
    c.cone("braco_L", (0.26, -0.44, 0.98), (0.275, -0.64, 1.19), 0.062, 0.088, 0.02, larg=0.7, espelho=True)
    c.cone("braco_L", (0.275, -0.64, 1.19), (0.28, -0.80, 1.34), 0.088, 0.045, 0.02, larg=0.7, espelho=True)
    for t in (0.25, 0.45, 0.65, 0.85):
        p = np.array(V((0.26, -0.44, 0.98), (0.28, -0.80, 1.34), t)) + (0, -0.045, -0.045)
        c.cone("braco_L", p, p + (0, -0.060, -0.065), 0.020, 0.003, 0.01, espelho=True)
    for q in "FT":
        o, j, p = R[f"coxa{q}_L"][1], R[f"perna{q}_L"][1], R[f"pe{q}_L"][1]
        c.cone(f"coxa{q}_L", o, V(o, j, 0.55), 0.045, 0.050, 0.02, espelho=True); c.cone(f"coxa{q}_L", V(o, j, 0.5), j, 0.050, 0.026, 0.02, espelho=True)
        c.ovo(f"coxa{q}_L", j, (0.036, 0.036, 0.036), k=0.01, espelho=True)
        c.cone(f"perna{q}_L", j, V(j, p, 0.9), 0.028, 0.015, 0.01, espelho=True)
        c.cone(f"pe{q}_L", V(j, p, 0.88), (p[0] + 0.02, p[1] + (-0.09 if q == "F" else 0.06), 0.014), 0.018, 0.012, 0.01, espelho=True)
    return c


def lamina_de_folha(m, osso, origem, d, tam, larg, cor, arco, lados=4, cima=(0, 0, 1)):
    """Folha ou pétala: chapa em bico, com nervura, que se curva para `cima`."""
    o = Vector(origem); d = Vector(d).normalized(); lat = d.cross(Vector(cima)).normalized(); up = lat.cross(d)
    n = 6
    pts = [o + d * tam * (k / n) + up * arco * tam * math.sin(math.pi * 0.9 * k / n) for k in range(n + 1)]
    perfil = lambda t: larg * (0.22 + 1.0 * math.sin(math.pi * min(t * 0.80 + 0.12, 1)) ** 1.2) * (1 - t ** 5)
    m.tubo(pts, [(perfil(k / n), 0.016) if k < n else (0, 0) for k in range(n + 1)], cor, {osso: 1.0}, lateral=lat, lados=6)
    m.tubo([p + up * 0.012 for p in pts], [(0.012, 0.012) if k < n else (0, 0) for k in range(n + 1)], ESPINHO if cor != PETALA else FIO, {osso: 1.0}, lateral=lat, lados=3)


def pecas(m):
    for s, L in ((1, "L"), (-1, "R")):
        # Foice: dorso escuro, fio claro serrilhado, dobrada contra o fêmur.
        o, t = Vector(R[f"foice_{L}"][1]), Vector(TIP[L])
        d = t - o; f = Vector((0, 0.13, 0))
        arco = [o, o + d * 0.18 - f * 0.62, o + d * 0.42 - f * 0.95, o + d * 0.68 - f * 0.62, o + d * 0.88 - f * 0.05, t + f * 0.55]
        lat = [(0, 1, 0.05)] * 6
        m.tubo(arco, [(0.040, 0.020), (0.058, 0.017), (0.058, 0.014), (0.044, 0.011), (0.024, 0.008), (0, 0)], LAMINA, {f"foice_{L}": 1.0}, lateral=lat, lados=6)
        m.tubo([p + Vector((0, r, 0)) for p, r in zip(arco, (0.030, 0.050, 0.050, 0.038, 0.020, 0))], [(0.016, 0.006), (0.022, 0.006), (0.022, 0.005), (0.018, 0.004), (0.012, 0.003), (0, 0)], FIO, {f"foice_{L}": 1.0}, lateral=lat, lados=4)
        for k in range(5):
            p = o + d * (0.16 + 0.15 * k) + Vector((0, 0.13 * (-0.55, -0.85, -0.85, -0.55, -0.15)[k] + 0.055, 0))
            m.mecha(p, (0, 1, -0.5), 0.065, 0.014, FIO, {f"foice_{L}": 1.0}, 0.0, lateral=(0, 0, 1), grossura=0.5)
        # Olho composto aceso e antena.
        m.tubo([Vector((s * 0.118, -0.500, 1.555)), Vector((s * 0.136, -0.522, 1.585)), Vector((s * 0.150, -0.515, 1.625)), Vector((s * 0.150, -0.485, 1.665))], [(0, 0), (0.026, 0.016), (0.026, 0.016), (0, 0)], 0, {"cabeca": 1.0}, lateral=(1, 0, 0), lados=6, mat=1)
        m.tubo([Vector((s * 0.035, -0.47, 1.63)), Vector((s * 0.10, -0.56, 1.80)), Vector((s * 0.20, -0.52, 1.97)), Vector((s * 0.30, -0.38, 2.06))], [(0.009, 0.009), (0.007, 0.007), (0.005, 0.005), (0, 0)], ANTENA, {"cabeca": 1.0}, lados=4)
        for q in "FT":  # folhinha na canela
            j, p = Vector(R[f"perna{q}_{L}"][1]), Vector(R[f"pe{q}_{L}"][1])
            lamina_de_folha(m, f"coxa{q}_{L}", Vector(R[f"coxa{q}_{L}"][1]).lerp(j, 0.45), (s * 0.5, 0.8 if q == "T" else 0.3, 0.55), 0.26, 0.055, FOLHA2, 0.12)
    for k in range(PETALAS):
        lamina_de_folha(m, f"petala{k}", R[f"petala{k}"][1], dir_petala(k), 0.56 - 0.05 * abs(k - 3) / 3, 0.140, PETALA, 0.10)
    for k in range(6):
        lamina_de_folha(m, f"folha{k}", R[f"folha{k}"][1], dir_folha(k), (0.86, 1.00, 0.92)[k // 2], (0.155, 0.17, 0.13)[k // 2], FOLHA if k // 2 != 1 else FOLHA2, 0.14)


def pintar(t):
    P, N = t.P, t.N
    n1, n2 = ruido(P * 7, 1), ruido(P * 22, 2)
    c = rgb("4f7a34") * np.ones((len(P), 1))
    c[N[:, 2] + (n1 - 0.5) * 0.5 > 0.45] = rgb("7ba544")
    c[N[:, 2] + (n1 - 0.5) * 0.3 < -0.35] = rgb("2f4a2a")
    c[n2 > 0.78] *= 0.78
    # Anéis do abdômen: cada placa termina em filete claro sobre sulco escuro.
    ab = (P[:, 1] > 0.34) & (np.abs(P[:, 0]) < 0.26) & (P[:, 2] > 0.6) & (P[:, 2] < 1.12)
    fase = np.mod((P[:, 1] - 0.36) / 0.12, 1)
    c[ab & (fase > 0.86)] = rgb("c9c25a"); c[ab & (fase < 0.13)] = rgb("22331f")
    barriga = ab & (N[:, 2] < -0.25); c[barriga] = rgb("a8a05c"); c[barriga & (fase < 0.18)] = rgb("5a5430")
    # Escudo: quilha clara, borda clara e manchas de olho falso.
    u = Vector((0, -0.50, 0.54)).normalized(); s_ = (P[:, 1] - 0.16) * u.y + (P[:, 2] - 0.88) * u.z
    tx = (P[:, 1] < 0.18) & (P[:, 1] > -0.42) & (np.abs(P[:, 0]) < 0.24) & (P[:, 2] > 0.84) & (P[:, 2] < 1.60) & (s_ > 0.05) & (s_ < 0.78)
    c[tx & (np.abs(P[:, 0]) < 0.018) & (N[:, 2] > 0)] = rgb("d6cf6a")
    c[tx & (np.abs(P[:, 0]) > 0.165)] = rgb("d6cf6a")
    c[tx & (np.abs(P[:, 0]) > 0.215)] = rgb("7c2f3e")
    o = np.hypot(np.abs(P[:, 0]) - 0.085, s_ - 0.52)
    costas = tx & (N[:, 1] > -0.1)
    c[costas & (o < 0.050)] = rgb("e8d98a"); c[costas & (o < 0.034)] = rgb("5c1d33"); c[costas & (o < 0.014)] = rgb("f0e6c0")
    # Cabeça: máscara clara, olhos escuros em volta do brilho.
    cab = (P[:, 2] > 1.36) & (P[:, 1] < -0.385) & (np.abs(P[:, 0]) < 0.20)
    c[cab & (N[:, 1] < -0.3)] = rgb("a5bd5a"); c[cab & (np.abs(P[:, 0]) > 0.088)] = rgb("3a1626")
    c[cab & (P[:, 2] < 1.43)] = rgb("3a2a1c")
    # Membros: juntas escuras, dentes do braço vermelhos.
    for L, s in (("L", 1), ("R", -1)):
        for q in "FT":
            j = np.array(R[f"perna{q}_{L}"][1]); d = np.linalg.norm(P - j, axis=1)
            c[d < 0.075] = rgb("c9c25a"); c[d < 0.045] = rgb("3a2a1c")
        a, b = np.array(R[f"braco_{L}"][1]), np.array(R[f"foice_{L}"][1])
        k = (P - a) @ (b - a) / ((b - a) @ (b - a)); dist = np.linalg.norm(P - a - np.clip(k, 0, 1)[:, None] * (b - a), axis=1)
        br = (k > 0.02) & (k < 1.02) & (dist < 0.17)
        baixo = (P - a) @ np.array((0, -0.7, -0.7))
        c[br & (baixo > 0.055)] = rgb("8c3348"); c[br & (baixo > 0.105)] = rgb("f0e2b8")
        c[br & (np.abs(np.mod(k * 4, 1) - 0.5) < 0.09) & (baixo < 0.02)] = rgb("d6cf6a")
    c[(P[:, 2] < 0.42) & (np.abs(P[:, 0]) > 0.3)] = rgb("5c4a2a"); c[(P[:, 2] < 0.10)] = rgb("32261a")
    pal = [("ffffff", "ffffff")] * 8
    pal[FOLHA] = ("2f5a2a", "86b548"); pal[FOLHA2] = ("3c6a2c", "a9b84a"); pal[PETALA] = ("a3275e", "ffd3e4"); pal[LAMINA] = ("2c3a22", "6e5a34"); pal[FIO] = ("d8c98a", "fff8dc"); pal[ESPINHO] = ("24391f", "c9c25a"); pal[TERRA] = ("3a2c1c", "6b5233")
    return c, pal


NEUTRA = {"sobe": 0.0, "frente": 0.0, "lado": 0.0, "corpo": 0.0, "torax": 0.0, "gira": 0.0, "cabeca": 0.0, "vira": 0.0, "tomba": 0.0, "abd": 0.0,
          "bl": (0, 0, 0), "br": (0, 0, 0), "abre": 0.0, "flor": 0.0, "folha": 0.0, "junta": 0.0, "raizes": 0.0, **{f"pe{q}{L}": (0, 0, 0) for q in "FT" for L in "LR"}}


def pose(esq, c):
    """`bl`/`br`: graus do ombro, do braço e da foice, negativo levanta. `flor`/`folha`: 0 deitadas, 1 abertas. `junta`: pés sob o corpo."""
    p = esq.pose(); X = (1, 0, 0)
    p.mover("raiz", (c["lado"], -c["frente"], c["sobe"])); p.girar("raiz", X, c["corpo"]); p.girar("raiz", (0, 1, 0), c["tomba"])
    p.girar("torax", X, c["torax"]); p.girar("torax", (0, 0, 1), c["gira"])
    p.girar("cabeca", X, c["cabeca"]); p.girar("cabeca", (0, 0, 1), c["vira"])
    p.girar("abdomen", X, c["abd"]); p.girar("abdomen2", X, c["abd"] * 0.7)
    for L, s, g in (("L", 1, c["bl"]), ("R", -1, c["br"])):
        p.girar(f"ombro_{L}", (0, 0, 1), s * c["abre"])
        for n, a in zip(("ombro", "braco", "foice"), g):
            p.girar(f"{n}_{L}", X, a)
        for q in "FT":
            r = Vector(R[f"pe{q}_{L}"][1]); alvo = r.lerp(Vector((s * 0.20, 0.12 + (r.y - 0.2) * 0.25, r.z)), c["junta"]) + Vector((c[f"pe{q}{L}"][0], -c[f"pe{q}{L}"][1], c[f"pe{q}{L}"][2]))
            alvo = alvo.lerp(Vector((s * 0.50, -0.30 if q == "F" else 0.72, r.z)), c["raizes"])  # disfarçada, as pernas correm rente ao chão
            p.ik(f"coxa{q}_{L}", f"perna{q}_{L}", f"pe{q}_{L}", alvo, (s * (0.6 + c["raizes"]), -0.15 if q == "F" else 0.3, 1.0 - 0.95 * c["raizes"]))
    for k in range(PETALAS):
        if c["flor"]:
            a = math.radians(360 * k / PETALAS)
            vai = Vector((math.sin(a), -0.35 - 0.50 * math.cos(a), 0.42 + 0.62 * math.cos(a))).normalized()
            p.quat(f"petala{k}", Quaternion().slerp(dir_petala(k).rotation_difference(vai), min(max(c["flor"], 0), 1)))
    for k in range(6):
        if c["folha"]:
            a = math.radians((40, -40, 105, -105, 160, -160)[k])
            vai = Vector((math.sin(a), -math.cos(a), (0.34, 0.34, 0.24, 0.24, 0.30, 0.30)[k])).normalized()
            p.quat(f"folha{k}", Quaternion().slerp(dir_folha(k).rotation_difference(vai), min(max(c["folha"], 0), 1)))
    return p


def clipe(esq, chaves, duracao, tremor=None):
    chaves = [(t, {**(NEUTRA if k == 0 else {}), **c}) for k, (t, c) in enumerate(chaves)]
    saida = []
    for k in range(round(duracao * QPS) + 1):
        c = dict(entre_chaves(chaves, k / QPS))
        saida.append(pose(esq, tremor(c, k / QPS) if tremor else c))
    return saida


def animar(esq):
    guarda = {"bl": (-12, -6, 4), "br": (-12, -6, 4), "cabeca": 6.0}

    def embalar(c, t):  # o balanço de louva-a-deus: o corpo vai de lado e a cabeça fica
        a = math.tau * t / 2.4
        c["lado"] += 0.07 * math.sin(a); c["tomba"] += 3 * math.sin(a); c["vira"] += 10 * math.sin(a + 0.8); c["sobe"] += 0.015 * math.sin(2 * a); c["abd"] += 3 * math.sin(a)
        c["bl"] = Vector(c["bl"]) + Vector((4 * math.sin(a), 0, 5 * math.sin(a + 1))); c["br"] = Vector(c["br"]) + Vector((4 * math.sin(a + 2), 0, 5 * math.sin(a + 3)))
        return c
    esq.clipes[IDLE] = clipe(esq, [(0, guarda)], 2.4, embalar)

    def andar(T, passo, alto):
        def f(c, t):
            for q, L, fase in (("F", "L", 0.0), ("T", "R", 0.08), ("F", "R", 0.5), ("T", "L", 0.58)):
                u = (t / T + fase) % 1.0
                y, z = (passo * (0.5 - u / 0.5), 0.0) if u < 0.5 else (passo * (-0.5 + suave((u - 0.5) / 0.5)), alto * math.sin(math.pi * (u - 0.5) / 0.5))
                c[f"pe{q}{L}"] = (0, y, z)
            a = math.tau * t / T
            c["sobe"] += 0.03 * math.sin(2 * a); c["tomba"] += 4 * math.sin(a); c["gira"] += 5 * math.sin(a); c["abd"] += 4 * math.sin(2 * a + 1); c["cabeca"] -= 2 * math.sin(2 * a)
            return c
        return f
    corre = {"sobe": -0.10, "corpo": 6.0, "torax": 20.0, "cabeca": -16.0, "abd": -4.0, "bl": (-26, -22, 0), "br": (-26, -22, 0)}
    esq.clipes[CORRER] = clipe(esq, [(0, corre)], 16 / 30, andar(16 / 30, 0.78, 0.22))
    esq.clipes[ANDAR] = clipe(esq, [(0, {**guarda, "torax": 6.0})], 1.0, andar(1.0, 0.56, 0.14))
    # Empina, abre as foices e as pétalas: o bicho dobra de tamanho antes do golpe.
    arma = {"sobe": 0.10, "frente": -0.18, "torax": -20.0, "cabeca": 22.0, "abd": -22.0, "abre": 16.0, "bl": (-62, -52, -88), "br": (-54, -44, -74), "flor": 0.75, "folha": 0.42}

    def vibrar(c, t):
        k = suave(t / 0.25); w = math.sin(t * 46) * k
        c["folha"] += 0.03 * w; c["flor"] += 0.03 * w; c["gira"] += 1.5 * math.sin(t * 9) * k
        return c
    esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.20, arma), (1.5, arma)], 1.5, vibrar)
    bate = {"sobe": -0.16, "frente": 0.34, "corpo": 6.0, "torax": 30.0, "cabeca": -24.0, "abd": -14.0, "abre": -4.0, "bl": (-44, 6, -62), "br": (-44, 6, -62), "flor": 0.2, "folha": 0.15}
    esq.clipes[GOLPE] = clipe(esq, [(0, arma), (0.12, {**arma, "bl": (-96, -66, -96), "br": (-90, -60, -90), "frente": 0.05}), (CONTATO, bate), (0.34, {"bl": (-30, 22, -46), "br": (-30, 22, -46)}), (0.58, {"bl": (-20, 0, 10), "br": (-20, 0, 10), "torax": 16.0, "frente": 0.16}), (0.95, {**NEUTRA, **guarda})], 0.95)
    esq.clipes[DOR] = clipe(esq, [(0, guarda), (0.07, {"frente": -0.14, "torax": -18.0, "cabeca": -20.0, "vira": 24.0, "tomba": 7.0, "bl": (-50, -30, -30), "br": (-20, -10, 10), "flor": 0.3}), (0.45, {**NEUTRA, **guarda})], 0.45)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["tomba"] += 9 * math.sin(a); c["lado"] += 0.08 * math.sin(a); c["gira"] += 14 * math.cos(a); c["vira"] += 30 * math.sin(a + 1); c["torax"] += 6 * math.sin(2 * a)
        return c
    esq.clipes[TONTO] = clipe(esq, [(0, {"sobe": -0.22, "torax": 26.0, "cabeca": 16.0, "bl": (18, 30, 20), "br": (10, 24, 30), "flor": 0.35, "folha": 0.3, "abd": 10.0})], 1.2, bambo)
    caida = {"sobe": -0.66, "frente": 0.05, "tomba": 24.0, "torax": 46.0, "cabeca": 24.0, "vira": 20.0, "abd": 8.0, "bl": (-30, -6, -40), "br": (-46, 16, -30), "abre": 20.0, "flor": 0.5, "folha": 0.75}
    enrola = {"junta": 0.45, "peFL": (0.10, 0.10, 0.16), "peTR": (-0.05, -0.1, 0.20), "peFR": (0, 0.10, 0.04)}
    esq.clipes[MORTE] = clipe(esq, [(0, guarda), (0.16, {"sobe": 0.08, "torax": -26.0, "cabeca": -24.0, "bl": (-80, -40, -80), "br": (-60, -50, -60), "flor": 0.9}), (0.55, caida), (0.64, {"sobe": -0.62}), (0.76, {**caida, **enrola, "sobe": -0.67}), (1.1, {**caida, **enrola, "sobe": -0.68, "junta": 0.6})], 1.1)
    # Planta: abdômen e pernas enterrados, o tórax é o talo, as foices fecham em botão no meio da flor.
    planta = {"sobe": -0.92, "frente": 0.0, "corpo": 0.0, "torax": -30.0, "cabeca": 60.0, "abd": -14.0, "bl": (26, -66, 50), "br": (26, -66, 50), "abre": -22.0, "flor": 1.0, "folha": 1.0, "raizes": 1.0, **{f"pe{q}{L}": (0, 0, -0.30) for q in "FT" for L in "LR"}}

    def brisa(c, t):
        a = math.tau * t / 4.0
        c["tomba"] += 2.2 * math.sin(a); c["folha"] += 0.03 * math.sin(a + 1); c["flor"] += 0.025 * math.sin(a * 2); c["torax"] += 1.5 * math.sin(a + 0.5)
        return c
    esq.clipes["Planta"] = clipe(esq, [(0, planta)], 4.0, brisa)
    esq.clipes["Desperta"] = clipe(esq, [(0, planta), (0.16, {"sobe": -0.97, "cabeca": 40.0}), (0.36, {**NEUTRA, **arma, "flor": 1.0, "folha": 0.8}), (0.60, arma)], 0.60)


bpy.ops.wm.read_factory_settings(use_empty=True)
nomes = list(R)
esq = Esqueleto(nomes, [nomes.index(R[n][0]) if R[n][0] else None for n in nomes], [Matrix.Translation(R[n][1]) for n in nomes])
m = Malha()
ate = por_na_malha(m, *esculpir().pele(0.0125, 4300, lambda v: np.where(v[:, 2] > 1.34, 1.0, np.where((np.abs(v[:, 0]) > 0.2) | (v[:, 1] < -0.4), 0.8, 0.3)), mistura=0.018), 1.0)
m.uv = desdobrar(m, ate)
tela = Tela(m, m.uv, ate)
cores, paleta = pintar(tela)
pecas(m)
animar(esq)
assentar(esq, m, ate, ("Planta", "Desperta"))
exportar("mantis", esq, m, tela.fechar(cores, paleta, "mantis_tex", SAIDA), SAIDA, "ff4fa0")
