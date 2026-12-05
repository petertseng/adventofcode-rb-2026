require_relative 'lib/search'

buttons = ARGF.read.split.map { |button|
  raise "not a button #{button}" unless button.start_with?(?[) && button.end_with?(?])
  button_text = button[1..-2]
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
puts goals.sum { |k, v| v <= 3 ? k : 0 }
puts goals.keys.sum
