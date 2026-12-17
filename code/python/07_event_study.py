"""Event study of e-cigarette tax adoption (Callaway and Sant'Anna 2021), 1999-2023, 29 states.

Group-time effects use the wave before adoption as the base (universal base) and, as comparisons,
states that had not adopted by that wave or by the base wave, whichever is later; the adopting
cohort itself is never a comparison. Event-time estimates weight cohorts by their number of
states. Standard errors and percentile intervals come from 999 bootstrap draws of states.
Outputs: paper/tables/event_study.csv, tabA3_event_study.tex, paper/figures/fig2_event_study.pdf
"""
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from config import WORK, TAB, FIG, B_ES, SEED_ES
from utils import f, se, write

cells = pd.read_csv(WORK / "es_cells.csv")


def group_time(Y, G):
    out = []
    for g in sorted(G[np.isfinite(G)].unique()):
        treated, base = G.index[G == g], int(g - 1)
        if base not in Y.columns:
            continue
        for t in Y.columns:
            if t == base:
                continue
            ctrl = G.index[(G > max(t, base)) & (G != g)]
            dt = (Y.loc[treated, t] - Y.loc[treated, base]).dropna()
            dc = (Y.loc[ctrl, t] - Y.loc[ctrl, base]).dropna()
            if len(dt) and len(dc):
                out.append((g, t, int(t - g), dt.mean() - dc.mean(), len(dt)))
    return pd.DataFrame(out, columns=["g", "t", "e", "att", "ng"])


def aggregate(a):
    theta = a.groupby("e")[["att", "ng"]].apply(lambda x: np.average(x.att, weights=x.ng))
    pre, post = a[(a.e < -1) & (a.e >= -6)], a[a.e >= 0]
    s = pd.Series({"pre": np.average(pre.att, weights=pre.ng) if len(pre) else np.nan,
                   "post": np.average(post.att, weights=post.ng)})
    return pd.concat([theta, s])


def event_study(y):
    c = cells[cells[y].notna()]
    Y = c.pivot(index="st", columns="p", values=y)
    G = c.groupby("st").g.first().reindex(Y.index)
    point = aggregate(group_time(Y, G))
    rng = np.random.default_rng(SEED_ES)
    draws = []
    for _ in range(B_ES):
        idx = rng.choice(len(Y), len(Y), replace=True)
        Yb, Gb = Y.iloc[idx].copy(), G.iloc[idx].copy()
        names = [f"{s}_{i}" for i, s in enumerate(Yb.index)]
        Yb.index, Gb.index = names, names
        if not np.isfinite(Gb).any() or np.isfinite(Gb).all():
            continue
        draws.append(aggregate(group_time(Yb, Gb)))
    D = pd.DataFrame(draws)
    res = pd.DataFrame({"est": point, "se": D.std(), "lo": D.quantile(0.025), "hi": D.quantile(0.975)})
    res.index = res.index.map(str)
    return res


OUT = ["bmi", "bmiz", "obese", "evape", "csmk"]
es = pd.concat({y: event_study(y) for y in OUT}, names=["outcome", "event_time"]).reset_index()
es.to_csv(TAB / "event_study.csv", index=False)
E = es.set_index(["outcome", "event_time"])

# Appendix table: estimates by wave since adoption
names = {"evape": "Ever used e-cig.", "csmk": "Smoked, past 30 days", "bmi": "BMI",
         "bmiz": "BMI \\(z\\)-score", "obese": "Obese"}
order = ["evape", "csmk", "bmi", "bmiz", "obese"]
t = ("\\begin{tabular}{l ccccc}\n\\toprule\n & (1) & (2) & (3) & (4) & (5) \\\\\n"
     "Waves since adoption & " + " & ".join(names[k] for k in order) + " \\\\\n\\midrule\n")
for et in ["-6", "-5", "-4", "-3", "-2", "-1", "0", "1", "2", "3", "pre", "post"]:
    lab = {"pre": "Average, waves \\(-6\\) to \\(-2\\)", "post": "Average, waves 0 to 3",
           "-1": "\\(-1\\) (reference)"}.get(et, et.replace("-", "\\(-\\)"))
    if et == "pre":
        t += "\\midrule\n"
    if et == "-1":
        t += lab + " & " + " & ".join(["0"] * 5) + " \\\\[2pt]\n"
        continue
    t += lab + " & " + " & ".join(f(E.loc[(k, et), "est"]) if (k, et) in E.index else "" for k in order) + " \\\\\n"
    t += " & " + " & ".join(se(E.loc[(k, et), "se"]) if (k, et) in E.index else "" for k in order) + " \\\\\n"
t += "\\bottomrule\n\\end{tabular}\n"
write(TAB / "tabA3_event_study.tex", t)

# Figure 2
plt.rcParams.update({"font.size": 9, "axes.titlesize": 9, "axes.titlelocation": "left", "axes.labelsize": 9,
                     "xtick.labelsize": 7, "ytick.labelsize": 7, "axes.spines.top": False,
                     "axes.spines.right": False, "pdf.fonttype": 42})
panels = [("evape", "Ever used e-cigarettes", "Vaping rose 2 to 3 waves after adoption"),
          ("csmk", "Smoked cigarettes, past 30 days", "No rise in smoking after adoption"),
          ("bmiz", "BMI z-score", "No break in BMI z-score at adoption"),
          ("obese", "Obese", "No sustained change in obesity")]
fig, axes = plt.subplots(2, 2, figsize=(6.5, 4.9))
for ax, (k, ylab, title), letter in zip(axes.flat, panels, "abcd"):
    x = es[(es.outcome == k) & ~es.event_time.isin(["pre", "post"])].copy()
    x["e"] = x.event_time.astype(int)
    x = x[(x.e >= -6) & (x.e <= 3)].sort_values("e")
    pre = x.e < 0
    ax.axhline(0, color="#6B6B6B", lw=0.8)
    ax.axvline(-0.5, color="#6B6B6B", lw=0.8, ls=":")
    ax.errorbar(x.e[pre], x.est[pre], yerr=[x.est[pre] - x.lo[pre], x.hi[pre] - x.est[pre]], fmt="o",
                mfc="white", mec="#4D4D4D", ecolor="#4D4D4D", ms=4, lw=1, capsize=0)
    ax.errorbar(x.e[~pre], x.est[~pre], yerr=[x.est[~pre] - x.lo[~pre], x.hi[~pre] - x.est[~pre]], fmt="o",
                color="#1F4E79", ms=4, lw=1.2, capsize=0)
    ax.set_xticks(range(-6, 4))
    ax.set_ylabel(ylab)
    ax.set_title(title)
    ax.margins(x=0.04, y=0.08)
    ax.text(-0.18, 1.02, letter, transform=ax.transAxes, fontweight="bold", fontsize=10, va="bottom")
fig.supxlabel("Survey waves relative to first tax (1 wave = 2 years)", fontsize=9)
fig.tight_layout(h_pad=1.2, w_pad=1.5)
fig.savefig(FIG / "fig2_event_study.pdf", bbox_inches="tight", metadata={"CreationDate": None})
plt.close(fig)
print(es[es.event_time.isin(["pre", "post"])].round(4).to_string(index=False))
