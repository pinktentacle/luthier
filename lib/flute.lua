-- luthier: a flute, its tube and its holes
--
-- A fipple flute (a recorder, a whistle): a tube with a window near the top
-- where the breath meets an edge, and finger holes. Each place in the frame
-- is a fingering: the first with every hole closed, each next one opening
-- one more hole from the bottom up. The notes are the air column's
-- resonances for that fingering (lib/bore.lua); blown harder, the jet jumps
-- to the next one, an octave up — never exactly, which is the flute maker's
-- trouble. A hole further up, or wider, raises its note; wax pressed into
-- it lowers it again. Holes drilled too close crack the wall between.
--
-- Pure Lua, no norns.

local Bore = include and include("lib/bore") or require("bore")

local Flute = {}
Flute.__index = Flute

Flute.TUBES = {
  { key = "bamboo", rough = 1.4, wall = 0.003, body = 9, blurb = "the bansuri's: light and breathy" },
  { key = "cane", rough = 1.25, wall = 0.0015, body = 11, blurb = "thin walls, quick to speak" },
  { key = "boxwood", rough = 1.05, wall = 0.005, body = 7, blurb = "turned and oiled: smooth, sweet" },
  { key = "brass", rough = 1.0, wall = 0.0008, body = 13, blurb = "a tin whistle's: bright, thin" },
  { key = "clay", rough = 1.6, wall = 0.004, body = 5, blurb = "fired earth: soft and airy" },
}
Flute.BORES = { 0.014, 0.019, 0.024 }  -- diameters (m)
Flute.L0 = 0.65                         -- a tube as it comes, window to end

function Flute.new(ti, bi)
  local f = setmetatable({ ti = ti, bi = bi, L = Flute.L0, holes = {} }, Flute)
  f.dirty = true
  return f
end

function Flute:radius() return Flute.BORES[self.bi] / 2 end

-- the holes from the bottom up: hole 1 is the lowest
function Flute:sorted()
  local h = {}
  for _, x in ipairs(self.holes) do h[#h + 1] = x end
  table.sort(h, function(p, q) return p.x > q.x end)
  return h
end

-- the tube with fingering k: holes 1 .. k-1 (from the bottom) open
function Flute:tube(k)
  local t = Flute.TUBES[self.ti]
  local a = self:radius()
  local holes = {}
  for i, h in ipairs(self:sorted()) do
    holes[i] = { x = h.x, b = math.max(0.0005, (h.d - (h.wax or 0)) / 2), open = i <= k - 1 }
  end
  return { a = a, L = self.L, t = t.wall, rough = t.rough, window = 1.2 * a + 0.012, holes = holes }
end

-- every fingering's first three resonances (cached)
function Flute:notes(n)
  if not self.dirty and self.cache and self.cache.n == n then return self.cache end
  local res = {}
  for k = 1, n do res[k] = Bore.resonances(self:tube(k), 3) end
  self.cache = { n = n, res = res }
  self.dirty = false
  return self.cache
end

function Flute:pitch(k, n)
  local r = self:notes(n).res[k]
  return r and r[1] and r[1].f or nil
end

-- the octave: the second resonance against twice the first, in cents
function Flute:octave(k, n)
  local r = self:notes(n).res[k]
  if not (r and r[2]) then return nil end
  return 1200 * math.log(r[2].f / (2 * r[1].f)) / math.log(2)
end

-- ---------------------------------------------------------------- tools

local function hole_at(self, x)
  for _, h in ipairs(self.holes) do
    if math.abs(h.x - x) <= h.d / 2 + 0.0005 then return h end
  end
  return nil
end
Flute.hole_at = hole_at

function Flute:saw(x)
  if x >= self.L - 0.001 or x < 0.08 then return false, "the saw is off the tube" end
  for _, h in ipairs(self.holes) do
    if h.x + h.d / 2 > x - 0.004 then return false, "a hole is in the way" end
  end
  local cut = self.L - x
  self.L = x
  self.dirty = true
  return true, cut
end

-- a hole of diameter d at x; on a hole, it widens it (a hole only grows)
function Flute:drill(x, d, max_holes)
  if x < 0.06 or x > self.L - 0.01 then return false, "not there" end
  local h = hole_at(self, x)
  if h then
    if d <= h.d then return false, "a hole only grows" end
    h.d = d
  else
    if #self.holes >= max_holes then return false, string.format("%d holes is enough for %d notes", max_holes, max_holes + 1) end
    if d > Flute.BORES[self.bi] * 0.85 then return false, "wider than the bore allows" end
    h = { x = x, d = d, wax = 0 }
    self.holes[#self.holes + 1] = h
  end
  self.dirty = true
  -- too close to a neighbour: the wall between cracks
  for _, o in ipairs(self.holes) do
    if o ~= h and math.abs(o.x - h.x) < (o.d + h.d) / 2 + 0.0015 then
      self.cracked = true
      return true, "crack"
    end
  end
  return true
end

function Flute:file(x)
  local h = hole_at(self, x)
  if not h then return false, "no hole there" end
  h.d = h.d + 0.0003
  self.dirty = true
  return true, h
end

function Flute:wax(x, add)
  local h = hole_at(self, x)
  if not h then return false, "no hole there" end
  if add then h.wax = math.min(h.d - 0.0015, (h.wax or 0) + 0.0004) else h.wax = 0 end
  self.dirty = true
  return true, h
end

-- ---------------------------------------------------------------- the voice

local function cents(a, b) return 1200 * math.log(a / b) / math.log(2) end

-- fingering k blown at pressure P (0.5 soft .. 2 overblown): the pitch, the
-- first eight harmonics' amplitudes, four resonances for the breath noise,
-- and how breathy
function Flute:voice(k, n, P)
  local r = self:notes(n).res[k]
  if not (r and r[1]) then return nil end
  local reg = (P >= 1.45 and r[2]) and 2 or 1
  local p = r[reg].f * (1 + 0.006 * (P - 1))
  local beta = math.max(0.7, math.min(1.8, 1.7 - 0.6 * (P - 0.6)))
  local loud = (P / 1.2) ^ 0.7
  local amps = {}
  for h = 1, 8 do
    local fh = h * p
    local sup = 0
    for _, x in ipairs(r) do
      local c = cents(fh, x.f)
      sup = math.max(sup, 1 / (1 + (c / 35) ^ 2))
    end
    amps[h] = (fh < 14000) and (loud * h ^ -beta * (0.25 + 0.75 * sup)) or 0
  end
  local res = {}
  for i = 1, 4 do res[i] = r[i] and r[i].f or (i * r[1].f) end
  local t = Flute.TUBES[self.ti]
  local noise = 0.06 * t.rough * (0.7 + 0.5 * P) * (reg == 2 and 1.3 or 1)
  return p, amps, res, noise, reg
end

-- the apprentice: cut the tube so that, every hole closed, it sounds f
-- (a little long, if he must err); false if it is already too short
function Flute:cut_for(f_hz)
  local p = Bore.first(self:tube(1))
  if not p or p >= f_hz then return false end
  local lo, hi = 0.1, self.L
  for _ = 1, 24 do
    self.L = (lo + hi) / 2
    self.dirty = true
    local q = Bore.first(self:tube(1))
    if not q then break end
    if q > f_hz then lo = self.L else hi = self.L end
  end
  self.L = hi
  self.dirty = true
  return true
end

-- ---------------------------------------------------------------- the maker

-- a flute made for these notes: its length for the first, then each hole
-- placed, from the bottom up, where it gives its note
function Flute.design(ti, bi, notes_hz)
  local f = Flute.new(ti, bi)
  local n = #notes_hz
  local d = Flute.BORES[bi] * 0.5
  -- twice: the second time with every hole in place, since a closed hole
  -- above flattens the notes below it a little
  for pass = 1, 2 do
    -- the length: the first note, every hole closed
    local lo, hi = 0.1, Flute.L0
    for _ = 1, 26 do
      f.L = (lo + hi) / 2
      f.dirty = true
      local p = Bore.first(f:tube(1))
      if not p then break end
      if p > notes_hz[1] then lo = f.L else hi = f.L end
    end
    -- each hole, the next one up
    local top = f.L - 0.02
    for k = 2, n do
      local hole = f:sorted()[k - 1]
      local lo2, hi2 = 0.07, top - d - 0.002
      if hi2 <= lo2 then break end
      if not hole then
        hole = { x = hi2, d = d, wax = 0 }
        f.holes[#f.holes + 1] = hole
      end
      for _ = 1, 24 do
        hole.x = (lo2 + hi2) / 2
        f.dirty = true
        local p = Bore.first(f:tube(k))
        if not p then break end
        -- higher up, higher note
        if p < notes_hz[k] then hi2 = hole.x else lo2 = hole.x end
      end
      top = hole.x
    end
  end
  f.dirty = true
  return f
end

-- ---------------------------------------------------------------- keeping it

function Flute:dump()
  local h = {}
  for i, x in ipairs(self.holes) do h[i] = { x = x.x, d = x.d, wax = x.wax or 0 } end
  return { ti = self.ti, bi = self.bi, L = self.L, holes = h, cracked = self.cracked }
end

function Flute.load(d)
  if not (d and Flute.TUBES[d.ti] and Flute.BORES[d.bi]) then return nil end
  local f = Flute.new(d.ti, d.bi)
  f.L = d.L or Flute.L0
  for _, h in ipairs(d.holes or {}) do f.holes[#f.holes + 1] = { x = h.x, d = h.d, wax = h.wax or 0 } end
  f.cracked = d.cracked
  return f
end

return Flute
