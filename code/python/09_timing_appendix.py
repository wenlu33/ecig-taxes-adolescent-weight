"""Appendix Table A1: tax timing and the 2SLS estimate, 2015-2019 (the 2022 draft's data).

Inputs in data/raw/draft:
  YRBSS_qState.dta  YRBS 2019 combined release, state surveys (question-level variables)
  e_cig_tax.dta     the draft's annual tax file (ecigtax), indoor ban indicator and unemployment rate
Column (1) is the draft specification: tax and ban as instruments, linear controls.
Columns (2)-(4) use the tax alone with the main fixed effects; column (4) sets the 2019 tax of
Illinois, New Mexico and Vermont to zero because their taxes began on July 1, 2019, after the survey.
"""
import numpy as np
import pandas as pd
import scipy.stats as ss
from config import DRAFT, TAB, B_WILD, SEED
from utils import ols, iv, f, se, pval, ar_text, write

q = pd.read_stata(DRAFT / "YRBSS_qState.dta", convert_categoricals=False,
                  columns=["sitecode", "sitetypenum", "year", "age", "sex", "grade", "race4", "race7",
                           "q34", "q35", "bmi", "bmipct"])
tax = pd.read_stata(DRAFT / "e_cig_tax.dta")
d = q.merge(tax, on=["sitecode", "year"], how="left")
d = d[d[["sitetypenum", "age", "sex", "grade", "race7", "q34", "q35", "bmi", "ecigtax"]].notna().all(axis=1)].copy()
d["st"] = d.sitecode.replace({"AZB": "AZ"})
d["ever"] = (d.q34 == 1).astype(float)
d["female"] = (d.sex == 1).astype(float)
d["imp_age"] = d.age + 11
d["bmiz"] = ss.norm.ppf(np.clip(d.bmipct / 100, 1e-4, 1 - 1e-4))
d["tax_spring"] = np.where(d.st.isin(["IL", "NM", "VT"]) & (d.year == 2019), 0.0, d.ecigtax)

DRAFT_CTRL = ["imp_age", "female", "grade", "race7", "yearly_unemployrate"]
FE = ["st", "year", "age", "sex", "grade", "race4"]
CTRL = ["yearly_unemployrate", "banned"]
COLS = [("all", "ecigtax", True), ("all", "ecigtax", False), ("novt", "ecigtax", False), ("all", "tax_spring", False)]

res = []
for y in ["bmi", "bmiz"]:
    for sample, z, draft in COLS:
        dd = d[d.st != "VT"] if sample == "novt" else d
        if draft:
            r = iv(dd, y, "ever", [z, "banned"], ctrl=DRAFT_CTRL, fes=["st", "year"])
            r["p"] = None
        else:
            r = iv(dd, y, "ever", [z], ctrl=CTRL, fes=FE)
            r["p"] = ols(dd, y, [z], ctrl=CTRL, fes=FE, wild=z, B=B_WILD, seed=SEED)["p_wild"]
        res.append(r)


def j(cells):
    return " & ".join(cells)


t = ("\\begin{tabular}{l cccc cccc}\n\\toprule\n"
     " & \\multicolumn{4}{c}{BMI} & \\multicolumn{4}{c}{BMI \\(z\\)-score} \\\\\n\\cmidrule(lr){2-5}\\cmidrule(lr){6-9}\n"
     " & (1) & (2) & (3) & (4) & (5) & (6) & (7) & (8) \\\\\n"
     "Instruments & " + j(["Tax, ban", "Tax", "Tax", "Tax"] * 2) + " \\\\\n"
     "Tax timing & " + j(["Draft", "Draft", "Draft", "Spring"] * 2) + " \\\\\n"
     "Sample & " + j(["All", "All", "No VT", "All"] * 2) + " \\\\\n\\midrule\n"
     "First stage: tax & " + j(f(r["fs"][0]) for r in res) + " \\\\\n & " + j(se(r["fs_se"][0]) for r in res) + " \\\\\n"
     "First stage: indoor ban & " + j(f(r["fs"][1]) if len(r["fs"]) > 1 else "" for r in res) + " \\\\\n"
     "First-stage \\(F\\) & " + j(f"{r['F']:.2f}" for r in res) + " \\\\\n"
     "Reduced form: tax & " + j("" if r["p"] is None else f(r["rf"][0]) for r in res) + " \\\\\n"
     " & " + j("" if r["p"] is None else se(r["rf_se"][0]) for r in res) + " \\\\\n"
     "\\quad Wild bootstrap \\(p\\) & " + j("" if r["p"] is None else pval(r["p"]) for r in res) + " \\\\\n"
     "2SLS: ever used & " + j(f(r["b"], 3) for r in res) + " \\\\\n & " + j(se(r["se"], 3) for r in res) + " \\\\\n"
     "\\quad AR 95\\% set & " + j("" if r["p"] is None else ar_text(r["ar"]) for r in res) + " \\\\\n"
     "\\bottomrule\n\\end{tabular}\n")
write(TAB / "tabA1_timing.tex", t)
print(f"Table A1 written: {res[0]['n']:,} students, {res[0]['G']} states; column (1) 2SLS {res[0]['b']:.3f} ({res[0]['se']:.3f}), F {res[0]['F']:.2f}")
