"""Redcap Goblin, sobre o goblin do cdmir (OpenGameArt, CC0): cabeça e mãos maiores, pele repintada, botas de
ferro, trapos, o gorro encharcado de sangue e a foice. Correr, respirar e morrer são os de origem, assados
nos ossos de deformação; erguer a foice, cortar e cambalear são feitos aqui.

blender ... --python redcap.py -- <pasta dos modelos baixados> <pasta de saída>"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from comum import *

ORIGEM, SAIDA = argumentos()[:2]
U = 0.110  # o goblin de origem tem 12 unidades de altura
DEDOS = [f"{d}_{k}_R" for d in ("index", "pinky", "thumb") for k in (1, 2, 3)]
PELE, GORRO, SANGUE, ACO, MADEIRA, TRAPO, DENTE, FERRO = range(1, 9)


# --- Pose ---

class Corpo:
    def __init__(self, esq, base):
        self.esq, self.base = esq, base
        rep = lambda n: esq.repouso[esq.i[n]].to_translation()
        # Empunhadura em repouso: o cabo vai do mindinho ao indicador; o fio olha para a palma.
        self.cabo = (rep("index_1_R") - rep("pinky_1_R")).normalized()
        mao = (rep("index_2_R") + rep("pinky_2_R")) / 2 - rep("hand_R")
        self.fio = (mao - self.cabo * mao.dot(self.cabo)).normalized()
        self.palma = rep("hand_R") + mao * 0.62 + self.cabo.cross(self.fio) * 0.0
        self.eixos = self._eixos(self.cabo, self.fio)
        # Lado para o qual os dedos fecham: o que traz o indicador para perto do polegar.
        self.fecha = min((1, -1), key=lambda s: ((Matrix.Rotation(math.radians(60 * s), 4, self.cabo) @ (rep("index_3_R") - rep("index_1_R"))) + rep("index_1_R") - rep("thumb_2_R")).length)

    @staticmethod
    def _eixos(cabo, fio):
        a = Vector(cabo).normalized(); b = Vector(fio); b = (b - a * b.dot(a)).normalized()
        return Matrix((a, b, a.cross(b))).transposed()

    def empunhar(self, p, cabo, fio):
        """Vira a mão direita para o cabo e o fio apontarem para onde se pede, com os dedos fechados."""
        giro = (self._eixos(cabo, fio) @ self.eixos.inverted()).to_quaternion()
        k = self.esq.i["hand_R"]
        p.quat("hand_R", giro @ self.esq.repouso[k].to_quaternion() @ p.g[k].to_quaternion().inverted())
        m = p.g[k] @ self.esq.repouso[k].inverted()
        for d in DEDOS:
            p.g[self.esq.i[d]] = m @ self.esq.repouso[self.esq.i[d]]
        eixo = m.to_3x3() @ self.cabo
        for d in DEDOS:
            p.girar(d, eixo, self.fecha * (-25 if d.startswith("thumb") else 62 if "_1_" in d else 70))

    def em(self, c):
        """Mãos medidas a partir do ombro, pés a partir de onde pisam parados; +frente, +alto, +para fora."""
        p = self.base.copia()
        pes = {l: p.em("foot_" + l) for l in "LR"}
        p.mover("spine1", (0, -c["frente"] * U, c["alto"] * U))
        for n, k in (("spine2", 0.35), ("spine3", 0.35), ("spine4", 0.3)):
            p.girar(n, (1, 0, 0), c["curva"] * k); p.girar(n, (0, 0, 1), c["torcer"] * k); p.girar(n, (0, 1, 0), c["tombar"] * k)
        p.girar("neck", (1, 0, 0), c["cab_x"] * 0.4); p.girar("head", (1, 0, 0), c["cab_x"] * 0.6)
        p.girar("head", (0, 0, 1), c["cab_z"] - c["torcer"] * 0.8); p.girar("head", (0, 1, 0), c["cab_y"])
        for l, s in (("L", 1), ("R", -1)):
            d = Vector(c["pe" + l])
            p.ik("upperleg_" + l, "lowerleg_" + l, "foot_" + l, pes[l] + Vector((s * d.x, -d.y, d.z)) * U, (s * 0.35, -1, 0))
            m = Vector(c["mao" + l])
            p.ik("upperarm_" + l, "forearm_" + l, "hand_" + l, p.em("upperarm_" + l) + Vector((s * m.x, -m.y, m.z)) * U, (s * 0.8, 0.8, -0.5), False)
        self.empunhar(p, c["cabo"], c["fio"])
        return p

    def clipe(self, chaves, duracao, mexer=None):
        saida = []
        for k in range(round(duracao * QPS) + 1):
            c = dict(entre_chaves(chaves, k / QPS))
            if mexer:
                c = mexer(c, k / QPS)
            saida.append(self.em(c))
        return saida


# A arma sobe por trás da cabeça e para ali: é a pose que avisa.
GUARDA = {"frente": 0.0, "alto": -0.7, "curva": 12.0, "torcer": -8.0, "tombar": 0.0, "cab_x": -14.0, "cab_y": 0.0, "cab_z": 0.0,
          "maoR": (1.0, 0.9, -1.7), "maoL": (0.9, 1.6, -1.5), "cabo": (-0.35, -0.75, 0.6), "fio": (0.55, -0.6, -0.55), "peL": (0.3, 0.6, 0), "peR": (0.4, -0.5, 0)}

ARMADO = {**GUARDA, "frente": -0.7, "alto": -1.5, "curva": -6.0, "torcer": -42.0, "tombar": 8.0, "cab_x": -6.0, "cab_y": -14.0,
          "maoR": (1.5, -0.7, 2.3), "maoL": (0.7, 2.3, 0.2), "cabo": (-0.25, 0.25, 0.95), "fio": (0.15, -1.0, 0.2), "peL": (0.5, 1.3, 0), "peR": (0.7, -1.4, 0)}
FOICADA = [(0.16, {"frente": 0.6, "alto": -0.7, "curva": 14.0, "torcer": -5.0, "tombar": 0.0, "maoR": (0.8, 2.0, 1.9), "cabo": (-0.1, -0.75, 0.65), "fio": (0.3, -0.5, -0.8), "maoL": (1.3, 0.6, -0.6), "peR": (0.5, 0.4, 0.5)}),
           (CONTATO, {"frente": 1.6, "alto": -1.5, "curva": 32.0, "torcer": 34.0, "cab_x": -24.0, "cab_y": 8.0, "maoR": (-0.6, 2.7, -0.7), "cabo": (0.35, -0.9, -0.15), "fio": (0.75, 0.1, -0.65), "maoL": (1.9, -0.8, -0.4), "peR": (0.4, 2.2, 0)}),
           (0.38, {"torcer": 58.0, "alto": -1.9, "maoR": (-1.6, 1.5, -1.5), "cabo": (0.95, -0.25, -0.2), "fio": (0.1, 0.9, -0.3), "maoL": (1.8, -1.4, 0.2)}),
           (0.62, {"torcer": 52.0, "alto": -1.8})]


def animar(esq, arm, nome="redcap", guarda=GUARDA, armado=ARMADO, golpe=FOICADA, ajustar=None):
    """`ajustar(pose)` leva cada pose de origem para o corpo de quem mudou de proporção."""
    ler = lambda a: {b.name: limpa(a.matrix_world @ b.matrix, U) for b in a.pose.bones}

    def de_origem(acao, de, ate, dur):
        n = round(dur * QPS)
        brutas = assar(arm, acao, [de + (ate - de) * k / n for k in range(n + 1)], ler)
        poses = [Pose(esq, [h.get(o, Matrix()) for o in esq.nomes]) for h in brutas]
        for p in poses if ajustar else ():
            ajustar(p)
        return poses
    gorros = [g for g in ("gorro1", "gorro2") if g in esq.i]
    parado = de_origem("Stand", 0, 0, 1 / QPS)[0]
    for k, n in enumerate(esq.nomes):  # o gorro não existe na origem
        if n.startswith("gorro"):
            parado.g[k] = parado.g[esq.i["head"]] @ esq.repouso[esq.i["head"]].inverted() @ esq.repouso[k]
    corpo = Corpo(esq, parado)

    def completar(poses):
        for p in poses:
            m = p.g[esq.i["head"]] @ esq.repouso[esq.i["head"]].inverted()
            for g in gorros:
                p.g[esq.i[g]] = m @ esq.repouso[esq.i[g]]
        return poses

    def respirar(c, t):
        a = math.tau * t / 2.4
        c["alto"] += 0.10 * math.sin(a); c["curva"] += 2.5 * math.sin(a - 0.5); c["cab_z"] += 14 * math.sin(a / 1.0) * abs(math.sin(a / 2)); c["cab_y"] += 6 * math.sin(a + 1)
        c["maoR"] = Vector(c["maoR"]) + Vector((0, 0.12, 0.22)) * math.sin(a - 0.7); c["maoL"] = Vector(c["maoL"]) + Vector((0.1, 0.1, 0.2)) * math.sin(a + 0.6)
        return c
    esq.clipes[IDLE] = corpo.clipe([(0, guarda)], 2.4, respirar)

    # A corrida de origem salta de perna aberta, com as mãos moles: os braços são refeitos.
    corrida = completar(de_origem("Run", 0, 32, 0.6))
    for k, p in enumerate(corrida):
        a = math.tau * k / (len(corrida) - 1)
        p.girar("spine2", (1, 0, 0), 16); p.girar("spine3", (1, 0, 0), 12); p.girar("neck", (1, 0, 0), -12); p.girar("head", (1, 0, 0), -14)
        p.girar("spine3", (0, 0, 1), 12 * math.cos(a))
        ombro = p.em("upperarm_R")
        p.ik("upperarm_R", "forearm_R", "hand_R", ombro + Vector((-1.3, 1.5 + 0.5 * math.cos(a), -1.3 + 0.25 * math.sin(2 * a))) * U, (-0.9, 0.5, 0.3), False)
        corpo.empunhar(p, (-0.45, 0.55, 0.65), (-0.2, 0.6, -0.7))
        ombro = p.em("upperarm_L")
        p.ik("upperarm_L", "forearm_L", "hand_L", ombro + Vector((0.5, -1.9 + 0.7 * math.cos(a), -0.7 + 0.3 * math.sin(2 * a))) * U, (0.9, 0.5, -0.3), False)
    corrida[-1] = corrida[0].copia()
    esq.clipes[CORRER] = corrida

    def tremer(c, t):
        k = suave((t - 0.2) / 0.2)
        c["maoR"] = Vector(c["maoR"]) + Vector((0, 0.08, 0.10)) * k * math.sin(t * 44); c["cab_y"] += 4 * k * math.sin(t * 38)
        return c
    esq.clipes[ARMAR] = corpo.clipe([(0, guarda), (0.24, armado), (1.5, {**armado, "alto": -1.7})], 1.5, tremer)
    esq.clipes[GOLPE] = corpo.clipe([(0.0, armado), *golpe, (0.95, {**guarda})], 0.95)
    esq.clipes[DOR] = corpo.clipe([
        (0, guarda), (0.09, {"frente": -1.0, "alto": -1.0, "curva": -26.0, "torcer": 26.0, "tombar": -12.0, "cab_x": -26.0, "cab_y": 20.0, "maoR": (2.2, 0.6, 0.4), "maoL": (2.0, 1.2, 0.9), "cabo": (-0.7, -0.2, 0.7), "fio": (0.3, -0.9, 0.0)}),
        (0.45, guarda)], 0.45)

    def bambo(c, t):
        a = math.tau * t / 1.2
        c["torcer"] += 16 * math.sin(a); c["tombar"] += 14 * math.cos(a); c["cab_y"] += 20 * math.sin(a + 0.6); c["cab_z"] += 16 * math.cos(a)
        return c
    esq.clipes[TONTO] = corpo.clipe([(0, {**guarda, "alto": -1.6, "curva": 30.0, "cab_x": 12.0, "maoR": (0.8, 0.8, -2.8), "maoL": (0.7, 1.0, -2.8), "cabo": (-0.2, -0.95, -0.25), "fio": (0.6, 0, -0.8), "peL": (0.8, 0.7, 0), "peR": (0.9, -0.5, 0)})], 1.2, bambo)
    queda = completar(de_origem("Die", 2, 50, 1.25))
    for k, p in enumerate(queda):
        c = p.g[esq.i["hand_R"]] @ esq.repouso[esq.i["hand_R"]].inverted()
        chao = suave(k / len(queda) * 1.6)
        corpo.empunhar(p, (c.to_3x3() @ corpo.cabo).lerp(Vector((-0.8, -0.6, 0.05)), chao), (c.to_3x3() @ corpo.fio).lerp(Vector((0.6, -0.8, 0.0)), chao))
        for g in gorros:  # deitado, o pano escorre para o chão
            p.girar(g, (1, 0, 0), -38 * chao)
        # A cabeça maior apoia antes e deixaria as pernas no ar: o corpo inteiro tomba até deitar.
        peito = p.em("spine4")
        deita = Matrix.Translation(peito) @ Matrix.Rotation(math.radians(-17 * suave((k / len(queda) - 0.5) / 0.35)), 4, "X") @ Matrix.Translation(-peito)
        p.g = [deita @ g for g in p.g]
    esq.clipes[MORTE] = queda

    # O gorro chega sempre um pouco depois da cabeça.
    for clipe, poses in esq.clipes.items():
        if clipe == MORTE or not gorros:
            continue
        laco = clipe in (IDLE, CORRER, TONTO)
        ang = Vector((0, 0)); vel = Vector((0, 0)); ant = poses[0].em("gorro2")
        for volta in range(3 if laco else 1):
            for p in poses[:-1] if laco else poses:
                agora = p.em("gorro2"); d = (agora - ant) * QPS; ant = agora
                alvo = Vector((max(min(d.z * 26 - d.y * 10, 34), -34), max(min(-d.x * 24, 30), -30)))
                vel += ((alvo - ang) * 260 - vel * 20) / QPS; ang += vel / QPS
                if volta == (2 if laco else 0):
                    for g, k in (("gorro1", 0.5), ("gorro2", 0.9)):
                        p.girar(g, (1, 0, 0), ang.x * k); p.girar(g, (0, 1, 0), ang.y * k)
        if laco:
            poses[-1] = poses[0].copia()
    v = []
    for o in ("foot_L", "foot_R"):
        zs = [p.em(o).z for p in corrida]; lim = min(zs) + 0.25 * (max(zs) - min(zs))
        v += [(b.em(o).y - a.em(o).y) * QPS for a, b, z in zip(corrida, corrida[1:], zs) if z < lim and b.em(o).y > a.em(o).y]
    print(f"PASSADA {nome} {CORRER}: {np.median(v):.2f} m/s")
    return corpo


# --- Peças ---

def vestir(m, esq, corpo, centro, ate):
    cab = {"head": 1.0}
    achar = raio_no_corpo(m)
    peso = m.pesos_de(len(m.v))
    sorte = np.random.default_rng(5)
    # Gorro: boca na testa, acima das orelhas; sobe, dobra para trás e termina em ponta caída.
    raio = []
    for k in range(16):
        a = math.tau * k / 16
        p, _ = achar(centro, centro + Vector((math.sin(a), -math.cos(a), 0)))
        raio.append((p - centro).length if p else 0)
    lx = 0.5 * (raio[4] + raio[12]); ly = 0.5 * (raio[0] + raio[8]); meio = centro + Vector((0, -(raio[0] - raio[8]) * 0.5, 0))
    lx = min(lx, ly * 1.05)
    print(f"cranio {lx / U:.2f} {ly / U:.2f}")
    c = lambda y, z: meio + Vector((0, y, z)) * U
    peso_gorro = lambda p: (lambda k1, k2: {n: w for n, w in (("head", 1 - k1), ("gorro1", k1 - k2), ("gorro2", k2)) if w > 0.001})(
        suave((p.y - meio.y - 0.5 * U) / (1.4 * U)), suave((p.y - meio.y - 2.0 * U) / (1.2 * U)))
    f = 1.10
    m.tubo([c(0.15, -0.05), c(0.18, 0.55), c(0.30, 1.15), c(0.75, 1.75), c(1.5, 2.15), c(2.4, 2.05), c(3.15, 1.4), c(3.5, 0.45), c(3.55, -0.35)],
           [(lx * f, ly * f), (lx * 1.08, ly * 1.08), (lx * 0.97, ly * 0.97), (lx * 0.80, ly * 0.78), (lx * 0.60, ly * 0.58), (lx * 0.43, ly * 0.42), (lx * 0.30, ly * 0.30), (lx * 0.19, ly * 0.19), (0, 0)],
           GORRO, peso_gorro, lados=12, casas=[GORRO, GORRO, GORRO, GORRO, GORRO, 9, 9, SANGUE])
    # Barra enrolada e pesada de sangue.
    m.tubo([c(0.12, -0.32), c(0.12, -0.10), c(0.16, 0.22), c(0.18, 0.42)], [(lx * 1.12, ly * 1.12), (lx * 1.27, ly * 1.25), (lx * 1.25, ly * 1.23), (lx * 1.06, ly * 1.06)], 9, cab, lados=14)
    for k in range(15):
        a = math.tau * (k + 0.3) / 15
        b = c(0.12, -0.2) + Vector((math.sin(a) * lx * 1.2, -math.cos(a) * ly * 1.18, 0))
        frente = math.cos(a) > 0.55
        tam = (0.55 if frente else sorte.uniform(0.8, 1.7)) * U
        m.mecha(b, (math.sin(a) * 0.12, -math.cos(a) * 0.12, -1), tam, 0.17 * U * (0.7 if frente else 1.3), SANGUE if k % 3 else 9, cab, 0.0, lateral=(math.cos(a), math.sin(a), 0), grossura=0.6)
    m.tubo([c(3.55, -0.2), c(3.6, -0.55), c(3.6, -0.95)], [(0.10 * U, 0.10 * U), (0.2 * U, 0.2 * U), (0, 0)], SANGUE, {"gorro2": 1.0}, lados=6)
    # O pano ensopado: manchas escuras que escorrem da dobra, coladas no gorro.
    sobe = raio_no_corpo(m)
    for k in range(13):
        a = math.tau * (k + 0.4 * (k % 3)) / 13
        d = Vector((math.sin(a), -math.cos(a), 0))
        o = c(0.3, sorte.uniform(0.9, 1.5))
        p, nn = sobe(o + d * 5 * U, o)
        if p:
            m.mecha(p - nn * 0.05 * U, Vector((d.x * 0.22, d.y * 0.22, -1)), sorte.uniform(0.7, 1.15) * U, sorte.uniform(0.2, 0.34) * U, 9 if k % 4 else SANGUE, cab, 0.0, lateral=(d.y, -d.x, 0), grossura=0.3, pele=nn)
    # Cachecol de trapos e saiote rasgado.
    pes = esq.repouso[esq.i["spine4"]].to_translation()
    for volta, (dz, abre, n, cor) in enumerate(((0.15, 1.0, 11, TRAPO), (-0.35, 1.25, 12, 9))):
        for k in range(n):
            a = math.tau * (k + 0.5 * volta) / n
            d = Vector((math.sin(a), -math.cos(a), -0.1))
            p, nn = achar(pes + Vector((0, -0.1, dz)) * U + d * 5 * U, pes + Vector((0, -0.1, dz)) * U)
            if p:
                m.mecha(p + nn * 0.08 * U, nn * 0.5 + Vector((d.x * 0.5, d.y * 0.5, -1.1)), sorte.uniform(1.0, 1.7) * U * abre, 0.42 * U, cor, peso(p), 0.0, lateral=nn.cross(Vector((0, 0, 1))), grossura=0.28, pele=nn)
    bacia = esq.repouso[esq.i["spine1"]].to_translation()
    for k in range(16):
        a = math.tau * (k + 0.5) / 16
        d = Vector((math.sin(a), -math.cos(a), 0)); o = bacia + Vector((0, 0.15, 0.15)) * U
        p, nn = achar(o + d * 6 * U, o)
        if p:
            m.mecha(p + nn * 0.05 * U, Vector((d.x * 0.25, d.y * 0.25, -1)), sorte.uniform(1.3, 2.3) * U, 0.40 * U, TRAPO if k % 3 else 9, {"spine1": 1.0} if abs(d.x) < 0.5 else {"spine1": 0.5, "upperleg_L" if d.x > 0 else "upperleg_R": 0.5}, 0.0, lateral=(d.y, -d.x, 0), grossura=0.25, pele=nn)
    # Foice.
    a, b = corpo.cabo, corpo.fio
    o = corpo.palma
    mao = {"hand_R": 1.0}
    m.tubo([o - a * 1.5 * U, o - a * 1.35 * U, o + a * 1.0 * U, o + a * 3.1 * U], [(0.2 * U, 0.2 * U), (0.14 * U, 0.14 * U), (0.13 * U, 0.13 * U), (0.15 * U, 0.15 * U)], MADEIRA, mao, lateral=b, lados=6, fecha=True)
    m.tubo([o + a * 2.7 * U, o + a * 2.85 * U, o + a * 3.35 * U, o + a * 3.5 * U], [(0.2 * U, 0.2 * U), (0.26 * U, 0.26 * U), (0.26 * U, 0.26 * U), (0.12 * U, 0.12 * U)], FERRO, mao, lateral=b, lados=6, fecha=True)
    R = 2.3
    eixo = o + a * (3.1 - 0.2) * U + b * R * U  # centro do arco
    pts, lar, lat = [], [], []
    for k in range(10):
        t = k / 9
        ang = math.radians(180 - 195 * t)
        fora = b * math.cos(ang) + a * math.sin(ang)
        r = R * (1.0 - 0.10 * t)
        pts.append(eixo + fora * r * U); lat.append(fora)
        larg = 0.30 + 0.36 * math.sin(math.pi * min(t * 1.25, 1.0)) if t < 0.8 else 0.30 * (1 - t) / 0.2
        lar.append((larg * U, 0.055 * U) if k < 9 else (0, 0))
    m.tubo(pts, lar, ACO, mao, lateral=lat, lados=6)


def rosto(m, esq, centro):
    """Sorriso largo de dentes tortos: é o que o separa do goblin comum mesmo de longe."""
    cab = {"head": 1.0}
    achar = raio_no_corpo(m)
    boca = []
    for k in range(9):
        t = k / 8 * 2 - 1
        x, z = t * 0.98, -1.30 + 0.34 * t * t
        alvo = centro + Vector((x * 0.55, 0, z)) * U
        p, n = achar(alvo + Vector((x * 0.9, -6, 0)) * U, alvo)
        if p:
            boca.append((p, n))
    if len(boca) > 4:
        pts = [p + n * 0.02 * U for p, n in boca]
        m.tubo(pts, [(0.0 if k in (0, len(pts) - 1) else 0.17 * U, 0.07 * U) for k in range(len(pts))], 10, cab, lateral=(0, 0, 1), lados=5)
        for k, (p, n) in enumerate(boca[1:-1]):
            for baixo in (0, 1):
                q = p + n * 0.07 * U + Vector((0.09 * (baixo * 2 - 1), 0, 0.15 if not baixo else -0.15)) * U
                tam = (0.34 if (k + baixo) % 2 else 0.24) * U * (-1 if not baixo else 1)
                m.tubo([q, q + Vector((0, 0, tam * 0.5)), q + Vector((0, 0, tam))], [(0.10 * U, 0.06 * U), (0.07 * U, 0.05 * U), (0, 0)], DENTE, cab, lados=4)


def proporcao(m, esq):
    """Cabeça, orelhas e mãos maiores; canela e pé engrossados viram bota."""
    def aumentar(osso, nomes, k):
        c = np.array(esq.repouso[esq.i[osso]].to_translation())
        for i, p in enumerate(m.pesos):
            w = sum(v for n, v in p.items() if n in nomes) / (sum(p.values()) or 1)
            if w > 0:
                m.v[i] = c + (m.v[i] - c) * (1 + (k - 1) * w)
        for n in nomes:
            if n != osso:
                r = esq.repouso[esq.i[n]]
                esq.repouso[esq.i[n]] = Matrix.Translation(Vector(c) + (r.to_translation() - Vector(c)) * k) @ r.to_quaternion().to_matrix().to_4x4()
    aumentar("head", ("head",), 1.34)
    for l in "LR":
        aumentar("hand_" + l, tuple(n for n in esq.nomes if n.endswith("_" + l) and n.split("_")[0] in ("hand", "index", "pinky", "thumb")), 1.18)


def gerar():
    abrir(ORIGEM + "/oga_goblin-1/goblin-FINAL.blend")
    arm = bpy.data.objects["Armature"]
    pai = {"foot_L": "lowerleg_L", "foot_R": "lowerleg_R"}
    esq = ler_esqueleto(arm, U, pai)
    img = bpy.data.images["gobli-tex"]
    m = Malha()
    partes = []
    for nome in ("Body", "Belt", "Cloth", "Tooth", "Ear"):
        a = len(m.f); m.de_objeto(bpy.data.objects[nome], U, esq); partes.append((nome, a, len(m.f)))
    botas(m, esq, partes[0][2])
    a = len(m.f); calcar(m); partes.append(("Bota", a, len(m.f)))
    ate = len(m.f)
    a = len(m.f); m.de_objeto(bpy.data.objects["Eyes"], U, esq)
    for k in range(a, len(m.f)):
        m.mat[k] = 1
    proporcao(m, esq)
    cabeca = esq.repouso[esq.i["head"]].to_translation()
    antigas = m.uv[:ate]
    novas = desdobrar(m, ate)
    tela = Tela(m, novas, ate, antigas)
    olhos = np.array([m.v[i] for f in m.f[ate:] for i in f])
    centro = Vector((0, cabeca.y - 0.25 * U, olhos[:, 2].max() + 0.42 * U))
    cores, paleta = pintar(tela, tela.original(img), partes, esq, centro, olhos)
    m.uv[:ate] = novas
    # Ossos do gorro, para ele balançar.
    for n, p, y, z in (("gorro1", "head", 1.2, 2.0), ("gorro2", "gorro1", 2.7, 1.8)):
        esq.nomes.append(n); esq.pais.append(esq.i[p]); esq.repouso.append(Matrix.Translation(centro + Vector((0, y, z)) * U)); esq.i[n] = len(esq.nomes) - 1
    novo = Esqueleto(esq.nomes, esq.pais, esq.repouso)
    corpo = animar(novo, arm)
    rosto(m, novo, centro)
    vestir(m, novo, corpo, centro, ate)
    correias(m)
    assentar(novo, m, ate)
    tex = tela.fechar(cores, paleta, "redcap_tex", SAIDA)
    exportar("redcap", novo, m, tex, SAIDA, "ffd21f")


def calcar(m):
    """Bota de couro surrado: cano que amassa, sola grossa, bico gasto e arrebitado."""
    m.pes = []
    for l, s in (("L", 1), ("R", -1)):
        pe = np.array([v for v, p in zip(m.v, m.pesos) if v[2] < 1.3 * U and v[0] * s > 0 and ("foot_" + l in p or "toe_" + l in p)])
        x0, y0, _ = pe.min(0); x1, y1, _ = pe.max(0)
        xm, la, co = (x0 + x1) / 2, (x1 - x0) / 2, y1 - y0
        m.pes.append((l, s, xm, la, y0, co))
        q = lambda f, z: Vector((xm, y0 + co * f, z * U))
        pe_ = {"foot_" + l: 1.0}; dedo = {"foot_" + l: 0.35, "toe_" + l: 0.65}
        peso = lambda p: dedo if p.y < y0 + co * 0.4 else pe_
        # Peito do pé com rugas, do tornozelo ao bico.
        m.tubo([q(0.86, 0.98), q(0.70, 0.90), q(0.62, 0.80), q(0.50, 0.68), q(0.42, 0.62), q(0.28, 0.56), q(0.10, 0.54), q(-0.06, 0.62), q(-0.17, 0.86)],
               [(la * 0.70, 0.42 * U), (la * 0.98, 0.50 * U), (la * 0.90, 0.44 * U), (la * 1.06, 0.50 * U), (la * 0.97, 0.43 * U), (la * 1.12, 0.48 * U), (la * 1.06, 0.44 * U), (la * 0.70, 0.30 * U), (0, 0)], 0, peso, lados=10)
        # Sola: passa um dedo para fora e levanta na ponta.
        m.tubo([q(0.98, 0.14), q(0.92, 0.13), q(0.60, 0.13), q(0.45, 0.13), q(0.18, 0.13), q(-0.04, 0.20), q(-0.15, 0.46)],
               [(0, 0), (la * 0.78, 0.13 * U), (la * 0.90, 0.12 * U), (la * 1.06, 0.12 * U), (la * 1.20, 0.13 * U), (la * 0.84, 0.12 * U), (la * 0.25, 0.08 * U)], 0, peso, lados=6, fecha=True)


def correias(m):
    """Abraçam a seção da bota, que calcar já conhece."""
    for l, s, xm, la, y0, co in m.pes:
        for f, z, rx, rz in ((0.50, 0.68, 1.06, 0.50), (0.72, 0.90, 0.98, 0.50)):
            arco = lambda a, sai: Vector((xm + math.sin(a) * (la * rx + sai), y0 + co * f, (z + math.cos(a) * rz) * U + math.cos(a) * sai))
            m.tubo([arco(math.radians(-112 + 224 * k / 8), 0.03 * U) for k in range(9)], [(0.13 * U, 0.06 * U)] * 9, 11, {"foot_" + l: 1.0}, lateral=(0, 1, 0), lados=4)
            fiv = arco(math.radians(52 * s), 0.08 * U)
            m.tubo([fiv + Vector((0, -0.15 * U, 0)), fiv + Vector((0, 0.15 * U, 0))], [(0.13 * U, 0.07 * U)] * 2, FERRO, {"foot_" + l: 1.0}, lateral=(0.8 * s, 0, -0.6), lados=4, fecha=True)


def botas(m, esq, faces):
    usados = sorted({i for f in m.f[:faces] for i in f})
    v = np.array(m.v); n = np.zeros_like(v)
    for f in m.f[:faces]:
        c = np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]])
        for i in f:
            n[i] += c
    n /= np.linalg.norm(n, axis=1)[:, None] + 1e-12
    for i in usados:
        z = v[i][2] / U
        k = (1.0 if z < 1.35 else 0.0) * 0.20 + (0.22 if 1.35 <= z < 2.0 else 0.0)
        m.v[i] = v[i] + n[i] * k * U
        if m.v[i][2] < 0.02 * U:
            m.v[i][2] = 0.02 * U


def pintar_couro(c, t, partes, n1, n2, n3):
    P, N = t.P / U, t.N
    corpo = t.F < partes[0][2]
    # Couro: marrom gasto, claro onde dobra e bate, remendo costurado, lama na sola e respingo de sangue.
    couro = (corpo & (P[:, 2] < 2.05)) | ((t.F >= partes[-1][1]) & (t.F < partes[-1][2]))
    c[couro] = rgb("5a3a26"); c[couro & (n1 > 0.66)] = rgb("4d3021")
    c[couro & (P[:, 1] < P[couro, 1].min() + 0.75 + (n3 - 0.5) * 0.7)] = rgb("7c5838")
    c[couro & (N[:, 2] > 0.6) & (n2 > 0.66)] = rgb("7a5536")
    risco = ruido(np.stack([P[:, 0] * 3, P[:, 1] * 16, P[:, 2] * 3], 1), 9)
    c[couro & (risco > 0.80)] = rgb("35201a")
    remendo = couro & (P[:, 0] > 0) & (np.abs(P[:, 1] + 0.2) < 0.34) & (np.abs(P[:, 2] - 0.72) < 0.24) & (N[:, 0] > 0.2)
    c[remendo] = rgb("6b5148"); c[remendo & (np.abs(P[:, 2] - 0.72) > 0.19) & (np.mod(P[:, 1] * 7, 1) < 0.5)] = rgb("d0b98c")
    c[couro & (P[:, 2] > 1.72 + (n3 - 0.5) * 0.3)] = rgb("8f6f4c"); c[couro & (np.abs(P[:, 2] - 1.66) < 0.05)] = rgb("2c1a16")
    c[couro & (P[:, 2] < 0.30)] = rgb("2b1d19"); c[couro & (P[:, 2] < 0.44 + (n2 - 0.5) * 0.4) & (P[:, 2] > 0.28)] = rgb("75604a")


def pintar_rosto(c, t, partes, centro, olhos, sombra, lum, nariz_=("a98a66", "8a5a4a"), orelha="a0524a"):
    P, N = t.P / U, t.N
    corpo, ax = t.F < partes[0][2], np.abs(P[:, 0])
    # Cabeça: orelha por dentro, olheira funda, nariz e faces avermelhados, queixo sujo.
    cab = corpo & (P[:, 2] > centro.z / U - 2.9) & (P[:, 1] < 1.6)
    o = olhos / U
    for s in (-1, 1):
        e = o[o[:, 0] * s > 0].mean(0)
        d = np.sqrt(((P[:, 0] - e[0]) / 1.25) ** 2 + (P[:, 1] - e[1]) ** 2 * 0.4 + ((P[:, 2] - e[2]) / 0.9) ** 2)
        c[cab & (d < 0.66)] = sombra; c[cab & (d < 0.50)] = rgb("35202a")
    c[cab & (ax > 1.55) & (N[:, 1] < -0.25) & (lum < 0.47)] = rgb(orelha)
    nariz = cab & (P[:, 1] < o[:, 1].min() - 0.42)
    c[nariz] = rgb(nariz_[0]); c[nariz & (N[:, 2] < -0.1)] = rgb(nariz_[1])
    return cab


def pintar(t, velha, partes, esq, centro, olhos):
    P, N = t.P / U, t.N
    lum = velha.mean(1)
    pele, sombra, luz = rgb("93a06f"), rgb("65734f"), rgb("b7c08c")
    n1 = ruido(P * 1.3, 1); n2 = ruido(P * 4.0, 2); n3 = ruido(P * np.array([6, 6, 1.5]), 3)
    c = pele * np.ones((len(P), 1))
    # O relevo pintado na origem vira sombra chapada, e a barriga e o peito, um tom claro.
    c[lum + (n2 - 0.5) * 0.06 < 0.34] = sombra
    c[(N[:, 1] < -0.35) & (P[:, 2] > 5.8) & (P[:, 2] < 8.4) & (np.abs(P[:, 0]) < 1.2 + (n2 - 0.5) * 0.5)] = luz
    frac = np.zeros(len(P), bool)
    corpo = t.F < partes[0][2]
    # Mãos e antebraços sujos de sangue seco; ataduras no braço.
    ax = np.abs(P[:, 0])
    braco = corpo & (P[:, 2] < 8.6) & (P[:, 2] > 5.0) & (ax > 2.2)
    c[braco & (ax > 4.1 + (n3 - 0.5) * 1.4)] = rgb("6e1c1c")
    c[braco & (ax > 4.9 + (n3 - 0.5) * 1.0)] = rgb("43141a")
    faixa_braco = braco & (ax > 2.9) & (ax < 4.05)
    c[faixa_braco] = rgb("b8a88a"); c[faixa_braco & (np.mod(ax * 2.6 + P[:, 1] * 0.7, 1.0) < 0.16)] = rgb("6b5c48")
    c[faixa_braco & (n1 > 0.62)] = rgb("8a2a26")
    # Calça curta rasgada, ataduras na canela e botas de ferro.
    z = P[:, 2] + (n3 - 0.5) * 0.9
    calca = corpo & (z < 5.5) & (z > 2.7) & (ax < 2.6)
    c[calca] = rgb("4b3a34"); c[calca & (n1 > 0.58)] = rgb("3a2b2a"); c[calca & (z < 3.05)] = rgb("2b1f20")
    pintar_couro(c, t, partes, n1, n2, n3)
    c[((t.F < partes[0][2]) & (P[:, 2] < 2.05) | (t.F >= partes[-1][1])) & (ruido(P * 2.6, 12) > 0.90)] = rgb("6e1c1c")
    cab = pintar_rosto(c, t, partes, centro, olhos, sombra, lum)
    c[cab & (P[:, 2] < centro.z / U - 1.75 + (n3 - 0.5) * 0.5) & (N[:, 1] < -0.2)] = rgb("7c2a26")
    for nome, a, b in partes[1:]:
        f = (t.F >= a) & (t.F < b)
        cor = {"Belt": "3a2620", "Cloth": "5c1f22", "Tooth": "e9dcb8", "Ear": "d9a441"}.get(nome)
        if cor is None:
            continue
        c[f] = rgb(cor)
        if nome == "Cloth":
            c[f & (n3 > 0.55)] = rgb("431519")
    paleta = [("000000", "000000")] * 12
    paleta[PELE] = ("93a06f", "b7c08c"); paleta[GORRO] = ("8f1018", "b81c22"); paleta[SANGUE] = ("6a0810", "d01c24"); paleta[9] = ("470810", "6e0d16")
    paleta[ACO] = ("7f8b99", "e6edf2"); paleta[MADEIRA] = ("33231d", "5b4030"); paleta[TRAPO] = ("46332f", "6b4d42"); paleta[DENTE] = ("d9c48a", "fff3cf")
    paleta[FERRO] = ("4a4f5b", "767e8b"); paleta[11] = ("2b1a15", "4c3022"); paleta[10] = ("1c0a0e", "1c0a0e")
    return c, paleta


if __name__ == "__main__":
    gerar()
