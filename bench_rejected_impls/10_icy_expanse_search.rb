require 'benchmark'

require_relative '../lib/search'
require_relative '../lib/priority_queue'

bench_candidates = []

bench_candidates << def normal(regs)
  regions = regs.map { |region|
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
    walkable = walkable.to_h { [it, true].freeze }.freeze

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

  a1 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    region[:robots].sum { dist_from_shelter[it] }
  }.reduce(1, :*)

  a2 = regions.map { |region|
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

    Search.astar([region[:robots]], ->robots {
      [
        [move_all_robots[robots, -width], 1],
        [move_all_robots[robots, -1], 1],
        [move_all_robots[robots, 1], 1],
        [move_all_robots[robots, width], 1],
      ]
    }, ->robots {
      robots.map { dist_from_shelter[it] }.max
    }, ->robots { robots == shelters })[0]
  }.reduce(1, :*)

  [a1, a2]
end

bench_candidates << def cost1(regs)
  regions = regs.map { |region|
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
    walkable = walkable.to_h { [it, true].freeze }.freeze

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

  a1 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    region[:robots].sum { dist_from_shelter[it] }
  }.reduce(1, :*)

  a2 = regions.map { |region|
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

  [a1, a2]
end

bench_candidates << def specialised(regs)
  regions = regs.map { |region|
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
    walkable = walkable.to_h { [it, true].freeze }.freeze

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

  a1 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    region[:robots].sum { dist_from_shelter[it] }
  }.reduce(1, :*)

  a2 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    shelters = region[:shelters]
    walkable = region[:walkable]
    width = region[:width]

    astar_specialised([region[:robots]], width, walkable, ->robots {
      robots.map { dist_from_shelter[it] }.max
    }, ->robots { robots == shelters })
  }.reduce(1, :*)

  [a1, a2]
end

def astar_specialised(starts, width, walkable, heuristic, goal, verbose: false, multipath: false)
  g_score = Hash.new(1.0 / 0.0)
  starts.each { |start| g_score[start] = 0 }

  closed = {}
  open = MonotonePriorityQueue.new
  starts.each { |start| open[start] = heuristic[start] }
  prev = {}

  dposes = [-width, -1, 1, width].freeze
  move_all_robots = ->(robots, dpos) {
    robots.map { |robo|
      npos = robo + dpos
      walkable[npos] ? npos : robo
    }.freeze
  }

  while (current = open.pop)
    next if closed[current] # safe if heuristic is monotone
    closed[current] = true

    return g_score[current] if goal[current]

    dposes.each { |dpos|
      neighbour = move_all_robots[current, dpos]
      cost = 1
      next if closed[neighbour]
      tentative_g_score = g_score[current] + cost
      next if tentative_g_score > g_score[neighbour]

      if verbose
        if !multipath || tentative_g_score < g_score[neighbour]
          prev[neighbour] = [current]
        else
          prev[neighbour] << current
        end
      end
      next if tentative_g_score == g_score[neighbour]

      g_score[neighbour] = tentative_g_score
      open[neighbour] = tentative_g_score + heuristic[neighbour]
    }
  end

  nil
end


regions = ARGF.each_line("\n\n", chomp: true).map(&:freeze).freeze

# Yields the index (not the value) of each bit that is set in x.
def bits(x)
  s = x.to_s(2).reverse
  s.each_char.with_index.filter_map { |c, i| i if c == ?1 }
end

# Too slow on large inputs
bench_candidates << def bitfield(regs)
  regions = regs.map { |region|
    robots = 0
    shelters = 0
    walkable = 0
    width = nil
    region.each_line.with_index { |line, y|
      line.chomp!
      width ||= line.size
      raise "inconsistent width #{width} vs #{line.size}" if line.size != width
      line.each_char.with_index { |c, x|
        case c
        when ?@; robots |= 1
        when ?S; shelters |= 1
        when ?.; walkable |= 1
        when ?#; # OK
        else raise "bad #{c} at #{y} #{x}"
        end
        robots <<= 1
        shelters <<= 1
        walkable <<= 1
      }
    }
    walkable |= shelters
    walkable |= robots

    dist_from_shelter = Search.bfs(bits(shelters), neighbours: ->pos {
      [pos - width, pos - 1, pos + 1, pos + width].select { walkable[it] != 0 }
    }, goal: ->_ { true }, num_goals: Float::INFINITY)[:goals]

    {
      width: width,
      robots: robots.freeze,
      shelters: shelters.freeze,
      walkable: walkable.freeze,
      dist_from_shelter: Array.new(dist_from_shelter.keys.max + 1) { dist_from_shelter[it] }.freeze,
    }.freeze
  }.freeze

  a1 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    bits(region[:robots]).sum { dist_from_shelter[it] }
  }.reduce(1, :*)

  a2 = regions.map { |region|
    dist_from_shelter = region[:dist_from_shelter]
    shelters = region[:shelters]
    walkable = region[:walkable]
    width = region[:width]

    move_all_robots = ->(robots, dpos) {
      new_positions = robots << dpos
      can_move = new_positions & walkable
      cant_move = robots & ~(can_move >> dpos)
      can_move | cant_move
    }

    Search.astar([region[:robots]], ->robots {
      [
        [move_all_robots[robots, -width], 1],
        [move_all_robots[robots, -1], 1],
        [move_all_robots[robots, 1], 1],
        [move_all_robots[robots, width], 1],
      ]
    }, ->robots {
      bits(robots).map { dist_from_shelter[it] }.max
    }, ->robots { robots == shelters })[0]
  }.reduce(1, :*)

  [a1, a2]
end if regions.size <= 3

results = {}

Benchmark.bmbm { |bm|
  bench_candidates.each { |f|
    bm.report(f) { 1.times { results[f] = send(f, regions) } }
  }
}

# Obviously the benchmark would be useless if they got different answers.
if results.values.uniq.size != 1
  results.each { |k, v| puts "#{k} #{v}" }
  raise 'differing answers'
end
