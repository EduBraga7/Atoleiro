"""Peças comuns dos geradores de terreno: grade, ruído, caminhos e máscaras."""
import numpy as np
from scipy.interpolate import PchipInterpolator, splev, splprep
from scipy.ndimage import gaussian_filter1d, zoom
from scipy.spatial import cKDTree


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Grade:
    def __init__(self, lado, celula, semente):
        self.lado, self.celula = lado, celula
        self.rng = np.random.default_rng(semente)
        eixo = (np.arange(lado) - (lado - 1) / 2) * celula
        self.X, self.Z = np.meshgrid(eixo, eixo)
        self.XZ = np.column_stack([self.X.ravel(), self.Z.ravel()])

    def ruido(self, escala_m, oitavas=4, ganho=0.5):
        """Ruído de valor suave, média 0, amplitude ~1."""
        total, amp, soma = np.zeros((self.lado, self.lado)), 1.0, 0.0
        for _ in range(oitavas):
            n = max(4, int(np.ceil(self.lado * self.celula / escala_m)) + 3)
            g = self.rng.standard_normal((n, n))
            total += amp * zoom(g, self.lado / (n - 3), order=3)[:self.lado, :self.lado]
            soma += amp
            amp *= ganho
            escala_m /= 2.03
        return total / soma

    def ler(self, m, x, z):
        """Valor do mapa na posição (m)."""
        c = np.clip(np.round(np.array([z, x]) / self.celula + (self.lado - 1) / 2).astype(int), 0, self.lado - 1)
        return float(m[c[0], c[1]])

    def ler_varios(self, m, x, z):
        i = np.clip(np.round(np.asarray(z) / self.celula + (self.lado - 1) / 2).astype(int), 0, self.lado - 1)
        j = np.clip(np.round(np.asarray(x) / self.celula + (self.lado - 1) / 2).astype(int), 0, self.lado - 1)
        return m[i, j]


class Caminho:
    """Curva suave pelos pontos (x, z, altura) com distância de cada célula até ela."""

    def __init__(self, grade, pontos, suavizar=0.0, banda=None):
        p = np.array(pontos, float)
        tck, u = splprep(p[:, :2].T, s=suavizar, k=min(3, len(p) - 1))
        t = np.linspace(0, 1, 4000)
        self.x, self.z = splev(t, tck)
        d = np.hypot(np.diff(self.x), np.diff(self.z))
        self.s = np.concatenate([[0], np.cumsum(d)])
        # Altura à parte, monótona entre pontos: spline comum cria lombadas que ninguém pediu.
        self.y = PchipInterpolator(np.interp(u, t, self.s), p[:, 2])(self.s)
        self.y = gaussian_filter1d(self.y, 2.5 / (self.s[-1] / 4000), mode="nearest")
        tx, tz = np.gradient(self.x), np.gradient(self.z)
        n = np.hypot(tx, tz)
        self.tx, self.tz = tx / n, tz / n
        arvore = cKDTree(np.column_stack([self.x, self.z]))
        if banda is None:
            dist, i = arvore.query(grade.XZ, workers=-1)
        else:
            # Exato só até `banda` metros; além disso vale o ponto grosso mais próximo.
            k, n = 8, grade.lado // 8
            c = (np.arange(n) * k + (k - 1) / 2 - (grade.lado - 1) / 2) * grade.celula
            cx, cz = np.meshgrid(c, c)
            d, j = arvore.query(np.column_stack([cx.ravel(), cz.ravel()]), workers=-1)
            i = np.repeat(np.repeat(j.reshape(n, n), k, 0), k, 1).ravel()
            perto = np.repeat(np.repeat((d < banda + k * grade.celula).reshape(n, n), k, 0), k, 1).ravel()
            i[perto] = arvore.query(grade.XZ[perto], workers=-1)[1]
            dist = np.hypot(grade.XZ[:, 0] - self.x[i], grade.XZ[:, 1] - self.z[i])
        self.dist = dist.reshape(grade.X.shape)
        self.i = i.reshape(grade.X.shape)
        self.altura = self.y[self.i]
        self.ao_longo = self.s[self.i]
        self.lateral = (grade.X - self.x[self.i]) * -self.tz[self.i] + (grade.Z - self.z[self.i]) * self.tx[self.i]

    def assentar(self, grade, solo, pinos, rampa, alisar=14.0):
        """Altura do leito a partir do solo: segue o relevo, passa pelos pinos (x, z, altura) e
        nunca é mais íngreme que `rampa`. É o que faz o corte de barranco e o aterro."""
        passo = self.s[-1] / 3999
        y = gaussian_filter1d(grade.ler_varios(solo, self.x, self.z), alisar / passo, mode="nearest")
        if pinos:
            sp = np.array([self.s[self.perto(p[0], p[1])] for p in pinos])
            res = np.array([p[2] for p in pinos]) - np.interp(sp, self.s, y)
            o = np.argsort(sp)
            y = y + np.interp(self.s, sp[o], res[o])
        # Média dos dois envelopes de rampa: o meio-termo entre só cortar e só aterrar.
        cima, baixo, d = y.copy(), y.copy(), np.diff(self.s) * rampa
        for i in range(1, len(y)):
            cima[i], baixo[i] = min(cima[i], cima[i - 1] + d[i - 1]), max(baixo[i], baixo[i - 1] - d[i - 1])
        for i in range(len(y) - 2, -1, -1):
            cima[i], baixo[i] = min(cima[i], cima[i + 1] + d[i]), max(baixo[i], baixo[i + 1] - d[i])
        self.y = gaussian_filter1d((cima + baixo) / 2, 4.0 / passo, mode="nearest")
        self.altura = self.y[self.i]

    def perto(self, x, z):
        return int(np.argmin(np.hypot(self.x - x, self.z - z)))

    def ponto(self, x, z, volta=False):
        i = self.perto(x, z)
        # Rumo em graus no padrão do Godot (frente -Z).
        return {"x": float(self.x[i]), "z": float(self.z[i]),
                "rumo": float(np.degrees(np.arctan2(-self.tx[i], -self.tz[i]))) + (180.0 if volta else 0.0)}

    def ao_lado(self, x, z, d):
        """Ponto a `d` metros à direita (d > 0) do caminho, com o rumo dele."""
        i = self.perto(x, z)
        return self.x[i] - self.tz[i] * d, self.z[i] + self.tx[i] * d, float(np.degrees(np.arctan2(-self.tx[i], -self.tz[i])))

    def trecho(self, a, b, folga=6.0):
        """1 entre os pontos a e b do caminho, com transição."""
        sa, sb = sorted((self.s[self.perto(*a)], self.s[self.perto(*b)]))
        return suave(sa - folga, sa + folga, self.ao_longo) * suave(sb + folga, sb - folga, self.ao_longo)


def previa(arquivo, alt, celula, camadas, nivel_agua, reduz=1):
    """Vista de cima sombreada, para conferir o mapa sem abrir o jogo."""
    from PIL import Image
    alt = alt[::reduz, ::reduz]
    gy, gx = np.gradient(alt, celula * reduz)
    luz = np.clip(0.65 + 0.5 * (gx + gy) / np.sqrt(1 + gx**2 + gy**2), 0.15, 1.2)[..., None]
    cor = np.array([0.62, 0.32, 0.2]) * np.ones((*alt.shape, 3))
    for m, c in camadas:
        cor = cor * (1 - m[::reduz, ::reduz, None]) + np.array(c) * m[::reduz, ::reduz, None]
    agua = (alt < nivel_agua)[..., None]
    cor = np.where(agua, cor * 0.5 + np.array([0.1, 0.2, 0.25]) * 0.6, cor) * luz
    Image.fromarray((np.clip(cor, 0, 1) * 255).astype("u1")).save(arquivo)
