-- the opening: the workshop makes its four instruments in turn. A bar is
-- hollowed, chips falling, and struck; a zither is strung and strummed; a
-- drum's lugs are tightened and its head struck; a flute's holes are
-- drilled and it is blown. What each one sounds flies up in squares that
-- build the title, letter by letter. Silent; any key skips it.

local Title = include("lib/title")

local S = {}

S.DUR = 3.3
local WORD = "luthier"
local SC = 3
local TY = 4                                -- the title's ascender line
local START = { 0.15, 0.55, 0.95, 1.35 }    -- each instrument begun,
local MAKE, REST = 0.3, 0.05                -- made, then played after a breath
local FLY = 0.38
local SUB0 = 2.2
-- whose sound becomes which letter: l u the bar's, t h the zither's,
-- i e the drum's, r the flute's
local FROM = { 1, 1, 2, 2, 3, 3, 4 }
-- where they lie: the bar and the flute from the side, the zither and the
-- drum from above
local BAR_X, BAR_W, BAR_Y, BAR_H = 4, 24, 40, 5
local ZX0, ZX1, ZY0, ZY1, ZSLANT = 36, 60, 35, 51, 8
local DX, DY, DR = 80, 43, 8
local FX, FW, FY = 99, 26, 41
local HOLES = { 108, 111, 114, 117, 120, 123 }

local function ease(x) x = util.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end
local function lv(x) return util.clamp(math.floor(x + 0.5), 0, 15) end

-- the same scatter every time
local function hash(i, k)
  local h = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
  return h - math.floor(h)
end

-- how far an instrument is made (0-1); how long since it was played
-- (negative before); how it still rings (0-1)
local function made(i, t) return util.clamp((t - START[i]) / MAKE, 0, 1) end
local function played(i, t) return t - (START[i] + MAKE + REST) end
local function ring(i, t, tau)
  local a = played(i, t)
  return (a >= 0) and math.exp(-a / tau) or 0
end

local function z_left(y) return ZX0 + (y - ZY0) / (ZY1 - ZY0) * ZSLANT end
local function string_y(j) return ZY0 + 3 * j - 1 end

-- the bar: hollowed underneath, an arch in its middle, on its two felts;
-- struck, it bends as its first mode does, its ends against its middle
local function draw_bar(t, f)
  local m, a, r = made(1, t), played(1, t), ring(1, t, 0.35)
  screen.level(lv(3 * f))
  for _, u in ipairs({ 0.224, 0.776 }) do
    local x = math.floor(BAR_X + u * BAR_W)
    screen.rect(x, BAR_Y + BAR_H, 1, 1)
    screen.rect(x - 1, BAR_Y + BAR_H + 1, 3, 1)
  end
  screen.fill()
  for px = 0, BAR_W - 1 do
    local u = (px + 0.5) / BAR_W
    local arch = math.max(0, 1 - ((u - 0.5) / 0.32) ^ 2)
    local h = math.max(1, math.floor(BAR_H - 2.5 * m * arch + 0.5))
    local dy = 1.8 * r * math.sin(math.max(0, a) * 2 * math.pi * 4) * math.cos(2 * math.pi * (u - 0.5))
    local top = math.floor(BAR_Y - dy + 0.5)
    screen.level(lv((3 + 4 * math.min(1, m * 2) + 6 * r) * f))
    screen.rect(BAR_X + px, top, 1, h)
    screen.fill()
    -- its grain, in dashes
    if px % 5 < 3 then
      screen.level(lv((5 + 4 * math.min(1, m * 2) + 6 * r) * f))
      screen.rect(BAR_X + px, top + 2, 1, 1)
      screen.fill()
    end
  end
  -- the gouge passing under it, and its chips falling
  if m > 0 and m < 1 then
    screen.level(lv(10 * f))
    screen.rect(math.floor(BAR_X + BAR_W * (0.2 + 0.6 * m)), BAR_Y + BAR_H + 1, 1, 3)
    screen.fill()
  end
  for j = 1, 12 do
    local d = t - (START[1] + MAKE * (j - 1) / 12)
    if d > 0 and d < 0.5 then
      local x = BAR_X + BAR_W * (0.25 + 0.5 * hash(j, 1)) + (hash(j, 2) - 0.5) * 30 * d
      local y = BAR_Y + BAR_H - 1 - 12 * hash(j, 3) * d + 70 * d * d
      screen.level(lv(8 * (1 - d / 0.5) * f))
      screen.rect(math.floor(x), math.floor(y), 1, 1)
      screen.fill()
    end
  end
  -- the mallet, down on its middle and up again
  if a > -0.1 and a < 0.2 then
    local x = BAR_X + BAR_W / 2
    local y = (a < 0) and (BAR_Y - 2 + a * 100) or (BAR_Y - 2 - a * 40)
    screen.level(lv(12 * ((a < 0) and 1 or (1 - a / 0.2)) * f))
    screen.aa(1)
    screen.move(x + 1.5, y)
    screen.circle(x, y, 1.5)
    screen.fill()
    screen.move(x + 1, y - 1)
    screen.line(x + 5, y - 6)
    screen.stroke()
    screen.aa(0)
  end
end

local function zither_box()
  screen.move(ZX0, ZY0)
  screen.line(ZX1, ZY0)
  screen.line(ZX1, ZY1)
  screen.line(ZX0 + ZSLANT, ZY1)
  screen.close()
end

-- the zither: its box, its five strings strung one by one from the pegs,
-- longest at the top, then strummed
local function draw_zither(t, f)
  local a = played(2, t)
  screen.level(lv(2 * f))
  zither_box()
  screen.fill()
  screen.level(lv(5 * f))
  zither_box()
  screen.stroke()
  screen.aa(1)
  screen.level(0)
  screen.move(53.5, 43)
  screen.circle(51, 43, 2.5)
  screen.fill()
  screen.aa(0)
  for j = 1, 5 do
    local y = string_y(j)
    local xl, xr = z_left(y) + 2, ZX1 - 2
    local p = util.clamp((t - START[2] - (j - 1) * 0.05) / 0.1, 0, 1)
    if p > 0 then
      local aj = a - (j - 1) * 0.03
      local e = (aj > 0) and math.exp(-aj / 0.3) or 0
      local xe = xr - (xr - xl) * p
      screen.level(lv((5 + 9 * e) * f))
      screen.move(xr, y + 0.5)
      for x = xr - 2, xe, -2 do
        local s = (x - xl) / (xr - xl)
        screen.line(x, math.floor(y + 1.5 * e * math.sin(math.pi * s) * math.sin(aj * 2 * math.pi * 7 + j) + 0.5) + 0.5)
      end
      screen.line(xe, y + 0.5)
      screen.stroke()
      -- its peg, turned as it is strung
      screen.level(lv((6 + 9 * (1 - p)) * f))
      screen.rect(xr + 1, y, 1, 1)
      screen.fill()
    end
  end
end

-- the drum: its head, tauter as its six lugs are tightened one by one,
-- then struck in the middle, its rings running out to the rim
local function draw_drum(t, f)
  local m, a, r = made(3, t), played(3, t), ring(3, t, 0.3)
  screen.aa(1)
  screen.level(lv((1 + 2 * m + 5 * r) * f))
  screen.move(DX + DR, DY)
  screen.circle(DX, DY, DR)
  screen.fill()
  screen.level(lv((5 + 3 * r) * f))
  screen.move(DX + DR + 1, DY)
  screen.circle(DX, DY, DR + 1)
  screen.stroke()
  for q = 0, 1 do
    local rr = (a - q * 0.08) * 30
    if rr > 0.5 and rr < DR then
      screen.level(lv(12 * (1 - rr / DR) * f))
      screen.move(DX + rr, DY)
      screen.circle(DX, DY, rr)
      screen.stroke()
    end
  end
  screen.aa(0)
  for q = 0, 5 do
    local an = (q / 6 + 1 / 12) * 2 * math.pi
    local d = t - (START[3] + q * 0.05)
    local l = (d > 0) and (6 + 9 * math.exp(-d / 0.08)) or 3
    screen.level(lv(l * f))
    screen.rect(math.floor(DX + math.cos(an) * 11 - 0.5), math.floor(DY + math.sin(an) * 11 - 0.5), 2, 2)
    screen.fill()
  end
end

-- the flute: a tube, its window at the left; six holes drilled one by
-- one, then it is blown, and breath comes out of every hole
local function draw_flute(t, f)
  local a, r = played(4, t), ring(4, t, 0.4)
  screen.level(lv((4 + 5 * r) * f))
  screen.rect(FX, FY, FW, 4)
  screen.fill()
  screen.level(lv((7 + 6 * r) * f))
  screen.rect(FX, FY, FW, 1)
  screen.fill()
  screen.level(0)
  screen.rect(FX + 3, FY, 2, 1)
  screen.fill()
  for j, hx in ipairs(HOLES) do
    local d = t - (START[4] + (j - 1) * 0.045)
    if d > 0 then
      screen.level(0)
      screen.rect(hx, FY, 1, 2)
      screen.fill()
    end
    -- the drill, on it for a moment
    if d > -0.04 and d < 0.03 then
      screen.level(lv(11 * f))
      screen.rect(hx, FY - 5, 1, 4)
      screen.fill()
    end
    local b = a - j * 0.03
    if b > 0 and b < 0.5 then
      screen.level(lv(8 * (1 - b / 0.5) * f))
      screen.rect(math.floor(hx + math.sin(b * 20 + j) + 0.5), math.floor(FY - 2 - b * 24), 1, 1)
      screen.fill()
    end
  end
  -- the breath going in
  if a > -0.1 and a < 0.15 then
    screen.level(lv(7 * f))
    for k = 0, 2 do
      local x = FX - 6 + ((a + 0.1) * 40 + k * 2) % 6
      screen.rect(math.floor(x), FY + 1, 1, 1)
    end
    screen.fill()
  end
end

-- where a square of the title leaves its instrument from
local function source(i, n)
  local h1, h2 = hash(n, 1), hash(n, 2)
  if i == 1 then return BAR_X + h1 * (BAR_W - 3), BAR_Y end
  if i == 2 then
    local y = string_y(1 + math.floor(h2 * 5))
    return z_left(y) + 2 + h1 * (ZX1 - 4 - z_left(y)), y
  end
  if i == 3 then
    local an, rr = h1 * 2 * math.pi, h2 * (DR - 2)
    return DX + math.cos(an) * rr, DY + math.sin(an) * rr
  end
  return HOLES[1 + math.floor(h1 * 6)], FY - 2
end

local cells, x0
local function layout()
  if cells then return end
  cells = Title.cell_list(WORD, SC)
  x0 = math.floor(64 - Title.cells(WORD) * SC / 2)
  for n, c in ipairs(cells) do
    local i = FROM[c[3]]
    c.fx, c.fy = source(i, n)
    c.t = START[i] + MAKE + REST + 0.02 + hash(n, 3) * 0.14
  end
end

function S.draw(t)
  layout()
  screen.clear()
  screen.aa(0)
  screen.line_width(1)
  local fade = util.clamp(t / 0.15, 0, 1)
  if t > S.DUR - 0.4 then fade = util.clamp((S.DUR - t) / 0.4, 0, 1) end
  draw_bar(t, fade)
  draw_zither(t, fade)
  draw_drum(t, fade)
  draw_flute(t, fade)
  -- what they sound, flying up into the title
  for _, c in ipairs(cells) do
    local u = (t - c.t) / FLY
    if u > 0 then
      local tx, ty = x0 + c[1], TY + c[2]
      local x, y, sz, l = tx, ty, SC, 12 + 3 * math.exp(-(u - 1) * FLY / 0.12)
      if u < 1 then
        local e = ease(u)
        x = c.fx + (tx - c.fx) * e
        y = c.fy + (ty - c.fy) * e - math.sin(e * math.pi) * 10
        sz = (e < 0.35) and 1 or ((e < 0.7) and 2 or SC)
        l = 9 + 6 * e
      end
      screen.level(lv(l * fade))
      screen.rect(math.floor(x + 0.5), math.floor(y + 0.5), sz, sz)
      screen.fill()
    end
  end
  -- the line under it
  if t > SUB0 then
    screen.font_face(1)
    screen.font_size(8)
    screen.level(lv(util.clamp((t - SUB0) / 0.35, 0, 1) * 8 * fade))
    screen.move(64, 63)
    screen.text_center("shape it until it sings")
  end
end

-- the grid's columns ring one after the other, softly, from the bottom,
-- and fade with the opening
function S.grid(g, t, cols, rows)
  g:all(0)
  local f = util.clamp(S.DUR - t, 0, 1)
  for x = 1, cols do
    local a = t - (0.15 + (x - 1) * 1.6 / cols)
    if a > 0 then
      local glow = math.exp(-a / 0.4)
      local lit = math.floor(glow * rows + 0.5)
      for y = 1, rows do
        local l = (y == rows) and 2 or 0
        if rows + 1 - y <= lit then l = math.max(l, 2 + 4 * glow) end
        g:led(x, y, lv(l * f))
      end
    end
  end
  g:refresh()
end

return S
