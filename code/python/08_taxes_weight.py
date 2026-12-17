"""Tables 6-8 and Appendix Table A3: taxes and body weight, 2SLS, robustness, heterogeneity by sex."""
import numpy as np
import pandas as pd
import scipy.stats as ss
from config import WORK, TAB, B_WILD, SEED
from utils import ols, iv, CTRL, CTRL_BASE, f, se, pval, interval, ar_text, write

d = pd.read_pickle(WORK / "main.pkl")
r25 = pd.read_pickle(WORK / "r2025.pkl")
es = pd.read_csv(TAB / "event_study.csv").set_index(["outcome", "event_time"])
YS = ["bmi", "bmiz", "obese", "ow_ob"]
HEAD = (" & (1) & (2) & (3) & (4) \\\\\n & BMI & BMI \\(z\\)-score & Obese & Overweight or obese \\\\\n\\midrule\n")


def j(cells):
    return " & ".join(cells)


# ---------------------------------------------------------------- Table 6: reduced form and event study
rf = {y: ols(d, y, ["tax_closed"], wild="tax_closed", B=B_WILD, seed=SEED) for y in YS}
tq = ss.t.ppf(0.975, rf["bmi"]["G"] - 1)
t = ("\\begin{tabular}{l cccc}\n\\toprule\n" + HEAD +
     "\\multicolumn{5}{l}{\\textit{Panel A: Tax rate, 2015--2023, 45 states}} \\\\[2pt]\n"
     "E-cigarette tax (\\$/mL) & " + j(f(rf[y]["b"][0]) for y in YS) + " \\\\\n & " + j(se(rf[y]["se"][0]) for y in YS) + " \\\\\n"
     "\\quad 95\\% interval & " + j(interval(rf[y]["b"][0] - tq * rf[y]["se"][0], rf[y]["b"][0] + tq * rf[y]["se"][0]) for y in YS) + " \\\\\n"
     "\\quad Wild bootstrap \\(p\\) & " + j(pval(rf[y]["p_wild"]) for y in YS) + " \\\\[4pt]\n"
     "\\multicolumn{5}{l}{\\textit{Panel B: Tax adoption, event study, 1999--2023, 29 states}} \\\\[2pt]\n")
for lab, key in [("After adoption, average", "post"), ("Before adoption, average", "pre")]:
    ek = ["bmi", "bmiz", "obese"]
    t += lab + " & " + j(f(es.loc[(k, key), "est"]) for k in ek) + " & \\\\\n & " + j(se(es.loc[(k, key), "se"]) for k in ek) + " & \\\\\n"
    t += "\\quad 95\\% interval & " + j(interval(es.loc[(k, key), "lo"], es.loc[(k, key), "hi"]) for k in ek) + " & \\\\\n"
t += "\\midrule\nMean of outcome, Panel A & " + j(f(rf[y]["mean"], 3) for y in YS) + " \\\\\n\\bottomrule\n\\end{tabular}\n"
write(TAB / "tab5_taxes_weight.tex", t)

# ---------------------------------------------------------------- Table 7: 2SLS with Anderson-Rubin sets
t = "\\begin{tabular}{l cccc}\n\\toprule\n" + HEAD
ivres = []
for x, title in [("ever", "Panel A: Ever used e-cigarettes"), ("cur", "Panel B: Used e-cigarettes in the past 30 days")]:
    r = {y: iv(d, y, x, ["tax_closed"]) for y in YS}
    t += ("\\multicolumn{5}{l}{\\textit{" + title + "}} \\\\[2pt]\n"
          "2SLS & " + j(f(r[y]["b"], 3) for y in YS) + " \\\\\n & " + j(se(r[y]["se"], 3) for y in YS) + " \\\\\n"
          "\\quad Anderson--Rubin 95\\% set & " + j(ar_text(r[y]["ar"]) for y in YS) + " \\\\\n"
          "\\quad Wild bootstrap \\(p\\), \\(H_0\\): no effect & " + j(pval(rf[y]["p_wild"]) for y in YS) + " \\\\\n"
          "\\quad First-stage \\(F\\) & " + j(f"{r[y]['F']:.2f}" for y in YS) + " \\\\[4pt]\n")
    ivres += [dict(treat=x, y=y, b=r[y]["b"], se=r[y]["se"], F=r[y]["F"], ar=r[y]["ar"]) for y in YS]
t += "\\bottomrule\n\\end{tabular}\n"
write(TAB / "tab6_iv.tex", t)
pd.DataFrame(ivres).to_csv(TAB / "tab6_iv.csv", index=False)

# ---------------------------------------------------------------- Table 8: robustness
SPECS = [("Baseline\\\\controls", d, CTRL_BASE), ("Expanded\\\\controls", d, CTRL),
         ("Drop\\\\2021", d[d.year != 2021], CTRL), ("2025 release\\\\only", r25, CTRL_BASE)]
cols = []
for _, dd, ctrl in SPECS:
    c = {x: ols(dd, x, ["tax_closed"], ctrl=ctrl) for x in ["ever", "cur"]}
    c.update({y: ols(dd, y, ["tax_closed"], ctrl=ctrl, wild="tax_closed", B=B_WILD, seed=SEED) for y in ["bmi", "bmiz", "obese"]})
    cols.append(c)
t = ("\\begin{tabular}{l cccc}\n\\toprule\n & (1) & (2) & (3) & (4) \\\\\n & "
     + j(f"\\shortstack{{{lab}}}" for lab, _, _ in SPECS) + " \\\\\n\\midrule\n")
for x, lab in [("ever", "First stage: ever used"), ("cur", "First stage: past 30 days")]:
    t += lab + " & " + j(f(c[x]["b"][0]) for c in cols) + " \\\\\n & " + j(se(c[x]["se"][0]) for c in cols) + " \\\\\n"
    t += "\\quad First-stage \\(F\\) & " + j(f"{(c[x]['b'][0] / c[x]['se'][0]) ** 2:.2f}" for c in cols) + " \\\\\n"
for y, lab in [("bmi", "Reduced form: BMI"), ("bmiz", "Reduced form: BMI \\(z\\)-score"), ("obese", "Reduced form: obese")]:
    t += lab + " & " + j(f(c[y]["b"][0]) for c in cols) + " \\\\\n & " + j(se(c[y]["se"][0]) for c in cols) + " \\\\\n"
    t += "\\quad Wild bootstrap \\(p\\) & " + j(pval(c[y]["p_wild"]) for c in cols) + " \\\\\n"
t += ("\\midrule\nStudents & " + j(f"{c['bmi']['n']:,}" for c in cols) + " \\\\\n"
      "States & " + j(str(c["bmi"]["G"]) for c in cols) + " \\\\\n\\bottomrule\n\\end{tabular}\n")
write(TAB / "tab7_robust.tex", t)

# ---------------------------------------------------------------- Appendix Table A3: by sex
sk = d[d.csmk.notna()]
SEX = {"girls": 1, "boys": 0}
olsx = {(g, y): ols(sk[sk.female == v], y, ["vonly", "sonly", "dual"]) for g, v in SEX.items() for y in ["bmi", "obese"]}
RFY = [("ever", "Ever used e-cigarettes"), ("cur", "Used e-cigarettes, past 30 days"), ("csmk", "Smoked, past 30 days"),
       ("anynic", "Used either, past 30 days"), ("bmi", "BMI"), ("bmiz", "BMI \\(z\\)-score"), ("obese", "Obese")]
def by_sex(y, v):
    base = sk if y in ("csmk", "anynic") else d
    return base[base.female == v]


rfx = {(g, y): ols(by_sex(y, v), y, ["tax_closed"], wild="tax_closed", B=B_WILD, seed=SEED)
       for g, v in SEX.items() for y, _ in RFY}
G2 = ["girls", "boys"]
t = "\\begin{tabular}{l cc}\n\\toprule\n & (1) & (2) \\\\\n & Girls & Boys \\\\\n\\midrule\n"
for y, title in [("bmi", "Panel A: OLS, BMI"), ("obese", "Panel B: OLS, obese")]:
    t += "\\multicolumn{3}{l}{\\textit{" + title + "}} \\\\[2pt]\n"
    for k, (x, lab) in enumerate([("vonly", "E-cigarettes only"), ("sonly", "Cigarettes only"), ("dual", "Both")]):
        t += lab + " & " + j(f(olsx[(g, y)]["b"][k], 3) for g in G2) + " \\\\\n & " + j(se(olsx[(g, y)]["se"][k], 3) for g in G2)
        t += " \\\\[3pt]\n" if k == 2 else " \\\\\n"
t += "\\multicolumn{3}{l}{\\textit{Panel C: Effect of the e-cigarette tax (\\$/mL), wild bootstrap \\(p\\) in brackets}} \\\\[2pt]\n"
for y, lab in RFY:
    t += lab + " & " + j(f(rfx[(g, y)]["b"][0]) for g in G2) + " \\\\\n"
    t += " & " + j(f"{se(rfx[(g, y)]['se'][0])} [{pval(rfx[(g, y)]['p_wild'])}]" for g in G2) + " \\\\\n"
t += ("\\midrule\nStudents, Panels A and B & " + j(f"{olsx[(g, 'bmi')]['n']:,}" for g in G2) + " \\\\\n"
      "Students, Panel C (e-cigarette and weight outcomes) & " + j(f"{rfx[(g, 'bmi')]['n']:,}" for g in G2) + " \\\\\n"
      "\\bottomrule\n\\end{tabular}\n")
write(TAB / "tabA_sex.tex", t)
print("Tables 6-8 and A3 written; reduced-form wild p:", {y: round(rf[y]["p_wild"], 3) for y in YS})
