require_relative 'lib/union_find'

rows = ARGF.map { |line|
  case line.split
  in [a, 'is', 'at', coords]
    y, x = coords.split(?,).map(&method(:Integer))
    {vars: {a => 1}.freeze, y: y, x: x}.freeze
  in [a, 'is', delta, 'from', b]
    y, x = delta.split(?,).map(&method(:Integer))
    {vars: {a => 1, b => -1}.freeze, y: y, x: x}.freeze
  in [a, 'is', 'between', b, 'and', c]
    {vars: {a => 2, b => -1, c => -1}.freeze, y: 0, x: 0}.freeze
  end
}.freeze

uf = UnionFind.new(rows.flat_map { |row| row[:vars].keys }.uniq)
rows.each { |row|
  row[:vars].keys.combination(2) { |a, b|
    uf.union(a, b)
  }
}

def solve(matrix, n)
  # Each row:
  # [ { column => Rational coefficient }, y, x ]

  a = matrix.map { |vars, y, x|
    [vars.reject { |_, v| v == 0 }, y, x]
  }

  pivot_row = 0
  pivot_columns = []

  # Forward elimination
  n.times { |col|
    pivot = (pivot_row...a.size).find { |r|
      a[r][0][col]
    }
    next unless pivot

    a[pivot_row], a[pivot] = a[pivot], a[pivot_row]

    prow = a[pivot_row]
    pivot_value = prow[0][col]

    (pivot_row + 1...a.size).each { |r|
      row = a[r]
      next unless factor = row[0].delete(col)

      mult = factor / pivot_value

      prow[0].each { |c, value|
        next if c == col

        v = (row[0][c] || 0) - mult * value

        if v == 0
          row[0].delete(c)
        else
          row[0][c] = v
        end
      }

      row[1] -= mult * prow[1]
      row[2] -= mult * prow[2]
    }

    pivot_columns << col
    pivot_row += 1

    break if pivot_row == a.size
  }

  a.each { |vars, y, x|
    raise 'inconsistent' if vars.empty? && (y != 0 || x != 0)
  }

  # Back substitution
  (pivot_columns.size - 1).downto(0) { |i|
    col = pivot_columns[i]
    vars, y, x = a[i]

    ((i + 1)...pivot_columns.size).each { |j|
      c = pivot_columns[j]
      next unless factor = vars.delete(c)

      y -= factor * a[j][1]
      x -= factor * a[j][2]
    }

    divisor = vars.fetch(col)

    a[i][1] = y / divisor
    a[i][2] = x / divisor
  }

  colmap = pivot_columns.each_with_index.to_h

  ->v {
    i = colmap[v]
    raise "underdetermined variable: #{v}" unless i

    a[i][1..2]
  }
end

sample = rows.size == 8

soln_by_uf_set = {}
id_by_uf_set = {}

['SHOVEL', sample ? 'SHOVEL' : ?X].each { |goal|
  uf_set = uf.find(goal)
  soln = soln_by_uf_set[uf_set] ||= begin
    id = Hash.new { |h, k| h[k] = h.size }

    mat = rows.filter_map { |row|
      next if uf.find(row[:vars].keys[0]) != uf_set
      vars = row[:vars].to_h { |k, v| [id[k], Rational(v)] }.freeze
      [vars, Rational(row[:y]), Rational(row[:x])].freeze
    }.freeze

    id.default_proc = nil
    id_by_uf_set[uf_set] = id.freeze

    solve(mat, id.size)
  end

  yx = soln[id_by_uf_set[uf_set][goal]]
  puts yx.map { |v|
    v.denominator == 1 ? v.to_i : v
  }.join(?,)
}
