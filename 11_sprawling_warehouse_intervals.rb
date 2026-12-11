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

puts prog.reduce(2026) { |acc, (op, n, condcmp, condn)|
  next acc if condcmp && !acc.public_send(condcmp, condn)
  n.public_send(op, acc)
}

puts prog.reduce({nil..nil => 1}) { |acc, (op, n, condcmp, condn)|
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
