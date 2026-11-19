// Vector HUD preview for agy-hud README (pure ASCII source with Typst Unicode escapes)
#set page(width: 980pt, height: auto, margin: 16pt, fill: none)
#set text(font: "JetBrainsMono NF", size: 10.5pt, fill: rgb("#cdd6f4"))

#let bg-frame = rgb("#16181f")
#let bg-bar = rgb("#1e212b")
#let bg-chip = rgb("#1e212b")
#let border = rgb("#2b3040")

#let fg = rgb("#cdd6f4")
#let dim = rgb("#6c7086")
#let grn = rgb("#a6e3a1")
#let cyn = rgb("#89dceb")
#let ylw = rgb("#f9e2af")
#let red = rgb("#f38ba8")
#let blu = rgb("#89b4fa")
#let mag = rgb("#cba6f7")

#let seg(clr, txt) = text(fill: clr, txt)
#let bseg(clr, txt) = text(fill: clr, weight: "bold", txt)
#let pipe = text(fill: dim, " \u{2502} ")
#let section-lbl(txt) = text(fill: dim, size: 8.5pt, weight: "bold", tracking: 0.4pt, upper(txt))

#let dot(clr) = box(circle(radius: 5.2pt, fill: clr))

#let term-row(body) = block(
  width: 100%,
  inset: (x: 10pt, y: 7pt),
  radius: 6pt,
  fill: rgb("#11131a"),
  stroke: 0.75pt + rgb("#222634"),
  body,
)

#let tab-row(body) = block(
  width: 100%,
  inset: (x: 12pt, y: 7pt),
  radius: 6pt,
  fill: bg-chip,
  stroke: 0.75pt + border,
  text(font: "JetBrainsMono NF", size: 10pt, fill: fg, body),
)

#block(
  width: 100%,
  fill: bg-frame,
  stroke: 1pt + border,
  radius: 10pt,
  clip: true,
)[
  // Window title bar
  #block(
    width: 100%,
    fill: bg-bar,
    stroke: (bottom: 1pt + border),
    inset: (x: 16pt, y: 10pt),
  )[
    #grid(
      columns: (auto, 1fr, 44pt),
      align: (left + horizon, center + horizon, right + horizon),
      gutter: 12pt,
      [#stack(dir: ltr, spacing: 7pt, dot(rgb("#ff5f56")), dot(rgb("#ffbd2e")), dot(rgb("#27c93f")))],
      [#text(size: 9.5pt, fill: rgb("#bac2de"), "\u{25c9} THINKING \u{00b7} demo-project [AUTO] \u{00b7} \u{25c8} 2 \u{2014} Refactor telemetry parser")],
      [],
    )
  ]

  // Body
  #block(width: 100%, inset: 18pt)[
    #section-lbl("agy-statusline  \u{00b7}  default nerd font preset (wide / medium / narrow)")
    #v(8pt)

    // Wide >= 130 cols
    #term-row[
      #seg(grn, "\u{25cf} READY")
      #h(5pt)
      #seg(grn, "\u{f132}")
      #h(5pt)
      #seg(dim, "STD")
      #pipe
      #seg(fg, "Gemini 3.5 Pro (High)")
      #pipe
      #seg(grn, "\u{2501}\u{2501}\u{2501}")#seg(dim, "\u{2500}\u{2500}\u{2500}\u{2500}\u{2500}\u{2500}\u{2500}")
      #seg(grn, " 35%")
      #h(5pt)
      #seg(cyn, "\u{26a1}\u{fe0e}75%")
      #pipe
      #seg(mag, "\u{f418} main")#seg(ylw, "*")
      #pipe
      #seg(cyn, "\u{f06a9}")#seg(fg, " 2/3")
      #pipe
      #seg(ylw, "\u{f0ae}")#seg(fg, " 4")
      #pipe
      #seg(blu, "\u{f15c}")#seg(fg, " 2")
      #pipe
      #seg(grn, "\u{f240} 85% (5h)")
      #pipe
      #seg(blu, "\u{f073} 90% (wk)")
    ]

    #v(6pt)

    // Medium 100-129 cols
    #term-row[
      #seg(cyn, "\u{25c9} THINKING")
      #h(5pt)
      #seg(grn, "\u{f132}")
      #h(5pt)
      #seg(ylw, "AUTO")
      #pipe
      #seg(fg, "Gemini 3.5 Flash")
      #pipe
      #seg(ylw, "\u{2501}\u{2501}\u{2501}")#seg(dim, "\u{2500}\u{2500}")
      #seg(ylw, " 62%")
      #h(5pt)
      #seg(cyn, "\u{26a1}\u{fe0e}75%")
      #pipe
      #seg(mag, "\u{f418} main")
      #pipe
      #seg(red, "\u{f243} 15% (3p) \u{f252}1h30m")
      #pipe
      #seg(red, "\u{f073} 12% (wk) \u{f252}2d0h")
    ]

    #v(6pt)

    // Narrow < 100 cols
    #term-row[
      #bseg(ylw, "\u{f071} CONFIRM TOOL")
      #h(5pt)
      #seg(ylw, "\u{f09c}")
      #h(5pt)
      #seg(blu, "PLAN")
      #pipe
      #seg(fg, "Gemini 3.5 Pro")
      #pipe
      #seg(red, "87% !200k")
      #pipe
      #seg(red, "\u{f244} 10% (5h) \u{f252}45m")
    ]

    #v(14pt)
    #line(length: 100%, stroke: 0.75pt + border)
    #v(12pt)

    #section-lbl("agy-title  \u{00b7}  tab-first terminal window / tab titles")
    #v(8pt)

    #tab-row("\u{25cf} demo-project [STD]")
    #v(5pt)
    #tab-row("\u{25c9} THINKING \u{00b7} demo-project [AUTO] \u{00b7} \u{25c8} 2 \u{2014} Refactor telemetry parser")
    #v(5pt)
    #tab-row("\u{26a0}\u{fe0e} CONFIRM \u{00b7} infra-app [PLAN] \u{00b7} !87% \u{2014} Verify deployment step")
  ]
]
