require 'benchmark'

# the smallest non-negative k for which k * (k + 1) / 2 >= n
def tri(n)
  k = ((Math.sqrt(8 * n + 1) - 1) / 2).ceil
  k += 1 until k * (k + 1) / 2 >= n
  k -= 1 while k * (k - 1) / 2 >= n && k > 0
  k
end

class NoCachePassword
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

class CachePassword
  def initialize(seed)
    @seed = seed.strip.freeze
    @cache = {}
  end

  def [](i, len = 1)
    raise "bad len #{len}" if len < 0
    return len.times.map { self[i + it] }.join if len > 1

    raise "bad idx #{i}" if i < 0

    return @seed[i] if @seed[i]

    @cache[i] ||= begin
      from_seed_end = i - @seed.size + 1
      triangle = tri(from_seed_end)
      triangle_end = triangle * (triangle + 1) / 2
      from_triangle_end = triangle_end - from_seed_end
      self[triangle - 1 + from_triangle_end]
    end
  end
end

bench_candidates = [NoCachePassword, CachePassword]

params = ARGF.to_h { |line|
  k, v = line.chomp.split(': ')
  [k, v.each_char.all?(?0..?9) ? Integer(v) : v.freeze]
}

seed = params.fetch('Seed')
start = params.fetch('Password start') - 1 + 100000000000000
len = params.fetch('Password length')

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 10.times { results[f] = f.new(seed)[start, len] } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
