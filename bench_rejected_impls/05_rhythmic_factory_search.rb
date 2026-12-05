require 'benchmark'
require_relative '../lib/search'

bench_candidates = []

bench_candidates << def as_int_locals(button_texts)
  buttons = button_texts.map { |button_text|
    if button_text.start_with?(?*)
      x = Integer(button_text[1..])
      ->v { v * x }
    elsif button_text.start_with?(?/)
      x = Integer(button_text[1..])
      ->v { v / x }
    elsif button_text.include?('->')
      a, b = button_text.split('->').map(&:freeze)
      ->v { Integer(v.to_s.gsub(a, b)) }
    elsif button_text == 'oct'
      ->v { Integer(v.to_s(8)) }
    elsif button_text == 'bksp'
      ->v { v / 10 }
    else
      x = Integer(button_text)
      ->v { v * 10 + x }
    end
  }.freeze

  goals = Search.bfs([0], neighbours: ->v { buttons.map { it[v] }.select { it <= 9999 } }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  [goals.sum { |k, v| v <= 3 ? k : 0 }, goals.keys.sum]
end

bench_candidates << def as_int_locals_octdigits(button_texts)
  buttons = button_texts.map { |button_text|
    if button_text.start_with?(?*)
      x = Integer(button_text[1..])
      ->v { v * x }
    elsif button_text.start_with?(?/)
      x = Integer(button_text[1..])
      ->v { v / x }
    elsif button_text.include?('->')
      a, b = button_text.split('->').map(&:freeze)
      ->v { Integer(v.to_s.gsub(a, b)) }
    elsif button_text == 'oct'
      ->v { v.digits(8).each_with_index.sum { |c, i| c * 10 ** i } }
    elsif button_text == 'bksp'
      ->v { v / 10 }
    else
      x = Integer(button_text)
      ->v { v * 10 + x }
    end
  }.freeze

  goals = Search.bfs([0], neighbours: ->v { buttons.map { it[v] }.select { it <= 9999 } }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  [goals.sum { |k, v| v <= 3 ? k : 0 }, goals.keys.sum]
end

bench_candidates << def as_int_reparse(button_texts)
  buttons = button_texts.map { |button_text|
    if button_text.start_with?(?*)
      ->v { v * Integer(button_text[1..]) }
    elsif button_text.start_with?(?/)
      ->v { v / Integer(button_text[1..]) }
    elsif button_text.include?('->')
      ->v { Integer(v.to_s.gsub(*button_text.split('->'))) }
    elsif button_text == 'oct'
      ->v { Integer(v.to_s(8)) }
    elsif button_text == 'bksp'
      ->v { v / 10 }
    else
      ->v { v * 10 + Integer(button_text) }
    end
  }.freeze

  goals = Search.bfs([0], neighbours: ->v { buttons.map { it[v] }.select { it <= 9999 } }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  [goals.sum { |k, v| v <= 3 ? k : 0 }, goals.keys.sum]
end

bench_candidates << def as_int_syms(button_texts)
  buttons = button_texts.map { |button_text|
    if button_text.start_with?(?*)
      [:mult, Integer(button_text[1..])].freeze
    elsif button_text.start_with?(?/)
      [:div, Integer(button_text[1..])].freeze
    elsif button_text.include?('->')
      [:sub, *button_text.split('->').map(&:freeze)].freeze
    elsif button_text == 'oct'
      [:oct]
    elsif button_text == 'bksp'
      [:div, 10]
    else
      [:<<, Integer(button_text)]
    end
  }.freeze

  goals = Search.bfs([0], neighbours: ->v { buttons.map { |button|
    case button
    in [:mult, x]; v * x
    in [:div, x]; v / x
    in [:sub, a, b]; Integer(v.to_s.gsub(a, b))
    in [:oct]; Integer(v.to_s(8))
    in [:<<, x]; v * 10 + x
    else raise "bad #{button}"
    end
  }.select { it <= 9999 } }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  [goals.sum { |k, v| v <= 3 ? k : 0 }, goals.keys.sum]
end

bench_candidates << def as_str(button_texts)
  buttons = button_texts.map { |button_text|
    if button_text.start_with?(?*)
      x = Integer(button_text[1..])
      ->v { (Integer(v) * x).to_s }
    elsif button_text.start_with?(?/)
      x = Integer(button_text[1..])
      ->v { (Integer(v) / x).to_s }
    elsif button_text.include?('->')
      a, b = button_text.split('->').map(&:freeze)
      ->v { v.gsub(a, b) }
    elsif button_text == 'oct'
      ->v { Integer(v).to_s(8) }
    elsif button_text == 'bksp'
      ->v { v.size == 1 ? ?0 : v[..-2] }
    else
      ->v { v == ?0 ? button_text : v + button_text }
    end
  }.freeze

  goals = Search.bfs([?0], neighbours: ->v { buttons.map { it[v] }.select { it.size <= 4 } }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]
  [goals.sum { |k, v| v <= 3 ? Integer(k) : 0 }, goals.keys.sum(&method(:Integer))]
end

buttons = ARGF.read.split.map { |button|
  raise "not a button #{button}" unless button.start_with?(?[) && button.end_with?(?])
  button[1..-2].freeze
}.freeze

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 10.times { results[f] = send(f, buttons) } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
