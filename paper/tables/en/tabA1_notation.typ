#figure(
  table(
    columns: (1.15fr, 2.55fr, 1.15fr),
    inset: 4.5pt,
    align: (left, left, center),
    stroke: 0.45pt + luma(160),
    fill: (x, y) => if y == 0 { rgb("#0b2c4d") } else if calc.even(y) { rgb("#f6f9fc") } else { white },
    table.header(
      text(fill: white, weight: "bold", size: 8.0pt)[Symbol],
      text(fill: white, weight: "bold", size: 8.0pt)[Exact Definition],
      text(fill: white, weight: "bold", size: 8.0pt)[Range / Unit],
    ),
    [#text(size: 7.8pt)[$(K_t, f_t, omega_t)$]], [#text(size: 7.8pt)[Physical capital, net foreign assets ($f < 0$ debt), and Markov regime]], [#text(size: 7.8pt)[$RR_(>0) times RR times {G, B}$]],
    [#text(size: 7.8pt)[$a(K', f', omega)$]], [#text(size: 7.8pt)[Post-decision scalar portfolio $K' + Q(K', f', omega) thin f'$]], [#text(size: 7.8pt)[$a >= 0$]],
    [#text(size: 7.8pt)[$Q(K', f', omega)$]], [#text(size: 7.8pt)[Bond price: $q_s = (1+r_s)^(-1)$ if $f' >= 0$; $[R_(0,omega) + psi_omega (D'\/K')^2]^(-1)$ if $f' < 0$]], [#text(size: 7.8pt)[$(0, q_s]$]],
    [#text(size: 7.8pt)[$Phi_j (R)$]], [#text(size: 7.8pt)[Piecewise concave envelope $max_(a in [a_j, min(a_(j+1), R))) { eta ln(R - a) + J_j + s_j (a - a_j) }$]], [#text(size: 7.8pt)[$C^1$ and concave on $R > a_j$]],
    [#text(size: 7.8pt)[$M \/ cal(D)_"SS" \/ H$]], [#text(size: 7.8pt)[Band $[b_K, h_K) times [b_f, overline(f)]$, buffered domain, and prosperity $H$]], [#text(size: 7.8pt)[Subsets of $RR_(>0) times RR$]],
    [#text(size: 7.8pt)[$Psi_omega, W_omega, B_omega$]], [#text(size: 7.8pt)[Certified value ceiling, explicit success witness, and stopping barrier]], [#text(size: 7.8pt)[Utils]],
    [#text(size: 7.8pt)[$d_"exit" \/ tau_(M^c)$]], [#text(size: 7.8pt)[Global bound $sup_("coll_all") (Psi - B)$ and unconditional exit stopping time]], [#text(size: 7.8pt)[Utils / periods]],
    [#text(size: 7.8pt)[$E_(tau,"ub") \/ T_"ns"$]], [#text(size: 7.8pt)[Doob upper bound $sup EE[tau]$ and non-stationary closure horizon $V_(T_"ns") < W$]], [#text(size: 7.8pt)[Periods]],
  ),
  caption: [Notational disambiguation of the 2D open-economy model (Paper 3).],
) <tab:notation>
