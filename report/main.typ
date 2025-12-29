#import "@preview/charged-ieee:0.1.4": ieee

#import "@preview/algorithmic:1.0.7"
#import algorithmic: algorithm-figure, style-algorithm

// Set page numbering must be applied before ieee is shown to prevent place from making the text jump to the next page.
#set page(numbering: "1", margin: (x: 30pt, top: 50pt, bottom: 60pt))

#show: ieee.with(
  title: [
    Parallel Gorilla Troops Optimizer: A Comparative Approach #linebreak()
    #text([TO BE MADE PUBLIC: #link("https://github.com/HFR1994/hpc_unitn")], red, size: 12pt)
  ],
  authors: (
    (
      name: "Elena Ferro",
      organization: [Student ID 266140],
      email: "elena.ferro@studenti.unitn.it",
    ),
    (
      name: "Héctor Carlos Flores Reynoso",
      organization: [Student ID #text("TODO", red)],
      email: "hector.floresreynoso@studenti.unitn.it",
    ),
  ),
  bibliography: bibliography("refs.bib"),
  figure-supplement: [Fig.],
  paper-size: "a4",
)


#show raw: set text(font: "IBM Plex Mono", size: 9.5pt)

#set list(spacing: 0.65em)
#set enum(spacing: 0.65em)

#show math.equation.where(block: true): set block(spacing: 1.25em)
#set math.equation(supplement: [Eq.])

#show: style-algorithm.with(
  breakable: true,
  placement: auto,
)

// Table styles
#show table.cell.where(x: 0): strong
#show table.cell.where(y: 0): strong
#show table.cell.where(y: 0): smallcaps
#set table.cell(align: horizon + right)

// Set table alternating row colors and frame
#let frame(stroke) = (x, y) => (
  left: if x > 0 { 0.25pt + rgb("#ddd") } else { stroke },
  right: stroke,
  top: if y < 2 { stroke } else { 0.25pt + rgb("#ddd") },
  bottom: stroke,
)
#set table(
  fill: (_, y) => if calc.odd(y) { rgb("#f1f1f1") },
  stroke: frame(0.5pt + black),
)


#include "glossary.typ"

#include "sections/introduction.typ"
#include "sections/background.typ"
#include "sections/parallel_design.typ"
#include "sections/implementation.typ"
#include "sections/performance_and_scalability_analysis.typ"
#include "sections/conclusions.typ"
