"""Table 1 (summary statistics) and Table 2 (spring tax rates in states whose tax changed)."""
import pandas as pd
from config import WORK, TAB, WAVES
from utils import write

d = pd.read_pickle(WORK / "main.pkl")
d["white"], d["black"], d["hisp"] = [(d.race4 == k).astype(float) for k in (1, 2, 3)]

ROWS = [("bmi", "BMI"), ("bmiz", "BMI \\(z\\)-score"), ("obese", "Obese"), ("ow_ob", "Overweight or obese"),
        ("ever", "Ever used e-cigarettes"), ("cur", "Used e-cigarettes, past 30 days"),
        ("days", "Days used, past 30 days"), ("csmk", "Smoked cigarettes, past 30 days"),
        ("cdays", "Days smoked, past 30 days"), ("female", "Female"), ("white", "White"),
        ("black", "Black"), ("hisp", "Hispanic"), ("grade", "Grade (1 = 9th, 4 = 12th)"),
        ("tax_closed", "E-cigarette tax (\\$/mL)"), ("cig_tax", "Cigarette tax (\\$/pack)"),
        ("cigar_tax", "Little-cigar tax (\\$/cigar)"),
        ("vape_indoor", "Indoor vaping restriction (pop.\\ share)"),
        ("smoke_indoor", "Indoor smoking restriction (pop.\\ share)"),
        ("flavor_ecig", "E-cigarette flavor restriction (pop.\\ share)"), ("urate", "Unemployment rate (\\%)")]
groups = [d[d.ever == 0], d[d.ever == 1], d]
t = ("\\begin{tabular}{l cc cc cc}\n\\toprule\n"
     " & \\multicolumn{2}{c}{Never used} & \\multicolumn{2}{c}{Ever used} & \\multicolumn{2}{c}{All} \\\\\n"
     "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}\\cmidrule(lr){6-7}\n & Mean & SD & Mean & SD & Mean & SD \\\\\n\\midrule\n")
for v, lab in ROWS:
    cells = []
    for g in groups:
        cells += [f"{g[v].mean():.3f}", f"{g[v].std():.2f}"]
    t += lab + " & " + " & ".join(cells) + " \\\\\n"
t += ("\\midrule\nStudents & " + " & ".join(f"\\multicolumn{{2}}{{c}}{{{len(g):,}}}" for g in groups) + " \\\\\n"
      "States & " + " & ".join(f"\\multicolumn{{2}}{{c}}{{{g.st.nunique()}}}" for g in groups) + " \\\\\n"
      "\\bottomrule\n\\end{tabular}\n")
write(TAB / "tab1_summary.tex", t)

# Table 2: spring tax by wave for sample states whose tax differs across the waves they were surveyed;
# gray = state not surveyed that wave
pol = pd.read_csv(WORK / "policy.csv").set_index(["st", "year"]).tax_closed
inwave = d.groupby("st").year.unique().apply(set)
changed = [s for s in sorted(inwave.index) if pol.loc[[(s, y) for y in sorted(inwave[s])]].nunique() > 1]
t = "\\begin{tabular}{l ccccc}\n\\toprule\nState & " + " & ".join(map(str, WAVES)) + " \\\\\n\\midrule\n"
for s in changed:
    cells = [f"{pol[(s, y)]:.2f}" if y in inwave[s] else f"\\textcolor{{black!45}}{{{pol[(s, y)]:.2f}}}" for y in WAVES]
    t += s + " & " + " & ".join(cells) + " \\\\\n"
t += "\\bottomrule\n\\end{tabular}\n"
write(TAB / "tab2_taxes.tex", t)
print(f"Table 1 and Table 2 written; {len(changed)} states with tax changes, "
      f"{d.st.nunique() - len(changed)} without")
