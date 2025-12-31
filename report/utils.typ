#import "@preview/algorithmic:1.0.7"
#import algorithmic: arraify

#let format(number, precision) = {
  assert(precision > 0)
  let s = str(calc.round(number, digits: precision))
  let after_dot = s.find(regex("\..*"))
  if after_dot == none {
    s = s + "."
    after_dot = "."
  }
  for i in range(precision - after_dot.len() + 1) {
    s = s + "0"
  }
  s
}

#let formatted-algo(algo) = {
  set text(size: 9.5pt)
  [
    #algo
  ]
}

#let GrayedComment = c => {
  return (text(sym.triangle.stroked.r + " " + c, black.lighten(55%)),)
}

#let GrayedLineComment(l, c) = {
  let l = arraify(l).flatten()
  (
    [
      #l.first()
      #h(1fr)
      #{
        set text(black.lighten(55%))
        sym.triangle.stroked.r + " " + c
      }
    ],
    ..l.slice(1),
  )
}
