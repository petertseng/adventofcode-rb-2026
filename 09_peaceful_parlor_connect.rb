#require_relative 'lib/union_find'

verbose = ARGV.delete('-v')

U = 1
D = 2
L = 4
R = 8
DIRS = [U, D, L, R].freeze
UNKNOWN = U | D | L | R

OPPOSITE = Array.new(9) {
  case it
  when U; D
  when D; U
  when L; R
  when R; L
  end
}.freeze

BIT_COUNT = Array.new(16) { it.to_s(2).count(?1) }.freeze

def move(pos, dir, width)
  newpos = case dir
  when U; pos - width
  when D; pos + width
  when L; pos % width > 0 ? pos - 1 : nil
  when R; (pos + 1) % width == 0 ? nil : pos + 1
  else raise "bad dir #{dir}"
  end

  newpos&.>=(0) ? newpos : nil
end

TO_BITS = {
  ?| => U | D,
  ?- => L | R,
  ?F => D | R,
  ?7 => D | L,
  ?L => U | R,
  ?J => U | L,
  ?. => UNKNOWN,
  ?# => 0,
}.freeze

FROM_BITS = TO_BITS.invert.freeze

board = ARGF.map { |row|
  row.chomp.each_char.map { |c|
    TO_BITS.fetch(c)
  }
}
raise "inconsistent widths #{board.map(&:size)}" if board.map(&:size).uniq.size != 1
width = board[0].size

board[0].map! { it & ~U }
board.each { |row|
  row[0] &= ~L
  row[-1] &= ~R
}
board[-1].map! { it & ~D }

flat = board.flatten
known = flat.map { BIT_COUNT[it] <= 2 }
known_processed = Array.new(flat.size)
#uf = UnionFind.new(0...flat.size, storage: Array)
# a full DSF with union/find works as well,
# but we do not need to know every point in the set, only the two ends,
# so this simpler way works fine as well, and is slightly faster
# Note that this may have meaningless results for cells without an open end!
other_end = Array.new(flat.size, &:itself)
unknown = known.each_with_index.filter_map { |k, i| [i, true] if !k }.to_h

fill = ->(q, init_knowns = [], forbid_loop: false) {
  changes = false

  fillknown = ->pos {
    raise "no need to call fillknown on known #{pos} #{pos.divmod(width)}" if known_processed[pos]
    unknown.delete(pos)
    known_processed[pos] = true
    me = flat[pos]
    DIRS.each { |dir|
      if me & dir == dir
        # pipe does go in this direction; connect to its neighbour
        raise "pipe #{pos.divmod(width)} had no neigh" unless neigh = move(pos, dir, width)
        #uf.union(pos, neigh)
        # if we've already processed neigh, it's already connected to pos,
        # so other_end[pos] and/or other_end[neigh] may be meaningless!
        next if known_processed[neigh]
        # if we currently have A<->B and C<->D
        # and want to connect B to C,
        # we look up the other end of both (B->A, C->D) and connect them,
        # resulting in A<->D.
        conn1 = other_end[pos]
        conn2 = other_end[neigh]
        other_end[conn1] = conn2
        other_end[conn2] = conn1
        q << neigh if !known[neigh]
      else
        # pipe doesn't go in this direction; eliminate wrong dir from its neighbour
        # e.g. for a J, remove left from the right, up from below
        next unless neigh = move(pos, dir, width)
        next unless old = flat[neigh]
        new = (flat[neigh] &= ~OPPOSITE[dir])
        if new != old && BIT_COUNT[new] == 2
          known[neigh] = true
          fillknown[neigh]
          changes = true
        end
      end
    }
  }

  init_knowns.each(&fillknown)

  while (pos = q.pop)
    next if known[pos]

    ok_neighs = DIRS.select { |dir|
      next unless neigh = move(pos, dir, width)
      known[neigh] && flat[neigh] & OPPOSITE[dir] == OPPOSITE[dir]
    }

    # can't go from 0 to 2 because we only know our set if there's an incoming pipe
    if ok_neighs.size == 1 && forbid_loop
      #badset = uf.find(pos)
      badneigh = other_end[pos]
      ok_neighs.concat(DIRS.select { |dir|
        next unless neigh = move(pos, dir, width)
        !known[neigh] && flat[neigh] && neigh != badneigh
      })
    end

    next if ok_neighs.size != 2

    flat[pos] = ok_neighs.sum
    known[pos] = true
    fillknown[pos]
    changes = true
  end

  changes
}

def time_to_print(flat, width)
  ms = {
    U | D => 2,
    L | R => 3,
    D | R => 5,
    D | L => 7,
    U | R => 11,
    U | L => 13,
  }.freeze

  flat.each_slice(width).with_index.sum { |row, y|
    row.each_with_index.sum { |c, x|
      (ms[c] || 0) * (1 + y + 1000 * x)
    }
  }
end

fill[[], known.each_with_index.filter_map { |k, i| i if k }]
flat.each_slice(width) { |row| puts row.map { FROM_BITS[it] || ?. }.join } if verbose
puts time_to_print(flat, width)

# NB: a pipe being filled in can affect faraway unknown cells. For example:
# .-7   -> F-7
# L..   -> L..
#
# both remaining . need to be processed now
# (cannot connect to each other as it would close a loop)
# even though neither is adjacent to the F.
# TODO: We know each segment's other endpoint; could we avoid looping by just enqueueing that?
changes = true
while changes && !unknown.empty?
  changes = fill[unknown.keys, forbid_loop: true]
end
flat.each_slice(width) { |row| puts row.map { FROM_BITS[it] || ?. }.join } if verbose
puts time_to_print(flat, width)
