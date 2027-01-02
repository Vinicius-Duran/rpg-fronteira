"""Rei Goblin, sobre o corpo grande de goblins.py (goblin do cdmir, OpenGameArt, CC0): pançudo e ereto, gola de
arminho, barba trançada com ouro e o machado-cetro, que ele apoia no chão parado e empunha com as duas mãos.
A coroa e o manto são postos pelo jogo (atores/rei_goblin.gd). Cada clipe guarda o nome, a duração e os instantes
do modelo que este substitui: os golpes são lidos por tempo em dados/monstros.json.

blender ... --python rei_goblin.py -- <pasta dos modelos baixados> <pasta de saída> rei_goblin"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from goblins import *

RUBI = 13
ESCALA = 2.35  # a mesma de atores/rei_goblin.tscn
CABO_BAIXO, MAO_ESQUERDA = 5.0, 3.0  # do punho direito até o pé do cabo e até a mão esquerda, em U


class CorpoDoRei(Corpo):
    """Além do que faz Corpo: `duas` leva a mão esquerda ao cabo, `giro` roda o corpo inteiro e `tomba` o derruba."""

    def __init__(self, esq, base):
        super().__init__(esq, base)
        rep = lambda n: esq.repouso[esq.i[n]].to_translation()
        self.cabo_l = (rep("index_1_L") - rep("pinky_1_L")).normalized()
        mao = (rep("index_2_L") + rep("pinky_2_L")) / 2 - rep("hand_L")
        self.palma_l = rep("hand_L") + mao * 0.62
        self.fecha_l = min((1, -1), key=lambda s: ((Matrix.Rotation(math.radians(60 * s), 4, self.cabo_l) @ (rep("index_3_L") - rep("index_1_L"))) + rep("index_1_L") - rep("thumb_2_L")).length)

    def _na(self, p, osso, ponto):
        k = self.esq.i[osso]
        return p.g[k] @ self.esq.repouso[k].inverted() @ Vector(ponto)

    def em(self, c):
        p = super().em(c)
        if c["duas"] > 0.01:
            d = Vector(c["cabo"]).normalized(); alvo = self._na(p, "hand_R", self.palma) - d * MAO_ESQUERDA * U
            ombro = p.em("upperarm_L"); solta = self._na(p, "hand_L", self.palma_l)
            alvo = solta.lerp(alvo, c["duas"])
            for _ in range(4):
                p.ik("upperarm_L", "forearm_L", "hand_L", p.em("hand_L") + alvo - self._na(p, "hand_L", self.palma_l), (0.9, 0.7, -0.5), False)
                k = self.esq.i["hand_L"]; agora = (p.g[k] @ self.esq.repouso[k].inverted()).to_3x3() @ self.cabo_l
                q = agora.rotation_difference(d if agora.dot(d) > 0 else -d)
                p.quat("hand_L", Quaternion().slerp(q, c["duas"]))
            k = self.esq.i["hand_L"]; eixo = (p.g[k] @ self.esq.repouso[k].inverted()).to_3x3() @ self.cabo_l
            for dedo in DEDOS:
                p.girar(dedo[:-1] + "L", eixo, c["duas"] * self.fecha_l * (-25 if dedo.startswith("thumb") else 55))
        if abs(c["giro"]) > 0.01:
            r = Matrix.Rotation(math.radians(c["giro"]), 4, "Z"); p.g = [r @ g for g in p.g]
        if abs(c["tomba"]) > 0.01:  # cai de costas, girando nos calcanhares
            pe = Vector((0, 0.12, 0)); r = Matrix.Translation(pe) @ Matrix.Rotation(math.radians(-c["tomba"]), 4, "X") @ Matrix.Translation(-pe); p.g = [r @ g for g in p.g]
        return p


# --- Poses ---

# De pé como quem manda: peito aberto, machado plantado ao lado, a outra mão no cinto.
REINA = {"frente": 0.0, "alto": -0.35, "curva": 2.0, "torcer": -6.0, "tombar": 0.0, "cab_x": -2.0, "cab_y": 0.0, "cab_z": 0.0, "duas": 0.0, "giro": 0.0, "tomba": 0.0,
         "maoR": (1.5, 1.3, -2.5), "maoL": (0.9, 0.9, -2.3), "cabo": (-0.10, -0.06, 1.0), "fio": (-0.8, -0.6, 0), "peL": (0.7, 0.5, 0), "peR": (0.7, -0.4, 0)}
LUTA = {**REINA, "alto": -1.0, "curva": 14.0, "torcer": -16.0, "cab_x": -14.0, "maoR": (0.3, 1.9, -1.3), "duas": 1.0, "cabo": (-0.25, -0.62, 0.75), "fio": (0.0, -0.8, -0.6), "peL": (0.8, 1.0, 0), "peR": (0.9, -1.0, 0)}
SENTADO = {**REINA, "frente": -2.75, "alto": -2.35, "curva": -4.0, "torcer": 0.0, "cab_x": 6.0, "maoR": (1.35, 1.9, -1.25), "maoL": (0.5, 2.0, -0.9), "cabo": (-0.03, 0.0, 1.0), "fio": (-0.9, -0.45, 0), "peL": (0.9, -0.3, 0), "peR": (0.9, 0.15, 0)}


def clipes_do_rei(esq, corpo):
    C = esq.clipes; seno = lambda t, ciclo, atraso=0.0: math.sin(math.tau * t / ciclo - atraso)

    def respirar(c, t):
        c["alto"] += 0.07 * seno(t, 1.0667 * 2); c["curva"] += 1.6 * seno(t, 2.1333, 0.5); c["cab_z"] += 12 * seno(t, 2.1333) * abs(seno(t, 4.2667)); c["maoL"] = Vector(c["maoL"]) + Vector((0.05, 0.05, 0.12)) * seno(t, 2.1333, 0.8)
        return c
    C["2H_Melee_Idle"] = corpo.clipe([(0, REINA)], 64 / 30, respirar)

    def bufar(c, t):
        c = respirar(c, t); c["curva"] += 3.5 * seno(t, 64 / 90); c["alto"] += 0.12 * seno(t, 64 / 90); c["cab_y"] += 5 * seno(t, 32 / 30)
        return c
    # Na segunda fase a pose de rei acaba: curvado, as duas mãos no cabo, bufando.
    C["Furia"] = corpo.clipe([(0, {**LUTA, "curva": 24.0, "alto": -1.5, "cab_x": -26.0, "maoR": (0.5, 2.0, -1.5), "cabo": (-0.45, -0.45, 0.80), "peL": (1.2, 1.2, 0), "peR": (1.3, -1.0, 0)})], 64 / 30, bufar)

    def andar(passo, ciclo, alto_pe=1.0, bamboleio=1.0):
        def f(c, t):
            for l, fase in (("L", 0.0), ("R", 0.5)):
                u = (t / ciclo + fase) % 1.0
                y, z = (passo * (1 - 4 * u), 0.0) if u < 0.5 else (passo * (-1 + 2 * suave((u - 0.5) * 2)), alto_pe * math.sin(math.pi * (u - 0.5) * 2))
                c["pe" + l] = Vector((0.55, y + (0.0 if l == "L" else 0.4), z))
            a = math.tau * t / ciclo
            c["alto"] += 0.26 * math.sin(2 * a - 0.6); c["tombar"] += 6 * bamboleio * math.sin(a); c["torcer"] -= 10 * math.cos(a); c["cab_y"] -= 4 * math.sin(a)
            if c["duas"] < 0.5:
                c["maoL"] = Vector(c["maoL"]) + Vector((0.1, -1.4 * math.cos(a), 0.3))
            c["maoR"] = Vector(c["maoR"]) + Vector((0, 0.3 * math.cos(a), 0.15 * math.sin(2 * a)))
            return c
        return f
    # A caminhada leva o machado no ombro; a investida baixa a cabeça da arma à frente, como um aríete.
    OMBRO_ = {**REINA, "alto": -0.75, "curva": 10.0, "cab_x": -10.0, "maoR": (0.9, 1.6, -1.1), "maoL": (1.1, 0.0, -2.2), "cabo": (-0.42, 0.55, 0.72), "fio": (-0.3, 0.7, -0.7)}
    C["Walking_B"] = corpo.clipe([(0, OMBRO_)], 0.8, andar(PASSO_REI, 0.8))
    ARIETE = {**LUTA, "frente": 0.6, "alto": -1.3, "curva": 34.0, "torcer": -14.0, "cab_x": -34.0, "maoR": (0.2, 2.1, -1.2), "cabo": (0.10, -0.97, 0.05), "fio": (-0.9, 0.0, -0.4)}
    C["Running_A"] = corpo.clipe([(0, ARIETE)], 0.5, andar(2.9, 0.5, 1.5, 1.3))

    # Trono: largado para trás, queixo erguido, o machado de pé como cetro.
    def reinar(c, t):
        c["curva"] += 1.5 * seno(t, 3.6); c["cab_z"] += 9 * seno(t, 3.6, 1.0); c["cab_y"] += 4 * seno(t, 3.6, 0.3); c["maoL"] = Vector(c["maoL"]) + Vector((0, 0, 0.12)) * max(seno(t, 0.9), 0)
        return c
    C["Sit_Chair_Idle"] = corpo.clipe([(0, SENTADO)], 3.6, reinar)
    C["Sit_Chair_StandUp"] = corpo.clipe([(0, SENTADO), (0.28, {"frente": -1.6, "alto": -2.2, "curva": 30.0, "cab_x": -24.0, "maoR": (1.35, 1.9, -0.6), "maoL": (1.0, 1.4, -1.8)}), (0.66, {**REINA, "alto": -0.1, "curva": -6.0, "cab_x": 8.0}), (0.8, {**REINA, "alto": -0.2, "curva": -4.0, "cab_x": 6.0})], 0.8)

    # Rugido: encolhe no ar, bate no chão em 0,6 e abre o corpo inteiro no grito, em 0,75 (ReiGoblin.INSTANTE_GRITO).
    GRITO = {**REINA, "frente": -0.3, "alto": -0.5, "curva": -20.0, "torcer": 0.0, "cab_x": 9.0, "maoR": (2.1, 0.5, 2.0), "maoL": (2.3, 0.9, 1.6), "cabo": (-0.45, 0.1, 0.9), "fio": (-0.8, -0.6, 0), "peL": (1.3, 0.5, 0), "peR": (1.3, -0.5, 0)}

    def urrar(c, t):
        k = suave((t - 0.72) / 0.12) * (1 - suave((t - 1.5) / 0.3))
        c["cab_y"] += 5 * k * math.sin(t * 47); c["cab_z"] += 4 * k * math.sin(t * 61); c["curva"] += 2 * k * math.sin(t * 53)
        return c
    C["Spellcast_Raise"] = corpo.clipe([
        (0, {**REINA, "alto": -1.8, "curva": 26.0, "cab_x": -24.0, "maoR": (1.3, 0.9, -1.2), "maoL": (1.6, -0.6, -1.0)}),
        (0.26, {"alto": -1.0, "curva": 10.0, "maoR": (1.5, 0.3, 2.2), "maoL": (2.0, 0.3, 0.6), "cabo": (-0.2, 0.3, 0.95), "peL": (1.2, 0.9, 0), "peR": (1.2, -0.9, 0)}),
        (0.58, {"alto": -2.5, "curva": 38.0, "cab_x": -30.0, "maoR": (1.5, 1.6, -0.6), "maoL": (1.5, 1.4, -2.2), "cabo": (-0.5, -0.1, 0.85)}),
        (0.80, GRITO), (1.55, {**GRITO, "curva": -24.0}), (2.1, {**LUTA, "duas": 0.0, "maoL": (1.2, 1.0, -1.6)})], 2.1, urrar)

    # Machadada: ergue até 0,54, segura, e a lâmina racha o chão em 0,98.
    ALTO = {**LUTA, "frente": -0.7, "alto": -0.5, "curva": -18.0, "torcer": -8.0, "cab_x": 6.0, "maoR": (-0.2, 0.3, 2.9), "cabo": (-0.10, 0.80, 0.60), "fio": (0.0, -0.6, 0.8), "peL": (0.9, 1.3, 0), "peR": (1.0, -1.2, 0)}
    C["2H_Melee_Attack_Chop"] = corpo.clipe([(0, LUTA), (0.5, ALTO), (0.56, {}), (0.78, {"frente": 0.6, "alto": -0.6, "curva": 8.0, "cab_x": -14.0, "maoR": (-0.5, 1.9, 2.3), "cabo": (0.0, -0.45, 0.9), "fio": (0.0, -0.9, -0.45)}),
        (0.98, {"frente": 1.9, "alto": -2.0, "curva": 48.0, "cab_x": -40.0, "maoR": (-0.9, 2.6, -0.9), "cabo": (0.05, -0.92, -0.38), "fio": (0.0, -0.38, -0.92), "peR": (0.9, 0.9, 0)}),
        (1.08, {"alto": -2.2, "curva": 52.0}), (1.30, {"alto": -2.1}), (1.633, LUTA)], 49 / 30)

    # Corte: a lâmina vem deitada da direita e varre a frente em 0,56.
    LADO = {**LUTA, "frente": -0.3, "alto": -1.4, "curva": 8.0, "torcer": -58.0, "tombar": 6.0, "cab_x": -8.0, "maoR": (1.5, 0.4, 0.2), "cabo": (-0.85, 0.50, 0.30), "fio": (-0.5, -0.85, 0.0), "peL": (1.0, 1.4, 0), "peR": (1.1, -1.3, 0)}
    C["2H_Melee_Attack_Slice"] = corpo.clipe([(0, LUTA), (0.35, LADO), (0.38, {}), (0.48, {"frente": 0.6, "torcer": -14.0, "curva": 20.0, "maoR": (0.8, 2.2, -0.2), "cabo": (-0.75, -0.65, 0.0), "fio": (0.65, -0.75, 0.0)}),
        (0.56, {"frente": 1.1, "torcer": 24.0, "curva": 26.0, "cab_x": -22.0, "maoR": (0.0, 2.6, -0.4), "cabo": (0.15, -0.98, -0.05), "fio": (0.98, 0.15, 0.0), "peR": (1.0, 0.4, 0)}),
        (0.72, {"torcer": 56.0, "maoR": (-0.9, 2.2, -0.5), "cabo": (0.85, -0.50, 0.05), "fio": (0.5, 0.85, 0.0)}), (0.88, {"torcer": 60.0}), (1.1, LUTA)], 1.1)

    # Giro: o jogo já torceu o corpo 85 graus para trás; ao descer, o clipe parte dali e dá a volta inteira.
    BAIXO = {**LUTA, "alto": -2.2, "curva": 22.0, "torcer": -30.0, "cab_x": -16.0, "maoR": (1.2, 1.4, -0.6), "cabo": (-0.97, -0.05, 0.12), "fio": (0.05, -1.0, 0.0), "peL": (1.4, 0.8, 0), "peR": (1.4, -0.8, 0)}
    ABERTO = {**BAIXO, "alto": -1.6, "curva": 14.0, "torcer": 10.0, "maoR": (1.0, 2.1, -0.4)}
    giro = corpo.clipe([(0, LUTA), (0.38, BAIXO), (0.40, {}), (0.4333, {**BAIXO, "giro": -60.0}), (0.72, {**ABERTO, "giro": 130.0}), (1.05, {"giro": 330.0}), (1.3, {"giro": 360.0, "alto": -2.1, "curva": 30.0, "torcer": 34.0}), (1.9, {}), (2.4, {**LUTA, "giro": 360.0})], 2.4)
    C["2H_Melee_Attack_Spin"] = giro

    # Estocada: só a preparação é vista; dali ele dispara em Running_A.
    C["2H_Melee_Attack_Stab"] = corpo.clipe([(0, LUTA), (0.25, {**ARIETE, "frente": -1.3, "alto": -2.3, "curva": 30.0, "torcer": -34.0, "cab_x": -26.0, "maoR": (1.0, 0.5, -0.9), "peL": (0.9, 1.5, 0), "peR": (1.0, -1.7, 0)}), (0.28, {}), (0.45, ARIETE), (1.6, LUTA)], 1.6)

    DOBRADO = {**LUTA, "duas": 0.0, "frente": -0.9, "alto": -0.9, "curva": -20.0, "torcer": 22.0, "tombar": -10.0, "cab_x": -22.0, "cab_y": 18.0, "maoR": (2.0, 0.9, 0.0), "maoL": (2.1, 0.8, 0.9), "cabo": (-0.7, -0.2, 0.7), "fio": (0.3, -0.9, 0.0)}
    C["Hit_A"] = corpo.clipe([(0, LUTA), (0.1, DOBRADO), (0.6667, LUTA)], 20 / 30)
    C["Block_Hit"] = corpo.clipe([(0, LUTA), (0.1, DOBRADO), (0.35, {"alto": -1.5, "curva": 6.0}), (1.0667, {**LUTA, "duas": 0.0, "maoL": (1.4, 1.0, -1.4)})], 32 / 30)
    C["Hit_B"] = corpo.clipe([(0, LUTA), (0.12, {**DOBRADO, "curva": -30.0, "maoR": (2.2, 0.2, 1.6), "maoL": (2.3, 0.2, 1.8)}), (0.45, {"alto": -1.8, "curva": 26.0, "torcer": -10.0, "tombar": 8.0, "cab_x": 10.0, "cab_y": -16.0, "maoR": (1.4, 1.3, -2.0), "maoL": (1.3, 1.2, -2.2), "cabo": (-0.3, -0.5, 0.8)}), (0.8667, {"alto": -2.0, "tombar": -6.0, "cab_y": 14.0})], 26 / 30)
    ABERTO_ = {"maoR": (2.3, -0.1, 0.1), "maoL": (2.2, -0.1, 0.5), "cabo": (-0.85, 0.05, 0.5), "fio": (0.5, 0.05, 0.85)}
    C["Death_A"] = corpo.clipe([(0, {**LUTA, "duas": 0.0}), (0.12, DOBRADO), (0.42, {**REINA, "alto": -1.9, "curva": 20.0, "cab_x": 16.0, "tomba": 4.0, "maoR": (1.5, 0.9, -1.8), "maoL": (1.3, 0.8, -1.6), "cabo": (-0.6, -0.2, 0.75)}),
        (0.98, {**ABERTO_, "alto": -0.5, "curva": -6.0, "cab_x": -8.0, "tomba": 90.0}), (1.08, {"tomba": 84.0, "cab_x": 12.0}), (1.2, {"tomba": 90.0, "cab_x": -6.0, "cab_z": 14.0}), (1.3, {})], 1.3)


PASSO_REI = 2.4


# --- Roupa, rosto e brasas ---

def vestir_rei(m, esq, corpo, centro, olhos):
    f = Alfaiate(m, esq, corpo, centro); S = f.sorte
    topo_ = lambda p: {"spine4": 1.0}
    # Cicatrizes em zigue-zague: escuras na primeira fase, em brasa na segunda (material 2).
    def cicatriz(de, ate, pts, r=0.15):
        a, b = f.osso(de), f.osso(ate); eixo = (b - a).normalized(); x = eixo.cross(Vector((0, 1, 0))).normalized(); y = x.cross(eixo); saida = []
        for t, g in pts:
            o = a.lerp(b, t); d = -y * math.cos(math.radians(g)) + x * math.sin(math.radians(g)); p, n = achar(o + d * 5 * U, o)
            if p:
                saida.append(p + n * 0.015 * U)
        if len(saida) > 2:
            m.tubo(saida, [(0, 0)] + [(r * U * (1.25 if k % 2 else 0.8), 0.05 * U) for k in range(len(saida) - 2)] + [(0, 0)], 0, f.peso, lateral=(0, 0, 1) if abs(saida[0].z - saida[-1].z) < abs(saida[0].x - saida[-1].x) else (1, 0, 0), lados=3, mat=2)
    achar = f.achar
    for s in (-1, 1):
        cicatriz("spine1", "spine4", [(0.95, s * 6), (0.82, s * 20), (0.72, s * 14), (0.58, s * 34), (0.48, s * 26), (0.34, s * 46), (0.2, s * 40)])
        cicatriz("spine1", "spine4", [(0.58, s * 34), (0.62, s * 48), (0.54, s * 58), (0.60, s * 72)], 0.12)
        cicatriz("spine1", "spine4", [(0.34, s * 46), (0.28, s * 26), (0.18, s * 20), (0.10, s * 8)], 0.12)
        cicatriz("spine1", "spine4", [(0.9, 180 - s * 10), (0.7, 180 - s * 30), (0.55, 180 - s * 18), (0.35, 180 - s * 38), (0.2, 180 - s * 26)])
    inteiro = raio_no_corpo(m)
    for l, s in (("L", 1), ("R", -1)):
        achar = inteiro
        for g in (0,):
            cicatriz("upperarm_" + l, "forearm_" + l, [(0.35, g), (0.5, g + 22), (0.65, g - 8), (0.82, g + 20), (1.0, g)], 0.13)
            cicatriz("forearm_" + l, "hand_" + l, [(0.45, g + 30), (0.58, g + 8), (0.72, g + 34), (0.95, g + 12)], 0.12)
    for s in (-1, 1):  # do canto do olho pela bochecha
        pts = []
        for x, z in ((1.0, -0.55), (1.15, -0.85), (1.0, -1.05), (1.22, -1.35), (1.08, -1.6)):
            p, n = inteiro(centro + Vector((s * x * 1.25, -6, z)) * U, centro + Vector((s * x * 0.8, 0, z)) * U)
            if p:
                pts.append(p + n * 0.015 * U)
        if len(pts) > 2:
            m.tubo(pts, [(0, 0)] + [(0.10 * U, 0.04 * U)] * (len(pts) - 2) + [(0, 0)], 0, CAB, lateral=(1, 0, 0), lados=4, mat=2)

    # Saiote real: tiras carmim com barra de ouro na frente, cinturão com fivela e pingentes.
    f.saia((PANO, PANO2, PANO), (1.7, 2.6), 0.76, 12); f.cinto(COURO, 0.56)
    o = f.osso("spine1") + Vector((0, 0, 0.1)) * U; p, n = f.achar(o + Vector((0, -7, 0)) * U, o)
    frente = [p + Vector((0, -0.10 - 0.05 * k, -0.62 * k)) * U for k in range(6)]
    w1 = {"spine1": 1.0}
    m.tubo(frente, [(0.86 * U, 0.06 * U), (0.92 * U, 0.06 * U), (0.96 * U, 0.06 * U), (0.98 * U, 0.06 * U), (0.9 * U, 0.06 * U), (0, 0)], OURO, w1, lados=4)
    m.tubo([q + Vector((0, -0.05, 0.03)) * U for q in frente], [(0.68 * U, 0.06 * U), (0.74 * U, 0.06 * U), (0.78 * U, 0.06 * U), (0.80 * U, 0.06 * U), (0.66 * U, 0.06 * U), (0, 0)], PANO, w1, lados=4)
    for k, r in ((0.05, 0.62), (0.22, 0.44)):
        q = p + n * k * U
        m.tubo([q, q + n * 0.22 * U], [(r * U, r * U), (r * 0.8 * U, r * 0.8 * U)], OURO if k < 0.1 else RUBI, w1, lateral=(1, 0, 0), lados=10 if k < 0.1 else 6, fecha=True)
    # Corrente pesada com medalhão no peito.
    o4, alto = f.osso("spine4"), []
    for k in range(9):
        g = math.radians(-78 + 156 * k / 8); z = -1.7 * math.cos(g) + 0.55
        q, nn = f.achar(o4 + Vector((math.sin(g) * 7, -math.cos(g) * 7, z)) * U, o4 + Vector((0, 0, z)) * U)
        if q:
            alto.append((q, nn))
    for q, nn in alto:
        m.tubo([q - nn * 0.02 * U, q + nn * 0.20 * U], [(0.27 * U, 0.27 * U), (0.20 * U, 0.20 * U)], OURO, f.peso(q), lateral=(1, 0, 0), lados=6, fecha=True)
    # Arminho: três voltas largas que fazem os ombros dele; pontas escuras espalhadas.
    branco = (PELO, PELO, PELO, CABELO)
    for dz, tam, larg, abre, cai, n in ((1.05, (0.9, 1.3), 0.50, 1.0, 0.1, 13), (0.60, (1.3, 1.8), 0.76, 1.0, 0.45, 14), (0.10, (1.5, 2.1), 0.80, 0.85, 0.9, 14)):
        f.volta("spine4", n, dz, branco, tam, larg, abre, cai, (28, 332), peso=topo_, sai=0.05)
    for l, s in (("L", 1), ("R", -1)):
        w = {"upperarm_" + l: 0.45, "spine4": 0.55}; o = f.osso("upperarm_" + l)
        m.tubo([o + Vector((s * x, 0.0, z)) * U for x, z in ((-0.9, 0.55), (-0.2, 0.75), (0.5, 0.55), (0.95, 0.05), (1.05, -0.35))], [(k * U, g * U) for k, g in ((1.0, 0.55), (1.30, 0.62), (1.28, 0.60), (1.05, 0.45), (0.3, 0.2))], PELO, w, lateral=(0, 1, 0), lados=7, fecha=True)
        for k in range(10):
            g = math.tau * (k % 5) / 5; fila = k // 5
            d = Vector((s * (0.55 + 0.35 * fila), math.cos(g) * 0.95, 0.55 - 0.5 * fila + 0.35 * math.sin(g))).normalized()
            m.mecha(o + Vector((s * 0.15, 0, 0.1)) * U + d * 0.95 * U, d + Vector((s * 0.35, 0, -0.55 - 0.3 * fila)), S.uniform(1.0, 1.6) * U, 0.60 * U, branco[k % 4], w, 0.25, lateral=(0, 1, 0.2), grossura=0.45)
        # Braçadeira e anéis de ouro no antebraço e pele no cano da bota.
        a, b = f.osso("forearm_" + l), f.osso("hand_" + l); e = (b - a).normalized()
        for t, r in ((0.42, 1.02), (0.86, 0.80)):
            m.tubo([a.lerp(b, t) + e * x * U for x in (-0.16, 0.16)], [(r * U, r * U)] * 2, OURO, {"forearm_" + l: 1.0}, lateral=(0, 1, 0), lados=7, fecha=True)
        pe = f.osso("foot_" + l)
        for k in range(9):
            g = math.tau * k / 9; d = Vector((math.sin(g), -math.cos(g), 0)); q, nn = inteiro(Vector((pe.x, pe.y, 2.25 * U)) + d * 2.2 * U, Vector((pe.x, pe.y, 2.25 * U)))
            if q:
                m.mecha(q, d * 0.55 + Vector((0, 0, -0.6)), S.uniform(0.7, 1.0) * U, 0.46 * U, branco[k % 4], {"lowerleg_" + l: 1.0}, 0.1, lateral=(d.y, -d.x, 0), grossura=0.5)

    frente_do_peito = lambda x, z: f.achar(Vector((x, -9 * U, z)), Vector((x, 0, z)))[0]
    BARBA = {"barba": 1.0}
    # Barba até a pança, em camadas, com três tranças presas em argolas de ouro.
    for z, n, tam in ((-1.72, 7, 1.3), (-1.95, 6, 1.8), (-2.1, 5, 2.3)):
        for k in range(n):
            x = (-1.0 + 2.0 * k / (n - 1)) * (1.25 if z > -1.7 else 0.95)
            p, nn = inteiro(centro + Vector((x * 1.25, -6, z)) * U, centro + Vector((x * 0.7, 0, z)) * U)
            if p:
                m.mecha(p - nn * 0.05 * U, nn * 0.22 + Vector((x * 0.12, -0.10, -1)), (tam - 0.55 * abs(x)) * S.uniform(0.9, 1.1) * U, 0.42 * U, CABELO, BARBA, 0.05, lateral=(1, 0, 0), grossura=0.6)
    for x, n in ((-0.62, 6), (0.0, 8), (0.62, 6)):
        p, nn = inteiro(centro + Vector((x * 1.2, -6, -1.9)) * U, centro + Vector((x * 0.7, 0, -1.9)) * U)
        if p:
            q = []
            for k in range(n):  # desce pela frente e deita no peito e na pança
                g = p + Vector((x * 0.10 * k, -0.25, -0.44 * k)) * U; c = frente_do_peito(g.x, g.z)
                q.append(Vector((g.x, min(p.y - 0.12 * U, (c.y if c else 0) - 0.32 * U, q[-1].y + 0.1 * U if q else 0), g.z)))
            m.tubo(q, [((0.27 if k % 2 == 0 else 0.20) * U,) * 2 for k in range(n - 1)] + [(0, 0)], CABELO, BARBA, lados=5)
            for k in (n - 3,):
                m.tubo([q[k] + Vector((0, 0, 0.13)) * U, q[k] + Vector((0, 0, -0.13)) * U], [(0.30 * U, 0.30 * U)] * 2, OURO, BARBA, lados=6, fecha=True)
    for s in (-1, 1):  # bigode caído e sobrancelhas de coruja
        p, nn = inteiro(centro + Vector((s * 0.35, -6, -1.10)) * U, centro + Vector((s * 0.2, 0, -1.10)) * U)
        if p:
            m.tubo([p + Vector((s * x, y, z)) * U for x, y, z in ((-0.05, -0.02, -0.12), (0.40, -0.12, -0.28), (0.85, -0.02, -0.62), (1.10, 0.05, -1.2), (1.15, 0.0, -1.75))], [(0.10 * U, 0.10 * U), (0.19 * U, 0.15 * U), (0.18 * U, 0.14 * U), (0.11 * U, 0.10 * U), (0, 0)], CABELO, CAB, lados=6)
        e = olhos[olhos[:, 0] * s > 0].mean(0)
        for k in range(4):
            x = 0.25 + 0.33 * k; z = (e[2] - centro.z) / U + 0.56 + 0.10 * k
            p, nn = inteiro(centro + Vector((s * x * 1.2, -6, z)) * U, centro + Vector((s * x * 0.9, 0, z)) * U)
            if p:
                m.mecha(p - nn * 0.05 * U, nn * 0.45 + Vector((s * (0.5 + 0.25 * k), 0, 0.28 + 0.2 * k)), (0.62 + 0.22 * k) * U, 0.22 * U, CABELO, CAB, 0.0, lateral=(0, 0, 1), grossura=0.6)
    f.presas(V["presa"], 0.95)


def manto(m, esq, ate):
    """Pano costurado sobre as costas: nasce rente aos ombros, por baixo do arminho, e desce em pregas sem entrar no
    corpo. v da textura vai de 1 no ombro a 0 na barra, que é o que capa.gdshader balança."""
    perto = [any(n.split("_")[0] in ("forearm", "hand", "index", "pinky", "thumb") for n in p) for p in m.pesos]
    achar = raio_no_corpo(type("", (), {"v": m.v, "f": [f for f in m.f[:ate] if not any(perto[i] for i in f)]}))
    COL, LIN, TOPO, BARRA = 21, 10, 1.0, 0.06
    y0 = esq.repouso[esq.i["spine3"]].to_translation().y; r = np.zeros((LIN, COL)); ang = np.zeros((LIN, COL)); z = np.zeros((LIN, COL))
    for i in range(LIN):
        v = i / (LIN - 1)
        for j in range(COL):
            u = j / (COL - 1) * 2 - 1
            ang[i, j] = math.radians(180 + u * (72 + 16 * v)); z[i, j] = TOPO + (BARRA - TOPO) * v
            d = Vector((math.sin(ang[i, j]), -math.cos(ang[i, j]), 0)); o = Vector((0, y0, z[i, j])); p, _ = achar(o + d * 6 * U, o)
            r[i, j] = (p - o).length + (0.10 + 0.25 * min(v * 4, 1)) * U if p else 0.8 * U
    for _ in range(3):
        r[:, 1:-1] = np.maximum(r[:, 1:-1], (r[:, :-2] + r[:, 2:]) / 2)
    r = np.maximum.accumulate(r, 0)
    c = Malha(); idx = np.arange(LIN * COL).reshape(LIN, COL)
    for i in range(LIN):
        v = i / (LIN - 1)
        for j in range(COL):
            u = j / (COL - 1); q = r[i, j] + (1.5 * v * v + 0.34 * v * math.sin(u * 33)) * U
            zz = z[i, j] + v ** 6 * (0.45 * abs(math.sin(u * 19)) + 0.25 * math.sin(u * 47)) * U
            c.v.append(np.array((math.sin(ang[i, j]) * q, y0 - math.cos(ang[i, j]) * q, zz)))
    for i in range(LIN - 1):
        for j in range(COL - 1):
            uv = lambda a, b: (b / (COL - 1), 1 - a / (LIN - 1))
            c._face([int(k) for k in (idx[i, j], idx[i + 1, j], idx[i + 1, j + 1], idx[i, j + 1])], [uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1)], 0)
    return c


def machado_cetro():
    """Cabo ao longo de Z, com a mão direita na origem e o fio para +X; em U até o fim, quando vira metro."""
    m = Malha(); w = {}; Z = Vector((0, 0, 1)); X = Vector((1, 0, 0))
    ring = lambda a, b, r, cor, n=6: m.tubo([Z * a, Z * b], [(r, r)] * 2, cor, w, lados=n, fecha=True)
    m.tubo([Z * z for z in (-CABO_BAIXO + 0.3, -3, 0, 4, 7.4)], [(k, k) for k in (0.19, 0.18, 0.18, 0.20, 0.22)], CABO, w, lados=8, fecha=True)
    m.tubo([Z * (-CABO_BAIXO + z) for z in (0.0, 0.25, 0.55, 0.75)], [(0.08, 0.08), (0.34, 0.34), (0.36, 0.36), (0.20, 0.20)], OURO, w, lados=8, fecha=True)
    for a, b in ((-3.9, -2.1), (-0.9, 0.9)):
        ring(a, b, 0.225, COURO); ring(a - 0.12, a, 0.27, OURO); ring(b, b + 0.12, 0.27, OURO)
    for z in (3.2, 4.6, 7.35):
        ring(z - 0.13, z + 0.13, 0.33, OURO)
    c = 6.0
    for s, k in ((1, 1.0), (-1, 0.62)):  # meia-lua enorme na frente, outra menor atrás
        m.tubo([Z * c + X * s * x * k for x in (0.05, 0.5, 1.0, 1.7, 2.35, 2.75, 2.95)], [(h * k, g) for h, g in ((0.55, 0.26), (0.55, 0.22), (0.85, 0.15), (1.75, 0.11), (2.45, 0.07), (2.05, 0.035), (1.35, 0.0))], LAMINA, w, lateral=Z, lados=6, fecha=True)
        m.tubo([Z * c + X * s * x * k for x in (0.1, 0.5, 1.0, 1.55, 1.95)], [(h * k, g) for h, g in ((0.42, 0.34), (0.38, 0.30), (0.50, 0.22), (0.95, 0.17), (1.30, 0.10))], OURO, w, lateral=Z, lados=6, fecha=True)
        for u in (-1, 1):
            m.mecha(Z * (c + u * 2.2 * k) + X * s * 2.25 * k, X * s * 0.35 + Z * u, 1.0 * k, 0.34 * k, LAMINA, w, 0.0, lateral=X, grossura=0.25)
    m.tubo([Z * c + Vector((0, y, 0)) for y in (-0.52, -0.40, 0.40, 0.52)], [(0.26, 0.26), (0.46, 0.46), (0.46, 0.46), (0.26, 0.26)], RUBI, w, lados=8, fecha=True)
    m.tubo([Z * z for z in (7.4, 7.8, 8.3, 9.3)], [(0.20, 0.16), (0.42, 0.14), (0.34, 0.10), (0, 0)], LAMINA, w, lados=6)
    m.v = [v * U for v in m.v]
    return m


def deitar_barba(esq):
    """A barba sai do queixo e pende a prumo com o corpo curvado; jogado para trás ou caído, ela deita no peito."""
    for poses in esq.clipes.values():
        for p in poses:
            m = p.g[esq.i["head"]] @ esq.repouso[esq.i["head"]].inverted(); t = p.g[esq.i["spine4"]] @ esq.repouso[esq.i["spine4"]].inverted()
            lado = t.to_3x3() @ Vector((1, 0, 0)); giro = Matrix.Rotation(math.atan2(lado.y, lado.x), 3, "Z")
            alto = giro.transposed() @ t.to_3x3() @ Vector((0, 0, 1)); curva = math.atan2(-alto.y, alto.z)
            b = esq.repouso[esq.i["barba"]]
            p.g[esq.i["barba"]] = Matrix.Translation(m @ b.to_translation()) @ (giro @ Matrix.Rotation(curva * 0.25 if curva > 0 else curva * 1.12, 3, "X")).to_4x4()


def gerar():
    arm, esq, m, tela, cores, paleta, ate, centro, olhos = corpo_de_goblin()
    usados = sorted({i for f in m.f[ate:] for i in f})  # olhos maiores: têm de arder de longe
    for s in (-1, 1):
        meus = [i for i in usados if m.v[i][0] * s > 0]; c = np.mean([m.v[i] for i in meus], 0)
        for i in meus:
            m.v[i] = c + (m.v[i] - c) * 1.45 + np.array([s * 0.06, -0.10, 0.0]) * U
    esq = Esqueleto(esq.nomes + ["barba"], esq.pais + [esq.i["head"]], esq.repouso + [Matrix.Translation(centro + Vector((0, -0.9, -1.75)) * U)])
    # Da origem vem só a pose de pé: os clipes são refeitos com os nomes e os tempos do modelo antigo.
    base = animar(esq, arm, QUEM, guarda=GUARDA_B, armado=ARMADO_B, golpe=MARRETADA, ajustar=abrir_ombros).base
    esq.clipes = {}
    corpo = CorpoDoRei(esq, base)
    clipes_do_rei(esq, corpo); deitar_barba(esq)
    print(f"PASSADA {QUEM}: {4 * PASSO_REI * U / 0.8 * ESCALA:.2f} m/s")
    vestir_rei(m, esq, corpo, centro, olhos); correias(m)
    assentar(esq, m, ate)
    achar = raio_no_corpo(type("", (), {"v": m.v, "f": m.f[:ate]}))
    for z in (0.5, 0.8, 1.1, 1.4):  # de que tamanho a coroa (atores/rei_goblin.gd) tem de ser
        o = centro + Vector((0, 0.4, z)) * U; r = [achar(o + Vector(d) * 7 * U, o)[0] for d in ((0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0))]
        print("PRONTO cranio", z, [[round(x, 3) for x in q] if q else None for q in r])
    a, b = corpo.cabo, corpo.fio; y = a.cross(b)
    slot = Matrix.Translation(corpo.palma) @ Matrix((b, y, a)).transposed().to_4x4()
    while len(paleta) < 16:
        paleta.append(("1c0a0e", "1c0a0e"))
    paleta[PELO] = ("b9ad98", "f4ecda"); paleta[OURO] = ("8a5a18", "f2c04a"); paleta[RUBI] = ("7a0612", "e0202c"); paleta[LAMINA] = ("3c4350", "c9d3dc"); paleta[CABO] = ("2a1a18", "4c2c24"); paleta[COURO] = ("2c1a14", "5c3a26")
    novo = com_mao(esq, m, slot); arma = machado_cetro(); pano = manto(m, esq, len(m.f))
    tri = lambda x: sum(len(f) - 2 for f in x.f)
    print(f"PRONTO triangulos {tri(m)} + {tri(arma)} + {tri(pano)}; centro da cabeca {[round(v, 3) for v in centro]}; ombro {esq.repouso[esq.i['spine4']].to_translation()}")
    assert tri(m) + tri(arma) + tri(pano) <= 8000
    exportar(QUEM, novo, m, tela.fechar(cores, paleta, QUEM + "_tex", SAIDA), SAIDA, V["olhos"], "2a1216", [("Machado", arma, "handslot.r", slot), ("Manto", pano, "spine4", Matrix())])


if __name__ == "__main__":
    gerar()
