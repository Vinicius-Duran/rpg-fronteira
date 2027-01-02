"""Lobo Jovem e Packhound: o mesmo corpo de lobo (3D Wolf, newdlc, CC0), cada um com a sua forma, pelo e
pintura. Andar, correr, apanhar e morrer vêm do Husky (Quaternius, CC0) por mapa de ossos, com as patas
presas ao chão por cálculo; armar o bote, morder e uivar são feitos aqui.

blender ... --python quadrupede.py -- <pasta dos modelos baixados> <pasta de saída> lobo_jovem|packhound"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from comum import *

ORIGEM, SAIDA, QUAL = argumentos()
LOBO = QUAL == "lobo_jovem"
ESCALA = 0.35 if LOBO else 0.39

LADOS = (("Left", ".L", 1), ("Right", ".R", -1))
TRONCO = {"b_Spine01": "Torso", "b_Spine02": "Torso2", "b_Spine03": "Torso3", "b_Neck": "Neck2", "b_Head": "Head",
          "b_Tail01": "Tail1", "b_Tail02": "Tail2", "b_Tail03": "Tail4", "b_Tail04": "Tail6"}


# --- Forma ---

def forma(p):
    """Deforma corpo e ossos juntos. Medidas do lobo de origem já na escala final."""
    x, y, z = p / ESCALA
    if LOBO:
        # Juba de volume: o pescoço engrossa no próprio corpo, e os tufos só quebram a borda.
        k = suave((-0.20 - y) / 0.35) * suave((y + 1.22) / 0.22) * suave((z - 1.25) / 0.35) * suave((2.95 - z) / 0.2)
        eixo = 2.12 - (y + 0.85) * 0.9
        return Vector((x * (1 + 0.42 * k), y - 0.10 * k * suave((2.1 - z) / 0.4), z + (z - eixo) * 0.20 * k)) * ESCALA
    # Hiena: peito fundo e cernelha alta, garupa baixa, pescoço grosso.
    frente = suave((0.9 - y) / 1.6)
    atras = 1.0 - frente
    perna = suave((1.5 - z) / 0.5)
    alto = suave((z - 0.9) / 0.8)
    z += frente * 0.20 * alto - atras * 0.16 * alto
    peito = math.exp(-((y + 0.45) / 0.55) ** 2) * suave((z - 0.9) / 0.4) * (1.0 - suave((z - 2.35) / 0.3))
    x *= 1.0 + 0.34 * peito
    if z < 1.75:
        z -= 0.16 * peito * (1 - perna)
    x *= 1.0 + 0.18 * perna * frente
    # Cabeça maior e focinho mais pesado.
    cab = suave((-1.02 - y) / 0.25) * suave((z - 2.05) / 0.25)
    c = Vector((0, -1.15, 2.55))
    if cab > 0:
        x += x * 0.24 * cab
        y += (y - c.y) * 0.16 * cab
        z += (z - c.z) * 0.14 * cab
    return Vector((x, y, z)) * ESCALA


def orelhas(p, pesos):
    """Orelhas de cão-selvagem: largas e jogadas para trás."""
    if pesos.get("b_Head", 0) < 0.5 or p.z < 2.98 * ESCALA * (1.0 if LOBO else 1.06):
        return p
    t = (p.z - 2.98 * ESCALA * (1.0 if LOBO else 1.06)) / (0.3 * ESCALA)
    lado = 1 if p.x > 0 else -1
    if LOBO:
        return p + Vector((lado * 0.02, 0.0, 0.14)) * ESCALA * t
    return p + Vector((lado * 0.24, 0.22, 0.10)) * ESCALA * t


def rabo(p):
    """Lobo: a cauda ganha volume. Packhound: ela vira um chicote curto de ossos à mostra."""
    if p.y < 1.45 * ESCALA:
        return p
    y = p.y / ESCALA
    eixo = np.interp(y, [1.42, 2.02, 2.67, 3.28, 3.81], [2.0, 1.83, 1.89, 1.8, 1.51]) * ESCALA - 0.16 * ESCALA
    if LOBO:
        k = 1.0 + 0.45 * suave((y - 1.5) / 0.7)
        return Vector((p.x * k, p.y, eixo + (p.z - eixo) * k))
    k = 1.0 - 0.62 * suave((y - 1.45) / 0.5)
    return Vector((p.x * k, (1.45 + (y - 1.45) * 0.72) * ESCALA, eixo + (p.z - eixo) * k))


# --- Movimento do Husky ---

def ler_husky():
    antes = set(bpy.data.objects); acoes = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=ORIGEM + "/polypizza/Husky_wcWiuEqwzq/Husky_wcWiuEqwzq.glb")
    arm = next(o for o in bpy.data.objects if o not in antes and o.type == "ARMATURE")
    rep = {b.name: limpa(arm.matrix_world @ b.matrix_local) for b in arm.data.bones}
    return arm, rep, {a.name.split("|")[-1]: a.name for a in bpy.data.actions if a not in acoes}


def transferir(esq, husky, rep, acao, de, ate, duracao, laco, passo=1.0, pescoco=0.0):
    """Giro de cada osso em relação ao repouso do Husky, aplicado sobre o repouso deste corpo. As patas vão
    para onde as do Husky vão, na proporção da perna, e joelho e cotovelo saem do triângulo."""
    n = max(round(duracao * QPS), 1)
    tempos = [de + (ate - de) * k / n for k in range(n + 1)]
    brutas = assar(husky, acao, tempos, lambda a: {b.name: limpa(a.matrix_world @ b.matrix) for b in a.pose.bones})
    s = esq.repouso[esq.i["b_LeftLeg01"]].to_translation().z / rep["BackLeg.L"].to_translation().z
    poses = []
    for h in brutas:
        giro = {n: h[n].to_quaternion() @ rep[n].to_quaternion().inverted() for n in h}
        anda = lambda n: (h[n].to_translation() - rep[n].to_translation()) * s

        def pisa(n):
            d = anda(n)
            return Vector((d.x, d.y * passo, d.z * (1.0 + (passo - 1.0) * 0.5)))
        p = esq.pose()

        def virar(osso, q):
            agora = p.g[esq.i[osso]].to_quaternion() @ esq.repouso[esq.i[osso]].to_quaternion().inverted()
            p.quat(osso, q @ agora.inverted())
        p.mover("b_Hip", anda("Back")); virar("b_Hip", giro["Back"])
        for meu, dele in TRONCO.items():
            virar(meu, giro[dele])
        p.girar("b_Neck", (1, 0, 0), pescoco); p.girar("b_Head", (1, 0, 0), -pescoco * 0.75)
        for lado, l, sinal in LADOS:
            f = f"b_{lado}"
            virar(f + "Hand01", giro["IKFrontLeg" + l]); virar(f + "Hand03", giro["FF" + l])
            p.ik(f + "UpperArm", f + "ForeArm", f + "Hand01", esq.repouso[esq.i[f + "Hand01"]].to_translation() + pisa("IKFrontLeg" + l), (0, 1, 0))
            # Tornozelo onde a pata manda; o jarrete vem do osso da canela; o joelho fecha a conta.
            virar(f + "Foot01", giro["BackLowerLeg" + l])
            canela = p.em(f + "Foot02") - p.em(f + "Foot01")
            tornozelo = esq.repouso[esq.i[f + "Foot02"]].to_translation() + pisa("IKBackLeg" + l)
            p.ik(f + "Leg01", f + "Leg02", f + "Foot01", tornozelo - canela, (0, -1, 0))
            virar(f + "Foot02", giro["IKBackLeg" + l]); virar(f + "Foot03", giro["FFB" + l])
        poses.append(p)
    if laco:
        poses[-1] = poses[0].copia()
    return poses


# --- Golpes e uivo, por chaves ---

NEUTRA = {"frente": 0.0, "alto": 0.0, "inclinar": 0.0, "lombo": 0.0, "pescoco": 0.0, "cabeca": 0.0, "torcer": 0.0, "virar": 0.0,
          "boca": 0.0, "cauda": 0.0, "abanar": 0.0, "maos": (0, 0, 0), "pes": (0, 0, 0), "abre": 0.0}
PATAS = (("b_LeftUpperArm", "b_LeftForeArm", "b_LeftHand01", 1, True), ("b_RightUpperArm", "b_RightForeArm", "b_RightHand01", -1, True))


def corpo_em(esq, c):
    """Inclinar, pescoço e cabeça positivos abaixam o focinho. `maos` e `pes` tiram as patas do chão."""
    p = esq.pose()
    X = (1, 0, 0)
    p.mover("b_Hip", (0, -c["frente"], c["alto"]))
    p.girar("b_Hip", X, c["inclinar"])
    p.girar("b_Spine02", X, c["lombo"]); p.girar("b_Spine03", X, -c["lombo"] * 0.4)
    p.girar("b_Neck", X, c["pescoco"]); p.girar("b_Neck", (0, 0, 1), c["virar"] * 0.5)
    p.girar("b_Head", X, c["cabeca"]); p.girar("b_Head", (0, 0, 1), c["virar"] * 0.5); p.girar("b_Head", (0, 1, 0), c["torcer"])
    p.girar("b_Jaw", X, c["boca"])
    for k, n in enumerate(("b_Tail01", "b_Tail02", "b_Tail03", "b_Tail04")):
        p.girar(n, X, -c["cauda"] * (0.5 if k == 0 else 0.25)); p.girar(n, (0, 0, 1), c["abanar"] * (0.4 + 0.3 * k))
    rep = lambda n: esq.repouso[esq.i[n]].to_translation()
    for lado, sinal in (("Left", 1), ("Right", -1)):
        f = f"b_{lado}"
        solta = Vector(c["maos"])
        p.ik(f + "UpperArm", f + "ForeArm", f + "Hand01", rep(f + "Hand01") + Vector((sinal * (0.05 * c["abre"] + solta.x), -solta.y, solta.z)), (0, 1, 0), False)
        p.quat(f + "Hand01", esq.repouso[esq.i[f + "Hand01"]].to_quaternion() @ p.g[esq.i[f + "Hand01"]].to_quaternion().inverted())
        solta = Vector(c["pes"])
        canela = rep(f + "Foot02") - rep(f + "Foot01")
        p.ik(f + "Leg01", f + "Leg02", f + "Foot01", rep(f + "Foot02") + Vector((sinal * (0.04 * c["abre"] + solta.x), -solta.y, solta.z)) - canela, (0, -1, 0), False)
        p.quat(f + "Foot01", esq.repouso[esq.i[f + "Foot01"]].to_quaternion() @ p.g[esq.i[f + "Foot01"]].to_quaternion().inverted())
    return p


def clipe(esq, chaves, duracao, tremor=None):
    chaves = [(t, {**(NEUTRA if k == 0 else {}), **c}) for k, (t, c) in enumerate(chaves)]
    poses = []
    for k in range(round(duracao * QPS) + 1):
        t = k / QPS
        c = entre_chaves(chaves, t)
        if tremor:
            c = tremor(dict(c), t)
        poses.append(corpo_em(esq, c))
    return poses


def animar(esq):
    husky, rep, acoes = ler_husky()
    u = ESCALA
    T = lambda nome, de, ate, dur, laco=False, *resto: (transferir(esq, husky, rep, acoes[nome], de, ate, dur, laco, *resto))
    esq.clipes[CORRER] = T("Gallop", 0, 13, 0.50, True, 1.55, 34.0)
    esq.clipes[ANDAR] = T("Walk", 0, 25, 1.0, True, 1.2, 30.0)
    esq.clipes[DOR] = T("Idle_HitReact_Left", 0, 16, 0.5)
    esq.clipes[MORTE] = T("Death", 0, 25, 0.95)

    def respirar(c, t):
        a = math.tau * t / 3.0
        c["alto"] += 0.012 * math.sin(a) * u / 0.4; c["lombo"] += 1.2 * math.sin(a); c["pescoco"] += 2.0 * math.sin(a - 0.8)
        c["abanar"] += 9.0 * math.sin(a); c["virar"] += 10.0 * math.sin(a) * abs(math.sin(a / 2)); c["boca"] += 3.0 * (1 + math.sin(2 * a))
        return c
    guarda = {"alto": -0.04, "inclinar": 2.0, "pescoco": 20.0, "cabeca": -14.0, "cauda": -14.0, "abre": 0.5} if LOBO else \
             {"alto": -0.05, "inclinar": 3.0, "pescoco": 34.0, "cabeca": -26.0, "boca": 9.0, "cauda": -20.0, "abre": 1.0}
    esq.clipes[IDLE] = clipe(esq, [(0, guarda)], 3.0, respirar)

    def rosnar(c, t):
        k = suave((t - 0.15) / 0.2)
        c["torcer"] += 2.2 * k * math.sin(t * 46); c["boca"] += 2.5 * k * math.sin(t * 52); c["abanar"] += 5 * k * math.sin(t * 15)
        return c
    # Encolhe para trás, peito no chão e garupa alta: lê-se de longe que o bote vem.
    bote = {"frente": -0.30 * u, "alto": -0.34 * u, "inclinar": 13.0, "lombo": -6.0, "pescoco": 8.0, "cabeca": -24.0, "boca": 20.0, "cauda": 42.0, "abre": 1.6}
    esq.clipes[ARMAR] = clipe(esq, [(0, guarda), (0.22, bote), (1.5, {**bote, "frente": -0.36 * u, "alto": -0.40 * u})], 1.5, rosnar)
    esq.clipes[GOLPE] = clipe(esq, [
        (0.0, bote),
        # O corpo sai do chão esticado: mãos lá na frente, pés ainda empurrando atrás.
        (0.11, {"frente": 0.60 * u, "alto": 0.30 * u, "inclinar": -15.0, "lombo": 6.0, "pescoco": 26.0, "cabeca": -26.0, "boca": 46.0, "cauda": 4.0, "maos": (0, 1.25 * u, 0.85 * u), "pes": (0, -0.05 * u, 0.0)}),
        (CONTATO - 0.05, {"frente": 1.20 * u, "alto": 0.22 * u, "inclinar": -1.0, "lombo": -3.0, "pescoco": 44.0, "cabeca": -34.0, "boca": 44.0, "maos": (0, 1.95 * u, 0.50 * u), "pes": (0, 0.20 * u, 0.28 * u)}),
        (CONTATO + 0.03, {"boca": 0.0, "cabeca": -8.0, "pescoco": 40.0, "frente": 1.15 * u, "alto": -0.06 * u, "maos": (0, 1.35 * u, 0.0), "pes": (0, 0.75 * u, 0.0)}),
        (0.40, {"torcer": 26.0, "virar": 20.0, "alto": -0.16 * u}), (0.52, {"torcer": -24.0, "virar": -18.0}),
        (0.66, {"torcer": 10.0, "virar": 6.0, "frente": 0.5 * u}),
        (1.0, {**NEUTRA, **guarda})], 1.0)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["virar"] += 24 * math.sin(a); c["torcer"] += 18 * math.cos(a); c["inclinar"] += 3 * math.sin(2 * a)
        return c
    esq.clipes[TONTO] = clipe(esq, [(0, {"alto": -0.22 * u, "inclinar": 8.0, "pescoco": 40.0, "cabeca": 6.0, "boca": 20.0, "cauda": -40.0, "abre": 3.0})], 1.2, bambo)
    if not LOBO:
        def garganta(c, t):
            k = suave((t - 0.5) / 0.3) * (1 - suave((t - 2.5) / 0.3))
            c["boca"] += 4 * k * math.sin(t * 40); c["pescoco"] += 1.5 * k * math.sin(t * 31); c["virar"] += 7 * k * math.sin(t * 2.6)
            return c
        alto = {"frente": -0.22 * u, "alto": -0.08 * u, "inclinar": -15.0, "lombo": -7.0, "pescoco": -32.0, "cabeca": -44.0, "boca": 30.0, "cauda": -26.0, "abre": 1.5}
        esq.clipes["Uivo"] = clipe(esq, [(0, guarda), (0.35, {**guarda, "alto": -0.30 * u, "pescoco": 44.0, "cabeca": 8.0, "boca": 0.0}), (0.75, alto), (2.5, alto), (2.9, guarda)], 2.9, garganta)
    passada(esq)


def passada(esq):
    """Velocidade em que a pata no chão não patina: é o que o jogo usa para acertar o ritmo."""
    for nome in (CORRER, ANDAR):
        v = []
        poses = esq.clipes[nome]
        for osso in ("b_LeftHand01", "b_RightHand01", "b_LeftFoot02", "b_RightFoot02"):
            zs = [p.em(osso).z for p in poses]
            lim = min(zs) + 0.25 * (max(zs) - min(zs))
            v += [(b.em(osso).y - a.em(osso).y) * QPS for a, b, z in zip(poses, poses[1:], zs) if z < lim and b.em(osso).y > a.em(osso).y]
        print(f"PASSADA {QUAL} {nome}: {np.median(v):.2f} m/s")


# --- Peças ---

def pelar(m, achar, esq, paleta_de):
    """Tufos que dão a silhueta: colar, crina, bochechas, cotovelos, jarretes, barriga e cauda."""
    u = ESCALA
    peso = m.pesos_de()
    sorte = np.random.default_rng(3)
    dorso, claro, medio = paleta_de

    def tufo(centro, dir, flui, tam, larg, cor, cair=0.25, sai=0.45):
        c, d = Vector(centro) * u, Vector(dir).normalized()
        p, n = achar(c + d * 2.0 * u, c)
        if p is None or (abs(p.x) > 0.1 * u and p.z > (2.84 if LOBO else 2.98) * u):  # nada brota da orelha
            return
        f = Vector(flui).normalized()
        var = sorte.uniform(0.8, 1.25)
        m.mecha(p, n * sai + f, tam * var * u, larg * u * sorte.uniform(0.9, 1.15), cor, peso(p), cair, lateral=f.cross(n), pele=n)

    dz = 0.0 if LOBO else 0.14
    if LOBO:
        # Borda de trás da juba e babado do peito: poucas mechas, largas e deitadas.
        for k in range(9):
            a = math.tau * (k + 0.5) / 9
            baixo = -math.cos(a)
            if baixo < 0.6:
                tufo((0, -0.52, 1.95), (math.sin(a), 0.1, -baixo), (0.05 * math.sin(a), 1.0, -0.35 - 0.5 * max(baixo, 0)), 0.46, 0.21, dorso if baixo < -0.2 else medio, 0.05, 0.12)
        for x, z, tam in ((-0.20, 1.62, 0.36), (0.20, 1.62, 0.36), (0.0, 1.50, 0.44), (-0.11, 1.36, 0.30), (0.11, 1.36, 0.30)):
            tufo((x, -0.5, z), (x * 1.5, -1, 0), (x * 0.6, 0.12, -1.0), tam, 0.17, claro, 0.0, 0.12)
    else:
        # Colar: três voltas em torno do pescoço, deitadas para trás.
        for v, (y, z, tam) in enumerate(((-1.02, 2.28 + dz, 0.34), (-0.86, 2.08 + dz, 0.40), (-0.66, 1.86 + dz, 0.38))):
            for k in range(12):
                a = math.tau * (k + 0.5 * (v % 2)) / 12
                baixo = -math.cos(a)
                if baixo <= 0.55:
                    tufo((0, y, z), (math.sin(a), 0.35 * baixo, -0.9 * baixo), (0.15 * math.sin(a), 1.0, -0.45 - 0.5 * max(baixo, 0)), tam, 0.11, dorso if baixo < 0.0 else medio, 0.1)
        # Peitoral, caindo na frente.
        for k, (z, tam) in enumerate(((2.15, 0.30), (1.98, 0.36), (1.80, 0.40), (1.62, 0.38), (1.44, 0.30))):
            for x in ((-0.16, 0.0, 0.16) if k % 2 == 0 else (-0.25, -0.08, 0.08, 0.25)):
                tufo((x, -0.5, z + dz), (x * 1.5, -1, 0), (x * 0.8, -0.1, -1.0), tam * 0.7, 0.10, claro, 0.0)
    # Crina da testa à cauda.
    linha = [(-1.02, 2.62, 0.28 if LOBO else 0.17), (-0.88, 2.45, 0.34), (-0.72, 2.25, 0.36), (-0.5, 2.0, 0.34), (-0.25, 1.9, 0.30), (0.0, 1.9, 0.27), (0.28, 1.9, 0.24), (0.56, 1.9, 0.22), (0.84, 1.9, 0.22), (1.12, 1.9, 0.22)]
    for k, (y, z, tam) in enumerate(linha):
        if LOBO:
            if k < 4 and k != 1 or k > 4 and k % 2:
                continue  # no lombo, poucos: muitos viram escama
            for lado in ((-1, 1) if k % 2 else (0,)):
                tufo((lado * 0.07, y, z - 0.25), (lado * 0.35, 0.0, 1.0), (lado * 0.12, 1.0, 0.0), tam * 1.25, 0.12, dorso, 0.06)
        else:
            # Juba de hiena: tufos largos em pé, que se curvam para trás e diminuem até a garupa.
            for lado in (-1, 0, 1):
                tufo((lado * 0.06, y, z - 0.25), (lado * 0.25, 0.0, 1.0), (lado * 0.22, 0.75, 0.75), tam * (1.75 if y < 0.1 else 1.25) * (1.0 if lado else 1.2), 0.115, 1 if lado else 5, 0.22)
    for s in (-1, 1):
        for (y, z, tam, cor) in ((-1.28, 2.42, 0.28, claro), (-1.2, 2.56, 0.28, medio), (-1.16, 2.3, 0.26, claro))[:2 if LOBO else 3]:  # bochechas
            tufo((0, y, z + dz), (s, 0, 0), (s * 0.55, 1.0, -0.35), tam, 0.09, cor)
        for (x, y, z, tam) in ((0.27, -0.45, 1.05, 0.22), (0.27, -0.47, 0.88, 0.19), (0.27, -0.48, 0.72, 0.15)):  # cotovelos
            tufo((s * x, y, z), (0, 1, 0), (0, 0.6, -0.9), tam, 0.065, medio)
        for (y, z, tam) in ((1.5, 1.25, 0.28), (1.5, 1.05, 0.28), (1.6, 0.8, 0.22), (1.62, 0.62, 0.18)):  # coxas
            tufo((s * 0.28, y - 0.3, z), (0, 1, 0), (0, 0.6, -1.0), tam, 0.085, medio)
        for k in range(4):  # flancos
            tufo((0, -0.3 + k * 0.34, 1.45), (s, 0, -0.35), (s * 0.05, 1.0, -0.5), 0.26 if LOBO else 0.17, 0.10, medio, 0.1)
    for k in range(5):  # barriga
        for s in (-0.5, 0.5):
            tufo((s * 0.15, -0.25 + k * 0.24, 1.6), (s * 0.3, 0, -1), (0, 1.0, -0.5), 0.2, 0.08, claro)
    if LOBO:
        # Cauda: o volume já é do corpo; os tufos só quebram o contorno e fecham a ponta escura.
        for y, tam, n in ((1.95, 0.40, 4), (2.55, 0.50, 5), (3.15, 0.60, 5), (3.45, 0.50, 4)):
            z = float(np.interp(y, [1.42, 2.02, 2.67, 3.28, 3.81], [2.0, 1.83, 1.89, 1.8, 1.51])) - 0.16
            for j in range(n):
                a = math.tau * (j + y) / n
                tufo((0, y, z), (math.sin(a), 0, math.cos(a)), (0.1 * math.sin(a), 1.0, 0.1 * math.cos(a) - 0.1), tam, 0.16, dorso if y > 3 or math.cos(a) > 0 else medio, 0.05)


def rosto(m, esq, mat_olho, cor_dente):
    """Olhos acesos em fenda e presas. Posições medidas no crânio do lobo de origem."""
    u = ESCALA
    cab = {"b_Head": 1.0}
    for s in (-1, 1):
        pts = [(s * 0.075, -1.655, 2.62), (s * 0.135, -1.625, 2.675), (s * 0.215, -1.545, 2.715)]
        pts = [forma(Vector(p) * u) for p in pts]
        m.tubo(pts, [(0.0, 0.0), (0.058 * u, 0.04 * u), (0.0, 0.0)], 0, cab, (0, 0, 1), lados=6, mat=mat_olho)
        # Pálpebra escura por cima: é ela que faz o olhar bravo.
        m.tubo([p + Vector((0, -0.012, 0.045)) * u for p in pts], [(0.012 * u, 0.02 * u), (0.03 * u, 0.045 * u), (0.008 * u, 0.02 * u)], 5, cab, (0, 0, 1), lados=5)
        presas = [((s * 0.075, -1.84, 2.36), 0.15, 0.024, "b_Head"), ((s * 0.085, -1.80, 2.29), -0.11, 0.022, "b_Jaw")]
        if not LOBO:
            presas = [((s * 0.08, -1.84, 2.37), 0.20, 0.03, "b_Head"), ((s * 0.11, -1.80, 2.28), -0.24, 0.034, "b_Jaw"), ((s * 0.15, -1.68, 2.31), -0.15, 0.026, "b_Jaw"), ((s * 0.145, -1.72, 2.38), 0.13, 0.024, "b_Head")]
        for (base, desce, gros, osso) in presas:
            b = forma(Vector(base) * u)
            m.tubo([b + Vector((0, 0, desce * 0.15)) * u, b + Vector((s * 0.01, -0.02, -desce * 0.5)) * u, b + Vector((s * 0.005, 0.01, -desce)) * u],
                   [(gros * u, gros * u), (gros * 0.75 * u, gros * 0.75 * u), (0, 0)], cor_dente, {osso: 1.0}, lados=5)


def gerar():
    abrir(ORIGEM + "/oga_3d-wolf/conteudo_1/dog2.blend")
    arm = bpy.data.objects["Armature"]; obj = bpy.data.objects["dog2"]
    img = bpy.data.images["Texture1"]; img.filepath = ORIGEM + "/oga_3d-wolf/conteudo_1/dog2Color.png"; img.reload()
    esq = ler_esqueleto(arm, ESCALA, fora=("b_LeftEye", "b_RightEye"))
    olho = {g.index for g in obj.vertex_groups if "Eye" in g.name}
    m = Malha().de_objeto(obj, ESCALA, esq, lambda p, me, n: not all(any(g.group in olho and g.weight > 0.5 for g in me.vertices[i].groups) for i in p.vertices),
                          {"b_LeftEye": "b_Head", "b_RightEye": "b_Head"})
    limpar_soltos(m)
    for k, v in enumerate(m.v):
        m.v[k] = np.array(rabo(forma(orelhas(Vector(v), m.pesos[k]))))
    for k, r in enumerate(esq.repouso):
        esq.repouso[k] = Matrix.Translation(rabo(forma(r.to_translation()))) @ r.to_quaternion().to_matrix().to_4x4()
    antigas, ate = m.uv, len(m.f)
    dentes = ilhas_pequenas(m, 12)
    novas = desdobrar(m, ate)
    tela = Tela(m, novas, ate, antigas)
    cores, paleta = pintar(tela, tela.original(img), dentes)
    m.uv = novas
    pelar(m, raio_no_corpo(m), esq, (1, 2, 3))
    rosto(m, esq, 1, 4)
    animar(esq)
    assentar(esq, m, ate)
    tex = tela.fechar(cores, paleta, QUAL + "_tex", SAIDA)
    exportar(QUAL, esq, m, tex, SAIDA, "ffc638" if LOBO else "b8f02a")


def limpar_soltos(m):
    usados = sorted({i for f in m.f for i in f}); novo = {a: b for b, a in enumerate(usados)}
    m.v = [m.v[i] for i in usados]; m.pesos = [m.pesos[i] for i in usados]; m.f = [[novo[i] for i in f] for f in m.f]


def ilhas_pequenas(m, tamanho):
    """Faces das ilhas com exatamente `tamanho` vértices: são os dentes."""
    raiz = list(range(len(m.v)))

    def achar(i):
        while raiz[i] != i:
            raiz[i] = raiz[raiz[i]]; i = raiz[i]
        return i
    for f in m.f:
        for i in f[1:]:
            raiz[achar(i)] = achar(f[0])
    conta = {}
    for i in range(len(m.v)):
        conta[achar(i)] = conta.get(achar(i), 0) + 1
    return np.array([conta[achar(f[0])] == tamanho for f in m.f])


def pintar(t, velha, dentes):
    """Os três campos da pintura de origem (dorso, lado, barriga) viram três cores chapadas, com a borda em
    dentes de pelo e riscos no sentido em que ele corre."""
    u = ESCALA
    P = t.P / u
    lum = velha.mean(1)
    escuro = 1 - faixa(0.14, 0.20, lum); claro = faixa(0.42, 0.55, lum)
    # Riscos de pelo: ruído esticado ao longo do corpo, caindo para trás.
    corre = P[:, 1] * 0.8 - P[:, 2] * 0.6
    atraves = np.stack([P[:, 0] * 9, (P[:, 1] * 0.6 + P[:, 2] * 0.8) * 9, corre * 1.5], 1)
    risco = ruido(atraves, 1); risco2 = ruido(atraves * 1.9, 2)
    zig = ruido(np.stack([P[:, 0] * 14, corre * 14, corre * 2], 1), 4)
    if LOBO:
        dorso, lado, barriga, sombra, luz = rgb("4a4a4e"), rgb("989692"), rgb("ece8e0"), rgb("302f34"), rgb("bdb9b2")
    else:
        dorso, lado, barriga, sombra, luz = rgb("2b1b1f"), rgb("8a4630"), rgb("c99a6b"), rgb("1a1014"), rgb("b0623c")
    cabeca = ((P[:, 1] < -1.12) & (P[:, 2] > 2.15)).astype(float)
    # Fora da cabeça os campos são refeitos pela altura, com a borda serrilhada.
    alto = P[:, 2] - (1.95 if LOBO else 2.0) + 0.10 * np.abs(P[:, 0]) + (zig - 0.5) * 0.34
    tronco = (P[:, 2] > 1.15) & (P[:, 1] > -1.1)
    c = lado * np.ones((len(P), 1))
    c[escuro > 0.5] = dorso; c[claro > 0.5] = barriga
    c[tronco & (claro < 0.5)] = lado
    c[tronco & (alto > -0.22)] = dorso
    c[tronco & (P[:, 2] + (zig - 0.5) * 0.3 < 1.38) & (np.abs(P[:, 0]) < 0.34) & (t.N[:, 2] < 0.1)] = barriga
    cauda = P[:, 1] > 1.55
    c[cauda & (t.N[:, 2] + (zig - 0.5) * 0.8 > 0.1)] = dorso
    c[cauda & (t.N[:, 2] + (zig - 0.5) * 0.8 < -0.4)] = barriga
    # Riscos: mais escuro e mais claro que o campo, só fora do focinho.
    fora = 1 - cabeca * faixa(-1.35, -1.5, P[:, 1])
    k = (risco > 0.70) * fora * 0.55
    c = c * (1 - k[:, None]) + (c * 0.72) * k[:, None]
    k = (risco2 > 0.74) * fora * 0.5
    c = c * (1 - k[:, None]) + np.minimum(c * 1.25 + 0.03, 1) * k[:, None]
    if not LOBO:
        # Listras quebradas no lombo e cicatrizes claras.
        onda = np.sin(P[:, 1] * 11 + (ruido(P * 3, 7) - 0.5) * 5 + P[:, 2] * 2)
        listra = (onda > 0.45 + 0.5 * faixa(1.75, 1.25, P[:, 2])) & (P[:, 1] > -0.9) & (P[:, 1] < 1.6) & (P[:, 2] > 0.9) & (np.abs(t.N[:, 0]) > 0.3)
        c[listra] = sombra
        for (y, z, incl, tam) in ((-0.35, 1.75, 0.9, 0.34), (-0.22, 1.72, 0.9, 0.38), (-0.09, 1.70, 0.9, 0.30), (0.75, 1.35, -0.5, 0.25)):
            a = (P[:, 1] - y) * math.cos(incl) + (P[:, 2] - z) * math.sin(incl); b = -(P[:, 1] - y) * math.sin(incl) + (P[:, 2] - z) * math.cos(incl)
            corte = (np.abs(b) < 0.022 * (1 - (a / tam) ** 2)) & (np.abs(a) < tam) & (P[:, 0] > 0)
            volta = (np.abs(b) < 0.045 * (1 - (a / tam) ** 2)) & (np.abs(a) < tam) & (P[:, 0] > 0)
            c[volta] = rgb("4a1c1e"); c[corte] = rgb("d98a7c")
    # Cabeça: a máscara da pintura de origem, em três tons.
    h = cabeca > 0.5
    c[h & (escuro > 0.5)] = dorso; c[h & (escuro <= 0.5) & (claro <= 0.5)] = lado; c[h & (claro > 0.5)] = barriga
    azul = (velha[:, 2] > velha[:, 0] + 0.02) & (lum < 0.25)
    c[h & azul] = rgb("12131a")
    d = dentes[t.F]
    c[d] = rgb("f4ead0")
    paleta = [(0, 0)] * 6
    f = lambda v: "".join(f"{int(x * 255):02x}" for x in v)
    paleta[0] = ("ffffff", "ffffff")
    paleta[1] = (f(dorso), f(dorso * 0.62 + luz * 0.38 if LOBO else rgb("5a2a24"))); paleta[2] = (f(barriga * 0.86), f(np.minimum(barriga * 1.1, 1))); paleta[3] = (f(lado * 0.94), f(lado * 0.5 + luz * 0.5))
    paleta[4] = ("e8d9b4", "fff8e6"); paleta[5] = (f(sombra), f(sombra))
    return c, paleta


gerar()
