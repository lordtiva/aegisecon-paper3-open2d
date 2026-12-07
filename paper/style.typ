// ============================================================================
// Plantilla Editorial Compartida — Serie de Investigación AegisEcon (Papers 1–4)
// Base tipográfica y visual: Paper 4 (AegisEcon v1.5)
// ============================================================================

#let thm_box(title, body) = block(
  width: 100%,
  breakable: false,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#f3f7fb"),
  stroke: (left: 3pt + rgb("#0b2c4d"), top: 0.4pt + luma(205), right: 0.4pt + luma(205), bottom: 0.4pt + luma(205)),
  [
    #text(weight: "bold", fill: rgb("#0b2c4d"))[#title]
    #v(0.2em)
    #body
  ],
)

#let prop_box(title, body) = block(
  width: 100%,
  breakable: false,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#f6fbf6"),
  stroke: (left: 3pt + rgb("#1a5c2e"), top: 0.4pt + luma(205), right: 0.4pt + luma(205), bottom: 0.4pt + luma(205)),
  [
    #text(weight: "bold", fill: rgb("#1a5c2e"))[#title]
    #v(0.2em)
    #body
  ],
)

#let obs_box(title, body) = block(
  width: 100%,
  breakable: false,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#fffbeb"),
  stroke: (left: 3pt + rgb("#b45309"), top: 0.4pt + luma(215), right: 0.4pt + luma(215), bottom: 0.4pt + luma(215)),
  [
    #text(weight: "bold", fill: rgb("#92400e"))[#title]
    #v(0.2em)
    #body
  ],
)

#let alg_box(title, body) = block(
  width: 100%,
  breakable: false,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#f8fafc"),
  stroke: 0.6pt + rgb("#1f4e78"),
  [
    #text(weight: "bold", fill: rgb("#1f4e78"))[#title]
    #v(0.25em)
    #body
  ],
)

#let proof_box(body, label: "Demostración.") = block(
  width: 100%,
  breakable: true,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#fafafa"),
  stroke: (left: 3pt + luma(150), top: 0.4pt + luma(210), right: 0.4pt + luma(210), bottom: 0.4pt + luma(210)),
  [
    #text(weight: "bold")[#label ] #body #box[#h(0.4em)$square$]
  ],
)

#let proof_box_en(body) = proof_box(body, label: "Proof.")

#let cert_box(title, body) = block(
  width: 100%,
  breakable: false,
  inset: 9.5pt,
  radius: 3.5pt,
  fill: rgb("#f5f3ff"),
  stroke: (left: 3pt + rgb("#5b21b6"), top: 0.4pt + luma(205), right: 0.4pt + luma(205), bottom: 0.4pt + luma(205)),
  [
    #text(weight: "bold", fill: rgb("#5b21b6"))[#title]
    #v(0.2em)
    #body
  ],
)

#let aegisecon_paper(
  title: "",
  subtitle: "",
  short_title: "",
  paper_num: 1,
  lang: "es",
  date_str: "Diciembre 2026",
  repo_slug: "",
  abstract: [],
  jel: [],
  keywords: [],
  body,
) = {
  let series_label = if lang == "en" {
    "AegisEcon Research Series — Paper " + str(paper_num) + "/4"
  } else {
    "Serie de Investigación AegisEcon — Paper " + str(paper_num) + "/4"
  }
  let author_meta = if lang == "en" {
    "Independent Research — " + series_label + " | " + date_str
  } else {
    "Investigación Independiente — " + series_label + " | " + date_str
  }
  let abs_heading = if lang == "en" { "Abstract" } else { "Resumen" }
  let jel_label = if lang == "en" { "JEL Codes:" } else { "Códigos JEL:" }
  let kw_label = if lang == "en" { "Keywords:" } else { "Palabras clave:" }

  set document(title: title, author: "Marcelo Segura")

  set page(
    paper: "a4",
    margin: (top: 2.2cm, bottom: 2.3cm, left: 2.1cm, right: 2.1cm),
    header: context {
      if counter(page).get().first() > 1 [
        #set text(size: 8.2pt, fill: luma(110))
        #grid(
          columns: (1fr, auto),
          [#short_title],
          [#series_label],
        )
        #v(-0.4em)
        #line(length: 100%, stroke: 0.35pt + luma(195))
      ]
    },
    footer: context {
      set text(size: 8.5pt, fill: luma(110))
      align(center)[— #counter(page).display() —]
    },
  )

  set text(
    font: ("Linux Libertine", "Libertinus Serif", "Georgia", "DejaVu Serif"),
    size: 10.2pt,
    lang: lang,
    hyphenate: true,
  )

  set par(
    justify: true,
    leading: 0.65em,
    spacing: 0.88em,
  )

  set math.equation(numbering: "(1)")
  show ref: it => {
    let el = it.element
    if el != none and el.func() == math.equation {
      link(el.location(), numbering(el.numbering, ..counter(math.equation).at(el.location())))
    } else {
      it
    }
  }
  set heading(numbering: "1.1.")

  show heading.where(level: 1): it => block(
    above: 1.55em,
    below: 0.72em,
    breakable: false,
    [
      #text(size: 13.0pt, weight: "bold", fill: rgb("#0b2c4d"))[#it]
      #v(-0.5em)
      #line(length: 100%, stroke: 0.7pt + rgb("#0b2c4d"))
    ],
  )

  show heading.where(level: 2): it => block(
    above: 1.2em,
    below: 0.58em,
    breakable: false,
    text(size: 11.2pt, weight: "bold", fill: rgb("#1f4e78"))[#it],
  )

  show heading.where(level: 3): it => block(
    above: 0.9em,
    below: 0.45em,
    breakable: false,
    text(size: 10.3pt, weight: "bold", fill: rgb("#2c3e50"))[#it],
  )

  show figure.caption: it => block(
    width: 94%,
    text(size: 8.8pt, fill: luma(60))[#it],
  )

  show table: set text(size: 7.5pt)

  // Portada / Título y Resumen
  align(center)[
    #text(size: 15.8pt, weight: "bold", fill: rgb("#0b2c4d"))[#title]
    #v(0.45em)
    #text(size: 10.6pt, style: "italic", fill: rgb("#1f4e78"))[#subtitle]
    #v(0.7em)
    #text(size: 10.5pt, weight: "bold")[Marcelo Segura] \
    #text(size: 9.0pt, fill: luma(95))[#author_meta]
    #if repo_slug != "" [
      \ #text(size: 8.4pt, fill: luma(110))[#link("https://github.com/lordtiva/" + repo_slug)[#raw("github.com/lordtiva/" + repo_slug)]]
    ]
  ]

  v(0.6em)

  block(
    width: 100%,
    inset: 11pt,
    radius: 4pt,
    fill: rgb("#f8fafc"),
    stroke: 0.5pt + luma(200),
    [
      #text(weight: "bold", size: 9.8pt, fill: rgb("#0b2c4d"))[#abs_heading]
      #v(0.25em)
      #set text(size: 9.3pt)
      #abstract
      #v(0.3em)
      *#jel_label* #jel \
      *#kw_label* #keywords
    ],
  )

  body
}
