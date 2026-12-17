/*==============================================================================
  08_taxes_weight.do  |  Table 6 (taxes and body weight), Table 7 (2SLS),
  Table 8 (robustness), Appendix Table A3 (by sex)
==============================================================================*/

local ys bmi bmiz obese ow_ob
local head1 " & (1) & (2) & (3) & (4) ${bs}${bs}"
local head2 " & BMI & BMI ${bs}(z${bs})-score & Obese & Overweight or obese ${bs}${bs}"

*================================================================ Table 6
use "$work/main.dta", clear
foreach y of local ys {
    olsr `y' tax_closed, ctrl($ctrl) wild(tax_closed)
    local b_`y' = r(b_tax_closed)
    local s_`y' = r(se_tax_closed)
    local p_`y' = r(p)
    local m_`y' = r(mean)
    local G = r(G)
}
local tq = invttail(`G' - 1, 0.025)

file open fh using "$tab/tab5_taxes_weight.tex", write replace
file write fh "${bs}begin{tabular}{l cccc}" _n "${bs}toprule" _n "`head1'" _n "`head2'" _n "${bs}midrule" _n
file write fh "${bs}multicolumn{5}{l}{${bs}textit{Panel A: Tax rate, 2015--2023, 45 states}} ${bs}${bs}[2pt]" _n
local l1 "E-cigarette tax (${bs}${dol}/mL)"
local l2 ""
local l3 "${bs}quad 95${bs}% interval"
local l4 "${bs}quad Wild bootstrap ${bs}(p${bs})"
foreach y of local ys {
    fnum `b_`y''
    local l1 "`l1' & `r(s)'"
    fse `s_`y''
    local l2 "`l2' & `r(s)'"
    fnum `b_`y'' - `tq' * `s_`y''
    local lo "`r(s)'"
    fnum `b_`y'' + `tq' * `s_`y''
    local l3 "`l3' & {${bs}footnotesize [`lo', `r(s)']}"
    fpv `p_`y''
    local l4 "`l4' & `r(s)'"
}
file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n "`l3' ${bs}${bs}" _n "`l4' ${bs}${bs}[4pt]" _n
file write fh "${bs}multicolumn{5}{l}{${bs}textit{Panel B: Tax adoption, event study, 1999--2023, 29 states}} ${bs}${bs}[2pt]" _n
preserve
use "$work/event_study.dta", clear
foreach key in post pre {
    if "`key'" == "post" local l1 "After adoption, average"
    else local l1 "Before adoption, average"
    local l2 ""
    local l3 "${bs}quad 95${bs}% interval"
    foreach k in bmi bmiz obese {
        foreach v in est se lo hi {
            qui sum `v' if outcome == "`k'" & event_time == "`key'"
            local `v' = r(mean)
        }
        fnum `est'
        local l1 "`l1' & `r(s)'"
        fse `se'
        local l2 "`l2' & `r(s)'"
        fnum `lo'
        local lo_s "`r(s)'"
        fnum `hi'
        local l3 "`l3' & {${bs}footnotesize [`lo_s', `r(s)']}"
    }
    file write fh "`l1' & ${bs}${bs}" _n "`l2' & ${bs}${bs}" _n "`l3' & ${bs}${bs}" _n
}
restore
local lm "Mean of outcome, Panel A"
foreach y of local ys {
    fnum `m_`y'', d(3)
    local lm "`lm' & `r(s)'"
}
file write fh "${bs}midrule" _n "`lm' ${bs}${bs}" _n "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh

*================================================================ Table 7: 2SLS
file open fh using "$tab/tab6_iv.tex", write replace
file write fh "${bs}begin{tabular}{l cccc}" _n "${bs}toprule" _n "`head1'" _n "`head2'" _n "${bs}midrule" _n
foreach x in ever cur {
    if "`x'" == "ever" file write fh "${bs}multicolumn{5}{l}{${bs}textit{Panel A: Ever used e-cigarettes}} ${bs}${bs}[2pt]" _n
    else file write fh "${bs}multicolumn{5}{l}{${bs}textit{Panel B: Used e-cigarettes in the past 30 days}} ${bs}${bs}[2pt]" _n
    local l1 "2SLS"
    local l2 ""
    local l3 "${bs}quad Anderson--Rubin 95${bs}% set"
    local l4 "${bs}quad Wild bootstrap ${bs}(p${bs}), ${bs}(H_0${bs}): no effect"
    local l5 "${bs}quad First-stage ${bs}(F${bs})"
    foreach y of local ys {
        ivr `y' `x' tax_closed, ctrl($ctrl)
        local b = r(b)
        local s = r(se)
        local F = r(F)
        local at "`r(ar_type)'"
        local alo = r(ar_lo)
        local ahi = r(ar_hi)
        fnum `b', d(3)
        local l1 "`l1' & `r(s)'"
        fse `s', d(3)
        local l2 "`l2' & `r(s)'"
        ar_text `at' `alo' `ahi'
        local l3 "`l3' & `r(s)'"
        fpv `p_`y''
        local l4 "`l4' & `r(s)'"
        local l5 "`l5' & `=string(`F', "%9.2f")'"
    }
    file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n "`l3' ${bs}${bs}" _n "`l4' ${bs}${bs}" _n "`l5' ${bs}${bs}[4pt]" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh

*================================================================ Table 8: robustness
* (1) baseline controls  (2) main specification  (3) drop 2021  (4) 2025 release only
forvalues c = 1/4 {
    if `c' == 4 use "$work/r2025.dta", clear
    else use "$work/main.dta", clear
    if `c' == 3 drop if year == 2021
    local ctl "$ctrl"
    if inlist(`c', 1, 4) local ctl "$ctrl_base"
    foreach x in ever cur {
        olsr `x' tax_closed, ctrl(`ctl')
        local fb_`x'_`c' = r(b_tax_closed)
        local fs_`x'_`c' = r(se_tax_closed)
    }
    foreach y in bmi bmiz obese {
        olsr `y' tax_closed, ctrl(`ctl') wild(tax_closed)
        local rb_`y'_`c' = r(b_tax_closed)
        local rs_`y'_`c' = r(se_tax_closed)
        local rp_`y'_`c' = r(p)
        local N_`c' = r(N)
        local G_`c' = r(G)
    }
}
file open fh using "$tab/tab7_robust.tex", write replace
file write fh "${bs}begin{tabular}{l cccc}" _n "${bs}toprule" _n " & (1) & (2) & (3) & (4) ${bs}${bs}" _n
file write fh " & ${bs}shortstack{Baseline${bs}${bs}controls} & ${bs}shortstack{Expanded${bs}${bs}controls} & ${bs}shortstack{Drop${bs}${bs}2021} & ${bs}shortstack{2025 release${bs}${bs}only} ${bs}${bs}" _n "${bs}midrule" _n
foreach x in ever cur {
    if "`x'" == "ever" local l1 "First stage: ever used"
    else local l1 "First stage: past 30 days"
    local l2 ""
    local l3 "${bs}quad First-stage ${bs}(F${bs})"
    forvalues c = 1/4 {
        fnum `fb_`x'_`c''
        local l1 "`l1' & `r(s)'"
        fse `fs_`x'_`c''
        local l2 "`l2' & `r(s)'"
        local l3 "`l3' & `=string((`fb_`x'_`c''/`fs_`x'_`c'')^2, "%9.2f")'"
    }
    file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n "`l3' ${bs}${bs}" _n
}
foreach y in bmi bmiz obese {
    if "`y'" == "bmi" local l1 "Reduced form: BMI"
    if "`y'" == "bmiz" local l1 "Reduced form: BMI ${bs}(z${bs})-score"
    if "`y'" == "obese" local l1 "Reduced form: obese"
    local l2 ""
    local l3 "${bs}quad Wild bootstrap ${bs}(p${bs})"
    forvalues c = 1/4 {
        fnum `rb_`y'_`c''
        local l1 "`l1' & `r(s)'"
        fse `rs_`y'_`c''
        local l2 "`l2' & `r(s)'"
        fpv `rp_`y'_`c''
        local l3 "`l3' & `r(s)'"
    }
    file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n "`l3' ${bs}${bs}" _n
}
local ln "Students"
local lg "States"
forvalues c = 1/4 {
    local ln "`ln' & `=string(`N_`c'', "%12.0fc")'"
    local lg "`lg' & `G_`c''"
}
file write fh "${bs}midrule" _n "`ln' ${bs}${bs}" _n "`lg' ${bs}${bs}" _n "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh

*================================================================ Appendix Table A3: by sex
use "$work/main.dta", clear
foreach sex in 1 0 {
    foreach y in bmi obese {
        olsr `y' vonly sonly dual if !missing(csmk) & female == `sex', ctrl($ctrl)
        foreach x in vonly sonly dual {
            local ob_`y'_`x'_`sex' = r(b_`x')
            local os_`y'_`x'_`sex' = r(se_`x')
        }
        local oN_`sex' = r(N)
    }
    foreach y in ever cur csmk anynic bmi bmiz obese {
        local cond "female == `sex'"
        if inlist("`y'", "csmk", "anynic") local cond "`cond' & !missing(csmk)"
        olsr `y' tax_closed if `cond', ctrl($ctrl) wild(tax_closed)
        local tb_`y'_`sex' = r(b_tax_closed)
        local ts_`y'_`sex' = r(se_tax_closed)
        local tp_`y'_`sex' = r(p)
        if "`y'" == "bmi" local tN_`sex' = r(N)
    }
}
file open fh using "$tab/tabA_sex.tex", write replace
file write fh "${bs}begin{tabular}{l cc}" _n "${bs}toprule" _n " & (1) & (2) ${bs}${bs}" _n " & Girls & Boys ${bs}${bs}" _n "${bs}midrule" _n
foreach y in bmi obese {
    if "`y'" == "bmi" file write fh "${bs}multicolumn{3}{l}{${bs}textit{Panel A: OLS, BMI}} ${bs}${bs}[2pt]" _n
    else file write fh "${bs}multicolumn{3}{l}{${bs}textit{Panel B: OLS, obese}} ${bs}${bs}[2pt]" _n
    foreach x in vonly sonly dual {
        if "`x'" == "vonly" local l1 "E-cigarettes only"
        if "`x'" == "sonly" local l1 "Cigarettes only"
        if "`x'" == "dual" local l1 "Both"
        local l2 ""
        foreach sex in 1 0 {
            fnum `ob_`y'_`x'_`sex'', d(3)
            local l1 "`l1' & `r(s)'"
            fse `os_`y'_`x'_`sex'', d(3)
            local l2 "`l2' & `r(s)'"
        }
        local end "${bs}${bs}"
        if "`x'" == "dual" local end "${bs}${bs}[3pt]"
        file write fh "`l1' ${bs}${bs}" _n "`l2' `end'" _n
    }
}
file write fh "${bs}multicolumn{3}{l}{${bs}textit{Panel C: Effect of the e-cigarette tax (${bs}${dol}/mL), wild bootstrap ${bs}(p${bs}) in brackets}} ${bs}${bs}[2pt]" _n
foreach y in ever cur csmk anynic bmi bmiz obese {
    if "`y'" == "ever" local l1 "Ever used e-cigarettes"
    if "`y'" == "cur" local l1 "Used e-cigarettes, past 30 days"
    if "`y'" == "csmk" local l1 "Smoked, past 30 days"
    if "`y'" == "anynic" local l1 "Used either, past 30 days"
    if "`y'" == "bmi" local l1 "BMI"
    if "`y'" == "bmiz" local l1 "BMI ${bs}(z${bs})-score"
    if "`y'" == "obese" local l1 "Obese"
    local l2 ""
    foreach sex in 1 0 {
        fnum `tb_`y'_`sex''
        local l1 "`l1' & `r(s)'"
        fse `ts_`y'_`sex''
        local sv "`r(s)'"
        fpv `tp_`y'_`sex''
        local l2 "`l2' & `sv' [`r(s)']"
    }
    file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n
}
file write fh "${bs}midrule" _n "Students, Panels A and B & `=string(`oN_1', "%12.0fc")' & `=string(`oN_0', "%12.0fc")' ${bs}${bs}" _n
file write fh "Students, Panel C (e-cigarette and weight outcomes) & `=string(`tN_1', "%12.0fc")' & `=string(`tN_0', "%12.0fc")' ${bs}${bs}" _n
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
