-- luthier: a zither, its top and its strings
--
-- A box with a top of wood (lib/plate.lua) and strings across it. A string
-- of length L, tension T and mass per length mu sounds at
--   f = sqrt(T / mu) / 2L,
-- its partials stretched by its stiffness: f_n = n f sqrt(1 + B n^2), with
-- B = pi^3 E d^4 / (64 T L^2) — a thick steel string is a little bell, gut
-- hardly at all. Plucked at a fraction p of its length, partial n starts at
-- sin(n pi p) / n^2 (n for a hammer). The string drives the top through the
-- bridge: the box's modes (the top's, stiffened by its edges, and the air
-- in it through the soundhole) radiate the partials they are near, and
-- drain them faster, so a light, well-tuned top makes a loud, quick bloom
-- and a heavy one a quiet, long sustain. A string too tight snaps.
--
-- Pure Lua, no norns.

local Plate = include and include("lib/plate") or require("plate")

local Zither = {}
Zither.__index = Zither

local TAU = 2 * math.pi
local PARTIALS = 18

-- the box: its top is a x b (a along the grain), its sides `depth` deep
Zither.BOX = { a = 0.60, b = 0.35, depth = 0.075 }
Zither.LONG, Zither.SHORT = 0.56, 0.22 -- the longest and shortest strings (m)

Zither.WOODS = {
  { key = "spruce", EL = 12e9, ER = 0.8e9, G = 0.7e9, nu = 0.37, rho = 420, h = 0.0035, eta = 0.008, body = 9, grain = 12,
    blurb = "light and stiff, the classic top" },
  { key = "cedar", EL = 9e9, ER = 0.6e9, G = 0.6e9, nu = 0.37, rho = 380, h = 0.0038, eta = 0.009, body = 7, grain = 10,
    blurb = "warm, it opens at once" },
  { key = "maple", EL = 12.5e9, ER = 1.5e9, G = 1.1e9, nu = 0.40, rho = 650, h = 0.0035, eta = 0.010, body = 10, grain = 13,
    blurb = "dense and bright, a little hard" },
  { key = "paulownia", EL = 6.5e9, ER = 0.4e9, G = 0.35e9, nu = 0.35, rho = 280, h = 0.0060, eta = 0.012, body = 11, grain = 13,
    blurb = "the koto's wood, the lightest" },
  { key = "koa", EL = 12e9, ER = 1.2e9, G = 0.9e9, nu = 0.40, rho = 600, h = 0.0035, eta = 0.009, body = 6, grain = 10,
    blurb = "sweet and dark" },
}

-- E is what bends: a wound string's is its core's, spread over its girth
Zither.STRINGS = {
  { key = "gut", rho = 1300, E = 5e9, eta = 0.0025, smax = 0.38e9, T = 55, look = 9, blurb = "warm, a quick bloom" },
  { key = "nylon", rho = 1140, E = 4.5e9, eta = 0.0018, smax = 0.45e9, T = 60, look = 12, blurb = "round and soft" },
  { key = "silk", rho = 1300, E = 8e9, eta = 0.0030, smax = 0.40e9, T = 45, look = 10, blurb = "the qin's: breathy, short" },
  { key = "steel", rho = 7850, E = 200e9, eta = 0.0003, smax = 2.0e9, T = 90, look = 15, blurb = "bright and long, a little bell" },
  { key = "bronze", rho = 8800, E = 40e9, eta = 0.0005, smax = 1.6e9, T = 110, look = 13, blurb = "wound, full, shimmering" },
}

function Zither.new()
  return setmetatable({ top = nil, glued = false, strings = {} }, Zither)
end

-- a fresh top of wood wi, from seed: no two alike
function Zither.new_top(wi, seed)
  local w = Zither.WOODS[wi]
  local x = (seed * 2654435761) % 2147483647
  local function r() x = (x * 48271) % 2147483647 return x / 2147483647 end
  local k = (seed == 0) and 1 or (0.94 + r() * 0.12)
  local p = Plate.new({ a = Zither.BOX.a, b = Zither.BOX.b, h = w.h, EL = w.EL * k, ER = w.ER * (seed == 0 and 1 or (0.9 + r() * 0.2)),
    G = w.G, nu = w.nu, rho = w.rho * (seed == 0 and 1 or (0.97 + r() * 0.06)) })
  return { wi = wi, seed = seed, plate = p }
end

-- each place has its length, however many strings there are
function Zither:length(i, n)
  return Zither.LONG - (math.min(15, i) - 1) / 14 * (Zither.LONG - Zither.SHORT)
end

-- ---------------------------------------------------------------- the box

-- its resonances, glued: the top's modes raised by its edges, and the air
function Zither:body()
  if not (self.top and self.glued) then return nil end
  local p = self.top.plate
  if self.bcache and self.bstamp == p.cache and not p.dirty then return self.bcache end
  local md = p:modes(8)
  local w = Zither.WOODS[self.top.wi]
  local modes = {}
  for k = 1, 6 do modes[k] = { f = md.f[k] * 2.2, g = 0.9 / math.sqrt(k), q = 18 } end
  local air
  if p.hole then
    local A = math.pi * p.hole.r ^ 2
    local V = Zither.BOX.a * Zither.BOX.b * Zither.BOX.depth
    air = 343 / TAU * math.sqrt(A / (V * (p:mean_thick() + 1.7 * p.hole.r)))
  end
  -- a light top speaks louder, a stiff light one brighter
  local gain = (0.0035 / p:mean_thick()) ^ 0.6 * (420 / w.rho) ^ 0.3
  local bright = 2500 * math.sqrt(w.EL / w.rho) / math.sqrt(12e9 / 420)
  self.bcache = { modes = modes, air = air, gain = gain, bright = bright }
  self.bstamp = p.cache
  return self.bcache
end

local function peak(f, fr, q) return 1 / math.sqrt(1 + q * q * (f / fr - fr / f) ^ 2) end

function Zither:response(f)
  local b = self:body()
  if not b then return 0.3 end
  local h = 0.3
  for _, m in ipairs(b.modes) do h = h + m.g * peak(f, m.f, m.q) end
  if b.air then h = h + 1.0 * peak(f, b.air, 12) end
  return h / math.sqrt(math.sqrt(1 + (f / b.bright) ^ 2)) * b.gain
end

-- ---------------------------------------------------------------- the strings

-- string a place with string kind si, its gauge chosen for that kind's
-- usual tension at the note; it goes on slack, to be tuned up
function Zither:string_it(i, n, si, f_target)
  local s = Zither.STRINGS[si]
  local L = self:length(i, n)
  local mu = s.T / (2 * L * f_target) ^ 2
  local d = math.sqrt(4 * mu / (math.pi * s.rho))
  self.strings[i] = { si = si, d = d, T = s.T * 0.79 } -- two semitones low
  return self.strings[i]
end

function Zither:mu(st) return Zither.STRINGS[st.si].rho * math.pi * st.d * st.d / 4 end

function Zither:f0(i, n)
  local st = self.strings[i]
  if not st then return nil end
  return math.sqrt(st.T / self:mu(st)) / (2 * self:length(i, n))
end

-- the peg: cents up or down; returns "snap" if it broke
function Zither:tune(i, cents)
  local st = self.strings[i]
  if not st then return nil end
  st.T = st.T * 2 ^ (2 * cents / 1200)
  local stress = st.T / (math.pi * st.d * st.d / 4)
  if stress > Zither.STRINGS[st.si].smax then
    self.strings[i] = nil
    return "snap"
  end
  return "ok"
end

-- how close to breaking, 0 .. 1
function Zither:strain(i)
  local st = self.strings[i]
  if not st then return 0 end
  return st.T / (math.pi * st.d * st.d / 4) / Zither.STRINGS[st.si].smax
end

-- a pluck (p from the bridge, 0..0.5), with a finger, a plectrum or a hammer
local EXCITERS = {
  finger = { alpha = 2.2 },
  plectrum = { alpha = 1.8 },
  hammer = { alpha = 1.1 },
}
function Zither:voice(i, n, p, how)
  local st = self.strings[i]
  local f, a, r = {}, {}, {}
  if not st then return f, a, r end
  local s = Zither.STRINGS[st.si]
  local L = self:length(i, n)
  local mu = self:mu(st)
  local f0 = math.sqrt(st.T / mu) / (2 * L)
  local B = math.pi ^ 3 * s.E * st.d ^ 4 / (64 * st.T * L * L)
  local alpha = (EXCITERS[how] or EXCITERS.finger).alpha
  for k = 1, PARTIALS do
    local fk = k * f0 * math.sqrt(1 + B * k * k)
    if fk < 14000 then
      local h = self:response(fk)
      f[#f + 1] = fk
      a[#a + 1] = math.abs(math.sin(k * math.pi * p)) / k ^ alpha * math.sqrt(h) * 2.2
      local eta = s.eta * (fk / 440) ^ 0.3 + 0.0008 * h * math.sqrt(1e-3 / mu) + 0.00003
      r[#r + 1] = math.max(0.05, math.min(20, 2.2 / (fk * eta)))
    end
  end
  return f, a, r
end

-- the free top tapped on the bench at (u, v) (0..1 each): its modes
function Zither.tap_voice(top, u, v)
  local p = top.plate
  local md = p:modes(8)
  local w = Zither.WOODS[top.wi]
  local f, a, r = {}, {}, {}
  for k = 1, math.min(8, #md.f) do
    local W = p:field(k, 30, 18)
    local gx = math.max(1, math.min(30, math.floor(u * 30) + 1))
    local gy = math.max(1, math.min(18, math.floor(v * 18) + 1))
    f[k] = md.f[k]
    a[k] = math.abs(W[gx][gy]) * 1.5 / math.sqrt(k)
    r[k] = math.max(0.05, math.min(3, 2.2 / (md.f[k] * (w.eta + 0.02))))
  end
  return f, a, r
end

-- the box's own resonances, for the engine's body: up to 7 (f, gain, ring)
function Zither:body_voice()
  local b = self:body()
  local f, a, r = {}, {}, {}
  if not b then return f, a, r end
  for k, m in ipairs(b.modes) do
    f[k], a[k], r[k] = m.f, m.g * 0.5 * b.gain, math.min(1.5, 2.2 / (m.f * 0.025))
  end
  if b.air then f[#f + 1], a[#a + 1], r[#r + 1] = b.air, 0.6 * b.gain, math.min(1.5, 2.2 / (b.air * 0.04)) end
  return f, a, r
end

-- ---------------------------------------------------------------- keeping it

function Zither:dump()
  local st = {}
  for i, s in pairs(self.strings) do st[#st + 1] = { i = i, si = s.si, d = s.d, T = s.T } end
  return { top = self.top and { wi = self.top.wi, seed = self.top.seed, plate = self.top.plate:dump() } or nil,
    glued = self.glued, strings = st }
end

function Zither.load(d)
  local z = Zither.new()
  if not d then return z end
  if d.top then
    z.top = Zither.new_top(d.top.wi, d.top.seed or 0)
    z.top.plate:load(d.top.plate)
  end
  z.glued = d.glued and z.top ~= nil
  for _, s in ipairs(d.strings or {}) do z.strings[s.i] = { si = s.si, d = s.d, T = s.T } end
  return z
end

return Zither
