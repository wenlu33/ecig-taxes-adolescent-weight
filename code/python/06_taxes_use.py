"""Table 5: e-cigarette taxes, vaping and smoking, with the next-wave tax test."""
import pandas as pd
from config import WORK, TAB, B_WILD, SEED
from utils import ols, f, se, pval, write

d = pd.read_pickle(WORK / "main.pkl")
YS = ["ever", "cur", "days", "csmk", "dual", "anynic"]
VAPE = ["ever", "cur", "days"]


def sample(y, dd):
    return dd if y in VAPE else dd[dd.csmk.notna()]


A = {y: ols(sample(y, d), y, ["tax_closed"], wild="tax_closed", B=B_WILD, seed=SEED) for y in YS}
early = d[d.year < 2023]
Bn = {}
for y in YS:
    dd = sample(y, early)
    r = ols(dd, y, ["tax_closed", "tax_lead"], wild="tax_closed", B=B_WILD, seed=SEED)
    r["p_wild_lead"] = ols(dd, y, ["tax_closed", "tax_lead"], wild="tax_lead", B=B_WILD, seed=SEED)["p_wild"]
    Bn[y] = r


def j(cells):
    return " & ".join(cells)


t = ("\\begin{tabular}{l cccccc}\n\\toprule\n"
     " & \\multicolumn{3}{c}{E-cigarettes} & Cigarettes & Both & Either \\\\\n\\cmidrule(lr){2-4}\n"
     " & (1) & (2) & (3) & (4) & (5) & (6) \\\\\n"
     " & Ever used & Past 30 days & Days used & Past 30 days & Past 30 days & Past 30 days \\\\\n\\midrule\n"
     "\\multicolumn{7}{l}{\\textit{Panel A: 2015--2023}} \\\\[2pt]\n"
     "E-cigarette tax & " + j(f(A[y]["b"][0]) for y in YS) + " \\\\\n & " + j(se(A[y]["se"][0]) for y in YS) + " \\\\\n"
     "\\quad Wild bootstrap \\(p\\) & " + j(pval(A[y]["p_wild"]) for y in YS) + " \\\\\n"
     "First-stage \\(F\\) & " + j(f"{(A[y]['b'][0] / A[y]['se'][0]) ** 2:.2f}" if y in VAPE else "" for y in YS) + " \\\\\n"
     "Mean of outcome & " + j(f(A[y]["mean"], 3) for y in YS) + " \\\\\n"
     "Students & " + j(f"{A[y]['n']:,}" for y in YS) + " \\\\[4pt]\n"
     "\\multicolumn{7}{l}{\\textit{Panel B: 2015--2021, adding next wave's tax}} \\\\[2pt]\n"
     "E-cigarette tax, this wave & " + j(f(Bn[y]["b"][0]) for y in YS) + " \\\\\n & " + j(se(Bn[y]["se"][0]) for y in YS) + " \\\\\n"
     "\\quad Wild bootstrap \\(p\\) & " + j(pval(Bn[y]["p_wild"]) for y in YS) + " \\\\\n"
     "E-cigarette tax, next wave & " + j(f(Bn[y]["b"][1]) for y in YS) + " \\\\\n & " + j(se(Bn[y]["se"][1]) for y in YS) + " \\\\\n"
     "\\quad Wild bootstrap \\(p\\) & " + j(pval(Bn[y]["p_wild_lead"]) for y in YS) + " \\\\\n"
     "Mean of outcome & " + j(f(Bn[y]["mean"], 3) for y in YS) + " \\\\\n"
     "Students & " + j(f"{Bn[y]['n']:,}" for y in YS) + " \\\\\n\\bottomrule\n\\end{tabular}\n")
write(TAB / "tab4_taxes_vaping.tex", t)
rows = [dict(panel="A", y=y, b=A[y]["b"][0], se=A[y]["se"][0], p_wild=A[y]["p_wild"], n=A[y]["n"], mean=A[y]["mean"]) for y in YS]
rows += [dict(panel="B", y=y, b=Bn[y]["b"][0], se=Bn[y]["se"][0], p_wild=Bn[y]["p_wild"], b_lead=Bn[y]["b"][1],
              se_lead=Bn[y]["se"][1], p_wild_lead=Bn[y]["p_wild_lead"], n=Bn[y]["n"], mean=Bn[y]["mean"]) for y in YS]
pd.DataFrame(rows).to_csv(TAB / "tab4_taxes_vaping.csv", index=False)
print("Table 5 written")
