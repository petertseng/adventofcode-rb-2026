require 'benchmark'

# Assumes without checking that input intervals are sorted by start time.
def merge(intervals, merge_adjacent: true)
  prev_min = intervals[0].begin
  prev_max = intervals[0].end
  (intervals.each_with_object([]) { |r, merged|
    if r.begin > prev_max + (merge_adjacent ? 1 : 0)
      merged << (prev_min..prev_max)
      prev_min = r.begin
      prev_max = r.end
    else
      prev_max = [prev_max, r.end].max
    end
  } << (prev_min..prev_max)).freeze
end

bench_candidates = []

def rintersect(r1, r2)
  [r1.begin, r2.begin].compact.max .. [r1.end, r2.end].compact.min
end

bench_candidates << def rev_general(prog)
  prog.reverse_each.reduce([2026..2026]) { |ranges, (op, n, condcmp, condn)|
    new_ranges = case op
    when :+
      ranges.map { |r|
        r.begin - n .. r.end - n
      }
    when :-
      ranges.map { |r|
        n - r.end .. n - r.begin
      }
    else raise "bad op #{op}"
    end

    case condcmp
    when :<
      new_ranges = new_ranges.map { |r|
        rintersect(r, ..condn - 1)
      } + ranges.map { |r| rintersect(r, condn..) }
    when :>
      new_ranges = new_ranges.map { |r|
        rintersect(r, condn + 1..)
      } + ranges.map { |r| rintersect(r, ..condn) }
    when nil; # OK
    else raise "bad cmp #{condcmp}"
    end

    condcmp ? merge(new_ranges.reject { it.size == 0 }.sort_by(&:begin)) : new_ranges.freeze
  }.sum(&:size)
end

def elim_gte(r, n)
  if r.begin >= n
    nil
  elsif r.end < n
    r
  else
    r.begin..n - 1
  end
end

def elim_lte(r, n)
  if r.end <= n
    nil
  elsif r.begin > n
    r
  else
    n + 1..r.end
  end
end

bench_candidates << def rev_specific(prog)
  prog.reverse_each.reduce([2026..2026]) { |ranges, (op, n, condcmp, condn)|
    new_ranges = case op
    when :+
      ranges.map { |r|
        r.begin - n .. r.end - n
      }
    when :-
      ranges.map { |r|
        n - r.end .. n - r.begin
      }
    else raise "bad op #{op}"
    end

    case condcmp
    when :<
      new_ranges = new_ranges.filter_map { |r|
        elim_gte(r, condn)
      } + ranges.filter_map { |r| elim_lte(r, condn - 1) }
    when :>
      new_ranges = new_ranges.filter_map { |r|
        elim_lte(r, condn)
      } + ranges.filter_map { |r| elim_gte(r, condn + 1) }
    when nil; # OK
    else raise "bad cmp #{condcmp}"
    end

    condcmp ? merge(new_ranges.sort_by(&:begin)) : new_ranges.freeze
  }.sum(&:size)
end

bench_candidates << def fwd(prog)
  prog.reduce({nil..nil => 1}) { |acc, (op, n, condcmp, condn)|
    affected = Hash.new(0)
    unaffected = Hash.new(0)
    case condcmp
    when :<
      acc.each { |k, v|
        if k.end &.< condn
          affected[k] += v
        elsif k.begin &.>= condn
          unaffected[k] += v
        else
          affected[k.begin..condn - 1] += v
          unaffected[condn..k.end] += v
        end
      }
    when :>
      acc.each { |k, v|
        if k.begin &.> condn
          affected[k] += v
        elsif k.end &.<= condn
          unaffected[k] += v
        else
          affected[condn + 1..k.end] += v
          unaffected[k.begin..condn] += v
        end
      }
    when nil; affected = acc
    else raise "bad cmp #{condcmp}"
    end

    case op
    when :+
      affected.transform_keys! { |r| r.begin&.+(n) .. r.end&.+(n) }
    when :-
      affected.transform_keys! { |r| (r.end && n - r.end) .. (r.begin && n - r.begin) }
    else raise "bad op #{op}"
    end

    affected.merge(unaffected) { |k, v1, v2| v1 + v2 }
  }.sum { |k, v| k.cover?(2026) ? v : 0 }
end

prog = ARGF.map { |line|
  words = line.split

  op, n = case words[0, 5]
  in ['acc', ?=, 'acc', ?+, nn]; [:+, Integer(nn)].freeze
  in ['acc', ?=, nn, ?-, 'acc']; [:-, Integer(nn)].freeze
  else raise "bad op #{line}"
  end

  condcmp, condn = case words[5..]
  in []; []
  in ['if', 'acc', ?<, nn]; [:<, Integer(nn)]
  in ['if', 'acc', ?>, nn]; [:>, Integer(nn)]
  else raise "bad cmp #{line}"
  end

  [op, n, condcmp, condn].freeze
}.freeze

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 5.times { results[f] = send(f, prog) } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
