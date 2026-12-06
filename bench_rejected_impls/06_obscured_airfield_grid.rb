require 'benchmark'
require_relative '../lib/search'

bench_candidates = []

using(Module.new { refine(Array) {
  def vminus(v2)
    [self[0] - v2[0], self[1] - v2[1]].freeze
  end
  def vmult(v2)
    [self[0] * v2[0], self[1] * v2[1]].freeze
  end
}})

bench_candidates << def mkgrid(neigh)
  sz = neigh.size
  sidelen = Math.sqrt(sz).round
  raise "#{sidelen}^2 != #{sz}" if sidelen * sidelen != sz

  pos = {}
  id = Array.new(sidelen) { Array.new(sidelen) }

  unused_neigh = neigh.transform_values(&:dup).freeze
  to_add, _ = neigh.find { |_, v| v.size == 2 }

  add = ->(i, y, x) {
    id[y][x] = i
    pos[i] = [y, x].freeze if [1, 2, 3, 7, 2026].include?(i)
    neigh[i].each { |n| unused_neigh[n].delete(i) }
  }
  # top edge
  sidelen.times { |x|
    add[to_add, 0, x]
    to_add = unused_neigh[to_add].min_by { unused_neigh[it].size }
  }
  id[0].freeze
  (1...sidelen).each { |y|
    above = id[y - 1]
    sidelen.times { |x|
      add[unused_neigh[above[x]][0], y, x]
    }
    id[y].freeze
  }
  id.freeze
  pos.freeze

  centre_id = id[sidelen / 2][sidelen / 2]

  v12 = pos[1].vminus(pos[2])
  sample = neigh.size == 9 && centre_id == 6
  expected = (sample ? [1, -2] : [18, -29]).freeze

  op = {
    expected.map(&:abs) => :itself,
    expected.map(&:abs).reverse => :reverse,
  }.fetch(v12.map(&:abs))

  mult = v12.zip(expected.public_send(op).freeze).map { |a, b|
    {-b => -1, b => 1}.fetch(a)
  }.freeze

  transform = ->v { v.vmult(mult).public_send(op).freeze }

  v13 = transform[pos[1].vminus(pos[3])]
  raise "#{v13} wrong, recalibrate" if v13 != (sample ? [-1, 0] : [-9, -5])

  v1g = transform[pos[1].vminus(pos[sample ? 7 : 2026])]

  [centre_id, [(sample ? [11, 20] : [47, 30]).vminus(v1g)]]
end

def triangulate(neigh, unknown, knowns, pts)
  goals = Search.bfs([unknown], neighbours: neigh, goal: knowns.to_proc, num_goals: knowns.size)[:goals]
  dists = goals.values_at(*knowns.keys)
  pts.select { |y, x|
    dists.zip(knowns.values).all? { |dist, (ky, kx)| (y - ky).abs + (x - kx).abs == dist }
  }.map(&:freeze).freeze
end

def ring(n, ymin, ymax, xmin)
  len = ymax - ymin
  xmax = xmin + len
  ymin += n
  ymax -= n
  xmin += n
  xmax -= n
  ((xmin..xmax).flat_map { |x| [[ymin, x], [ymax, x]] } + ((ymin + 1)...ymax).flat_map { |y| [[y, xmin], [y, xmax]] }).map(&:freeze).freeze
end

bench_candidates << def dist_hardcode_corners(neigh)
  ring = Search.bfs(neigh.select { |k, v| v.size < 4 }.keys, neighbours: neigh, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  centre_id = ring.keys.last
  cands = if neigh.size == 9 && centre_id == 6
    triangulate(
      neigh,
      7,
      {1 => [11, 20], 2 => [10, 22], 3 => [12, 20]}.each_value(&:freeze).freeze,
      (10..12).to_a.product((20..22).to_a).map(&:freeze).freeze,
    )
  else
    corner_ids = neigh.select { |k, v| v.size == 2 }.keys
    raise "1 in ring #{ring[1]} != 4" if ring[1] != 4
    # need two adjacent (not opposite) corners (check_6_ambig)
    corner_dists = Search.bfs([1], neighbours: neigh, goal: corner_ids.to_h { [it, true] }.freeze, num_goals: 2)[:goals]
    raise "dists #{corner_dists.map(&:last)} != [17, 31]" if corner_dists.map(&:last) != [17, 31]
    ll, ul = corner_dists.map(&:first)
    triangulate(
      neigh,
      2026,
      {ll => [60, 26], ul => [20, 26]}.each_value(&:freeze).freeze,
      ring(ring[2026], 20, 60, 26),
    )
  end

  [centre_id, cands]
end

def corners(neigh, ring, known, (y, x))
  sz = neigh.size
  sidelen = Math.sqrt(sz).round
  raise "#{sidelen}^2 != #{sz}" if sidelen * sidelen != sz

  corner_ids = neigh.select { |k, v| v.size == 2 }.keys
  corners = Search.bfs([known], neighbours: neigh, goal: corner_ids.to_h { [it, true] }.freeze, num_goals: 2)[:goals]

  remaining_dist = corners.values[0] - ring[known]
  corner1s = triangulate(neigh, corners.keys[0], {2 => [29, 59], 3 => [56, 35]}, [
    [y - ring[known], x - remaining_dist],
    [y - ring[known], x + remaining_dist],
    [y + ring[known], x - remaining_dist],
    [y + ring[known], x + remaining_dist],
    [y - remaining_dist, x - ring[known]],
    [y - remaining_dist, x + ring[known]],
    [y + remaining_dist, x - ring[known]],
    [y + remaining_dist, x + ring[known]],
  ])
  raise "too many corner 1 #{corner1s}" if corner1s.size > 1
  corner1 = corner1s[0]
  c1y, c1x = corner1
  corner2s = [
    [c1y - sidelen + 1, c1x],
    [c1y, c1x - sidelen + 1],
    [c1y, c1x + sidelen - 1],
    [c1y + sidelen - 1, c1x],
  ].select { |c2y, c2x|
    (c2y - y).abs + (c2x - x).abs == corners.values[1]
  }
  raise "too many corner 2 #{corner2s}" if corner2s.size > 1
  {
    corners.keys[0] => corner1.freeze,
    corners.keys[1] => corner2s[0].freeze,
  }.freeze
end

bench_candidates << def dist_calc_corners(neigh)
  ring = Search.bfs(neigh.select { |k, v| v.size < 4 }.keys, neighbours: neigh, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  centre_id = ring.keys.last
  cands = if neigh.size == 9 && centre_id == 6
    triangulate(
      neigh,
      7,
      {1 => [11, 20], 2 => [10, 22], 3 => [12, 20]}.each_value(&:freeze).freeze,
      (10..12).to_a.product((20..22).to_a).map(&:freeze).freeze,
    )
  else
    triangulate(
      neigh,
      2026,
      cs = corners(neigh, ring, 1, [47, 30]),
      ring(ring[2026], *cs.values.map(&:first).minmax, cs.values.map(&:last).uniq.size == 1 ? cs.values[0][-1] : (raise "need to handle a horizontal line #{cs}")),
    )
  end

  [centre_id, cands]
end

neigh = Hash.new { |h, k| h[k] = [] }
ARGF.each { |line|
  l, rs = line.split(?-)
  l = Integer(l)
  rs.split(?,).each { |r|
    r = Integer(r)
    neigh[l] << r
    neigh[r] << l
  }
}
neigh.each_value { it.uniq!.freeze }.freeze

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 10.times { results[f] = send(f, neigh) } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
