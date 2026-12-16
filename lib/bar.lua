-- luthier: a bar, from the plank to the instrument
--
-- A bar is a blank of some material, its thickness kept as a profile of
-- S samples along its ORIGINAL length (1 = the blank's thickness), and the
-- part of it still there, x0 .. x1 metres from the blank's left end. The
-- tools change that and nothing else: the saw moves an end, the plane
-- thins it all, the gouge hollows the underside, the drill makes the holes
-- it will hang by. What it sounds like is worked out from that, every time:
-- its modes (lib/beam.lua), how long each rings (the material's loss, the
-- cords it hangs on, the resonator under it) and how strongly a strike at
-- a given place excites each.
--
-- Pure Lua, no norns.

local Beam = include and include("lib/beam") or require("beam")

local Bar = {}
Bar.__index = Bar

local S = 200        -- profile samples along the blank
local N = 24         -- beam elements over what is left of it
local MODES = 6
local CRACK = 0.15   -- thinner than this, anywhere, and it splits
local TUBE_R = 0.025 -- resonator tubes' radius (m)
local AIR = 343      -- speed of sound (m/s)
local TAU = 2 * math.pi

Bar.S, Bar.N, Bar.CRACK, Bar.MODES = S, N, CRACK, MODES

-- a small generator of our own, so a plank's seed always makes that plank
local function rng(seed)
  local x = (seed * 2654435761) % 2147483647
  if x == 0 then x = 1 end
  return function()
    x = (x * 48271) % 2147483647
    return x / 2147483647
  end
end

-- The blank of material `mi`, length `size` (1..3), from `seed`: no two
-- planks alike. Seed 0 is a perfect one: nominal figures, no knot.
function Bar.blank(mats, mi, size, seed)
  local m = mats[mi]
  local b = setmetatable({ mats = mats, mi = mi, m = m, size = size, seed = seed or 0 }, Bar)
  b.L0 = m.sizes[size]
  b.h0 = m.h
  b.x0, b.x1 = 0, b.L0
  b.t, b.s = {}, {}
  for k = 1, S do b.t[k] = 1 b.s[k] = 1 end
  b.Emul, b.rmul = 1, 1
  b.grain = { 0.23, 0.41, 0.58, 0.74, 0.87 }
  b.holes = {}
  b.res = { kind = "none", len = 0.2, vol = 2 }
  if b.seed ~= 0 then
    local r = rng(b.seed)
    b.Emul = 0.93 + r() * 0.14
    b.rmul = 0.97 + r() * 0.06
    for i = 1, #b.grain do b.grain[i] = math.min(0.95, math.max(0.08, b.grain[i] + (r() - 0.5) * 0.12)) end
    if (m.look == "wood" or m.look == "bamboo") and r() < 0.35 then
      -- a knot: a softer, lossier patch
      b.knot = 0.15 + r() * 0.7
      for k = 1, S do
        local u = ((k - 0.5) / S - b.knot) / 0.035
        if math.abs(u) < 1 then b.s[k] = 1 - 0.3 * 0.5 * (1 + math.cos(math.pi * u)) end
      end
    end
  end
  b.dirty = true
  return b
end

function Bar:len() return self.x1 - self.x0 end

-- the profile sample under x (metres from the blank's left end)
local function sample(b, x)
  return math.max(1, math.min(S, math.floor(x / b.L0 * S) + 1))
end

-- relative thickness at x
function Bar:thick(x) return self.t[sample(self, x)] end

-- the thinnest it is anywhere on what is left
function Bar:thinnest()
  local lo = 1
  for k = sample(self, self.x0 + 1e-6), sample(self, self.x1 - 1e-6) do
    if self.t[k] < lo then lo = self.t[k] end
  end
  return lo
end

-- ---------------------------------------------------------------- tools

-- The saw at x: the shorter side falls. Returns the length cut off.
function Bar:saw(x)
  if x <= self.x0 + 0.002 or x >= self.x1 - 0.002 then return 0 end
  local cut
  if x - self.x0 < self.x1 - x then
    cut = x - self.x0
    self.x0 = x
  else
    cut = self.x1 - x
    self.x1 = x
  end
  local keep = {}
  for _, h in ipairs(self.holes) do
    if h > self.x0 + 0.004 and h < self.x1 - 0.004 then keep[#keep + 1] = h end
  end
  self.holes = keep
  self.dirty = true
  return cut
end

local function check(self)
  self.dirty = true
  if self:thinnest() < CRACK then self.broken = true end
  return not self.broken
end

-- The plane: d metres off the whole bar.
function Bar:plane(d)
  local r = d / self.h0
  for k = 1, S do self.t[k] = math.max(0.02, self.t[k] - r) end
  return check(self)
end

-- The gouge, under the bar: a hollow d metres deep at its middle, w metres
-- wide, centred on c.
function Bar:gouge(c, w, d)
  local r = d / self.h0
  for k = 1, S do
    local x = (k - 0.5) / S * self.L0
    local u = (x - c) / (w / 2)
    if math.abs(u) < 1 then
      self.t[k] = math.max(0.02, self.t[k] - r * 0.5 * (1 + math.cos(math.pi * u)))
    end
  end
  return check(self)
end

-- how thin it would be at its thinnest after a cut, without cutting
function Bar:after_plane(d) return self:thinnest() - d / self.h0 end

function Bar:after_gouge(c, w, d)
  local r, lo = d / self.h0, 1
  for k = sample(self, self.x0 + 1e-6), sample(self, self.x1 - 1e-6) do
    local x = (k - 0.5) / S * self.L0
    local u = (x - c) / (w / 2)
    local t = self.t[k]
    if math.abs(u) < 1 then t = t - r * 0.5 * (1 + math.cos(math.pi * u)) end
    if t < lo then lo = t end
  end
  return lo
end

-- The drill at x: a hole for the cord it will hang by. Two at most.
function Bar:drill(x)
  if x <= self.x0 + 0.004 or x >= self.x1 - 0.004 then return false, "off the bar" end
  if #self.holes >= 2 then return false, "it has its two holes" end
  for _, h in ipairs(self.holes) do
    if math.abs(h - x) < 0.01 then return false, "a hole is there" end
  end
  self.holes[#self.holes + 1] = x
  table.sort(self.holes)
  return true
end

-- ---------------------------------------------------------------- modes

function Bar:modes()
  if not self.dirty and self.cache then return self.cache end
  local L = self:len()
  local t, s = {}, {}
  for e = 1, N do
    local st, ss = 0, 0
    for q = 1, 4 do
      local x = self.x0 + ((e - 1) + (q - 0.5) / 4) / N * L
      local k = sample(self, x)
      st = st + self.t[k]
      ss = ss + self.s[k]
    end
    t[e], s[e] = st / 4, ss / 4
  end
  local lam, shapes = Beam.modes(t, s, MODES)
  local m = self.m
  local c = math.sqrt(m.E * self.Emul * self.h0 * self.h0 / (12 * m.rho * self.rmul))
  local f = {}
  for i = 1, #lam do f[i] = math.sqrt(lam[i]) * c / (TAU * L * L) end
  self.cache = { f = f, shape = shapes }
  self.dirty = false
  return self.cache
end

-- mode i's deflection at u (0..1 along what is left), largest 1
function Bar:phi(i, u)
  local w = self:modes().shape[i]
  if not w then return 0 end
  local p = math.max(0, math.min(1, u)) * N
  local j = math.min(N - 1, math.floor(p)) -- the very end is the last piece's end
  local a = p - j
  return w[j + 1] * (1 - a) + w[j + 2] * a
end

-- where mode i does not move (0..1 along the bar)
function Bar:nodes(i)
  local w = self:modes().shape[i]
  local out = {}
  if not w then return out end
  for j = 1, N do
    if (w[j] > 0) ~= (w[j + 1] > 0) then
      out[#out + 1] = (j - 1 + w[j] / (w[j] - w[j + 1])) / N
    end
  end
  return out
end

-- ---------------------------------------------------------------- the resonator

function Bar:tube_freq(len) return AIR / (4 * ((len or self.res.len) + 0.61 * TUBE_R)) end

-- a gourd of v litres, a Helmholtz resonator with a 3 cm hole
function Bar:gourd_freq(v)
  return 20.5 / math.sqrt((v or self.res.vol) * 1e-3)
end

function Bar:res_freq()
  if self.res.kind == "tube" then return self:tube_freq() end
  if self.res.kind == "gourd" then return self:gourd_freq() end
  return nil
end

-- how much the resonator answers at f: 0 .. 1
local function peak(f, fr, q) return 1 / math.sqrt(1 + q * q * (f / fr - fr / f) ^ 2) end

function Bar:res_response(f)
  local kind = self.res.kind
  if kind == "tube" then
    -- a stopped tube resonates at its odd harmonics
    local f1 = self:tube_freq()
    return math.max(peak(f, f1, 12), 0.6 * peak(f, 3 * f1, 14), 0.35 * peak(f, 5 * f1, 16))
  elseif kind == "gourd" then
    return peak(f, self:gourd_freq(), 5)
  end
  return 0
end

-- ---------------------------------------------------------------- the sound

-- What a strike at u (0..1 along the bar) gives: six frequencies, how much
-- each is excited, how long each rings (seconds to -60 dB), and the buzz of
-- a gourd's membrane. `mounted`: hanging on its cords in the instrument, or
-- held at its nodes on the bench.
function Bar:voice(u, mounted)
  local md = self:modes()
  local m = self.m
  local L = self:len()
  -- where it is held
  local sa, sb
  if mounted and #self.holes == 2 then
    sa, sb = (self.holes[1] - self.x0) / L, (self.holes[2] - self.x0) / L
  elseif mounted then
    sa, sb = 0.224, 0.776 -- laid on the frame's felt, at a bar's usual nodes
  else
    local nd = self:nodes(1)
    sa, sb = nd[1] or 0.224, nd[2] or 0.776
  end
  local f, a, r = {}, {}, {}
  local f1 = md.f[1] or 440
  local knot = self.knot and 1.25 or 1
  for i = 1, MODES do
    local fi = md.f[i]
    if fi and fi < 16000 then
      local g = self:res_response(fi)
      local held = 0.5 * (self:phi(i, sa) ^ 2 + self:phi(i, sb) ^ 2)
      local eta = m.eta * (fi / 440) ^ m.gamma * knot + 0.03 * held + 0.004 * g + 0.00004
      f[i] = fi
      a[i] = math.abs(self:phi(i, u)) * (fi / f1) ^ -0.3 * (1 + 1.2 * g)
      r[i] = math.max(0.03, math.min(25, 2.2 / (fi * eta)))
    else
      f[i], a[i], r[i] = 1000, 0, 0.05
    end
  end
  local buzz = (self.res.kind == "gourd") and 0.6 or 0
  return f, a, r, buzz
end

-- ---------------------------------------------------------------- keeping it

function Bar:dump()
  local t = {}
  for k = 1, S do t[k] = math.floor(self.t[k] * 10000 + 0.5) / 10000 end
  local holes = {}
  for i, h in ipairs(self.holes) do holes[i] = h end
  return { mi = self.mi, size = self.size, seed = self.seed, x0 = self.x0, x1 = self.x1, t = t,
    holes = holes, res = { kind = self.res.kind, len = self.res.len, vol = self.res.vol } }
end

function Bar.load(mats, d)
  if not (d and mats[d.mi]) then return nil end
  local b = Bar.blank(mats, d.mi, d.size, d.seed)
  b.x0, b.x1 = d.x0, d.x1
  if d.t then for k = 1, S do b.t[k] = d.t[k] or 1 end end
  b.holes = d.holes or {}
  if d.res then b.res = { kind = d.res.kind or "none", len = d.res.len or 0.2, vol = d.res.vol or 2 } end
  b.dirty = true
  return b
end

-- A bar made by the recipe the demo instrument keeps: a perfect blank, its
-- ends sawn, one hollow, its holes, its resonator.
function Bar.from_recipe(mats, r)
  local b = Bar.blank(mats, r.mi, r.size, 0)
  b:saw(r.x0)
  b:saw(r.x1)
  for _, g in ipairs(r.gouges or {}) do b:gouge(g[1], g[2], g[3]) end
  for _, h in ipairs(r.holes or {}) do b:drill(h) end
  if r.res then b.res = { kind = r.res.kind, len = r.res.len or 0.2, vol = r.res.vol or 2 } end
  return b
end

return Bar
