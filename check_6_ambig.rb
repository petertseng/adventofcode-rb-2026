def dist2((y1, x1), (y2, x2))
  (y1 - y2).abs + (x1 - x2).abs
end

# Which points among pts1 cannot uniquely be determined by their distance from each point in pts2?
def ambig(pts1, pts2)
  pts1.group_by { |pt|
    pts2.map { |pt2| dist2(pt, pt2) }
  }.select { |k, v| v.size > 1 }.values.map(&:freeze).freeze
end

def coloursz(ambig)
  "\e[1;#{ambig.any? ? 31 : 32}m#{ambig.size}\e[0m"
end

pts = (20..60).to_a.product((26..66).to_a).map(&:freeze).freeze

# which corners do we need?

ambig_init = ambig(
  pts,
  givens = [[47, 30], [29, 59], [56, 35]].map(&:freeze).freeze,
)

corners = [20, 60].product([26, 66]).map(&:freeze).freeze

[1, 2].each { |n|
  corners.combination(n) { |comb|
    still_ambig = ambig_init.select { ambig(it, comb).any? }
    puts "still ambiguous with #{givens + comb}: #{coloursz(still_ambig)}"
  }
}

puts

# do we need all 3 given points?

[0, 1, 2].find { |n|
  givens.combination(n).any? { |subgivens|
    ambig(pts, pts2 = subgivens + [[20, 26], [60, 26]]).then {
      puts "still ambiguous with #{pts2}: #{coloursz(it)}"
      it.empty?
    }
  }
}
