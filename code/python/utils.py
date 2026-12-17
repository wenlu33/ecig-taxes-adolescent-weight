"""Estimation helpers: fixed-effects OLS/2SLS with state-clustered errors,
wild cluster restricted bootstrap, Anderson-Rubin sets, and LaTeX formatting."""
import numpy as np
import pandas as pd
import scipy.stats as ss

FE = ["st", "year", "age", "sex", "grade", "race4"]
CTRL = ["cig_tax", "cigar_tax", "vape_indoor", "smoke_indoor", "flavor_ecig", "urate"]
CTRL_BASE = ["vape_indoor", "flavor_ecig", "urate"]
WEBB = np.array([-np.sqrt(1.5), -1.0, -np.sqrt(0.5), np.sqrt(0.5), 1.0, np.sqrt(1.5)])


# ---------------------------------------------------------------- design
def design(d, ctrl=CTRL, fes=FE):
    """Controls plus one dummy per fixed-effect category (first category dropped) and a constant."""
    cols = [d[c].to_numpy(float) for c in ctrl]
    for f in fes:
        codes = pd.Categorical(d[f]).codes
        for j in range(1, codes.max() + 1):
            cols.append((codes == j).astype(float))
    cols.append(np.ones(len(d)))
    return np.column_stack(cols)


class Partial:
    """Partials the design W out of any column: M_W v = v - W (W'W)^-1 W'v."""

    def __init__(self, W):
        self.W = W
        self.Q = np.linalg.pinv(W.T @ W)

    def __call__(self, M):
        M = np.asarray(M, float)
        one = M.ndim == 1
        M = M[:, None] if one else M
        R = M - self.W @ (self.Q @ (self.W.T @ M))
        return R[:, 0] if one else R


def _bsum(g, G, a):
    return np.bincount(g, weights=a, minlength=G)


def _prep(d, cols, ctrl, fes, cluster="st"):
    d = d[d[cols].notna().all(axis=1)]
    W = design(d, ctrl, fes)
    g = pd.Categorical(d[cluster]).codes
    return d, W, Partial(W), g, g.max() + 1


def _cr1(n, k, G):
    return G / (G - 1) * (n - 1) / (n - k)


# ---------------------------------------------------------------- OLS
def ols(d, y, X, ctrl=CTRL, fes=FE, wild=None, B=9999, seed=20261216):
    """OLS of y on X with controls and fixed effects, CR1 standard errors clustered by state.
    wild: name of one X variable to test with the wild cluster restricted bootstrap (Webb weights)."""
    d, W, P, g, G = _prep(d, [y] + list(X), ctrl, fes)
    n, k = W.shape
    p = len(X)
    Xt = P(d[X].to_numpy(float))
    yt = P(d[y].to_numpy(float))
    XX = Xt.T @ Xt
    b = np.linalg.solve(XX, Xt.T @ yt)
    e = yt - Xt @ b
    sc = np.column_stack([_bsum(g, G, Xt[:, j] * e) for j in range(p)])
    cc = _cr1(n, k + p, G)
    iXX = np.linalg.inv(XX)
    V = cc * iXX @ (sc.T @ sc) @ iXX
    out = dict(b=b, se=np.sqrt(np.diag(V)), n=n, G=G, mean=d[y].mean(), X=list(X))
    if wild is not None:
        out["p_wild"] = wild_p(d, y, X, wild, W, g, G, cc, b[X.index(wild)] / out["se"][X.index(wild)], B, seed)
    return out


def wild_p(d, y, X, wild, W, g, G, cc, t_obs, B=9999, seed=20261216):
    """Wild cluster restricted bootstrap p-value for H0: coefficient on `wild` = 0.
    Uses the closed form for the bootstrap scores, so no N x B matrix is formed."""
    others = [x for x in X if x != wild]
    W2 = np.column_stack([W, d[others].to_numpy(float)]) if others else W
    P2 = Partial(W2)
    xt = P2(d[wild].to_numpy(float))
    et = P2(d[y].to_numpy(float))                     # residual under the null
    S = _bsum(g, G, xt * et)
    xx = _bsum(g, G, xt * xt)
    sxx = xx.sum()
    Z = np.column_stack([_bsum(g, G, xt * W2[:, m]) for m in range(W2.shape[1])])
    Pm = np.column_stack([_bsum(g, G, W2[:, m] * et) for m in range(W2.shape[1])])
    C = np.diag(S) - Z @ P2.Q @ Pm.T
    v = np.random.default_rng(seed).choice(WEBB, size=(G, B))
    bs = S @ v / sxx
    scs = C @ v - np.outer(xx, bs)
    ses = np.sqrt(cc * (scs ** 2).sum(0)) / sxx
    return float(np.mean(np.abs(bs / ses) >= abs(t_obs)))


# ---------------------------------------------------------------- IV
def iv(d, y, x, Z, ctrl=CTRL, fes=FE):
    """2SLS of y on one endogenous x with instruments Z, CR1 errors clustered by state.
    Returns 2SLS, first stage (with cluster-robust F), reduced form, and, for one instrument,
    the Anderson-Rubin 95% confidence set."""
    Z = list(Z)
    d, W, P, g, G = _prep(d, [y, x] + Z, ctrl, fes)
    n, k = W.shape
    yt, xt = P(d[y].to_numpy(float)), P(d[x].to_numpy(float))
    Zt = P(d[Z].to_numpy(float))
    m = len(Z)
    ZZi = np.linalg.inv(Zt.T @ Zt)
    # first stage
    pi = ZZi @ Zt.T @ xt
    ex = xt - Zt @ pi
    sx = np.column_stack([_bsum(g, G, Zt[:, j] * ex) for j in range(m)])
    cc1 = _cr1(n, k + m, G)
    Vpi = cc1 * ZZi @ (sx.T @ sx) @ ZZi
    F = float(pi @ np.linalg.solve(Vpi, pi) / m)
    # reduced form
    rho = ZZi @ Zt.T @ yt
    ey = yt - Zt @ rho
    sy = np.column_stack([_bsum(g, G, Zt[:, j] * ey) for j in range(m)])
    Vrho = cc1 * ZZi @ (sy.T @ sy) @ ZZi
    # 2SLS
    xh = Zt @ pi
    beta = (xh @ yt) / (xh @ xt)
    u = yt - beta * xt
    su = _bsum(g, G, xh * u)
    cc2 = _cr1(n, k + 1, G)
    se_b = np.sqrt(cc2 * (su ** 2).sum()) / abs(xh @ xt)
    out = dict(b=beta, se=se_b, fs=pi, fs_se=np.sqrt(np.diag(Vpi)), F=F, rf=rho, rf_se=np.sqrt(np.diag(Vrho)),
               n=n, G=G, mean=d[y].mean())
    if m == 1:
        a, c = rho[0], pi[0]
        Vyy = cc1 * ZZi[0, 0] ** 2 * (sy[:, 0] ** 2).sum()
        Vxx = cc1 * ZZi[0, 0] ** 2 * (sx[:, 0] ** 2).sum()
        Vxy = cc1 * ZZi[0, 0] ** 2 * (sy[:, 0] * sx[:, 0]).sum()
        out["ar"] = ar_set(a, c, Vyy, Vxx, Vxy, G)
    return out


def ar_set(a, c, Vyy, Vxx, Vxy, G, level=0.95):
    """Anderson-Rubin set {b0: (a - b0 c)^2 <= t^2 (Vyy - 2 b0 Vxy + b0^2 Vxx)}, t with G-1 df.
    a, c: reduced-form and first-stage coefficients; V: their cluster-robust (co)variances."""
    k = ss.t.ppf(1 - (1 - level) / 2, G - 1) ** 2
    A = c * c - k * Vxx
    Bq = -2 * (a * c - k * Vxy)
    Cq = a * a - k * Vyy
    disc = Bq * Bq - 4 * A * Cq
    if A > 0:
        if disc < 0:
            return ("empty", np.nan, np.nan)
        r = np.sort([(-Bq - np.sqrt(disc)) / (2 * A), (-Bq + np.sqrt(disc)) / (2 * A)])
        return ("bounded", r[0], r[1])
    if disc <= 0:
        return ("unbounded", -np.inf, np.inf)
    r = np.sort([(-Bq - np.sqrt(disc)) / (2 * A), (-Bq + np.sqrt(disc)) / (2 * A)])
    return ("rays", r[0], r[1])


# ---------------------------------------------------------------- formatting
def f(x, d=4):
    """Number for LaTeX, with a typeset minus sign and no negative zero."""
    if x is None or (isinstance(x, float) and np.isnan(x)):
        return ""
    v = round(float(x), d)
    v = 0.0 if v == 0 else v
    s = f"{abs(v):.{d}f}"
    return ("\\(-\\)" if v < 0 else "") + s


def se(x, d=4):
    return f"({f(x, d)})"


def pval(p):
    return "0.001" if p < 0.001 else f"{p:.3f}"


def interval(lo, hi, d=4):
    return "{\\footnotesize [" + f(lo, d) + ", " + f(hi, d) + "]}"


def ar_text(ar, d=2):
    kind, lo, hi = ar
    if kind == "bounded":
        return "{\\scriptsize [" + f(lo, d) + ", " + f(hi, d) + "]}"
    if kind == "rays":
        return "{\\scriptsize \\((-\\infty,\\) " + f(lo, d) + "] \\(\\cup\\) [" + f(hi, d) + "\\(,\\infty)\\)}"
    if kind == "unbounded":
        return "{\\scriptsize \\((-\\infty,\\infty)\\)}"
    return "empty"


def row(label, cells):
    return label + " & " + " & ".join(cells) + " \\\\\n"


def write(path, text):
    with open(path, "w") as fh:
        fh.write(text)
