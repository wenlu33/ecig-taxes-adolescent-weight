/*==============================================================================
  02_build_yrbs.do
  YRBS Combined Datasets, state surveys, read from CDC's fixed-width files.
  Column positions are from CDC's SAS input programs.
    2021 release, 2015-2021  -> main sample
    2025 release, 2023       -> main sample
    2025 release, 2015-2023  -> robustness column (4)
    2025 release, 1999-2023  -> event-study cells
  Outputs: $work/main.dta, $work/r2025.dta, $work/es_cells.dta
==============================================================================*/

* Variable names follow the 2025 release:
*   q31 ever smoked a cigarette    q33 days smoked, past 30 days
*   q35 ever used e-cigarettes     q36 days used e-cigarettes, past 30 days
*   q64 weight perception (1-5)    q65 weight goal (1 = lose weight)   (q66 and q67 in the 2021 release)
local common str5 sitecode 1-5 sitetypenum 106-113 year 114-121 weight 125-134 age 159-161 ///
    sex 162-164 grade 165-167 race4 168-170 bmi 190-197 bmipct 198-205 qnobese 206-208 qnowt 209-211

*---------------------------------------------------------------- 2021 release
local files : dir "$raw" files "SADC_2021_State_*.dat"
tempfile r21
local first = 1
foreach f of local files {
    infix `common' q31 268 q33 270 q35 272 q36 273 q64 302 q65 303 using "$raw/`f'" ///
        if inlist(year, 2015, 2017, 2019, 2021), clear
    if !`first' append using `r21'
    save `r21', replace
    local first = 0
}

*---------------------------------------------------------------- 2025 release
local files : dir "$raw" files "sadc_2025_state_*.dat"
tempfile r25
local first = 1
foreach f of local files {
    infix `common' q31 271 q33 273 q35 275 q36 276 q64 301 q65 302 using "$raw/`f'" ///
        if year >= 1999 & year <= 2023 & mod(year, 2) == 1, clear
    if !`first' append using `r25'
    save `r25', replace
    local first = 0
}

*---------------------------------------------------------------- coding
cap program drop yrbs_code
program define yrbs_code
    gen str2 st = strtrim(sitecode)
    replace st = "AZ" if strtrim(sitecode) == "AZB"
    keep if inlist(grade, 1, 2, 3, 4) & !missing(age, sex, race4, bmi, bmipct, q35, q36)
    gen female = sex == 1
    gen bmiz = invnormal(min(max(bmipct/100, 1e-4), 1 - 1e-4)) if !missing(bmipct)
    gen obese = qnobese == 1
    gen ow_ob = qnobese == 1 | qnowt == 1
    gen ever = q35 == 1
    recode q36 (1=0) (2=1.5) (3=4) (4=7.5) (5=14.5) (6=24.5) (7=30), gen(days)
    gen cur = days > 0
    recode q33 (1=0) (2=1.5) (3=4) (4=7.5) (5=14.5) (6=24.5) (7=30), gen(cdays)
    gen csmk = cdays > 0 if !missing(cdays)
    gen vonly  = cur == 1 & csmk == 0 if !missing(csmk)
    gen sonly  = cur == 0 & csmk == 1 if !missing(csmk)
    gen dual   = cur == 1 & csmk == 1 if !missing(csmk)
    gen anynic = cur == 1 | csmk == 1 if !missing(csmk)
    cap confirm variable q65
    if !_rc {
        gen lose  = q65 == 1 if !missing(q65)
        gen seeow = q64 >= 4 if !missing(q64)
    }
    gen bmibin = min(floor(bmipct/5), 19)
    merge m:1 st year using "$work/policy.dta", keep(match) nogen
    encode st, gen(st_id)
end

*---------------------------------------------------------------- main sample
use `r25', clear
keep if year == 2023
append using `r21'
yrbs_code
compress
save "$work/main.dta", replace
di "main sample: " _N " students"
tab year

*---------------------------------------------------------------- 2025 release, 2015-2023
use `r25', clear
keep if year >= 2015
yrbs_code
compress
save "$work/r2025.dta", replace
levelsof st, local(es_states) clean
di "2025 release sample: " _N " students"

*---------------------------------------------------------------- event-study cells, 1999-2023
* Each outcome net of its age x sex x grade x race/ethnicity mean, averaged by state and wave.
use `r25', clear
gen str2 st = strtrim(sitecode)
replace st = "AZ" if strtrim(sitecode) == "AZB"
gen byte keepst = 0
foreach s of local es_states {
    replace keepst = 1 if st == "`s'"
}
keep if keepst & inlist(grade, 1, 2, 3, 4) & !missing(age, sex, race4)
gen bmiz  = invnormal(min(max(bmipct/100, 1e-4), 1 - 1e-4)) if !missing(bmipct)
gen obese = qnobese == 1 if !missing(qnobese)
gen evape = q35 == 1 if !missing(q35)
gen csmk  = q33 > 1 if !missing(q33)
foreach v in bmi bmiz obese evape csmk {
    bysort age sex grade race4: egen _m = mean(`v')
    gen r_`v' = `v' - _m
    drop _m
}
collapse (mean) bmi=r_bmi bmiz=r_bmiz obese=r_obese evape=r_evape csmk=r_csmk, by(st year)
merge m:1 st year using "$work/policy.dta", keep(master match) keepusing(first_tax_year) nogen
gen p = (year - 1997) / 2                         // wave 1 = 1999, ..., 13 = 2023
gen g = (first_tax_year - 1997) / 2               // adoption wave; missing = never taxed
encode st, gen(st_id)
save "$work/es_cells.dta", replace
