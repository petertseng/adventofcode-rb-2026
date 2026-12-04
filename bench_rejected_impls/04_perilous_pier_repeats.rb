require 'benchmark'

bench_candidates = []

bench_candidates << def stride_idx_seq(ords, _, len)
  len.times.all? { |n|
    req = nil
    ords[(n..) % len].none? { |c|
      c && (req ||= c) != c
    }
  }
end

bench_candidates << def stride_idx_int(ords, _, len)
  len.times.all? { |n|
    req = nil
    ((n...ords.size) % len).none? { |i|
      (c = ords[i]) && (req ||= c) != c
    }
  }
end

bench_candidates << def sparse(_, non_qs, len)
  req = Array.new(len)
  non_qs.none? { |i, c| (req[i % len] ||= c) != c }
end

bench_candidates << def sparse_share(_, non_qs, len)
  @sparse_share_req.fill(nil, 0, len)
  non_qs.none? { |i, c| (@sparse_share_req[i % len] ||= c) != c }
end

s = ARGF.map(&:chomp).join.freeze
ords = s.each_char.with_index.map { |c| c == ?? ? nil : c.ord }.freeze
non_qs = s.each_char.with_index.filter_map { |c, i| [i, c.ord].freeze if c != ?? }.freeze

@sparse_share_req = Array.new(s.size)

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 10.times {
      m = method(f)
      results[f] = (1...s.size).find { m[ords, non_qs, it] } || s.size
    }}
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end

