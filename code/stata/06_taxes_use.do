/*==============================================================================
  06_taxes_use.do  |  Table 5: e-cigarette taxes, vaping and smoking,
  and the next-wave tax test (2015-2021)
==============================================================================*/

use "$work/main.dta", clear
local ys ever cur days csmk dual anynic

foreach y of local ys {
    local cond "1"
    if inlist("`y'", "csmk", "dual", "anynic") local cond "!missing(csmk)"
    * Panel A
    olsr `y' tax_closed if `cond', ctrl($ctrl) wild(tax_closed)
    foreach k in b_tax_closed se_tax_closed p mean N {
        local A_`k'_`y' = r(`k')
    }
    * Panel B
    olsr `y' tax_closed tax_lead if `cond' & year < 2023, ctrl($ctrl) wild(tax_closed)
    foreach k in b_tax_closed se_tax_closed b_tax_lead se_tax_lead p mean N {
        local B_`k'_`y' = r(`k')
    }
    olsr `y' tax_closed tax_lead if `cond' & year < 2023, ctrl($ctrl) wild(tax_lead)
    local B_pl_`y' = r(p)
}

file open fh using "$tab/tab4_taxes_vaping.tex", write replace
file write fh "${bs}begin{tabular}{l cccccc}" _n "${bs}toprule" _n
file write fh " & ${bs}multicolumn{3}{c}{E-cigarettes} & Cigarettes & Both & Either ${bs}${bs}" _n "${bs}cmidrule(lr){2-4}" _n
file write fh " & (1) & (2) & (3) & (4) & (5) & (6) ${bs}${bs}" _n
file write fh " & Ever used & Past 30 days & Days used & Past 30 days & Past 30 days & Past 30 days ${bs}${bs}" _n "${bs}midrule" _n

foreach P in A B {
    if "`P'" == "A" file write fh "${bs}multicolumn{7}{l}{${bs}textit{Panel A: 2015--2023}} ${bs}${bs}[2pt]" _n
    else file write fh "${bs}multicolumn{7}{l}{${bs}textit{Panel B: 2015--2021, adding next wave's tax}} ${bs}${bs}[2pt]" _n
    local rows "tax_closed"
    if "`P'" == "B" local rows "tax_closed tax_lead"
    foreach x of local rows {
        if "`P'" == "A" local l1 "E-cigarette tax"
        else if "`x'" == "tax_closed" local l1 "E-cigarette tax, this wave"
        else local l1 "E-cigarette tax, next wave"
        local l2 ""
        local l3 "${bs}quad Wild bootstrap ${bs}(p${bs})"
        foreach y of local ys {
            fnum ``P'_b_`x'_`y''
            local l1 "`l1' & `r(s)'"
            fse ``P'_se_`x'_`y''
            local l2 "`l2' & `r(s)'"
            if "`x'" == "tax_lead" fpv `B_pl_`y''
            else fpv ``P'_p_`y''
            local l3 "`l3' & `r(s)'"
        }
        file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n "`l3' ${bs}${bs}" _n
    }
    if "`P'" == "A" {
        local lf "First-stage ${bs}(F${bs})"
        foreach y of local ys {
            if inlist("`y'", "ever", "cur", "days") local lf "`lf' & `=string((`A_b_tax_closed_`y''/`A_se_tax_closed_`y'')^2, "%9.2f")'"
            else local lf "`lf' & "
        }
        file write fh "`lf' ${bs}${bs}" _n
    }
    local lm "Mean of outcome"
    local ln "Students"
    foreach y of local ys {
        fnum ``P'_mean_`y'', d(3)
        local lm "`lm' & `r(s)'"
        local ln "`ln' & `=string(``P'_N_`y'', "%12.0fc")'"
    }
    local end "${bs}${bs}"
    if "`P'" == "A" local end "${bs}${bs}[4pt]"
    file write fh "`lm' ${bs}${bs}" _n "`ln' `end'" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
