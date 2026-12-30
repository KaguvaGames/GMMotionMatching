"""What the self-test compares run.motion with: numbers worked out here from the .bvh files with matrices, not with the extension's quaternions.
    python tools/make_reference.py <folder with the .bvh files>"""
import numpy as np, sys, os, glob, json
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'source', 'GMMotionMatching_gml', 'datafiles', 'reference.json')
PARTS = [('Neutral_ID', 655, 1555), ('Neutral_FW', 327, 7445), ('Neutral_TR1', 304, 6775), ('Rushed_FR', 399, 2724), ('Rushed_FW', 489, 3514), ('Rushed_ID', 917, 1413), ('Rushed_SR', 329, 1673)]
def read(path):
    head, rest = open(path).read().split('MOTION'); par, off, stack, end = [], [], [], False
    for l in head.splitlines():
        w = l.split()
        if not w: continue
        if w[0] in ('ROOT', 'JOINT'): par.append(stack[-1] if stack else -1); end = False
        elif w[0] == 'End': end = True
        elif w[0] == '{': stack.append(len(par) - 1)
        elif w[0] == '}': stack.pop(); end = False
        elif w[0] == 'OFFSET' and not end: off.append([float(x) / 100 for x in w[1:]])
    return par, np.array(off), np.array([[float(x) for x in l.split()] for l in rest.split('\n')[3:] if l.strip()])
def turn(y, x, z):
    y, x, z = np.radians([y, x, z]); c, s = np.cos, np.sin
    return np.array([[c(y), 0, s(y)], [0, 1, 0], [-s(y), 0, c(y)]]) @ np.array([[1, 0, 0], [0, c(x), -s(x)], [0, s(x), c(x)]]) @ np.array([[c(z), -s(z), 0], [s(z), c(z), 0], [0, 0, 1]])
def place(par, off, row, bone):
    M = []
    for i, p in enumerate(par):
        R = turn(*(row[3:6] if i == 0 else row[3 + i * 3:6 + i * 3])); t = row[:3] / 100 if i == 0 else off[i]; M.append((R, t) if p < 0 else (M[p][0] @ R, M[p][0] @ t + M[p][1]))
    return M[bone]
out, start = [], 0
for name, a, b in PARTS:
    par, off, d = read(glob.glob(os.path.join(sys.argv[1], '**', '*' + name + '.bvh'), recursive=True)[0]); d = d[a:b][::2]; n = len(d)
    ways = np.array([place(par, off, r, 0)[0] @ [0, 0, 1] for r in d]); ways = ways[:, [0, 2]] / np.linalg.norm(ways[:, [0, 2]], axis=1)[:, None]; at = d[:, [0, 2]] / 100
    for k in np.linspace(60, n - 60, 6).astype(int):
        def root(q):
            j = np.arange(-12, 13); g = np.exp(-2 * (j / 6) ** 2); g /= g.sum(); w = (g[:, None] * ways[q + j]).sum(0); return (g[:, None] * at[q + j]).sum(0), w / np.linalg.norm(w)
        p, w = root(k); side = np.array([w[1], -w[0]]); see = lambda v: [float(v @ side), float(v @ w)]; row = []
        for s in (10, 20, 30): row += see(root(k + s)[0] - p)
        for s in (10, 20, 30): row += see(root(k + s)[1])
        toes = [[place(par, off, d[k + s], b2)[1] for s in (-1, 0, 1)] for b2 in (22, 18)]
        for t in toes: row += see(t[1][[0, 2]] - p) + [float(t[1][1])]
        for t in toes + [[d[k + s, :3] / 100 for s in (-1, 0, 1)]]: v = (t[2] - t[0]) * 15; row += see(v[[0, 2]]) + [float(v[1])]
        out.append(dict(frame=start + int(k), features=[round(x, 5) for x in row]))
    start += n
json.dump(dict(frames=start, rows=out), open(OUT, 'w'), separators=(',', ':')); print(start, len(out))
