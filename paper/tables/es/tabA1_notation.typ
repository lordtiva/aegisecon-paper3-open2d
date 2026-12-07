#figure(
  table(
    columns: (1.15fr, 2.55fr, 1.15fr),
    inset: 4.5pt,
    align: (left, left, center),
    stroke: 0.45pt + luma(160),
    fill: (x, y) => if y == 0 { rgb("#0b2c4d") } else if calc.even(y) { rgb("#f6f9fc") } else { white },
    table.header(
      text(fill: white, weight: "bold", size: 8.0pt)[Símbolo],
      text(fill: white, weight: "bold", size: 8.0pt)[Definición exacta],
      text(fill: white, weight: "bold", size: 8.0pt)[Rango / Unidad],
    ),
    [#text(size: 7.8pt)[$(K_t, f_t, omega_t)$]], [#text(size: 7.8pt)[Capital físico, activos externos netos ($f < 0$ deuda) y régimen Markoviano]], [#text(size: 7.8pt)[$RR_(>0) times RR times {G, B}$]],
    [#text(size: 7.8pt)[$a(K', f', omega)$]], [#text(size: 7.8pt)[Cartera escalar post-decisión $K' + Q(K', f', omega) thin f'$]], [#text(size: 7.8pt)[$a >= 0$]],
    [#text(size: 7.8pt)[$Q(K', f', omega)$]], [#text(size: 7.8pt)[Precio del bono: $q_s = (1+r_s)^(-1)$ si $f' >= 0$; $[R_(0,omega) + psi_omega (D'\/K')^2]^(-1)$ si $f' < 0$]], [#text(size: 7.8pt)[$(0, q_s]$]],
    [#text(size: 7.8pt)[$Phi_j (R)$]], [#text(size: 7.8pt)[Envolvente cóncava por tramo $max_(a in [a_j, min(a_(j+1), R))) { eta ln(R - a) + J_j + s_j (a - a_j) }$]], [#text(size: 7.8pt)[$C^1$ y cóncava en $R > a_j$]],
    [#text(size: 7.8pt)[$M \/ cal(D)_"SS" \/ H$]], [#text(size: 7.8pt)[Banda $[b_K, h_K) times [b_f, overline(f)]$, dominio amortiguado, y prosperidad $H$]], [#text(size: 7.8pt)[Subconjuntos de $RR_(>0) times RR$]],
    [#text(size: 7.8pt)[$Psi_omega, W_omega, B_omega$]], [#text(size: 7.8pt)[Techo certificado de valor, testigo explícito de éxito y barrera de parada]], [#text(size: 7.8pt)[Utils]],
    [#text(size: 7.8pt)[$d_"exit" \/ tau_(M^c)$]], [#text(size: 7.8pt)[Cota global $sup_("coll_all") (Psi - B)$ y tiempo de parada de salida incondicional]], [#text(size: 7.8pt)[Utils / períodos]],
    [#text(size: 7.8pt)[$E_(tau,"ub") \/ T_"ns"$]], [#text(size: 7.8pt)[Cota superior de Doob $sup EE[tau]$ y horizonte de cierre no estacionario $V_(T_"ns") < W$]], [#text(size: 7.8pt)[Períodos]],
  ),
  caption: [Desambiguación notacional del modelo de economía abierta 2D (Paper 3).],
) <tab:notation>
