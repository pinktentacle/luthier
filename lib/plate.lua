-- luthier: the modes of a soundboard
--
-- A free rectangular plate of wood, its thickness varying over it, braces
-- glued under it, a soundhole cut in it. Wood is stiffer along its grain
-- (x) than across it (y) by ten or more, so the plate is orthotropic:
--   D11 = EL h^3 / 12(1 - nuLR nuRL), D22 = ER h^3 / 12(...), D12 = nuLR D22,
--   D66 = G h^3 / 12.
-- The modes come from a Rayleigh-Ritz solution: the deflection is a sum of
-- products of free-free beam functions (two rigid ones and four bending
-- ones in each direction, 36 in all), the stiffness and mass are summed
-- cell by cell over a grid where the plate's thickness is constant, and
-- K c = w^2 M c is solved as the bars are (lib/beam.lua). The three lowest
-- are the plate moving as a whole; the rest are its modes, the ones sand
-- shows on a Chladni plate.
--
-- Checked against Leissa's free square plate (nu 0.3): w a^2 sqrt(rho h / D)
-- = 13.47, 19.60, 24.27, 34.80, 34.80, 61.09.
--
-- Pure Lua, no norns.

local Beam = include and include("lib/beam") or require("beam")

local Plate = {}
Plate.__index = Plate

local M1 = 6                 -- basis functions in each direction
local GAUSS = { { -0.7745966692414834, 5 / 9 }, { 0, 8 / 9 }, { 0.7745966692414834, 5 / 9 } }
local BETA = { 4.730040745, 7.853204624, 10.99560784, 14.13716549 }
local cosh, sinh, cos, sin, sqrt = math.cosh, math.sinh, math.cos, math.sin, math.sqrt
local TAU = 2 * math.pi

-- math.cosh and math.sinh left Lua 5.3; ours
if not cosh then
  cosh = function(x) local e = math.exp(x) return (e + 1 / e) / 2 end
  sinh = function(x) local e = math.exp(x) return (e - 1 / e) / 2 end
end

-- basis function k on [0, 1]: value, first and second derivative (per unit xi)
local function basis(k, x)
  if k == 1 then return 1, 0, 0 end
  if k == 2 then local c = sqrt(3) return c * (2 * x - 1), 2 * c, 0 end
  local b = BETA[k - 2]
  local s = (cosh(b) - cos(b)) / (sinh(b) - sin(b))
  local bx = b * x
  local ch, sh, c, sn = cosh(bx), sinh(bx), cos(bx), sin(bx)
  return ch + c - s * (sh + sn), b * (sh - sn - s * (ch + c)), b * b * (ch - c - s * (sh - sn))
end

-- the integrals of basis products over each of n cells along a length L
local function cell_integrals(n, L)
  local I0, I1, I2, I20 = {}, {}, {}, {}
  for c = 1, n do
    local a0, a1, a2, a20 = {}, {}, {}, {}
    for i = 1, M1 do a0[i], a1[i], a2[i], a20[i] = {}, {}, {}, {} for j = 1, M1 do a0[i][j], a1[i][j], a2[i][j], a20[i][j] = 0, 0, 0, 0 end end
    local x0, hw = (c - 1) / n, 0.5 / n
    for _, g in ipairs(GAUSS) do
      local x = x0 + hw * (1 + g[1])
      local w = g[2] * hw
      local u, u1, u2 = {}, {}, {}
      for k = 1, M1 do u[k], u1[k], u2[k] = basis(k, x) end
      for i = 1, M1 do
        for j = 1, M1 do
          a0[i][j] = a0[i][j] + w * u[i] * u[j] * L
          a1[i][j] = a1[i][j] + w * u1[i] * u1[j] / L
          a2[i][j] = a2[i][j] + w * u2[i] * u2[j] / (L * L * L)
          a20[i][j] = a20[i][j] + w * u2[i] * u[j] / L
        end
      end
    end
    I0[c], I1[c], I2[c], I20[c] = a0, a1, a2, a20
  end
  return I0, I1, I2, I20
end

-- spec: a, b (m; a along the grain), h (m), EL, ER, G, nu (LR), rho;
-- nx, ny cells
function Plate.new(spec)
  local p = setmetatable({}, Plate)
  for k, v in pairs(spec) do p[k] = v end
  p.nx, p.ny = spec.nx or 16, spec.ny or 10
  p.th = {}
  for cx = 1, p.nx do
    p.th[cx] = {}
    for cy = 1, p.ny do p.th[cx][cy] = spec.h end
  end
  p.braces = {}
  p.hole = nil
  p.dirty = true
  return p
end

function Plate:cell_of(x, y)
  return math.max(1, math.min(self.nx, math.floor(x / self.a * self.nx) + 1)),
         math.max(1, math.min(self.ny, math.floor(y / self.b * self.ny) + 1))
end

function Plate:in_hole(cx, cy)
  local h = self.hole
  if not h then return false end
  local x = (cx - 0.5) / self.nx * self.a
  local y = (cy - 0.5) / self.ny * self.b
  return (x - h.x) ^ 2 + (y - h.y) ^ 2 < h.r * h.r
end

-- the thinnest it is, outside the hole
function Plate:thinnest()
  local lo = 1
  for cx = 1, self.nx do
    for cy = 1, self.ny do
      if not self:in_hole(cx, cy) and self.th[cx][cy] < lo then lo = self.th[cx][cy] end
    end
  end
  return lo
end

function Plate:mean_thick()
  local s, n = 0, 0
  for cx = 1, self.nx do
    for cy = 1, self.ny do
      if not self:in_hole(cx, cy) then s, n = s + self.th[cx][cy], n + 1 end
    end
  end
  return n > 0 and s / n or self.h
end

-- ---------------------------------------------------------------- tools

function Plate:plane(d)
  for cx = 1, self.nx do for cy = 1, self.ny do self.th[cx][cy] = math.max(0.0003, self.th[cx][cy] - d) end end
  self.dirty = true
end

-- a scraper: d off around (x, y), fading over r
function Plate:scrape(x, y, d, r)
  for cx = 1, self.nx do
    for cy = 1, self.ny do
      local px = (cx - 0.5) / self.nx * self.a
      local py = (cy - 0.5) / self.ny * self.b
      local q = ((px - x) ^ 2 + (py - y) ^ 2) / (r * r)
      if q < 1 then
        self.th[cx][cy] = math.max(0.0003, self.th[cx][cy] - d * (1 - q))
      end
    end
  end
  self.dirty = true
end

-- a brace glued under it: "across" the grain runs along y at x = pos,
-- "along" it runs along x at y = pos
function Plate:brace(dir, pos)
  if #self.braces >= 6 then return false end
  self.braces[#self.braces + 1] = { dir = dir, pos = pos, w = 0.008, t = 0.010 }
  self.dirty = true
  return true
end

function Plate:cut_hole(x, y, r)
  if self.hole and r <= self.hole.r then return false end
  self.hole = { x = x, y = y, r = r }
  self.dirty = true
  return true
end

-- ---------------------------------------------------------------- modes

function Plate:modes(want)
  want = want or 8
  if not self.dirty and self.cache and self.cache.want >= want then return self.cache end
  local nx, ny = self.nx, self.ny
  if not self.Ix then
    self.Ix = { cell_integrals(nx, self.a) }
    self.Iy = { cell_integrals(ny, self.b) }
  end
  local X0, X1, X2, X20 = table.unpack(self.Ix)
  local Y0, Y1, Y2, Y20 = table.unpack(self.Iy)
  local nuRL = self.nu * self.ER / self.EL
  local den = 12 * (1 - self.nu * nuRL)
  -- per cell: the four stiffnesses and the mass, braces smeared over their cells
  local d11, d22, d12, d66, mh = {}, {}, {}, {}, {}
  for cx = 1, nx do
    d11[cx], d22[cx], d12[cx], d66[cx], mh[cx] = {}, {}, {}, {}, {}
    for cy = 1, ny do
      local h = self:in_hole(cx, cy) and 0 or self.th[cx][cy]
      local h3 = h * h * h
      d11[cx][cy] = self.EL * h3 / den
      d22[cx][cy] = self.ER * h3 / den
      d12[cx][cy] = self.nu * self.ER * h3 / den
      d66[cx][cy] = self.G * h3 / 12
      mh[cx][cy] = self.rho * h
    end
  end
  local dx, dy = self.a / nx, self.b / ny
  for _, br in ipairs(self.braces) do
    local cx, cy = self:cell_of(br.dir == "across" and br.pos or 0, br.dir == "along" and br.pos or 0)
    local h = self.h
    local I = br.w * (br.t ^ 3 / 12 + br.t * ((br.t + h) / 2) ^ 2)
    if br.dir == "across" then
      for y = 1, ny do
        d22[cx][y] = d22[cx][y] + self.EL * I / dx
        mh[cx][y] = mh[cx][y] + self.rho * br.w * br.t / dx
      end
    else
      for x = 1, nx do
        d11[x][cy] = d11[x][cy] + self.EL * I / dy
        mh[x][cy] = mh[x][cy] + self.rho * br.w * br.t / dy
      end
    end
  end
  local n = M1 * M1
  local zeros = Beam.zeros
  local K, M = zeros(n), zeros(n)
  local idx = {}
  for i = 1, M1 do for k = 1, M1 do idx[#idx + 1] = { i, k } end end
  for I = 1, n do
    local i, k = idx[I][1], idx[I][2]
    for J = I, n do
      local j, l = idx[J][1], idx[J][2]
      local kk, mm = 0, 0
      for cx = 1, nx do
        local x0, x1, x2, x20, x02 = X0[cx][i][j], X1[cx][i][j], X2[cx][i][j], X20[cx][i][j], X20[cx][j][i]
        local D11, D22, D12, D66, MH = d11[cx], d22[cx], d12[cx], d66[cx], mh[cx]
        for cy = 1, ny do
          local y0, y1, y2 = Y0[cy][k][l], Y1[cy][k][l], Y2[cy][k][l]
          kk = kk + D11[cy] * x2 * y0 + D22[cy] * x0 * y2
            + D12[cy] * (x20 * Y20[cy][l][k] + x02 * Y20[cy][k][l]) + 4 * D66[cy] * x1 * y1
          mm = mm + MH[cy] * x0 * y0
        end
      end
      K[I][J], K[J][I] = kk, kk
      M[I][J], M[J][I] = mm, mm
    end
  end
  local d, vec = Beam.geneig(K, M, n)
  local f, c = {}, {}
  for m = 4, math.min(n, 3 + want) do
    f[#f + 1] = sqrt(math.max(0, d[m])) / TAU
    c[#c + 1] = vec(m)
  end
  self.cache = { f = f, c = c, want = want, fields = {} }
  self.dirty = false
  return self.cache
end

-- mode k's deflection on a gx by gy grid, largest magnitude 1
function Plate:field(k, gx, gy)
  local md = self:modes()
  local key = k .. ":" .. gx .. ":" .. gy
  if md.fields[key] then return md.fields[key] end
  local c = md.c[k]
  if not c then return nil end
  local ux, uy = {}, {}
  for a = 1, gx do
    ux[a] = {}
    local x = (a - 0.5) / gx
    for i = 1, M1 do ux[a][i] = basis(i, x) end
  end
  for b = 1, gy do
    uy[b] = {}
    local y = (b - 0.5) / gy
    for j = 1, M1 do uy[b][j] = basis(j, y) end
  end
  local W, big = {}, 0
  for a = 1, gx do
    W[a] = {}
    for b = 1, gy do
      local s, I = 0, 0
      for i = 1, M1 do
        local ui = ux[a][i]
        for j = 1, M1 do
          I = I + 1
          s = s + c[I] * ui * uy[b][j]
        end
      end
      W[a][b] = s
      if math.abs(s) > big then big = math.abs(s) end
    end
  end
  for a = 1, gx do for b = 1, gy do W[a][b] = W[a][b] / big end end
  md.fields[key] = W
  return W
end

-- ---------------------------------------------------------------- keeping it

function Plate:dump()
  local th = {}
  for cx = 1, self.nx do
    th[cx] = {}
    for cy = 1, self.ny do th[cx][cy] = math.floor(self.th[cx][cy] * 1e6 + 0.5) / 1e6 end
  end
  local br = {}
  for i, b in ipairs(self.braces) do br[i] = { dir = b.dir, pos = b.pos } end
  return { th = th, braces = br, hole = self.hole and { x = self.hole.x, y = self.hole.y, r = self.hole.r } or nil }
end

function Plate:load(d)
  if not d then return end
  if d.th then
    for cx = 1, self.nx do
      for cy = 1, self.ny do self.th[cx][cy] = (d.th[cx] and d.th[cx][cy]) or self.h end
    end
  end
  self.braces = {}
  for _, b in ipairs(d.braces or {}) do self:brace(b.dir, b.pos) end
  self.hole = d.hole and { x = d.hole.x, y = d.hole.y, r = d.hole.r } or nil
  self.dirty = true
end

return Plate
