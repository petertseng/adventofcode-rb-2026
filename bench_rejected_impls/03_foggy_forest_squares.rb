require 'benchmark'

bench_candidates = []

bench_candidates << def combination_right_to_left(rows, pts, _rowbits, height, width)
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

  [aligned, unaligned]
end

bench_candidates << def combination_right_to_left_bits(rows, pts, rowbits, height, width)
  aligned = 0
  unaligned = 0

  rows.combination(2) { |(y1, x1s), (y2, x2s)|
    # by construction, y1 < y2
    dy = y2 - y1

    x1bits = x1s.sum { |x1| x1 + dy < width ? 1 << x1 : 0 }
    x2bits = x1bits << dy
    y1x1bits = rowbits[y1] & x1bits
    y1x2bits = rowbits[y1] & x2bits
    y2x1bits = rowbits[y2] & x1bits
    y2x2bits = rowbits[y2] & x2bits
    bits = y1x1bits & (y1x2bits >> dy) & y2x1bits & (y2x2bits >> dy)
    aligned += bits.to_s(2).count(?1)

    x1s.reverse_each { |x1|
      # rotated AKA unaligned
      # we label the four extrema as:
      # 1: smallest y
      # 2: largest x
      # 3: largest y
      # 4: smallest x
      # by construction, 1 and 2 already exist,
      # so bounds checks only need to be done on 3 and 4.

      x4 = x1 - dy
      break if x4 < 0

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

  [aligned, unaligned]
end


bench_candidates << def combination_left_to_right(rows, pts, _rowbits, height, width)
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

      x2s.each { |x2|
        next if x1 >= x2

        dx = x2 - x1

        y3 = y2 + dx
        break if y3 >= height
        x3 = x2 - dy
        y4 = y3 - dy
        # equivalently, y4 = y1 + dx and x4 = x3 - dx

        unaligned += 1 if pts[y3 * width + x3] && pts[y4 * width + x4]
      }
    }
  }

  [aligned, unaligned]
end

bench_candidates << def two_each_left_to_right(rows, pts, _rowbits, height, width)
  aligned = 0
  unaligned = 0

  rows.each { |y1, x1s|
    rows.reverse_each { |y2, x2s|
      break if y1 >= y2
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

        x2s.each { |x2|
          next if x1 >= x2

          dx = x2 - x1

          y3 = y2 + dx
          break if y3 >= height
          x3 = x2 - dy
          y4 = y3 - dy
          # equivalently, y4 = y1 + dx and x4 = x3 - dx

          unaligned += 1 if pts[y3 * width + x3] && pts[y4 * width + x4]
        }
      }
    }
  }

  [aligned, unaligned]
end

results = {}

rows = ARGF.each_line(chomp: true).filter_map.with_index { |line, y|
  xs = line.gsub(/#/).map { Regexp.last_match.begin(0) }
  [y, xs.freeze].freeze unless xs.empty?
}.freeze

width = rows.map { |y, xs| xs.max }.max + 1
height = rows[-1][0] + 1

pts = Array.new(height * width)
rows.each { |y, xs|
  xs.each { |x|
    pts[y * width + x] = true
  }
}
pts.freeze

rowbits = Array.new(height)
rows.each { |y, xs|
  rowbits[y] = xs.sum { 1 << it }
}
rowbits.freeze

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 10.times { results[f] = send(f, rows, pts, rowbits, height, width) } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
