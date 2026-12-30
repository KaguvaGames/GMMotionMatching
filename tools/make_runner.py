"""Makes the demo's runner (datafiles/runner.body): a body around the bones of the motion database, from smooth shapes, with its colours and
weights. Own work of this repository. numpy only.   python tools/make_runner.py [preview.png]"""
import numpy as np, sys, os, struct
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, '..', 'source', 'GMMotionMatching_gml', 'datafiles', 'runner.body')
# the bones as in the 100STYLE recordings, y up, metres
B = [('Hips', -1, (0, 0, 0)), ('Chest', 0, (0, .1295, 0)), ('Chest2', 1, (0, .1028, 0)), ('Chest3', 2, (0, .0929, 0)), ('Chest4', 3, (0, .0929, 0)), ('Neck', 4, (0, .133, 0)), ('Head', 5, (0, .0896, .001)),
     ('RightCollar', 4, (-.0319, .0745, 0)), ('RightShoulder', 7, (-.1579, 0, 0)), ('RightElbow', 8, (-.3115, 0, 0)), ('RightWrist', 9, (-.2554, 0, 0)), ('LeftCollar', 4, (.0319, .0745, 0)), ('LeftShoulder', 11, (.1579, 0, 0)), ('LeftElbow', 12, (.3115, 0, 0)), ('LeftWrist', 13, (.2554, 0, 0)),
     ('RightHip', 0, (-.107, .001, 0)), ('RightKnee', 15, (0, -.437, 0)), ('RightAnkle', 16, (0, -.432, .001)), ('RightToe', 17, (0, -.097, .192)), ('LeftHip', 0, (.107, .001, 0)), ('LeftKnee', 19, (0, -.437, 0)), ('LeftAnkle', 20, (0, -.432, .001)), ('LeftToe', 21, (0, -.097, .192))]
N = {b[0]: i for i, b in enumerate(B)}; P = np.zeros((len(B), 3))
for i, (n, p, o) in enumerate(B): P[i] = (P[p] if p >= 0 else 0) + np.array(o)
V = lambda *a: np.array(a, float)
length = lambda v: np.sqrt((v * v).sum(-1))
def rod(p, a, b, ra, rb, flat=(1, 1, 1)):
    f = np.array(flat, float); q = (p - a) / f; d = (np.array(b, float) - a) / f; h = np.clip((q @ d) / max(1e-9, d @ d), 0, 1); return length(q - h[..., None] * d) - (ra + (rb - ra) * h)
def egg(p, c, r):
    r = np.array(r, float); q = (p - c) / r; k = length(q); g = length(q / r); return np.where(k < 1e-6, -r.min(), k * (k - 1) / np.maximum(g, 1e-6))
def join(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def cut(a, b, k): return -join(-a, b, k)
FLOOR = P[N['LeftToe']][1] - .018

def suit(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0])           # left and right are the same
    d = egg(q, V(0, -.005, -.012), (.146, .115, .108))
    d = join(d, egg(q, V(.062, -.055, -.055), (.076, .085, .070)), .05)
    d = join(d, rod(q, V(0, .06, 0), V(0, .20, .004), .112, .118, (1.12, 1, .84)), .06)
    d = join(d, egg(q, V(0, .315, .000), (.166, .160, .110)), .06)
    d = join(d, egg(q, V(.070, .365, .052), (.085, .060, .042)), .05)
    d = join(d, rod(q, V(.03, .475, -.014), V(.17, .492, -.002), .060, .060), .05)   # the shoulders' line
    d = join(d, rod(q, V(0, .47, -.008), V(0, .575, .000), .078, .066), .05)
    s, e, w = P[N['LeftShoulder']], P[N['LeftElbow']], P[N['LeftWrist']]
    arm = join(egg(q, s + V(-.002, -.006, 0), (.066, .062, .060)), rod(q, s, e, .050, .037), .03)
    arm = join(arm, egg(q, s + V(.13, .002, .010), (.085, .043, .043)), .03)
    fore = join(rod(q, e, w, .038, .026), egg(q, e + V(.075, 0, .002), (.090, .041, .040)), .03)
    d = join(d, join(arm, fore, .02), .035)
    h, k, a = P[N['LeftHip']], P[N['LeftKnee']], P[N['LeftAnkle']]
    leg = join(rod(q, h + V(-.008, -.02, -.004), k, .084, .050), egg(q, h + V(.006, -.16, .016), (.082, .165, .082)), .05)
    shin = join(rod(q, k, a, .049, .035), egg(q, k + V(.004, -.125, -.026), (.060, .125, .062)), .04)
    return join(d, join(leg, shin, .025), .035)
def gloves(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); w = P[N['LeftWrist']]
    d = join(rod(q, w + V(-.055, 0, 0), w + V(.01, 0, 0), .036, .031), egg(q, w + V(.055, -.004, .002), (.052, .021, .043)), .02)
    for i, z in enumerate((.031, .010, -.011, -.030)):
        m = w + V(.092, -.006, z); n = m + V(.034 - .004 * abs(i - 1), -.016, 0); d = join(d, rod(q, m, n, .0115, .0110), .006); d = join(d, rod(q, n, n + V(.012, -.030, -.002), .0110, .0095), .005)
    return join(d, join(rod(q, w + V(.03, -.006, .034), w + V(.066, -.020, .058), .0135, .012), rod(q, w + V(.066, -.020, .058), w + V(.090, -.032, .054), .012, .0105), .006), .010)
def shoes(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); a, t = P[N['LeftAnkle']], P[N['LeftToe']]
    d = join(rod(q, a + V(0, .035, -.006), a + V(0, -.035, -.012), .046, .046), rod(q, a + V(0, -.050, -.030), t + V(0, .024, -.02), .044, .038, (1, .90, 1)), .035)
    d = join(d, egg(q, t + V(.002, .020, .012), (.047, .032, .056)), .03)
    return d
def soles(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); a, t = P[N['LeftAnkle']], P[N['LeftToe']]
    flat = lambda c: V(c[0], 0, c[2])
    r = q.copy(); r[..., 1] = 0
    out = join(rod(r, flat(a) + V(0, 0, -.038), flat(t) + V(0, 0, -.02), .049, .054), rod(r, flat(t) + V(0, 0, -.02), flat(t) + V(0, 0, .046), .054, .044), .02)
    mid = FLOOR + .017 + .010 * np.clip((flat(t)[2] - q[..., 2]) / .2, 0, 1); hh = .017 + .010 * np.clip((flat(t)[2] - q[..., 2]) / .2, 0, 1)
    hh = hh + 0; up = np.abs(q[..., 1] - mid) - hh
    return np.maximum(join(out, up, .001) if False else np.maximum(out, up), -1) + 0 * up - 0
def helmet(p):
    h = P[N['Head']]; d = join(egg(p, h + V(0, .105, -.004), (.098, .120, .118)), egg(p, h + V(0, .022, .026), (.076, .072, .086)), .05)
    fin = rod(p, h + V(0, .205, .065), h + V(0, .195, -.115), .020, .018, (.8, 1, 1))
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); ear = egg(q, h + V(.092, .075, .000), (.018, .034, .034))
    return join(join(d, fin, .025), ear, .008)
def pack(p):
    d = rod(p, V(0, .27, -.115), V(0, .40, -.118), .040, .044, (1.9, 1, .75)); return d
PIECES = [(suit, .0125), (gloves, .0072), (shoes, .0100), (soles, .0085), (helmet, .0095), (pack, .0110)]
# colours: 0 suit, 1 white, 2 coral, 3 dark, 4 visor, 5 light, 6 soles
COLORS = [(38, 48, 92), (238, 240, 248), (255, 92, 70), (24, 26, 40), (16, 22, 44), (90, 235, 255), (250, 250, 252)]
def bands(kind, q):
    """functions that are 0 on the seams of the colours; colour(p) picks"""
    x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]; h = P[N['Head']]
    if kind == 0:
        s, k, e = P[N['LeftShoulder']], P[N['LeftKnee']], P[N['LeftElbow']]
        yoke = y - .40 - .16 * x; return [yoke, x - (s[0] + .070), x - (e[0] - .055), x - (e[0] + .035), y - (k[1] + .10 + .0), y - (k[1] - .095), y + .105 - .35 * np.clip(x - .06, 0, .1), np.abs(x - .165 - 0) - .0, y - .085 - 0, y - .062, y - (P[N['LeftAnkle']][1] + .12), y - (P[N['LeftAnkle']][1] + .095), y - .545]
    if kind == 2: return [y - (P[N['LeftAnkle']][1] + .012), z - .125, z - .045, z - .070]
    if kind == 4: return [egg(q, h + V(0, .085, .098), (.086, .050, .075)), x - .020]
    if kind == 1: return [x - (P[N['LeftWrist']][0] - .030), x - (P[N['LeftWrist']][0] - .042)]
    if kind == 5: return [x - .022]
    return []
def colour(kind, q):
    x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]; c = np.zeros(len(q), int); b = bands(kind, q); a = P[N['LeftAnkle']]; e = P[N['LeftElbow']]
    if kind == 0:
        arm = x > .185; leg = y < -.10
        c[(b[0] > 0) & ~leg] = 1; c[arm & (b[1] > 0)] = 0; c[arm & (b[2] > 0) & (b[3] < 0)] = 3
        c[leg & (b[4] < 0) & (b[5] > 0)] = 3; c[(b[8] < 0) & (b[9] > 0) & ~arm] = 2; c[leg & (b[10] < 0) & (b[11] > 0)] = 5
        c[(b[12] > 0) & (x < .10)] = 3
    elif kind == 1: c[:] = 1; c[(b[0] < 0) & (b[1] > 0)] = 5; c[b[1] < 0] = 2
    elif kind == 2: c[:] = 2; c[b[0] > 0] = 3; c[b[1] > 0] = 1; c[(b[2] > 0) & (b[3] < 0) & (y < a[1] - .02)] = 1
    elif kind == 3: c[:] = 6
    elif kind == 4: c[:] = 1; c[b[1] < 0] = 2; c[(b[0] < 0) & (z > 0)] = 4; c[(np.abs(q[:, 0]) > .101)] = 5
    elif kind == 5: c[:] = 3; c[b[0] < 0] = 5
    return c

def surface(f, step, box):
    """surface nets: one corner in each cell that the surface goes through"""
    lo, hi = box; n = np.ceil((hi - lo) / step).astype(int) + 1; g = [lo[i] + np.arange(n[i]) * step for i in range(3)]
    G = np.stack(np.meshgrid(*g, indexing='ij'), -1); F = np.empty(n)
    for i in range(0, n[0], 16): F[i:i + 16] = f(G[i:i + 16])
    neg = F < 0; c = [n[0] - 1, n[1] - 1, n[2] - 1]; cnt = np.zeros(c); pos = np.zeros((*c, 3)); O = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    S = lambda A, o: A[o[0]:o[0] + c[0], o[1]:o[1] + c[1], o[2]:o[2] + c[2]]
    for a in O:
        for ax in range(3):
            if a[ax]: continue
            b = list(a); b[ax] = 1; fa, fb = S(F, a), S(F, b); hit = (fa < 0) != (fb < 0); t = np.where(hit, fa / np.where(hit, fa - fb, 1), 0)
            for k in range(3): pos[..., k] += hit * (a[k] + (t if k == ax else 0))
            cnt += hit
    on = cnt > 0; idx = -np.ones(c, int); idx[on] = np.arange(on.sum()); cell = np.stack(np.nonzero(on), -1); v = lo + (cell + pos[on] / cnt[on][:, None]) * step
    faces = []
    for ax in range(3):
        u, w = [(1, 2), (2, 0), (0, 1)][ax]; A = [slice(1, n[i] - 1) for i in range(3)]; A[ax] = slice(0, n[ax] - 1); B2 = list(A); B2[ax] = slice(1, n[ax])
        h = neg[tuple(A)] != neg[tuple(B2)]; at = np.stack(np.nonzero(h), -1) + [0 if i == ax else 1 for i in range(3)]; flip = neg[tuple(A)][h]
        d = []
        for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)): q = at.copy(); q[:, u] -= du; q[:, w] -= dw; d.append(idx[q[:, 0], q[:, 1], q[:, 2]])
        d = np.stack(d, 1); d[~flip] = d[~flip][:, ::-1]; faces.append(d)
    return v, np.concatenate(faces)
def grad(f, p, e=.0015): return np.stack([f(p + V(*(e if i == k else 0 for i in range(3)))) - f(p - V(*(e if i == k else 0 for i in range(3)))) for k in range(3)], -1) / (2 * e)

SEG = {}   # what a bone moves: from itself to its children
def weights(kind, p):
    left = p[:, 0] > 0; W = np.zeros((len(p), len(B)))
    if kind == 4: W[:, N['Head']] = 1; return W
    if kind == 5: W[:, N['Chest3']] = .5; W[:, N['Chest4']] = .5; return W
    x, y = np.abs(p[:, 0]), p[:, 1]; st = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    for side, sel in (('Right', ~left), ('Left', left)):
        i = lambda n: N[side + n]
        a, k = P[i('Ankle')], P[i('Knee')]
        if kind in (2, 3):
            toe = st(.105, .175, p[:, 2]) * (1 if True else 0); up = st(a[1] + .0, a[1] + .07, y) if kind == 2 else 0 * y
            W[sel, i('Toe')] = toe[sel]; W[sel, i('Ankle')] = ((1 - toe) * (1 - up))[sel]; W[sel, i('Knee')] = ((1 - toe) * up)[sel]; continue
        if kind == 1: up = st(P[i('Wrist')][0] * (1 if side == 'Left' else -1) - .045, P[i('Wrist')][0] * (1 if side == 'Left' else -1) + .012, x); W[sel, i('Wrist')] = up[sel]; W[sel, i('Elbow')] = 1 - up[sel]; continue
        sx, ex, wx = [abs(P[i(n)][0]) for n in ('Shoulder', 'Elbow', 'Wrist')]
        low = 1 - st(k[1] - .055, k[1] + .055, y); ank = 1 - st(a[1] - .01, a[1] + .06, y); leg = 1 - st(-.10, .055, y + .30 * (.10 - np.clip(x, 0, .2)))
        arm = st(sx - .055, sx + .060, x) * st(.30, .40, y + .5 * np.clip(x - .19, 0, .2)); fore = st(ex - .045, ex + .045, x); hand = st(wx - .03, wx + .02, x)
        col = st(.05, .15, x) * st(.36, .46, y)
        W[sel, i('Hip')] = (leg * (1 - low))[sel]; W[sel, i('Knee')] = (leg * low * (1 - ank))[sel]; W[sel, i('Ankle')] = (leg * low * ank)[sel]
        W[sel, i('Shoulder')] = (arm * (1 - fore))[sel]; W[sel, i('Elbow')] = (arm * fore * (1 - hand))[sel]; W[sel, i('Wrist')] = (arm * fore * hand)[sel]
        rest = (1 - leg) * (1 - arm); W[sel, i('Collar')] = (rest * col)[sel]; rest = rest * (1 - col); up = y
        lv = [('Hips', 0), ('Chest', P[1][1]), ('Chest2', P[2][1]), ('Chest3', P[3][1]), ('Chest4', P[4][1]), ('Neck', P[5][1]), ('Head', P[6][1])]
        for j, (n, h) in enumerate(lv):
            t = (st(h - .045, h + .045, up) if j else 1) - (st(lv[j + 1][1] - .045, lv[j + 1][1] + .045, up) if j + 1 < len(lv) else 0); W[sel, N[n]] = (rest * t)[sel]
    return W

def split(kind, i, v, t):
    d = bands(kind, v)[i]; e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); u, back = np.unique(e, axis=0, return_inverse=True); back = back.reshape(3, -1).T
    a, b = v[u[:, 0]], v[u[:, 1]]; da, db = d[u[:, 0]], d[u[:, 1]]; at = np.where(da * db < 0, da / np.where(da == db, 1, da - db), 0)
    on = (at > .04) & (at < .96); on &= colour(kind, a + (b - a) * np.clip(at - .03, 0, 1)[:, None]) != colour(kind, a + (b - a) * np.clip(at + .03, 0, 1)[:, None])
    num = np.full(len(u), -1); num[on] = len(v) + np.arange(on.sum()); v = np.concatenate([v, (a + (b - a) * at[:, None])[on]]); out = []
    for tri, m in zip(t, num[back]):
        k = (m >= 0).sum()
        if k == 0: out.append(tri); continue
        if k == 1: r = int(np.argmax(m >= 0)); A, B, C = np.roll(tri, -r); M = m[r]; out += [(A, M, C), (M, B, C)]; continue
        if k == 2: r = int(np.argmin(m >= 0)); A, B, C = np.roll(tri, -r); M, N2 = m[(r + 1) % 3], m[(r + 2) % 3]; out += [(A, B, M), (A, M, N2), (M, C, N2)]; continue
        A, B, C = tri; out += [(A, m[0], m[2]), (m[0], B, m[1]), (m[2], m[1], C), (m[0], m[1], m[2])]
    return v, np.array(out)

def make():
    allv, alln, allw, tris, cols = [], [], [], [], []; base = 0
    for kind, (f, step) in enumerate(PIECES):
        lo, hi = {0: (V(-.82, -1.0, -.17), V(.82, .62, .17)), 1: (V(-.94, .40, -.07), V(.94, .54, .10)), 2: (V(-.18, -1.0, -.12), V(.18, -.75, .31)), 3: (V(-.18, -1.0, -.12), V(.18, -.90, .31)), 4: (V(-.14, .55, -.20), V(.14, .92, .17)), 5: (V(-.13, .2, -.19), V(.13, .47, -.06))}[kind]
        parts = [(lo, hi)] if kind in (0, 4, 5) else ([(V(lo[0], lo[1], lo[2]), V(-.64 if kind == 1 else -.02, hi[1], hi[2])), (V(.64 if kind == 1 else .02, lo[1], lo[2]), hi)])
        for box in parts:
            v, q = surface(f, step, box)
            for _ in range(3): g = grad(f, v); v = v - g * (f(v) / np.maximum(.25, (g * g).sum(-1)))[:, None] * .9
            t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
            for i in range(len(bands(kind, v[:1]))): v, t = split(kind, i, v, t)   # triangles are cut where two colours meet
            n = grad(f, v); n /= np.maximum(1e-6, length(n))[:, None]; c = colour(kind, v[t].mean(1))
            allv.append(v); alln.append(n); allw.append(weights(kind, v)); tris.append(t + base); cols.append(c); base += len(v)
    return [np.concatenate(a) for a in (allv, alln, allw, tris, cols)]
if __name__ == '__main__':
    v, n, w, t, c = make(); w = np.maximum(w, 0); top = np.argsort(-w, 1)[:, :4]; tw = np.take_along_axis(w, top, 1); tw /= tw.sum(1, keepdims=True)
    order = np.argsort(c, kind='stable'); t, c = t[order], c[order]
    out = bytearray(struct.pack('<4sIIII', b'BODY', 1, len(v), len(t), len(COLORS)))
    for i, col in enumerate(COLORS): out += struct.pack('<4B', *col, 0)
    out += np.bincount(c, minlength=len(COLORS)).astype('<u4').tobytes()
    q = np.zeros(len(v), dtype=[('p', '<i2', 3), ('n', 'i1', 3), ('j', 'u1', 4), ('w', 'u1', 4), ('z', 'u1')])
    q['p'] = np.round(v[:, [0, 2, 1]] * 20000); q['n'] = np.round(n[:, [0, 2, 1]] * 127); q['j'] = top; wi = np.round(tw * 255).astype(int); wi[:, 0] += 255 - wi.sum(1); q['w'] = wi; out += q.tobytes(); out += t.astype('<u2').tobytes()
    os.makedirs(os.path.dirname(OUT), exist_ok=True); open(OUT, 'wb').write(out); print(len(v), 'corners', len(t), 'triangles', len(out), 'bytes')
    if len(sys.argv) > 1:
        from PIL import Image
        H = 900; im = np.zeros((H, 1800, 3)) + .75
        for k, yaw in enumerate((25, 160, 90)):
            a = np.radians(yaw); R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); pv, pn = v @ R.T, n @ R.T; Z = np.full((H, 1800), -9.)
            sx, sy = [390, 1130, 1660][k] + pv[:, 0] * 440, 420 - pv[:, 1] * 440
            for tri, col in zip(t, c):
                X, Y = sx[tri], sy[tri]; x0, x1, y0, y1 = int(max(0, X.min())), int(min(1799, X.max() + 1)), int(max(0, Y.min())), int(min(H - 1, Y.max() + 1)); d = (X[1] - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (Y[1] - Y[0])
                if d >= 0 or x1 < x0 or y1 < y0: continue
                gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); b1 = ((gx - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (gy - Y[0])) / d; b2 = ((X[1] - X[0]) * (gy - Y[0]) - (gx - X[0]) * (Y[1] - Y[0])) / d; ok = (b1 >= 0) & (b2 >= 0) & (b1 + b2 <= 1); z = pv[tri[0], 2] * (1 - b1 - b2) + pv[tri[1], 2] * b1 + pv[tri[2], 2] * b2; ok &= z > Z[y0:y1 + 1, x0:x1 + 1]
                if not ok.any(): continue
                nn = pn[tri[0]] * (1 - b1 - b2)[..., None] + pn[tri[1]] * b1[..., None] + pn[tri[2]] * b2[..., None]; l = .35 + .65 * np.clip(nn @ V(-.4, .6, .69), 0, 1); s = im[y0:y1 + 1, x0:x1 + 1]; s[ok] = (np.array(COLORS[col]) / 255 * l[..., None])[ok]; Z[y0:y1 + 1, x0:x1 + 1][ok] = z[ok]
        Image.fromarray((np.clip(im, 0, 1) * 255).astype('uint8')).save(sys.argv[1])
