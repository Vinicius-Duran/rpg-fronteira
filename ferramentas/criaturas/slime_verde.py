"""Slime Verde, esculpido aqui (escultura.py): um monte de gel que escorre, com o que já engoliu boiando dentro.
Sem olhos: o núcleo aceso é que encara. Material 0 é o entulho, 1 o núcleo, 2 o gel, que no jogo usa
mundo/aparencia/gel.gdshader. Anda, arma e golpeia por ossos que esticam o gel; o tremor fica no shader.

blender ... --python slime_verde.py -- <pasta dos modelos baixados> <pasta de saída> slime_verde"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comum import *
from escultura import *

SAIDA = argumentos()[1]
OSSO, FERRUGEM, LAMINA, MADEIRA, FOLHA, VEIA = range(1, 7)
LADOS = 8
RAIO = 0.56

repouso = {"raiz": (0, 0, 0), "topo": (0, 0.02, 0.74), "meio": (0, 0, 0.42), "nucleo": (0, -0.10, 0.46), "entulho": (0, 0.05, 0.30),
           "braco1": (0, -0.34, 0.42), "braco2": (0, -0.56, 0.34)}
for k in range(LADOS):
    a = math.tau * k / LADOS
    repouso[f"lado{k}"] = (math.sin(a) * RAIO, -math.cos(a) * RAIO, 0.14)
for k in range(6):  # segundo anel, no ombro: sem ele o gel murcha em forma de tigela
    a = math.tau * (k + 0.5) / 6
    repouso[f"alto{k}"] = (math.sin(a) * 0.46, -math.cos(a) * 0.44, 0.46)
PAIS = {n: None if n == "raiz" else "raiz" for n in repouso}


def esculpir():
    c = Barro()
    c.ovo("raiz", (0, 0, 0.26), (0.58, 0.56, 0.46), k=0.1)
    c.ovo("raiz", (0.06, 0.08, 0.60), (0.33, 0.32, 0.26), k=0.22)
    c.ovo("raiz", (-0.12, -0.10, 0.52), (0.28, 0.30, 0.26), k=0.2)
    c.ovo("raiz", (0, -0.40, 0.26), (0.34, 0.28, 0.25), k=0.15)
    sorte = np.random.default_rng(11)
    for k in range(13):  # babado que escorre pelo chão
        a = math.tau * (k + sorte.uniform(-0.3, 0.3)) / 13; r = sorte.uniform(0.54, 0.72)
        c.ovo("raiz", (math.sin(a) * r, -math.cos(a) * r, 0.03), (sorte.uniform(0.11, 0.2), sorte.uniform(0.11, 0.2), sorte.uniform(0.06, 0.11)), k=0.12)
    for k in range(10):  # escorridos no flanco
        a = math.tau * (k + sorte.uniform(-0.35, 0.35)) / 10; h = sorte.uniform(0.44, 0.66)
        d = np.array((math.sin(a), -math.cos(a), 0))
        r0 = 0.57 * math.sqrt(max(1 - ((h - 0.24) / 0.50) ** 2, 0.05))
        c.cone("raiz", d * r0 + (0, 0, h), d * 0.60 + (0, 0, h - sorte.uniform(0.2, 0.34)), 0.035, 0.062, 0.06)
    return c


def pesos_do_gel(v):
    """Cada ponto segue os ossos mais perto dele; o pé fica mais preso ao chão."""
    nomes = [n for n in repouso if n not in ("nucleo", "entulho")]
    p = np.array([repouso[n] for n in nomes])
    saida = []
    for q in v:
        d = np.linalg.norm(p - q, axis=1)
        w = np.exp(-(d / 0.24) ** 2)
        for i, n in enumerate(nomes):
            if n.startswith("braco"):
                w[i] *= 1.6 if q[1] < -0.2 else 0.0
            if n == "raiz":
                w[i] *= 0.25
        saida.append({n: float(x) for n, x in zip(nomes, w / w.sum()) if x / w.sum() > 0.03})
    return saida


def entulho(m):
    P = {"entulho": 1.0}
    # Caveira, encarando para fora e meio tombada.
    c = Barro()
    c.ovo("entulho", (0, 0, 0), (0.095, 0.115, 0.10), k=0.03)
    c.ovo("entulho", (0, -0.075, -0.075), (0.06, 0.055, 0.055), k=0.03)
    c.ovo("entulho", (0.04, -0.108, -0.012), (0.028, 0.035, 0.03), k=0.012, espelho=True, tira=True)
    c.cone("entulho", (0, -0.14, -0.04), (0, -0.11, -0.065), 0.006, 0.014, 0.008, tira=True)
    v, f, w = c.pele(0.009, 620)
    r = np.array(Euler((math.radians(-24), math.radians(12), math.radians(-52))).to_matrix())
    base = len(m.v)
    no_gel = lambda p: r @ np.array(p) * 1.75 + (-0.17, -0.27, 0.25)
    m.v += [no_gel(p) for p in v]; m.pesos += w
    for face in f:
        m._face([base + i for i in face], [m.casa(OSSO, 0.5, 0.2 + 0.7 * float(np.clip((v[i][2] + 0.1) / 0.2, 0, 1)) if not (v[i][1] < -0.06 and abs(abs(v[i][0]) - 0.04) < 0.028 and abs(v[i][2] + 0.012) < 0.03) else 0.0) for i in face], 0)
    # Órbitas, nariz e dentes em peças escuras: pintados, sumiam no verde do gel.
    fundo = lambda x, z, rx, rz, y0=-0.07, y1=-0.118: m.tubo([Vector(no_gel((x, y, z))) for y in (y0, y1)], [(rx * 1.75, rz * 1.75), (rx * 1.6, rz * 1.6)], VEIA, P, lateral=Vector(r @ np.array((1.0, 0, 0))), lados=7, fecha=True)
    for s in (-1, 1):
        fundo(s * 0.041, -0.008, 0.029, 0.032)
    fundo(0, -0.052, 0.012, 0.017, -0.08, -0.134)
    for k in range(4):
        fundo(-0.030 + 0.020 * k, -0.098, 0.0035, 0.020, -0.09, -0.136)
    for a, b, g in (((0.10, 0.18, 0.14), (0.36, 0.02, 0.22), 0.017), ((-0.30, 0.20, 0.16), (-0.08, 0.30, 0.34), 0.015), ((0.18, -0.34, 0.12), (0.34, -0.20, 0.10), 0.013)):
        a, b = Vector(a), Vector(b); d = (b - a)
        m.tubo([a, a + d * 0.1, a + d * 0.2, a + d * 0.8, a + d * 0.9, b], [(g * 1.3, g * 1.3), (g * 2.0, g * 1.5), (g, g), (g, g), (g * 2.0, g * 1.5), (g * 1.3, g * 1.3)], OSSO, P, lados=6, fecha=True)
    # Espada velha fincada de través: o punho sai pelo alto.
    a, d = Vector((0.06, 0.10, 0.16)), Vector((0.50, 0.22, 0.84)).normalized()
    lat = Vector((0.5, -0.9, 0.0))
    W = lambda p: {"entulho": 0.5, "topo": 0.5} if p.z > 0.5 else P
    m.tubo([a, a + d * 0.08, a + d * 0.52], [(0, 0), (0.032, 0.008), (0.036, 0.009)], LAMINA, W, lat, lados=4)
    g = a + d * 0.52; l = d.cross(lat.cross(d)).normalized()
    m.tubo([g - lat.normalized() * 0.11, g, g + lat.normalized() * 0.11], [(0.018, 0.018)] * 3, FERRUGEM, W, d, lados=4, fecha=True)
    m.tubo([g, g + d * 0.15], [(0.017, 0.017)] * 2, MADEIRA, W, lat, lados=6)
    m.tubo([g + d * 0.14, g + d * 0.165, g + d * 0.19], [(0.014, 0.014), (0.028, 0.028), (0.012, 0.012)], FERRUGEM, W, lat, lados=6, fecha=True)
    for p, d in (((0.30, 0.26, 0.36), (0.5, 0.4, 0.3)), ((-0.36, -0.02, 0.44), (-0.3, 0.7, 0.4)), ((0.16, -0.30, 0.52), (0.8, -0.1, 0.3))):
        m.mecha(p, d, 0.13, 0.038, FOLHA, P, 0.0, grossura=0.15)


def nucleo(m):
    o = Vector(repouso["nucleo"]); P = {"nucleo": 1.0}
    n = 7
    pts = [o + Vector((0, 0, 0.125 * -math.cos(math.pi * k / (n - 1)))) for k in range(n)]
    m.tubo(pts, [(0.120 * math.sin(math.pi * k / (n - 1)), 0.115 * math.sin(math.pi * k / (n - 1))) if 0 < k < n - 1 else (0, 0) for k in range(n)], 0, P, lados=10, mat=1)
    # Fenda escura: é por ela que se sabe para onde ele olha.
    m.tubo([o + Vector((0, -0.055, 0.118)), o + Vector((0, -0.106, 0.06)), o + Vector((0, -0.122, 0)), o + Vector((0, -0.106, -0.06)), o + Vector((0, -0.055, -0.118))],
           [(0, 0), (0.026, 0.014), (0.040, 0.016), (0.026, 0.014), (0, 0)], VEIA, P, lados=6)
    sorte = np.random.default_rng(4)
    for k in range(10):  # veias que saem dele e se perdem no gel
        d = Vector(sorte.normal(size=3)); d.y = abs(d.y) * 0.8; d.normalize()
        lado = d.orthogonal().normalized() * sorte.uniform(-0.07, 0.07)
        m.tubo([o + d * 0.113, o + d * 0.18 + lado, o + d * 0.27 - lado * 0.4, o + d * sorte.uniform(0.32, 0.42) + lado], [(0.014, 0.014), (0.012, 0.012), (0.008, 0.008), (0, 0)], VEIA, P, lados=4)


def pintar(t):
    P, N = t.P, t.N
    c = rgb("8fd44a") * np.ones((len(P), 1))
    n1, n2 = ruido(P * 3.0, 1), ruido(P * 8.0, 2)
    c[P[:, 2] + (n1 - 0.5) * 0.3 < 0.34] = rgb("6cc03a"); c[P[:, 2] + (n2 - 0.5) * 0.12 < 0.10] = rgb("3f8f35")
    c[n1 > 0.74] = rgb("c2f06a")
    sorte = np.random.default_rng(2)
    for _ in range(60):  # bolhas: anel claro e miolo escuro
        a, h = sorte.uniform(0, math.tau), sorte.uniform(0.1, 0.8)
        q = np.array((math.sin(a) * 0.55 * math.sqrt(max(1 - ((h - 0.25) / 0.6) ** 2, 0.02)), -math.cos(a) * 0.55 * math.sqrt(max(1 - ((h - 0.25) / 0.6) ** 2, 0.02)), h))
        d = np.linalg.norm(P - q - N * 0, axis=1); r = sorte.uniform(0.012, 0.032)
        perto = d.min() if len(d) else 1
        d = d - min(perto, 0.08)
        c[d < r] = rgb("e6ff9c"); c[d < r * 0.68] = rgb("7fce42")
    pal = [("ffffff", "ffffff")] * 7
    pal[VEIA] = ("1a0808", "5a1810"); pal[OSSO] = ("8a7a58", "fffbe8"); pal[FERRUGEM] = ("4a2a1c", "b06a3a"); pal[LAMINA] = ("5b5f66", "c9ced6"); pal[MADEIRA] = ("2f2018", "6b4630"); pal[FOLHA] = ("2b3a1a", "a8722e")
    return c, pal


CANAIS = {"topo": (0, 0, 0), "meio": (0, 0, 0), "nucleo": (0, 0, 0), "entulho": (0, 0, 0), "braco1": (0, 0, 0), "braco2": (0, 0, 0), "largo": 0.0, "frente": 0.0, "tras": 0.0, "gira": 0.0, "ombro": (0, 0, 0)}


def pose(esq, c):
    """Vetores em metros, com y para a frente. `largo` abre a saia; `frente` e `tras` empurram só uma borda."""
    p = esq.pose()
    for n in ("topo", "meio", "nucleo", "entulho", "braco1", "braco2"):
        v = Vector(c[n]); p.mover(n, (v.x, -v.y, v.z))
    for k in range(LADOS):
        d = Vector(repouso[f"lado{k}"]); d.z = 0; d.normalize()
        f = -d.y
        p.mover(f"lado{k}", d * c["largo"] + Vector((0, -(c["frente"] * max(f, 0) + c["tras"] * max(-f, 0)), 0)))
    for k in range(6):  # o ombro fica entre o meio e a saia; `ombro` soma (para fora, para a frente, para cima)
        d = Vector(repouso[f"alto{k}"]); d.z = 0; d.normalize()
        o, meio, topo = c["ombro"], Vector(c["meio"]), Vector(c["topo"])
        v = (meio + topo) * 0.5
        p.mover(f"alto{k}", d * (c["largo"] * 0.6 + o[0]) + Vector((v.x * 0.7, -(v.y * 0.7 + o[1]), v.z * 0.75 + o[2])))
    p.girar("entulho", (0, 0.3, 1), c["gira"])
    return p


def clipe(esq, chaves, duracao, tremor=None):
    chaves = [(t, {**(CANAIS if k == 0 else {}), **c}) for k, (t, c) in enumerate(chaves)]
    saida = []
    for k in range(round(duracao * QPS) + 1):
        c = dict(entre_chaves(chaves, k / QPS))
        saida.append(pose(esq, tremor(c, k / QPS) if tremor else c))
    return saida


def mais(c, n, v):
    c[n] = Vector(c[n]) + Vector(v)


def animar(esq):
    def boiar(c, t, dur=2.6):
        a = math.tau * t / dur
        mais(c, "topo", (0.03 * math.sin(a), 0.03 * math.cos(a), 0.045 * math.sin(a))); c["largo"] -= 0.03 * math.sin(a)
        mais(c, "nucleo", (0.05 * math.sin(a + 1), 0.0, 0.035 * math.sin(a * 2))); mais(c, "entulho", (0, 0, 0.02 * math.sin(a + 2))); c["gira"] += 9 * math.sin(a)
        return c
    esq.clipes[IDLE] = clipe(esq, [(0, {})], 2.6, boiar)
    # Rasteja como lesma: estica a borda da frente, e o resto escorrega atrás.
    a = {"frente": -0.04, "tras": 0.10, "topo": (0, -0.06, 0.06), "nucleo": (0, -0.04, 0.03), "braco1": (0, -0.02, 0.02)}
    b = {"frente": 0.34, "tras": 0.02, "topo": (0, 0.24, -0.20), "meio": (0, 0.10, -0.06), "nucleo": (0, 0.16, -0.10), "entulho": (0, 0.04, -0.03), "braco1": (0, 0.16, -0.06), "braco2": (0, 0.26, -0.08), "gira": 8.0}
    esq.clipes[CORRER] = clipe(esq, [(0, a), (0.40, b), (0.80, a)], 0.80)
    onda = {"topo": (0, -0.12, 0.52), "meio": (0, -0.06, 0.22), "nucleo": (0, 0.02, 0.44), "entulho": (0, -0.06, 0.10), "largo": -0.12, "braco1": (0, -0.10, 0.34), "braco2": (0, 0.02, 0.56), "frente": -0.10, "tras": 0.02, "gira": -14.0}

    def ferver(c, t):
        k = suave(t / 0.3)
        mais(c, "topo", (0.035 * k * math.sin(t * 17), 0, 0.03 * k * math.sin(t * 23))); c["largo"] += 0.02 * k * math.sin(t * 20)
        mais(c, "braco2", (0.04 * k * math.sin(t * 15), 0.03 * k * math.sin(t * 19), 0))
        return c
    esq.clipes[ARMAR] = clipe(esq, [(0, {}), (0.30, onda), (1.5, onda)], 1.5, ferver)
    # A onda quebra para a frente: o braço estica e bate, e o gel volta atrás dele.
    esq.clipes[GOLPE] = clipe(esq, [(0, onda), (0.12, {**onda, "topo": (0, 0.10, 0.58), "braco1": (0, 0.30, 0.55), "braco2": (0, 0.55, 0.80), "nucleo": (0, 0.16, 0.40)}),
        (CONTATO, {"topo": (0, 0.55, -0.14), "meio": (0, 0.24, -0.08), "nucleo": (0, 0.30, -0.08), "entulho": (0, 0.10, 0), "largo": 0.06, "frente": 0.40, "braco1": (0, 0.62, -0.10), "braco2": (0, 1.10, -0.16), "gira": 20.0}),
        (0.40, {"topo": (0, 0.44, -0.30), "braco1": (0, 0.58, -0.20), "braco2": (0, 1.02, -0.24), "largo": 0.14}),
        (0.72, {"topo": (0, 0.05, 0.12), "meio": (0, 0, 0.05), "largo": -0.05, "frente": 0.06, "braco1": (0, 0.10, 0), "braco2": (0, 0.20, 0), "nucleo": (0, 0, 0.05)}), (1.0, CANAIS)], 1.0)
    esq.clipes[DOR] = clipe(esq, [(0, {}), (0.07, {"topo": (0.06, -0.24, -0.16), "meio": (0, -0.14, 0), "braco1": (0, -0.20, 0), "braco2": (0, -0.22, 0), "largo": 0.10, "nucleo": (0.05, -0.16, 0)}), (0.22, {"topo": (-0.04, 0.10, 0.16), "largo": -0.07, "braco1": (0, 0.05, 0), "braco2": (0, 0.06, 0), "nucleo": (-0.03, 0.05, 0.06)}), (0.45, CANAIS)], 0.45)

    def bambo(c, t):
        a = math.tau * t / 1.2
        mais(c, "topo", (0.22 * math.sin(a), 0.16 * math.cos(a), 0)); mais(c, "meio", (0.10 * math.sin(a - 0.5), 0.07 * math.cos(a - 0.5), 0)); mais(c, "nucleo", (0.12 * math.sin(a - 0.8), 0.10 * math.cos(a - 0.8), 0)); c["gira"] += 30 * math.sin(a)
        return c
    esq.clipes[TONTO] = clipe(esq, [(0, {"topo": (0, 0, -0.24), "meio": (0, 0, -0.10), "nucleo": (0, 0, -0.14), "entulho": (0, 0, -0.05), "largo": 0.14})], 1.2, bambo)
    poca = {"topo": (0.05, 0.05, -0.66), "meio": (0, 0, -0.36), "nucleo": (0.06, 0.06, -0.34), "entulho": (0, 0, -0.14), "braco1": (0, 0.06, -0.37), "braco2": (0, 0.16, -0.29), "largo": 0.50, "gira": 16.0, "ombro": (0.22, 0, 0.02)}
    esq.clipes[MORTE] = clipe(esq, [(0, {}), (0.14, {"topo": (0, 0, 0.22), "nucleo": (0, 0, 0.10), "largo": -0.14}), (0.55, {**poca, "largo": 0.42}), (0.75, {**poca, "largo": 0.52}), (1.0, poca)], 1.0)


bpy.ops.wm.read_factory_settings(use_empty=True)
nomes = list(repouso)
esq = Esqueleto(nomes, [nomes.index(PAIS[n]) if PAIS[n] else None for n in nomes], [Matrix.Translation(repouso[n]) for n in nomes])
m = Malha()
v, f, _ = esculpir().pele(0.022, 3600)
v[:, 2] = np.maximum(v[:, 2], 0.012)
ate = por_na_malha(m, v, f, pesos_do_gel(v), 1.0)
m.mat = [2] * ate
m.uv = desdobrar(m, ate)
tela = Tela(m, m.uv, ate)
cores, paleta = pintar(tela)
entulho(m); nucleo(m)
animar(esq)
exportar("slime_verde", esq, m, tela.fechar(cores, paleta, "slime_verde_tex", SAIDA), SAIDA, "ffb31f", "7fce42")
