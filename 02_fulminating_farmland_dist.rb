COLOUR = 'roygbv'.each_char.with_index.to_h.freeze

def dist(a, b)
  b - a + (b <= a ? COLOUR.size : 0)
end

prog = ARGF.read.chomp.each_char.map { COLOUR.fetch(it) }.freeze

puts [0].chain(prog).each_cons(2).sum { |ks| dist(*ks) }

freq = prog.tally.freeze
# desired order: descending, except 0 is at the start
puts [0].chain(COLOUR.values.reverse.rotate(-1).select(&freq)).each_cons(2).sum { |a, b|
  dist(a, b) + (freq[b] - 1) * COLOUR.size
}
