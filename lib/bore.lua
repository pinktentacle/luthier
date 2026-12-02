-- luthier: the air in a flute
--
-- A flute is a column of air, open at the window where the player's breath
-- strikes an edge, open at its far end, with holes along it. Its notes are
-- the frequencies where the column, seen from the window, offers the least
-- impedance: the jet locks onto those. Here that impedance is worked out as
-- flute designers do, by transmission lines: from the far end (which
-- radiates) back up to the window, each length of tube transforming the
-- impedance below it (with the losses of its walls, rougher walls losing
-- more), each tone hole shunting it — open, a short radiating chimney;
-- closed, a little pocket of air. The window itself adds a length of air.
--
-- Pure Lua, no norns.

local Bore = {}

local C, RHO = 343, 1.2
local TAU = 2 * math.pi
local cos, sin, sqrt, exp, log, abs = math.cos, math.sin, math.sqrt, math.exp, math.log, math.abs

local function cosh(x) local e = exp(x) return (e + 1 / e) / 2 end
local function sinh(x) local e = exp(x) return (e - 1 / e) / 2 end

-- complex helpers: numbers as (re, im) pairs
local function cdiv(ar, ai, br, bi)
  local d = br * br + bi * bi
  return (ar * br + ai * bi) / d, (ai * br - ar * bi) / d
end

-- |Z| at the window, relative to the bore's characteristic impedance, for
-- a tube: a (bore radius), L (window to far end), t (wall), rough (loss
-- factor), window (its added length), holes = { { x, b (radius), open } }
-- sorted from the far end up
local function impedance(tube, f)
  local a = tube.a
  local k = TAU * f / C
  local alpha = 3.0e-5 * sqrt(f) / a * tube.rough
  local Zc = RHO * C / (math.pi * a * a)
  -- the far end radiates: a little extra length and a resistance
  local zr, zi = Zc * (k * a) ^ 2 / 4, Zc * k * 0.6 * a
  local pos = tube.L
  local function run(len)
    if len <= 0 then return end
    local x, y = alpha * len, k * len
    local ch, sh, c, s = cosh(x), sinh(x), cos(y), sin(y)
    -- A = D = cosh(gL), B = Zc sinh(gL), C = sinh(gL) / Zc
    local Ar, Ai = ch * c, sh * s
    local Sr, Si = sh * c, ch * s
    -- (A Z + B) / (C Z + D)
    local nr = Ar * zr - Ai * zi + Zc * Sr
    local ni = Ar * zi + Ai * zr + Zc * Si
    local dr = (Sr * zr - Si * zi) / Zc + Ar
    local di = (Sr * zi + Si * zr) / Zc + Ai
    zr, zi = cdiv(nr, ni, dr, di)
  end
  for _, h in ipairs(tube.holes) do
    run(pos - h.x)
    pos = h.x
    local b = h.b
    local Zh = RHO * C / (math.pi * b * b)
    local sr, si
    if h.open then
      local te = tube.t + 1.1 * b
      sr, si = Zh * (k * b) ^ 2 / 4, Zh * k * te
    else
      -- a closed hole: the pocket of air under the finger, a compliance
      sr, si = 0, -Zh / math.max(1e-6, k * tube.t)
    end
    -- in parallel: Z = Z Zs / (Z + Zs)
    local pr, pi_ = zr * sr - zi * si, zr * si + zi * sr
    zr, zi = cdiv(pr, pi_, zr + sr, zi + si)
  end
  run(pos)
  -- the window: its own column of air
  zi = zi + Zc * k * tube.window
  return sqrt(zr * zr + zi * zi) / Zc
end
Bore.impedance = impedance

-- the first `want` resonances (impedance minima) above fmin: frequencies,
-- and how deep each is (smaller: the jet locks on more readily)
function Bore.resonances(tube, want, fmin, fmax)
  want = want or 3
  fmin, fmax = fmin or 60, fmax or 6000
  local step = 2 ^ (20 / 1200)
  local out = {}
  local f0, f1 = fmin, fmin * step
  local z0, z1 = impedance(tube, f0), impedance(tube, f1)
  local f = f1 * step
  while f < fmax and #out < want do
    local z2 = impedance(tube, f)
    if z1 < z0 and z1 <= z2 then
      -- a minimum between f0 and f: golden section
      local lo, hi = f0, f
      local g = (sqrt(5) - 1) / 2
      local x1, x2 = hi - g * (hi - lo), lo + g * (hi - lo)
      local y1, y2 = impedance(tube, x1), impedance(tube, x2)
      for _ = 1, 22 do
        if y1 < y2 then hi, x2, y2 = x2, x1, y1 x1 = hi - g * (hi - lo) y1 = impedance(tube, x1)
        else lo, x1, y1 = x1, x2, y2 x2 = lo + g * (hi - lo) y2 = impedance(tube, x2) end
      end
      out[#out + 1] = { f = (lo + hi) / 2, depth = math.min(y1, y2) }
    end
    f0, z0, f1, z1 = f1, z1, f, z2
    f = f * step
  end
  return out
end

-- the first resonance: the lowest note the tube gives
function Bore.first(tube)
  local r = Bore.resonances(tube, 1)
  return r[1] and r[1].f or nil
end

return Bore
