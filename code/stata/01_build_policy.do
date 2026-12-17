/*==============================================================================
  01_build_policy.do
  State-by-survey-year policy panel, 1999-2023, measured in the spring:
  quarterly series averaged over Q1-Q2, monthly series over January-June.
  Output: $work/policy.dta
==============================================================================*/

*---------------------------------------------------------------- state crosswalk
clear
input str2 st str20 stname byte stfips
"AL" "Alabama" 1
"AK" "Alaska" 2
"AZ" "Arizona" 4
"AR" "Arkansas" 5
"CA" "California" 6
"CO" "Colorado" 8
"CT" "Connecticut" 9
"DE" "Delaware" 10
"DC" "District of Columbia" 11
"FL" "Florida" 12
"GA" "Georgia" 13
"HI" "Hawaii" 15
"ID" "Idaho" 16
"IL" "Illinois" 17
"IN" "Indiana" 18
"IA" "Iowa" 19
"KS" "Kansas" 20
"KY" "Kentucky" 21
"LA" "Louisiana" 22
"ME" "Maine" 23
"MD" "Maryland" 24
"MA" "Massachusetts" 25
"MI" "Michigan" 26
"MN" "Minnesota" 27
"MS" "Mississippi" 28
"MO" "Missouri" 29
"MT" "Montana" 30
"NE" "Nebraska" 31
"NV" "Nevada" 32
"NH" "New Hampshire" 33
"NJ" "New Jersey" 34
"NM" "New Mexico" 35
"NY" "New York" 36
"NC" "North Carolina" 37
"ND" "North Dakota" 38
"OH" "Ohio" 39
"OK" "Oklahoma" 40
"OR" "Oregon" 41
"PA" "Pennsylvania" 42
"RI" "Rhode Island" 44
"SC" "South Carolina" 45
"SD" "South Dakota" 46
"TN" "Tennessee" 47
"TX" "Texas" 48
"UT" "Utah" 49
"VT" "Vermont" 50
"VA" "Virginia" 51
"WA" "Washington" 53
"WV" "West Virginia" 54
"WI" "Wisconsin" 55
"WY" "Wyoming" 56
end
replace stname = strtrim(stname)
save "$work/xwalk_state.dta", replace

*------------------------------------------- wide quarterly sheet -> state-year spring/fall averages
cap program drop qtr_long
program define qtr_long
    * data: one id variable and columns Y2010Q1 ... ; leaves id year q v
    syntax, id(varname)
    ds `id', not
    foreach v of varlist `r(varlist)' {
        if !regexm("`v'", "^Y[0-9][0-9][0-9][0-9]Q[1-4]$") drop `v'
        else destring `v', replace force
    }
    reshape long Y, i(`id') j(yq) string
    gen year = real(substr(yq, 1, 4))
    gen q = real(substr(yq, 6, 1))
    rename Y v
    replace v = 0 if missing(v)
    drop yq
end

*========================================== 1. E-cigarette taxes, $ per mL (2nd edition)
foreach sys in closed open {
    import excel using "$icpsr/E-cig Tax Version 2, 2010-2023.xlsx", sheet("`sys'") cellrange(A3) firstrow clear allstring
    keep if strlen(strtrim(Jurisdiction)) == 2
    rename Jurisdiction st
    qtr_long, id(st)
    preserve
        keep if q <= 2
        collapse (mean) tax_`sys' = v, by(st year)
        tempfile spring
        save `spring'
    restore
    keep if q >= 3
    collapse (mean) tax_`sys'_fall = v, by(st year)
    merge 1:1 st year using `spring', nogen
    tempfile tax_`sys'
    save `tax_`sys''
}
use `tax_closed', clear
merge 1:1 st year using `tax_open', nogen
tempfile tax
save `tax'

*========================================== 2. Flavored e-cigarette sales restrictions
* Sheet "Population Coverage": A = Year, B = Quarter, C = State, Y = "E-cigarettes: All levels"
import excel using "$icpsr/Flavored Tobacco Product Sales Restrictions, Version 1, 2010-2023.xlsx", ///
    sheet("Population Coverage") cellrange(A2) clear
keep A B C Y
rename (A B C Y) (year q stname flavor_ecig)
destring year q flavor_ecig, replace force
merge m:1 stname using "$work/xwalk_state.dta", keep(match) keepusing(st) nogen
keep if q <= 2
collapse (mean) flavor_ecig, by(st year)
tempfile flav
save `flav'

*========================================== 3. Indoor vaping and smoking restrictions
* One sheet per state. Columns F-H: comprehensive bar, restaurant, workplace smoking restrictions;
* I-K: the same for vaping. Coverage in percent of the population, monthly, 1990-2021.
use "$work/xwalk_state.dta", clear
levelsof stname, local(names)
tempfile air
local first = 1
foreach s of local names {
    import excel using "$icpsr/Vaping and Smoking Indoor Air Laws Version 1, 2010-2021.xlsx", ///
        sheet("`s'") cellrange(A2) clear allstring
    keep A B F G H I J K
    destring A B F G H I J K, replace force
    rename (A B) (year month)
    gen stname = "`s'"
    if !`first' append using `air'
    save `air', replace
    local first = 0
}
use `air', clear
keep if month <= 6
gen smoke_indoor = (F + G + H) / 300
gen vape_indoor  = (I + J + K) / 300
collapse (mean) vape_indoor smoke_indoor, by(stname year)
merge m:1 stname using "$work/xwalk_state.dta", keep(match) keepusing(st) nogen
drop stname
expand 2 if year == 2021, gen(_new)          // the series ends in 2021: 2023 takes the 2021 value
replace year = 2023 if _new
drop _new
save `air', replace

*========================================== 4. Little-cigar tax, state level
import excel using "$icpsr/Standardized Cigar Taxes, Version 1, 2010-2024.xlsx", sheet("s_little_tax") firstrow clear allstring
destring state, replace
rename state stfips
merge m:1 stfips using "$work/xwalk_state.dta", keep(match) keepusing(st) nogen
drop stfips
qtr_long, id(st)
keep if q <= 2
collapse (mean) cigar_tax = v, by(st year)
tempfile cigar
save `cigar'

*========================================== 5. Cigarette excise tax, $ per pack (CDC STATE System)
import delimited using "$raw/CDC_STATE_System_Tobacco_Legislation_Tax.csv", clear varnames(1) bindquote(strict)
keep if measuredesc == "Cigarette" & provisiondesc == "Cigarette Tax ($ per pack)" & quarter <= 2
capture confirm numeric variable provisionaltvalue
if _rc destring provisionaltvalue, replace force
rename locationabbr st
collapse (mean) cig_tax = provisionaltvalue, by(st year)
tempfile cigtax
save `cigtax'

*========================================== 6. Unemployment rate, January-June average (BLS LAUS)
import delimited using "$raw/bls_state_unemployment_janjun_2015_2023.csv", clear varnames(1)
keep st year urate
tempfile ur
save `ur'

*========================================== combine on survey years
use "$work/xwalk_state.dta", clear
keep st
expand 13
bysort st: gen year = 1997 + 2*_n            // 1999, 2001, ..., 2023
foreach f in tax flav air cigar cigtax ur {
    merge 1:1 st year using ``f'', keep(master match) nogen
}
foreach v in tax_closed tax_closed_fall tax_open tax_open_fall {
    replace `v' = 0 if missing(`v')          // no state taxed e-cigarettes before 2010
}
sort st year
by st: gen tax_lead = tax_closed[_n+1]       // tax at the next survey wave
by st: egen first_tax_year = min(cond(tax_closed > 0, year, .))
label var tax_closed   "E-cigarette tax, closed system ($/mL), Q1-Q2 average"
label var tax_lead     "E-cigarette tax at the next survey wave"
label var vape_indoor  "Indoor vaping restriction, population share"
label var smoke_indoor "Indoor smoking restriction, population share"
label var flavor_ecig  "E-cigarette flavor restriction, population share"
label var cigar_tax    "Little-cigar tax ($/cigar)"
label var cig_tax      "Cigarette tax ($/pack), Q1-Q2 average"
label var urate        "Unemployment rate, Jan-Jun average"
compress
save "$work/policy.dta", replace
