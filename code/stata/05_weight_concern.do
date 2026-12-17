/*==============================================================================
  05_weight_concern.do  |  Table 4: weight concern and nicotine use at the same
  BMI percentile, by sex (main sample, 2015-2023). Adds fixed effects for
  20 five-point bins of the BMI-for-age percentile.
==============================================================================*/

use "$work/main.dta", clear
local ys ever cur csmk vonly sonly dual

file open fh using "$tab/tab_weight_concern.tex", write replace
file write fh "${bs}begin{tabular}{l cccccc}" _n "${bs}toprule" _n
file write fh " & ${bs}multicolumn{2}{c}{E-cigarettes} & Cigarettes & ${bs}multicolumn{3}{c}{Current use by product} ${bs}${bs}" _n
file write fh "${bs}cmidrule(lr){2-3}${bs}cmidrule(lr){5-7}" _n " & (1) & (2) & (3) & (4) & (5) & (6) ${bs}${bs}" _n
file write fh " & Ever used & Past 30 days & Past 30 days & E-cig.${bs} only & Cig.${bs} only & Both ${bs}${bs}" _n "${bs}midrule" _n

local panel = 0
foreach sex in 1 0 {
    local ++panel
    if `sex' == 1 file write fh "${bs}multicolumn{7}{l}{${bs}textit{Panel A: Girls}} ${bs}${bs}[2pt]" _n
    else          file write fh "${bs}multicolumn{7}{l}{${bs}textit{Panel B: Boys}} ${bs}${bs}[2pt]" _n
    foreach x in lose seeow {
        if "`x'" == "lose" local l1 "Trying to lose weight"
        else local l1 "Describes self as overweight"
        local l2 ""
        foreach y of local ys {
            olsr `y' `x' if female == `sex', ctrl($ctrl) fe($fe bmibin)
            local b = r(b_`x')
            local s = r(se_`x')
            if "`x'" == "lose" {
                local m_`y' = r(mean)
                local n_`y' = r(N)
            }
            fnum `b'
            local l1 "`l1' & `r(s)'"
            fse `s'
            local l2 "`l2' & `r(s)'"
        }
        file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n
    }
    local lm "Mean of outcome"
    local ln "Students"
    foreach y of local ys {
        fnum `m_`y'', d(3)
        local lm "`lm' & `r(s)'"
        local ln "`ln' & `=string(`n_`y'', "%12.0fc")'"
    }
    local end "${bs}${bs}"
    if `panel' == 1 local end "${bs}${bs}[4pt]"
    file write fh "`lm' ${bs}${bs}" _n "`ln' `end'" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
