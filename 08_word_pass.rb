# the smallest non-negative k for which k * (k + 1) / 2 >= n
def tri(n)
  k = ((Math.sqrt(8 * n + 1) - 1) / 2).ceil
  k += 1 until k * (k + 1) / 2 >= n
  k -= 1 while k * (k - 1) / 2 >= n && k > 0
  k
end

class Password
  def initialize(seed)
    @seed = seed.strip.freeze
  end

  def [](i, len = 1)
    raise "bad len #{len}" if len < 0
    return len.times.map { self[i + it] }.join if len > 1

    raise "bad idx #{i}" if i < 0

    return @seed[i] if @seed[i]

    from_seed_end = i - @seed.size + 1
    triangle = tri(from_seed_end)
    triangle_end = triangle * (triangle + 1) / 2
    from_triangle_end = triangle_end - from_seed_end
    self[triangle - 1 + from_triangle_end]
  end
end

params = ARGF.to_h { |line|
  k, v = line.chomp.split(': ')
  [k, v.each_char.all?(?0..?9) ? Integer(v) : v.freeze]
}

pw = Password.new(params.fetch('Seed'))
start = params.fetch('Password start') - 1
len = params.fetch('Password length')

puts pw[start, len]
puts pw[start + 100000000000000, len]
