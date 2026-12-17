/*==============================================================================
  03_descriptives.do  |  Table 1 (summary statistics), Table 2 (tax rates)
==============================================================================*/

use "$work/main.dta", clear
gen white = race4 == 1
gen black = race4 == 2
gen hisp  = race4 == 3

local vars  bmi bmiz obese ow_ob ever cur days csmk cdays female white black hisp grade ///
            tax_closed cig_tax cigar_tax vape_indoor smoke_indoor flavor_ecig urate
local labs `" "BMI" "BMI ${bs}(z${bs})-score" "Obese" "Overweight or obese" "Ever used e-cigarettes" "Used e-cigarettes, past 30 days" "Days used, past 30 days" "Smoked cigarettes, past 30 days" "Days smoked, past 30 days" "Female" "White" "Black" "Hispanic" "Grade (1 = 9th, 4 = 12th)" "E-cigarette tax (${bs}${dol}/mL)" "Cigarette tax (${bs}${dol}/pack)" "Little-cigar tax (${bs}${dol}/cigar)" "Indoor vaping restriction (pop.${bs} share)" "Indoor smoking restriction (pop.${bs} share)" "E-cigarette flavor restriction (pop.${bs} share)" "Unemployment rate (${bs}%)" "'

file open fh using "$tab/tab1_summary.tex", write replace
file write fh "${bs}begin{tabular}{l cc cc cc}" _n "${bs}toprule" _n
file write fh " & ${bs}multicolumn{2}{c}{Never used} & ${bs}multicolumn{2}{c}{Ever used} & ${bs}multicolumn{2}{c}{All} ${bs}${bs}" _n
file write fh "${bs}cmidrule(lr){2-3}${bs}cmidrule(lr){4-5}${bs}cmidrule(lr){6-7}" _n
file write fh " & Mean & SD & Mean & SD & Mean & SD ${bs}${bs}" _n "${bs}midrule" _n
local i = 0
foreach v of local vars {
    local ++i
    local lab : word `i' of `labs'
    local line "`lab'"
    foreach cond in "ever == 0" "ever == 1" "1" {
        qui sum `v' if `cond'
        local line "`line' & `=string(r(mean), "%9.3f")' & `=string(r(sd), "%9.2f")'"
    }
    file write fh "`line' ${bs}${bs}" _n
}
local nline "Students"
local sline "States"
foreach cond in "ever == 0" "ever == 1" "1" {
    qui count if `cond'
    local nline "`nline' & ${bs}multicolumn{2}{c}{`=string(r(N), "%12.0fc")'}"
    qui levelsof st if `cond'
    local sline "`sline' & ${bs}multicolumn{2}{c}{`r(r)'}"
}
file write fh "${bs}midrule" _n "`nline' ${bs}${bs}" _n "`sline' ${bs}${bs}" _n "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh

*---------------------------------------------------------------- Table 2
* Sample states whose spring tax differs across the waves they were surveyed; gray = not surveyed
preserve
    keep st year
    duplicates drop
    gen surveyed = 1
    tempfile sv
    save `sv'
restore
use "$work/policy.dta", clear
keep if inlist(year, 2015, 2017, 2019, 2021, 2023)
merge 1:1 st year using `sv', nogen
bysort st: egen insample = max(surveyed == 1)
keep if insample
bysort st: egen tmin = min(cond(surveyed == 1, tax_closed, .))
bysort st: egen tmax = max(cond(surveyed == 1, tax_closed, .))
keep if tmin != tmax
sort st year
file open fh using "$tab/tab2_taxes.tex", write replace
file write fh "${bs}begin{tabular}{l ccccc}" _n "${bs}toprule" _n "State & 2015 & 2017 & 2019 & 2021 & 2023 ${bs}${bs}" _n "${bs}midrule" _n
levelsof st, local(states)
foreach s of local states {
    local line "`s'"
    foreach y in 2015 2017 2019 2021 2023 {
        qui sum tax_closed if st == "`s'" & year == `y'
        local v = string(r(mean), "%4.2f")
        qui count if st == "`s'" & year == `y' & surveyed == 1
        if r(N) local line "`line' & `v'"
        else local line "`line' & ${bs}textcolor{black!45}{`v'}"
    }
    file write fh "`line' ${bs}${bs}" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
