/*==============================================================================
  07_event_study.do  |  Event study of tax adoption (Callaway and Sant'Anna 2021),
  1999-2023, 29 states. Base wave g-1; comparisons are states not yet taxed by
  max(t, g-1), the cohort itself excluded; cohorts weighted by number of states;
  999 bootstrap draws of states. (The Python version uses NumPy's random numbers,
  so bootstrap standard errors differ slightly in the last digit.)
  Outputs: event_study.dta/.csv, tabA3_event_study.tex, fig2_event_study.pdf
==============================================================================*/

tempname post
postfile `post' str8 outcome str4 event_time est se lo hi using "$work/event_study.dta", replace

foreach y in bmi bmiz obese evape csmk {
    use "$work/es_cells.dta", clear
    keep st_id p g `y'
    drop if missing(`y')
    preserve
        keep st_id g
        duplicates drop
        expand 13
        bysort st_id: gen p = _n
        tempfile grid
        save `grid'
    restore
    merge 1:1 st_id p using `grid', nogen
    rename `y' y
    keep st_id p g y
    replace g = 99 if missing(g)                  // never taxed
    reshape wide y, i(st_id g) j(p)
    replace g = . if g == 99
    sort st_id
    mata: es_cs($reps_es, $seed)
    forvalues j = 1/18 {
        if `j' <= 16 local et = `j' - 13
        else if `j' == 17 local et "pre"
        else local et "post"
        local est = el(es_est, 1, `j')
        if !missing(`est') post `post' ("`y'") ("`et'") (`est') (el(es_se, 1, `j')) (el(es_lo, 1, `j')) (el(es_hi, 1, `j'))
    }
}
postclose `post'
use "$work/event_study.dta", clear
export delimited using "$tab/event_study.csv", replace

*---------------------------------------------------------------- Appendix Table A2
local order evape csmk bmi bmiz obese
file open fh using "$tab/tabA3_event_study.tex", write replace
file write fh "${bs}begin{tabular}{l ccccc}" _n "${bs}toprule" _n " & (1) & (2) & (3) & (4) & (5) ${bs}${bs}" _n
file write fh "Waves since adoption & Ever used e-cig. & Smoked, past 30 days & BMI & BMI ${bs}(z${bs})-score & Obese ${bs}${bs}" _n "${bs}midrule" _n
foreach et in -6 -5 -4 -3 -2 -1 0 1 2 3 pre post {
    if "`et'" == "pre" file write fh "${bs}midrule" _n
    if "`et'" == "-1" {
        file write fh "${bs}(-1${bs}) (reference) & 0 & 0 & 0 & 0 & 0 ${bs}${bs}[2pt]" _n
        continue
    }
    if "`et'" == "pre" local l1 "Average, waves ${bs}(-6${bs}) to ${bs}(-2${bs})"
    else if "`et'" == "post" local l1 "Average, waves 0 to 3"
    else if real("`et'") < 0 local l1 "${bs}(-${bs})`=abs(real("`et'"))'"
    else local l1 "`et'"
    local l2 ""
    foreach k of local order {
        qui sum est if outcome == "`k'" & event_time == "`et'"
        if r(N) == 0 {
            local l1 "`l1' & "
            local l2 "`l2' & "
            continue
        }
        local e = r(mean)
        qui sum se if outcome == "`k'" & event_time == "`et'"
        local s = r(mean)
        fnum `e'
        local l1 "`l1' & `r(s)'"
        fse `s'
        local l2 "`l2' & `r(s)'"
    }
    file write fh "`l1' ${bs}${bs}" _n "`l2' ${bs}${bs}" _n
}
file write fh "${bs}bottomrule" _n "${bs}end{tabular}" _n
file close fh

*---------------------------------------------------------------- Figure 2
keep if !inlist(event_time, "pre", "post")
gen e = real(event_time)
keep if inrange(e, -6, 3)
local i = 0
foreach k in evape csmk bmiz obese {
    local ++i
    if "`k'" == "evape" local tt "Vaping rose 2 to 3 waves after adoption"
    if "`k'" == "csmk"  local tt "No rise in smoking after adoption"
    if "`k'" == "bmiz"  local tt "No break in BMI z-score at adoption"
    if "`k'" == "obese" local tt "No sustained change in obesity"
    if "`k'" == "evape" local yt "Ever used e-cigarettes"
    if "`k'" == "csmk"  local yt "Smoked cigarettes, past 30 days"
    if "`k'" == "bmiz"  local yt "BMI z-score"
    if "`k'" == "obese" local yt "Obese"
    twoway (rcap lo hi e if outcome == "`k'" & e < 0, lcolor(gs6)) ///
           (scatter est e if outcome == "`k'" & e < 0, msymbol(Oh) mcolor(gs6)) ///
           (rcap lo hi e if outcome == "`k'" & e >= 0, lcolor(navy)) ///
           (scatter est e if outcome == "`k'" & e >= 0, msymbol(O) mcolor(navy)), ///
           yline(0, lcolor(gs8)) xline(-0.5, lpattern(dot) lcolor(gs8)) xlabel(-6(1)3) ///
           title("`tt'", size(medsmall) position(11) ring(1)) ytitle("`yt'") xtitle("") ///
           legend(off) graphregion(color(white)) name(p`i', replace) nodraw
}
graph combine p1 p2 p3 p4, cols(2) b1title("Survey waves relative to first tax (1 wave = 2 years)") ///
    graphregion(color(white)) xsize(6.5) ysize(4.9)
graph export "$fig/fig2_event_study.pdf", replace
