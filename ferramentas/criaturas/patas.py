"""Movimento dos quadrúpedes: andar, correr, apanhar e morrer do Husky (Quaternius, CC0) por mapa de ossos, e
poses por chaves com as patas presas ao chão. Vale para todo esqueleto com os nomes de osso do 3D Wolf."""
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector

from comum import *

LADOS = (("Left", ".L", 1), ("Right", ".R", -1))
TRONCO = {"b_Spine01": "Torso", "b_Spine02": "Torso2", "b_Spine03": "Torso3", "b_Neck": "Neck2", "b_Head": "Head",
          "b_Tail01": "Tail1", "b_Tail02": "Tail2", "b_Tail03": "Tail4", "b_Tail04": "Tail6"}


def ler_husky(origem):
    antes = set(bpy.data.objects); acoes = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=origem + "/polypizza/Husky_wcWiuEqwzq/Husky_wcWiuEqwzq.glb")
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
          "boca": 0.0, "cauda": 0.0, "abanar": 0.0, "maos": (0, 0, 0), "pes": (0, 0, 0), "maoR": (0, 0, 0), "abre": 0.0,
          "pescoco2": 0.0, "cabeca2": 0.0, "virar2": 0.0, "torcer2": 0.0, "boca2": 0.0}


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
    if "c_Neck" in esq.i:  # segunda cabeça: canais próprios, com o sufixo 2
        p.girar("c_Neck", X, c["pescoco2"]); p.girar("c_Neck", (0, 0, 1), c["virar2"] * 0.5)
        p.girar("c_Head", X, c["cabeca2"]); p.girar("c_Head", (0, 0, 1), c["virar2"] * 0.5); p.girar("c_Head", (0, 1, 0), c["torcer2"])
        p.girar("c_Jaw", X, c["boca2"])
    for k, n in enumerate(("b_Tail01", "b_Tail02", "b_Tail03", "b_Tail04")):
        p.girar(n, X, -c["cauda"] * (0.5 if k == 0 else 0.25)); p.girar(n, (0, 0, 1), c["abanar"] * (0.4 + 0.3 * k))
    rep = lambda n: esq.repouso[esq.i[n]].to_translation()
    for lado, sinal in (("Left", 1), ("Right", -1)):
        f = f"b_{lado}"
        solta = Vector(c["maos"]) + (Vector(c["maoR"]) if sinal < 0 else Vector())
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


def passada(esq, quem):
    """Velocidade em que a pata no chão não patina: é o que o jogo usa para acertar o ritmo."""
    for nome in (CORRER, ANDAR):
        v = []
        poses = esq.clipes[nome]
        for osso in ("b_LeftHand01", "b_RightHand01", "b_LeftFoot02", "b_RightFoot02"):
            zs = [p.em(osso).z for p in poses]
            lim = min(zs) + 0.25 * (max(zs) - min(zs))
            v += [(b.em(osso).y - a.em(osso).y) * QPS for a, b, z in zip(poses, poses[1:], zs) if z < lim and b.em(osso).y > a.em(osso).y]
        print(f"PASSADA {quem} {nome}: {np.median(v):.2f} m/s")


# --- Esqueleto de quem é esculpido ---

LOBO_OSSOS = {  # o do 3D Wolf, que os clipes já conhecem; só o lado esquerdo
    "b_Hip": (None, (0, 1.12, 1.64)), "b_Spine01": ("b_Hip", (0, 0.94, 1.95)), "b_Spine02": ("b_Spine01", (0, 0.4, 1.95)),
    "b_Spine03": ("b_Spine02", (0, -0.22, 1.89)), "b_Neck": ("b_Spine03", (0, -0.8, 1.91)), "b_Head": ("b_Neck", (0, -1.11, 2.45)), "b_Jaw": ("b_Head", (0, -1.36, 2.43)),
    "b_LeftUpperArm": ("b_Spine03", (0.27, -0.69, 1.56)), "b_LeftForeArm": ("b_LeftUpperArm", (0.27, -0.49, 0.94)), "b_LeftHand01": ("b_LeftForeArm", (0.27, -0.53, 0.27)),
    "b_LeftHand02": ("b_LeftHand01", (0.28, -0.64, 0.06)), "b_LeftHand03": ("b_LeftHand02", (0.30, -0.92, 0.05)),
    "b_LeftLeg01": ("b_Hip", (0.28, 1.12, 1.81)), "b_LeftLeg02": ("b_LeftLeg01", (0.29, 1.19, 1.09)), "b_LeftFoot01": ("b_LeftLeg02", (0.25, 1.65, 0.55)),
    "b_LeftFoot02": ("b_LeftFoot01", (0.29, 1.43, 0.16)), "b_LeftFoot03": ("b_LeftFoot02", (0.34, 1.20, 0.10)),
    "b_Tail01": ("b_Hip", (0, 1.42, 2.0)), "b_Tail02": ("b_Tail01", (0, 2.02, 1.83)), "b_Tail03": ("b_Tail02", (0, 2.67, 1.89)), "b_Tail04": ("b_Tail03", (0, 3.28, 1.8))}


def esqueleto_de_patas(lugares, escala, outros=None):
    """`lugares`: onde fica cada osso, no que difere do lobo. `outros`: ossos a mais, no formato de LOBO_OSSOS."""
    todos = {**{n: (pai, lugares.get(n, p)) for n, (pai, p) in LOBO_OSSOS.items()}, **(outros or {})}
    for n, (pai, p) in list(todos.items()):
        if "Left" in n:
            todos[n.replace("Left", "Right")] = (pai.replace("Left", "Right"), (-p[0], p[1], p[2]))
    nomes = []

    def visitar(n):
        if n not in nomes:
            if todos[n][0]:
                visitar(todos[n][0])
            nomes.append(n)
    for n in todos:
        visitar(n)
    return Esqueleto(nomes, [nomes.index(todos[n][0]) if todos[n][0] else None for n in nomes], [Matrix.Translation(Vector(todos[n][1]) * escala) for n in nomes])
