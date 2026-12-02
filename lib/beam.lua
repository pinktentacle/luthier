-- luthier: the modes of a bar
--
-- A free bar, its thickness varying along it, bends. Euler-Bernoulli beam
-- elements (cubic Hermite, a deflection and a slope at each node) give a
-- stiffness matrix K and a mass matrix M; the bar's modes are the solutions
-- of K x = w^2 M x. M is factored (Cholesky, M = L L'), the problem made
-- symmetric (C = L^-1 K L^-T), C reduced to tridiagonal form by Householder
-- reflections and its eigenvalues found by the implicit QL method (after
-- tred2 and tql2 of EISPACK, by way of JAMA). The two lowest are the bar
-- moving as a whole, which a free bar does at no cost; the ones after are
-- the bending modes.
--
-- Everything here is in units of the bar: its length 1, its original
-- thickness 1, its material's stiffness and density 1. The caller turns an
-- eigenvalue into hertz: f = sqrt(lambda * E * h0^2 / (12 * rho)) / (2 pi L^2).
-- A uniform bar gives lambda^(1/4) = 4.730, 7.853, 10.996, 14.137 ... and
-- frequency ratios 1 : 2.756 : 5.404 : 8.933.

local Beam = {}

local sqrt, abs = math.sqrt, math.abs

local function zeros(n)
  local a = {}
  for i = 1, n do
    local r = {}
    for j = 1, n do r[j] = 0 end
    a[i] = r
  end
  return a
end

local function hypot(a, b)
  a, b = abs(a), abs(b)
  if a > b then local r = b / a return a * sqrt(1 + r * r) end
  if b > 0 then local r = a / b return b * sqrt(1 + r * r) end
  return 0
end

-- Householder reduction of the symmetric V to tridiagonal form; on return V
-- holds the orthogonal transformation, d the diagonal, e the subdiagonal.
local function tred2(V, d, e, n)
  for j = 1, n do d[j] = V[n][j] end
  for i = n, 2, -1 do
    local scale, h = 0, 0
    for k = 1, i - 1 do scale = scale + abs(d[k]) end
    if scale == 0 then
      e[i] = d[i - 1]
      for j = 1, i - 1 do
        d[j] = V[i - 1][j]
        V[i][j] = 0
        V[j][i] = 0
      end
    else
      for k = 1, i - 1 do
        d[k] = d[k] / scale
        h = h + d[k] * d[k]
      end
      local f = d[i - 1]
      local g = sqrt(h)
      if f > 0 then g = -g end
      e[i] = scale * g
      h = h - f * g
      d[i - 1] = f - g
      for j = 1, i - 1 do e[j] = 0 end
      for j = 1, i - 1 do
        f = d[j]
        V[j][i] = f
        g = e[j] + V[j][j] * f
        for k = j + 1, i - 1 do
          g = g + V[k][j] * d[k]
          e[k] = e[k] + V[k][j] * f
        end
        e[j] = g
      end
      f = 0
      for j = 1, i - 1 do
        e[j] = e[j] / h
        f = f + e[j] * d[j]
      end
      local hh = f / (h + h)
      for j = 1, i - 1 do e[j] = e[j] - hh * d[j] end
      for j = 1, i - 1 do
        f = d[j]
        g = e[j]
        for k = j, i - 1 do
          V[k][j] = V[k][j] - (f * e[k] + g * d[k])
        end
        d[j] = V[i - 1][j]
        V[i][j] = 0
      end
    end
    d[i] = h
  end
  for i = 1, n - 1 do
    V[n][i] = V[i][i]
    V[i][i] = 1
    local h = d[i + 1]
    if h ~= 0 then
      for k = 1, i do d[k] = V[k][i + 1] / h end
      for j = 1, i do
        local g = 0
        for k = 1, i do g = g + V[k][i + 1] * V[k][j] end
        for k = 1, i do V[k][j] = V[k][j] - g * d[k] end
      end
    end
    for k = 1, i do V[k][i + 1] = 0 end
  end
  for j = 1, n do
    d[j] = V[n][j]
    V[n][j] = 0
  end
  V[n][n] = 1
  e[1] = 0
end

-- The implicit QL method on the tridiagonal (d, e): eigenvalues into d,
-- ascending, and the eigenvectors into the columns of V.
local function tql2(V, d, e, n)
  for i = 2, n do e[i - 1] = e[i] end
  e[n] = 0
  local f, tst1 = 0, 0
  local eps = 2 ^ -52
  for l = 1, n do
    tst1 = math.max(tst1, abs(d[l]) + abs(e[l]))
    local m = l
    while m < n do
      if abs(e[m]) <= eps * tst1 then break end
      m = m + 1
    end
    if m > l then
      local iter = 0
      repeat
        iter = iter + 1
        local g = d[l]
        local p = (d[l + 1] - g) / (2 * e[l])
        local r = hypot(p, 1)
        if p < 0 then r = -r end
        d[l] = e[l] / (p + r)
        d[l + 1] = e[l] * (p + r)
        local dl1 = d[l + 1]
        local h = g - d[l]
        for i = l + 2, n do d[i] = d[i] - h end
        f = f + h
        p = d[m]
        local c, c2, c3 = 1, 1, 1
        local el1 = e[l + 1]
        local s, s2 = 0, 0
        for i = m - 1, l, -1 do
          c3 = c2
          c2 = c
          s2 = s
          g = c * e[i]
          h = c * p
          r = hypot(p, e[i])
          e[i + 1] = s * r
          s = e[i] / r
          c = p / r
          p = c * d[i] - s * g
          d[i + 1] = h + s * (c * g + s * d[i])
          for k = 1, n do
            local vk = V[k]
            h = vk[i + 1]
            vk[i + 1] = s * vk[i] + c * h
            vk[i] = c * vk[i] - s * h
          end
        end
        p = -s * s2 * c3 * el1 * e[l] / dl1
        e[l] = s * p
        d[l] = c * p
      until abs(e[l]) <= eps * tst1 or iter > 60
    end
    d[l] = d[l] + f
    e[l] = 0
  end
  for i = 1, n - 1 do
    local k, p = i, d[i]
    for j = i + 1, n do
      if d[j] < p then k, p = j, d[j] end
    end
    if k ~= i then
      d[k] = d[i]
      d[i] = p
      for j = 1, n do
        local vj = V[j]
        vj[i], vj[k] = vj[k], vj[i]
      end
    end
  end
end

-- K x = lambda M x, K symmetric, M symmetric positive definite (n x n).
-- Returns the eigenvalues ascending, and a function giving eigenvector m
-- (in the original coordinates) as a table.
function Beam.geneig(K, M, n)
  -- Cholesky: M = L L', L lower (kept in M's lower triangle as Lc)
  local Lc = zeros(n)
  for i = 1, n do
    for j = 1, i do
      local sum = M[i][j]
      for k = 1, j - 1 do sum = sum - Lc[i][k] * Lc[j][k] end
      if i == j then
        Lc[i][i] = sqrt(sum)
      else
        Lc[i][j] = sum / Lc[j][j]
      end
    end
  end
  -- Y = L^-1 K, then C = L^-1 Y' (= L^-1 K L^-T), symmetrised
  local Y = zeros(n)
  for col = 1, n do
    for i = 1, n do
      local sum = K[i][col]
      for k = 1, i - 1 do sum = sum - Lc[i][k] * Y[k][col] end
      Y[i][col] = sum / Lc[i][i]
    end
  end
  local C = zeros(n)
  for col = 1, n do
    for i = 1, n do
      local sum = Y[col][i]
      for k = 1, i - 1 do sum = sum - Lc[i][k] * C[k][col] end
      C[i][col] = sum / Lc[i][i]
    end
  end
  for i = 1, n do
    for j = i + 1, n do
      local v = 0.5 * (C[i][j] + C[j][i])
      C[i][j] = v
      C[j][i] = v
    end
  end
  local d, e = {}, {}
  tred2(C, d, e, n)
  tql2(C, d, e, n)
  return d, function(m)
    local y = {}
    for i = 1, n do y[i] = C[i][m] end
    local x = {}
    for i = n, 1, -1 do
      local sum = y[i]
      for k = i + 1, n do sum = sum - Lc[k][i] * x[k] end
      x[i] = sum / Lc[i][i]
    end
    return x
  end
end

-- The modes of a bar of `#t` elements of equal length.
--   t[e]  thickness of element e (1 = the original)
--   s[e]  its stiffness, relative (a knot is softer); nil = all 1
--   want  how many bending modes
-- Returns lambdas (ascending) and shapes: shapes[i][j], the deflection of
-- mode i at node j (#t + 1 nodes), largest magnitude 1, positive at the
-- left end.
function Beam.modes(t, s, want)
  local N = #t
  local n = 2 * (N + 1)
  local le = 1 / N
  local K, M = zeros(n), zeros(n)
  for e = 1, N do
    local h = t[e]
    local ei = (s and s[e] or 1) * h * h * h -- E I, with I ~ h^3
    local ra = h                            -- rho A, with A ~ h
    local kf = ei / (le * le * le)
    local mf = ra * le / 420
    local L, L2 = le, le * le
    local k = {
      { 12, 6 * L, -12, 6 * L },
      { 6 * L, 4 * L2, -6 * L, 2 * L2 },
      { -12, -6 * L, 12, -6 * L },
      { 6 * L, 2 * L2, -6 * L, 4 * L2 },
    }
    local m = {
      { 156, 22 * L, 54, -13 * L },
      { 22 * L, 4 * L2, 13 * L, -3 * L2 },
      { 54, 13 * L, 156, -22 * L },
      { -13 * L, -3 * L2, -22 * L, 4 * L2 },
    }
    local base = 2 * (e - 1)
    for a = 1, 4 do
      local ga = base + a
      for b = 1, 4 do
        local gb = base + b
        K[ga][gb] = K[ga][gb] + kf * k[a][b]
        M[ga][gb] = M[ga][gb] + mf * m[a][b]
      end
    end
  end
  local d, vec = Beam.geneig(K, M, n)
  local lambdas, shapes = {}, {}
  -- the first two are rigid motion
  for m = 3, math.min(n, 2 + want) do
    lambdas[#lambdas + 1] = math.max(0, d[m])
    local x = vec(m)
    local w, big = {}, 0
    for j = 1, N + 1 do
      w[j] = x[2 * j - 1]
      if abs(w[j]) > big then big = abs(w[j]) end
    end
    local sign = (w[1] < 0) and -1 or 1
    for j = 1, N + 1 do w[j] = sign * w[j] / big end
    shapes[#shapes + 1] = w
  end
  return lambdas, shapes
end

Beam.zeros = zeros

return Beam
