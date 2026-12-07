#![allow(non_snake_case)]
#![allow(clippy::too_many_arguments)]
use std::slice;
use std::sync::atomic::{AtomicUsize, Ordering};

fn get_rust_threads(n_work: usize) -> usize {
    let env_t = std::env::var("CEGIS_RUST_THREADS")
        .ok()
        .and_then(|s| s.trim().parse::<usize>().ok())
        .filter(|&n| n > 0);
    let base = env_t.unwrap_or_else(|| {
        std::thread::available_parallelism().map(|n| n.get()).unwrap_or(4)
    });
    base.min(n_work).max(1)
}

// =============================================================================
// 1. ARITMÉTICA DE INTERVALOS IEEE-754 SIN LIBM (REDONDEO EXTERIOR + SQRT)
// =============================================================================

#[inline(always)]
fn dn(mut x: f64, n: u32) -> f64 {
    for _ in 0..n {
        x = x.next_down();
    }
    x
}

#[inline(always)]
fn up(mut x: f64, n: u32) -> f64 {
    for _ in 0..n {
        x = x.next_up();
    }
    x
}

#[derive(Clone, Copy, Debug)]
pub struct Iv {
    pub lo: f64,
    pub hi: f64,
}

impl Iv {
    #[inline(always)]
    pub fn pt(x: f64) -> Self {
        Self { lo: x, hi: x }
    }
    #[inline(always)]
    pub fn raw(lo: f64, hi: f64) -> Self {
        Self { lo, hi }
    }
    #[inline(always)]
    pub fn add(self, o: Self) -> Self {
        Self {
            lo: (self.lo + o.lo).next_down(),
            hi: (self.hi + o.hi).next_up(),
        }
    }
    #[inline(always)]
    pub fn sub(self, o: Self) -> Self {
        Self {
            lo: (self.lo - o.hi).next_down(),
            hi: (self.hi - o.lo).next_up(),
        }
    }
    #[inline(always)]
    pub fn sub_pt(a: f64, b: f64) -> Self {
        Self {
            lo: (a - b).next_down(),
            hi: (a - b).next_up(),
        }
    }
    #[inline(always)]
    pub fn scale_pt(self, s: f64) -> Self {
        if s >= 0.0 {
            Self {
                lo: (self.lo * s).next_down(),
                hi: (self.hi * s).next_up(),
            }
        } else {
            Self {
                lo: (self.hi * s).next_down(),
                hi: (self.lo * s).next_up(),
            }
        }
    }
    #[inline(always)]
    pub fn mul(self, o: Self) -> Self {
        let p1 = self.lo * o.lo;
        let p2 = self.lo * o.hi;
        let p3 = self.hi * o.lo;
        let p4 = self.hi * o.hi;
        Self {
            lo: p1.min(p2).min(p3.min(p4)).next_down(),
            hi: p1.max(p2).max(p3.max(p4)).next_up(),
        }
    }
    #[inline(always)]
    pub fn div(self, o: Self) -> Self {
        let p1 = self.lo / o.lo;
        let p2 = self.lo / o.hi;
        let p3 = self.hi / o.lo;
        let p4 = self.hi / o.hi;
        Self {
            lo: p1.min(p2).min(p3.min(p4)).next_down(),
            hi: p1.max(p2).max(p3.max(p4)).next_up(),
        }
    }
    #[inline(always)]
    pub fn sq(self) -> Self {
        if self.lo >= 0.0 {
            Self {
                lo: (self.lo * self.lo).next_down(),
                hi: (self.hi * self.hi).next_up(),
            }
        } else if self.hi <= 0.0 {
            Self {
                lo: (self.hi * self.hi).next_down(),
                hi: (self.lo * self.lo).next_up(),
            }
        } else {
            let m = (-self.lo).max(self.hi);
            Self {
                lo: 0.0,
                hi: (m * m).next_up(),
            }
        }
    }
    #[inline(always)]
    pub fn sqrt(self) -> Self {
        let mut lo = self.lo.max(0.0).sqrt();
        if lo > 0.0 {
            lo = dn(lo, 1);
            while lo > 0.0 && lo * lo > self.lo {
                lo = lo.next_down();
            }
        }
        let mut hi = self.hi.max(0.0).sqrt();
        hi = up(hi, 1);
        while hi * hi < self.hi {
            hi = hi.next_up();
        }
        Self { lo, hi }
    }
    #[inline(always)]
    pub fn ln(self) -> Self {
        if self.lo <= 0.0 {
            return Self::raw(f64::NEG_INFINITY, iv_ln_pt(self.hi).hi);
        }
        Self::raw(iv_ln_pt(self.lo).lo, iv_ln_pt(self.hi).hi)
    }
    #[inline(always)]
    pub fn neg(self) -> Self {
        Self {
            lo: -self.hi,
            hi: -self.lo,
        }
    }
    #[inline(always)]
    pub fn max_abs(self) -> f64 {
        self.lo.abs().max(self.hi.abs())
    }
}

/// Logaritmo natural sin libm (MR Lema 11, con reducción de mantisa a [sqrt(0.5), sqrt(2)]).
#[inline]
fn iv_ln_pt(x: f64) -> Iv {
    if x.is_nan() || x <= 0.0 {
        return Iv::raw(f64::NEG_INFINITY, f64::NEG_INFINITY);
    }
    if x == 1.0 {
        return Iv::pt(0.0);
    }
    const POW2_54: f64 = 18014398509481984.0;
    let mut xv = x;
    let mut k: i32 = 0;
    if xv < 2.2250738585072014e-308 {
        xv *= POW2_54;
        k -= 54;
    }
    let bits = xv.to_bits();
    let exp = ((bits >> 52) & 0x7ff) as i32 - 1023;
    k += exp;
    let mut mant = f64::from_bits((bits & 0x000f_ffff_ffff_ffff) | 0x3ff0_0000_0000_0000);
    if mant > 1.4142135623730951 {
        mant *= 0.5;
        k += 1;
    }
    if mant == 1.0 {
        const LN2_LO: f64 = 0.6931471805599452;
        const LN2_HI: f64 = 0.6931471805599454;
        return Iv::pt(k as f64).mul(Iv::raw(LN2_LO, LN2_HI));
    }

    let m_iv = Iv::pt(mant);
    let one = Iv::pt(1.0);
    let v = m_iv.sub(one).div(m_iv.add(one));
    let v2 = v.sq();
    let mut term = v;
    let mut sum = v;
    for j in 1..10usize {
        term = term.mul(v2);
        let denom = Iv::pt((2 * j + 1) as f64);
        sum = sum.add(term.div(denom));
    }
    let v21_abs = term.mul(v2).max_abs();
    let rem_den = Iv::pt(21.0).mul(one.sub(v2));
    let rem_hi = Iv::pt(2.0).mul(Iv::pt(v21_abs)).div(Iv::pt(rem_den.lo)).hi;
    let rem_iv = if mant >= 1.0 {
        Iv::raw(0.0, rem_hi)
    } else {
        Iv::raw(-rem_hi, 0.0)
    };
    let ln_m = Iv::pt(2.0).mul(sum).add(rem_iv);

    const LN2_LO: f64 = 0.6931471805599452;
    const LN2_HI: f64 = 0.6931471805599454;
    let ln2_iv = Iv::raw(LN2_LO, LN2_HI);
    Iv::pt(k as f64).mul(ln2_iv).add(ln_m)
}

/// Potencias diádicas exactas vía `sqrt` IEEE-754 (sin libm):
/// theta_num = 12 -> 3/2 (1.50), 10 -> 5/4 (1.25), 9 -> 9/8 (1.125).
#[inline]
fn iv_pow_dyadic(x: Iv, theta_num: u32) -> Iv {
    match theta_num {
        12 => x.mul(x.sqrt()),
        10 => x.mul(x.sqrt().sqrt()),
        9 => x.mul(x.sqrt().sqrt().sqrt()),
        4 => x.sqrt(),                 // 0.50  (theta - 1 para 1.50)
        2 => x.sqrt().sqrt(),          // 0.25  (theta - 1 para 1.25)
        1 => x.sqrt().sqrt().sqrt(),   // 0.125 (theta - 1 para 1.125)
        20 => x.sq().mul(x.sqrt()),    // 2.50  (theta + 1 para 1.50)
        18 => x.sq().mul(x.sqrt().sqrt()), // 2.25 (theta + 1 para 1.25)
        17 => x.sq().mul(x.sqrt().sqrt().sqrt()), // 2.125 (theta + 1 para 1.125)
        _ => panic!("Exponente diadico no soportado: {theta_num}/8"),
    }
}

#[no_mangle]
pub extern "C" fn rs2_test_iv_ln(x: f64, out_lo: *mut f64, out_hi: *mut f64) {
    let iv = iv_ln_pt(x);
    unsafe {
        if !out_lo.is_null() { *out_lo = iv.lo; }
        if !out_hi.is_null() { *out_hi = iv.hi; }
    }
}

#[no_mangle]
pub extern "C" fn rs2_test_iv_pow_dyadic(x_lo: f64, x_hi: f64, theta_num: u32, out_lo: *mut f64, out_hi: *mut f64) {
    let iv = iv_pow_dyadic(Iv::raw(x_lo, x_hi), theta_num);
    unsafe {
        if !out_lo.is_null() { *out_lo = iv.lo; }
        if !out_hi.is_null() { *out_hi = iv.hi; }
    }
}

// =============================================================================
// 2. SÍMPLICE DIÁDICO EXACTO `DyadicTri`, MALLA AFÍN EN (K, f) Y `Pwl1D`
// =============================================================================

#[derive(Clone, Copy, Debug)]
pub struct DyadicTri {
    pub u0: f64,
    pub v0: f64,
    pub h: f64,
    pub upper: bool,
}

impl DyadicTri {
    pub const ROOT: Self = Self { u0: 0.0, v0: 0.0, h: 1.0, upper: false };

    #[inline(always)]
    pub fn vertices(&self) -> [(f64, f64); 3] {
        let u1 = self.u0 + self.h;
        let v1 = self.v0 + self.h;
        if !self.upper {
            [(self.u0, self.v0), (u1, self.v0), (self.u0, v1)]
        } else {
            [(u1, self.v0), (u1, v1), (self.u0, v1)]
        }
    }

    #[inline(always)]
    pub fn ref_point(&self) -> (f64, f64) {
        let h2 = 0.5 * self.h;
        (self.u0 + h2, self.v0 + h2)
    }

    #[inline(always)]
    pub fn split4(&self) -> [DyadicTri; 4] {
        let h2 = 0.5 * self.h;
        if !self.upper {
            [
                DyadicTri { u0: self.u0,      v0: self.v0,      h: h2, upper: false },
                DyadicTri { u0: self.u0 + h2, v0: self.v0,      h: h2, upper: false },
                DyadicTri { u0: self.u0,      v0: self.v0 + h2, h: h2, upper: false },
                DyadicTri { u0: self.u0,      v0: self.v0,      h: h2, upper: true  },
            ]
        } else {
            [
                DyadicTri { u0: self.u0 + h2, v0: self.v0,      h: h2, upper: true  },
                DyadicTri { u0: self.u0 + h2, v0: self.v0 + h2, h: h2, upper: true  },
                DyadicTri { u0: self.u0,      v0: self.v0 + h2, h: h2, upper: true  },
                DyadicTri { u0: self.u0 + h2, v0: self.v0 + h2, h: h2, upper: false },
            ]
        }
    }
}

pub const TAG_M: u8 = 0;
pub const TAG_H: u8 = 1;
pub const TAG_BAD_EXIT: u8 = 2;

#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct AuditResult2D {
    pub passed: i32, // 1 = PASS, 0 = FAIL, -1 = INVARIANT_ERROR
    pub max_ub: f64,
    pub leaves: u64,
    pub worst_ce: [f64; 4],
}

#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct MultiCEResult {
    pub passed: i32, // 1 = PASS, 0 = FAIL, -1 = INVARIANT_ERROR
    pub n_ce: u32,
    pub max_ub: f64,
    pub leaves: u64,
    pub ces: [[f64; 4]; 512],
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RegimeParamsC {
    pub a_lo: f64, pub a_hi: f64,
    pub q_lo: f64, pub q_hi: f64,
    pub beta_lo: f64, pub beta_hi: f64,
    pub eta_lo: f64, pub eta_hi: f64,
    pub theta_num: u32,
    pub q_s_lo: f64, pub q_s_hi: f64,
    pub r0_lo: f64, pub r0_hi: f64,
    pub psi_lo: f64, pub psi_hi: f64,
    pub phi_lo: f64, pub phi_hi: f64,
    pub kappa0_lo: f64, pub kappa0_hi: f64,
    pub p_g_lo: f64, pub p_g_hi: f64,
    pub p_b_lo: f64, pub p_b_hi: f64,
}

#[derive(Clone, Copy)]
struct RegimeParams {
    a_tfp: Iv,
    q: Iv,
    beta: Iv,
    eta: Iv,
    theta_num: u32,
    q_s: Iv,
    r0: Iv,
    psi: Iv,
    phi: Iv,
    kappa0: Iv,
    p_trans: [Iv; 2],
}

impl From<&RegimeParamsC> for RegimeParams {
    fn from(c: &RegimeParamsC) -> Self {
        Self {
            a_tfp: Iv::raw(c.a_lo, c.a_hi),
            q: Iv::raw(c.q_lo, c.q_hi),
            beta: Iv::raw(c.beta_lo, c.beta_hi),
            eta: Iv::raw(c.eta_lo, c.eta_hi),
            theta_num: c.theta_num,
            q_s: Iv::raw(c.q_s_lo, c.q_s_hi),
            r0: Iv::raw(c.r0_lo, c.r0_hi),
            psi: Iv::raw(c.psi_lo, c.psi_hi),
            phi: Iv::raw(c.phi_lo, c.phi_hi),
            kappa0: Iv::raw(c.kappa0_lo, c.kappa0_hi),
            p_trans: [Iv::raw(c.p_g_lo, c.p_g_hi), Iv::raw(c.p_b_lo, c.p_b_hi)],
        }
    }
}

#[derive(Clone, Copy)]
struct TriEval {
    k0: f64, dk1: Iv, dk2: Iv,
    f0: f64, df1: Iv, df2: Iv,
    y0: f64, dy1: Iv, dy2: Iv,
}

impl TriEval {
    fn new(
        verts_k: &[f64], verts_f: &[f64], vals: &[f64],
        i0: usize, i1: usize, i2: usize,
    ) -> Self {
        let (k0, k1, k2) = (verts_k[i0], verts_k[i1], verts_k[i2]);
        let (f0, f1, f2) = (verts_f[i0], verts_f[i1], verts_f[i2]);
        let (y0, y1, y2) = (vals[i0], vals[i1], vals[i2]);
        Self {
            k0, dk1: Iv::sub_pt(k1, k0), dk2: Iv::sub_pt(k2, k0),
            f0, df1: Iv::sub_pt(f1, f0), df2: Iv::sub_pt(f2, f0),
            y0, dy1: Iv::sub_pt(y1, y0), dy2: Iv::sub_pt(y2, y0),
        }
    }
    #[inline(always)]
    fn eval_k(&self, u: f64, v: f64) -> Iv {
        Iv::pt(self.k0).add(self.dk1.scale_pt(u)).add(self.dk2.scale_pt(v))
    }
    #[inline(always)]
    fn eval_f(&self, u: f64, v: f64) -> Iv {
        Iv::pt(self.f0).add(self.df1.scale_pt(u)).add(self.df2.scale_pt(v))
    }
    #[inline(always)]
    fn eval_y(&self, u: f64, v: f64) -> Iv {
        Iv::pt(self.y0).add(self.dy1.scale_pt(u)).add(self.dy2.scale_pt(v))
    }
}

struct Pwl1D<'a> {
    knots_a: &'a [f64],
    vals_j: &'a [f64],
    slopes: Vec<Iv>,
    c_int: Vec<Iv>,
    phi_int_base: Vec<Iv>,
}

impl<'a> Pwl1D<'a> {
    fn new(knots_a: &'a [f64], vals_j: &'a [f64]) -> Option<Self> {
        if knots_a.len() < 2 || knots_a.len() != vals_j.len() {
            return None;
        }
        let n = knots_a.len() - 1;
        let mut slopes = Vec::with_capacity(n);
        for j in 0..n {
            if knots_a[j + 1] <= knots_a[j] {
                return None;
            }
            let dy = Iv::sub_pt(vals_j[j + 1], vals_j[j]);
            let da = Iv::sub_pt(knots_a[j + 1], knots_a[j]);
            let g = dy.div(da);
            if g.lo <= 0.0 || !g.lo.is_finite() || !g.hi.is_finite() {
                return None;
            }
            slopes.push(g);
        }
        Some(Self {
            knots_a,
            vals_j,
            slopes,
            c_int: Vec::new(),
            phi_int_base: Vec::new(),
        })
    }

    fn new_with_eta(knots_a: &'a [f64], vals_j: &'a [f64], eta: Iv) -> Option<Self> {
        let mut pwl = Self::new(knots_a, vals_j)?;
        let n = pwl.slopes.len();
        let mut c_int = Vec::with_capacity(n);
        let mut phi_int_base = Vec::with_capacity(n);
        let one = Iv::pt(1.0);
        for j in 0..n {
            let ci = eta.div(pwl.slopes[j]);
            let base = eta.mul(ci.ln().sub(one)).add(Iv::pt(vals_j[j]));
            c_int.push(ci);
            phi_int_base.push(base);
        }
        pwl.c_int = c_int;
        pwl.phi_int_base = phi_int_base;
        Some(pwl)
    }

    #[inline(always)]
    fn find_seg(&self, a: f64) -> usize {
        let n = self.knots_a.len() - 1;
        let idx = self.knots_a.partition_point(|&x| x <= a);
        if idx == 0 { 0 } else { (idx - 1).min(n - 1) }
    }

    #[inline]
    fn eval_pt(&self, a: f64) -> Iv {
        let j = self.find_seg(a);
        Iv::pt(self.vals_j[j]).add(self.slopes[j].mul(Iv::sub_pt(a, self.knots_a[j])))
    }

    fn lower_affine_envelope(&self, a_lo: f64, a_hi: f64) -> (Iv, Iv) {
        let j0 = self.find_seg(a_lo);
        let j1 = self.find_seg(a_hi);
        if j0 == j1 {
            return (self.eval_pt(a_lo), self.slopes[j0]);
        }
        let y_lo = self.eval_pt(a_lo);
        let y_hi = self.eval_pt(a_hi);
        let gamma_sec = y_hi.sub(y_lo).div(Iv::sub_pt(a_hi, a_lo));
        let mut max_drop = 0.0_f64;
        for k in (j0 + 1)..=j1 {
            let ak = self.knots_a[k];
            let sec_k = y_lo.add(gamma_sec.mul(Iv::sub_pt(ak, a_lo)));
            let drop = (sec_k.hi - self.vals_j[k]).next_up();
            if drop > max_drop {
                max_drop = drop;
            }
        }
        let c_under = Iv::raw((y_lo.lo - max_drop).next_down(), y_lo.hi);
        (c_under, gamma_sec)
    }
}

// =============================================================================
// 3. PRIMITIVAS DEL MODELO (LEMA 1, PRODUCCIÓN DIÁDICA, PHI_J)
// =============================================================================

fn check_lemma1_iv(p: &RegimeParams) -> bool {
    if p.phi.lo < 0.0 || p.r0.lo <= 1.0 || p.psi.lo < 0.0 || p.q_s.lo <= 0.0 || p.q_s.hi >= 1.0 {
        return false;
    }
    if (p.beta.mul(Iv::pt(1.0).div(p.q_s))).hi >= 1.0 {
        return false;
    }
    if p.psi.hi > 0.0 {
        let ratio = p.r0.div(p.psi);
        if p.phi.hi >= ratio.sqrt().lo {
            return false;
        }
    }
    let phi_sq_lo = p.phi.sq().lo;
    let denom_lo = (Iv::pt(p.r0.lo).add(Iv::pt(p.psi.lo * phi_sq_lo))).lo;
    if denom_lo <= 0.0 {
        return false;
    }
    let phi_cu_hi = (p.phi.mul(p.phi).mul(p.phi)).hi;
    let h_hi = (Iv::pt(2.0 * p.psi.hi * phi_cu_hi).div(Iv::pt(denom_lo).sq())).hi;
    if h_hi >= 1.0 {
        return false;
    }
    // Precisión obligatoria F2: 1 - phi/(R0 + psi*phi^2) > 0
    let edge_slope_lo = (Iv::pt(1.0).sub(Iv::pt(p.phi.hi).div(Iv::pt(denom_lo)))).lo;
    edge_slope_lo > 0.0
}

#[inline]
fn eval_a_iv(k: Iv, f: Iv, f_sign: i8, p: &RegimeParams) -> Iv {
    if f_sign > 0 {
        k.add(p.q_s.mul(f))
    } else {
        let d = Iv::raw((-f.hi).max(0.0), (-f.lo).max(0.0));
        let denom_k = k.add(p.kappa0);
        let x = d.div(denom_k);
        let s = p.r0.add(p.psi.mul(x.sq()));
        k.sub(d.div(s))
    }
}

/// Derivadas parciales exactas (da/dK', da/df') con acotación x.hi <= phi.hi (precisión F2).
#[inline]
fn derivs_a_iv(k: Iv, f: Iv, f_sign: i8, p: &RegimeParams) -> (Iv, Iv) {
    if f_sign > 0 {
        (Iv::pt(1.0), p.q_s)
    } else {
        let d = Iv::raw((-f.hi).max(0.0), (-f.lo).max(0.0));
        let mut x = d.div(k.add(p.kappa0));
        x.lo = x.lo.max(0.0);
        x.hi = x.hi.min(p.phi.hi).max(x.lo);
        let x_lo = Iv::pt(x.lo);
        let x_hi = Iv::pt(x.hi);

        let d_lo = p.r0.add(p.psi.mul(x_lo.sq())).sq();
        let d_hi = p.r0.add(p.psi.mul(x_hi.sq())).sq();
        let h_lo = Iv::pt(2.0).mul(p.psi).mul(x_lo).mul(x_lo).mul(x_lo).div(d_lo);
        let h_hi = Iv::pt(2.0).mul(p.psi).mul(x_hi).mul(x_hi).mul(x_hi).div(d_hi);
        let da_dk = Iv::raw((1.0 - h_hi.hi).next_down(), (1.0 - h_lo.lo).next_up());

        let g_lo_x = p.r0.sub(p.psi.mul(x_lo.sq())).div(d_lo);
        let g_hi_x = p.r0.sub(p.psi.mul(x_hi.sq())).div(d_hi);
        let da_df = Iv::raw(g_hi_x.lo, g_lo_x.hi);
        (da_dk, da_df)
    }
}

#[inline]
fn eval_prod_iv(k: Iv, l: Iv, p: &RegimeParams) -> Iv {
    if l.hi <= 0.0 || k.hi <= 0.0 {
        return Iv::pt(0.0);
    }
    let lo = if l.lo <= 0.0 || k.lo <= 0.0 {
        0.0
    } else {
        let inv_k = Iv::pt(1.0).div(Iv::pt(k.lo));
        let inv_l = Iv::pt(1.0).div(Iv::pt(l.lo));
        let h_lo = Iv::pt(2.0).div(inv_k.add(inv_l)).lo;
        p.a_tfp.mul(iv_pow_dyadic(Iv::pt(h_lo), p.theta_num)).lo
    };
    let inv_kh = Iv::pt(1.0).div(Iv::pt(k.hi));
    let inv_lh = Iv::pt(1.0).div(Iv::pt(l.hi));
    let h_hi = Iv::pt(2.0).div(inv_kh.add(inv_lh)).hi;
    let hi = p.a_tfp.mul(iv_pow_dyadic(Iv::pt(h_hi), p.theta_num)).hi;
    Iv::raw(lo, hi)
}

#[inline]
fn derivs_prod_iv(k: Iv, l: Iv, p: &RegimeParams) -> (Iv, Iv) {
    let theta_iv = Iv::pt((p.theta_num as f64) / 8.0);
    let c = theta_iv.mul(p.a_tfp).mul(iv_pow_dyadic(Iv::pt(2.0), p.theta_num));
    let th_m1 = p.theta_num - 8;
    let th_p1 = p.theta_num + 8;

    let ratio_l = if l.lo <= 0.0 {
        Iv::raw(0.0, Iv::pt(1.0).div(Iv::pt(1.0).add(k.div(Iv::pt(l.hi)))).hi)
    } else {
        Iv::pt(1.0).div(Iv::pt(1.0).add(k.div(l)))
    };
    let ratio_k = Iv::pt(1.0).div(Iv::pt(1.0).add(l.div(k)));

    let df_dk = c.mul(iv_pow_dyadic(k, th_m1)).mul(iv_pow_dyadic(ratio_l, th_p1));
    let df_dl = if l.lo <= 0.0 {
        let hi = c.mul(iv_pow_dyadic(Iv::pt(l.hi), th_m1)).mul(iv_pow_dyadic(ratio_k, th_p1)).hi;
        Iv::raw(0.0, hi)
    } else {
        c.mul(iv_pow_dyadic(l, th_m1)).mul(iv_pow_dyadic(ratio_k, th_p1))
    };
    (df_dk, df_dl)
}

fn phi_j_scalar(
    r: f64, aj: f64, aj1: f64, yj: f64, yj1: f64, g: Iv, eta: Iv, c_int: Iv, phi_int_base: Iv,
) -> (Iv, Iv, f64) {
    let a_star = Iv::pt(r).sub(c_int);
    let a_mid = (0.5 * (a_star.lo + a_star.hi)).clamp(aj, aj1);
    let mut v_lo = f64::INFINITY;
    let mut v_hi = f64::NEG_INFINITY;
    let mut d_lo = f64::INFINITY;
    let mut d_hi = f64::NEG_INFINITY;

    if a_star.lo <= aj {
        let c = Iv::sub_pt(r, aj);
        let v = eta.mul(c.ln()).add(Iv::pt(yj));
        let d = eta.div(c);
        v_lo = v_lo.min(v.lo); v_hi = v_hi.max(v.hi);
        d_lo = d_lo.min(d.lo); d_hi = d_hi.max(d.hi);
    }
    if a_star.hi >= aj1 && r > aj1 {
        let c = Iv::sub_pt(r, aj1);
        let v = eta.mul(c.ln()).add(Iv::pt(yj1));
        let d = eta.div(c);
        v_lo = v_lo.min(v.lo); v_hi = v_hi.max(v.hi);
        d_lo = d_lo.min(d.lo); d_hi = d_hi.max(d.hi);
    }
    if a_star.hi > aj && a_star.lo < aj1 {
        let val = phi_int_base.add(g.mul(Iv::pt(r - aj)));
        v_lo = v_lo.min(val.lo); v_hi = v_hi.max(val.hi);
        d_lo = d_lo.min(g.lo); d_hi = d_hi.max(g.hi);
    }
    (Iv::raw(v_lo, v_hi), Iv::raw(d_lo, d_hi), a_mid)
}

fn phi_j_and_deriv(r: Iv, j: usize, j_pwl: &Pwl1D, eta: Iv) -> (Iv, Iv, f64) {
    let aj = j_pwl.knots_a[j];
    let aj1 = j_pwl.knots_a[j + 1];
    let yj = j_pwl.vals_j[j];
    let yj1 = j_pwl.vals_j[j + 1];
    let g = j_pwl.slopes[j];

    let c_int = j_pwl.c_int[j];
    let phi_int_base = j_pwl.phi_int_base[j];
    let a_star = r.sub(c_int);

    if a_star.hi <= aj {
        let c = r.sub(Iv::pt(aj));
        let val = eta.mul(c.ln()).add(Iv::pt(yj));
        let der = eta.div(c);
        return (val, der, aj);
    }
    if a_star.lo >= aj1 {
        let c = r.sub(Iv::pt(aj1));
        let val = eta.mul(c.ln()).add(Iv::pt(yj1));
        let der = eta.div(c);
        return (val, der, aj1);
    }
    if a_star.lo >= aj && a_star.hi <= aj1 {
        let val = phi_int_base.add(g.mul(r.sub(Iv::pt(aj))));
        return (val, g, 0.5 * (a_star.lo + a_star.hi));
    }

    let (v_lo, d_hi, _) = phi_j_scalar(r.lo, aj, aj1, yj, yj1, g, eta, c_int, phi_int_base);
    let (v_hi, d_lo, a_ce) = phi_j_scalar(r.hi, aj, aj1, yj, yj1, g, eta, c_int, phi_int_base);
    (Iv::raw(v_lo.lo, v_hi.hi), Iv::raw(d_lo.lo, d_hi.hi), a_ce)
}

fn compute_l_cutoff_from_bounds(r_max: f64, lhs_min: f64, j_pwl: &Pwl1D, p: &RegimeParams) -> Option<f64> {
    if r_max <= j_pwl.knots_a[0] {
        return Some(0.99);
    }
    let mut phi_max_hi = f64::NEG_INFINITY;
    for j in 0..j_pwl.slopes.len() {
        if r_max <= j_pwl.knots_a[j] { break; }
        let (v, _, _) = phi_j_and_deriv(Iv::pt(r_max), j, j_pwl, p.eta);
        phi_max_hi = phi_max_hi.max(v.hi);
    }
    let one_m_eta = Iv::pt(1.0).sub(p.eta);
    let certifies = |l_val: f64| -> bool {
        let one_m_l_hi = Iv::sub_pt(1.0, l_val).hi;
        if one_m_l_hi <= 0.0 {
            return false;
        }
        let leis = one_m_eta.mul(Iv::pt(iv_ln_pt(one_m_l_hi).hi)).hi;
        (phi_max_hi + leis).next_up() <= lhs_min
    };
    if certifies(0.999) {
        return Some(0.999);
    }
    if certifies(0.999999) {
        let mut lo = 0.90_f64;
        let mut hi = 0.999999_f64;
        for _ in 0..32 {
            let mid = 0.5 * (lo + hi);
            if certifies(mid) {
                hi = mid;
            } else {
                lo = mid;
            }
        }
        let clamped = hi.max(0.92);
        if certifies(clamped) {
            return Some(clamped);
        }
        if certifies(hi) {
            return Some(hi);
        }
    }
    for &eps in &[1e-6_f64, 1e-8, 1e-10, 1e-12, 1e-14, 1e-15] {
        let cand = 1.0 - eps;
        if certifies(cand) {
            return Some(cand);
        }
    }
    None
}

fn compute_l_cutoff(te: &TriEval, j_pwl: &Pwl1D, p: &RegimeParams) -> Option<f64> {
    let mut k_hi = f64::NEG_INFINITY;
    let mut f_hi = f64::NEG_INFINITY;
    let mut lhs_min = f64::INFINITY;
    for &(u, v) in &DyadicTri::ROOT.vertices() {
        k_hi = k_hi.max(te.eval_k(u, v).hi);
        f_hi = f_hi.max(te.eval_f(u, v).hi);
        lhs_min = lhs_min.min(te.eval_y(u, v).lo);
    }
    let r_max = p.q.mul(Iv::pt(k_hi)).add(Iv::pt(f_hi)).add(eval_prod_iv(Iv::pt(k_hi), Iv::pt(1.0), p)).hi;
    compute_l_cutoff_from_bounds(r_max, lhs_min, j_pwl, p)
}

// =============================================================================
// 4. VERIFICADORES EXPORTADOS (STAGE 1 2D, STAGE 2 3D, COLAS 1D, AUTARQUÍA)
// =============================================================================

#[derive(Clone, Copy)]
struct TriAuditOut {
    code: i32, // 1=PASS, 0=FAIL, -1=INV_ERR
    max_ub: f64,
    leaves: u64,
    ce: [f64; 4],
}

fn verify_stage1_tri(
    t_idx: usize,
    verts_k: &[f64],
    verts_f: &[f64],
    f_g: &[f64],
    f_b: &[f64],
    tris: &[u32],
    tri_fsign: &[i8],
    a_knots: &[f64],
    j_pwl: &Pwl1D,
    p: &RegimeParams,
    min_h: f64,
    max_leaves_tri: u64,
    stack: &mut Vec<DyadicTri>,
) -> TriAuditOut {
    let i0 = tris[3 * t_idx] as usize;
    let i1 = tris[3 * t_idx + 1] as usize;
    let i2 = tris[3 * t_idx + 2] as usize;
    let f_sign = tri_fsign[t_idx];

    let te_g = TriEval::new(verts_k, verts_f, f_g, i0, i1, i2);
    let te_b = TriEval::new(verts_k, verts_f, f_b, i0, i1, i2);

    let w_g = p.beta.mul(p.p_trans[0]);
    let w_b = p.beta.mul(p.p_trans[1]);
    let l0 = w_g.mul(Iv::pt(te_g.y0)).add(w_b.mul(Iv::pt(te_b.y0)));
    let l_du = w_g.mul(te_g.dy1).add(w_b.mul(te_b.dy1));
    let l_dv = w_g.mul(te_g.dy2).add(w_b.mul(te_b.dy2));

    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    stack.clear();
    stack.push(DyadicTri::ROOT);

    while let Some(dt) = stack.pop() {
        leaves += 1;
        let verts = dt.vertices();

        let (mut k_lo, mut k_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut f_lo, mut f_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let mut lhs_hi = f64::NEG_INFINITY;
        for &(u, v) in &verts {
            let kv = te_g.eval_k(u, v);
            let fv = te_g.eval_f(u, v);
            let lv = l0.add(l_du.scale_pt(u)).add(l_dv.scale_pt(v));
            k_lo = k_lo.min(kv.lo); k_hi = k_hi.max(kv.hi);
            f_lo = f_lo.min(fv.lo); f_hi = f_hi.max(fv.hi);
            lhs_hi = lhs_hi.max(lv.hi);
        }

        // Poda y recorte corregido por restricción de colateral f' >= -phi * (K' + kappa0)
        let mut f_eff_lo = f_lo;
        if f_sign < 0 {
            let f_min_at_khi = (p.phi.neg().mul(Iv::pt(k_hi).add(p.kappa0))).lo;
            if f_hi < f_min_at_khi {
                continue; // Toda la caja viola el límite de deuda: PRUNED
            }
            let f_min_at_klo = (p.phi.neg().mul(Iv::pt(k_lo).add(p.kappa0))).lo;
            if f_eff_lo < f_min_at_klo {
                f_eff_lo = f_min_at_klo;
            }
        }

        let a_lo = eval_a_iv(Iv::pt(k_lo), Iv::pt(f_eff_lo), f_sign, p).lo;
        let a_hi = eval_a_iv(Iv::pt(k_hi), Iv::pt(f_hi), f_sign, p).hi;
        if a_lo < a_knots[0] || a_hi > a_knots[a_knots.len() - 1] {
            return TriAuditOut {
                code: -1, max_ub: f64::NAN, leaves,
                ce: [0.5 * (k_lo + k_hi), 0.5 * (f_lo + f_hi), a_lo, a_hi],
            };
        }

        let j_lo = j_pwl.eval_pt(a_lo).lo;
        let ub_direct = (lhs_hi - j_lo).next_up();
        if ub_direct <= 0.0 {
            max_ub = max_ub.max(ub_direct);
            continue;
        }

        let (um, vm) = dt.ref_point();
        let km = te_g.eval_k(um, vm);
        let fm = te_g.eval_f(um, vm);
        let midpoint_feasible = if f_sign < 0 {
            let f_req = (p.phi.neg().mul(km.add(p.kappa0))).hi;
            fm.lo >= f_req
        } else {
            true
        };

        let mut ub = ub_direct;
        if midpoint_feasible {
            let lhs_m = l0.add(l_du.scale_pt(um)).add(l_dv.scale_pt(vm));
            let a_m = eval_a_iv(km, fm, f_sign, p);
            // Corte temprano por violación certificada en punto medio
            let j_m_exact_hi = j_pwl.eval_pt(a_m.hi).hi;
            if lhs_m.lo - j_m_exact_hi > 0.0 {
                let ub_cert = (lhs_m.hi - j_pwl.eval_pt(a_m.lo).lo).next_up();
                return TriAuditOut {
                    code: 0, max_ub: ub_cert.max(1e-12), leaves,
                    ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), 0.0, 0.0],
                };
            }

            let (c_under, gamma_under) = j_pwl.lower_affine_envelope(a_lo, a_hi);
            let r_mid = lhs_m.sub(c_under.add(gamma_under.mul(a_m.sub(Iv::pt(a_lo)))));

            let k_box = Iv::raw(k_lo, k_hi);
            let f_box = Iv::raw(f_eff_lo, f_hi);
            let (da_dk, da_df) = derivs_a_iv(k_box, f_box, f_sign, p);
            let da_du = da_dk.mul(te_g.dk1).add(da_df.mul(te_g.df1));
            let da_dv = da_dk.mul(te_g.dk2).add(da_df.mul(te_g.df2));

            let gu = l_du.sub(gamma_under.mul(da_du));
            let gv = l_dv.sub(gamma_under.mul(da_dv));

            let mut dev_hi = f64::NEG_INFINITY;
            for &(u, v) in &verts {
                let d = gu.scale_pt(u - um).add(gv.scale_pt(v - vm));
                dev_hi = dev_hi.max(d.hi);
            }
            let ub_cent = (r_mid.hi + dev_hi).next_up();
            ub = ub_direct.min(ub_cent);
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
        }

        if dt.h <= min_h || leaves >= max_leaves_tri {
            return TriAuditOut {
                code: 0, max_ub: ub, leaves,
                ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), 0.0, 0.0],
            };
        }

        for child in dt.split4() {
            stack.push(child);
        }
    }

    TriAuditOut { code: 1, max_ub, leaves, ce: [0.0; 4] }
}

#[no_mangle]
pub extern "C" fn rs2_verify_stage1_2d(
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    f_g_ptr: *const f64,
    f_b_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    tri_fsign_ptr: *const i8,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    params_ptr: *const RegimeParamsC,
    target_tag_mask: u8,
    min_h: f64,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    if !check_lemma1_iv(&p) {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let f_g = unsafe { slice::from_raw_parts(f_g_ptr, n_verts) };
    let f_b = unsafe { slice::from_raw_parts(f_b_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };
    let tri_fsign = unsafe { slice::from_raw_parts(tri_fsign_ptr, n_tris) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let mut stack: Vec<DyadicTri> = Vec::with_capacity(256);
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    for t_idx in 0..n_tris {
        if (target_tag_mask & (1u8 << tri_tag[t_idx])) == 0 {
            continue;
        }
        let rem = max_leaves.saturating_sub(leaves).max(1);
        let res = verify_stage1_tri(
            t_idx, verts_k, verts_f, f_g, f_b, tris, tri_fsign,
            a_knots, &j_pwl, &p, min_h, rem, &mut stack,
        );
        leaves += res.leaves;
        if res.code != 1 {
            return AuditResult2D { passed: res.code, max_ub: res.max_ub, leaves, worst_ce: res.ce };
        }
        max_ub = max_ub.max(res.max_ub);
    }

    AuditResult2D { passed: 1, max_ub, leaves, worst_ce: [0.0; 4] }
}

#[no_mangle]
pub extern "C" fn rs2_verify_stage1_2d_multi(
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    f_g_ptr: *const f64,
    f_b_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    tri_fsign_ptr: *const i8,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    params_ptr: *const RegimeParamsC,
    target_tag_mask: u8,
    min_h: f64,
    max_leaves_per_tri: u64,
) -> MultiCEResult {
    let mut out = MultiCEResult { passed: 1, n_ce: 0, max_ub: f64::NEG_INFINITY, leaves: 0, ces: [[0.0; 4]; 512] };
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    if !check_lemma1_iv(&p) {
        out.passed = -1;
        out.max_ub = f64::NAN;
        return out;
    }
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let f_g = unsafe { slice::from_raw_parts(f_g_ptr, n_verts) };
    let f_b = unsafe { slice::from_raw_parts(f_b_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };
    let tri_fsign = unsafe { slice::from_raw_parts(tri_fsign_ptr, n_tris) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => {
            out.passed = -1;
            out.max_ub = f64::NAN;
            return out;
        }
    };

    let active: Vec<usize> = (0..n_tris).filter(|&i| (target_tag_mask & (1u8 << tri_tag[i])) != 0).collect();
    if active.is_empty() {
        return out;
    }

    let n_threads = get_rust_threads(active.len());
    let next_idx = AtomicUsize::new(0);

    let partial: Vec<(u64, f64, bool, Vec<(f64, usize, [f64; 4])>)> = std::thread::scope(|s| {
        let mut handles = Vec::with_capacity(n_threads);
        for _ in 0..n_threads {
            let p_ref = &p;
            let jp_ref = &j_pwl;
            let active_ref = &active;
            let next_ref = &next_idx;
            handles.push(s.spawn(move || {
                let mut stack: Vec<DyadicTri> = Vec::with_capacity(256);
                let mut loc_leaves = 0u64;
                let mut loc_max_ub = f64::NEG_INFINITY;
                let mut loc_err = false;
                let mut loc_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
                loop {
                    let pos = next_ref.fetch_add(1, Ordering::Relaxed);
                    if pos >= active_ref.len() {
                        break;
                    }
                    let t_idx = active_ref[pos];
                    let res = verify_stage1_tri(
                        t_idx, verts_k, verts_f, f_g, f_b, tris, tri_fsign,
                        a_knots, jp_ref, p_ref, min_h, max_leaves_per_tri, &mut stack,
                    );
                    loc_leaves += res.leaves;
                    if res.code == -1 {
                        loc_err = true;
                        loc_ces.push((f64::INFINITY, t_idx, res.ce));
                        break;
                    } else if res.code == 0 {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                        loc_ces.push((res.max_ub, t_idx, res.ce));
                    } else {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                    }
                }
                (loc_leaves, loc_max_ub, loc_err, loc_ces)
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap()).collect()
    });

    let mut all_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
    for (ll, lm, le, lc) in partial {
        out.leaves += ll;
        out.max_ub = out.max_ub.max(lm);
        if le {
            out.passed = -1;
            out.max_ub = f64::NAN;
        }
        all_ces.extend(lc);
    }

    if out.passed == -1 {
        all_ces.sort_by(|a, b| a.1.cmp(&b.1));
        if let Some((_, _, ce)) = all_ces.first() {
            out.ces[0] = *ce;
            out.n_ce = 1;
        }
        return out;
    }

    if !all_ces.is_empty() {
        out.passed = 0;
        all_ces.sort_by(|a, b| {
            b.0.partial_cmp(&a.0)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.1.cmp(&b.1))
        });
        let take = all_ces.len().min(512);
        out.n_ce = take as u32;
        for (idx, (_, _, ce)) in all_ces.into_iter().take(take).enumerate() {
            out.ces[idx] = ce;
        }
    }

    out
}

#[derive(Clone, Copy)]
struct Node3D {
    dt: DyadicTri,
    l_lo: f64,
    l_hi: f64,
    active_segs: u128,
}

fn verify_stage2_tri(
    t_idx: usize,
    verts_k: &[f64],
    verts_f: &[f64],
    lhs_vals: &[f64],
    tris: &[u32],
    j_pwl: &Pwl1D,
    p: &RegimeParams,
    min_h: f64,
    min_dl: f64,
    max_leaves_tri: u64,
    prune_coll: bool,
    phi_state_max: f64,
    f_state_floor: f64,
    k_ss_buf: f64,
    phi_low_buf: f64,
    stack: &mut Vec<Node3D>,
) -> TriAuditOut {
    let n_seg = j_pwl.slopes.len();
    if n_seg > 128 {
        return TriAuditOut { code: -1, max_ub: f64::NAN, leaves: 0, ce: [0.0; 4] };
    }
    let one_m_eta = Iv::pt(1.0).sub(p.eta);

    let i0 = tris[3 * t_idx] as usize;
    let i1 = tris[3 * t_idx + 1] as usize;
    let i2 = tris[3 * t_idx + 2] as usize;
    let tri_k_hi = verts_k[i0].max(verts_k[i1]).max(verts_k[i2]);
    let eff_phi_state = if k_ss_buf > 0.0 && tri_k_hi <= k_ss_buf + 1e-12 {
        phi_low_buf
    } else {
        phi_state_max
    };

    let te = TriEval::new(verts_k, verts_f, lhs_vals, i0, i1, i2);
    let l_cut_opt = compute_l_cutoff(&te, j_pwl, p);
    let l_cut = l_cut_opt.unwrap_or(1.0 - 1e-15);
    let init_mask: u128 = if n_seg == 128 { u128::MAX } else { (1u128 << n_seg) - 1 };

    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    stack.clear();
    stack.push(Node3D { dt: DyadicTri::ROOT, l_lo: 0.0, l_hi: l_cut, active_segs: init_mask });

    while let Some(node) = stack.pop() {
        leaves += 1;
        let verts = node.dt.vertices();

        let (mut k_lo, mut k_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut f_lo, mut f_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let mut lhs_min = f64::INFINITY;
        for &(u, v) in &verts {
            let kv = te.eval_k(u, v);
            let fv = te.eval_f(u, v);
            let yv = te.eval_y(u, v);
            k_lo = k_lo.min(kv.lo); k_hi = k_hi.max(kv.hi);
            f_lo = f_lo.min(fv.lo); f_hi = f_hi.max(fv.hi);
            lhs_min = lhs_min.min(yv.lo);
        }
        // Poda colateral sobre estado entrante: usa eff_phi_state (phi_low_buf en K <= k_ss_buf) y f_state_floor
        let phi_st = Iv::pt(eff_phi_state);
        let f_coll_min = (phi_st.neg().mul(Iv::pt(k_hi).add(p.kappa0))).lo;
        if prune_coll {
            if f_hi < f_coll_min {
                continue;
            }
        } else if f_state_floor.is_finite() && f_hi < f_coll_min.min(f_state_floor) {
            continue;
        }
        let k_box = Iv::raw(k_lo, k_hi);
        let l_box = Iv::raw(node.l_lo, node.l_hi);

        let prod_box = eval_prod_iv(k_box, l_box, p);
        let r_hi = p.q.mul(Iv::pt(k_hi)).add(Iv::pt(f_hi)).add(prod_box).hi;

        if r_hi <= j_pwl.knots_a[0] {
            continue;
        }

        let leisure_hi = one_m_eta.mul(iv_ln_pt(Iv::sub_pt(1.0, node.l_lo).hi)).hi;

        let (um, vm) = node.dt.ref_point();
        let lm = 0.5 * (node.l_lo + node.l_hi);
        let hl = 0.5 * (node.l_hi - node.l_lo);
        let km = te.eval_k(um, vm);
        let fm = te.eval_f(um, vm);
        let r_mid = p.q.mul(km).add(fm).add(eval_prod_iv(km, Iv::pt(lm), p));
        let lhs_m = te.eval_y(um, vm);
        let leisure_m = one_m_eta.mul(Iv::sub_pt(1.0, lm).ln());

        let mut derivs_cached: Option<(Iv, Iv, Iv)> = None;
        let mut box_ub = f64::NEG_INFINITY;
        let mut worst_err_tri = 0.0_f64;
        let mut worst_err_l = 0.0_f64;
        let mut worst_a_star = j_pwl.knots_a[0];
        let mut child_mask: u128 = 0;

        for j in 0..n_seg {
            if (node.active_segs & (1u128 << j)) == 0 {
                continue;
            }
            if r_hi <= j_pwl.knots_a[j] {
                break;
            }
            let (phi_hi_iv, _, a_ce_fast) = phi_j_and_deriv(Iv::pt(r_hi), j, j_pwl, p.eta);
            let ub_fast = ((phi_hi_iv.hi + leisure_hi).next_up() - lhs_min).next_up();
            if ub_fast <= 0.0 {
                box_ub = box_ub.max(ub_fast);
                continue;
            }

            let mut ub_j = ub_fast;
            let mut a_ce_j = a_ce_fast;

            if r_mid.lo > j_pwl.knots_a[j] {
                let (phi_m, slope_p_box, a_ce_m) = phi_j_and_deriv(r_mid, j, j_pwl, p.eta);
                a_ce_j = a_ce_m;

                let r_cent_m = phi_m.add(leisure_m).sub(lhs_m);
                let f_coll_mid_hi = (Iv::pt(phi_state_max).neg().mul(km.add(p.kappa0))).hi;
                let mid_coll_ok = if prune_coll {
                    fm.lo >= f_coll_mid_hi
                } else if f_state_floor.is_finite() {
                    fm.lo >= f_coll_mid_hi.min(f_state_floor)
                } else {
                    true
                };
                // Corte temprano por violación certificada en punto medio colateral-factible
                if r_cent_m.lo > 0.0 && mid_coll_ok {
                    return TriAuditOut {
                        code: 0, max_ub: r_cent_m.hi.max(1e-12), leaves,
                        ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), lm, a_ce_m],
                    };
                }

                let (d_r_du, d_r_dv, d_r_dl) = *derivs_cached.get_or_insert_with(|| {
                    let (df_dk, df_dl) = derivs_prod_iv(k_box, l_box, p);
                    let dr_dk = p.q.add(df_dk);
                    let du = dr_dk.mul(te.dk1).add(te.df1);
                    let dv = dr_dk.mul(te.dk2).add(te.df2);
                    (du, dv, df_dl)
                });

                let gu = slope_p_box.mul(d_r_du).sub(te.dy1);
                let gv = slope_p_box.mul(d_r_dv).sub(te.dy2);
                // Concavidad de (1-eta)*ln(1-L): el supergradiente en el punto medio L_m acota la función en todo [l_lo, l_hi],
                // eliminando sobreestimación de la derivada en l_hi cercano a 1 (análogo a Phi_j).
                let gl = slope_p_box.mul(d_r_dl).sub(one_m_eta.div(Iv::sub_pt(1.0, lm)));

                let mut dev_tri = f64::NEG_INFINITY;
                for &(u, v) in &verts {
                    let d = gu.scale_pt(u - um).add(gv.scale_pt(v - vm));
                    dev_tri = dev_tri.max(d.hi);
                }
                let dev_l = gl.mul(Iv::raw(-hl, hl)).hi;
                let ub_cent = ((r_cent_m.hi + dev_tri).next_up() + dev_l).next_up();

                if ub_cent < ub_j {
                    ub_j = ub_cent;
                    if ub_j > 0.0 {
                        worst_err_tri = worst_err_tri.max(dev_tri.abs());
                        worst_err_l = worst_err_l.max(dev_l.abs());
                    }
                }
            } else {
                let (d_r_du, d_r_dv, d_r_dl) = *derivs_cached.get_or_insert_with(|| {
                    let (df_dk, df_dl) = derivs_prod_iv(k_box, l_box, p);
                    let dr_dk = p.q.add(df_dk);
                    let du = dr_dk.mul(te.dk1).add(te.df1);
                    let dv = dr_dk.mul(te.dk2).add(te.df2);
                    (du, dv, df_dl)
                });
                worst_err_tri = worst_err_tri.max((d_r_du.max_abs() + d_r_dv.max_abs()) * node.dt.h);
                worst_err_l = worst_err_l.max(d_r_dl.hi * hl);
            }

            if ub_j > 0.0 {
                child_mask |= 1u128 << j;
            }
            if ub_j > box_ub {
                box_ub = ub_j;
                worst_a_star = a_ce_j;
            }
        }

        if box_ub <= 0.0 || child_mask == 0 {
            if l_cut_opt.is_none() && (node.l_hi - (1.0 - 1e-15)).abs() <= 1e-16 {
                // El corte raíz en L = 1 - 1e-15 no certificó [1-1e-15, 1) globalmente; verificarlo en este sub-triángulo.
                let r_hi_1 = p.q.mul(Iv::pt(k_hi)).add(Iv::pt(f_hi)).add(eval_prod_iv(Iv::pt(k_hi), Iv::pt(1.0), p)).hi;
                let mut phi_sub_hi = f64::NEG_INFINITY;
                for j in 0..n_seg {
                    if r_hi_1 <= j_pwl.knots_a[j] { break; }
                    phi_sub_hi = phi_sub_hi.max(phi_j_and_deriv(Iv::pt(r_hi_1), j, j_pwl, p.eta).0.hi);
                }
                let leis_tail = one_m_eta.mul(Iv::pt(iv_ln_pt(Iv::sub_pt(1.0, node.l_hi).hi).hi)).hi;
                if (phi_sub_hi + leis_tail).next_up() > lhs_min {
                    if node.dt.h <= min_h || leaves >= max_leaves_tri {
                        return TriAuditOut { code: -1, max_ub: f64::NAN, leaves, ce: [0.5 * (k_lo + k_hi), 0.5 * (f_lo + f_hi), node.l_hi, 0.0] };
                    }
                    for child in node.dt.split4() {
                        stack.push(Node3D { dt: child, l_lo: node.l_lo, l_hi: node.l_hi, active_segs: init_mask });
                    }
                    continue;
                }
            }
            max_ub = max_ub.max(box_ub);
            continue;
        }

        let can_split_tri = node.dt.h > min_h;
        let can_split_l = (node.l_hi - node.l_lo) > min_dl;

        if (!can_split_tri && !can_split_l) || leaves >= max_leaves_tri {
            return TriAuditOut {
                code: 0, max_ub: box_ub, leaves,
                ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), lm, worst_a_star],
            };
        }

        if can_split_l && (!can_split_tri || worst_err_l >= worst_err_tri) {
            stack.push(Node3D { dt: node.dt, l_lo: node.l_lo, l_hi: lm, active_segs: child_mask });
            stack.push(Node3D { dt: node.dt, l_lo: lm, l_hi: node.l_hi, active_segs: child_mask });
        } else {
            for child in node.dt.split4() {
                stack.push(Node3D { dt: child, l_lo: node.l_lo, l_hi: node.l_hi, active_segs: child_mask });
            }
        }
    }

    TriAuditOut { code: 1, max_ub, leaves, ce: [0.0; 4] }
}

#[no_mangle]
pub extern "C" fn rs2_verify_stage2_3d(
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    lhs_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    params_ptr: *const RegimeParamsC,
    target_tag_mask: u8,
    min_h: f64,
    min_dl: f64,
    max_leaves: u64,
    prune_coll: u8,
    phi_state_max: f64,
    f_state_floor: f64,
    k_ss_buf: f64,
    phi_low_buf: f64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    if !check_lemma1_iv(&p) {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let lhs_vals = unsafe { slice::from_raw_parts(lhs_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    let j_pwl = match Pwl1D::new_with_eta(a_knots, j_vals, p.eta) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let mut stack: Vec<Node3D> = Vec::with_capacity(512);
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    for t_idx in 0..n_tris {
        if (target_tag_mask & (1u8 << tri_tag[t_idx])) == 0 {
            continue;
        }
        let rem = max_leaves.saturating_sub(leaves).max(1);
        let res = verify_stage2_tri(
            t_idx, verts_k, verts_f, lhs_vals, tris, &j_pwl,
            &p, min_h, min_dl, rem, prune_coll != 0, phi_state_max, f_state_floor, k_ss_buf, phi_low_buf, &mut stack,
        );
        leaves += res.leaves;
        if res.code != 1 {
            return AuditResult2D { passed: res.code, max_ub: res.max_ub, leaves, worst_ce: res.ce };
        }
        max_ub = max_ub.max(res.max_ub);
    }

    AuditResult2D { passed: 1, max_ub, leaves, worst_ce: [0.0; 4] }
}

#[no_mangle]
pub extern "C" fn rs2_verify_stage2_3d_multi(
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    lhs_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    params_ptr: *const RegimeParamsC,
    target_tag_mask: u8,
    min_h: f64,
    min_dl: f64,
    max_leaves_per_tri: u64,
    prune_coll: u8,
    phi_state_max: f64,
    f_state_floor: f64,
    k_ss_buf: f64,
    phi_low_buf: f64,
) -> MultiCEResult {
    let mut out = MultiCEResult { passed: 1, n_ce: 0, max_ub: f64::NEG_INFINITY, leaves: 0, ces: [[0.0; 4]; 512] };
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    if !check_lemma1_iv(&p) {
        out.passed = -1;
        out.max_ub = f64::NAN;
        return out;
    }
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let lhs_vals = unsafe { slice::from_raw_parts(lhs_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    let j_pwl = match Pwl1D::new_with_eta(a_knots, j_vals, p.eta) {
        Some(pwl) => pwl,
        None => {
            out.passed = -1;
            out.max_ub = f64::NAN;
            return out;
        }
    };

    let active: Vec<usize> = (0..n_tris).filter(|&i| (target_tag_mask & (1u8 << tri_tag[i])) != 0).collect();
    if active.is_empty() {
        return out;
    }

    let n_threads = get_rust_threads(active.len());
    let next_idx = AtomicUsize::new(0);

    let partial: Vec<(u64, f64, bool, Vec<(f64, usize, [f64; 4])>)> = std::thread::scope(|s| {
        let mut handles = Vec::with_capacity(n_threads);
        for _ in 0..n_threads {
            let p_ref = &p;
            let jp_ref = &j_pwl;
            let active_ref = &active;
            let next_ref = &next_idx;
            handles.push(s.spawn(move || {
                let mut stack: Vec<Node3D> = Vec::with_capacity(512);
                let mut loc_leaves = 0u64;
                let mut loc_max_ub = f64::NEG_INFINITY;
                let mut loc_err = false;
                let mut loc_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
                loop {
                    let pos = next_ref.fetch_add(1, Ordering::Relaxed);
                    if pos >= active_ref.len() {
                        break;
                    }
                    let t_idx = active_ref[pos];
                    let res = verify_stage2_tri(
                        t_idx, verts_k, verts_f, lhs_vals, tris, jp_ref,
                        p_ref, min_h, min_dl, max_leaves_per_tri, prune_coll != 0, phi_state_max, f_state_floor, k_ss_buf, phi_low_buf, &mut stack,
                    );
                    loc_leaves += res.leaves;
                    if res.code == -1 {
                        loc_err = true;
                        loc_ces.push((f64::INFINITY, t_idx, res.ce));
                        break;
                    } else if res.code == 0 {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                        loc_ces.push((res.max_ub, t_idx, res.ce));
                    } else {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                    }
                }
                (loc_leaves, loc_max_ub, loc_err, loc_ces)
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap()).collect()
    });

    let mut all_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
    for (ll, lm, le, lc) in partial {
        out.leaves += ll;
        out.max_ub = out.max_ub.max(lm);
        if le {
            out.passed = -1;
            out.max_ub = f64::NAN;
        }
        all_ces.extend(lc);
    }

    if out.passed == -1 {
        all_ces.sort_by(|a, b| a.1.cmp(&b.1));
        if let Some((_, _, ce)) = all_ces.first() {
            out.ces[0] = *ce;
            out.n_ce = 1;
        }
        return out;
    }

    if !all_ces.is_empty() {
        out.passed = 0;
        all_ces.sort_by(|a, b| {
            b.0.partial_cmp(&a.0)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.1.cmp(&b.1))
        });
        let take = all_ces.len().min(512);
        out.n_ce = take as u32;
        for (idx, (_, _, ce)) in all_ces.into_iter().take(take).enumerate() {
            out.ces[idx] = ce;
        }
    }

    out
}

/// Chequeo 1D de cola superior: beta * Psi_tail_sharp(a) - J_Psi(a) <= 0 en [a_tail_min, a_max].
#[no_mangle]
pub extern "C" fn rs2_verify_upper_tail_1d(
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    a_tail_min: f64,
    y_max_hi: f64,
    r_s_lo: f64,
    params_ptr: *const RegimeParamsC,
    min_da: f64,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };
    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    // C_tail = (eta/(1-beta)) * (ln(1-beta) + (beta/(1-beta))*ln(beta/q_s))
    let one_m_beta = Iv::pt(1.0).sub(p.beta);
    let coef = p.eta.div(one_m_beta);
    let c_tail = coef.mul(
        one_m_beta.ln().add(p.beta.div(one_m_beta).mul(p.beta.div(p.q_s).ln())),
    );
    let inv_rs = Iv::pt(1.0).add(Iv::pt(r_s_lo)).div(Iv::pt(r_s_lo));
    let tail_shift = inv_rs.mul(Iv::pt(y_max_hi));

    let mut stack: Vec<(f64, f64)> = Vec::new();
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    for j in 0..(n_a - 1) {
        if a_knots[j + 1] <= a_tail_min {
            continue;
        }
        let lo = a_knots[j].max(a_tail_min);
        let hi = a_knots[j + 1];
        stack.push((lo, hi));
        while let Some((al, ah)) = stack.pop() {
            leaves += 1;
            let a_iv = Iv::raw(al, ah);
            let w_tilde = a_iv.div(p.q_s).add(tail_shift);
            let rhs = p.beta.mul(coef.mul(w_tilde.ln()).add(c_tail));
            let j_lo = j_pwl.eval_pt(al).lo;
            let ub_dir = (rhs.hi - j_lo).next_up();
            if ub_dir <= 0.0 {
                max_ub = max_ub.max(ub_dir);
                continue;
            }
            // Forma centrada 1D
            let am = 0.5 * (al + ah);
            let h = 0.5 * (ah - al);
            let w_m = Iv::pt(am).div(p.q_s).add(tail_shift);
            let rhs_m = p.beta.mul(coef.mul(w_m.ln()).add(c_tail));
            let j_m = j_pwl.eval_pt(am);
            let d_rhs = p.beta.mul(coef).div(p.q_s.mul(w_tilde));
            let g = d_rhs.sub(j_pwl.slopes[j]);
            let ub_cent = (rhs_m.sub(j_m).hi + g.mul(Iv::raw(-h, h)).hi).next_up();
            let ub = ub_dir.min(ub_cent);
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
            if (ah - al) <= min_da || leaves >= max_leaves {
                return AuditResult2D { passed: 0, max_ub: ub, leaves, worst_ce: [am, 0.0, 0.0, 0.0] };
            }
            stack.push((al, am));
            stack.push((am, ah));
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves, worst_ce: [0.0; 4] }
}

fn verify_2slope_sup_2d(
    m_coef: Iv,
    a_tfp: Iv,
    delta_iv: Iv,
    rhs_target: Iv,
    p: &RegimeParams,
    max_leaves: u64,
) -> (i32, f64, u64) {
    if rhs_target.lo < 0.0 {
        // Para K suficientemente grande, beta*F_A - delta*K < 0 y ocio <= 0, pero el sup es >= 0 en K=0, L=0 -> imposible cumplir si rhs_target.hi < 0.
        if rhs_target.hi < 0.0 {
            return (0, (-rhs_target.hi).max(1e-12), 0);
        }
    }
    let two_th = iv_pow_dyadic(Iv::pt(2.0), p.theta_num);
    let k_cap_hi = p.beta.mul(a_tfp).mul(two_th).div(delta_iv).hi.max(1e-6);
    let one_m_eta = Iv::pt(1.0).sub(p.eta);
    let mut p_a = *p;
    p_a.a_tfp = a_tfp;

    let mut stack: Vec<(f64, f64, f64, f64)> = Vec::with_capacity(256);
    stack.push((0.0, k_cap_hi, 0.0, 1.0));
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    while let Some((kl, kh, ll, lh)) = stack.pop() {
        if ll >= 1.0 || kh <= kl || lh <= ll {
            continue;
        }
        leaves += 1;
        let k_box = Iv::raw(kl, kh);
        let l_box = Iv::raw(ll, lh);
        let prod_iv = eval_prod_iv(k_box, l_box, &p_a);
        let leis_hi = one_m_eta.mul(iv_ln_pt(1.0 - ll)).hi;
        let core_iv = m_coef.mul(p.beta.mul(prod_iv).sub(delta_iv.mul(k_box)));
        let val_hi = (core_iv.hi + leis_hi).next_up();
        let ub_dir = (val_hi - rhs_target.lo).next_up();
        if ub_dir <= 0.0 {
            max_ub = max_ub.max(ub_dir);
            continue;
        }

        let km = 0.5 * (kl + kh);
        let lm = 0.5 * (ll + lh);
        let prod_m = eval_prod_iv(Iv::pt(km), Iv::pt(lm), &p_a);
        let core_m = m_coef.mul(p.beta.mul(prod_m).sub(delta_iv.mul(Iv::pt(km))));
        let leis_m = one_m_eta.mul(iv_ln_pt(1.0 - lm));
        let val_m = core_m.add(leis_m);
        let cert_viol = (val_m.lo - rhs_target.hi).next_down();
        if cert_viol > 0.0 {
            return (0, cert_viol, leaves);
        }

        let mut ub = ub_dir;
        if kl > 0.0 && lh < 1.0 {
            let hk = 0.5 * (kh - kl);
            let hl = 0.5 * (lh - ll);
            let (fk_iv, fl_iv) = derivs_prod_iv(k_box, l_box, &p_a);
            let gk = m_coef.mul(p.beta.mul(fk_iv).sub(delta_iv));
            let gl = m_coef.mul(p.beta.mul(fl_iv)).sub(one_m_eta.div(Iv::pt(1.0).sub(l_box)));
            let dev_hi = (gk.mul(Iv::raw(-hk, hk)).hi + gl.mul(Iv::raw(-hl, hl)).hi).next_up();
            let ub_cent = (val_m.hi + dev_hi - rhs_target.lo).next_up();
            ub = ub_dir.min(ub_cent);
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
        }

        let can_k = (kh - kl) > 1e-8;
        let can_l = (lh - ll) > 1e-8;
        if (!can_k && !can_l) || leaves >= max_leaves {
            return (0, ub, leaves);
        }
        if can_k && (!can_l || ((kh - kl) / k_cap_hi) >= (lh - ll)) {
            stack.push((kl, km, ll, lh));
            stack.push((km, kh, ll, lh));
        } else {
            stack.push((kl, kh, ll, lm));
            stack.push((kl, kh, lm, lh));
        }
    }
    (1, max_ub, leaves)
}

/// Chequeo 1D exacto de la cola afín global Psi_2slope(a) = m*(1+r_s)*a + C_m y sus cotas C_m^(1), C_m^(2).
#[no_mangle]
pub extern "C" fn rs2_verify_upper_tail_2slope_1d(
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    a_tail_min: f64,
    m_slope: f64,
    c_m: f64,
    a_max_hi: f64,
    a_def_max_hi: f64,
    phi_max_hi: f64,
    params_ptr: *const RegimeParamsC,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    if !check_lemma1_iv(&p) || !(m_slope > 0.0) || !m_slope.is_finite() || !c_m.is_finite()
        || !(a_max_hi > 0.0) || !(a_def_max_hi > 0.0) || phi_max_hi < 0.0
    {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }
    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let m_iv = Iv::pt(m_slope);
    let c_m_iv = Iv::pt(c_m);
    let one_p_rs = Iv::pt(1.0).div(p.q_s);
    if p.r0.lo < one_p_rs.hi {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [p.r0.lo, one_p_rs.hi, 0.0, 0.0] };
    }
    let one_m_beta = Iv::pt(1.0).sub(p.beta);
    let phi_max_iv = Iv::pt(phi_max_hi);

    // 1. Cota C_m^(1): delta_eff = (1 - beta*q) - ((1 - beta*(1+r_s))/(1+r_s)) * phi_max
    let m1 = m_iv.mul(one_p_rs);
    let beta_1prs = p.beta.mul(one_p_rs);
    let delta_eff = Iv::pt(1.0).sub(p.beta.mul(p.q)).sub(
        Iv::pt(1.0).sub(beta_1prs).div(one_p_rs).mul(phi_max_iv),
    );
    let m_d = m_iv.mul(one_p_rs.sub(phi_max_iv));
    let delta_def = Iv::pt(1.0).sub(p.beta.mul(p.q));
    if delta_eff.lo <= 0.0 || m_d.lo <= 0.0 || delta_def.lo <= 0.0 {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [delta_eff.lo, m_d.lo, delta_def.lo, 0.0] };
    }

    let c1_star = p.eta.div(p.beta.mul(m1));
    let base1 = p.eta.mul(c1_star.ln()).sub(p.eta);
    let rhs1 = one_m_beta.mul(c_m_iv).sub(base1);
    let (ok1, ub1, lvs1) = verify_2slope_sup_2d(m1, Iv::pt(a_max_hi), delta_eff, rhs1, &p, max_leaves);
    if ok1 != 1 {
        return AuditResult2D { passed: ok1, max_ub: ub1, leaves: lvs1, worst_ce: [1.0, ub1, 0.0, 0.0] };
    }

    // 2. Cota C_m^(2): dominancia global sobre default
    let c2_star = p.eta.div(p.beta.mul(m_d));
    let base2 = p.eta.mul(c2_star.ln()).sub(p.eta);
    let rhs2 = one_m_beta.mul(c_m_iv).sub(base2);
    let (ok2, ub2, lvs2) = verify_2slope_sup_2d(m_d, Iv::pt(a_def_max_hi), delta_def, rhs2, &p, max_leaves);
    let total_lvs = lvs1 + lvs2;
    if ok2 != 1 {
        return AuditResult2D { passed: ok2, max_ub: ub2, leaves: total_lvs, worst_ce: [2.0, ub2, 0.0, 0.0] };
    }

    // 3. Cola 1D exacta: beta * (m*(1+r_s)*a + C_m) <= J_Psi(a) en cada tramo de [a_tail_min, a_max]
    let mut max_ub = ub1.max(ub2);
    for j in 0..(n_a - 1) {
        if a_knots[j + 1] <= a_tail_min {
            continue;
        }
        let lo = a_knots[j].max(a_tail_min);
        let hi = a_knots[j + 1];
        for &ac in &[lo, hi] {
            let rhs = p.beta.mul(m1.mul(Iv::pt(ac)).add(c_m_iv));
            let j_val = j_pwl.eval_pt(ac);
            let ub = (rhs.hi - j_val.lo).next_up();
            if ub > 0.0 {
                return AuditResult2D { passed: 0, max_ub: ub, leaves: total_lvs, worst_ce: [ac, ub, 0.0, 0.0] };
            }
            max_ub = max_ub.max(ub);
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves: total_lvs, worst_ce: [0.0; 4] }
}

/// Chequeo 1D exacto de la cola envolvente min(Psi_2slope, Psi_tail_log) con dominancia partida en K_inv.
#[no_mangle]
pub extern "C" fn rs2_verify_upper_tail_2slope_split_1d(
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    a_tail_min: f64,
    m_slope: f64,
    c_m: f64,
    a_max_hi: f64,
    a_def_max_hi: f64,
    phi_max_hi: f64,
    k_inv: f64,
    n_def: usize,
    k_def_ptr: *const f64,
    psi_def_ptr: *const f64,
    y_max_hi: f64,
    r_s_lo: f64,
    params_ptr: *const RegimeParamsC,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };
    let k_def = unsafe { slice::from_raw_parts(k_def_ptr, n_def) };
    let psi_def = unsafe { slice::from_raw_parts(psi_def_ptr, n_def) };

    if !check_lemma1_iv(&p) || !(m_slope > 0.0) || !m_slope.is_finite() || !c_m.is_finite()
        || !(a_max_hi > 0.0) || !(a_def_max_hi > 0.0) || phi_max_hi < 0.0 || !(k_inv > 0.0) || n_def < 2
    {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }
    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let m_iv = Iv::pt(m_slope);
    let c_m_iv = Iv::pt(c_m);
    let one_p_rs = Iv::pt(1.0).div(p.q_s);
    if p.r0.lo < one_p_rs.hi {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [p.r0.lo, one_p_rs.hi, 0.0, 0.0] };
    }
    let one_m_beta = Iv::pt(1.0).sub(p.beta);
    let phi_max_iv = Iv::pt(phi_max_hi);

    // 1. Cota C_m^(1)
    let m1 = m_iv.mul(one_p_rs);
    let beta_1prs = p.beta.mul(one_p_rs);
    let delta_eff = Iv::pt(1.0).sub(p.beta.mul(p.q)).sub(
        Iv::pt(1.0).sub(beta_1prs).div(one_p_rs).mul(phi_max_iv),
    );
    let m_d = m_iv.mul(one_p_rs.sub(phi_max_iv));
    let delta_def = Iv::pt(1.0).sub(p.beta.mul(p.q));
    if delta_eff.lo <= 0.0 || m_d.lo <= 0.0 || delta_def.lo <= 0.0 {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [delta_eff.lo, m_d.lo, delta_def.lo, 0.0] };
    }

    let c1_star = p.eta.div(p.beta.mul(m1));
    let base1 = p.eta.mul(c1_star.ln()).sub(p.eta);
    let rhs1 = one_m_beta.mul(c_m_iv).sub(base1);
    let (ok1, ub1, lvs1) = verify_2slope_sup_2d(m1, Iv::pt(a_max_hi), delta_eff, rhs1, &p, max_leaves);
    if ok1 != 1 {
        return AuditResult2D { passed: ok1, max_ub: ub1, leaves: lvs1, worst_ce: [1.0, ub1, 0.0, 0.0] };
    }

    // 2. Cota C_2^(outer) sobre K >= K_inv (verificando K_inv*(1-q) >= Y_def_max, k_def creciente, k_def[-1] >= k_inv, psi_def[0] <= C_m)
    if !k_def.windows(2).all(|w| w[1] > w[0]) {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: lvs1, worst_ce: [0.0; 4] };
    }
    let two_th = iv_pow_dyadic(Iv::pt(2.0), p.theta_num);
    let y_def_max_iv = Iv::pt(a_def_max_hi).mul(two_th);
    let one_m_q = Iv::pt(1.0).sub(p.q);
    if Iv::pt(k_inv).mul(one_m_q).lo < y_def_max_iv.hi || k_def[n_def - 1] < k_inv {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: lvs1, worst_ce: [k_inv, k_def[n_def - 1], y_def_max_iv.hi, one_m_q.lo] };
    }
    let ub_k0 = (psi_def[0] - c_m_iv.lo).next_up();
    if ub_k0 > 0.0 {
        return AuditResult2D { passed: 0, max_ub: ub_k0, leaves: lvs1, worst_ce: [0.0, ub_k0, 0.0, 0.0] };
    }
    let c2_star = p.eta.div(p.beta.mul(m_d));
    let base2 = p.eta.mul(c2_star.ln()).sub(p.eta);
    let sup_outer = m_d.mul(p.beta.mul(y_def_max_iv).sub(delta_def.mul(Iv::pt(k_inv))));
    let c2_outer = base2.add(sup_outer).div(one_m_beta);
    let ub2 = (c2_outer.hi - c_m_iv.lo).next_up();
    if ub2 > 0.0 {
        return AuditResult2D { passed: 0, max_ub: ub2, leaves: lvs1, worst_ce: [2.0, ub2, 0.0, 0.0] };
    }

    // 3. Dominancia puntual Psi_def(K_i) <= m_d * K_i + C_m en [0, K_inv]
    let mut max_ub = ub1.max(ub2);
    for i in 0..n_def {
        let rhs_i = m_d.mul(Iv::pt(k_def[i])).add(c_m_iv);
        let ub_i = (psi_def[i] - rhs_i.lo).next_up();
        if ub_i > 0.0 {
            return AuditResult2D { passed: 0, max_ub: ub_i, leaves: lvs1, worst_ce: [k_def[i], ub_i, 0.0, 0.0] };
        }
        max_ub = max_ub.max(ub_i);
    }

    // 4. Cola 1D exacta: beta * min(Psi_2slope(a), Psi_tail_log(a)) <= J_Psi(a) en [a_tail_min, a_max]
    let _ = (y_max_hi, r_s_lo);
    let r_s_iv = one_p_rs.sub(Iv::pt(1.0));
    if r_s_iv.lo <= 0.0 {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: lvs1, worst_ce: [r_s_iv.lo, 0.0, 0.0, 0.0] };
    }
    let y_max_iv = Iv::pt(a_max_hi).mul(two_th);
    let coef = p.eta.div(one_m_beta);
    let c_tail = coef.mul(one_m_beta.ln().add(p.beta.div(one_m_beta).mul(p.beta.div(p.q_s).ln())));
    let tail_shift = one_p_rs.div(r_s_iv).mul(y_max_iv);
    let mut stack: Vec<(f64, f64)> = Vec::new();
    let mut total_lvs = lvs1;

    for j in 0..(n_a - 1) {
        if a_knots[j + 1] <= a_tail_min {
            continue;
        }
        let lo = a_knots[j].max(a_tail_min);
        let hi = a_knots[j + 1];
        stack.push((lo, hi));
        while let Some((al, ah)) = stack.pop() {
            total_lvs += 1;
            let a_iv = Iv::raw(al, ah);
            let rhs_2s = p.beta.mul(m1.mul(a_iv).add(c_m_iv));
            let w_tilde = a_iv.div(p.q_s).add(tail_shift);
            let rhs_lg = p.beta.mul(coef.mul(w_tilde.ln()).add(c_tail));
            let rhs_hi = rhs_2s.hi.min(rhs_lg.hi);
            let j_lo = j_pwl.eval_pt(al).lo;
            let ub_dir = (rhs_hi - j_lo).next_up();
            if ub_dir <= 0.0 {
                max_ub = max_ub.max(ub_dir);
                continue;
            }
            let am = 0.5 * (al + ah);
            let h = 0.5 * (ah - al);
            let j_m = j_pwl.eval_pt(am);
            let r2_m = p.beta.mul(m1.mul(Iv::pt(am)).add(c_m_iv));
            let g_2s = p.beta.mul(m1).sub(j_pwl.slopes[j]);
            let ub_2s = (r2_m.sub(j_m).hi + g_2s.mul(Iv::raw(-h, h)).hi).next_up();

            let w_m = Iv::pt(am).div(p.q_s).add(tail_shift);
            let rl_m = p.beta.mul(coef.mul(w_m.ln()).add(c_tail));
            let g_lg = p.beta.mul(coef).div(p.q_s.mul(w_tilde)).sub(j_pwl.slopes[j]);
            let ub_lg = (rl_m.sub(j_m).hi + g_lg.mul(Iv::raw(-h, h)).hi).next_up();

            let ub = ub_dir.min(ub_2s.min(ub_lg));
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
            if (ah - al) <= 1e-7 || total_lvs >= max_leaves {
                return AuditResult2D { passed: 0, max_ub: ub, leaves: total_lvs, worst_ce: [am, ub, 0.0, 0.0] };
            }
            stack.push((al, am));
            stack.push((am, ah));
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves: total_lvs, worst_ce: [0.0; 4] }
}

/// Verificador 1D + 2D de cola superior Markoviana de 2 pendientes con interceptos (C_G, C_B) por régimen:
/// Verifica las cotas de ambos regímenes r in {0, 1} con C_bar_r = P[r,0]*C_G + P[r,1]*C_B,
/// y audita la cola 1D del régimen actual w: beta * min(m*(1+r_s)*a + C_bar_w, Psi_tail_log(a)) <= J_w(a).
#[no_mangle]
pub extern "C" fn rs2_verify_upper_tail_2slope_markov_1d(
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    a_tail_min: f64,
    m_slope: f64,
    c_m_g: f64,
    c_m_b: f64,
    a_g_hi: f64,
    a_b_hi: f64,
    a_def_g_hi: f64,
    a_def_b_hi: f64,
    phi_max_hi: f64,
    k_inv: f64,
    n_def: usize,
    k_def_ptr: *const f64,
    psi_def_g_ptr: *const f64,
    psi_def_b_ptr: *const f64,
    p_g_g: f64,
    p_g_b: f64,
    p_b_g: f64,
    p_b_b: f64,
    params_w_ptr: *const RegimeParamsC,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_w_ptr };
    let p = RegimeParams::from(p_c);
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };
    let k_def = unsafe { slice::from_raw_parts(k_def_ptr, n_def) };
    let psi_def_g = unsafe { slice::from_raw_parts(psi_def_g_ptr, n_def) };
    let psi_def_b = unsafe { slice::from_raw_parts(psi_def_b_ptr, n_def) };

    if !check_lemma1_iv(&p)
        || !(m_slope > 0.0) || !m_slope.is_finite()
        || !c_m_g.is_finite() || !c_m_b.is_finite()
        || !(a_g_hi > 0.0) || !(a_b_hi > 0.0)
        || !(a_def_g_hi > 0.0) || !(a_def_b_hi > 0.0)
        || phi_max_hi < 0.0 || !(k_inv > 0.0) || n_def < 2
        || !(p_g_g >= 0.0 && p_g_b >= 0.0 && p_b_g >= 0.0 && p_b_b >= 0.0)
        || (p_g_g + p_g_b - 1.0).abs() > 1e-12
        || (p_b_g + p_b_b - 1.0).abs() > 1e-12
    {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }
    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };
    if !k_def.windows(2).all(|w| w[1] > w[0]) {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }

    let m_iv = Iv::pt(m_slope);
    let c_m_arr = [Iv::pt(c_m_g), Iv::pt(c_m_b)];
    let one_p_rs = Iv::pt(1.0).div(p.q_s);
    if p.r0.lo < one_p_rs.hi {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [p.r0.lo, one_p_rs.hi, 0.0, 0.0] };
    }
    let one_m_beta = Iv::pt(1.0).sub(p.beta);
    let phi_max_iv = Iv::pt(phi_max_hi);

    let m1 = m_iv.mul(one_p_rs);
    let beta_1prs = p.beta.mul(one_p_rs);
    let delta_eff = Iv::pt(1.0).sub(p.beta.mul(p.q)).sub(
        Iv::pt(1.0).sub(beta_1prs).div(one_p_rs).mul(phi_max_iv),
    );
    let m_d = m_iv.mul(one_p_rs.sub(phi_max_iv));
    let delta_def = Iv::pt(1.0).sub(p.beta.mul(p.q));
    if delta_eff.lo <= 0.0 || m_d.lo <= 0.0 || delta_def.lo <= 0.0 {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [delta_eff.lo, m_d.lo, delta_def.lo, 0.0] };
    }

    let two_th = iv_pow_dyadic(Iv::pt(2.0), p.theta_num);
    let a_arr_hi = [a_g_hi, a_b_hi];
    let a_def_arr_hi = [a_def_g_hi, a_def_b_hi];
    let y_def_max_iv = Iv::pt(a_def_g_hi.max(a_def_b_hi)).mul(two_th);
    let one_m_q = Iv::pt(1.0).sub(p.q);
    if Iv::pt(k_inv).mul(one_m_q).lo < y_def_max_iv.hi || k_def[n_def - 1] < k_inv {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [k_inv, k_def[n_def - 1], y_def_max_iv.hi, one_m_q.lo] };
    }

    let c1_star = p.eta.div(p.beta.mul(m1));
    let base1 = p.eta.mul(c1_star.ln()).sub(p.eta);
    let c2_star = p.eta.div(p.beta.mul(m_d));
    let base2 = p.eta.mul(c2_star.ln()).sub(p.eta);

    let p_rows = [
        [Iv::pt(p_g_g), Iv::pt(p_g_b)],
        [Iv::pt(p_b_g), Iv::pt(p_b_b)],
    ];
    let psi_def_regimes = [psi_def_g, psi_def_b];

    let mut total_lvs: u64 = 0;
    let mut max_ub = f64::NEG_INFINITY;

    for r in 0..2 {
        let c_r = c_m_arr[r];
        let c_bar_r = p_rows[r][0].mul(c_m_arr[0]).add(p_rows[r][1].mul(c_m_arr[1]));
        let rhs1_r = c_r.sub(p.beta.mul(c_bar_r)).sub(base1);
        let (ok1, ub1, lvs1) = verify_2slope_sup_2d(m1, Iv::pt(a_arr_hi[r]), delta_eff, rhs1_r, &p, max_leaves);
        total_lvs += lvs1;
        if ok1 != 1 {
            return AuditResult2D { passed: ok1, max_ub: ub1, leaves: total_lvs, worst_ce: [r as f64, ub1, 1.0, 0.0] };
        }
        max_ub = max_ub.max(ub1);

        let psi_def_r = psi_def_regimes[r];
        let ub_k0 = (psi_def_r[0] - c_r.lo).next_up();
        if ub_k0 > 0.0 {
            return AuditResult2D { passed: 0, max_ub: ub_k0, leaves: total_lvs, worst_ce: [r as f64, ub_k0, 0.0, 0.0] };
        }
        max_ub = max_ub.max(ub_k0);

        for i in 0..n_def {
            let rhs_i = m_d.mul(Iv::pt(k_def[i])).add(c_r);
            let ub_i = (psi_def_r[i] - rhs_i.lo).next_up();
            if ub_i > 0.0 {
                return AuditResult2D { passed: 0, max_ub: ub_i, leaves: total_lvs, worst_ce: [k_def[i], ub_i, r as f64, 0.0] };
            }
            max_ub = max_ub.max(ub_i);
        }

        let y_def_r_iv = Iv::pt(a_def_arr_hi[r]).mul(two_th);
        let lhs2_r = base2
            .add(m_d.mul(p.beta.mul(y_def_r_iv).sub(delta_def.mul(Iv::pt(k_inv)))))
            .add(p.beta.mul(c_bar_r));
        let ub2_r = (lhs2_r.hi - c_r.lo).next_up();
        if ub2_r > 0.0 {
            return AuditResult2D { passed: 0, max_ub: ub2_r, leaves: total_lvs, worst_ce: [r as f64, ub2_r, 2.0, 0.0] };
        }
        max_ub = max_ub.max(ub2_r);
    }

    // 4. Cola 1D exacta para el régimen actual w: beta * min(m1*a + C_bar_w, Psi_tail_log(a)) <= J_w(a)
    let c_bar_w = p.p_trans[0].mul(c_m_arr[0]).add(p.p_trans[1].mul(c_m_arr[1]));
    let r_s_iv = one_p_rs.sub(Iv::pt(1.0));
    if r_s_iv.lo <= 0.0 {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: total_lvs, worst_ce: [r_s_iv.lo, 0.0, 0.0, 0.0] };
    }
    let y_max_iv = Iv::pt(a_g_hi.max(a_b_hi)).mul(two_th);
    let coef = p.eta.div(one_m_beta);
    let c_tail = coef.mul(one_m_beta.ln().add(p.beta.div(one_m_beta).mul(p.beta.div(p.q_s).ln())));
    let tail_shift = one_p_rs.div(r_s_iv).mul(y_max_iv);
    let mut stack: Vec<(f64, f64)> = Vec::new();

    for j in 0..(n_a - 1) {
        if a_knots[j + 1] <= a_tail_min {
            continue;
        }
        let lo = a_knots[j].max(a_tail_min);
        let hi = a_knots[j + 1];
        stack.push((lo, hi));
        while let Some((al, ah)) = stack.pop() {
            total_lvs += 1;
            let a_iv = Iv::raw(al, ah);
            let rhs_2s = p.beta.mul(m1.mul(a_iv).add(c_bar_w));
            let w_tilde = a_iv.div(p.q_s).add(tail_shift);
            let rhs_lg = p.beta.mul(coef.mul(w_tilde.ln()).add(c_tail));
            let rhs_hi = rhs_2s.hi.min(rhs_lg.hi);
            let j_lo = j_pwl.eval_pt(al).lo;
            let ub_dir = (rhs_hi - j_lo).next_up();
            if ub_dir <= 0.0 {
                max_ub = max_ub.max(ub_dir);
                continue;
            }
            let am = 0.5 * (al + ah);
            let h = 0.5 * (ah - al);
            let j_m = j_pwl.eval_pt(am);
            let r2_m = p.beta.mul(m1.mul(Iv::pt(am)).add(c_bar_w));
            let g_2s = p.beta.mul(m1).sub(j_pwl.slopes[j]);
            let ub_2s = (r2_m.sub(j_m).hi + g_2s.mul(Iv::raw(-h, h)).hi).next_up();

            let w_m = Iv::pt(am).div(p.q_s).add(tail_shift);
            let rl_m = p.beta.mul(coef.mul(w_m.ln()).add(c_tail));
            let g_lg = p.beta.mul(coef).div(p.q_s.mul(w_tilde)).sub(j_pwl.slopes[j]);
            let ub_lg = (rl_m.sub(j_m).hi + g_lg.mul(Iv::raw(-h, h)).hi).next_up();

            let ub = ub_dir.min(ub_2s.min(ub_lg));
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
            if (ah - al) <= 1e-7 || total_lvs >= max_leaves {
                return AuditResult2D { passed: 0, max_ub: ub, leaves: total_lvs, worst_ce: [am, ub, 0.0, 0.0] };
            }
            stack.push((al, am));
            stack.push((am, ah));
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves: total_lvs, worst_ce: [0.0; 4] }
}
/// para f' in [f_edge_lo, f_hi], K'_min(f') = max(k_floor, -f'/phi - kappa0),
/// verifica beta * E[Psi(K_lo, f')] - J_Psi(a(K'_min(f'), f', w)) <= 0.
#[no_mangle]
pub extern "C" fn rs2_verify_lower_edge_1d(
    n_f_nodes: usize,
    f_nodes_ptr: *const f64,
    psi_edge_g_ptr: *const f64,
    psi_edge_b_ptr: *const f64,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    k_lo_domain: f64,
    params_ptr: *const RegimeParamsC,
    min_df: f64,
    max_leaves: u64,
) -> AuditResult2D {
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    let f_nodes = unsafe { slice::from_raw_parts(f_nodes_ptr, n_f_nodes) };
    let psi_g = unsafe { slice::from_raw_parts(psi_edge_g_ptr, n_f_nodes) };
    let psi_b = unsafe { slice::from_raw_parts(psi_edge_b_ptr, n_f_nodes) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    if n_f_nodes < 2
        || !f_nodes.windows(2).all(|w| w[1] > w[0])
        || !f_nodes.iter().any(|&f| f == 0.0)
    {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] };
    }

    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let f_min_feas = (p.phi.neg().mul(Iv::pt(k_lo_domain).add(p.kappa0))).lo;
    let w_g = p.beta.mul(p.p_trans[0]);
    let w_b = p.beta.mul(p.p_trans[1]);
    let mut stack: Vec<(f64, f64)> = Vec::new();
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    for jf in 0..(n_f_nodes - 1) {
        let f0 = f_nodes[jf];
        let f1 = f_nodes[jf + 1];
        if f1 < f_min_feas {
            continue;
        }
        let lo = f0.max(f_min_feas);
        let hi = f1;

        let lhs0 = w_g.mul(Iv::pt(psi_g[jf])).add(w_b.mul(Iv::pt(psi_b[jf])));
        let lhs1 = w_g.mul(Iv::pt(psi_g[jf + 1])).add(w_b.mul(Iv::pt(psi_b[jf + 1])));
        let slope_lhs = lhs1.sub(lhs0).div(Iv::sub_pt(f1, f0));

        stack.clear();
        stack.push((lo, hi));
        while let Some((fl, fh)) = stack.pop() {
            leaves += 1;
            let lhs_l = lhs0.add(slope_lhs.mul(Iv::sub_pt(fl, f0)));
            let lhs_h = lhs0.add(slope_lhs.mul(Iv::sub_pt(fh, f0)));
            let lhs_hi = lhs_l.hi.max(lhs_h.hi);

            // K'_min(f') = max(0, -f'/phi - kappa0) <= K_lo: redondeo hacia abajo en Iv.
            let k_at_fl = if fl < 0.0 {
                Iv::pt(-fl).div(p.phi).sub(p.kappa0).lo.max(0.0).min(k_lo_domain)
            } else {
                0.0
            };
            let k_at_fh = if fh < 0.0 {
                Iv::pt(-fh).div(p.phi).sub(p.kappa0).lo.max(0.0).min(k_lo_domain)
            } else {
                0.0
            };
            let a_iv_l = eval_a_iv(Iv::pt(k_at_fl), Iv::pt(fl), if fl >= 0.0 { 1 } else { -1 }, &p);
            let a_iv_h = eval_a_iv(Iv::pt(k_at_fh), Iv::pt(fh), if fh >= 0.0 { 1 } else { -1 }, &p);
            let mut a_lo = a_iv_l.lo.min(a_iv_h.lo);
            let a_hi = a_iv_l.hi.max(a_iv_h.hi);
            if a_lo < a_knots[0] {
                if a_knots[0] == 0.0 && a_lo >= -1e-14 {
                    a_lo = 0.0;
                } else if (fh - fl) > min_df && leaves < max_leaves {
                    let fm = 0.5 * (fl + fh);
                    stack.push((fl, fm));
                    stack.push((fm, fh));
                    continue;
                } else {
                    return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves, worst_ce: [k_at_fl, fl, a_lo, a_knots[0]] };
                }
            }
            if a_hi > a_knots[n_a - 1] {
                return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves, worst_ce: [k_at_fh, fh, a_hi, a_knots[n_a - 1]] };
            }
            let j_lo = j_pwl.eval_pt(a_lo).lo;
            let ub_dir = (lhs_hi - j_lo).next_up();
            let mut ub = ub_dir;
            if ub_dir > 0.0 {
                let fm = 0.5 * (fl + fh);
                let affine_opt = if fl >= 0.0 {
                    Some((p.q_s, p.q_s.mul(Iv::pt(fm))))
                } else if fh <= 0.0 && p.kappa0.hi == 0.0 && (-fl) <= p.phi.lo * k_lo_domain {
                    let denom = p.r0.add(p.psi.mul(p.phi.sq()));
                    let slope_pos = Iv::pt(1.0).sub(p.phi.div(denom)).div(p.phi);
                    Some((slope_pos.neg(), slope_pos.mul(Iv::pt(-fm))))
                } else {
                    None
                };
                if let Some((da_df, a_m)) = affine_opt {
                    let (c_under, g_under) = j_pwl.lower_affine_envelope(a_lo, a_hi);
                    let h = 0.5 * (fh - fl);
                    let lhs_m = lhs0.add(slope_lhs.mul(Iv::sub_pt(fm, f0)));
                    let r_m = lhs_m.sub(c_under.add(g_under.mul(a_m.sub(Iv::pt(a_lo)))));
                    let g_net = slope_lhs.sub(g_under.mul(da_df));
                    let ub_cent = (r_m.hi + g_net.mul(Iv::raw(-h, h)).hi).next_up();
                    ub = ub_dir.min(ub_cent);
                }
            }
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
            if (fh - fl) <= min_df || leaves >= max_leaves {
                return AuditResult2D { passed: 0, max_ub: ub, leaves, worst_ce: [0.5 * (k_at_fl + k_at_fh), 0.5 * (fl + fh), 0.0, 0.0] };
            }
            let fm = 0.5 * (fl + fh);
            stack.push((fl, fm));
            stack.push((fm, fh));
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves, worst_ce: [0.0; 4] }
}

/// Verificador 2D del testigo explícito W(K, f) dado como políticas nodales (kp_w, fp_w, L_w) PWL sobre Mesh2D:
/// Audita W(K, f) - u(R - a(kp_w, fp_w), L_w) - beta * E[W(kp_w, fp_w)] <= 0 sobre TAG_M (o TAG_M|TAG_H).
struct GridEw2D<'a> {
    k_nodes: &'a [f64],
    f_nodes: &'a [f64],
    n_k: usize,
    n_f: usize,
    ew_nodal: Vec<Iv>,
}

impl<'a> GridEw2D<'a> {
    fn new(
        k_nodes: &'a [f64],
        f_nodes: &'a [f64],
        verts_k: &[f64],
        verts_f: &[f64],
        w_g: &[f64],
        w_b: &[f64],
        p: &RegimeParams,
    ) -> Option<Self> {
        let n_k = k_nodes.len();
        let n_f = f_nodes.len();
        if n_k < 2 || n_f < 2 {
            return None;
        }
        let n_v = n_k.checked_mul(n_f)?;
        if verts_k.len() != n_v || verts_f.len() != n_v || w_g.len() != n_v || w_b.len() != n_v {
            return None;
        }
        if !k_nodes.windows(2).all(|w| w[1] > w[0]) || !f_nodes.windows(2).all(|w| w[1] > w[0]) {
            return None;
        }
        for i in 0..n_k {
            for j in 0..n_f {
                let idx = i * n_f + j;
                if (verts_k[idx] - k_nodes[i]).abs() > 1e-12 || (verts_f[idx] - f_nodes[j]).abs() > 1e-12 {
                    return None;
                }
            }
        }
        let ew_nodal = (0..n_v)
            .map(|v| {
                p.beta.mul(
                    p.p_trans[0].mul(Iv::pt(w_g[v])).add(p.p_trans[1].mul(Iv::pt(w_b[v])))
                )
            })
            .collect();
        Some(Self { k_nodes, f_nodes, n_k, n_f, ew_nodal })
    }

    #[inline]
    fn find_cell(nodes: &[f64], x: f64) -> usize {
        let idx = nodes.partition_point(|&v| v <= x);
        idx.saturating_sub(1).min(nodes.len() - 2)
    }

    #[inline]
    fn box_lo(&self, kp_lo: f64, kp_hi: f64, fp_lo: f64, fp_hi: f64) -> f64 {
        let i0 = Self::find_cell(self.k_nodes, kp_lo);
        let i1 = Self::find_cell(self.k_nodes, kp_hi);
        let j0 = Self::find_cell(self.f_nodes, fp_lo);
        let j1 = Self::find_cell(self.f_nodes, fp_hi);
        let mut lo = f64::INFINITY;
        for i in i0..=(i1 + 1).min(self.n_k - 1) {
            for j in j0..=(j1 + 1).min(self.n_f - 1) {
                lo = lo.min(self.ew_nodal[i * self.n_f + j].lo);
            }
        }
        lo
    }

    fn eval_point(&self, k_iv: Iv, f_iv: Iv) -> Iv {
        let i0 = Self::find_cell(self.k_nodes, k_iv.lo);
        let i1 = Self::find_cell(self.k_nodes, k_iv.hi);
        let j0 = Self::find_cell(self.f_nodes, f_iv.lo);
        let j1 = Self::find_cell(self.f_nodes, f_iv.hi);
        let mut res_lo = f64::INFINITY;
        let mut res_hi = f64::NEG_INFINITY;
        let one = Iv::pt(1.0);

        for i in i0..=i1 {
            let k0 = self.k_nodes[i];
            let k1 = self.k_nodes[i + 1];
            let kc_lo = k_iv.lo.max(k0);
            let kc_hi = k_iv.hi.min(k1);
            if kc_lo > kc_hi {
                continue;
            }
            let dk = Iv::sub_pt(k1, k0);
            let mut s = Iv::raw(Iv::sub_pt(kc_lo, k0).lo, Iv::sub_pt(kc_hi, k0).hi).div(dk);
            s.lo = s.lo.clamp(0.0, 1.0);
            s.hi = s.hi.clamp(s.lo, 1.0);

            for j in j0..=j1 {
                let f0 = self.f_nodes[j];
                let f1 = self.f_nodes[j + 1];
                let fc_lo = f_iv.lo.max(f0);
                let fc_hi = f_iv.hi.min(f1);
                if fc_lo > fc_hi {
                    continue;
                }
                let df = Iv::sub_pt(f1, f0);
                let mut t = Iv::raw(Iv::sub_pt(fc_lo, f0).lo, Iv::sub_pt(fc_hi, f0).hi).div(df);
                t.lo = t.lo.clamp(0.0, 1.0);
                t.hi = t.hi.clamp(t.lo, 1.0);

                let e00 = self.ew_nodal[i * self.n_f + j];
                let e10 = self.ew_nodal[(i + 1) * self.n_f + j];
                let e01 = self.ew_nodal[i * self.n_f + j + 1];
                let e11 = self.ew_nodal[(i + 1) * self.n_f + j + 1];

                if (s.lo + t.lo).next_down() <= 1.0 {
                    let val = e00.add(e10.sub(e00).mul(s)).add(e01.sub(e00).mul(t));
                    res_lo = res_lo.min(val.lo);
                    res_hi = res_hi.max(val.hi);
                }
                if (s.hi + t.hi).next_up() >= 1.0 {
                    let oms = one.sub(s);
                    let omt = one.sub(t);
                    let val = e11.sub(e11.sub(e01).mul(oms)).sub(e11.sub(e10).mul(omt));
                    res_lo = res_lo.min(val.lo);
                    res_hi = res_hi.max(val.hi);
                }
            }
        }
        Iv::raw(res_lo, res_hi)
    }

    fn derivs_box(&self, kp_lo: f64, kp_hi: f64, fp_lo: f64, fp_hi: f64) -> (Iv, Iv) {
        let i0 = Self::find_cell(self.k_nodes, kp_lo);
        let i1 = Self::find_cell(self.k_nodes, kp_hi);
        let j0 = Self::find_cell(self.f_nodes, fp_lo);
        let j1 = Self::find_cell(self.f_nodes, fp_hi);
        let mut dk_lo = f64::INFINITY;
        let mut dk_hi = f64::NEG_INFINITY;
        let mut df_lo = f64::INFINITY;
        let mut df_hi = f64::NEG_INFINITY;

        for i in i0..=i1 {
            let k0 = self.k_nodes[i];
            let k1 = self.k_nodes[i + 1];
            let kc_lo = kp_lo.max(k0);
            let kc_hi = kp_hi.min(k1);
            if kc_lo > kc_hi {
                continue;
            }
            let dk = Iv::sub_pt(k1, k0);
            let mut s = Iv::raw(Iv::sub_pt(kc_lo, k0).lo, Iv::sub_pt(kc_hi, k0).hi).div(dk);
            s.lo = s.lo.clamp(0.0, 1.0);
            s.hi = s.hi.clamp(s.lo, 1.0);

            for j in j0..=j1 {
                let f0 = self.f_nodes[j];
                let f1 = self.f_nodes[j + 1];
                let fc_lo = fp_lo.max(f0);
                let fc_hi = fp_hi.min(f1);
                if fc_lo > fc_hi {
                    continue;
                }
                let df = Iv::sub_pt(f1, f0);
                let mut t = Iv::raw(Iv::sub_pt(fc_lo, f0).lo, Iv::sub_pt(fc_hi, f0).hi).div(df);
                t.lo = t.lo.clamp(0.0, 1.0);
                t.hi = t.hi.clamp(t.lo, 1.0);

                let e00 = self.ew_nodal[i * self.n_f + j];
                let e10 = self.ew_nodal[(i + 1) * self.n_f + j];
                let e01 = self.ew_nodal[i * self.n_f + j + 1];
                let e11 = self.ew_nodal[(i + 1) * self.n_f + j + 1];

                if (s.lo + t.lo).next_down() <= 1.0 {
                    let g_k = e10.sub(e00).div(dk);
                    let g_f = e01.sub(e00).div(df);
                    dk_lo = dk_lo.min(g_k.lo); dk_hi = dk_hi.max(g_k.hi);
                    df_lo = df_lo.min(g_f.lo); df_hi = df_hi.max(g_f.hi);
                }
                if (s.hi + t.hi).next_up() >= 1.0 {
                    let g_k = e11.sub(e01).div(dk);
                    let g_f = e11.sub(e10).div(df);
                    dk_lo = dk_lo.min(g_k.lo); dk_hi = dk_hi.max(g_k.hi);
                    df_lo = df_lo.min(g_f.lo); df_hi = df_hi.max(g_f.hi);
                }
            }
        }
        (Iv::raw(dk_lo, dk_hi), Iv::raw(df_lo, df_hi))
    }
}

fn verify_witness_tri(
    t_idx: usize,
    verts_k: &[f64],
    verts_f: &[f64],
    w_curr: &[f64],
    kp_v: &[f64],
    fp_v: &[f64],
    lp_v: &[f64],
    grid_ew: &GridEw2D,
    tris: &[u32],
    p: &RegimeParams,
    min_h: f64,
    max_leaves_tri: u64,
    prune_coll: bool,
    phi_state_max: f64,
    f_state_floor: f64,
    k_ss_buf: f64,
    phi_low_buf: f64,
    kp_min_domain: f64,
    stack: &mut Vec<DyadicTri>,
) -> TriAuditOut {
    let i0 = tris[3 * t_idx] as usize;
    let i1 = tris[3 * t_idx + 1] as usize;
    let i2 = tris[3 * t_idx + 2] as usize;

    // Poda temprana si todo el triángulo viola la restricción de colateral / piso overhang
    let tri_k_hi = verts_k[i0].max(verts_k[i1]).max(verts_k[i2]);
    let eff_phi_state = if k_ss_buf > 0.0 && tri_k_hi <= k_ss_buf + 1e-12 {
        phi_low_buf
    } else {
        phi_state_max
    };
    let phi_st = Iv::pt(eff_phi_state);
    if prune_coll || f_state_floor.is_finite() {
        let all_uncoll = [i0, i1, i2].iter().all(|&idx| {
            let f_req = phi_st.neg().mul(Iv::pt(verts_k[idx]).add(p.kappa0)).lo;
            let f_lim = if prune_coll { f_req } else { f_req.min(f_state_floor) };
            verts_f[idx] < f_lim - 1e-12
        });
        if all_uncoll {
            return TriAuditOut { code: 1, max_ub: f64::NEG_INFINITY, leaves: 1, ce: [0.0; 4] };
        }
    }

    // Verificar dominio y factibilidad colateral en los 3 vértices de la malla
    let k_dom_lo = grid_ew.k_nodes[0] - 1e-12;
    let k_dom_hi = grid_ew.k_nodes[grid_ew.n_k - 1] + 1e-12;
    let f_dom_lo = grid_ew.f_nodes[0] - 1e-12;
    let f_dom_hi = grid_ew.f_nodes[grid_ew.n_f - 1] + 1e-12;
    for &idx in &[i0, i1, i2] {
        let kp_i = kp_v[idx];
        let fp_i = fp_v[idx];
        let lp_i = lp_v[idx];
        if kp_i <= 0.0 || kp_i < k_dom_lo || kp_i > k_dom_hi
            || fp_i < f_dom_lo || fp_i > f_dom_hi
            || lp_i < 0.0 || lp_i >= 1.0
            || (kp_min_domain > 0.0 && kp_i < kp_min_domain - 1e-12)
        {
            return TriAuditOut { code: -1, max_ub: f64::NAN, leaves: 1, ce: [verts_k[idx], verts_f[idx], kp_i, fp_i] };
        }
        if fp_i < 0.0 {
            let f_slack = Iv::pt(fp_i).add(p.phi.mul(Iv::pt(kp_i).add(p.kappa0)));
            if f_slack.hi < -1e-12 {
                return TriAuditOut { code: -1, max_ub: f64::NAN, leaves: 1, ce: [verts_k[idx], verts_f[idx], kp_i, fp_i] };
            }
        }
    }

    let te_w = TriEval::new(verts_k, verts_f, w_curr, i0, i1, i2);
    let te_kp = TriEval::new(verts_k, verts_f, kp_v, i0, i1, i2);
    let te_fp = TriEval::new(verts_k, verts_f, fp_v, i0, i1, i2);
    let te_lp = TriEval::new(verts_k, verts_f, lp_v, i0, i1, i2);

    let one_m_eta = Iv::pt(1.0).sub(p.eta);
    stack.clear();
    stack.push(DyadicTri::ROOT);
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    while let Some(dt) = stack.pop() {
        leaves += 1;
        let verts = dt.vertices();
        let (mut k_lo, mut k_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut f_lo, mut f_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut kp_lo, mut kp_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut fp_lo, mut fp_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let (mut lp_lo, mut lp_hi) = (f64::INFINITY, f64::NEG_INFINITY);
        let mut w_hi = f64::NEG_INFINITY;

        for &(u, v) in &verts {
            let kv = te_w.eval_k(u, v);
            let fv = te_w.eval_f(u, v);
            let wv = te_w.eval_y(u, v);
            let kpv = te_kp.eval_y(u, v);
            let fpv = te_fp.eval_y(u, v);
            let lpv = te_lp.eval_y(u, v);
            k_lo = k_lo.min(kv.lo); k_hi = k_hi.max(kv.hi);
            f_lo = f_lo.min(fv.lo); f_hi = f_hi.max(fv.hi);
            kp_lo = kp_lo.min(kpv.lo); kp_hi = kp_hi.max(kpv.hi);
            fp_lo = fp_lo.min(fpv.lo); fp_hi = fp_hi.max(fpv.hi);
            lp_lo = lp_lo.min(lpv.lo); lp_hi = lp_hi.max(lpv.hi);
            w_hi = w_hi.max(wv.hi);
        }

        if kp_lo <= 0.0 || lp_lo < 0.0 || lp_hi >= 1.0 {
            return TriAuditOut { code: -1, max_ub: f64::NAN, leaves, ce: [k_lo, f_lo, kp_lo, lp_hi] };
        }
        // Poda colateral dentro del subtriángulo sobre estado entrante
        let f_coll_min = (phi_st.neg().mul(Iv::pt(k_hi).add(p.kappa0))).lo;
        if prune_coll {
            if f_hi < f_coll_min {
                continue;
            }
        } else if f_state_floor.is_finite() && f_hi < f_coll_min.min(f_state_floor) {
            continue;
        }
        let f_sign_p: i8 = if fp_lo >= 0.0 { 1 } else if fp_hi <= 0.0 { -1 } else { 0 };
        let (a_lo, a_hi) = if f_sign_p != 0 {
            let a_iv = eval_a_iv(Iv::raw(kp_lo, kp_hi), Iv::raw(fp_lo, fp_hi), f_sign_p, p);
            (a_iv.lo, a_iv.hi)
        } else {
            let a_neg = eval_a_iv(Iv::raw(kp_lo, kp_hi), Iv::raw(fp_lo, 0.0), -1, p);
            let a_pos = eval_a_iv(Iv::raw(kp_lo, kp_hi), Iv::raw(0.0, fp_hi), 1, p);
            (a_neg.lo.min(a_pos.lo), a_neg.hi.max(a_pos.hi))
        };

        let prod_lo = eval_prod_iv(Iv::pt(k_lo), Iv::pt(lp_lo), p).lo;
        let r_lo = p.q.mul(Iv::pt(k_lo)).add(Iv::pt(f_lo)).add(Iv::pt(prod_lo)).lo;
        let c_lo = (r_lo - a_hi).next_down();
        if c_lo > 0.0 {
            let u_lo = p.eta.mul(iv_ln_pt(c_lo)).add(one_m_eta.mul(iv_ln_pt(Iv::sub_pt(1.0, lp_hi).lo))).lo;
            let ew_lo = grid_ew.box_lo(kp_lo, kp_hi, fp_lo, fp_hi);
            let ub_direct = ((w_hi - u_lo).next_up() - ew_lo).next_up();
            if ub_direct <= 0.0 {
                max_ub = max_ub.max(ub_direct);
                continue;
            }

            let (um, vm) = dt.ref_point();
            let km = te_w.eval_k(um, vm);
            let fm = te_w.eval_f(um, vm);
            let kpm = te_kp.eval_y(um, vm);
            let fpm = te_fp.eval_y(um, vm);
            let lpm = te_lp.eval_y(um, vm);
            let mut ub = ub_direct;

            if kpm.lo > 0.0 && lpm.lo >= 0.0 && lpm.hi < 1.0 {
                let f_sign_m: i8 = if fpm.lo >= 0.0 { 1 } else if fpm.hi <= 0.0 { -1 } else { 0 };
                let am = if f_sign_m != 0 {
                    eval_a_iv(kpm, fpm, f_sign_m, p)
                } else {
                    let a_neg = eval_a_iv(kpm, Iv::raw(fpm.lo, 0.0), -1, p);
                    let a_pos = eval_a_iv(kpm, Iv::raw(0.0, fpm.hi), 1, p);
                    Iv::raw(a_neg.lo.min(a_pos.lo), a_neg.hi.max(a_pos.hi))
                };
                let prod_m = eval_prod_iv(km, lpm, p);
                let rm = p.q.mul(km).add(fm).add(prod_m);
                let cm = rm.sub(am);
                let one_m_lpm = Iv::pt(1.0).sub(lpm);
                if cm.lo > 0.0 && one_m_lpm.lo > 0.0 {
                    let ln_cm = Iv::raw(iv_ln_pt(cm.lo).lo, iv_ln_pt(cm.hi).hi);
                    let ln_lm = Iv::raw(iv_ln_pt(one_m_lpm.lo).lo, iv_ln_pt(one_m_lpm.hi).hi);
                    let u_m = p.eta.mul(ln_cm).add(one_m_eta.mul(ln_lm));
                    let ew_m = grid_ew.eval_point(kpm, fpm);
                    let diff_m = te_w.eval_y(um, vm).sub(ew_m);
                    let cert_viol = (diff_m.lo - u_m.hi).next_down();
                    let f_coll_mid_hi = (phi_st.neg().mul(km.add(p.kappa0))).hi;
                    let mid_coll_ok = if prune_coll {
                        fm.lo >= f_coll_mid_hi
                    } else if f_state_floor.is_finite() {
                        fm.lo >= f_coll_mid_hi.min(f_state_floor)
                    } else {
                        true
                    };
                    if cert_viol > 0.0 && mid_coll_ok {
                        return TriAuditOut {
                            code: 0,
                            max_ub: cert_viol,
                            leaves,
                            ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), 0.0, 0.0],
                        };
                    }

                    let k_box = Iv::raw(k_lo, k_hi);
                    let lp_box = Iv::raw(lp_lo, lp_hi);
                    let one_m_lp_box = Iv::pt(1.0).sub(lp_box);
                    let prod_hi = eval_prod_iv(Iv::pt(k_hi), Iv::pt(lp_hi), p).hi;
                    let r_hi = p.q.mul(Iv::pt(k_hi)).add(Iv::pt(f_hi)).add(Iv::pt(prod_hi)).hi;
                    let c_hi = (r_hi - a_lo).next_up().max(c_lo);
                    if k_lo > 0.0 && one_m_lp_box.lo > 0.0 {
                        let c_box = Iv::raw(c_lo, c_hi);
                        let (fk_iv, fl_iv) = derivs_prod_iv(k_box, lp_box, p);
                        let kp_box = Iv::raw(kp_lo, kp_hi);
                        let (da_dk, da_df) = if f_sign_p != 0 {
                            derivs_a_iv(kp_box, Iv::raw(fp_lo, fp_hi), f_sign_p, p)
                        } else {
                            let (dk0, df0) = derivs_a_iv(kp_box, Iv::raw(fp_lo, 0.0), -1, p);
                            let (dk1, df1) = derivs_a_iv(kp_box, Iv::raw(0.0, fp_hi), 1, p);
                            (
                                Iv::raw(dk0.lo.min(dk1.lo), dk0.hi.max(dk1.hi)),
                                Iv::raw(df0.lo.min(df1.lo), df0.hi.max(df1.hi)),
                            )
                        };
                        let dr_du = p.q.add(fk_iv).mul(te_w.dk1).add(te_w.df1).add(fl_iv.mul(te_lp.dy1));
                        let dr_dv = p.q.add(fk_iv).mul(te_w.dk2).add(te_w.df2).add(fl_iv.mul(te_lp.dy2));
                        let da_du = da_dk.mul(te_kp.dy1).add(da_df.mul(te_fp.dy1));
                        let da_dv = da_dk.mul(te_kp.dy2).add(da_df.mul(te_fp.dy2));
                        let dc_du = dr_du.sub(da_du);
                        let dc_dv = dr_dv.sub(da_dv);

                        let (dew_dk, dew_df) = grid_ew.derivs_box(kp_lo, kp_hi, fp_lo, fp_hi);
                        let dew_du = dew_dk.mul(te_kp.dy1).add(dew_df.mul(te_fp.dy1));
                        let dew_dv = dew_dk.mul(te_kp.dy2).add(dew_df.mul(te_fp.dy2));
                        let ddiff_du = te_w.dy1.sub(dew_du);
                        let ddiff_dv = te_w.dy2.sub(dew_dv);

                        let du_dc = p.eta.div(c_box);
                        let du_dlp = one_m_eta.neg().div(one_m_lp_box);
                        let du_du = du_dc.mul(dc_du).add(du_dlp.mul(te_lp.dy1));
                        let du_dv = du_dc.mul(dc_dv).add(du_dlp.mul(te_lp.dy2));
                        let gg_u = ddiff_du.sub(du_du);
                        let gg_v = ddiff_dv.sub(du_dv);

                        let mut dev_hi = f64::NEG_INFINITY;
                        for &(u, v) in &verts {
                            let d = gg_u.scale_pt(u - um).add(gg_v.scale_pt(v - vm));
                            dev_hi = dev_hi.max(d.hi);
                        }
                        let r_mid = diff_m.sub(u_m);
                        let ub_cent = (r_mid.hi + dev_hi).next_up();
                        ub = ub_direct.min(ub_cent);
                        if ub <= 0.0 {
                            max_ub = max_ub.max(ub);
                            continue;
                        }
                    }
                }
            }
            if dt.h <= min_h || leaves >= max_leaves_tri {
                return TriAuditOut {
                    code: 0,
                    max_ub: ub,
                    leaves,
                    ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), 0.0, 0.0],
                };
            }
        } else if dt.h <= min_h || leaves >= max_leaves_tri {
            let (um, vm) = dt.ref_point();
            let km = te_w.eval_k(um, vm);
            let fm = te_w.eval_f(um, vm);
            return TriAuditOut {
                code: 0,
                max_ub: f64::INFINITY,
                leaves,
                ce: [0.5 * (km.lo + km.hi), 0.5 * (fm.lo + fm.hi), c_lo, 0.0],
            };
        }

        for child in dt.split4() {
            stack.push(child);
        }
    }
    TriAuditOut { code: 1, max_ub, leaves, ce: [0.0; 4] }
}

#[no_mangle]
pub extern "C" fn rs2_verify_witness_2d(
    n_k: usize,
    k_nodes_ptr: *const f64,
    n_f: usize,
    f_nodes_ptr: *const f64,
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    w_curr_ptr: *const f64,
    w_g_ptr: *const f64,
    w_b_ptr: *const f64,
    kp_ptr: *const f64,
    fp_ptr: *const f64,
    lp_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    params_ptr: *const RegimeParamsC,
    target_tag_mask: u8,
    min_h: f64,
    max_leaves: u64,
    prune_coll: u8,
    phi_state_max: f64,
    f_state_floor: f64,
    k_ss_buf: f64,
    phi_low_buf: f64,
    kp_min_domain: f64,
) -> MultiCEResult {
    let mut out = MultiCEResult { passed: 1, n_ce: 0, max_ub: f64::NEG_INFINITY, leaves: 0, ces: [[0.0; 4]; 512] };
    let p_c = unsafe { &*params_ptr };
    let p = RegimeParams::from(p_c);
    if !check_lemma1_iv(&p) {
        out.passed = -1;
        out.max_ub = f64::NAN;
        return out;
    }

    let k_nodes = unsafe { slice::from_raw_parts(k_nodes_ptr, n_k) };
    let f_nodes = unsafe { slice::from_raw_parts(f_nodes_ptr, n_f) };
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let w_curr = unsafe { slice::from_raw_parts(w_curr_ptr, n_verts) };
    let w_g = unsafe { slice::from_raw_parts(w_g_ptr, n_verts) };
    let w_b = unsafe { slice::from_raw_parts(w_b_ptr, n_verts) };
    let kp_v = unsafe { slice::from_raw_parts(kp_ptr, n_verts) };
    let fp_v = unsafe { slice::from_raw_parts(fp_ptr, n_verts) };
    let lp_v = unsafe { slice::from_raw_parts(lp_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };

    let grid_ew = match GridEw2D::new(k_nodes, f_nodes, verts_k, verts_f, w_g, w_b, &p) {
        Some(g) => g,
        None => {
            out.passed = -1;
            out.max_ub = f64::NAN;
            return out;
        }
    };

    let active_tris: Vec<usize> = (0..n_tris)
        .filter(|&t_idx| (target_tag_mask & (1u8 << tri_tag[t_idx])) != 0)
        .collect();
    if active_tris.is_empty() {
        return out;
    }

    let max_leaves_tri = (max_leaves / (active_tris.len() as u64).max(1)).max(50_000);
    let n_threads = get_rust_threads(active_tris.len());
    let next_idx = AtomicUsize::new(0);

    let partial: Vec<(u64, f64, bool, Vec<(f64, usize, [f64; 4])>)> = std::thread::scope(|s| {
        let mut handles = Vec::with_capacity(n_threads);
        for _ in 0..n_threads {
            let p_ref = &p;
            let gew_ref = &grid_ew;
            let active_ref = &active_tris;
            let next_ref = &next_idx;
            handles.push(s.spawn(move || {
                let mut stack: Vec<DyadicTri> = Vec::with_capacity(256);
                let mut loc_leaves = 0u64;
                let mut loc_max_ub = f64::NEG_INFINITY;
                let mut loc_err = false;
                let mut loc_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
                loop {
                    let pos = next_ref.fetch_add(1, Ordering::Relaxed);
                    if pos >= active_ref.len() {
                        break;
                    }
                    let t_idx = active_ref[pos];
                    let res = verify_witness_tri(
                        t_idx, verts_k, verts_f, w_curr, kp_v, fp_v, lp_v,
                        gew_ref, tris, p_ref, min_h, max_leaves_tri, prune_coll != 0, phi_state_max, f_state_floor, k_ss_buf, phi_low_buf, kp_min_domain, &mut stack,
                    );
                    loc_leaves += res.leaves;
                    if res.code == -1 {
                        loc_err = true;
                        loc_ces.push((f64::INFINITY, t_idx, res.ce));
                        break;
                    } else if res.code == 0 {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                        loc_ces.push((res.max_ub, t_idx, res.ce));
                    } else {
                        loc_max_ub = loc_max_ub.max(res.max_ub);
                    }
                }
                (loc_leaves, loc_max_ub, loc_err, loc_ces)
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap()).collect()
    });

    let mut all_ces: Vec<(f64, usize, [f64; 4])> = Vec::new();
    for (ll, lm, le, lc) in partial {
        out.leaves += ll;
        out.max_ub = out.max_ub.max(lm);
        if le {
            out.passed = -1;
            out.max_ub = f64::NAN;
        }
        all_ces.extend(lc);
    }

    if out.passed == -1 {
        all_ces.sort_by(|a, b| a.1.cmp(&b.1));
        if let Some((_, _, ce)) = all_ces.first() {
            out.ces[0] = *ce;
            out.n_ce = 1;
        }
        return out;
    }

    if !all_ces.is_empty() {
        out.passed = 0;
        all_ces.sort_by(|a, b| {
            b.0.partial_cmp(&a.0)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.1.cmp(&b.1))
        });
        let take = all_ces.len().min(512);
        out.n_ce = take as u32;
        for (idx, (_, _, ce)) in all_ces.into_iter().take(take).enumerate() {
            out.ces[idx] = ce;
        }
    }
    out
}

// =============================================================================
// 5. MODO AUTARQUÍA 1D/2D (REGRESIÓN EXACTA d=1 -> d=2 Y AUDITORÍA DE PSI_DEF)
// =============================================================================

/// Etapa 1 en autarquía (1D en K'): verifica beta * E[F(K')] - J(K') <= 0 sobre [K_lo, K_hi].
#[no_mangle]
pub extern "C" fn rs2_verify_autarky_stage1_1d(
    n_k: usize,
    k_nodes_ptr: *const f64,
    f_g_ptr: *const f64,
    f_b_ptr: *const f64,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    params_ptr: *const RegimeParamsC,
    k_start: f64,
    k_end: f64,
    min_dk: f64,
    max_leaves: u64,
) -> AuditResult2D {
    let p = RegimeParams::from(unsafe { &*params_ptr });
    let k_nodes = unsafe { slice::from_raw_parts(k_nodes_ptr, n_k) };
    let f_g = unsafe { slice::from_raw_parts(f_g_ptr, n_k) };
    let f_b = unsafe { slice::from_raw_parts(f_b_ptr, n_k) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };
    let j_pwl = match Pwl1D::new(a_knots, j_vals) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };

    let w_g = p.beta.mul(p.p_trans[0]);
    let w_b = p.beta.mul(p.p_trans[1]);
    let mut stack: Vec<(f64, f64)> = Vec::new();
    let mut max_ub = f64::NEG_INFINITY;
    let mut leaves: u64 = 0;

    for i in 0..(n_k - 1) {
        if k_nodes[i + 1] <= k_start || k_nodes[i] >= k_end {
            continue;
        }
        let lo = k_nodes[i].max(k_start);
        let hi = k_nodes[i + 1].min(k_end);
        let k0 = k_nodes[i];
        let dk = Iv::sub_pt(k_nodes[i + 1], k0);
        let y0 = w_g.mul(Iv::pt(f_g[i])).add(w_b.mul(Iv::pt(f_b[i])));
        let dy_g = Iv::sub_pt(f_g[i + 1], f_g[i]);
        let dy_b = Iv::sub_pt(f_b[i + 1], f_b[i]);
        let slope_lhs = w_g.mul(dy_g).add(w_b.mul(dy_b)).div(dk);

        stack.clear();
        stack.push((lo, hi));
        while let Some((kl, kh)) = stack.pop() {
            leaves += 1;
            let lhs_l = y0.add(slope_lhs.mul(Iv::sub_pt(kl, k0)));
            let lhs_h = y0.add(slope_lhs.mul(Iv::sub_pt(kh, k0)));
            let lhs_hi = lhs_l.hi.max(lhs_h.hi);
            let j_lo = j_pwl.eval_pt(kl).lo;
            let ub_dir = (lhs_hi - j_lo).next_up();
            if ub_dir <= 0.0 {
                max_ub = max_ub.max(ub_dir);
                continue;
            }
            let (c_under, g_under) = j_pwl.lower_affine_envelope(kl, kh);
            let km = 0.5 * (kl + kh);
            let h = 0.5 * (kh - kl);
            let lhs_m = y0.add(slope_lhs.mul(Iv::sub_pt(km, k0)));
            let r_m = lhs_m.sub(c_under.add(g_under.mul(Iv::sub_pt(km, kl))));
            let g_net = slope_lhs.sub(g_under);
            let ub_cent = (r_m.hi + g_net.mul(Iv::raw(-h, h)).hi).next_up();
            let ub = ub_dir.min(ub_cent);
            if ub <= 0.0 {
                max_ub = max_ub.max(ub);
                continue;
            }
            if (kh - kl) <= min_dk || leaves >= max_leaves {
                return AuditResult2D { passed: 0, max_ub: ub, leaves, worst_ce: [km, 0.0, 0.0, 0.0] };
            }
            stack.push((kl, km));
            stack.push((km, kh));
        }
    }
    AuditResult2D { passed: 1, max_ub, leaves, worst_ce: [0.0; 4] }
}

/// Etapa 2 en autarquía (2D en (K, L) con f === 0).
#[no_mangle]
pub extern "C" fn rs2_verify_autarky_stage2_2d(
    n_k: usize,
    k_nodes_ptr: *const f64,
    lhs_ptr: *const f64,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    witness_ptr: *const f64,    // nullable
    j_psi_vals_ptr: *const f64, // nullable
    params_ptr: *const RegimeParamsC,
    k_start: f64,
    k_end: f64,
    min_dk: f64,
    min_dl: f64,
    max_leaves: u64,
) -> AuditResult2D {
    let p = RegimeParams::from(unsafe { &*params_ptr });
    let k_nodes = unsafe { slice::from_raw_parts(k_nodes_ptr, n_k) };
    let lhs_vals = unsafe { slice::from_raw_parts(lhs_ptr, n_k) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };
    let j_pwl = match Pwl1D::new_with_eta(a_knots, j_vals, p.eta) {
        Some(pwl) => pwl,
        None => return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: 0, worst_ce: [0.0; 4] },
    };
    let w_slice = if !witness_ptr.is_null() { Some(unsafe { slice::from_raw_parts(witness_ptr, n_k) }) } else { None };
    let jp_pwl = if !j_psi_vals_ptr.is_null() {
        Pwl1D::new_with_eta(a_knots, unsafe { slice::from_raw_parts(j_psi_vals_ptr, n_a) }, p.eta)
    } else {
        None
    };

    let active_intervals: Vec<usize> = (0..(n_k - 1))
        .filter(|&i| k_nodes[i + 1] > k_start && k_nodes[i] < k_end)
        .collect();
    if active_intervals.is_empty() {
        return AuditResult2D { passed: 1, max_ub: f64::NEG_INFINITY, leaves: 0, worst_ce: [0.0; 4] };
    }

    let one_m_eta = Iv::pt(1.0).sub(p.eta);
    let max_leaves_int = max_leaves;
    let n_threads = get_rust_threads(active_intervals.len());
    let next_idx = AtomicUsize::new(0);

    let results: Vec<(usize, TriAuditOut)> = std::thread::scope(|s| {
        let mut handles = Vec::with_capacity(n_threads);
        for _ in 0..n_threads {
            let p_ref = &p;
            let jp_ref = &j_pwl;
            let jpsi_ref = jp_pwl.as_ref();
            let act_ref = &active_intervals;
            let next_ref = &next_idx;
            handles.push(s.spawn(move || {
                let mut stack: Vec<(f64, f64, f64, f64)> = Vec::with_capacity(256);
                let mut loc_out: Vec<(usize, TriAuditOut)> = Vec::with_capacity(act_ref.len() / n_threads + 1);
                loop {
                    let pos = next_ref.fetch_add(1, Ordering::Relaxed);
                    if pos >= act_ref.len() {
                        break;
                    }
                    let i = act_ref[pos];
                    let klo_i = k_nodes[i].max(k_start);
                    let khi_i = k_nodes[i + 1].min(k_end);
                    let k0 = k_nodes[i];
                    let dk = Iv::sub_pt(k_nodes[i + 1], k0);
                    let y0 = lhs_vals[i];
                    let slope_y = Iv::sub_pt(lhs_vals[i + 1], y0).div(dk);
                    let w0 = w_slice.map(|w| w[i]);
                    let slope_w = w_slice.map(|w| Iv::sub_pt(w[i + 1], w[i]).div(dk));

                    let lhs_min_i = Iv::pt(y0).add(slope_y.mul(Iv::sub_pt(klo_i, k0))).lo
                        .min(Iv::pt(y0).add(slope_y.mul(Iv::sub_pt(khi_i, k0))).lo);
                    let r_max_i = p_ref.q.mul(Iv::pt(khi_i)).add(eval_prod_iv(Iv::pt(khi_i), Iv::pt(1.0), p_ref)).hi;
                    let l_cut_opt = compute_l_cutoff_from_bounds(r_max_i, lhs_min_i, jp_ref, p_ref);
                    let l_cut_i = l_cut_opt.unwrap_or(1.0 - 1e-15);

                    stack.clear();
                    stack.push((klo_i, khi_i, 0.0, l_cut_i));
                    let mut int_max_ub = f64::NEG_INFINITY;
                    let mut int_leaves = 0u64;
                    let mut int_res: Option<TriAuditOut> = None;

                    while let Some((kl, kh, ll, lh)) = stack.pop() {
                        int_leaves += 1;
                        let k_box = Iv::raw(kl, kh);
                        let l_box = Iv::raw(ll, lh);
                        let yl = Iv::pt(y0).add(slope_y.mul(Iv::sub_pt(kl, k0)));
                        let yh = Iv::pt(y0).add(slope_y.mul(Iv::sub_pt(kh, k0)));
                        let lhs_min = yl.lo.min(yh.lo);

                        let prod_box = eval_prod_iv(k_box, l_box, p_ref);
                        let r_hi = p_ref.q.mul(Iv::pt(kh)).add(prod_box).hi;
                        if r_hi <= jp_ref.knots_a[0] {
                            continue;
                        }
                        let leisure_hi = one_m_eta.mul(iv_ln_pt(Iv::sub_pt(1.0, ll).hi)).hi;

                        if let (Some(w0v), Some(sw), Some(jp)) = (w0, slope_w, jpsi_ref) {
                            let wl = Iv::pt(w0v).add(sw.mul(Iv::sub_pt(kl, k0)));
                            let wh = Iv::pt(w0v).add(sw.mul(Iv::sub_pt(kh, k0)));
                            let w_min = wl.lo.min(wh.lo);
                            let mut psi_hi = f64::NEG_INFINITY;
                            for j in 0..jp.slopes.len() {
                                if r_hi <= jp.knots_a[j] { break; }
                                psi_hi = psi_hi.max(phi_j_and_deriv(Iv::pt(r_hi), j, jp, p_ref.eta).0.hi);
                            }
                            if (psi_hi + leisure_hi).next_up() < w_min {
                                continue;
                            }
                        }

                        let km = 0.5 * (kl + kh);
                        let lm = 0.5 * (ll + lh);
                        let hk = 0.5 * (kh - kl);
                        let hl = 0.5 * (lh - ll);
                        let r_mid = p_ref.q.mul(Iv::pt(km)).add(eval_prod_iv(Iv::pt(km), Iv::pt(lm), p_ref));
                        let lhs_m = Iv::pt(y0).add(slope_y.mul(Iv::sub_pt(km, k0)));
                        let leisure_m = one_m_eta.mul(Iv::sub_pt(1.0, lm).ln());

                        let mut box_ub = f64::NEG_INFINITY;
                        let mut worst_a_star = jp_ref.knots_a[0];
                        let mut err_k = 0.0_f64;
                        let mut err_l = 0.0_f64;

                        for j in 0..jp_ref.slopes.len() {
                            if r_hi <= jp_ref.knots_a[j] { break; }
                            let (phi_hi_iv, _, a_ce_fast) = phi_j_and_deriv(Iv::pt(r_hi), j, jp_ref, p_ref.eta);
                            let ub_fast = ((phi_hi_iv.hi + leisure_hi).next_up() - lhs_min).next_up();
                            if ub_fast <= 0.0 {
                                box_ub = box_ub.max(ub_fast);
                                continue;
                            }
                            let mut ub_j = ub_fast;
                            let mut a_ce_j = a_ce_fast;
                            if r_mid.lo > jp_ref.knots_a[j] {
                                let (df_dk, df_dl) = derivs_prod_iv(k_box, l_box, p_ref);
                                let dr_dk = p_ref.q.add(df_dk);
                                let (phi_m, slope_p, a_ce_m) = phi_j_and_deriv(r_mid, j, jp_ref, p_ref.eta);
                                a_ce_j = a_ce_m;
                                let r_cent_m = phi_m.add(leisure_m).sub(lhs_m);
                                let gk = slope_p.mul(dr_dk).sub(slope_y);
                                let gl = slope_p.mul(df_dl).sub(one_m_eta.div(Iv::sub_pt(1.0, lm)));
                                let dk_dev = gk.mul(Iv::raw(-hk, hk)).hi;
                                let dl_dev = gl.mul(Iv::raw(-hl, hl)).hi;
                                let ub_cent = ((r_cent_m.hi + dk_dev).next_up() + dl_dev).next_up();
                                if ub_cent < ub_j {
                                    ub_j = ub_cent;
                                    if ub_j > 0.0 {
                                        err_k = err_k.max(dk_dev.abs());
                                        err_l = err_l.max(dl_dev.abs());
                                    }
                                }
                            } else {
                                let (df_dk, df_dl) = derivs_prod_iv(k_box, l_box, p_ref);
                                err_k = err_k.max((p_ref.q.hi + df_dk.hi) * hk);
                                err_l = err_l.max(df_dl.hi * hl);
                            }
                            if ub_j > box_ub {
                                box_ub = ub_j;
                                worst_a_star = a_ce_j;
                            }
                        }

                        if box_ub <= 0.0 {
                            if l_cut_opt.is_none() && (lh - (1.0 - 1e-15)).abs() <= 1e-16 {
                                let r_hi_1 = p_ref.q.mul(Iv::pt(kh)).add(eval_prod_iv(Iv::pt(kh), Iv::pt(1.0), p_ref)).hi;
                                let mut phi_sub_hi = f64::NEG_INFINITY;
                                for j in 0..jp_ref.slopes.len() {
                                    if r_hi_1 <= jp_ref.knots_a[j] { break; }
                                    phi_sub_hi = phi_sub_hi.max(phi_j_and_deriv(Iv::pt(r_hi_1), j, jp_ref, p_ref.eta).0.hi);
                                }
                                let leis_tail = one_m_eta.mul(Iv::pt(iv_ln_pt(Iv::sub_pt(1.0, lh).hi).hi)).hi;
                                if (phi_sub_hi + leis_tail).next_up() > lhs_min {
                                    if (kh - kl) <= min_dk || int_leaves >= max_leaves_int {
                                        int_res = Some(TriAuditOut { code: -1, max_ub: f64::NAN, leaves: int_leaves, ce: [km, 0.0, lh, 0.0] });
                                        break;
                                    }
                                    stack.push((kl, km, ll, lh));
                                    stack.push((km, kh, ll, lh));
                                    continue;
                                }
                            }
                            int_max_ub = int_max_ub.max(box_ub);
                            continue;
                        }
                        let can_k = (kh - kl) > min_dk;
                        let can_l = (lh - ll) > min_dl;
                        if (!can_k && !can_l) || int_leaves >= max_leaves_int {
                            int_res = Some(TriAuditOut { code: 0, max_ub: box_ub, leaves: int_leaves, ce: [km, 0.0, lm, worst_a_star] });
                            break;
                        }
                        if can_l && (!can_k || err_l >= err_k) {
                            stack.push((kl, kh, ll, lm));
                            stack.push((kl, kh, lm, lh));
                        } else {
                            stack.push((kl, km, ll, lh));
                            stack.push((km, kh, ll, lh));
                        }
                    }

                    loc_out.push((i, int_res.unwrap_or(TriAuditOut { code: 1, max_ub: int_max_ub, leaves: int_leaves, ce: [0.0; 4] })));
                }
                loc_out
            }));
        }
        handles.into_iter().flat_map(|h| h.join().unwrap()).collect()
    });

    let mut total_leaves = 0u64;
    let mut max_ub = f64::NEG_INFINITY;
    let mut err_res: Option<(usize, TriAuditOut)> = None;
    let mut fail_res: Option<(usize, TriAuditOut)> = None;

    for (i, res) in results {
        total_leaves += res.leaves;
        if res.code == -1 {
            if err_res.map_or(true, |(ei, _)| i < ei) {
                err_res = Some((i, res));
            }
        } else if res.code == 0 {
            if fail_res.map_or(true, |(fi, fr)| res.max_ub > fr.max_ub || (res.max_ub == fr.max_ub && i < fi)) {
                fail_res = Some((i, res));
            }
        } else {
            max_ub = max_ub.max(res.max_ub);
        }
    }

    if let Some((_, res)) = err_res {
        return AuditResult2D { passed: -1, max_ub: f64::NAN, leaves: total_leaves, worst_ce: res.ce };
    }
    if let Some((_, res)) = fail_res {
        return AuditResult2D { passed: 0, max_ub: res.max_ub, leaves: total_leaves, worst_ce: res.ce };
    }
    AuditResult2D { passed: 1, max_ub, leaves: total_leaves, worst_ce: [0.0; 4] }
}

/// Chequeo de invariantes de entrada (Lema 1 + colateral + malla + pendientes + extensión horizontal en H).
#[no_mangle]
pub extern "C" fn rs2_check_invariants(
    n_verts: usize,
    verts_k_ptr: *const f64,
    verts_f_ptr: *const f64,
    n_tris: usize,
    tris_ptr: *const u32,
    tri_tag_ptr: *const u8,
    tri_fsign_ptr: *const i8,
    b_k: f64, h_k: f64, b_f: f64, f_bar: f64,
    n_a: usize,
    a_knots_ptr: *const f64,
    j_vals_ptr: *const f64,
    b_vals_ptr: *const f64, // nullable; si != null verifica extensión horizontal en TAG_H
    params_ptr: *const RegimeParamsC,
) -> i32 {
    let p = RegimeParams::from(unsafe { &*params_ptr });
    if !check_lemma1_iv(&p) {
        return -1;
    }
    let verts_k = unsafe { slice::from_raw_parts(verts_k_ptr, n_verts) };
    let verts_f = unsafe { slice::from_raw_parts(verts_f_ptr, n_verts) };
    let tris = unsafe { slice::from_raw_parts(tris_ptr, n_tris * 3) };
    let tri_tag = unsafe { slice::from_raw_parts(tri_tag_ptr, n_tris) };
    let tri_fsign = unsafe { slice::from_raw_parts(tri_fsign_ptr, n_tris) };
    let a_knots = unsafe { slice::from_raw_parts(a_knots_ptr, n_a) };
    let j_vals = unsafe { slice::from_raw_parts(j_vals_ptr, n_a) };

    if Pwl1D::new(a_knots, j_vals).is_none() {
        return -3;
    }

    let mut k_min = f64::INFINITY;
    let mut k_max = f64::NEG_INFINITY;
    let mut f_min = f64::INFINITY;
    let mut f_max = f64::NEG_INFINITY;
    let mut area_sum = 0.0_f64;
    let eps = 1e-11;

    for t_idx in 0..n_tris {
        let i0 = tris[3 * t_idx] as usize;
        let i1 = tris[3 * t_idx + 1] as usize;
        let i2 = tris[3 * t_idx + 2] as usize;
        if i0 >= n_verts || i1 >= n_verts || i2 >= n_verts {
            return -2;
        }
        let ks = [verts_k[i0], verts_k[i1], verts_k[i2]];
        let fs = [verts_f[i0], verts_f[i1], verts_f[i2]];
        for &kv in &ks { k_min = k_min.min(kv); k_max = k_max.max(kv); }
        for &fv in &fs { f_min = f_min.min(fv); f_max = f_max.max(fv); }

        let area = 0.5 * ((ks[1] - ks[0]) * (fs[2] - fs[0]) - (ks[2] - ks[0]) * (fs[1] - fs[0])).abs();
        area_sum += area;

        if tri_fsign[t_idx] > 0 {
            if fs.iter().any(|&fv| fv < -eps) { return -2; }
        } else if fs.iter().any(|&fv| fv > eps) {
            return -2;
        }

        if tri_tag[t_idx] == TAG_M {
            if ks.iter().any(|&kv| kv < b_k - eps || kv > h_k + eps) { return -2; }
            if fs.iter().any(|&fv| fv < b_f - eps || fv > f_bar + eps) { return -2; }
        } else if tri_tag[t_idx] == TAG_H {
            // H := {K >= h_k} U {K >= b_k, f > f_bar}
            let in_hk = ks.iter().all(|&kv| kv >= h_k - eps);
            let in_hf = ks.iter().all(|&kv| kv >= b_k - eps) && fs.iter().all(|&fv| fv >= f_bar - eps);
            if !(in_hk || in_hf) { return -2; }
        }
    }

    let rect_area = (k_max - k_min) * (f_max - f_min);
    if (area_sum - rect_area).abs() > 1e-9 * rect_area.max(1.0) {
        return -2;
    }

    // Extensión horizontal en H para B_bar: verificar que en triángulos TAG_H, dB/dK == 0
    if !b_vals_ptr.is_null() {
        let b_vals = unsafe { slice::from_raw_parts(b_vals_ptr, n_verts) };
        for t_idx in 0..n_tris {
            if tri_tag[t_idx] != TAG_H {
                continue;
            }
            let i0 = tris[3 * t_idx] as usize;
            let i1 = tris[3 * t_idx + 1] as usize;
            let i2 = tris[3 * t_idx + 2] as usize;
            let pairs = [(i0, i1), (i0, i2), (i1, i2)];
            for &(ia, ib) in &pairs {
                if (verts_f[ia] - verts_f[ib]).abs() < 1e-12 && (b_vals[ia] - b_vals[ib]).abs() > 1e-10 {
                    return -4;
                }
            }
        }
    }
    0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_iv_basic_and_ln() {
        let a = Iv::raw(1.0, 2.0);
        let b = Iv::raw(3.0, 4.0);
        let s = a.add(b);
        assert!(s.lo <= 4.0 && s.hi >= 6.0);
        let ln2 = iv_ln_pt(2.0);
        assert!(ln2.lo > 0.693147 && ln2.hi < 0.693148);
        let mut out_lo = 0.0;
        let mut out_hi = 0.0;
        rs2_test_iv_pow_dyadic(4.0, 4.0, 12, &mut out_lo, &mut out_hi);
        assert!(out_lo <= 8.0 && out_hi >= 8.0);
    }
}
