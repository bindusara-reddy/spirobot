"""Contact-limited kinematics for the SpiRobs grasp: wrap, lift, lower, release.
Works in mm in the XZ (curl) plane; writes per-frame joint angles for Blender."""
import numpy as np, json, math, sys

N, B, DTH, W0, RATIO, GAP = 22, 0.22, math.radians(30), 40.0, 0.62, 0.36
q = math.exp(-B * DTH); L0 = RATIO * W0; g0 = GAP / 2
MAXA = math.radians(math.degrees(math.atan(GAP * RATIO * 2)) * 0.9)
zpos = lambda s: L0 * (1 - q**s) / (1 - q)
wid = lambda s: W0 * q**s
seg = [zpos(j + 1) - zpos(j) for j in range(N)]

def local_pts(j):
    """Sample points of link j (incl. its web to the next pivot) in its pivot frame."""
    pts = []
    for s in np.linspace(j + g0, j + 1 - g0, 5):
        z = zpos(s) - zpos(j); h = wid(s) / 2
        pts += [(h, z), (0.5 * h, z), (0, z), (-h, z)]
    if j == N - 1:                                   # rounded tip
        s = j + 1 - g0; r = wid(s) / 2; z0 = zpos(s) - zpos(j)
        pts += [(r * math.cos(t), z0 + r * math.sin(t)) for t in np.linspace(0, math.pi, 7)]
    return np.array(pts)
LP = [local_pts(j) for j in range(N)]

def fk(ang, base=(0.0, 0.0)):
    """Return world points of every link and the pivots, for joint angles ang."""
    P = np.array(base, float); phi = 0.0; out, piv = [], []
    for j in range(N):
        phi += ang[j]
        d = np.array([math.sin(phi), math.cos(phi)]); xa = np.array([math.cos(phi), -math.sin(phi)])
        piv.append(P.copy())
        out.append(P + LP[j][:, :1] * xa + LP[j][:, 1:] * d)
        P = P + seg[j] * d
    return out, piv

def link_world(j, P, phi):
    d = np.array([math.sin(phi), math.cos(phi)]); xa = np.array([math.cos(phi), -math.sin(phi)])
    return P + LP[j][:, :1] * xa + LP[j][:, 1:] * d

def smooth(x):
    x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)

def simulate(C, R, clear=1.0, F=300, lift=60.0):
    C = np.array(C, float)
    A = np.zeros((F + 1, N)); base_z = np.zeros(F + 1); ball = np.zeros((F + 1, 2))
    G0, G1, LIFT0, LIFT1, DOWN0, DOWN1, REL0 = 15, 125, 135, 175, 195, 235, 240
    prev = np.zeros(N)
    for f in range(1, F + 1):
        if f <= G1 + 5:                                   # grasp: base-first wrap, contact-limited
            tgt = np.array([MAXA * smooth((f - (G0 + j * 2.6)) / 38) for j in range(N)])
            a = np.zeros(N); P = np.zeros(2); phi = 0.0
            for j in range(N):
                def ok(x, P=P, phi=phi, j=j):
                    # link j at the trial angle, every link above it at last frame's angle
                    Pk, ph = P.copy(), phi + x
                    for k in range(j, N):
                        if k > j: ph += prev[k]
                        if np.min(np.linalg.norm(link_world(k, Pk, ph) - C, axis=1)) < R + clear: return False
                        Pk = Pk + seg[k] * np.array([math.sin(ph), math.cos(ph)])
                    return True
                lo, hi = 0.0, tgt[j]
                if ok(hi): x = hi
                elif not ok(lo): x = prev[j]
                else:
                    for _ in range(30):
                        m = (lo + hi) / 2
                        lo, hi = (m, hi) if ok(m) else (lo, m)
                    x = lo
                x = max(x, prev[j]) if ok(max(x, prev[j])) else x   # never let go mid-grasp
                a[j] = x; phi += x; P = P + seg[j] * np.array([math.sin(phi), math.cos(phi)])
            prev = a.copy(); A[f] = a; ball[f] = C
        else:
            A[f] = prev; ball[f] = C
        # lift / lower the whole robot (ball rides along while held)
        up = lift * (smooth((f - LIFT0) / (LIFT1 - LIFT0)) - smooth((f - DOWN0) / (DOWN1 - DOWN0)))
        base_z[f] = up; ball[f] = C + [0, up]
        if f >= REL0:                                     # release: tip unrolls first
            A[f] = prev * np.array([1 - smooth((f - (REL0 + (N - 1 - j) * 1.4)) / 30) for j in range(N)])
    # verify: minimum clearance over all frames
    mind = 1e9
    for f in range(1, F + 1):
        pts, _ = fk(A[f], (0, base_z[f]))
        mind = min(mind, min(np.min(np.linalg.norm(p - ball[f], axis=1)) for p in pts) - R)
    return A, base_z, ball, mind

if __name__ == "__main__":
    R = float(sys.argv[1]); cx = float(sys.argv[2]); cz = float(sys.argv[3])
    A, bz, ball, mind = simulate((cx, cz), R)
    wrapped = np.degrees(A[125]).round(1)
    print("R", R, "C", (cx, cz), "min clearance %.2f mm" % mind)
    print("grasp angles (deg):", wrapped.tolist())
    print("contact links:", [j for j in range(N) if wrapped[j] < math.degrees(MAXA) - 0.1])
    json.dump({"N": N, "frames": 300, "fps": 30, "angles": A[1:].tolist(),
               "base_z_mm": bz[1:].tolist(), "ball_xz_mm": ball[1:].tolist(), "ball_r_mm": R,
               "ball_rest_mm": [cx, cz]}, open("grasp.json", "w"))
