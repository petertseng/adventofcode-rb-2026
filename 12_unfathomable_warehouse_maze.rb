require_relative 'lib/search'

verbose = ARGV.delete('-v')

U = 1
D = 2
L = 4
R = 8
DIRNAME = {
  1 => :U,
  2 => :D,
  4 => :L,
  8 => :R,
}.freeze

OPPDIR = {
  U => D,
  D => U,
  L => R,
  R => L,
}.freeze

WALK = {
  ?# => false,
  ?. => true,
}.freeze

sz = nil

rooms = ARGF.each_line("\n\n\n", chomp: true).to_h { |section|
  rm, recur, mund = section.split("\n\n")
  sizes = [recur.lines.size, *recur.lines.map { it.chomp.size }, mund.lines.size, *mund.lines.map { it.chomp.size }]
  sz ||= sizes.first
  raise "bad sizes #{sizes}" if sizes.uniq != [sz]

  mundflat = mund.lines.map(&:chomp).join.freeze
  mund.each_line.with_index { |row, y|
    top_bottom = y == 0 || y == sz - 1
    row.chomp.each_char.with_index { |c, x|
      left_right = x == 0 || x == sz - 1
      next unless WALK.fetch(c)
      raise "walkable on top/bottom non-middle #{y} #{x}" if top_bottom && x != sz / 2
      raise "walkable on left/right non-middle #{y} #{x}" if left_right && y != sz / 2
    }
  }

  [rm.split(?")[1], {
    recur: recur.lines.map(&:chomp).join.freeze,
    mund: Array.new(sz * sz) { |i| WALK.fetch(mundflat[i]) }.freeze,
    dists: [],
    recpath: {},
  }.freeze]
}

mid = sz / 2

DIRMID = {
  U => [0, mid],
  D => [sz - 1, mid],
  L => [mid, 0],
  R => [mid, sz - 1],
}.transform_values { |y, x| y * sz + x }.freeze
MIDDIR = DIRMID.invert.freeze

EDGE = {
  U => (0...sz).to_a.freeze,
  D => (0...sz).map { |x| (sz - 1) * sz + x }.freeze,
  L => (0...sz).map { |y| y * sz }.freeze,
  R => (0...sz).map { |y| y * sz + sz - 1 }.freeze,
}.freeze

DPOS = {
  U => -sz,
  D => sz,
  L => -1,
  R => 1,
}.freeze

def dist(sz, rooms, roomname, i)
  room = rooms.fetch(roomname)
  room[:dists][i] ||= begin
    if i == 0
      DIRMID.each_with_index.flat_map { |(dir0, pos0), j|
        goals = DIRMID.values[j + 1..].to_h { [it, true] }.freeze
        Search.bfs([pos0], neighbours: ->pos {
          mundwalk = room[:mund]
          [
            (pos - sz if pos >= sz && mundwalk[pos - sz]),
            (pos - 1 if mundwalk[pos - 1]),
            (pos + 1 if mundwalk[pos + 1]),
            (pos + sz if mundwalk[pos + sz]),
          ].compact
        }, goal: goals, num_goals: 3)[:goals].map { |goalpos, dist|
          [dir0 | MIDDIR.fetch(goalpos), dist]
        }
      }.to_h.freeze
    else
      room[:recpath].transform_values { |path|
        path.each_cons(2).sum { |posdir1, posdir2|
          pos1 = posdir1 >> 4
          dir1 = posdir1 & 0xf
          pos2 = posdir2 >> 4
          dir2 = posdir2 & 0xf
          dist_below = dist(sz, rooms, room[:recur][pos1], i - 1)
          pos1 == pos2 ? dist_below[dir1 | dir2] : dist_below[dir1 | OPPDIR[dir2]] + 1
        }
      }.freeze
    end
  end
end

def compress(dir, pos)
  pos << 4 | dir
end

rooms.each { |roomname, room|
  EDGE.each_with_index { |(dirin, poses), i|
    goals = EDGE.to_a[i + 1..].flat_map { |dirout, posesout|
      posesout.map { |pos| compress(dirout, pos) }
    }.to_h { [it, true] }.freeze
    goaldirs = EDGE.to_a[i + 1..].map(&:freeze).freeze
    Search.astar(poses.map { |pos| compress(dirin, pos) }, ->posdir {
      pos = posdir >> 4
      dir = posdir & 0xf
      myroom = room[:recur][pos]
      outs = dist(sz, rooms, myroom, 0)
      outs.filter_map { |dirpair, dist|
        next if dirpair & dir == 0
        otherdir = dirpair & ~dir
        next if otherdir == L && pos % sz == 0
        next if otherdir == R && pos % sz == sz - 1
        next if otherdir == U && pos / sz == 0
        next if otherdir == D && pos / sz == sz - 1
        [compress(OPPDIR[otherdir], pos + DPOS[otherdir]), dist + 1]
      } + goaldirs.filter_map { |goaldir, edge|
        next unless edge.include?(posdir >> 4)
        next unless dist = outs[posdir & 0xf | goaldir]
        [posdir & ~0xf | goaldir, dist]
      }
    }, ->_ { 0 }, goals, num_goals: Float::INFINITY, verbose: true).each { |_dist, path|
      # the actual distance value is irrelevant;
      # we only care that they come in order.

      dirout = path[-1] & 0xf
      dirs = dirin | dirout

      # OK to have a longer path, as long as the shortest path for each direction pair starts/ends at midpoints
      next if room[:recpath][dirs]

      raise "#{roomname} path from #{DIRNAME[dirin]} -> #{DIRNAME[dirout]} didn't start at middle of #{DIRNAME[dirin]}" if path[0] >> 4 != DIRMID[dirin]
      raise "#{roomname} path from #{DIRNAME[dirin]} -> #{DIRNAME[dirout]} didn't end at middle of #{DIRNAME[dirout]}" if path[-1] >> 4 != DIRMID[dirout]

      room[:recpath][dirs] = path.freeze

      puts "#{roomname} from #{DIRNAME[dirin]} -> #{DIRNAME[path[-1] & 0xf]} #{path.map { |posdir| [(posdir >> 4).divmod(sz) << room[:recur][posdir >> 4], DIRNAME[posdir & 0xf]] }}" if verbose
    }
  }
  mund_paths = dist(sz, rooms, roomname, 0).keys.freeze
  rec_paths = room[:recpath].keys.freeze
  extra_rec_paths = rec_paths - mund_paths
  # if there are any extra paths, we would need to account for them potentially shortening a path.
  raise "#{roomname} has extra paths on the rec level: #{extra_rec_paths}" if extra_rec_paths.any?
  missing_rec_paths = mund_paths - rec_paths
  # if there are any missing paths, we should check whether they're used anywhere.
  # if they are, we can't use them on higher levels and need to account for that.
  # TODO: automatically check. this one case was manually checked.
  raise "#{roomname} has missing paths on the rec level: #{missing_rec_paths}" if missing_rec_paths.any? && !(sz == 5 && roomname == ?T)
  room[:recpath].freeze
}

puts dist(sz, rooms, ?T, 9)[L | R]
