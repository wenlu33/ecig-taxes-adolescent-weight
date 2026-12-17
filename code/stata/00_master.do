/*==============================================================================
  E-Cigarette Taxes, Youth Nicotine Use, and Adolescent Body Weight
  Stata replication  |  Wen Lu  |  December 2026

  Same steps as code/python. Run after setting global root:
      do "code/stata/00_master.do"

  01_build_policy.do     state-by-wave policy panel, spring averages
  02_build_yrbs.do       YRBS state surveys from CDC's fixed-width files
  03_descriptives.do     Tables 1-2
  04_ols.do              Table 3
  05_weight_concern.do   Table 4
  06_taxes_use.do        Table 5
  07_event_study.do      event study, Figure 2, Appendix Table A2
  08_taxes_weight.do     Tables 6-8, Appendix Table A3
  09_timing_appendix.do  Appendix Table A1
==============================================================================*/

clear all
set more off
set maxvar 10000
version 17

*--------------------------------------------------------------- EDIT HERE
global root "~/ecig-bmi"                 // repository folder
*--------------------------------------------------------------------------

global code  "$root/code/stata"
global raw   "$root/data/raw"
global icpsr "$raw/ICPSR_204041-V10.0"
global draft "$raw/draft"
global work  "$root/data/work"
global tab   "$root/paper/tables"
global fig   "$root/paper/figures"
foreach d in "$root/data" "$work" "$root/paper" "$tab" "$fig" {
    cap mkdir "`d'"
}

foreach p in ftools reghdfe boottest {
    cap which `p'
    if _rc ssc install `p', replace
}

global seed  20261216
global reps  9999                          // wild bootstrap draws
global reps_es 999                         // event-study bootstrap draws
global fe    "st_id year age sex grade race4"
global ctrl  "cig_tax cigar_tax vape_indoor smoke_indoor flavor_ecig urate"
global ctrl_base "vape_indoor flavor_ecig urate"

cap log close
log using "$work/run.log", replace text
do "$code/_programs.do"
do "$code/01_build_policy.do"
do "$code/02_build_yrbs.do"
do "$code/03_descriptives.do"
do "$code/04_ols.do"
do "$code/05_weight_concern.do"
do "$code/06_taxes_use.do"
do "$code/07_event_study.do"
do "$code/08_taxes_weight.do"
do "$code/09_timing_appendix.do"
log close
