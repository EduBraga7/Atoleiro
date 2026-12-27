"""Peças do gerador da Serra do Barreiro: ruído barato em grade grande e estradas esparsas.

A grade tem 16,7 milhões de células; a estrada só mexe nas que estão perto dela, por isso cada
Via guarda uma lista de células em vez de mapas inteiros."""
import numpy as np
from scipy.interpolate import splev, splprep
from scipy.ndimage import gaussian_filter1d, zoom
from scipy.spatial import cKDTree


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Mapa:
    def __init__(self, lado, celula, semente):
        self.lado, self.celula, self.meio = lado, celula, (lado - 1) / 2
        self.rng = np.random.default_rng(semente)
        self.eixo = ((np.arange(lado) - self.meio) * celula).astype("f4")
        self.X, self.Z = np.meshgrid(self.eixo, self.eixo)
        # Grade grossa (4 células): o que muda devagar é calculado nela e ampliado.
        self.n = lado // 4
        self.eixo_g = ((np.arange(self.n) * 4 + 1.5 - self.meio) * celula).astype("f4")
        self.GX, self.GZ = np.meshgrid(self.eixo_g, self.eixo_g)

    def grosso(self, escala, oitavas=4, ganho=0.5):
        """Ruído na grade grossa, média 0, amplitude ~1."""
        total, amp, soma, metros = np.zeros((self.n, self.n), "f4"), 1.0, 0.0, self.n * self.celula * 4
        for _ in range(oitavas):
            k = max(4, int(np.ceil(metros / escala)) + 3)
            g = self.rng.standard_normal((k, k)).astype("f4")
            total += amp * zoom(g, self.n / (k - 3), order=3)[:self.n, :self.n]
            soma, amp, escala = soma + amp, amp * ganho, escala / 2.03
        return total / soma

    def ampliar(self, g):
        i = np.clip((np.arange(self.lado) + 0.5) / 4 - 0.5, 0, self.n - 1.001)
        a, f = i.astype(int), (i % 1).astype("f4")
        g = g.astype("f4")
        h = g[a] * (1 - f[:, None]) + g[a + 1] * f[:, None]
        return h[:, a] * (1 - f) + h[:, a + 1] * f

    def largo(self, escala, oitavas=4):
        return self.ampliar(self.grosso(escala, oitavas))

    def miudo(self, escala, oitavas=3):
        """Ruído fino, repetido a cada 256 m: ninguém percebe nesta escala e custa quase nada."""
        n = 512
        f = np.hypot(*np.meshgrid(np.fft.fftfreq(n, self.celula), np.fft.fftfreq(n, self.celula))).astype("f4")
        espectro, amp, lista = np.zeros((n, n), complex), 1.0, 0
        for k in range(oitavas):
            banda = np.exp(-((f * escala / 2.0 ** k - 1) / 0.55) ** 2)
            c = np.fft.fft2(self.rng.standard_normal((n, n))) * banda
            c /= np.abs(np.fft.ifft2(c)).std() + 1e-9
            espectro, lista, amp = espectro + c * amp, lista + amp, amp * 0.5
        q = np.real(np.fft.ifft2(espectro)).astype("f4")
        q /= q.std() * 2.2
        return np.tile(q, (self.lado // n, self.lado // n))

    def celulas(self, x, z):
        return (np.clip(np.round(np.asarray(z) / self.celula + self.meio).astype(int), 0, self.lado - 1),
                np.clip(np.round(np.asarray(x) / self.celula + self.meio).astype(int), 0, self.lado - 1))

    def ler(self, m, x, z):
        return m[self.celulas(x, z)]

    def janela(self, x, z, raio):
        """Fatia quadrada em volta de um ponto e as coordenadas dela."""
        a = max(0, int((z - raio) / self.celula + self.meio)), min(self.lado, int((z + raio) / self.celula + self.meio) + 2)
        b = max(0, int((x - raio) / self.celula + self.meio)), min(self.lado, int((x + raio) / self.celula + self.meio) + 2)
        s = np.s_[a[0]:a[1], b[0]:b[1]]
        return s, self.X[s], self.Z[s]

    def caixa(self, X, Z, x, z, rumo, lx, lz):
        """Distância com sinal até um retângulo girado (negativa dentro)."""
        a = np.radians(rumo)
        dx, dz = X - x, Z - z
        u, v = dx * np.cos(a) - dz * np.sin(a), dx * np.sin(a) + dz * np.cos(a)
        qx, qz = np.abs(u) - lx / 2, np.abs(v) - lz / 2
        return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0)


class Via:
    """Curva suave pelos pontos (x, z) e as células a até `banda` metros dela."""

    def __init__(self, mapa, nome, pontos, tipo="terra", meia=2.9, rampa=0.13, suavizar=10.0, banda=26, pinos=()):
        self.mapa, self.nome, self.tipo, self.meia, self.rampa, self.pinos = mapa, nome, tipo, meia, rampa, list(pinos)
        p = np.array(pontos, float)
        tck, _ = splprep(p.T, s=suavizar, k=min(3, len(p) - 1))
        grosso = np.array(splev(np.linspace(0, 1, 4000), tck))
        s = np.r_[0, np.cumsum(np.hypot(*np.diff(grosso)))]
        self.s = np.linspace(0, s[-1], int(s[-1] / 0.3) + 2)
        self.x, self.z = np.interp(self.s, s, grosso[0]), np.interp(self.s, s, grosso[1])
        # A curva suavizada foge das pontas: puxa de volta, senão a estrada não encosta na outra.
        for i, (a, b) in ((0, p[0]), (-1, p[-1])):
            w = np.exp(-np.abs(self.s - self.s[i]) / 14)
            ex, ez = a - self.x[i], b - self.z[i]
            self.x, self.z = self.x + ex * w, self.z + ez * w
        tx, tz = np.gradient(self.x), np.gradient(self.z)
        n = np.hypot(tx, tz)
        self.tx, self.tz = tx / n, tz / n
        self.arvore = cKDTree(np.column_stack([self.x, self.z]))
        self.y = np.zeros_like(self.s)
        if banda:
            self.celulas(banda)

    def celulas(self, banda):
        m = self.mapa
        k = 8
        passo = k * m.celula
        g = np.unique(np.floor((np.column_stack([self.z, self.x]) / m.celula + m.meio) / k).astype(int), axis=0)
        r = int(np.ceil(banda / passo)) + 1
        viz = np.array([(a, b) for a in range(-r, r + 1) for b in range(-r, r + 1) if np.hypot(a, b) <= r + 0.8])
        blocos = np.unique((g[:, None] + viz[None]).reshape(-1, 2), axis=0)
        blocos = blocos[(blocos >= 0).all(1) & (blocos < m.lado // k).all(1)]
        sub = np.array([(a, b) for a in range(k) for b in range(k)])
        c = (blocos[:, None] * k + sub[None]).reshape(-1, 2)
        z, x = (c[:, 0] - m.meio) * m.celula, (c[:, 1] - m.meio) * m.celula
        d, i = self.arvore.query(np.column_stack([x, z]), workers=-1)
        f = d < banda
        self.cel = (c[f, 0], c[f, 1])
        self.dist, self.i = d[f].astype("f4"), i[f]
        self.ao_longo = self.s[self.i]
        self.lateral = (x[f] - self.x[self.i]) * -self.tz[self.i] + (z[f] - self.z[self.i]) * self.tx[self.i]

    def perto(self, x, z):
        return int(self.arvore.query((x, z))[1])

    def assentar(self, solo, pinos, alisar=14.0):
        """Altura do leito: segue o relevo, passa pelos pinos (x, z, altura) e respeita a rampa."""
        passo = self.s[1]
        y = gaussian_filter1d(self.mapa.ler(solo, self.x, self.z).astype(float), alisar / passo, mode="nearest")
        pinos = sorted((self.s[self.perto(p[0], p[1])], p[2]) for p in pinos)
        if pinos:
            sp, alt = np.array(pinos).T
            y = y + np.interp(self.s, sp, alt - np.interp(sp, self.s, y))
        d = np.diff(self.s) * self.rampa
        # Envelope de rampa sem laço: máximo corrente de y + rampa * s, nos dois sentidos.
        r = self.s * self.rampa
        cima = np.minimum(np.minimum.accumulate(y - r) + r, np.minimum.accumulate((y + r)[::-1])[::-1] - r)
        baixo = np.maximum(np.maximum.accumulate(y + r) - r, np.maximum.accumulate((y - r)[::-1])[::-1] + r)
        y = (cima + baixo) / 2
        # Pino é obrigatório: a altura fica no leque de rampa de cada um deles.
        if pinos:
            sobe = self.rampa * 1.02
            menos = np.max([alt - sobe * np.abs(self.s - q) for q, alt in pinos], axis=0)
            mais = np.min([alt + sobe * np.abs(self.s - q) for q, alt in pinos], axis=0)
            y = np.where(menos > mais, (menos + mais) / 2, np.clip(y, menos, mais))
        self.y = gaussian_filter1d(y, 3.0 / passo, mode="nearest")

    def trecho(self, a, b, folga=6.0):
        sa, sb = sorted((self.s[self.perto(*a)], self.s[self.perto(*b)]))
        return suave(sa - folga, sa + folga, self.ao_longo) * suave(sb + folga, sb - folga, self.ao_longo)

    def rumo(self, i):
        return float(np.degrees(np.arctan2(-self.tx[i], -self.tz[i])))

    def ao_lado(self, x, z, d):
        """Ponto a `d` metros à direita (d > 0) do caminho, com o rumo dele."""
        i = self.perto(x, z)
        return float(self.x[i] - self.tz[i] * d), float(self.z[i] + self.tx[i] * d), self.rumo(i)

    def fileira(self, a, b, lado, passo):
        sa, sb = self.s[self.perto(*a)], self.s[self.perto(*b)]
        saida = []
        for q in np.linspace(sa, sb, max(2, int(abs(sb - sa) / passo) + 1)):
            i = min(np.searchsorted(self.s, q), len(self.s) - 1)
            saida.append((float(self.x[i] - self.tz[i] * lado), float(self.z[i] + self.tx[i] * lado), i))
        return saida
