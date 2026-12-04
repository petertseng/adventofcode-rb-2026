def best(s)
  ords = s.each_char.with_index.map { |c| c == ?? ? nil : c.ord }.freeze
  (1...s.size).find { possible?(ords, it) } || s.size
end

def possible?(s, len)
  len.times.all? { |n|
    req = nil
    s[(n..) % len].none? { |c|
      c && (req ||= c) != c
    }
  }
end

lines = ARGF.map { it.chomp.freeze }.freeze

puts lines.sum(&method(:best))
puts best(lines.join)
