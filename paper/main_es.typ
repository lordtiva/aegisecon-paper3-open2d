// ============================================================================
// Manuscrito Principal (Typst — Español):
// Trampas de Deuda, Fuga de Capitales y Escala Mínima Viable:
// Barreras de Bellman Bidimensionales Certificadas bajo Riesgo País
// y Volatilidad Política
// ============================================================================

#import "style.typ": *

#show: aegisecon_paper.with(
  title: "Trampas de Deuda, Fuga de Capitales y Escala Mínima Viable: Barreras de Bellman Bidimensionales Certificadas bajo Riesgo País y Volatilidad Política",
  subtitle: [Descomposición Exacta en Dos Etapas, Síntesis CEGIS-LP sobre Triangulaciones Diádicas y Verificación Determinista sin `libm`],
  short_title: [Trampas de Deuda, Fuga de Capitales y Escala Mínima Viable ($d=2$)],
  paper_num: 3,
  lang: "es",
  date_str: "Diciembre 2026",
  repo_slug: "aegisecon-paper3-open2d",
  abstract: [
    ¿Por qué abrir la cuenta de capital en una economía con rendimientos crecientes puede simultáneamente *expandir* la trampa de fuga rentista para países descapitalizados ($S_"open" (0) > S_"aut"$), habilitar un *Big Push* apalancado dentro del corredor productivo $M$, y bifurcar la respuesta óptima ante el riesgo político entre huida precautoria hacia capital físico y fuga masiva de capitales? En este artículo extendemos la teoría de barreras de Bellman de una a dos variables de estado continuas $(K_t, f_t) in RR_(>0) times RR$ acopladas a un régimen político Markoviano $omega_t in {G, B}$, incorporando deuda soberana con *spread* racional $Q(K',f',omega)$, restricción colateral proporcional pura ($kappa_0 = 0$), *sudden stops* ($phi_B << phi_G$), activos externos líquidos ($f > 0$ a tasa $r_s$) y opción de *default* autárquico tipo Arellano ($chi_"def" = 0.15$). Superando la maldición de la dimensionalidad, aportamos cuatro resultados principales: *(i)* demostramos analíticamente la **descomposición exacta en dos etapas** (5D $arrow.r$ 2D + 3D) mediante la cartera escalar $a(K',f',omega)$ y su envolvente cóncava cerrada $Phi_j (R)$ (Teorema 1), junto con condiciones cerradas en intervalos para su monotonicidad (Lema 1) y una envolvente global de colas Markoviana sin cepo artificial $overline(f)_"cap"$ (Lema 2); *(ii)* en exploración VFI 2D sobre los benchmarks *MVS-Abierta* y *Argentina* ($theta in {1.50, 1.25, 1.125}$), documentamos la Paradoja de la Apertura Financiera Asimétrica, el trade-off Quita vs. Reforma bajo *debt overhang* (en $(0.10, -0.123)$, escape mediante quita $Delta f = +0.0167$ o reforma de $+15%$–$+20%$ en $A_G$) y la bifurcación política de signo al subir $p_"rev": 0 arrow.r 0.20$; *(iii)* certificamos **7 casos congelados** mediante triangulaciones afines, *Branch-and-Bound* determinista `DyadicTri` en Rust sin `libm` y testigo `GridEw2D` (regresión exacta 1D $arrow.r.hook$ 2D en $T_"cert" = 5$, cinco casos abiertos deterministas en $T_"ns" = 4$ incluyendo *debt overhang* heredado $+9.6%$ sobre colateral, y el caso estocástico *Sudden Stop* Markoviano sobre $cal(D)_"SS" (0.10, 0.15, 0.28)$ con cota incondicional de Doob $E_(tau,"ub") = 26.40$ y cero *default*); y *(iv)* validamos el archivo congelado en la capa pública auditable *zero-trust* (`7/7 [PASS]` en Rust DLL y `Decimal` 50d) más rechazo de mutaciones adversarias, y mecanizamos íntegramente las demostraciones analíticas (Lema 1, Lema 2, Teorema 1 y Teorema 2) en Lean 4.36.0 / Mathlib (`1825` líneas en 6 módulos, `0 sorry`, 0 axiomas propios).
  ],
  jel: [`F34`, `F41`, `O11`, `O41`, `H63`, `C61`.],
  keywords: [Trampas de deuda, fuga de capitales, *sudden stop*, puntos de Skiba 2D, barreras de Bellman, descomposición en dos etapas, CEGIS-LP, triangulaciones diádicas, parada opcional de Doob, aritmética de intervalos.],
)

// ============================================================================
// SECCIÓN 1: INTRODUCCIÓN Y MAPA EPISTEMOLÓGICO
// ============================================================================
= Introducción y Mapa Epistemológico

En las economías emergentes sujetas a rendimientos crecientes a escala, la apertura financiera internacional promete acelerar la acumulación de capital mediante financiamiento externo, pero con frecuencia convive con episodios recurrentes de fuga de capitales, *debt overhang* y reversiones abruptas de financiamiento (*sudden stops*). El presente trabajo constituye la tercera entrega de la Serie de Investigación AegisEcon, iniciada sobre el marco de *Barreras de Bellman de Primer Paso* (FPBB) de Milei y Reidel (2026) sobre el modelo unidimensional *Minimum Viable Scale* (MVS) y continuada en Segura (2026a, Paper 1/4) y Segura (2026b, Paper 2/4), donde desarrollamos la síntesis *CEGIS-LP* ($d = 1$) para certificar trayectorias de supervivencia bajo gasto productivo, fragmentación industrial y dinámica *Red Queen*.

Mientras que en economía cerrada ($d = 1$) el ahorro del hogar solo puede canalizarse hacia capital físico doméstico $K_t$ —de modo que la volatilidad política detona una *huida precautoria hacia la seguridad* acumulando más capital para cruzar el umbral de Skiba—, en economía abierta ($d = 2$) la presencia simultánea de activos externos líquidos ($f_t > 0$) y deuda soberana con riesgo país ($f_t < 0$) introduce un canal de arbitraje intertemporal y de disciplina crediticia completamente nuevo. La pregunta central que respondemos es: *bajo qué condiciones estructurales la apertura de la cuenta de capital permite financiar un despegue seguro desde el corredor vulnerable $M$ sin caer en default soberano ni en fuga rentista hacia el exterior, y cómo podemos certificar matemáticamente dicho escape en tiempo finito sobre todo el continuo bidimensional $(K, f)$?*

== Cuatro Contribuciones Estructurales

El manuscrito articula cuatro aportes concretos en teoría económica, exploración numérica, algoritmos de certificación continua y reproducibilidad científica:

1. *Teoría analítica de economía abierta en dos etapas (Sección 4):* Reducimos el operador de Bellman 5D $(K, f, K', f', L)$ a un problema acoplado **2D + 3D** exacto (Teorema 1) introduciendo la cartera escalar post-decisión $a(K', f', omega) = K' + Q(K', f', omega) f'$ y la envolvente cóncava $C^1$ cerrada $Phi_j (R)$. Establecemos condiciones suficientes verificables en aritmética de intervalos para la monotonicidad estricta $partial_(K') a > 0, thin partial_(f') a > 0$ incluso en la frontera colateral (Lema 1), y derivamos una envolvente global de colas Markoviana sin cepo artificial $overline(f)_"cap"$ (Lema 2), acoplando $(C_G, C_B)$ mediante $(I - beta P) C >= gamma$ y partiendo la dominancia sobre el *default* autárquico en $K_"inv" >= Y_("def",max)\/(1 - q)$.
2. *Exploración VFI 2D en Benchmarks MVS-Abierta y Argentina (Sección 5):* Resolvemos numéricamente el modelo en dos etapas sobre $theta in \{1.50, 1.25, 1.125\}$, revelando tres hallazgos económicos: *(a)* la **Paradoja de la Apertura Financiera Asimétrica** ($S_"open" (0) > S_"aut"$ por fuga rentista sin *default*, rescatable solo mediante repatriación $f_0 > 0$); *(b)* el **trade-off Quita vs. Reforma** bajo *debt overhang* (en $(0.10, -0.123)$ para Argentina $theta=1.25$, escape mediante quita $Delta f = +0.0167$ o reforma productiva $+15%$–$+20%$ en $A_G$, frente a insolvencia aritmética insalvable sin quita en $(0.06, -0.220)$); y *(c)* la **bifurcación política de signo** al elevar el riesgo de reversión $p_"rev": 0 arrow.r 0.20$ (huida precautoria $Delta K'_G > 0$ en despegue frente a fuga masiva $Delta K'_G < 0, thin Delta f'_G > 0$ en zona madura para $theta in \{1.25, 1.125\}$).
3. *Motor Bidimensional y 7 Certificados Congelados (Secciones 6 y 7):* Emparejamos un sintetizador CEGIS-LP disperso (`highspy` / Active-Set incremental) con una TCB en Rust sin `libm` ni crates externos sobre malla afín `Mesh2D`, triángulos diádicos `DyadicTri` y testigo 2D `GridEw2D`. Tras superar la prueba exacta de regresión 1D $arrow.r.hook$ 2D (`autarky_regression`, $T_"cert" = 5$), certificamos **5 casos abiertos deterministas** (`prosperity_only`, $T_"ns" = 4$, $T_"cert,det" in \{4, 5\}$, incluyendo sensibilidad $theta in \{1.50, 1.25, 1.125\}$ y *debt overhang* heredado $+9.6%$ sobre colateral) más el **Caso 3 Markoviano con *Sudden Stop*** (`global_unconditional`, $cal(D)_"SS" (0.10, 0.15, 0.28)$, cota incondicional de Doob $E_(tau,"ub") = 26.40$ y cero *default* $W > Psi_"def" + 1.285$).
4. *Auditoría independiente sin `libm` y transparencia epistemológica (Sección 8):* Congelamos el archivo `certificates/cegis_certificates.json.xz` en la capa pública auditable *zero-trust* (`7/7 [PASS]` en Rust DLL y en Python `Decimal` 50d), validamos el rechazo determinista de mutaciones adversarias (`tests/test_audit_mutations.py`), delimitamos la frontera de la TCB y mecanizamos íntegramente las pruebas analíticas en Lean 4.36.0 (`1825` líneas en 6 módulos, `0 sorry`, 0 axiomas propios).

== Mapa Epistemológico

Siguiendo la disciplina de confianza cero de la serie, la Tabla 1 separa explícitamente qué enunciados descansan en demostraciones analíticas mecanizadas en Lean 4.36.0 (`0 sorry`, 0 axiomas propios), qué garantías provienen de aritmética de intervalos certificada en Rust sin `libm` y `Decimal` 50d, y qué resultados corresponden a exploración numérica en VFI 2D.

#include "tables/es/tab1_epistemic_map.typ"

// ============================================================================
// SECCIÓN 2: LITERATURA RELACIONADA
// ============================================================================
= Literatura Relacionada

Este trabajo conecta tres literaturas que raramente convergen en un marco unificado de garantías formales: trampas de pobreza con no convexidades, deuda soberana con paradas súbitas, y verificación continua de sistemas dinámicos no lineales.

== Trampas de Pobreza, Separatrices de Skiba y *Big Push* Apalancado

Desde Skiba (1978), Majumdar y Mitra (1982) y Dechert y Nishimura (1983), las tecnologías con rendimientos crecientes locales generan cuencas de atracción múltiples separadas por un umbral de indiferencia (punto de Skiba). Mientras la literatura clásica se concentró en caracterizaciones cualitativas o simulaciones en grilla en economías cerradas (Kamihigashi y Roy, 2007; Wagener, 2003; Kraay y McKenzie, 2014), Milei y Reidel (2026) y Segura (2026a, 2026b) demostraron que es posible certificar cotas explícitas de tiempo finito mediante barreras de Bellman. Al abrir la economía al crédito y al ahorro externo, el punto de Skiba deja de ser un escalar para convertirse en una *separatriz bidimensional* $S(f)$ en el plano $(K, f)$: la posibilidad de ahorrar en activos externos seguros eleva el valor de la liquidación productiva (*fuga rentista*), desplazando $S_"open" (0) > S_"aut"$ aun cuando la deuda externa habilite un *Big Push* apalancado dentro del corredor $M$.

== Deuda Soberana, *Default*, *Debt Overhang* y *Sudden Stops*

La modelización del *default* soberano como opción estratégica con exclusión financiera y castigo de productividad proviene de Eaton y Gersovitz (1981) y Arellano (2008). Nuestro modelo adopta una opción de *default* autárquico Markoviana 1D acoplada bajo $P$ con castigo de PTF $chi_"def" = 0.15$, combinada con un *spread* racional convexo $Q(K', f', omega)$ que penaliza el apalancamiento $D'\/K'$ y captura el fenómeno de *debt overhang* de Krugman (1988). Asimismo, la contracción abrupta del límite colateral proporcional $phi_G = 0.45 arrow.r phi_B = 0.10$ formaliza el mecanismo de *Sudden Stop* de Mendoza (2010), mostrando geométricamente por qué ningún rectángulo $[b_K, h_K) times [b_f, overline(f)]$ puede ser positivamente invariante bajo estrés financiero si admite deuda $D > phi_B b_K$ (es decir, $f < -phi_B b_K$).

== Maldición de la Dimensionalidad y Ruptura 5D $arrow.r$ 2D + 3D

En verificación formal de sistemas dinámicos, los certificados de barrera continuos (Prajna et al., 2007; Ravanbakhsh y Sankaranarayanan, 2019) sufren una explosión combinatoria exponencial cuando la dimensión del espacio #box[estado-acción] crece: verificar la desigualdad de Bellman en $(K, f, K', f', L)$ por *Branch-and-Bound* directo exige subdividir cajas en $RR^5$, lo cual resulta intratable bajo aritmética de intervalos estricta. Nuestra descomposición exacta mediante la cartera escalar $a(K', f', omega)$ rompe esa barrera reduciendo la verificación a una Etapa 1 en 2D $(K', f')$ y una Etapa 2 en 3D $(K, f, L)$ mediante la envolvente cóncava cerrada $Phi_j (R)$, preservando rigor determinista IEEE-754 sin `libm` y sin aproximaciones neuronales.

// ============================================================================
// SECCIÓN 3: EL MODELO DE ECONOMÍA ABIERTA
// ============================================================================
= El Modelo de Economía Abierta $(K_t, f_t, omega_t)$

Consideramos una economía pequeña y abierta en tiempo discreto con horizonte infinito y factor de descuento $beta in (0, 1)$. En cada período $t >= 0$, el estado continuo viene dado por el capital físico productivo $K_t > 0$ y la posición financiera externa neta $f_t in RR$ ($f_t > 0$ denota activos externos líquidos; $f_t < 0$ denota deuda externa neta $D_t = -f_t > 0$), junto con un régimen político Markoviano $omega_t in Omega = {G, B}$ con matriz de transición $P = [p_(omega omega')]$ parametrizada por $p_"rev" = Pr(G arrow.r B)$ y $p_"ref" = Pr(B arrow.r G)$.

== Tecnología CES Diádica, Presupuesto, *Spread* Racional y Colateral

El hogar representativo elige consumo $c_t > 0$, trabajo $L_t in [0, 1)$, capital futuro $K' > 0$ y posición externa futura $f' in RR$, valorando el flujo mediante utilidad logarítmica separable:
$ u(c, L) = eta ln c + (1 - eta) ln(1 - L), #h(16pt) eta in (0, 1). $ <eq:utility>
La producción doméstica emplea la tecnología CES armónica de rendimientos crecientes:
$ F_(A_omega)(K, L) = A_omega ( (2 K L) / (K + L) )^theta, #h(16pt) theta in {1.50, 1.25, 1.125}, $ <eq:ces>
con depreciación $delta = 1 - q in (0, 1)$ ($q = 0.92 arrow.r.double delta = 0.08$). Los recursos disponibles antes de elegir la cartera futura ascienden a:
$ R_omega (K, f, L) = q K + f + F_(A_omega)(K, L). $ <eq:resources>

En la cuenta de capital, introducimos la **cartera escalar post-decisión** $a(K', f', omega) := K' + Q(K', f', omega) f'$, de modo que la restricción presupuestaria se escribe $c + a(K', f', omega) = R_omega (K, f, L)$. El precio unitario del bono $Q(K', f', omega)$ es estrictamente racional (libre de funciones trascendentales):
$ Q(K', f', omega) = cases(
  q_s := (1 + r_s)^(-1) & "si" f' >= 0,
  [ R_(0,omega) + psi_omega ( D' / K' )^2 ]^(-1) & "si" f' < 0 thin (D' = -f' > 0),
) $ <eq:bond_price>
donde $R_(0,omega) := 1 + r^* + s_(0,omega)$ suma la tasa internacional libre de riesgo $r^*$ y el *spread* soberano base $s_(0,omega)$, y $psi_omega >= 0$ mide la sensibilidad cuadrática del riesgo país al apalancamiento $D'\/K'$. Para garantizar compacidad del valor asintótico, se impone impaciencia sobre el ahorro externo: $beta (1 + r_s) < 1$. El endeudamiento queda sujeto a una restricción colateral proporcional pura ($kappa_0 = 0$):
$ f' >= -phi_omega K', #h(16pt) omega in {G, B}, $ <eq:collateral>
donde $phi_B << phi_G$ captura un *Sudden Stop* al transitar hacia el régimen adverso $B$.

== Opción de *Default* Soberano Tipo Arellano ($V_"def"$ Markoviano 1D)

Siguiendo a Arellano (2008), en cualquier período el planificador puede optar por el *default* soberano, repudiando la deuda $f_t < 0$ y pasando permanentemente a autarquía financiera ($f equiv 0$) con un castigo proporcional de productividad $(1 - chi_"def") A_omega$ ($chi_"def" = 0.15$) acoplado bajo la misma cadena de Markov $P$:
$ V_"def" (K, omega) = max_(K' > 0, thin L in [0, 1)) { u(q K + F_((1 - chi_"def") A_omega)(K, L) - K', L) + beta sum_(omega' in Omega) p_(omega omega') V_"def" (K', omega') }. $ <eq:vdef>
El problema completo del planificador en economía abierta satisface entonces:
$ V(K, f, omega) = max { V_"rep" (K, f, omega), thin V_"def" (K, omega) }, $ <eq:v_total>
donde $V_"rep"$ es el valor de repago sujeto a $f' >= -phi_omega K'$ y $c = R_omega (K, f, L) - a(K', f', omega) > 0$.

== Calibración y Observación sobre Exponentes Diádicos

La Tabla 2 resume la calibración completa de los dos benchmarks: el **Benchmark A (`MVS_Abierta`)**, que extiende exactamente la economía canónica de Milei y Reidel (2026) y Segura (2026a, 2026b), y el **Benchmark B (`Argentina`)**, calibrado como economía emergente con mayor tasa externa ($r^* = 0.040$, $r_s = 0.030$), menor paciencia ($beta = 0.95$), *spreads* más severos ($s_0 = (0.030, 0.200)$) y un *Sudden Stop* extremo ($phi_B = 0.05$).

#include "tables/es/tab2_calibration.typ"

#obs_box([Observación 1 (Exponentes diádicos sin `libm` y reescalado vía $A_("rep")(theta)$)])[
  Al restringir $theta in \{1.50, 1.25, 1.125\} = \{12\/8, 10\/8, 9\/8\}$, toda potencia $x^theta$ se evalúa mediante multiplicaciones y raíces cuadradas sucesivas ($x dot sqrt(x)$, $x dot sqrt(sqrt(x))$, $x dot sqrt(sqrt(sqrt(x)))$) soportadas directamente por IEEE-754 sin invocar `libm`. Para comparar económicamente distintos $theta$ manteniendo invariante la distancia respecto del umbral físico de existencia, reescalamos $A_G (theta)$ por el repulsor exacto $A_"rep" (theta, delta)$: en el Benchmark A, $A_G (theta) = 0.775739 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$ y $A_B (theta) = 0.450000 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$; en el Benchmark B, $A_0 (theta) = 1.45 dot A_"rep" (theta, 0.08)\/A_"rep" (1.50, 0.08)$, con $A_G = A_0 (theta) dot 0.20^(0.25) dot 0.80$ y $A_B = A_0 (theta) dot 0.20^(0.25) dot 0.45 dot 2^(-(theta - 1))$.
]

// ============================================================================
// SECCIÓN 4: TEORÍA ANALÍTICA
// ============================================================================
= Teoría Analítica: Descomposición en Dos Etapas, Regularidad y Colas Markovianas

En esta sección establecemos las cuatro piezas analíticas que sustentan tanto la exploración VFI como el verificador certificado en Rust y la formalización mecanizada en Lean 4.36.0.

== Repulsor Físico $A_"rep" (theta)$ y Monotonicidad de Cartera (Lema 1)

Para $L = 1$ fijo, el equilibrio estacionario físico $delta K = A (2K\/(K+1))^theta$ admite raíces positivas si y solo si $A > A_"rep" (theta, delta) := (delta) / (2^theta) (theta^theta) / ((theta - 1)^(theta - 1))$ (en $theta = 1.50, delta = 0.08$, $A_"rep" = 0.073484692283$). En la cuenta de capital, la no linealidad del *spread* cuadrático podría inducir curvas de Laffer de deuda donde emitir más deuda $D'$ reduce los recursos presentes $Q D'$, o incluso invertir el signo de $partial_(K') a$. El siguiente lema descarta por completo esa patología bajo tres desigualdades cerradas.

#thm_box([Lema 1 (Regularidad del spread y monotonicidad estricta de la cartera)])[
  Para cada régimen $omega in \{G, B\}$ con $kappa_0 = 0$, $R_(0,omega) > 0$, $psi_omega >= 0$ y $phi_omega >= 0$, definamos $h(phi_omega) := (2 psi_omega phi_omega^3) / ((R_(0,omega) + psi_omega phi_omega^2)^2)$. Si se cumplen simultáneamente:
  $ "(i) " phi_omega < sqrt(R_(0,omega) \/ psi_omega) " (si " psi_omega > 0")", #h(16pt) "(ii) " h(phi_omega) < 1, #h(16pt) "(iii) " 1 - (phi_omega) / (R_(0,omega) + psi_omega phi_omega^2) > 0, $ <eq:lemma1>
  entonces sobre todo el conjunto factible colateral $\{(K', f') : K' > 0, thin f' >= -phi_omega K'\}$, la cartera $a(K', f', omega)$ es estrictamente creciente en ambos argumentos ($partial_(K') a > 0$ y $partial_(f') a > 0$) y estrictamente creciente a lo largo de la frontera colateral $f' = -phi_omega K'$ ($a(K', -phi_omega K', omega) > 0$ para todo $K' > 0$).
]

#proof_box([
  Para $f' >= 0$, $a = K' + q_s f'$, de modo que $partial_(K') a = 1 > 0$ y $partial_(f') a = q_s > 0$. Para $-phi_omega K' <= f' < 0$, sea $x := D'\/K' = -f'\/K' in (0, phi_omega]$ y $g(x) := R_(0,omega) + psi_omega x^2$. Entonces $a(K', -D', omega) = K' - D'\/g(x)$. Derivando respecto de $D'$ (con $f' = -D'$):
  $ partial_(f') a = -partial_(D') a = (g(x) - 2 psi_omega x^2) / (g(x)^2) = (R_(0,omega) - psi_omega x^2) / (g(x)^2). $
  Dado $x <= phi_omega < sqrt(R_(0,omega)\/psi_omega)$, el numerador es estrictamente positivo, luego $partial_(f') a > 0$. Respecto de $K'$:
  $ partial_(K') a = 1 - (2 psi_omega x^3) / (g(x)^2) = 1 - h(x). $
  Como $h'(x) = (2 psi_omega x^2 (3 R_(0,omega) - psi_omega x^2)) / (g(x)^3) > 0$ para todo $x in (0, sqrt(R_(0,omega)\/psi_omega))$, $h(x) <= h(phi_omega) < 1$, lo que implica $partial_(K') a > 0$. Finalmente, sobre la arista $f' = -phi_omega K'$, $a(K', -phi_omega K', omega) = K' [1 - phi_omega \/ (R_(0,omega) + psi_omega phi_omega^2)] > 0$ por la condición (iii).
])

== Envolvente Global de Colas Markoviana sin Cepo Artificial (Lema 2)

En economía cerrada ($d=1$), basta acotar el crecimiento asintótico de $V$ mediante un techo logarítmico en $K$. En economía abierta ($d=2$), un hogar puede acumular riqueza externa ilimitada $f arrow.r +infinity$, por lo que una cota superior global $Psi_omega (K, f)$ debe dominar al operador de Bellman para todo $a >= a_("tail,min",omega)$ sin imponer ningún cepo artificial $overline(f)_("cap")$. Combinamos una envolvente lineal en dos pendientes $Psi_("2slope")(K, f, omega)$ con el techo logarítmico exacto de riqueza ampliada $Psi_("tail")^("log")(a)$.

#thm_box([Lema 2 (Envolvente global de colas Markoviana y dominancia sobre default)])[
  Supóngase $beta (1 + r_s) < 1$, $r_s > 0$, $R_(0,omega) >= 1 + r_s$ y $phi_(max) := max_omega phi_omega < 1 + r_s$. Sea $Y_(max) := (max_omega A_omega) 2^theta$, $Y_("def",omega) := (1 - chi_("def")) A_omega 2^theta$, $Y_("def",max) := max_omega Y_("def",omega)$ y $q_s := (1 + r_s)^(-1)$.
  1. *(Techo logarítmico global):* Con $tilde(W)(K, f) := q K + f + (1 + r_s) / (r_s) Y_(max)$ y $C_("tail") := (eta) / (1 - beta)[ln(1 - beta) + (beta) / (1 - beta)ln(beta(1 + r_s))]$, la función $Psi_("tail")^("log")(K, f) := (eta) / (1 - beta)ln tilde(W)(K, f) + C_("tail")$ satisface $cal(T)_("rep") Psi_("tail")^("log") <= Psi_("tail")^("log")$ para todo $(K, f)$ con $f >= -phi_omega K$, y todo estado futuro cumple $tilde(W)(K', f') <= a\/q_s + (1 + r_s) / (r_s) Y_(max)$.
  2. *(Cola lineal acoplada Markoviana):* Fijada una pendiente $m > 0$ tal que $m_1 := m(1 + r_s)$, $m_d := m(1 + r_s - phi_(max)) > 0$, $delta_("def") := 1 - beta q > 0$ y $delta_("eff") := (1 - beta q) - ((1 - beta(1 + r_s))) / (1 + r_s) phi_(max) > 0$, sea $Psi_("2slope")(K, f, omega) := m((1 + r_s) K + f) + C_omega$, donde el vector $(C_G, C_B)$ resuelve el sistema acoplado $(I - beta P) C >= gamma_1$ con
     $ gamma_(1,omega) := eta ln((eta) / (beta m_1)) - eta + sup_(K >= 0, thin L in [0, 1)) \{ m_1 (beta F_(A_omega)(K, L) - delta_("eff") K) + (1 - eta) ln(1 - L) \}. $
     Entonces $cal(T)_("rep") Psi_("2slope") <= Psi_("2slope")$ para todo $f >= -phi_omega K$, $EE[Psi_("2slope")(K', f', omega') | omega] <= m_1 a + overline(C)_omega$ (con $overline(C)_omega := sum_(omega') p_(omega omega') C_(omega')$), y la envolvente $min\{Psi_("2slope"), Psi_("tail")^("log")\}$ acota globalmente $V_("rep")$.
  3. *(Dominancia partida sobre default):* Si $K_("inv")(1 - q) >= Y_("def",max)$, se verifica $Psi_("def")(K, omega) <= m_d K + C_omega$ en $[0, K_("inv")]$ (con $Psi_("def")(0, omega) <= C_omega$), y $(C_G, C_B)$ satisface además $(I - beta P) C >= gamma_2^("outer")$ con
     $ gamma_(2,omega)^("outer") := eta ln((eta) / (beta m_d)) - eta + m_d (beta Y_("def",omega) - delta_("def") K_("inv")), $
     entonces $Psi_("def")(K, omega) <= m_d K + C_omega <= Psi_("2slope")(K, f, omega)$ para todo $K > 0$ y todo $f >= -phi_(max) K$.
]

#proof_box([
  Para el punto 2, si $f' >= 0$ se tiene $a = K' + q_s f' arrow.r.double (1 + r_s)K' + f' = (1 + r_s)a$; si $-phi_omega K' <= f' < 0$, como $R_(0,omega) + psi_omega (D'\/K')^2 >= R_(0,omega) >= 1 + r_s$, resulta $Q <= q_s$ y por ende $a = K' + Q f' >= K' + q_s f'$, de modo que $(1 + r_s)K' + f' <= (1 + r_s)a$ en todo el dominio factible. Luego $EE[Psi_("2slope")(K', f', omega') | omega] <= m_1 a + overline(C)_omega$. Maximizando $eta ln(R_omega - a) + beta m_1 a$ en $a$ se obtiene $c^* = eta\/(beta m_1)$ y valor $eta ln(eta\/(beta m_1)) - eta + beta m_1 R_omega$. Usando $f >= -phi_(max) K$ para acotar $(beta m_1 - m)f = -m(1 - beta(1 + r_s))f <= m_1 ((1 - beta(1 + r_s))\/(1 + r_s)) phi_(max) K$ y agrupando con $(beta q - 1) m_1 K = -(1 - beta q) m_1 K$, queda $cal(T)_("rep") Psi_("2slope") - Psi_("2slope") <= gamma_(1,omega) + beta overline(C)_omega - C_omega <= 0$. Para el punto 3, $f >= -phi_(max) K$ implica $Psi_("2slope")(K, f, omega) >= m_d K + C_omega$. En $[0, K_("inv")]$ la dominancia se verifica puntualmente; para $K > K_("inv")$, como $K_("inv")(1 - q) >= Y_("def",max)$, la utilidad de *default* queda acotada por $cal(T)_("def")(m_d K + overline(C)) <= eta ln(eta\/(beta m_d)) - eta + m_d(beta Y_("def",omega) - delta_("def") K) + beta overline(C)_omega <= gamma_(2,omega)^("outer") + beta overline(C)_omega + m_d K <= m_d K + C_omega$.
])

#obs_box([Observación 2 (Desacoplamiento de cola Markoviana y reducción 500×)])[
  En regímenes Markovianos acoplados (Caso 3), truncar la malla demasiado cerca del estado estacionario próspero acopla artificialmente la filtración de $(C_G, C_B)$ con el interior de la malla. Al fijar el multiplicador de cola en `target_mult = 2.50` ($K_("hi") = 14.79$, $a_("tail,min") = 9.01$), la diferencia de valor $Delta V(2.5)$ cae de $1.2923$ (`mult = 1.12`) a $0.0025$ (`mult = 2.50`), logrando una reducción superior a $500times$ en el error de truncamiento de cola sin necesidad de refinar la malla exterior.
]

== Teorema 1: Descomposición Exacta de Bellman 5D $arrow.r$ 2D + 3D

El núcleo algorítmico que permite certificar en $d = 2$ sin recurrir a redes neuronales ni a B&B 5D reside en factorizar la maximización intertemporal a través de la cartera escalar $a$.

#thm_box([Teorema 1 (Descomposición exacta en dos etapas 5D $arrow.r$ 2D + 3D)])[
  Sean $Psi = (Psi_G, Psi_B)$ y $J = (J_G, J_B)$ funciones continuas, donde cada $J_omega : [a_0, a_M] arrow.r RR$ ($a_0 = 0$) es afín por tramos (PWL) y estrictamente creciente sobre nodos $0 = a_0 < a_1 < dots < a_M$ con pendientes $s_j > 0$. Si se satisfacen:
  1. *(Etapa 1 en 2D — Cartera futura descontada):* Para todo $omega in Omega$ y todo $(K', f')$ factible en la malla ($K' > 0$, $f' >= -phi_omega K'$),
     $ beta sum_(omega' in Omega) p_(omega omega') Psi_(omega')(K', f') <= J_omega (a(K', f', omega)), $ <eq:stage1>
     y para todo $a >= a_("tail,min",omega)$ la cola 1D verifica $beta min\{m_1 a + overline(C)_omega, thin Psi_("tail")^("log")(a)\} <= J_omega (a)$ bajo el Lema 2.
  2. *(Etapa 2 en 3D — Decisión intratemporal):* Para todo $(K, f, L)$ factible con $R_omega (K, f, L) > a_0$,
     $ (1 - eta) ln(1 - L) + Phi_omega (R_omega (K, f, L)) <= Psi_omega (K, f), $ <eq:stage2>
     donde $Phi_omega (R) := max_j Phi_j (R)$ y cada envolvente por tramo $Phi_j (R) := max_(a in [a_j, min(a_(j+1), R))) \{ eta ln(R - a) + J_j + s_j (a - a_j) \}$ admite fórmula cerrada, es estrictamente cóncava y $C^1$ en $R > a_j$.

  Entonces $cal(T)_("rep") Psi <= Psi$ en todo el dominio continuo; y si además $Psi_omega >= Psi_("def",omega)$ sobre toda la región factible y su cola, entonces $V <= Psi$ globalmente. Análogamente, si una política explícita $(K', f', L)$ sobre `GridEw2D` es **positivamente invariante** sobre $M union H$ (garantizado por `kp_min_domain` y las restricciones de borde), y su valor candidato $W$ satisface $cal(T)_("rep")^((K',f',L)) W > W$ junto con $W > Psi_("def")$ en $M union H$, entonces $W <= V$ en todo $M union H$.
]

#proof_box([
  Para cualquier $(K, f, L)$ y cualquier acción factible $(K', f')$ con $a = a(K', f', omega) < R_omega (K, f, L)$, la Etapa 1 @eq:stage1 (y el chequeo de cola en $a >= a_("tail,min",omega)$) implica $beta sum_(omega') p_(omega omega') Psi_(omega')(K', f') <= J_omega (a)$. Sumando el flujo de consumo $eta ln(R_omega - a) + (1 - eta)ln(1 - L)$ y tomando el máximo sobre $a in [a_0, R_omega)$ se obtiene $(1 - eta)ln(1 - L) + max_j Phi_j (R_omega)$, que por @eq:stage2 queda acotado por $Psi_omega (K, f)$. En cada tramo $[a_j, a_(j+1)]$ con $s_j > 0$, la función $a mapsto eta ln(R - a) + J_j + s_j (a - a_j)$ es estrictamente cóncava y alcanza su único máximo en $a^* = "clip"(R - eta\/s_j, a_j, a_(j+1))$, por lo que cada $Phi_j (R)$ es $C^1$ y cóncava en $R > a_j$ (aunque $Phi_omega = max_j Phi_j$ pueda presentar quiebres convexos entre tramos). El cierre por arriba con $Psi_("def")$ sigue de $V = max\{V_("rep"), V_("def")\}$. Para el testigo $W$, la invariancia positiva de $(K', f', L)$ en $M union H$ junto con $cal(T)_("rep")^((K',f',L)) W > W$ e inducción finita sobre la trayectoria inducida arrojan $W <= V^((K',f',L)) <= V$ en $M union H$.
])

== Teorema 2: Converso Estocástico de Doob en 2D

Para certificar el escape en tiempo finito desde un conjunto de tránsito $M$ hacia la zona de prosperidad $H$, el motor opera en dos modalidades rigurosamente diferenciadas según la naturaleza del problema:

#thm_box([Teorema 2 (Converso estocástico de Doob 2D — `prosperity_only` y `global_unconditional`)])[
  Sea $M subset RR_(>0) times RR$ la banda de tránsito acotada, $H$ el conjunto de prosperidad y $W_omega <= V_omega <= Psi_omega$ un sándwich certificado sobre $M union H$ con $W_omega > Psi_("def",omega)$ (garantizando ausencia estricta de *default* en $M union H$). Sea $B_omega$ una barrera de Bellman sobre $M$ con márgenes $m_infinity := inf_(M times Omega) (W - B) > 0$ y $d_("stay") := sup_(M times Omega) (Psi - B) < infinity$.
  1. *(Modalidad `prosperity_only` — casos deterministas):* Si además se certifica la exclusión estricta de `TAG_BAD_EXIT` ($sup_(M) \{ "ub"_("bad") \} < 0$) de modo que ninguna trayectoria óptima que parte de $M$ puede abandonar $M$ hacia $K < b_K$ o $f < b_f$, entonces $tau_(M^c) = tau_H$ y $tau_H <= T_("cert,det")$ para todo $T$ tal que $beta^T d_("stay") < m_infinity$. Más aún, si existe una cadena no estacionaria $\{V_k, J_k\}_(k=1)^(T_("ns"))$ verificando el operador restringido a permanencia en $M$, $cal(T)_("rep")^M V_(k-1) <= V_k$ en $M$ (con $(K', f') in M$), partiendo de $V_0 = Psi$ hasta $V_(T_("ns")) < W$ en $M$, entonces toda trayectoria escapa a $H$ en a lo sumo $T_("ns")$ períodos.
  2. *(Modalidad `global_unconditional` — Caso 3 Markoviano):* Si $B_omega$ verifica $cal(T)_("rep") B <= B$ sobre **todo** $M$, se extiende mediante $B_omega >= Psi_omega - d_("exit")$ globalmente (incluyendo `TAG_BAD_EXIT`, $H$ y la cola Markoviana $B_("tail") = Psi_("tail") - d_("exit")$), y $Psi_omega >= Psi_("def",omega)$ sobre todo estado alcanzable desde $M$ y en su cola (Lema 2), entonces $Z_t := sum_(s=0)^(t-1) beta^s u_s + beta^t B_(omega_t)(K_t, f_t)$ es una supermartingala detenida hasta $tau_(M^c) := inf\{t >= 1 : (K_t, f_t) in.not M\}$. Aplicando el Teorema de Parada Opcional de Doob en $tau_(M^c) and T_0$, la probabilidad de salida en $T_0$ pasos satisface uniformemente:
     $ epsilon.alt_0 (T_0) := (m_infinity - beta^(T_0) d_("stay")) / (beta d_("exit") - beta^(T_0) d_("stay")) > 0 arrow.r.double sup_((K_0, f_0, omega_0) in M times Omega) EE[tau_(M^c)] <= inf_(T_0 >= T_(min)) (T_0) / (epsilon.alt_0 (T_0)) =: E_(tau,"ub"). $ <eq:doob_2d>
]

#proof_box([
  En la modalidad determinista, la exclusión estricta de `TAG_BAD_EXIT` (usando $W$ como cota inferior en $M$) prohíbe todo salto óptimo fuera de $M union H$. Como $W > Psi_("def")$ en $M$, el *default* queda excluido y la trayectoria permanece en $M$ hasta alcanzar $H$. Si $V_(T_("ns")) < W <= V$ en $M$, una trayectoria que permaneciera $T_("ns")$ períodos en $M$ tendría valor $<= V_(T_("ns")) < W$, contradicción; análogamente para $beta^T d_("stay") < m_infinity$. En la modalidad `global_unconditional`, al detener la cadena en $tau_(M^c) >= 1$, el estado de salida $(K_(tau_(M^c)), f_(tau_(M^c)), omega_(tau_(M^c)))$ puede caer en $H$, `TAG_BAD_EXIT` o la cola; en todos los casos la cota global $Psi_omega - B_omega <= d_("exit")$ y $Psi_omega >= Psi_("def",omega)$ garantizan $V_(omega_(tau_(M^c))) - B_(omega_(tau_(M^c))) <= d_("exit")$ en el instante de parada. El argumento estándar de supermartingala detenida de Doob (Apéndice A.3) arroja entonces @eq:doob_2d.
])

// ============================================================================
// SECCIÓN 5: EXPLORACIÓN ECONÓMICA EN VFI 2D
// ============================================================================
= Exploración Económica en VFI 2D: MVS-Abierta vs. Argentina

Antes de sintetizar certificados continuos, resolvimos la Ecuación de Bellman en dos etapas mediante iteración de función valor (VFI 2D) sobre ambos benchmarks y los tres exponentes $theta in \{1.50, 1.25, 1.125\}$, obteniendo residuos de Bellman inferiores a $10^(-6)$ y reproduciendo exactamente la regresión 2D $arrow.r$ 1D en autarquía (`Skiba_1D = Skiba_2D = 0.001628`, discrepancia máxima $|V_("1D")(0.10) - V_("2D")(0.10)| = 1.02 times 10^(-4)$). La Tabla 3 condensa los hallazgos cuantitativos principales.

#include "tables/es/tab3_vfi_findings.typ"

== Paradoja de la Apertura Financiera Asimétrica y Separatriz de Skiba 2D

Al comparar la economía cerrada ($S_("aut")$) con la economía abierta sin deuda ni activos iniciales ($f_0 = 0$), observamos sistemáticamente que $S_("open") (0) > S_("aut")$ sobre la grilla VFI congelada (`vfi2d_results.json`): en *MVS-Abierta* ($theta = 1.50$), $S_("aut") = 1.58 times 10^(-3)$ frente a $S_("open") (0) = 2.51 times 10^(-3)$; en *Argentina* ($theta = 1.25$), $S_("aut") = 3.16 times 10^(-5)$ frente a $S_("open") (0) = 8.91 times 10^(-5)$. La Figura 1 ilustra el mecanismo económico: en $f_0 = 0$ no hay *default*, pero la posibilidad de liquidar capital improductivo hacia un activo externo seguro ($r_s = 2.5%$–$3.0%$) mejora drásticamente el valor de la rama de extinción frente al *cake-eating* autárquico (que pierde $delta = 8%$ anual), mientras que en $K approx S_("aut")$ el crédito con *spread* ($5%$–$7%$) resulta más caro que el retorno marginal doméstico. Como contrapartida, la repatriación de activos externos ($f_0 > 0$) sí rescata economías por debajo de $S_("aut")$, y dentro del corredor certificado $M = [0.10, 0.28) times [-0.15, 0.10]$ el crédito externo habilita un *Big Push* apalancado hacia el equilibrio próspero.

#figure(
  image("figures/es/fig1_skiba_paradox.svg", width: 100%),
  caption: [Paradoja de la Apertura Financiera Asimétrica y separatriz de Skiba 2D en *MVS-Abierta* ($theta = 1.50$, izq.) y *Argentina* ($theta = 1.25$, der.). El recuadro superior izquierdo amplía la franja $(S_("aut"), S_("open"))$ donde el país escaparía en autarquía pero elige fuga rentista hacia activos externos al abrir la cuenta de capital.],
) <fig:skiba_paradox>

== *Debt Overhang*: Trade-off Quita vs. Reforma

La Figura 2 analiza la estabilización de una economía endeudada en *Argentina* ($theta = 1.25$). Contrastamos dos estados iniciales en *default*: *(i)* en $(K_0, f_0) = (0.06, -0.220)$, el país padece **insolvencia aritmética** pues el límite colateral impide refinanciar sin quita ($f_("escape") = -0.058$, requiriendo $Delta f = +0.162$), haciendo inviable cualquier reforma productiva $Delta A_G$ pura; y *(ii)* en $(K_0, f_0) = (0.10, -0.123)$, existe un **overhang moderado** donde el país logra salir de `DEFAULT` ya sea mediante una quita mínima $Delta f = +0.0167$ ($f_("escape") = -0.106$) o, sin quita alguna, ejecutando una reforma de productividad $+20.0\%$ en la grilla F1 de paso $10\%$ (afinada a $+15\%$ en el barrido fino de paso $5\%$ mostrado en el panel derecho de la Figura 2).

#figure(
  image("figures/es/fig2_overhang_tradeoff.svg", width: 100%),
  caption: [Rescate por repatriación, zona de *debt overhang* y trade-off Quita ($Delta f$) vs. Reforma ($Delta A_G\/A_G$) en Argentina ($theta = 1.25$). En $(0.10, -0.123)$ la quita mínima sin reforma ($Delta f = +0.0167$) y la reforma pura sin quita ($+15%$ en $A_G$) definen fronteras alternativas de escape.],
) <fig:overhang_tradeoff>

== Bifurcación Política de Signo ($p_("rev"): 0 arrow.r 0.20$)

Al incrementar la probabilidad de reversión política $p_("rev")$ de $0$ a $0.20$ (Figura 3), la economía abierta exhibe una **bifurcación de signo** inexistente en autarquía ($d=1$):
- En la **zona de despegue** $(K approx 0.10, f = 0)$, el planificador acelera la inversión física ($Delta K'_G = +0.0092$ en Argentina $theta = 1.25$, $+0.0049$ en MVS-Abierta $theta = 1.50$) para cruzar rápidamente la zona vulnerable (*huida precautoria hacia capital físico*, análoga a Segura, 2026b).
- En la **zona madura y líquida** $(K approx 2.20, f = +0.40)$, el grado de rendimientos crecientes a escala $theta$ gobierna el signo: mientras en $theta = 1.50$ (MVS-Abierta y Argentina) $Delta K'_G$ aún permanece positivo ($+0.0335$ y $+0.2035$), para $theta in \{1.25, 1.125\}$ se produce una **reversión neta hacia fuga de capitales**: en Argentina $theta = 1.25$, el capital físico cae $Delta K'_G = -0.2102$ y los activos externos saltan $Delta f'_G = +0.4349$ ($735$ puntos de fuga neta en la malla).

#figure(
  image("figures/es/fig3_bifurcation_political.svg", width: 100%),
  caption: [Bifurcación política de signo al variar $p_("rev")$ de $0$ a $0.20$. En despegue ($K approx 0.10, f=0$) domina la huida precautoria hacia $K'$; en zona madura líquida ($K approx 2.20, f=+0.40$) con $theta = 1.25$ se detona fuga masiva de capitales ($Delta K'_G = -0.2102$, $Delta f'_G = +0.4349$).],
) <fig:bifurcation>

// ============================================================================
// SECCIÓN 6: ARQUITECTURA ALGORÍTMICA ZERO-TRUST
// ============================================================================
= Arquitectura Algorítmica *Zero-Trust* ($d = 2$)

La Figura 4 sintetiza la separación estricta de responsabilidades entre el **Proposer no confiable** (síntesis heurística mediante programación lineal dispersa `highspy` con *Active-Set* incremental) y la **Base de Computación Confiable (TCB)** escrita en Rust puro sin `libm` ni crates externos (`rust_verifier/src/lib.rs`).

#figure(
  image("figures/es/fig4_architecture_v02.svg", width: 100%),
  caption: [Arquitectura *Zero-Trust* Proposer–Verifier ($d = 2$): síntesis CEGIS-LP en dos etapas, TCB multi-hilo determinista en Rust sin `libm`, archivo congelado SHA-256 y doble cierre independiente.],
) <fig:architecture>

== Malla Afín `Mesh2D`, `Pwl1D` y Eliminación Total de `exp` y `libm`

A diferencia del caso unidimensional ($d=1$), donde la malla operaba en $ln K$, `Mesh2D` triangula directamente el plano afín $(K, f)$ con nodos geométricos en $K$ alineados exactamente con los bordes $b_K$, $K_("buf")$ (en Caso 3), $h_K$, y en $f$ con $b_f$, $0$, $overline(f)$ (y `f_overhang_floor` en Caso 2). Cada triángulo $T_i$ recibe una etiqueta exclusiva (`TAG_M`, `TAG_H` o `TAG_BAD_EXIT`) y un signo homogéneo de $f$ (`tri_fsign`) para evitar discontinuidades de $Q(K', f', omega)$ en $f' = 0$. Al ser $Psi$, $W$ y $B$ afines sobre cada triángulo de `Mesh2D`, su evaluación por intervalos en Rust elimina por completo `exp`, dependiendo únicamente de raíces cuadradas IEEE-754 (para $x^theta$) y de `iv_ln_pt` (reducción de mantisa a $[sqrt(0.5), sqrt(2)]$ y serie de 10 términos con cota de resto con signo).

== Verificador B&B 2D + 3D sobre `DyadicTri` y Testigo `GridEw2D`

#alg_box([Algoritmo 1: Bucle CEGIS-LP en Dos Etapas y Auditoría Rust TCB])[
  1. *Certificación de *default* $Psi_("def")$:* Se sintetiza y certifica en 1D/2D el techo Markoviano acoplado $Psi_("def")(K, omega)$ sobre $[k_(min), K_("inv")]$ verificando $K_("inv")(1-q) >= Y_("def",max)$ y $Psi_("def") <= m_d K + C_omega$.
  2. *Techo $Psi$ y $J_(Psi,omega)$:* El LP acoplado resuelve $(Psi, J_Psi, C_G, C_B)$ sujeto a colocación inicial y cortes de Etapa 1 (2D sobre `DyadicTri`) y Etapa 2 (3D sobre `DyadicTri` $times [0, 1)$ en $L$). El verificador Rust particiona cada triángulo en 4 sub-triángulos diádicos exactos y refina en paralelo (`std::thread::scope` + `AtomicUsize`, orden determinista de reducción), retornando hasta 512 contraejemplos por ronda.
  3. *Testigo explícito $W$ (`GridEw2D`):* Se ajusta una política PWL 2D $(K', f', L)$ sobre una malla fina y se verifica su descenso inverso $cal(T)_("rep")^((K',f',L)) W > W$ y $W > Psi_("def")$ en $M union H$ imponiendo cierre convexo (`kp_min_domain`).
  4. *Barrera $B$ y exclusión / Doob:* En modalidad `prosperity_only`, se sintetiza $B$ en $M$, se certifica la exclusión de `TAG_BAD_EXIT` usando $W$, y se construye la cadena no estacionaria $\{V_k, J_k\}_(k=1)^(T_("ns"))$ hasta $V_(T_("ns")) < W$. En modalidad `global_unconditional`, se exige $cal(T)_("rep") B <= B$ en `TAG_ALL`, `lower_edge_1d` y la cola desplazada $B_("tail") = Psi_("tail") - d_("exit")$ (equivalente a verificar $beta min\{m_1 a + overline(C)_omega, Psi_("tail")^("log")(a)\} <= J_(B,omega)(a) + beta d_("exit")$), calculando $E_(tau,"ub")$ en `Decimal` 50d.
]

Cinco mecanismos de solidez del TCB Rust merecen mención explícita (Apéndice A.2): *(i)* `a_knots[0] = 0.0` exacto; *(ii)* forma centrada 1D en `rs2_verify_lower_edge_1d` exigiendo `0.0` exacto en `f_nodes`; *(iii)* supergradiente cóncavo en $Phi_j (R)$ y $(1-eta)ln(1-L)$; *(iv)* corte verificado en $L$ con sub-caja en $1 - 10^(-15)$ (jamás truncamiento silencioso); y *(v)* poda colateral mediante `phi_state_max = max(phi_G, phi_B)` para estados entrantes bajo *Sudden Stop*.

== Prueba de Regresión 1D $arrow.r.hook$ 2D (`autarky_regression`)

Como validación de consistencia entre el marco 1D y el 2D, ejecutamos el módulo bidimensional en modo autárquico cerrado ($f equiv 0$, $A = 0.75$, $theta = 1.50$, $q = 0.92$, $beta = 0.97$) sobre el corredor canónico $M = [0.10, 0.28)$. El certificado reproduce exactamente el horizonte certificado de Segura (2026a): **$T_("cert") = 5$** períodos ($m_infinity = 21.1147$, $d_("stay") = 24.3100$) en $14.05$ s.

// ============================================================================
// SECCIÓN 7: CERTIFICACIÓN CONTINUA DE LOS SIETE CASOS ECONÓMICOS
// ============================================================================
= Certificación Continua de los Siete Casos Económicos

La Tabla 4 consolida los resultados de los siete certificados congelados en `certificates/cegis_certificates.json.xz`. Como se detalla en el pie de la tabla, la columna $T_("cert,det")$ tiene doble semántica: representa la cota segura determinista ($tau_H <= T_("cert,det")$) en los seis casos deterministas, mientras que en `case3_markov_ss_th150` indica únicamente $T_(min) = 7$ donde $beta^T d_("stay") < m_infinity$ otorga probabilidad positiva de escape ($epsilon.alt_0 (7) > 0$), derivándose la cota incondicional de Doob en $T_0^* = 12$.

#include "tables/es/tab4_f3_certificates.typ"

== Caso 1 y Sensibilidad en $theta$: Corredor de Apalancamiento Seguro

#prop_box([Proposición 1 (Escape determinista certificado y robustez en $theta in \{1.50, 1.25, 1.125\}$)])[
  Para los cuatro escenarios abiertos deterministas (`case1a_mvs_open_th150`, `case1b_arg_det_th150`, `sens_mvs_open_th125`, `sens_mvs_open_th1125`), toda trayectoria que parte de $M = [0.10, 0.28) times [-phi_G K, 0.10]$ verifica: *(a)* $W > Psi_("def")$ ($min(W - Psi_("def")) in [0.879, 2.243]$); *(b)* exclusión estricta de `TAG_BAD_EXIT` ($max "ub"_("bad") <= -5.99 times 10^(-7)$); *(c)* escape garantizado en a lo sumo $T_("cert,det") in \{4, 5\}$ períodos con la barrera estacionaria; y *(d)* cierre no estacionario exacto en **$T_("ns") = 4$** períodos en toda la familia diádica $theta in \{1.50, 1.25, 1.125\}$.
]

#figure(
  image("figures/es/fig5_cert_det_sensitivity.svg", width: 100%),
  caption: [Certificados deterministas (Caso 1) y sensibilidad en $theta in \{1.50, 1.25, 1.125\}$. Paneles (a) y (c): cortes en $f=0$ para *MVS-Abierta* y *Argentina*. Panel (b): margen estricto $W - V_4 > 0$ sobre $M$. Panel (d): constancia de $T_("ns") = 4$ y $T_(f_0=0) = 4$ en toda la familia diádica.],
) <fig:cert_det>

== Caso 2: Escape sin Quita bajo *Debt Overhang* Heredado

#prop_box([Proposición 2 (Dominio positivamente invariante $M_("overhang")$ y escape sin quita)])[
  En el Benchmark B (*Argentina*, $theta = 1.50$, $phi_G = 0.40$), defínase el dominio $M_("overhang") = [0.13, 0.28) times [-0.114, 0.10]$ truncado inferiormente por $f >= min\{f_("floor"), -phi_G K\}$ con $f_("floor") = -0.0570$, lo que admite un **overhang heredado de $+9.6\%$** por encima del límite colateral en $b_K = 0.13$ ($-phi_G b_K = -0.0520$). El certificado garantiza: *(a)* $W > Psi_("def") + 0.8770$ en $M_("overhang") union H$; *(b)* exclusión estricta de `TAG_BAD_EXIT` ($max "ub"_("bad") = -4.22 times 10^(-5)$); *(c)* escape seguro con la barrera estacionaria en **$T_("cert,det") = 4$** ($T_(f_0=0) = 3$); y *(d)* cierre no estacionario en **$T_("ns") = 4$** períodos.
]

La Figura 6 exhibe la cuña sombreada de *overhang* heredado entre $f_("floor") = -0.0570$ y la recta colateral $f = -0.40 K$, demostrando rigurosamente que la economía logra repagar su deuda y escapar hacia $H$ sin necesidad de reestructuración ni quita.

#figure(
  image("figures/es/fig6_cert_case2_overhang.svg", width: 100%),
  caption: [Caso 2 certificado (`case2_debt_overhang_th150`): dominio positivamente invariante $M_("overhang")$ con cuña de $+9.6\%$ sobre el colateral en $b_K = 0.13$ (izq.) y corte de valor en el piso $f = -0.0570$ (der.).],
) <fig:cert_case2>

== Caso 3: Volatilidad Política con *Sudden Stop*

Cuando $p_("rev") = 0.08$ y el límite colateral colapsa de $phi_G = 0.45$ a $phi_B = 0.10$ (*Sudden Stop*), ningún rectángulo $[0.10, 0.28) times [-phi_G K, 0.10]$ puede ser positivamente invariante: un estado con deuda $f = -0.040$ en $K = 0.10$ es factible bajo $G$ ($-0.040 >= -0.045$), pero si ocurre una reversión a $B$, la restricción $-phi_B K = -0.010$ fuerza un ajuste abrupto o *default*. Para resolver esta obstrucción estructural construimos el **dominio prudencial amortiguado** $cal(D)_("SS")(b_K, K_("buf"), h_K)$ con $b_K = 0.10$, $K_("buf") = 0.15$ y $h_K = 0.28$:
$ cal(D)_("SS") (0.10, 0.15, 0.28) := \{ (K, f) in [0.10, 0.28) times [-0.15, 0.10] : f >= -phi_("eff") (K) K \}, \ phi_("eff") (K) = cases(phi_B = 0.10 & "si" K < 0.15, phi_G = 0.45 & "si" K >= 0.15) $ <eq:dss>

#prop_box([Proposición 3 (Escape incondicional de Doob y cero default bajo *Sudden Stop* Markoviano)])[
  Sobre el Benchmark A (*MVS-Abierta*, $theta = 1.50$, $p_("rev") = 0.08$, $p_("ref") = 1\/3$) y el dominio $cal(D)_("SS")(0.10, 0.15, 0.28)$, el certificado en modalidad `global_unconditional` garantiza: *(a)* techo Markoviano acoplado $Psi = (Psi_G, Psi_B)$ y *default* Markoviano $Psi_("def")$; *(b)* ausencia estricta de *default* ($W > Psi_("def") + 1.2851$ sobre $cal(D)_("SS") union H$ y $Psi >= Psi_("def")$ en toda la malla verificada); y *(c)* barrera global $B = (B_G, B_B)$ con $d_("exit") = 26.82$, $m_infinity = 21.6899$, $d_("stay") = 26.0692$ y $T_(min) = 7$, alcanzando la cota incondicional de Doob:
  $ sup_((K_0, f_0, omega_0) in cal(D)_("SS") times Omega) EE[tau_(M^c)] <= E_(tau,"ub") = 26.40 " períodos" #h(10pt) (T_0^* = 12, thin epsilon.alt_0^* approx 0.4545). $ <eq:case3_doob>
]

La Figura 7 muestra la geometría escalonada de $cal(D)_("SS")$ en el panel (a), las parejas acopladas $(Psi_omega, W_omega, B_omega)$ en el panel (b), y la curva de optimización de Doob $T_0 \/ epsilon.alt_0 (T_0)$ junto con el recuadro de desacoplamiento de cola (`target_mult = 2.50`) en el panel (c).

#figure(
  image("figures/es/fig7_cert_case3_markov_ss.svg", width: 100%),
  caption: [Caso 3 certificado (`case3_markov_ss_th150`): (a) dominio prudencial amortiguado $cal(D)_("SS")(0.10, 0.15, 0.28)$; (b) parejas acopladas en $f = 0$; (c) cota incondicional de Doob $E_(tau,"ub") = 26.40$ en $T_0^* = 12$ y desacoplamiento $500times$ de la cola Markoviana.],
) <fig:cert_case3>

// ============================================================================
// SECCIÓN 8: VERIFICACIÓN FORMAL, AUDITORÍA Y LIMITACIONES
// ============================================================================
= Verificación Formal, Auditoría Independiente y Limitaciones

== Formalización Mecanizada en Lean 4.36.0

Mientras que la solidez aritmética de cada certificado concreto reside en el verificador Rust y en el auditor `Decimal`, todas las implicaciones algebraicas generales (Lema 1, Teorema 1, Lema 2 y Teorema 2) han sido mecanizadas íntegramente en **Lean 4.36.0** sobre Mathlib `v4.36.0` bajo estándar de `0 sorry`, `0 admit` y cero axiomas propios. El proyecto `lean/CegisBellman2D/` comprende **6 módulos** que suman **1825 líneas**: `Basic.lean` ($147$ líneas: `Model2D`, $Q$, $a$, $cal(T)_("rep")$, $cal(T)_("def")$, $cal(T)_("rep")^M$), `Lemma1Portfolio.lean` ($336$ líneas: monotonicidad estricta $partial_(K') a > 0, partial_(f') a > 0$ bajo @eq:lemma1), `TwoStageBellman.lean` ($351$ líneas: envolvente cóncava por tramo $Phi_j (R)$ y Teorema 1), `Lemma2MarkovTail.lean` ($369$ líneas: cola logarítmica, cola Markoviana $(I - beta P) C >= gamma_1$ y dominancia sobre $U_("def")$), `Doob2D.lean` ($592$ líneas: Teorema 2 en modalidades `prosperity_only` y `global_unconditional` con parada opcional de Doob y cota geométrica) y `Main.lean` ($30$ líneas: re-exportación). La compilación (`lake build`) finalizó sin errores y `lake env lean CheckAxioms.lean` verificó sobre los $23$ teoremas principales que todos dependen únicamente de los tres axiomas estándar de Lean (`propext`, `Classical.choice`, `Quot.sound`).

== Auditoría Independiente sin `libm` y Pruebas de Mutación Adversaria

El archivo congelado `certificates/cegis_certificates.json.xz` ($7\/7$ modelos) se audita independientemente mediante `auditor/audit_standalone.py` (cero dependencias externas, solo librería estándar de Python + puente `ctypes`). Mientras la síntesis completa consumió aproximadamente $2255$ s en total ($442.2$ s en `case1a`, $422.7$ s en `case1b`, $605.6$ s en `case2`, $141.8$ s en `case3`, $374.0$ s en `sens_th125`, $254.7$ s en `sens_th1125` y $14.0$ s en `autarky_regression`), la auditoría completa en Rust DLL toma apenas **$69.80$ s** ($>32times$ más rápida), y la auditoría `--pure-python` en `Decimal` de 50 dígitos toma **$0.33$ s**.

Es fundamental delimitar el alcance exacto de ambos modos de auditoría:
- **Rust DLL (`69.80 s`):** ejecuta la verificación continua completa por intervalos IEEE-754 sin `libm` sobre `DyadicTri` (Etapa 1 2D, Etapa 2 3D, `GridEw2D`, `lower_edge_1d`, `autarky_stage1/2`), colas 1D, pasos $k=1,dots,T_("ns")$ de la cadena no estacionaria, invariantes y cotas de Doob.
- **Python `--pure-python` (`Decimal` 50d, `0.33 s`):** verifica independientemente el SHA-256, positividad de pendientes PWL, colas 1D $min\{Psi_("2slope"), Psi_("tail")^("log")\}$, precondiciones del Lema 2 ($K_("inv")(1-q) >= Y_("def",max)$ y $Psi_("def") <= m_d K + C_omega$), desigualdades nodales ($Psi >= Psi_("def")$, $W > Psi_("def")$, $Psi - B <= d_("exit")$) y cotas de Doob/`ns_chain` en 50 dígitos decimales. No repite el *Branch-and-Bound* continuo 2D/3D ni los pasos intermedios de `ns_chain`, los cuales son cubiertos por la DLL Rust.

Para demostrar sensibilidad real ante violaciones, la Tabla 5 reporta los dos hashes SHA-256 completos y el rechazo determinista de mutaciones adversarias (`tests/test_audit_mutations.py`).

#include "tables/es/tab5_audit_mutations.typ"

== Limitaciones y Frontera de la TCB

Tres limitaciones técnicas delimitan el alcance actual:
1. *Piso PWL $prop (1-beta)^(-1)$ en Markov 2D (`case3`):* En `case3_markov_ss_th150`, el algoritmo certifica la cota incondicional de Doob $tau_(M^c)$, pero no logra excluir `TAG_BAD_EXIT` en 1 paso en régimen $B$. Cuantitativamente, en el interior de $cal(D)_("SS")$ bajo $B$, la brecha de valor disponible entre el techo y el piso de *default* en la frontera es menor que el piso de aproximación PWL escalado por $(1-beta)^(-1)$ (`gap1 = 0.217 < 0.352`), lo cual impide cerrar una barrera de exclusión unilateral en régimen adverso. Asimismo, en `case3` el chequeo nodal explícito $Psi >= Psi_("def")$ en `auditor/audit_standalone.py` evalúa el conjunto `m_coll_mask` ($f >= -phi_("eff")(K) K$), que cubre íntegramente $cal(D)_("SS")$, $H$ y `TAG_BAD_EXIT` para $f >= -phi_B K$ (verificándose numéricamente $Psi - Psi_("def") >= +2.8909$ en $G$ y $+2.4331$ en $B$ incluso sobre todo `coll_all` $f >= -phi_G K$, y $>= +0.0015$ en todos los vértices de la malla).
2. *Sensibilidad de malla cerca de $K_("lo")$ y del codo de default:* La curvatura de $Psi_("def")(K)$ y del *spread* cuadrático cerca de $K_("lo")$ exige nodos geométricos suficientemente densos para evitar contraejemplos espurios en Etapa 2.
3. *Precios de deuda paramétricos:* A diferencia de Arellano (2008), donde el precio del bono $Q$ se determina en equilibrio racional consistente con la probabilidad endógena de *default* futuro, nuestro modelo emplea un *spread* racional paramétrico convexo @eq:bond_price y certifica ausencia de *default* ($W > Psi_("def")$) dentro del corredor estudiado.

// ============================================================================
// SECCIÓN 9: CONCLUSIONES
// ============================================================================
= Conclusiones

Hemos extendido la síntesis y verificación determinista de barreras de Bellman desde economías cerradas ($d = 1$) hacia una economía abierta bidimensional $(K_t, f_t, omega_t)$ con deuda soberana, *spread* endógeno al apalancamiento, *sudden stops* y fuga de capitales. La descomposición exacta en dos etapas (5D $arrow.r$ 2D + 3D) mediante la cartera escalar $a(K', f', omega)$ permite preservar verificación continua por intervalos sin `libm` ni aproximaciones neuronales, certificando en tiempo finito el escape sin quita bajo *debt overhang* heredado ($+9.6\%$), la invarianza del horizonte no estacionario $T_("ns") = 4$ en toda la familia diádica $theta in \{1.50, 1.25, 1.125\}$, y la cota incondicional de Doob ($E_(tau,"ub") = 26.40$) con cero *default* bajo volatilidad política y *Sudden Stop* sobre el dominio prudencial $cal(D)_("SS")$. La extensión de este marco hacia transiciones endógenas por tramos de consumo, zonas de adecuación de reservas ARA, decisiones discretas de salida de controles cambiarios y validación empírica soberana se desarrolla en el Paper 4 de esta serie (`aegisecon-paper4-sovereign`; Segura, 2026d).

// ============================================================================
// REFERENCIAS
// ============================================================================
#heading(numbering: none)[Referencias]

- Arellano, C. (2008). Default risk and income fluctuations in emerging economies. _American Economic Review_, 98(3), 690--712.
- Barro, R. J. (1990). Government spending in a simple model of endogenous growth. _Journal of Political Economy_, 98(5, Part 2), S103--S125.
- Dechert, W. D., & Nishimura, K. (1983). A complete characterization of optimal growth paths in an aggregated model with a non-concave production function. _Journal of Economic Theory_, 31(2), 332--354.
- Doob, J. L. (1953). _Stochastic Processes_. Wiley.
- Eaton, J., & Gersovitz, M. (1981). Debt with potential repudiation: Theoretical and empirical analysis. _Review of Economic Studies_, 48(2), 289--309.
- Huangfu, Q., & Hall, J. A. J. (2018). Parallelizing the dual revised simplex method. _Mathematical Programming Computation_, 10, 119--142.
- Kamihigashi, T., & Roy, S. (2007). A nonsmooth, nonconvex model of optimal growth. _Journal of Economic Theory_, 132(1), 435--460.
- Kraay, A., & McKenzie, D. (2014). Do poverty traps exist? Assessing the evidence. _Journal of Economic Perspectives_, 28(3), 127--148.
- Krugman, P. (1988). Financing vs. forgiving a debt overhang. _Journal of Development Economics_, 29(3), 253--268.
- Majumdar, M., & Mitra, T. (1982). Intertemporal allocation with a non-convex technology: The aggregative framework. _Journal of Economic Theory_, 27(1), 101--136.
- Mendoza, E. G. (2010). Sudden stops, financial crises, and leverage. _American Economic Review_, 100(5), 1941--1966.
- Milei, J., & Reidel, D. (2026). _Minimum Viable Scale: Bellman Barriers and the Economics of Survival_. Manuscrito de trabajo.
- Moore, R. E., Kearfott, R. B., & Cloud, M. J. (2009). _Introduction to Interval Analysis_. SIAM.
- Prajna, S., Jadbabaie, A., & Pappas, G. J. (2007). A framework for worst-case and stochastic safety verification using barrier certificates. _IEEE Transactions on Automatic Control_, 52(8), 1415--1428.
- Ravanbakhsh, H., & Sankaranarayanan, S. (2019). Learning control Lyapunov functions from counterexamples and demonstrations. _Autonomous Robots_, 43, 275--307.
- Segura, M. (2026a). _Barreras de Bellman Afiladas, Equivalencia Asintótica y Supervivencia Estocástica Certificada bajo Rendimientos Crecientes_ (AegisEcon Research Series, Paper 1/4, `github.com/lordtiva/aegisecon-paper1-mvs`).
- Segura, M. (2026b). _Trampas Institucionales, Escala de Firma y Dinámica «Red Queen»_ (AegisEcon Research Series, Paper 2/4, `github.com/lordtiva/aegisecon-paper2-institutional`).
- Segura, M. (2026d). _El Valle de la Muerte de las Reformas, Salida de Controles y Riesgo Soberano Certificado: Barreras de Bellman Bidimensionales con Transiciones Endógenas_ (AegisEcon Research Series, Paper 4/4, `github.com/lordtiva/aegisecon-paper4-sovereign`).
- Skiba, A. K. (1978). Optimal growth with a convex-concave production function. _Econometrica_, 46(3), 527--539.
- Tucker, W. (2011). _Validated Numerics: A Short Introduction to Rigorous Computations_. Princeton University Press.
- Wagener, F. O. O. (2003). Skiba points and heteroclinic bifurcations, with applications to the shallow lake system. _Journal of Economic Dynamics and Control_, 27(9), 1533--1561.

// ============================================================================
// APÉNDICE TÉCNICO
// ============================================================================
#pagebreak()
#set heading(numbering: "A.1.")
#counter(heading).update(0)
#counter(figure.where(kind: table)).update(0)
#show figure.where(kind: table): set figure(numbering: n => "A." + str(n))

= Apéndice Técnico

== Desambiguación Notacional

La Tabla A.1 reúne los símbolos principales empleados en el modelo bidimensional y en los siete certificados congelados.

#include "tables/es/tabA1_notation.typ"

== Demostraciones Auxiliares y Aritmética de Intervalos sin `libm`

El núcleo `rust_verifier/src/lib.rs` implementa aritmética de intervalos IEEE-754 con redondeo dirigido (`next_up` / `next_down` en aritmética entera de bits) y cero llamadas a `libm`:
1. *`iv_ln_pt(x)`:* Todo $x > 0$ se reduce exactamente mediante potencias de $2$ a una mantisa $m = x dot 2^(-k) in [sqrt(0.5), sqrt(2)]$, aplicando $s = (m - 1)\/(m + 1)$ ($|s| <= 0.1716$) y evaluando $2 sum_(n=0)^(9) s^(2n+1)\/(2n+1)$ más la cota geométrica exacta del residuo $(2 |s|^(21)) / (21 (1 - s^2))$ con signo conservador.
2. *`derivs_a_iv` y borde colateral:* Evalúa simultáneamente $a(K', f', omega)$ y sus derivadas parciales $partial_(K') a, partial_(f') a$ sobre cajas $[K'_("lo"), K'_("hi")] times [f'_("lo"), f'_("hi")]$, comprobando el Lema 1 antes de iniciar el *Branch-and-Bound*.
3. *Forma centrada 1D en `rs2_verify_lower_edge_1d`:* En la arista inferior $f' = -phi_omega K'$ (exigiendo `0.0` exacto en `f_nodes`), la evaluación directa de $J_omega (a) - Psi_(omega')$ sufre cancelación de orden $O(h)$; la forma centrada evalúa en el punto medio $K'_m$ y acota el resto con la pendiente exacta de $a$ sobre la arista, evitando falsos contraejemplos.
4. *Supergradiente cóncavo en ocio y en $Phi_j (R)$ por tramo:* Dado que $(1 - eta)ln(1 - L)$ y cada envolvente por tramo $Phi_j (R)$ son cóncavas en $L$ y $R > a_j$ respectivamente, sobre cualquier sub-caja en $(R, L)$ la cota superior linealizada por su supergradiente en el centro $(R_m, L_m)$ es estrictamente válida y converge cuadráticamente con el refinamiento diádico; si una caja toca $L = 1$, el verificador exige corte verificado con sub-caja en $1 - 10^(-15)$ sin truncamiento silencioso.

== Cota de Parada Opcional de Doob en $RR^2$ y Cierre Convexo del Testigo

Para $Z_t := sum_(s=0)^(t-1) beta^s u_s + beta^t B_(omega_t)(K_t, f_t)$ detenido en $tau_(M^c) and T_0$ (con $tau_(M^c) >= 1$), la condición global $cal(T)_("rep") B <= B$ en $M$ garantiza $EE[Z_(t+1) | cal(F)_t] <= Z_t$. Por el Teorema de Parada Opcional de Doob:
$ W_(omega_0)(K_0, f_0) <= V_(omega_0)(K_0, f_0) <= B_(omega_0)(K_0, f_0) + p_(T_0) beta d_("exit") + (1 - p_(T_0)) beta^(T_0) d_("stay"), $
de donde $p_(T_0) := Pr(tau_(M^c) <= T_0) >= epsilon.alt_0 (T_0) = (m_infinity - beta^(T_0) d_("stay")) / (beta d_("exit") - beta^(T_0) d_("stay"))$. En el testigo `GridEw2D`, las políticas óptimas candidatas $(K', f', L)$ son afines por tramos sobre sub-triángulos de `Mesh2D`; para garantizar factibilidad continua en todo el interior de cada triángulo (y no solo en vértices), `rs2_verify_witness_2d` impone explícitamente `kp_min_domain` ($K' >= b_K$ o $K_("buf")$ en $G$) y verifica la desigualdad inversa de Bellman por intervalos.

== Sensibilidad Completa en VFI 2D

La Tabla A.2 detalla el barrido completo de VFI 2D en ambos benchmarks para $theta in \{1.50, 1.25, 1.125\}$ y $p_("rev") in \{0.00, 0.04, 0.08, 0.12, 0.16, 0.20\}$ desde `certificates/vfi2d_results.json`.

#include "tables/es/tabA2_vfi_sensitivity.typ"

== Protocolo de Reproducción Integral (Capa Pública Auditable)

Todo el repositorio (`aegisecon-paper3-open2d`) es auditable y reproducible bajo licencia MIT sin requerir el código propietario de síntesis o VFI:
```powershell
python verify_all.py
```
Este comando ejecuta secuencialmente `cargo test` y la verificación `zero-libm` de `rust_verifier/`, la auditoría dual de `certificates/cegis_certificates.json.xz` mediante `auditor/audit_standalone.py`, la batería adversaria `pytest tests/test_audit_mutations.py`, la verificación formal `lake build` + `CheckAxioms.lean` en Lean 4.36.0, la regeneración bilingüe de figuras y tablas y la compilación de `paper/main_es.pdf` y `paper/main_en.pdf`.
