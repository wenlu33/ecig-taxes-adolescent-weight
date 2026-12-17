"""Table 4: weight concern and nicotine use at the same BMI percentile, by sex (main sample, 2015-2023)."""
import pandas as pd
from config import WORK, TAB
from utils import ols, FE, f, se, write

d = pd.read_pickle(WORK / "main.pkl")
YS = ["ever", "cur", "csmk", "vonly", "sonly", "dual"]
XS = {"lose": "Trying to lose weight", "seeow": "Describes self as overweight"}
GROUPS = {"girls": d[d.female == 1], "boys": d[d.female == 0]}

res = {(g, x, y): ols(dd, y, [x], fes=FE + ["bmibin"]) for g, dd in GROUPS.items() for x in XS for y in YS}
t = ("\\begin{tabular}{l cccccc}\n\\toprule\n"
     " & \\multicolumn{2}{c}{E-cigarettes} & Cigarettes & \\multicolumn{3}{c}{Current use by product} \\\\\n"
     "\\cmidrule(lr){2-3}\\cmidrule(lr){5-7}\n & (1) & (2) & (3) & (4) & (5) & (6) \\\\\n"
     " & Ever used & Past 30 days & Past 30 days & E-cig.\\ only & Cig.\\ only & Both \\\\\n\\midrule\n")
for i, (g, title) in enumerate([("girls", "Panel A: Girls"), ("boys", "Panel B: Boys")]):
    t += "\\multicolumn{7}{l}{\\textit{" + title + "}} \\\\[2pt]\n"
    for x, lab in XS.items():
        t += lab + " & " + " & ".join(f(res[(g, x, y)]["b"][0]) for y in YS) + " \\\\\n"
        t += " & " + " & ".join(se(res[(g, x, y)]["se"][0]) for y in YS) + " \\\\\n"
    t += "Mean of outcome & " + " & ".join(f(res[(g, "lose", y)]["mean"], 3) for y in YS) + " \\\\\n"
    t += "Students & " + " & ".join(f"{res[(g, 'lose', y)]['n']:,}" for y in YS) + (" \\\\[4pt]\n" if i == 0 else " \\\\\n")
t += "\\bottomrule\n\\end{tabular}\n"
write(TAB / "tab_weight_concern.tex", t)
out = pd.DataFrame([dict(group=g, x=x, y=y, b=r["b"][0], se=r["se"][0], n=r["n"], states=r["G"], mean=r["mean"])
                    for (g, x, y), r in res.items()])
out.to_csv(TAB / "tab_weight_concern.csv", index=False)
print("Table 4 written; states:", out.groupby("x").states.max().to_dict(),
      "; perception sample:", out[(out.x == "seeow") & (out.y == "ever")].set_index("group").n.to_dict())
