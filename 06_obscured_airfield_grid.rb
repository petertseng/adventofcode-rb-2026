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

puts centre_id = id[sidelen / 2][sidelen / 2]

using(Module.new { refine(Array) {
  def vminus(v2)
    [self[0] - v2[0], self[1] - v2[1]].freeze
  end
  def vmult(v2)
    [self[0] * v2[0], self[1] * v2[1]].freeze
  end
}})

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
puts (sample ? [11, 20] : [47, 30]).vminus(v1g).join(?,)
