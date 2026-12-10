require_relative 'lib/search'

regions = ARGF.each_line("\n\n", chomp: true).map { |region|
  robots = []
  shelters = []
  walkable = []
  width = nil
  region.each_line.with_index { |line, y|
    line.chomp!
    width ||= line.size
    raise "inconsistent width #{width} vs #{line.size}" if line.size != width
    line.each_char.with_index { |c, x|
      case c
      when ?@; robots << y * width + x
      when ?S; shelters << y * width + x
      when ?.; walkable << y * width + x
      when ?#; # OK
      else raise "bad #{c} at #{y} #{x}"
      end
    }
  }
  walkable.concat(shelters)
  walkable.concat(robots)
  walkable = walkable.to_h { [it, true] }.freeze

  dist_from_shelter = Search.bfs(shelters, neighbours: ->pos {
    [pos - width, pos - 1, pos + 1, pos + width].select(&walkable)
  }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]

  {
    width: width,
    robots: robots.freeze,
    shelters: shelters.freeze,
    walkable: walkable.freeze,
    dist_from_shelter: Array.new(dist_from_shelter.keys.max + 1) { dist_from_shelter[it] }.freeze,
  }.freeze
}.freeze

puts regions.map { |region|
  dist_from_shelter = region[:dist_from_shelter]
  region[:robots].sum { dist_from_shelter[it] }
}.reduce(1, :*)

puts regions.map { |region|
  dist_from_shelter = region[:dist_from_shelter]
  shelters = region[:shelters]
  walkable = region[:walkable]
  width = region[:width]

  move_all_robots = ->(robots, dpos) {
    robots.map { |robo|
      npos = robo + dpos
      walkable[npos] ? npos : robo
    }.freeze
  }

  Search.astar_cost1([region[:robots]], ->robots {
    [
      move_all_robots[robots, -width],
      move_all_robots[robots, -1],
      move_all_robots[robots, 1],
      move_all_robots[robots, width],
    ]
  }, ->robots {
    robots.map { dist_from_shelter[it] }.max
  }, ->robots { robots == shelters })[0]
}.reduce(1, :*)
