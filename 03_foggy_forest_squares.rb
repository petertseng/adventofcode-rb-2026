width = 0

rows = ARGF.each_line(chomp: true).filter_map.with_index { |line, y|
  xs = line.gsub(?#).map { Regexp.last_match.begin(0) }
  next if xs.empty?
  width = [width, xs[-1] + 1].max
  [y, xs.freeze].freeze
}.freeze

height = rows[-1][0] + 1

pts = Array.new(height * width)
rows.each { |y, xs|
  xs.each { |x|
    pts[y * width + x] = true
  }
}
pts.freeze

aligned = 0
unaligned = 0

rows.combination(2) { |(y1, x1s), (y2, x2s)|
  # by construction, y1 < y2
  dy = y2 - y1

  x1s.each { |x1|
    # aligned: dy == dx
    x2 = x1 + dy
    aligned += 1 if x2 < width && pts[y2 * width + x2] && pts[y1 * width + x2] && pts[y2 * width + x1]

    # rotated AKA unaligned
    # we label the four extrema as:
    # 1: smallest y
    # 2: largest x
    # 3: largest y
    # 4: smallest x
    # by construction, 1 and 2 already exist,
    # so bounds checks only need to be done on 3 and 4.

    x4 = x1 - dy
    next if x4 < 0

    x2s.reverse_each { |x2|
      break if x1 >= x2

      dx = x2 - x1

      y3 = y2 + dx
      next if y3 >= height
      x3 = x2 - dy
      y4 = y3 - dy
      # equivalently, y4 = y1 + dx and x4 = x3 - dx

      unaligned += 1 if pts[y3 * width + x3] && pts[y4 * width + x4]
    }
  }
}

puts aligned
puts aligned + unaligned
