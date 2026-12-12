require_relative 'lib/search'

regions = ARGF.each_line("\n\n", chomp: true).map { |region|
  robots = []
  shelters = []
  walkable = []
  width = nil
  # performance/correctness note:
  #   height = region.each_line.with_index { ... }.size
  # would be incorrect (it's the size of the entire string, not number of lines)
  height = 0
  region.each_line.with_index { |line, y|
    line.chomp!
    width ||= line.size
    raise "inconsistent width #{width} vs #{line.size}" if line.size != width
    height += 1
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

  htoa = ->h {
    Array.new(h.keys.max + 1, &h).freeze
  }

  {
    width: width,
    # deliberately include one column of wall to avoid wrapping
    width_per_robot: width_per_robot = width / robots.size,
    size_per_robot: width_per_robot * (height - 2),
    robots: robots.freeze,
    shelters: shelters.freeze,
    walkable: htoa[walkable],
    dist_from_shelter: htoa[dist_from_shelter],
  }.freeze
}.freeze

puts regions.map { |region|
  dist_from_shelter = region[:dist_from_shelter]
  region[:robots].sum { dist_from_shelter[it] }
}.reduce(1, :*)

puts regions.map { |region|
  nrobots = region[:robots].size
  bits_per_robot = region[:size_per_robot].bit_length
  robot_mask = (1 << bits_per_robot) - 1
  width = region[:width]
  width_per_robot = region[:width_per_robot]

  poses_to_local = ->poses {
    poses.each_with_index.sum { |globalpos, i|
      y, x = globalpos.divmod(width)
      robot_i, localx = x.divmod(width_per_robot)
      raise "unexpectedly converted #{y} #{x} to #{robot_i} instead of #{i}" if robot_i != i
      localpos = (y - 1) * width_per_robot + localx
      localpos << (robot_i * bits_per_robot)
    }
  }

  shelters = poses_to_local[region[:shelters]]

  arr_to_local = ->inarr {
    inarr.each_with_index.with_object(Array.new(nrobots) { Array.new(region[:size_per_robot]) }) { |(v, globalpos), outarr|
      y, x = globalpos.divmod(width)
      robot_i, localx = x.divmod(width_per_robot)
      if robot_i >= nrobots
        # right edge OK
        next if localx == 0 && robot_i == nrobots
        raise "#{globalpos} converted to #{y} #{x}"
      end
      localpos = (y - 1) * width_per_robot + localx
      outarr[robot_i][localpos] = v
    }.map(&:freeze).freeze
  }

  walkable = arr_to_local[region[:walkable]]
  dist_from_shelter = arr_to_local[region[:dist_from_shelter]]

  move_all_robots = ->(robots, dpos) {
    walkable.each_with_index { |w, i|
      shift = i * bits_per_robot
      robot = (robots >> shift) & robot_mask
      next unless robot + dpos >= 0 && w[robot + dpos]
      robots += dpos << shift
    }
    robots
  }

  Search.astar_cost1([poses_to_local[region[:robots]]], ->robots {
    [
      move_all_robots[robots, -width_per_robot],
      move_all_robots[robots, -1],
      move_all_robots[robots, 1],
      move_all_robots[robots, width_per_robot],
    ]
  }, ->robots {
    dist_from_shelter.each_with_index.map { |dist, i|
      dist[(robots >> (i * bits_per_robot)) & robot_mask]
    }.max
  }, ->robots { robots == shelters }, q: MonotonePriorityQueue)[0][0]
}.reduce(1, :*)
