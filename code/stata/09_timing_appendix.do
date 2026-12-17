/*==============================================================================
  09_timing_appendix.do  |  Appendix Table A1: tax timing and the 2SLS estimate,
  2015-2019, using the 2022 draft's files in $draft:
    YRBSS_qState.dta  YRBS 2019 combined release, state surveys
    e_cig_tax.dta     annual tax (ecigtax), indoor ban, unemployment rate
  Column (1): the draft specification (tax and ban as instruments, linear controls).
  Columns (2)-(4): tax alone, main fixed effects; column (4) sets the 2019 tax of
  Illinois, New Mexico and Vermont to zero (their taxes began July 1, 2019).
==============================================================================*/

use sitecode sitetypenum year age sex grade race4 race7 q34 q35 bmi bmipct using "$draft/YRBSS_qState.dta", clear
merge m:1 sitecode year using "$draft/e_cig_tax.dta", keep(master match) nogen
keep if !missing(sitetypenum, age, sex, grade, race7, q34, q35, bmi, ecigtax)
gen str2 st = strtrim(sitecode)
replace st = "AZ" if strtrim(sitecode) == "AZB"
encode st, gen(st_id)
gen ever = q34 == 1
gen female = sex == 1
gen imp_age = age + 11
gen bmiz = invnormal(min(max(bmipct/100, 1e-4), 1 - 1e-4)) if !missing(bmipct)
gen tax_spring = cond(inlist(st, "IL", "NM", "VT") & year == 2019, 0, ecigtax)

local c = 0
foreach y in bmi bmiz {
    forvalues k = 1/4 {
        local ++c
        local cond "1"
        if `k' == 3 local cond `"st != "VT""'
        local z "ecigtax"
        if `k' == 4 local z "tax_spring"
        if `k' == 1 {
            ivr `y' ever ecigtax banned, ctrl(imp_age female grade race7 yearly_unemployrate) fe(st_id year)
            local fs2_`c' = r(fs2)
        }
        else ivr `y' ever `z' if `cond', ctrl(yearly_unemployrate banned)
        foreach k2 in b se F fs1 fs_se1 rf1 rf_se1 N G {
            local `k2'_`c' = r(`k2')
        }
        if `k' > 1 {
            local at_`c' "`r(ar_type)'"
            local alo_`c' = r(ar_lo)
            local ahi_`c' = r(ar_hi)
            olsr `y' `z' if `cond', ctrl(yearly_unemployrate banned) wild(`z')
            local p_`c' = r(p)
        }
    }
}

file open fh using "$tab/tabA1_timing.tex", write replace
file write fh "${bs}begin{tabular}{l cccc cccc}" _n "${bs}toprule" _n
file write fh " & ${bs}multicolumn{4}{c}{BMI} & ${bs}multicolumn{4}{c}{BMI ${bs}(z${bs})-score} ${bs}${bs}" _n "${bs}cmidrule(lr){2-5}${bs}cmidrule(lr){6-9}" _n
file write fh " & (1) & (2) & (3) & (4) & (5) & (6) & (7) & (8) ${bs}${bs}" _n
file write fh "Instruments & Tax, ban & Tax & Tax & Tax & Tax, ban & Tax & Tax & Tax ${bs}${bs}" _n
file write fh "Tax timing & Draft & Draft & Draft & Spring & Draft & Draft & Draft & Spring ${bs}${bs}" _n
file write fh "Sample & All & All & No VT & All & All & All & No VT & All ${bs}${bs}" _n "${bs}midrule" _n
local r1 "First stage: tax"
local r2 ""
local r3 "First stage: indoor ban"
local r4 "First-stage ${bs}(F${bs})"
local r5 "Reduced form: tax"
local r6 ""
local r7 "${bs}quad Wild bootstrap ${bs}(p${bs})"
local r8 "2SLS: ever used"
local r9 ""
local r10 "${bs}quad AR 95${bs}% set"
forvalues c = 1/8 {
    local draftcol = inlist(`c', 1, 5)
    fnum `fs1_`c''
    local r1 "`r1' & `r(s)'"
    fse `fs_se1_`c''
    local r2 "`r2' & `r(s)'"
    if `draftcol' {
        fnum `fs2_`c''
        local r3 "`r3' & `r(s)'"
    }
    else local r3 "`r3' & "
    local r4 "`r4' & `=string(`F_`c'', "%9.2f")'"
    if `draftcol' {
        foreach r in r5 r6 r7 r10 {
            local `r' "``r'' & "
        }
    }
    else {
        fnum `rf1_`c''
        local r5 "`r5' & `r(s)'"
        fse `rf_se1_`c''
        local r6 "`r6' & `r(s)'"
        fpv `p_`c''
        local r7 "`r7' & `r(s)'"
        ar_text `at_`c'' `alo_`c'' `ahi_`c''
        local r10 "`r10' & `r(s)'"
    }
    fnum `b_`c'', d(3)
    local r8 "`r8' & `r(s)'"
    fse `se_`c'', d(3)
    local r9 "`r9' & `r(s)'"
}
forvalues i = 1/10 {
    file write fh "`r`i'' ${bs}${bs}" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh
