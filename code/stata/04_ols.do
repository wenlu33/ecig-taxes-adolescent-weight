/*==============================================================================
  04_ols.do  |  Table 3: vaping, smoking and body weight (OLS)
  Students with a valid smoking response.
==============================================================================*/

use "$work/main.dta", clear
keep if !missing(csmk)
local ys bmi bmiz obese ow_ob

file open fh using "$tab/tab3_ols.tex", write replace
file write fh "${bs}begin{tabular}{l cccc}" _n "${bs}toprule" _n " & (1) & (2) & (3) & (4) ${bs}${bs}" _n
file write fh " & BMI & BMI ${bs}(z${bs})-score & Obese & Overweight or obese ${bs}${bs}" _n "${bs}midrule" _n

local pA "ever"
local pB "ever csmk"
local pC "vonly sonly dual"
local tA "Panel A: Ever used e-cigarettes"
local tB "Panel B: Adding current smoking"
local tC "Panel C: Current use by product (reference: neither)"
local l_ever  "Ever used e-cigarettes"
local l_csmk  "Smoked cigarettes, past 30 days"
local l_vonly "E-cigarettes only"
local l_sonly "Cigarettes only"
local l_dual  "Both"

foreach p in A B C {
    file write fh "${bs}multicolumn{5}{l}{${bs}textit{`t`p''}} ${bs}${bs}[2pt]" _n
    foreach y of local ys {
        olsr `y' `p`p'', ctrl($ctrl)
        foreach x of local p`p' {
            local b_`y'_`x' = r(b_`x')
            local s_`y'_`x' = r(se_`x')
        }
        local m_`y' = r(mean)
        local n_`y' = r(N)
        local g_`y' = r(G)
    }
    local nx : word count `p`p''
    local k = 0
    foreach x of local p`p' {
        local ++k
        local l1 "`l_`x''"
        local l2 ""
        foreach y of local ys {
            fnum `b_`y'_`x'', d(3)
            local l1 "`l1' & `r(s)'"
            fse `s_`y'_`x'', d(3)
            local l2 "`l2' & `r(s)'"
        }
        local end "${bs}${bs}"
        if `k' == `nx' & "`p'" != "C" local end "${bs}${bs}[4pt]"
        file write fh "`l1' ${bs}${bs}" _n "`l2' `end'" _n
    }
}
local lm "Mean of outcome"
local ln "Students"
local lg "States"
foreach y of local ys {
    fnum `m_`y'', d(3)
    local lm "`lm' & `r(s)'"
    local ln "`ln' & `=string(`n_`y'', "%12.0fc")'"
    local lg "`lg' & `g_`y''"
}
file write fh "${bs}midrule" _n "`lm' ${bs}${bs}" _n "`ln' ${bs}${bs}" _n "`lg' ${bs}${bs}" _n "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
