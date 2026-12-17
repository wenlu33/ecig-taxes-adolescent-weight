# E-cigarette taxes, youth nicotine use, and adolescent body weight

**Wen Lu | Python, Stata | Health economics**

Nicotine suppresses appetite, and e-cigarettes are now the main source of nicotine for U.S. teenagers. Do adolescents who vape weigh less, and did state e-cigarette taxes, by cutting vaping, raise adolescent weight? This repository holds the paper and the code that produces every table and figure in it.

**558,410 high school students → 45 states → 5 survey waves, 2015-2023**

[Read the paper](paper/Wen_Lu_Ecig_Taxes_BMI_Writing_Sample.pdf) · [See the Python code](code/python) · [See the Stata code](code/stata) · [Earlier data-preparation companion](https://github.com/wenlu33/survey-microdata-workflow) · [My research website](https://www.wenlu.site)

![Event study of e-cigarette tax adoption](paper/figures/fig2_event_study.png)

*Effects of a state's first e-cigarette tax by survey wave relative to adoption (one wave is two years). Callaway-Sant'Anna estimates with not-yet-treated states as controls and 95% intervals from 999 state bootstrap draws; open markers are waves before adoption.*

## Findings

- Students who have ever vaped have a BMI 0.42 units higher than comparable students, but the gap is concentrated among students who also smoke.
- At the same BMI percentile, girls who are trying to lose weight are 8.9 percentage points more likely to have vaped. Weight concern selects students into nicotine use.
- States adopted e-cigarette taxes where youth vaping was already rising: the tax a state will have at the next survey wave predicts vaping today. The taxes are not a usable instrument for vaping.
- Wild bootstrap tests find no effect of the taxes on youth smoking, BMI, or obesity, in either a tax-rate design or a staggered-adoption event study.

## What to look at

- **Data construction:** read CDC's fixed-width YRBS state files by byte position for two releases, harmonize question numbers that shift across releases, and link each student to state policy measured in the months the survey is fielded (January to June).
- **Policy panel:** standardized e-cigarette taxes, flavor restrictions, indoor air laws, little-cigar and cigarette excise taxes, and unemployment, averaged over the first two quarters of each survey year.
- **Inference with few clusters:** state-clustered standard errors, wild cluster restricted bootstrap p-values (Webb weights), and Anderson-Rubin confidence sets for the IV estimates.
- **Identification checks:** a next-wave tax test for policy endogeneity, a Callaway-Sant'Anna event study with not-yet-treated controls, and a weight-concern test of selection.
- **Two implementations:** the Python code produced the paper; the Stata do-files run the same steps.

## Run it

Python 3.9+ with numpy, pandas, scipy, matplotlib, and openpyxl:

```bash
python -m pip install -r requirements.txt
python code/python/run_all.py
```

The full run takes about five minutes. `ECIG_RAW` and `ECIG_DRAFT` point the code to data stored outside `data/raw/`. The Python seeds (20261216 and 7) reproduce the paper.

Stata 17 with reghdfe, ftools, and boottest (installed by the master file if missing): set `global root` in `code/stata/00_master.do`, then run `do code/stata/00_master.do`. Stata's random draws differ from Python's, so its bootstrap p-values and event-study intervals can differ in the last digit.

Compile the paper from `paper/` with pdflatex and bibtex.

## Data

The survey and policy files are public but large, so they are **not tracked**. Put them in `data/raw/`:

1. **YRBS Combined Datasets, high school, state ASCII files** ([CDC YRBSS Data and Documentation](https://www.cdc.gov/yrbs/data/index.html))
   - 2025 release: `sadc_2025_state_a_d.dat`, `_e_h`, `_i_l`, `_m`, `_n_p`, `_q_t`, `_u_z`
   - 2021 release: `SADC_2021_State_a_d.dat`, `_e_h`, `_I_L`, `_M_P`, `_Q_T`, `_U_Z` (CDC's YRBS archive, ftp.cdc.gov/pub/data/yrbs)

   Column positions come from CDC's SAS input program for each release. National files have no state identifier and are not used.
2. **openICPSR project 204041** ([Pesko, E-cigarette Policy Data for the United States](https://www.openicpsr.org/openicpsr/project/204041)), in `data/raw/ICPSR_204041-V10.0/`:
   - `E-cig Tax Version 2, 2010-2023.xlsx`
   - `Flavored Tobacco Product Sales Restrictions, Version 1, 2010-2023.xlsx`
   - `Vaping and Smoking Indoor Air Laws Version 1, 2010-2021.xlsx`
   - `Standardized Cigar Taxes, Version 1, 2010-2024.xlsx`
3. **State cigarette excise taxes**: `CDC_STATE_System_Tobacco_Legislation_Tax.csv`, the CDC STATE System's quarterly tax legislation file ([data.cdc.gov, 2dwv-vfam](https://data.cdc.gov/d/2dwv-vfam)), downloaded December 17, 2026.
4. **State unemployment rates**: `bls_state_unemployment_janjun_2015_2023.csv` (included), the January-June average of BLS LAUS series `LASST{fips}0000000000003`.
5. **Appendix B only**, in `data/raw/draft/`: `YRBSS_qState.dta` (the two YRBS 2019 combined-release state CSV files, imported and appended) and `e_cig_tax.dta` (the annual tax file from my 2022 draft, included).

## Repository map

| File | Purpose |
|---|---|
| `code/python/01_build_policy.py` | State-by-wave policy panel, spring averages |
| `code/python/02_build_yrbs.py` | Student files from the fixed-width YRBS files; event-study cells |
| `code/python/03_descriptives.py` | Tables 1 and 2 |
| `code/python/04_ols.py` | Table 3 |
| `code/python/05_weight_concern.py` | Table 4 |
| `code/python/06_taxes_use.py` | Table 5 |
| `code/python/07_event_study.py` | Figure 2, Appendix Table A2, Table 6 Panel B |
| `code/python/08_taxes_weight.py` | Table 6 Panel A, Tables 7-8, Appendix Table A3 |
| `code/python/09_timing_appendix.py` | Appendix Table A1 |
| `code/python/utils.py` | Regressions with high-dimensional fixed effects, wild bootstrap, Anderson-Rubin sets |
| `code/stata/` | The same steps in Stata, `00_master.do` runs them in order |
| `paper/` | LaTeX source; the code writes `paper/tables/` and `paper/figures/` |

Figure 1 (national trends) is `paper/figures/fig_trends.pdf` and is not produced by the code.

## Scope

The YRBS state surveys are repeated cross sections, so the paper follows states, not students. Body weight, weight concern, and nicotine use are self-reported. Tax variation comes from 20 states. The paper reports associations for vaping and weight and reduced-form, IV, and event-study estimates for the taxes; it does not claim a causal effect of vaping on weight.
