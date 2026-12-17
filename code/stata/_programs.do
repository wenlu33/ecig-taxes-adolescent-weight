/*==============================================================================
  _programs.do  |  helper programs
    fnum / fse / fpv   numbers formatted for LaTeX
    olsr               reghdfe with state-clustered SEs, optional wild bootstrap p (boottest)
    ivr                2SLS, first stage, reduced form, Anderson-Rubin 95% set (Mata)
    es_cs              Callaway-Sant'Anna event study with a state bootstrap (Mata)
==============================================================================*/

global bs = char(92)            // backslash, for LaTeX strings
global dol = char(36)           // dollar sign

*---------------------------------------------------------------- formatting
cap program drop fnum
program define fnum, rclass
    syntax anything [, d(integer 4)]
    local x = `anything'
    if missing(`x') {
        return local s ""
        exit
    }
    local v = round(`x', 10^(-`d'))
    if abs(`v') < 0.5 * 10^(-`d') local v = 0
    local s = strtrim(string(abs(`v'), "%20.`d'f"))
    if `v' < 0 local s "\(-\)`s'"
    return local s "`s'"
end

cap program drop fse
program define fse, rclass
    syntax anything [, d(integer 4)]
    fnum `anything', d(`d')
    return local s "(`r(s)')"
end

cap program drop fpv
program define fpv, rclass
    args p
    if `p' < 0.001 return local s "0.001"
    else return local s = strtrim(string(`p', "%5.3f"))
end

*---------------------------------------------------------------- OLS
* olsr y x1 [x2 ...] [if], ctrl(varlist) fe(varlist) wild(varname)
cap program drop olsr
program define olsr, rclass
    syntax varlist(min=2 numeric) [if] [in] [, Ctrl(varlist numeric) FE(string) Wild(varname)]
    if "`fe'" == "" local fe "$fe"
    gettoken y X : varlist
    marksample touse
    markout `touse' `ctrl'
    qui reghdfe `y' `X' `ctrl' if `touse', absorb(`fe') vce(cluster st_id) keepsingletons
    local N = e(N)
    local G = e(N_clust)
    foreach x of local X {
        local b_`x' = _b[`x']
        local se_`x' = _se[`x']
    }
    qui sum `y' if e(sample), meanonly
    local mean = r(mean)
    if "`wild'" != "" {
        qui boottest `wild', weighttype(webb) reps($reps) seed($seed) nograph
        local p = r(p)
    }
    foreach x of local X {
        return scalar b_`x' = `b_`x''
        return scalar se_`x' = `se_`x''
    }
    return scalar N = `N'
    return scalar G = `G'
    return scalar mean = `mean'
    if "`wild'" != "" return scalar p = `p'
end

*---------------------------------------------------------------- 2SLS
* ivr y x z1 [z2 ...] [if], ctrl(varlist) fe(varlist)
* Partials controls and fixed effects out of y, x and z, then computes in Mata:
* first stage (coefficients, SEs, cluster-robust F), reduced form, 2SLS with CR1 SEs,
* and, with one instrument, the Anderson-Rubin set
*   {b0 : (a - b0 c)^2 <= t^2 (Vyy - 2 b0 Vxy + b0^2 Vxx)},  t with G-1 df.
cap program drop ivr
program define ivr, rclass
    syntax varlist(min=3 numeric) [if] [in] [, Ctrl(varlist numeric) FE(string)]
    if "`fe'" == "" local fe "$fe"
    gettoken y rest : varlist
    gettoken x Z : rest
    marksample touse
    markout `touse' `ctrl'
    preserve
    qui keep if `touse'
    local K = wordcount("`ctrl'") + 1
    foreach f of local fe {
        qui tab `f'
        local K = `K' + r(r) - 1
    }
    local rz
    local i = 0
    foreach v in `y' `x' `Z' {
        local ++i
        qui reghdfe `v' `ctrl', absorb(`fe') keepsingletons residuals(_r`i')
        if `i' > 2 local rz `rz' _r`i'
    }
    qui egen long _g = group(st_id)
    sort _g
    mata: ivr_mata("_r1", "_r2", "`rz'", "_g", `K')
    restore
    return scalar b = `b'
    return scalar se = `se'
    return scalar F = `F'
    return scalar N = `N'
    return scalar G = `G'
    local m : word count `Z'
    forvalues j = 1/`m' {
        return scalar fs`j' = `fs`j''
        return scalar fs_se`j' = `fs_se`j''
        return scalar rf`j' = `rf`j''
        return scalar rf_se`j' = `rf_se`j''
    }
    if `m' == 1 {
        return local ar_type "`ar_type'"
        return scalar ar_lo = `ar_lo'
        return scalar ar_hi = `ar_hi'
    }
end

* ar_text: LaTeX text of an Anderson-Rubin set
cap program drop ar_text
program define ar_text, rclass
    args type lo hi
    fnum `lo', d(2)
    local l "`r(s)'"
    fnum `hi', d(2)
    local h "`r(s)'"
    if "`type'" == "bounded" return local s "{${bs}scriptsize [`l', `h']}"
    else if "`type'" == "rays" return local s "{${bs}scriptsize ${bs}((-${bs}infty,${bs}) `l'] ${bs}(${bs}cup${bs}) [`h'${bs}(,${bs}infty)${bs})}"
    else if "`type'" == "unbounded" return local s "{${bs}scriptsize ${bs}((-${bs}infty,${bs}infty)${bs})}"
    else return local s "empty"
end

foreach f in gsum ivr_mata es_gt es_agg pctile_lin es_cs es_q es_sd {
    cap mata: mata drop `f'()
}
mata:
real matrix gsum(real colvector g, real matrix A)
{
    return(panelsum(A, panelsetup(g, 1)))
}

void ivr_mata(string scalar vy, string scalar vx, string scalar vz, string scalar vg, real scalar K)
{
    real colvector y, x, g, pi, rho, ex, ey, xh, u, su
    real matrix Z, ZZi, sx, sy, Vpi, Vrho
    real scalar n, m, G, cc1, cc2, F, b, se, j, a, c, Vyy, Vxx, Vxy, k, A, B, C, disc, r1, r2
    y = st_data(., vy); x = st_data(., vx); Z = st_data(., tokens(vz)); g = st_data(., vg)
    n = rows(y); m = cols(Z); G = max(g)
    ZZi = invsym(Z'Z)
    pi = ZZi * Z'x;  ex = x - Z*pi;  sx = gsum(g, Z:*ex)
    rho = ZZi * Z'y; ey = y - Z*rho; sy = gsum(g, Z:*ey)
    cc1 = G/(G-1) * (n-1)/(n-K-m)
    Vpi = cc1 * ZZi * (sx'sx) * ZZi
    Vrho = cc1 * ZZi * (sy'sy) * ZZi
    F = (pi' * invsym(Vpi) * pi) / m
    xh = Z*pi
    b = (xh'y) / (xh'x)
    u = y - b*x
    su = gsum(g, xh:*u)
    cc2 = G/(G-1) * (n-1)/(n-K-1)
    se = sqrt(cc2 * sum(su:^2)) / abs(xh'x)
    st_local("b", strofreal(b, "%21.0g")); st_local("se", strofreal(se, "%21.0g"))
    st_local("F", strofreal(F, "%21.0g")); st_local("N", strofreal(n)); st_local("G", strofreal(G))
    for (j = 1; j <= m; j++) {
        st_local("fs" + strofreal(j), strofreal(pi[j], "%21.0g"))
        st_local("fs_se" + strofreal(j), strofreal(sqrt(Vpi[j,j]), "%21.0g"))
        st_local("rf" + strofreal(j), strofreal(rho[j], "%21.0g"))
        st_local("rf_se" + strofreal(j), strofreal(sqrt(Vrho[j,j]), "%21.0g"))
    }
    if (m == 1) {
        a = rho[1]; c = pi[1]
        Vyy = cc1 * ZZi[1,1]^2 * sum(sy:^2)
        Vxx = cc1 * ZZi[1,1]^2 * sum(sx:^2)
        Vxy = cc1 * ZZi[1,1]^2 * sum(sy:*sx)
        k = invttail(G-1, 0.025)^2
        A = c*c - k*Vxx; B = -2*(a*c - k*Vxy); C = a*a - k*Vyy
        disc = B*B - 4*A*C
        if (A > 0 & disc >= 0) {
            r1 = (-B - sqrt(disc)) / (2*A); r2 = (-B + sqrt(disc)) / (2*A)
            st_local("ar_type", "bounded")
        }
        else if (A > 0) {
            r1 = .; r2 = .; st_local("ar_type", "empty")
        }
        else if (disc <= 0) {
            r1 = .; r2 = .; st_local("ar_type", "unbounded")
        }
        else {
            r1 = (-B - sqrt(disc)) / (2*A); r2 = (-B + sqrt(disc)) / (2*A)
            st_local("ar_type", "rays")
        }
        st_local("ar_lo", strofreal(min((r1, r2)), "%21.0g"))
        st_local("ar_hi", strofreal(max((r1, r2)), "%21.0g"))
    }
}

/* ---------------------------------------------------------------- event study
   Y: states x waves (missing where a state was not surveyed); G: adoption wave (missing = never).
   Returns rows (g, t, e, att, n_states). Base wave is g-1; comparisons are states with
   G > max(t, g-1), the cohort itself excluded. */
real matrix es_gt(real matrix Y, real colvector G)
{
    real matrix out
    real colvector gs, tr, ctrl, dt, dc
    real scalar i, g, b, t
    out = J(0, 5, .)
    gs = uniqrows(select(G, G :< .))
    for (i = 1; i <= rows(gs); i++) {
        g = gs[i]; b = g - 1
        if (b < 1 | b > cols(Y)) continue
        tr = selectindex(G :== g)
        for (t = 1; t <= cols(Y); t++) {
            if (t == b) continue
            ctrl = selectindex((G :> max((t, b))) :& (G :!= g))
            if (rows(ctrl) == 0) continue
            dt = Y[tr, t] - Y[tr, b];     dt = select(dt, dt :< .)
            dc = Y[ctrl, t] - Y[ctrl, b]; dc = select(dc, dc :< .)
            if (rows(dt) > 0 & rows(dc) > 0) out = out \ (g, t, t - g, mean(dt) - mean(dc), rows(dt))
        }
    }
    return(out)
}

/* event times -12..3, then pre (-6..-2) and post (0..3) averages weighted by n_states */
real rowvector es_agg(real matrix a)
{
    real rowvector res
    real colvector s
    real scalar e, j
    res = J(1, 18, .)
    for (e = -12; e <= 3; e++) {
        j = e + 13
        s = selectindex(a[., 3] :== e)
        if (rows(s) > 0) res[j] = sum(a[s, 4] :* a[s, 5]) / sum(a[s, 5])
    }
    s = selectindex(a[., 3] :<= -2 :& a[., 3] :>= -6)
    if (rows(s) > 0) res[17] = sum(a[s, 4] :* a[s, 5]) / sum(a[s, 5])
    s = selectindex(a[., 3] :>= 0)
    if (rows(s) > 0) res[18] = sum(a[s, 4] :* a[s, 5]) / sum(a[s, 5])
    return(res)
}

real scalar pctile_lin(real colvector x, real scalar q)
{
    real colvector s
    real scalar h, lo
    s = sort(select(x, x :< .), 1)
    if (rows(s) == 0) return(.)
    h = q * (rows(s) - 1) + 1
    lo = floor(h)
    if (lo >= rows(s)) return(s[rows(s)])
    return(s[lo] + (h - lo) * (s[lo + 1] - s[lo]))
}

/* data in memory: one row per state, variables y1..y13 (waves 1999..2023) and g */
void es_cs(real scalar B, real scalar seed)
{
    real matrix Y, D, Yb
    real colvector G, Gb, idx
    real rowvector pt
    real scalar S, r
    Y = st_data(., "y1-y13"); G = st_data(., "g"); S = rows(Y)
    pt = es_agg(es_gt(Y, G))
    rseed(seed)
    D = J(0, 18, .)
    for (r = 1; r <= B; r++) {
        idx = ceil(runiform(S, 1) * S)
        Yb = Y[idx, .]; Gb = G[idx]
        if (sum(Gb :< .) == 0 | sum(Gb :< .) == S) continue
        D = D \ es_agg(es_gt(Yb, Gb))
    }
    st_matrix("es_est", pt)
    st_matrix("es_lo", es_q(D, 0.025))
    st_matrix("es_hi", es_q(D, 0.975))
    st_matrix("es_se", es_sd(D))
}

real rowvector es_q(real matrix D, real scalar q)
{
    real rowvector out
    real scalar j
    out = J(1, cols(D), .)
    for (j = 1; j <= cols(D); j++) out[j] = pctile_lin(D[., j], q)
    return(out)
}

real rowvector es_sd(real matrix D)
{
    real rowvector out
    real colvector x
    real scalar j
    out = J(1, cols(D), .)
    for (j = 1; j <= cols(D); j++) {
        x = select(D[., j], D[., j] :< .)
        if (rows(x) > 1) out[j] = sqrt(variance(x))
    }
    return(out)
}
end
