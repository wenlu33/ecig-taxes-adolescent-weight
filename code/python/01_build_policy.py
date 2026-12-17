"""State-by-survey-year policy panel, 1999-2023.

Every policy is measured in the spring, when the YRBS is fielded:
quarterly series are averaged over Q1-Q2 and monthly series over January-June.
Output: data/work/policy.csv
"""
import numpy as np
import pandas as pd
from config import ICPSR, RAW, WORK, STATES, FIPS

YEARS = list(range(1999, 2024, 2))


def quarterly(sheet_df, id_col):
    """Wide quarterly sheet (columns Y2010Q1 ...) to long state-year-quarter."""
    long = sheet_df.melt(id_vars=id_col, var_name="yq", value_name="v")
    long = long[long.yq.astype(str).str.match(r"^Y\d{4}Q\d$")]
    long["year"] = long.yq.str[1:5].astype(int)
    long["q"] = long.yq.str[-1].astype(int)
    long["v"] = pd.to_numeric(long.v, errors="coerce").fillna(0.0)
    return long


# 1. E-cigarette taxes (Cotti, Nesson, Pesko and Phillips, 2nd edition), $ per mL
def ecig_tax(system):
    x = pd.read_excel(ICPSR / "E-cig Tax Version 2, 2010-2023.xlsx", sheet_name=system, header=2)
    x = x[x.Jurisdiction.astype(str).str.len() == 2].rename(columns={"Jurisdiction": "st"})
    long = quarterly(x, "st")
    spring = long[long.q <= 2].groupby(["st", "year"]).v.mean().rename(f"tax_{system}")
    fall = long[long.q >= 3].groupby(["st", "year"]).v.mean().rename(f"tax_{system}_fall")
    return pd.concat([spring, fall], axis=1)


tax = ecig_tax("closed").join(ecig_tax("open"))

# 2. Flavored e-cigarette sales restrictions: population share covered, all levels
fl = pd.read_excel(ICPSR / "Flavored Tobacco Product Sales Restrictions, Version 1, 2010-2023.xlsx",
                   sheet_name="Population Coverage")
fl["st"] = fl.State.map(STATES)
flavor = (fl[fl.st.notna() & (fl.Quarter <= 2)]
          .groupby(["st", "Year"])["E-cigarettes: All levels"].mean()
          .rename("flavor_ecig").rename_axis(["st", "year"]))

# 3. Indoor vaping and smoking restrictions: mean coverage of comprehensive bar,
#    restaurant and workplace restrictions, January-June. The series ends in 2021.
IVR = ["Comprehensive: Bar IVR", "Comprehensive: Restaurant IVR", "Comprehensive: Workplace IVR"]
ISR = ["Comprehensive: Bar ISR", "Comprehensive: Restaurant ISR", "Comprehensive: Workplace ISR"]
sheets = pd.read_excel(ICPSR / "Vaping and Smoking Indoor Air Laws Version 1, 2010-2021.xlsx",
                       sheet_name=None, header=None)
rows = []
for name, s in sheets.items():
    if name not in STATES:
        continue
    h = s.index[s.iloc[:, 0].astype(str).str.strip().isin(["Year", "Year of Observation"])][0]
    body = s.iloc[h + 1:].copy()
    body.columns = [str(c).strip() for c in s.iloc[h]]
    body = body.rename(columns={"Year of Observation": "Year", "Month of Observation": "Month"})
    body = body.apply(pd.to_numeric, errors="coerce")
    body["st"] = STATES[name]
    rows.append(body)
air = pd.concat(rows)
air = air[air.Month <= 6]
air["vape_indoor"] = air[IVR].mean(axis=1) / 100
air["smoke_indoor"] = air[ISR].mean(axis=1) / 100
air = air.groupby(["st", "Year"])[["vape_indoor", "smoke_indoor"]].mean().rename_axis(["st", "year"])
carry = air.xs(2021, level="year").assign(year=2023).set_index("year", append=True)
air = pd.concat([air, carry])

# 4. Little-cigar tax, state level, $ per cigar
cg = pd.read_excel(ICPSR / "Standardized Cigar Taxes, Version 1, 2010-2024.xlsx", sheet_name="s_little_tax")
cg["st"] = cg.state.map(FIPS)
cg = quarterly(cg.drop(columns="state"), "st")
cigar = cg[cg.q <= 2].groupby(["st", "year"]).v.mean().rename("cigar_tax")

# 5. State cigarette excise tax, $ per pack (CDC STATE System, Tobacco Legislation - Tax, quarterly)
st_tax = pd.read_csv(RAW / "CDC_STATE_System_Tobacco_Legislation_Tax.csv", low_memory=False,
                     usecols=["Year", "Quarter", "LocationAbbr", "MeasureDesc", "ProvisionDesc", "ProvisionAltValue"])
st_tax = st_tax[(st_tax.MeasureDesc == "Cigarette") & (st_tax.ProvisionDesc == "Cigarette Tax ($ per pack)")
                & (st_tax.Quarter <= 2)]
cig = (st_tax.assign(v=pd.to_numeric(st_tax.ProvisionAltValue, errors="coerce"))
       .groupby(["LocationAbbr", "Year"]).v.mean().rename("cig_tax").rename_axis(["st", "year"]))

# 6. State unemployment rate, January-June average (BLS LAUS, series LASST{fips}0000000000003)
ur = pd.read_csv(RAW / "bls_state_unemployment_janjun_2015_2023.csv").set_index(["st", "year"]).urate

# Combine on the survey years
grid = pd.MultiIndex.from_product([sorted(STATES.values()), YEARS], names=["st", "year"])
pol = pd.DataFrame(index=grid).join(tax).join(flavor).join(air).join(cigar).join(cig).join(ur)
taxcols = ["tax_closed", "tax_closed_fall", "tax_open", "tax_open_fall"]
pol[taxcols] = pol[taxcols].fillna(0.0)                    # no state taxed e-cigarettes before 2010
pol = pol.reset_index().sort_values(["st", "year"])
pol["tax_lead"] = pol.groupby("st").tax_closed.shift(-1)   # tax at the next survey wave
first = pol[pol.tax_closed > 0].groupby("st").year.min().rename("first_tax_year")
pol = pol.merge(first, on="st", how="left")
pol.to_csv(WORK / "policy.csv", index=False)
print(f"policy panel: {len(pol)} state-years, {pol.st.nunique()} states")
