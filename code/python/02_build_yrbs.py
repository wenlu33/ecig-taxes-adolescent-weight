"""Student-level analysis files from the YRBS Combined Datasets (state surveys).

Reads CDC's fixed-width ASCII files directly, with positions from CDC's SAS input programs.
  2021 release (SADC_2021_State_*.dat): 2015-2021 waves of the main sample
  2025 release (sadc_2025_state_*.dat): 2023 wave of the main sample; 2015-2023 sample for
                                         robustness column (4); 1999-2023 event-study cells
Outputs in data/work: main.pkl, r2025.pkl, es_cells.csv
"""
import glob
import numpy as np
import pandas as pd
import scipy.stats as ss
from config import RAW, WORK, DAYS_MID

# 0-based [start, end) slices of the 1-based positions in CDC's SAS input programs
COMMON = {"sitecode": (0, 5), "sitetypenum": (105, 113), "year": (113, 121), "weight": (124, 134),
          "age": (158, 161), "sex": (161, 164), "grade": (164, 167), "race4": (167, 170),
          "bmi": (189, 197), "bmipct": (197, 205), "qnobese": (205, 208), "qnowt": (208, 211)}
# question numbers differ across releases; names below are the 2025 release's
POS_2021 = {**COMMON, "q31": (267, 268), "q33": (269, 270), "q35": (271, 272), "q36": (272, 273),
            "q64": (301, 302), "q65": (302, 303)}          # 2021 release q66 and q67
POS_2025 = {**COMMON, "q31": (270, 271), "q33": (272, 273), "q35": (274, 275), "q36": (275, 276),
            "q64": (300, 301), "q65": (301, 302)}
#   q31 ever smoked a cigarette     q33 days smoked, past 30
#   q35 ever used e-cigarettes      q36 days used e-cigarettes, past 30
#   q64 weight perception (1-5)     q65 weight goal (1 = lose weight)


def read_release(pattern, pos, years):
    keep = {str(y).encode() for y in years}
    rows = []
    for fn in sorted(glob.glob(str(RAW / pattern))):
        with open(fn, "rb") as fh:
            for line in fh:
                if line[113:121].strip() in keep:
                    rows.append(tuple(line[a:b] for a, b in pos.values()))
    d = pd.DataFrame(rows, columns=list(pos))
    d["st"] = d.pop("sitecode").str.decode("ascii").str.strip().replace({"AZB": "AZ"})
    for c in pos:
        if c != "sitecode":
            d[c] = pd.to_numeric(d[c].str.decode("ascii").str.strip().replace("", np.nan), errors="coerce")
    return d


def code(d):
    """Analysis variables. Students need valid demographics, BMI and e-cigarette answers."""
    d = d[d.grade.isin([1, 2, 3, 4]) & d[["age", "sex", "race4", "bmi", "bmipct", "q35", "q36"]].notna().all(axis=1)].copy()
    d["year"] = d.year.astype(int)
    d["female"] = (d.sex == 1).astype(float)
    d["bmiz"] = ss.norm.ppf(np.clip(d.bmipct / 100, 1e-4, 1 - 1e-4))
    d["obese"] = (d.qnobese == 1).astype(float)
    d["ow_ob"] = d.qnobese.eq(1) | d.qnowt.eq(1)
    d["ow_ob"] = d.ow_ob.astype(float)
    d["ever"] = (d.q35 == 1).astype(float)
    d["days"] = d.q36.map(DAYS_MID)
    d["cur"] = (d.days > 0).astype(float)
    d["cdays"] = d.q33.map(DAYS_MID)
    d["csmk"] = np.where(d.q33.isna(), np.nan, d.cdays > 0).astype(float)
    ok = d.csmk.notna()
    for name, cond in [("vonly", (d.cur == 1) & (d.csmk == 0)), ("sonly", (d.cur == 0) & (d.csmk == 1)),
                       ("dual", (d.cur == 1) & (d.csmk == 1)), ("anynic", (d.cur == 1) | (d.csmk == 1))]:
        d[name] = np.where(ok, cond, np.nan).astype(float)
    if "q65" in d:
        d["lose"] = np.where(d.q65.isna(), np.nan, d.q65 == 1).astype(float)
        d["seeow"] = np.where(d.q64.isna(), np.nan, d.q64 >= 4).astype(float)
    d["bmibin"] = np.clip(np.floor(d.bmipct / 5), 0, 19)
    return d


pol = pd.read_csv(WORK / "policy.csv")

r21 = read_release("SADC_2021_State_*.dat", POS_2021, [2015, 2017, 2019, 2021])
r25 = read_release("sadc_2025_state_*.dat", POS_2025, range(1999, 2024, 2))

# Main sample: 2015-2021 from the 2021 release, 2023 from the 2025 release
main = pd.concat([code(r21), code(r25[r25.year == 2023])], ignore_index=True)
main = main.merge(pol, on=["st", "year"], how="inner")
main.to_pickle(WORK / "main.pkl")
print(f"main sample: {len(main):,} students, {main.st.nunique()} states,",
      main.groupby("year").st.nunique().to_dict())

# 2025 release, 2015-2023: robustness column (4)
r2025 = code(r25[r25.year >= 2015]).merge(pol, on=["st", "year"], how="inner")
r2025.to_pickle(WORK / "r2025.pkl")
print(f"2025 release sample: {len(r2025):,} students, {r2025.st.nunique()} states")

# Event-study cells, 1999-2023, for the states in the 2025 release sample.
# Each outcome is net of its age x sex x grade x race/ethnicity mean, then averaged by state and wave.
es = r25[r25.st.isin(r2025.st.unique()) & r25.grade.isin([1, 2, 3, 4])
         & r25[["age", "sex", "race4"]].notna().all(axis=1)].copy()
es["bmiz"] = ss.norm.ppf(np.clip(es.bmipct / 100, 1e-4, 1 - 1e-4))
es["obese"] = np.where(es.qnobese.isna(), np.nan, es.qnobese == 1).astype(float)
es["evape"] = np.where(es.q35.isna(), np.nan, es.q35 == 1).astype(float)
es["csmk"] = np.where(es.q33.isna(), np.nan, es.q33 > 1).astype(float)
cells = None
for v in ["bmi", "bmiz", "obese", "evape", "csmk"]:
    x = es[es[v].notna()]
    r = x[v] - x.groupby(["age", "sex", "grade", "race4"])[v].transform("mean")
    c = r.groupby([x.st, x.year]).mean().rename(v).reset_index()
    cells = c if cells is None else cells.merge(c, on=["st", "year"], how="outer")
wave = {y: i + 1 for i, y in enumerate(range(1999, 2024, 2))}
first = pol.groupby("st").first_tax_year.first()
cells["p"] = cells.year.map(wave)
cells["g"] = cells.st.map(first).map(wave).astype(float).fillna(np.inf)
cells.to_csv(WORK / "es_cells.csv", index=False)
print(f"event-study cells: {len(cells)} state-waves, {cells.st.nunique()} states;",
      "cohorts:", cells.groupby("g").st.nunique().to_dict())
