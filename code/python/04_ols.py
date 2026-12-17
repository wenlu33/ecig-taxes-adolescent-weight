"""Table 3: vaping, smoking and body weight (OLS)."""
import pandas as pd
from config import WORK, TAB
from utils import ols, f, se, write

d = pd.read_pickle(WORK / "main.pkl")
d = d[d.csmk.notna()]                       # students with a valid smoking response
YS = ["bmi", "bmiz", "obese", "ow_ob"]
SPECS = {"A": ["ever"], "B": ["ever", "csmk"], "C": ["vonly", "sonly", "dual"]}
LAB = {"ever": "Ever used e-cigarettes", "csmk": "Smoked cigarettes, past 30 days",
       "vonly": "E-cigarettes only", "sonly": "Cigarettes only", "dual": "Both"}
TITLE = {"A": "Panel A: Ever used e-cigarettes", "B": "Panel B: Adding current smoking",
         "C": "Panel C: Current use by product (reference: neither)"}

res = {(p, y): ols(d, y, X) for p, X in SPECS.items() for y in YS}
t = ("\\begin{tabular}{l cccc}\n\\toprule\n & (1) & (2) & (3) & (4) \\\\\n"
     " & BMI & BMI \\(z\\)-score & Obese & Overweight or obese \\\\\n\\midrule\n")
for p, X in SPECS.items():
    t += "\\multicolumn{5}{l}{\\textit{" + TITLE[p] + "}} \\\\[2pt]\n"
    for j, x in enumerate(X):
        t += LAB[x] + " & " + " & ".join(f(res[(p, y)]["b"][j], 3) for y in YS) + " \\\\\n"
        t += " & " + " & ".join(se(res[(p, y)]["se"][j], 3) for y in YS) + " \\\\"
        t += "[4pt]\n" if (j == len(X) - 1 and p != "C") else "\n"
r0 = [res[("A", y)] for y in YS]
t += ("\\midrule\nMean of outcome & " + " & ".join(f(r["mean"], 3) for r in r0) + " \\\\\n"
      "Students & " + " & ".join(f"{r['n']:,}" for r in r0) + " \\\\\n"
      "States & " + " & ".join(str(r["G"]) for r in r0) + " \\\\\n\\bottomrule\n\\end{tabular}\n")
write(TAB / "tab3_ols.tex", t)
pd.DataFrame([dict(panel=p, y=y, x=x, b=res[(p, y)]["b"][j], se=res[(p, y)]["se"][j], n=res[(p, y)]["n"])
              for p, X in SPECS.items() for y in YS for j, x in enumerate(X)]).to_csv(TAB / "tab3_ols.csv", index=False)
print("Table 3 written:", f"{r0[0]['n']:,} students")
