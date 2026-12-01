freq = ARGF.map(&method(:Integer)).tally.freeze

%i(max_by min_by).each { |sym|
  puts freq.keys.public_send(sym, 3, &freq).reduce(:*)
}
