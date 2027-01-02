"""Javali Selvagem, esculpido aqui (escultura.py): ombros de touro, cabeça em cunha quase no chão, crina em pé e
presas enormes. Corre, anda e cai com o movimento do Husky; raspar o chão e chifrar são feitos aqui.

blender ... --python javali.py -- <pasta dos modelos baixados> <pasta de saída> javali"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from comum import *
from escultura import *
from patas import *

ORIGEM, SAIDA = argumentos()[:2]
U = 0.43
CRINA, MARFIM, CASCO, ESCURO, PELO, CARNE, CRINA2 = range(1, 8)

LUGARES = {
    "b_Hip": (0, 0.95, 1.50), "b_Spine01": (0, 0.80, 1.66), "b_Spine02": (0, 0.30, 1.70), "b_Spine03": (0, -0.22, 1.70), "b_Neck": (0, -0.72, 1.62),
    "b_Head": (0, -1.12, 1.58), "b_Jaw": (0, -1.38, 1.22),
    "b_LeftUpperArm": (0.36, -0.62, 1.28), "b_LeftForeArm": (0.36, -0.40, 0.80), "b_LeftHand01": (0.35, -0.50, 0.28), "b_LeftHand02": (0.35, -0.56, 0.12), "b_LeftHand03": (0.35, -0.66, 0.06),
    "b_LeftLeg01": (0.30, 0.98, 1.42), "b_LeftLeg02": (0.34, 0.84, 0.92), "b_LeftFoot01": (0.32, 1.20, 0.55), "b_LeftFoot02": (0.32, 1.10, 0.17), "b_LeftFoot03": (0.32, 1.02, 0.07),
    "b_Tail01": (0, 1.42, 1.72), "b_Tail02": (0, 1.56, 1.50), "b_Tail03": (0, 1.60, 1.26), "b_Tail04": (0, 1.61, 1.05)}


def esculpir():
    c = Barro()
    # Tronco: caixa funda na frente, garupa estreita.
    c.ovo("b_Spine03", (0, -0.42, 1.48), (0.60, 0.72, 0.74), k=0.2)
    c.ovo("b_Spine02", (0, 0.28, 1.42), (0.54, 0.78, 0.58), k=0.25)
    c.ovo("b_Spine01", (0, 0.86, 1.42), (0.46, 0.62, 0.52), k=0.25)
    c.cone("b_Spine03", (0, -0.78, 2.02), (0, 0.10, 2.00), 0.26, 0.20, 0.25)
    c.cone("b_Spine02", (0, 0.10, 1.92), (0, 1.05, 1.74), 0.18, 0.14, 0.2)
    c.cone("b_Neck", (0, -0.72, 1.60), (0, -1.15, 1.52), 0.56, 0.47, 0.2)
    # Cabeça em cunha.
    c.cone("b_Head", (0, -1.15, 1.58), (0, -1.68, 1.34), 0.42, 0.28, 0.15, larg=0.92)
    c.cone("b_Head", (0, -1.60, 1.36), (0, -2.28, 1.06), 0.26, 0.145, 0.12, larg=1.05)
    c.cone("b_Head", (0, -1.95, 1.27), (0, -2.24, 1.17), 0.075, 0.07, 0.08)
    c.ovo("b_Head", (0, -2.37, 1.05), (0.185, 0.07, 0.165), (-14, 0, 0), 0.05)
    c.ovo("b_Head", (0.085, -2.43, 1.06), (0.036, 0.06, 0.05), k=0.03, espelho=True, tira=True)
    c.ovo("b_Head", (0.25, -1.38, 1.34), (0.17, 0.30, 0.27), k=0.12, espelho=True)
    c.ovo("b_Head", (0.17, -1.98, 1.10), (0.10, 0.18, 0.10), (0, 0, 8), 0.07, espelho=True)
    c.cone("b_Head", (0.13, -1.72, 1.56), (0.31, -1.44, 1.68), 0.055, 0.085, 0.06, espelho=True)
    c.ovo("b_Head", (0.295, -1.60, 1.49), (0.07, 0.11, 0.065), k=0.05, espelho=True, tira=True)
    # Pernas curtas e fortes, cascos partidos.
    c.cone({"b_LeftUpperArm": 0.7, "b_Spine03": 0.3}, (0.33, -0.60, 1.52), (0.36, -0.52, 1.12), 0.34, 0.27, 0.12, larg=0.85, espelho=True)
    c.cone("b_LeftUpperArm", (0.36, -0.54, 1.12), (0.36, -0.40, 0.80), 0.25, 0.17, 0.1, espelho=True)
    c.cone("b_LeftForeArm", (0.36, -0.40, 0.80), (0.35, -0.50, 0.30), 0.165, 0.095, 0.07, espelho=True)
    c.cone("b_LeftHand01", (0.35, -0.50, 0.30), (0.35, -0.57, 0.12), 0.10, 0.11, 0.05, espelho=True)
    c.cone({"b_LeftLeg01": 0.75, "b_Spine01": 0.25}, (0.28, 0.96, 1.42), (0.34, 0.86, 0.96), 0.37, 0.24, 0.12, larg=0.85, espelho=True)
    c.cone("b_LeftLeg02", (0.34, 0.85, 0.94), (0.32, 1.20, 0.56), 0.21, 0.115, 0.08, espelho=True)
    c.cone("b_LeftFoot01", (0.32, 1.20, 0.56), (0.32, 1.10, 0.18), 0.11, 0.09, 0.06, espelho=True)
    c.cone("b_LeftFoot02", (0.32, 1.11, 0.20), (0.32, 1.06, 0.12), 0.095, 0.10, 0.05, espelho=True)
    for x in (-0.062, 0.062):
        c.cone("b_LeftHand02", (0.35 + x, -0.57, 0.10), (0.35 + x * 1.25, -0.73, 0.05), 0.078, 0.045, 0.02, espelho=True)
        c.cone("b_LeftFoot02", (0.32 + x, 1.07, 0.10), (0.32 + x * 1.25, 0.91, 0.05), 0.074, 0.043, 0.02, espelho=True)
    for a, b, r, s, o in (((0, 1.36, 1.70), (0, 1.56, 1.50), 0.08, 0.05, "b_Tail01"), ((0, 1.56, 1.50), (0, 1.60, 1.26), 0.05, 0.04, "b_Tail02"), ((0, 1.60, 1.26), (0, 1.61, 1.02), 0.04, 0.045, "b_Tail03")):
        c.cone(o, a, b, r, s, 0.04)
    q = Barro()
    q.cone("b_Jaw", (0, -1.36, 1.20), (0, -2.14, 0.93), 0.20, 0.095, 0.08, larg=1.05)
    q.ovo("b_Jaw", (0, -2.08, 0.94), (0.15, 0.14, 0.075), k=0.06)
    return c, q


def pecas(m, achar, peso):
    cab = {"b_Head": 1.0}
    V = lambda *p: Vector(p) * U
    sorte = np.random.default_rng(8)
    for s in (-1, 1):
        # Presas de baixo: saem de lado, dão a volta e apontam para o alto.
        pts = [V(s * 0.13, -2.02, 0.98), V(s * 0.29, -2.16, 1.01), V(s * 0.45, -2.25, 1.17), V(s * 0.52, -2.22, 1.42), V(s * 0.47, -2.10, 1.66), V(s * 0.37, -1.97, 1.82)]
        m.tubo(pts, [(r * U, r * U) for r in (0.085, 0.088, 0.08, 0.064, 0.04)] + [(0, 0)], MARFIM, cab, lateral=(0, 1, 0.3), lados=7)
        pts = [V(s * 0.15, -1.86, 1.14), V(s * 0.27, -1.93, 1.17), V(s * 0.34, -1.95, 1.30), V(s * 0.34, -1.90, 1.43)]
        m.tubo(pts, [(r * U, r * U) for r in (0.055, 0.055, 0.04)] + [(0, 0)], MARFIM, cab, lateral=(0, 1, 0.3), lados=6)
        # Orelha em folha, rasgada na ponta, com o miolo escuro.
        b = V(s * 0.29, -1.14, 1.82)
        pts = [b, b + V(s * 0.09, 0.03, 0.14), b + V(s * 0.18, 0.09, 0.32), b + V(s * 0.24, 0.17, 0.52)]
        m.tubo(pts, [(0.10 * U, 0.06 * U), (0.15 * U, 0.05 * U), (0.11 * U, 0.03 * U), (0, 0)], PELO, cab, lateral=(s * 0.5, -0.6, -0.2), lados=6)
        m.tubo([p + V(s * 0.012, -0.05, 0.01) for p in pts], [(0.05 * U, 0.02 * U), (0.095 * U, 0.02 * U), (0.06 * U, 0.01 * U), (0, 0)], CARNE, cab, lateral=(s * 0.5, -0.6, -0.2), lados=4)
        # Olho aceso, pequeno e fundo sob a testa.
        pts = [V(s * 0.255, -1.70, 1.46), V(s * 0.300, -1.625, 1.50), V(s * 0.335, -1.53, 1.535)]
        m.tubo(pts, [(0, 0), (0.046 * U, 0.03 * U), (0, 0)], 0, cab, (0, 0, 1), lados=6, mat=1)
    # Crina: uma lâmina de cerdas em pé da testa à garupa, mais alta na cernelha.
    for k, t in enumerate(np.linspace(0, 1, 25)):
        y = -1.42 + 2.55 * t
        tam = 0.34 + 0.42 * math.exp(-((y + 0.62) / 0.5) ** 2) - 0.16 * t
        for lado in ((0,) if k % 2 else (-1, 1)):
            o = V(lado * 0.07, y, 1.3)
            p, n = achar(V(lado * 0.07, y, 4), o)
            if p:
                m.mecha(p, V(lado * 0.20, 0.50 + 0.9 * t, 1.0), tam * sorte.uniform(0.85, 1.2) * U, 0.098 * U, CRINA2 if k % 3 == 0 else CRINA, peso(p), 0.0, lateral=(0, 1, 0), grossura=0.36)
    # Barba do pescoço e das bochechas, só no contorno de baixo.
    for s in (-1, 1):
        for y, z, tam in ((-1.20, 1.28, 0.34), (-1.02, 1.16, 0.38), (-0.84, 1.06, 0.36)):
            p, n = achar(V(s * 2, y, z), V(0, y, z + 0.1))
            if p:
                m.mecha(p, V(s * 0.25, 0.75, -0.75), tam * U, 0.15 * U, PELO, peso(p), 0.0, lateral=Vector((0, 0.7, 0.7)), grossura=0.3, pele=n)
        for x, y, z, o, d in ((0.36, -0.24, 0.84, "b_LeftForeArm", 0.26), (0.33, 1.06, 0.80, "b_LeftLeg02", 0.24)):
            n = o if s > 0 else o.replace("Left", "Right")
            m.mecha(V(s * x, y, z), (0, 0.8, -0.8), d * U, 0.09 * U, PELO, {n: 1.0}, 0.0, lateral=(1, 0, 0), grossura=0.4)
    for a in range(5):
        an = math.tau * a / 5
        m.mecha(V(0.03 * math.cos(an), 1.61 + 0.03 * math.sin(an), 1.06), (0.25 * math.cos(an), 0.25 * math.sin(an), -1), 0.34 * U, 0.06 * U, CRINA, {"b_Tail04": 1.0}, 0.0)


def pintar(t):
    P, N = t.P / U, t.N
    dorso, lado, claro, sombra = rgb("3a2b28"), rgb("6b4d3b"), rgb("94745a"), rgb("231a1c")
    corre = P[:, 1] * 0.75 - P[:, 2] * 0.65
    fio = np.stack([P[:, 0] * 8, (P[:, 1] * 0.65 + P[:, 2] * 0.75) * 9, corre * 1.6], 1)
    r1, r2, n1, n2 = ruido(fio, 1), ruido(fio * 1.8, 2), ruido(P * 1.7, 3), ruido(P * 5, 4)
    zig = ruido(np.stack([P[:, 0] * 11, corre * 2, (P[:, 1] + P[:, 2]) * 9], 1), 5)
    c = lado * np.ones((len(P), 1))
    topo = P[:, 2] - np.interp(P[:, 1], [-1.3, -0.7, 0.2, 1.2], [1.62, 1.66, 1.52, 1.44]) + (zig - 0.5) * 0.42
    c[topo > 0] = dorso
    c[(P[:, 2] < 1.18 + (zig - 0.5) * 0.3) & (P[:, 1] > -1.0)] = claro
    c[(r1 > 0.72)] *= 0.74; c[(r2 > 0.76)] = np.minimum(c[(r2 > 0.76)] * 1.28, 1)
    # Cabeça: máscara escura descendo ao focinho, bochecha clara, focinho de carne.
    cab = (P[:, 1] < -1.25)
    c[cab] = np.where((r1[cab] > 0.66)[:, None], lado * 0.8, lado)
    c[cab & (P[:, 2] - (-1.25 - P[:, 1]) * -0.42 > 1.60 + (zig - 0.5) * 0.2)] = dorso
    c[cab & (np.abs(P[:, 0]) > 0.24) & (P[:, 2] < 1.40 + (zig - 0.5) * 0.25) & (P[:, 1] > -1.75)] = claro
    o = np.sqrt((P[:, 1] + 1.61) ** 2 + ((P[:, 2] - 1.50) * 1.3) ** 2)
    c[cab & (o < 0.20) & (np.abs(P[:, 0]) > 0.16)] = sombra
    c[P[:, 1] < -2.02 + (n2 - 0.5) * 0.14] = dorso
    c[P[:, 1] < -2.30] = rgb("8c5a55"); c[(P[:, 1] < -2.30) & (N[:, 2] < -0.1)] = rgb("5f3a3c")
    c[(P[:, 1] < -2.36) & (np.hypot(np.abs(P[:, 0]) - 0.085, (P[:, 2] - 1.06) * 0.8) < 0.048)] = rgb("1c1013")
    # Pernas: escurecem até o casco, com lama seca respingada.
    alto = P[:, 2] + (zig - 0.5) * 0.3
    perna = (P[:, 1] > -1.0) & (np.abs(P[:, 0]) > 0.14)
    c[perna & (alto < 0.72)] = dorso; c[perna & (alto < 0.40)] = sombra
    lama = (ruido(P * 3.2, 9) > 0.60 + 0.35 * np.clip((P[:, 2] - 0.25) / 1.1, 0, 1)) & (P[:, 1] > -1.1)
    c[lama] = rgb("8a7455")
    casco = (P[:, 2] < 0.135) & (P[:, 1] > -1.0)
    c[casco] = rgb("2a2426"); c[casco & (N[:, 2] > 0.4)] = rgb("4d4546")
    # Cicatrizes de briga no ombro.
    for y, z, tam in ((-0.55, 1.50, 0.34), (-0.42, 1.42, 0.40), (-0.29, 1.38, 0.28)):
        a, b = (P[:, 1] - y) * 0.5 + (P[:, 2] - z) * 0.866, -(P[:, 1] - y) * 0.866 + (P[:, 2] - z) * 0.5
        k = np.clip(1 - (a / tam) ** 2, 0, 1)
        c[(np.abs(b) < 0.050 * k) & (P[:, 0] > 0.2)] = sombra; c[(np.abs(b) < 0.026 * k) & (P[:, 0] > 0.2)] = rgb("c08a7c")
    pal = [("ffffff", "ffffff")] * 8
    pal[CRINA] = ("221719", "57402f"); pal[CRINA2] = ("2e1f1e", "9a7350"); pal[MARFIM] = ("a98f63", "fff4d6"); pal[CASCO] = ("2a2426", "4d4546")
    pal[ESCURO] = ("231a1c", "231a1c"); pal[PELO] = ("4a362d", "7d5d47"); pal[CARNE] = ("4b2a2c", "8c5a55")
    return c, pal


def animar(esq):
    husky, rep, acoes = ler_husky(ORIGEM)
    T = lambda nome, *r: transferir(esq, husky, rep, acoes[nome], *r)
    esq.clipes[CORRER] = T("Gallop", 0, 13, 0.46, True, 1.25, 10.0)
    esq.clipes[ANDAR] = T("Walk", 0, 25, 0.9, True, 1.0, 6.0)
    esq.clipes[DOR] = T("Idle_HitReact_Left", 0, 16, 0.5, False)
    esq.clipes[MORTE] = T("Death", 0, 25, 0.95, False)
    u = U
    guarda = {"alto": -0.03 * u, "inclinar": 2.0, "pescoco": 6.0, "cabeca": 4.0, "boca": 3.0, "abre": 0.6}

    def fungar(c, t):
        a = math.tau * t / 2.6
        c["alto"] += 0.02 * u * math.sin(a); c["lombo"] += 1.0 * math.sin(a); c["pescoco"] += 4 * math.sin(a - 0.7); c["virar"] += 9 * math.sin(a) * abs(math.sin(a / 2))
        c["cabeca"] += 2.5 * max(math.sin(a * 3), 0); c["abanar"] += 16 * math.sin(a * 2)
        return c
    esq.clipes[IDLE] = clipe(esq, [(0, guarda)], 2.6, fungar)

    def raspar(c, t):
        """A mão direita cava para trás, três vezes por segundo e meio: é o aviso da investida."""
        k = suave((t - 0.15) / 0.15); f = (t * 2.0) % 1.0
        sobe = math.sin(math.pi * min(f / 0.45, 1)) if f < 0.45 else 0.0
        vai = 0.42 * suave(f / 0.4) if f < 0.4 else 0.42 - 0.72 * suave((f - 0.4) / 0.35) if f < 0.75 else -0.30 + 0.30 * suave((f - 0.75) / 0.25)
        c["maoR"] = Vector((0, vai * u * k, 0.24 * u * sobe * k))
        c["torcer"] += 3 * k * math.sin(t * 21); c["boca"] += 3 * k * math.sin(t * 40)
        return c
    baixo = {"frente": -0.16 * u, "alto": -0.14 * u, "inclinar": 8.0, "lombo": -6.0, "pescoco": 20.0, "cabeca": 16.0, "boca": 12.0, "cauda": 40.0, "abre": 1.2}
    esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.22, baixo), (1.5, baixo)], 1.5, raspar)
    esq.clipes[GOLPE] = clipe(esq, [
        (0.0, baixo), (0.14, {"frente": 0.20 * u, "alto": -0.16 * u, "pescoco": 30.0, "cabeca": 20.0, "maos": (0, 0.25 * u, 0)}),
        # Chifrada: a cabeça varre de baixo para cima, torcendo.
        (CONTATO, {"frente": 0.42 * u, "alto": 0.04 * u, "inclinar": -9.0, "lombo": 4.0, "pescoco": -16.0, "cabeca": -26.0, "torcer": 24.0, "boca": 24.0, "maos": (0, 0.42 * u, 0.05 * u), "pes": (0, 0.12 * u, 0)}),
        (0.40, {"pescoco": -24.0, "cabeca": -32.0, "torcer": 30.0}), (0.60, {"pescoco": -8.0, "cabeca": -10.0, "torcer": 8.0}), (0.95, {**NEUTRA, **guarda})], 0.95)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["virar"] += 22 * math.sin(a); c["torcer"] += 20 * math.cos(a); c["inclinar"] += 3 * math.sin(2 * a)
        return c
    esq.clipes[TONTO] = clipe(esq, [(0, {"alto": -0.24 * u, "inclinar": 7.0, "pescoco": 18.0, "cabeca": 8.0, "boca": 22.0, "cauda": -20.0, "abre": 3.5})], 1.2, bambo)
    passada(esq, "javali")


bpy.ops.wm.read_factory_settings(use_empty=True)
esq = esqueleto_de_patas(LUGARES, U)
m = Malha()
corpo, queixo = esculpir()
por_na_malha(m, *corpo.pele(0.026, 4300, lambda v: np.where(v[:, 1] < -1.3, 1.0, np.where(v[:, 2] < 0.3, 0.7, 0.25))), U)
ate = por_na_malha(m, *queixo.pele(0.024, 260), U)
m.uv = desdobrar(m, ate)
tela = Tela(m, m.uv, ate)
cores, paleta = pintar(tela)
pecas(m, raio_no_corpo(m), m.pesos_de(len(m.v)))
animar(esq)
assentar(esq, m, ate)
exportar("javali", esq, m, tela.fechar(cores, paleta, "javali_tex", SAIDA), SAIDA, "ff8a1c")
