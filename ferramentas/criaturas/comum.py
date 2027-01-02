"""Base dos geradores de criaturas: esqueleto posto em pose por conta própria, peças de pelo e chifre,
pintura pela posição no corpo e saída em .glb. Roda dentro do Blender 4.5 (ver gerar.sh).

Medidas em metros, no eixo do Blender: -Y é a frente, +Z é o alto. No Godot a frente vira +Z.
Os nomes das animações são os que `atores/monstro.gd` já toca."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

QPS = 30
LADO = 1024
# Parte da textura que é do corpo; o resto, em cima, é a paleta das peças (16 cores em degradê).
CORPO_ATE = 0.875
CASAS = 16

IDLE, CORRER, ANDAR = "Idle", "Running_A", "Walking_A"
ARMAR, GOLPE = "Block", "1H_Melee_Attack_Slice_Horizontal"
DOR, TONTO, MORTE = "Hit_A", "Hit_B", "Death_A"
CONTATO = 0.27  # Monstro.CONTATO_DO_GOLPE: o golpe encosta neste instante


def argumentos():
    return sys.argv[sys.argv.index("--") + 1:]


def abrir(caminho):
    bpy.ops.wm.open_mainfile(filepath=caminho, load_ui=False, use_scripts=False)


def suave(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def faixa(a, b, x):
    """smoothstep do numpy."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def rgb(texto):
    return np.array([int(texto[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


# --- Esqueleto ---

class Pose:
    """Transformação global de cada osso. Girar ou mover um osso leva junto os que dependem dele."""

    def __init__(self, esq, g=None):
        self.esq = esq
        self.g = [m.copy() for m in (g or esq.repouso)]

    def copia(self):
        return Pose(self.esq, self.g)

    def em(self, osso):
        return self.g[self.esq.i[osso]].to_translation()

    def _levar(self, osso, m):
        for k in self.esq.ramo[self.esq.i[osso]]:
            self.g[k] = m @ self.g[k]

    def girar(self, osso, eixo, graus, centro=None):
        if abs(graus) < 1e-4:
            return self
        c = centro if centro is not None else self.em(osso)
        self._levar(osso, Matrix.Translation(c) @ Matrix.Rotation(math.radians(graus), 4, Vector(eixo)) @ Matrix.Translation(-c))
        return self

    def quat(self, osso, q):
        c = self.em(osso)
        self._levar(osso, Matrix.Translation(c) @ q.to_matrix().to_4x4() @ Matrix.Translation(-c))

    def mover(self, osso, v):
        self._levar(osso, Matrix.Translation(Vector(v)))
        return self

    def colocar(self, osso, ponto):
        return self.mover(osso, Vector(ponto) - self.em(osso))

    def ik(self, cima, baixo, fim, alvo, joelho=None, guarda_fim=True):
        """Dois ossos em triângulo até `alvo`. `joelho` é para que lado dobra; sem ele, o lado de agora."""
        a, b, c = self.em(cima), self.em(baixo), self.em(fim)
        fim_antes = self.g[self.esq.i[fim]].to_quaternion()
        alvo = Vector(alvo)
        la, lb = (b - a).length, (c - b).length
        d = alvo - a
        dist = min(max(d.length, abs(la - lb) + 1e-3), (la + lb) * 0.999)
        d.normalize()
        lado = Vector(joelho) if joelho is not None else (b - a) - (c - a).normalized() * (b - a).dot((c - a).normalized())
        lado = lado - d * lado.dot(d)
        if lado.length < 1e-5:
            lado = Vector((0, -1, 0)) - d * (-d.y)
        lado.normalize()
        x = (la * la + dist * dist - lb * lb) / (2 * dist)
        novo = a + d * x + lado * math.sqrt(max(la * la - x * x, 0.0))
        self.quat(cima, (b - a).rotation_difference(novo - a))
        self.quat(baixo, (self.em(fim) - self.em(baixo)).rotation_difference(a + d * dist - self.em(baixo)))
        if guarda_fim:
            self.quat(fim, fim_antes @ self.g[self.esq.i[fim]].to_quaternion().inverted())
        return self

    def misturar(self, outra, t):
        """Mistura osso a osso, sem passar pelos pais: serve para poses parecidas."""
        r = []
        for m, n in zip(self.g, outra.g):
            r.append(Matrix.Translation(m.to_translation().lerp(n.to_translation(), t)) @ m.to_quaternion().slerp(n.to_quaternion(), t).to_matrix().to_4x4())
        return Pose(self.esq, r)


class Esqueleto:
    def __init__(self, nomes, pais, repouso):
        self.nomes, self.pais, self.repouso = nomes, pais, repouso
        self.i = {n: k for k, n in enumerate(nomes)}
        self.ramo = []
        for k in range(len(nomes)):
            ramo = []
            for j in range(k, len(nomes)):
                p = j
                while p is not None and p != k:
                    p = pais[p]
                if p == k:
                    ramo.append(j)
            self.ramo.append(ramo)
        self.clipes = {}

    def pose(self):
        return Pose(self)


def ler_esqueleto(arm, escala, trocar_pai=None, fora=()):
    """Só os ossos que deformam. Quem dependia de um osso de controle passa a depender do mais próximo que fica."""
    trocar_pai = trocar_pai or {}
    ossos = [b for b in arm.data.bones if b.use_deform and b.name not in fora]
    nomes_ok = {b.name for b in ossos}
    pai = {}
    for b in ossos:
        p = b.parent
        while p and p.name not in nomes_ok:
            p = p.parent
        pai[b.name] = trocar_pai.get(b.name, p.name if p else None)
    ordem = []

    def visitar(n):
        if n in ordem:
            return
        if pai[n]:
            visitar(pai[n])
        ordem.append(n)
    for b in ossos:
        visitar(b.name)
    rep = [limpa(arm.matrix_world @ arm.data.bones[n].matrix_local, escala) for n in ordem]
    return Esqueleto(ordem, [ordem.index(pai[n]) if pai[n] else None for n in ordem], rep)


def limpa(m, escala=1.0):
    return Matrix.Translation(m.to_translation() * escala) @ m.to_quaternion().to_matrix().to_4x4()


def usar_acao(arm, nome):
    if not arm.animation_data:
        arm.animation_data_create()
    acao = bpy.data.actions[nome]
    arm.animation_data.action = acao
    if acao.slots:
        arm.animation_data.action_slot = acao.slots[0]
    return acao.frame_range[1]


def assar(arm, nome, tempos, leitura):
    """Lê a pose já resolvida (alvos e restrições aplicados) em cada instante, em quadros do arquivo."""
    usar_acao(arm, nome)
    saida = []
    for t in tempos:
        bpy.context.scene.frame_set(int(t), subframe=t - int(t))
        saida.append(leitura(arm.evaluated_get(bpy.context.evaluated_depsgraph_get())))
    return saida


def entre_chaves(chaves, t):
    """chaves: [(tempo, {canal: número ou vetor})]. Canal ausente numa chave vale o da anterior."""
    completas, atual = [], {}
    for quando, canais in chaves:
        atual = {**atual, **canais}
        completas.append((quando, dict(atual)))
    if t <= completas[0][0]:
        return completas[0][1]
    for (ta, a), (tb, b) in zip(completas, completas[1:]):
        if t <= tb:
            k = suave((t - ta) / (tb - ta))
            r = {}
            for c in b:
                de, ate = a.get(c, b[c]), b[c]
                r[c] = Vector(de).lerp(Vector(ate), k) if isinstance(ate, (tuple, Vector)) else de + (ate - de) * k
            return r
    return completas[-1][1]


# --- Malha ---

class Malha:
    """Vértices, faces e pesos em listas, para juntar o corpo e as peças numa superfície só."""

    def __init__(self):
        self.v, self.f, self.uv, self.mat, self.pesos = [], [], [], [], []
        self.macio = {}  # vértice -> normal da pele embaixo: o tufo pega a luz do corpo, e não faceta a faceta

    def de_objeto(self, obj, escala, esq, filtro=None, trocar=None):
        """Copia a malha em repouso. `filtro(centro)` falso descarta a face."""
        trocar = trocar or {}
        me = obj.data
        base = len(self.v)
        nomes = [g.name for g in obj.vertex_groups]
        for v in me.vertices:
            self.v.append(np.array(obj.matrix_world @ v.co) * escala)
            p = {}
            for g in v.groups:
                n = trocar.get(nomes[g.group], nomes[g.group])
                if n in esq.i and g.weight > 0.001:
                    p[n] = p.get(n, 0.0) + g.weight
            self.pesos.append(p)
        uvs = (me.uv_layers.get("UVMap") or me.uv_layers[0]).data
        for pol in me.polygons:
            if filtro and not filtro(pol, me, nomes):
                continue
            self.f.append([base + i for i in pol.vertices])
            self.uv.append([tuple(uvs[l].uv) for l in pol.loop_indices])
            self.mat.append(0)
        return self

    def casa(self, c, u, v):
        """Ponto da paleta: cor c, v de 0 (base) a 1 (ponta)."""
        return ((c + 0.2 + 0.6 * u) / CASAS, CORPO_ATE + (1 - CORPO_ATE) * (0.08 + 0.84 * v))

    def tubo(self, pontos, raios, cor, peso, lateral=(1, 0, 0), lados=5, mat=0, fecha=False, casas=None):
        """Tubo de seção oval por `pontos`; `raios` é (largura, espessura) em cada um. Raio 0 fecha em bico.
        `lateral` é a direção da largura, uma só ou uma lista por ponto. `peso` é um dicionário de ossos, ou uma função do ponto que devolve um."""
        pts = [Vector(p) for p in pontos]
        ultimo = len(pts) - 1
        aneis = []
        for k, p in enumerate(pts):
            tg = (pts[min(k + 1, ultimo)] - pts[max(k - 1, 0)]).normalized()
            lado_k = Vector(lateral[k]) if isinstance(lateral, list) else Vector(lateral)
            esp = tg.cross(lado_k)
            esp = esp.normalized() if esp.length > 1e-4 else tg.orthogonal().normalized()
            lar = esp.cross(tg).normalized()
            rx, ry = raios[k]
            w = peso(p) if callable(peso) else peso
            if rx < 1e-5:
                aneis.append([len(self.v)])
                self.v.append(np.array(p)); self.pesos.append(dict(w))
                continue
            anel = []
            for s in range(lados):
                a = math.tau * s / lados
                anel.append(len(self.v))
                self.v.append(np.array(p + lar * math.cos(a) * rx + esp * math.sin(a) * ry)); self.pesos.append(dict(w))
            aneis.append(anel)
        for k in range(ultimo):
            a, b = aneis[k], aneis[k + 1]
            va, vb = k / ultimo, (k + 1) / ultimo
            ca = casas[k] if casas else cor
            for s in range(lados):
                t = (s + 1) % lados
                u0, u1 = s / lados, (s + 1) / lados
                if len(a) > 1 and len(b) > 1:
                    self._face([a[s], a[t], b[t], b[s]], [self.casa(ca, u0, va), self.casa(ca, u1, va), self.casa(ca, u1, vb), self.casa(ca, u0, vb)], mat)
                elif len(a) > 1:
                    self._face([a[s], a[t], b[0]], [self.casa(ca, u0, va), self.casa(ca, u1, va), self.casa(ca, 0.5, vb)], mat)
                elif len(b) > 1:
                    self._face([a[0], b[t], b[s]], [self.casa(ca, 0.5, va), self.casa(ca, u1, vb), self.casa(ca, u0, vb)], mat)
        if fecha:
            for anel, v in ((aneis[0][::-1], 0.0), (aneis[-1], 1.0)):
                if len(anel) > 2:
                    self._face(anel, [self.casa(cor, 0.5, v)] * len(anel), mat)
        return self

    def _face(self, vs, uvs, mat):
        self.f.append(vs); self.uv.append(uvs); self.mat.append(mat)

    def mecha(self, base, direcao, tamanho, largura, cor, peso, cair=0.3, lateral=None, grossura=0.5, pele=None):
        """Tufo de pelo em bico, que nasce para fora e cai no sentido do pelo."""
        d = Vector(direcao).normalized()
        b = Vector(base)
        lat = Vector(lateral) if lateral is not None else d.cross(Vector((0, 0, 1)))
        if lat.length < 1e-3:
            lat = Vector((1, 0, 0))
        cai = Vector((0, 0.6, -1)) * cair * tamanho
        antes = len(self.v)
        self.tubo([b - d * tamanho * 0.12, b + d * tamanho * 0.45 + cai * 0.15, b + d * tamanho + cai],
                         [(largura, largura * grossura), (largura * 0.72, largura * grossura * 0.72), (0, 0)], cor, peso, lat, lados=4)
        if pele is not None:
            self.macio.update({i: Vector(pele).normalized() for i in range(antes, len(self.v))})
        return self

    def pesos_de(self, limite=None):
        """Função que dá, para um ponto, os pesos do vértice do corpo mais perto dele."""
        n = limite or len(self.v)
        v = np.array(self.v[:n]); p = self.pesos[:n]
        return lambda ponto: p[int(((v - np.array(ponto)) ** 2).sum(1).argmin())]

    def deformar(self, f):
        self.v = [np.array(f(Vector(v))) for v in self.v]


def raio_no_corpo(malha):
    """Árvore para pousar peças na pele: devolve (ponto, normal) do que o raio encontra de fora para dentro."""
    from mathutils.bvhtree import BVHTree
    arvore = BVHTree.FromPolygons([tuple(v) for v in malha.v], malha.f)

    def achar(de, para):
        p, n, _, _ = arvore.ray_cast(Vector(de), (Vector(para) - Vector(de)).normalized())
        return p, n
    achar.arvore = arvore
    return achar


def assentar(esq, malha, ate, fora=()):
    """Nenhum quadro entra no chão, salvo nos clipes de `fora`: mede a pele do corpo já em pose e sobe o que afundou."""
    usados = sorted({i for f in malha.f[:ate] for i in f})
    v = np.c_[np.array([malha.v[i] for i in usados]), np.ones(len(usados))]
    w = np.zeros((len(usados), len(esq.nomes)))
    for k, i in enumerate(usados):
        for n, peso in malha.pesos[i].items():
            w[k, esq.i[n]] = peso
    w /= w.sum(1)[:, None]
    antes = [np.array(r.inverted()) for r in esq.repouso]
    for clipe, poses in esq.clipes.items():
        for p in poses if clipe not in fora else ():
            linha = np.array([(np.array(g) @ a)[2] for g, a in zip(p.g, antes)])
            # Morto, a orelha e um dedo podem afundar: o que pousa é o corpo.
            baixo = np.percentile(((w @ linha) * v).sum(1), 6 if clipe == MORTE else 0)
            if baixo < 0:
                p.g = [Matrix.Translation((0, 0, -baixo)) @ g for g in p.g]


def triangulos(malha):
    return sum(len(f) - 2 for f in malha.f)


# --- Pintura ---

def ruido(p, semente=0):
    """Ruído de valor em 3D, de 0 a 1."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)

    def h(x, y, z):
        n = (x * 374761393 + y * 668265263 + z * 2147483647 + semente * 1274126177) & 0xFFFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                r = r + w * h(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz)
    return r


class Tela:
    """Cada ponto da textura sabe onde fica no corpo: pinta-se pelo lugar, e a emenda da malha não aparece."""

    def __init__(self, malha, uvs, ate, antigas=None):
        """`ate`: quantas faces são do corpo. `antigas`: UV original, para reaproveitar detalhes pintados."""
        L = LADO
        self.cheio = np.zeros((L, L), bool)
        self.p = np.zeros((L, L, 3)); self.n = np.zeros((L, L, 3)); self.uv0 = np.zeros((L, L, 2))
        self.face = np.full((L, L), -1)
        v = np.array(malha.v)
        normais = np.zeros_like(v)
        for f in malha.f[:ate]:
            n = np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]])
            for i in f:
                normais[i] += n
        normais /= np.linalg.norm(normais, axis=1)[:, None] + 1e-12
        for k in range(ate):
            f, uv = malha.f[k], np.array(uvs[k]) * L
            u0 = np.array(antigas[k]) if antigas else np.zeros((len(f), 2))
            for t in range(1, len(f) - 1):
                ids = [0, t, t + 1]
                a, b, c = uv[ids]
                x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1
                x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1
                x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, L), min(y1, L)
                det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
                if abs(det) < 1e-9 or x1 <= x0 or y1 <= y0:
                    continue
                X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
                w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
                w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
                w0 = 1 - w1 - w2
                m = (w0 > -0.02) & (w1 > -0.02) & (w2 > -0.02)
                W = np.stack([w0[m], w1[m], w2[m]], 1)
                yy, xx = Y[m].astype(int), X[m].astype(int)
                vi = [f[i] for i in ids]
                self.p[yy, xx] = W @ v[vi]; self.n[yy, xx] = W @ normais[vi]; self.uv0[yy, xx] = W @ u0[ids]
                self.cheio[yy, xx] = True; self.face[yy, xx] = k
        self.P, self.N, self.U, self.F = self.p[self.cheio], self.n[self.cheio], self.uv0[self.cheio], self.face[self.cheio]

    def original(self, imagem):
        """A textura de origem, lida no mesmo ponto do corpo."""
        w, h = imagem.size
        px = np.array(imagem.pixels[:], dtype=np.float32).reshape(h, w, 4)
        return px[np.clip((self.U[:, 1] * h).astype(int), 0, h - 1), np.clip((self.U[:, 0] * w).astype(int), 0, w - 1), :3]

    def fechar(self, cores, paleta, nome, pasta):
        """Junta o corpo pintado e a paleta (lista de (base, ponta)), espalha a cor além das bordas e grava."""
        L = LADO
        img = np.zeros((L, L, 3)); cheio = self.cheio.copy()
        img[self.cheio] = np.clip(cores, 0, 1)
        for _ in range(10):
            for eixo, passo in ((0, 1), (0, -1), (1, 1), (1, -1)):
                vizinho, tem = np.roll(img, passo, eixo), np.roll(cheio, passo, eixo)
                novo = tem & ~cheio
                img[novo] = vizinho[novo]; cheio |= novo
        img[~cheio] = np.clip(cores, 0, 1).mean(0)
        y0 = int(CORPO_ATE * L)
        t = np.clip((np.arange(y0, L) - y0) / (L - y0), 0, 1)[:, None]
        for c in range(CASAS):
            a, b = paleta[c] if c < len(paleta) else paleta[-1]
            # Três tons chapados: pelo de desenho, e não degradê.
            k = np.clip(np.floor(t * 3.2) / 2.6, 0, 1) * 0.75 + t * 0.25
            img[y0:, c * L // CASAS:(c + 1) * L // CASAS] = (rgb(a) * (1 - k) + rgb(b) * k)[:, None, :]
        b = bpy.data.images.new(nome, L, L, alpha=False)
        cheia = np.ones((L, L, 4), np.float32); cheia[:, :, :3] = img
        b.pixels.foreach_set(cheia.ravel())
        b.filepath_raw = os.path.join(pasta, nome + ".png"); b.file_format = "PNG"; b.save()
        return b


def desdobrar(malha, ate):
    """UV nova e sem sobreposição para as faces do corpo."""
    me = bpy.data.meshes.new("t"); me.from_pydata([tuple(v) for v in malha.v], [], malha.f[:ate]); me.update()
    o = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(o)
    me.uv_layers.new(name="UVMap")
    bpy.context.view_layer.update()
    for outro in bpy.context.view_layer.objects:
        if outro:
            outro.select_set(False)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(70), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    d = me.uv_layers[0].data
    saida = [[(d[l].uv[0], d[l].uv[1] * CORPO_ATE * 0.995) for l in p.loop_indices] for p in me.polygons]
    bpy.data.objects.remove(o)
    return saida


# --- Saída ---

def exportar(nome, esq, malha, imagem, pasta, olhos=None, marcas=None, soltas=()):
    """Um esqueleto, uma malha (corpo e, se houver, olhos acesos) e os clipes de `esq.clipes`.
    `soltas`: (nome, malha, osso, onde), peças à parte presas a um osso; `onde` é o lugar de que foram medidas."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    sc = bpy.context.scene
    sc.render.fps = QPS; sc.render.fps_base = 1.0
    ad = bpy.data.armatures.new("Armacao"); arm = bpy.data.objects.new("Armacao", ad)
    sc.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for k, n in enumerate(esq.nomes):
        b = ad.edit_bones.new(n); b.head = (0, 0, 0); b.tail = (0, 0.05, 0); b.matrix = esq.repouso[k]
        if esq.pais[k] is not None:
            b.parent = ad.edit_bones[esq.nomes[esq.pais[k]]]
    bpy.ops.object.mode_set(mode="OBJECT")

    def para_blender(nome, malha):
        me = bpy.data.meshes.new(nome); me.from_pydata([tuple(v) for v in malha.v], [], malha.f)
        uv = me.uv_layers.new(name="UVMap").data
        for p in me.polygons:
            p.use_smooth = True; p.material_index = malha.mat[p.index]
            for l, c in zip(p.loop_indices, malha.uv[p.index]):
                uv[l].uv = c
        me.update()
        return me
    me = para_blender(nome, malha)
    if malha.macio:
        normais = [v.normal.copy() for v in me.vertices]
        for i, n in malha.macio.items():
            normais[i] = (normais[i] * 0.45 + n * 0.55).normalized()
        me.normals_split_custom_set_from_vertices(normais)
    m = bpy.data.materials.new("corpo"); m.use_nodes = True
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = imagem
    bsdf = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(t.outputs["Color"], bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value = 1.0
    me.materials.append(m)
    for qual, cor in (("olhos", olhos), ("marcas", marcas)):  # materiais 1 e 2, acesos no jogo
        if cor:
            e = bpy.data.materials.new(qual); e.use_nodes = True
            e.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*rgb(cor), 1)
            me.materials.append(e)
    obj = bpy.data.objects.new(nome, me); sc.collection.objects.link(obj)
    grupos = {n: obj.vertex_groups.new(name=n) for n in esq.nomes}
    for i, p in enumerate(malha.pesos):
        p = dict(sorted(p.items(), key=lambda k: -k[1])[:4]); soma = sum(p.values())
        assert soma > 0, f"vértice {i} sem osso"
        for n, w in p.items():
            grupos[n].add([i], w / soma, "REPLACE")
    obj.parent = arm; obj.modifiers.new("a", "ARMATURE").object = arm
    for n, peca, osso, onde in soltas:
        o = bpy.data.objects.new(n, para_blender(n, peca)); sc.collection.objects.link(o)
        o.data.materials.append(m)
        o.parent = arm; o.parent_type = "BONE"; o.parent_bone = osso
        bpy.context.view_layer.update()
        o.matrix_world = onde
    bpy.context.view_layer.update()

    locais = [(esq.repouso[esq.pais[k]].inverted() @ esq.repouso[k] if esq.pais[k] is not None else esq.repouso[k]).inverted() for k in range(len(esq.nomes))]
    arm.animation_data_create()
    for clipe, poses in esq.clipes.items():
        acao = bpy.data.actions.new(clipe); arm.animation_data.action = acao
        antes = {}
        for q, pose in enumerate(poses):
            for k, n in enumerate(esq.nomes):
                pai = esq.pais[k]
                m = locais[k] @ (pose.g[pai].inverted() @ pose.g[k] if pai is not None else pose.g[k])
                pb = arm.pose.bones[n]; pb.rotation_mode = "QUATERNION"
                r = m.to_quaternion()
                if n in antes and antes[n].dot(r) < 0:
                    r.negate()
                antes[n] = r
                pb.rotation_quaternion = r; pb.location = m.to_translation()
                pb.keyframe_insert("rotation_quaternion", frame=q); pb.keyframe_insert("location", frame=q)
                if n in getattr(esq, "escalam", ()):
                    pb.scale = m.to_scale(); pb.keyframe_insert("scale", frame=q)
        faixa_nla = arm.animation_data.nla_tracks.new(); faixa_nla.name = clipe
        s = faixa_nla.strips.new(clipe, 0, acao); s.name = clipe
        if acao.slots:
            s.action_slot = acao.slots[0]
        arm.animation_data.action = None
    sc.frame_start = 0; sc.frame_end = max(len(p) for p in esq.clipes.values()) - 1
    for o in sc.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(pasta, nome + ".glb"), export_format="GLB", use_selection=True,
                              export_animation_mode="NLA_TRACKS", export_yup=True, export_tangents=False,
                              export_image_format="AUTO", export_optimize_animation_size=True)
    # A imagem já vai dentro do .glb, e o Godot a solta ao lado dele.
    png = os.path.join(pasta, nome + "_tex.png")
    if os.path.exists(png):
        os.remove(png)
    tri = triangulos(malha)
    print(f"PRONTO {nome}: {tri} triangulos, {len(esq.nomes)} ossos, clipes " + ", ".join(f"{c} {(len(p) - 1) / QPS:.2f}s" for c, p in esq.clipes.items()))
    assert tri <= 8000, "passou de 8 mil triângulos"
