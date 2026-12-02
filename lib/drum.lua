-- luthier: a drum, its shell, its head, its lugs
--
-- A circular membrane of radius a, tension T (N/m) and mass sigma (kg/m^2)
-- has modes (m nodal diameters, n nodal circles) at
--   f_mn = j_mn / (2 pi a) * sqrt(T / sigma),
-- j_mn the zeros of the Bessel functions: 1 : 1.59 : 2.14 : 2.30 ... no
-- harmonic series, which is why a drum has a pitch only so much. The shell
-- changes that: air trapped in a kettle pushes the (m, 1) modes toward
-- 1 : 1.5 : 2 : 2.5, as timpani sing; an open frame lets the air lower the
-- lowest; a goblet adds the bass of its own air. A paste laid at the centre
-- (the tabla's syahi) loads the membrane until its modes fall into a
-- harmonic series, as C. V. Raman found: (0,1) the fundamental, (1,1) the
-- second, (2,1) and (0,2) the third... Too much and it goes past.
--
-- Six lugs set the tension around the rim. Uneven, they split each pair of
-- modes with nodal diameters into two close frequencies, which beat: the
-- drummer taps near each lug and turns until the beating stops. A pad of
-- gel damps what is under it.
--
-- Pure Lua, no norns.

local Drum = {}
Drum.__index = Drum

local TAU = 2 * math.pi
local LUGS = 6

-- zeros of J_m, m = 0..5, n = 1..3
local J = {
  [0] = { 2.4048, 5.5201, 8.6537 },
  [1] = { 3.8317, 7.0156, 10.1735 },
  [2] = { 5.1356, 8.4172, 11.6198 },
  [3] = { 6.3802, 9.7610, 13.0152 },
  [4] = { 7.5883, 11.0647, 14.3725 },
  [5] = { 8.7715, 12.3386, 15.7002 },
}

Drum.SHELLS = {
  { key = "frame", depth = 0.06, sizes = { 0.30, 0.40, 0.50 }, air = "open", principal = "01",
    blurb = "a wooden ring, open behind: tar, bodhran" },
  { key = "tom", depth = 0.30, sizes = { 0.25, 0.32, 0.40 }, air = "closed", principal = "01",
    blurb = "a deep maple shell, round" },
  { key = "goblet", depth = 0.40, sizes = { 0.22, 0.28, 0.34 }, air = "goblet", principal = "01",
    blurb = "clay with a waist: a bass from its air" },
  { key = "kettle", depth = 0.45, sizes = { 0.55, 0.65, 0.75 }, air = "kettle", principal = "11",
    blurb = "a copper bowl: its air makes it sing in tune" },
  { key = "tabla", depth = 0.25, sizes = { 0.13, 0.15, 0.17 }, air = "closed", principal = "01",
    blurb = "the tabla's right drum: small, high, for paste" },
}

Drum.HEADS = {
  { key = "goatskin", sigma = 0.22, eta = 0.010, tmax = 4200, look = 9, blurb = "thin and lively, warm" },
  { key = "calfskin", sigma = 0.30, eta = 0.012, tmax = 4800, look = 7, blurb = "the timpanist's, dark and soft" },
  { key = "mylar", sigma = 0.25, eta = 0.004, tmax = 6500, look = 13, blurb = "plastic, bright, rings long" },
  { key = "two-ply", sigma = 0.45, eta = 0.009, tmax = 8000, look = 11, blurb = "thick mylar, fat and short" },
}

-- what each shell's air does to each mode (m, n): a factor on its frequency
local function shell_factor(air, m, n)
  if air == "open" then
    if m == 0 and n == 1 then return 0.80 end
    if m == 1 and n == 1 then return 0.93 end
  elseif air == "closed" then
    if m == 0 and n == 1 then return 1.08 end
    if m == 1 and n == 1 then return 0.98 end
  elseif air == "goblet" then
    if m == 0 and n == 1 then return 0.85 end
  elseif air == "kettle" then
    -- toward 1 : 1.5 : 2 : 2.5 : 3 over (1,1) .. (5,1)
    local t = { [1] = 1, [2] = 1.119, [3] = 1.201, [4] = 1.263, [5] = 1.311 }
    if n == 1 and t[m] then return t[m] * 0.92 end
    if m == 0 and n == 1 then return 1.15 end
  end
  return 1
end

-- J_m(x) by its series; enough terms for x up to about 16
local function besselj(m, x)
  local s, term = 0, 1
  for k = 1, m do term = term * (x / 2) / k end
  local x2 = -(x * x) / 4
  for k = 0, 40 do
    s = s + term
    term = term * x2 / ((k + 1) * (k + 1 + m))
    if math.abs(term) < 1e-14 then break end
  end
  return s
end
Drum.besselj = besselj

-- the largest |J_m(j_mn r)| over 0 <= r <= 1, to normalise mode shapes
local NORM = {}
for m = 0, 5 do
  NORM[m] = {}
  for n = 1, 3 do
    local big = 0
    for k = 0, 60 do big = math.max(big, math.abs(besselj(m, J[m][n] * k / 60))) end
    NORM[m][n] = big
  end
end

function Drum.new(si, size, hi)
  local d = setmetatable({ si = si, size = size, hi = hi }, Drum)
  local h = Drum.HEADS[hi]
  d.lugs = {}
  for k = 1, LUGS do d.lugs[k] = h.tmax * 0.3 end
  d.paste = 0
  d.gel = nil
  return d
end

function Drum:radius() return Drum.SHELLS[self.si].sizes[self.size] / 2 end

-- the tension around the rim: its mean and its Fourier components
function Drum:tension()
  local N = 72
  local c = {}
  local mean = 0
  for k = 1, LUGS do mean = mean + self.lugs[k] end
  mean = mean / LUGS
  for q = 1, 12 do
    local re, im = 0, 0
    for s = 0, N - 1 do
      local th = s / N * TAU
      -- between lugs the tension blends from one to the next
      local pos = th / TAU * LUGS
      local k0 = math.floor(pos)
      local u = pos - k0
      local a, b = self.lugs[k0 % LUGS + 1], self.lugs[(k0 + 1) % LUGS + 1]
      local w = 0.5 - 0.5 * math.cos(math.pi * u)
      local T = a * (1 - w) + b * w
      re = re + T * math.cos(q * th)
      im = im - T * math.sin(q * th)
    end
    c[q] = { mag = 2 * math.sqrt(re * re + im * im) / N, arg = math.atan(im, re) }
  end
  return mean, c
end

local function mix(r_mem, h, L)
  local w = (L <= 1) and L or (1 + (L - 1) * 0.8)
  return r_mem + (h - r_mem) * w
end

-- every mode: m, n, f (one, or a split pair), and how the pair is turned
function Drum:modes()
  local shell = Drum.SHELLS[self.si]
  local head = Drum.HEADS[self.hi]
  local a = self:radius()
  local T0, c = self:tension()
  local base = 1 / (TAU * a) * math.sqrt(T0 / head.sigma)
  local f01 = J[0][1] * base * shell_factor(shell.air, 0, 1) / (1 + 0.5 * self.paste)
  local out = {}
  for m = 0, 5 do
    for n = 1, 3 do
      local r_mem = J[m][n] / J[0][1] * shell_factor(shell.air, m, n) / shell_factor(shell.air, 0, 1)
      local h = m + 2 * (n - 1) + 1
      local f = f01 * mix(r_mem, h, self.paste)
      local md = { m = m, n = n, f = f }
      if m >= 1 then
        local comp = c[2 * m] or { mag = 0, arg = 0 }
        local d = comp.mag / T0
        md.f1 = f * math.sqrt(1 + d / 2)
        md.f2 = f * math.sqrt(math.max(0.01, 1 - d / 2))
        md.axis = comp.arg / (2 * m)
      end
      out[#out + 1] = md
    end
  end
  return out, f01
end

-- the frequency a player hears as its pitch
function Drum:pitch()
  local md, f01 = self:modes()
  if Drum.SHELLS[self.si].principal == "11" then
    for _, x in ipairs(md) do if x.m == 1 and x.n == 1 then return x.f end end
  end
  return f01
end

-- how uneven: the split of (1,1) in cents
function Drum:split()
  for _, x in ipairs(self:modes()) do
    if x.m == 1 and x.n == 1 then return 1200 * math.log(x.f1 / x.f2) / math.log(2) end
  end
  return 0
end

-- how far the first overtones are from 2 and 3 times the pitch (cents)
function Drum:harmonicity()
  local md, f01 = self:modes()
  local e2, e3 = 0, 0
  for _, x in ipairs(md) do
    if x.m == 1 and x.n == 1 then e2 = 1200 * math.log(x.f / (2 * f01)) / math.log(2) end
    if x.m == 2 and x.n == 1 then e3 = 1200 * math.log(x.f / (3 * f01)) / math.log(2) end
  end
  return e2, e3
end

-- the strongest lug, how near the head is to splitting (0..1)
function Drum:strain()
  local hi = 0
  for k = 1, LUGS do hi = math.max(hi, self.lugs[k]) end
  return hi / Drum.HEADS[self.hi].tmax
end

-- a strike at radius rs (0 centre .. 1 rim) and angle th; returns up to 18
-- frequencies, amplitudes and rings
function Drum:voice(rs, th)
  local shell = Drum.SHELLS[self.si]
  local head = Drum.HEADS[self.hi]
  local md, f01 = self:modes()
  local list = {}
  local function add(f, amp, eta)
    if f < 15000 and amp > 0.004 then
      list[#list + 1] = { f = f, a = amp, r = math.max(0.04, math.min(9, 2.2 / (f * eta))) }
    end
  end
  for _, x in ipairs(md) do
    local shape = math.abs(besselj(x.m, J[x.m][x.n] * rs)) / NORM[x.m][x.n]
    local eta = head.eta * (x.f / f01) ^ 0.3
    if x.m == 0 then
      local rad = (x.n == 1) and ({ open = 0.04, closed = 0.025, goblet = 0.03, kettle = 0.06 })[shell.air] or 0.01
      eta = eta + rad
    elseif x.m == 1 and x.n == 1 then
      eta = eta + ((shell.air == "kettle") and 0.0015 or 0.004)
    else
      eta = eta + 0.0015
    end
    if self.gel then
      local g = math.abs(besselj(x.m, J[x.m][x.n] * self.gel.r)) / NORM[x.m][x.n]
      eta = eta + 0.04 * g * g
    end
    local fall = 1.8 / (1 + 0.15 * (x.m + 2 * (x.n - 1)))
    if x.m == 0 then
      add(x.f, shape * fall, eta)
    else
      local ang = x.m * (th - (x.axis or 0))
      add(x.f1, shape * fall * math.abs(math.cos(ang)), eta)
      add(x.f2, shape * fall * math.abs(math.sin(ang)), eta)
    end
  end
  if shell.air == "goblet" then
    -- the goblet's throat: a Helmholtz bass, sounded by strikes near the middle
    local a = self:radius()
    local A = math.pi * (0.35 * a) ^ 2
    local V = math.pi * a * a * shell.depth * 0.5
    local fh = 343 / TAU * math.sqrt(A / (V * 0.12))
    add(fh, 1.2 * math.max(0, 1 - rs * 1.4), 0.05)
  end
  table.sort(list, function(p, q) return p.a > q.a end)
  local f, a, r = {}, {}, {}
  for k = 1, math.min(18, #list) do f[k], a[k], r[k] = list[k].f, list[k].a, list[k].r end
  return f, a, r
end

-- ---------------------------------------------------------------- keeping it

function Drum:dump()
  local l = {}
  for k = 1, LUGS do l[k] = math.floor(self.lugs[k] * 10 + 0.5) / 10 end
  return { si = self.si, size = self.size, hi = self.hi, lugs = l, paste = self.paste,
    gel = self.gel and { r = self.gel.r, th = self.gel.th } or nil }
end

function Drum.load(d)
  if not (d and Drum.SHELLS[d.si] and Drum.HEADS[d.hi]) then return nil end
  local x = Drum.new(d.si, d.size, d.hi)
  for k = 1, LUGS do x.lugs[k] = (d.lugs and d.lugs[k]) or x.lugs[k] end
  x.paste = d.paste or 0
  x.gel = d.gel and { r = d.gel.r, th = d.gel.th } or nil
  return x
end

Drum.LUGS = LUGS
Drum.J = J
return Drum
