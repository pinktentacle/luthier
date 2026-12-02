-- luthier: the drums' workshop — shells and heads, the bench, the set
--
-- The rack: shells of four kinds in three sizes, heads of four skins. The
-- bench: a drum seen from above, its six lugs to turn one by one, tapping
-- near each until the beating stops; a paste to lay at the centre; a pad of
-- gel to damp it. The frame: the drums in a row, to play.

local Drum = include "lib/drum"

local U = {}
local W

local drums = {}                    -- drums[i] = Drum or nil
local bench = { drum = nil, slot = nil }
local rack = { shelf = 1, item = 4, head = 3 }
local cur = { tool = 1, lug = 1, gel_r = 0.8, gel_th = 0 }
local sel, stick, strike_r = 1, 1, 0.65
local STICKS = {
  { name = "hand", contact = 0.0022, click = 0.0, slap = 0.25 },
  { name = "soft mallet", contact = 0.0050, click = 0.0, slap = 0.0 },
  { name = "stick", contact = 0.0006, click = 0.06, slap = 0.0 },
}
local TOOLS = { "lugs", "all lugs", "paste", "gel", "head" }
local glow = {}
local shown = nil   -- a mode shown on the head after a tap: { m, n, t }
local PLAY_ANGLE = 0.3

local function shells_count() return #Drum.SHELLS * 3 end
local function item_shell(k) return math.floor((k - 1) / 3) + 1, (k - 1) % 3 + 1 end

local function play(v, f, a, r, pan, vel, s)
  W.send_modes(v, f, a, r, pan or 0, 0, 0)
  W.hit(v, vel, s.contact, s.click, s.slap)
end

-- the low mode that rings loudest for a strike, to draw its nodal lines;
-- a tap near a lug shows (1,1), the one whose split the drummer listens for
local function loudest(d, rs, th, near_lug)
  local best, ba = nil, 0
  for _, x in ipairs(d:modes()) do
    if near_lug then
      if x.m == 1 and x.n == 1 then return x end
    elseif x.m <= 2 and x.n <= 2 then
      local s = math.abs(Drum.besselj(x.m, Drum.J[x.m][x.n] * rs))
      if s > ba then best, ba = x, s end
    end
  end
  return best
end

-- ---------------------------------------------------------------- playing

function U.has(i) return drums[i] ~= nil end

function U.strike(i, u, vel, from_midi)
  local d = drums[i]
  if not d then return end
  local rs = u and (0.05 + 0.9 * u) or strike_r
  local f, a, r = d:voice(rs, PLAY_ANGLE)
  if #f == 0 then return end
  local s = STICKS[stick]
  local sl = { contact = s.contact, click = s.click, slap = s.slap * rs }
  play(i, f, a, r, W.pan_of(i), (vel or 0.8) * W.P("level"), sl)
  glow[i] = { t = W.now(), ring = r[1], amp = vel or 0.8 }
  if not from_midi then W.midi_note(d:pitch(), math.floor(math.min(127, (vel or 0.8) * 127))) end
end

function U.glow(i)
  local g = glow[i]
  if not g then return 0 end
  local v = g.amp * math.exp(-(W.now() - g.t) * 6.9 / math.max(0.15, g.ring))
  if v < 0.02 then glow[i] = nil return 0 end
  return v
end

function U.note_in(note, vel)
  local best, bd = nil, 1.5
  for i = 1, W.nslots() do
    if drums[i] then
      local dd = math.abs(W.note_of(drums[i]:pitch()) - note)
      if dd < bd then best, bd = i, dd end
    end
  end
  if best then U.strike(best, nil, vel, true) end
end

-- ---------------------------------------------------------------- drawing a drum

-- a head from above at (cx, cy), radius R
local function draw_head(d, cx, cy, R, opts)
  local h = Drum.HEADS[d.hi]
  screen.aa(1)
  screen.level(math.max(1, h.look - 7 + (opts.bright or 0)))
  screen.circle(cx, cy, R)
  screen.fill()
  screen.level(math.min(15, h.look + (opts.bright or 0)))
  screen.circle(cx, cy, R)
  screen.stroke()
  if d.paste > 0 then
    screen.level(0)
    screen.circle(cx, cy, math.max(1, R * 0.32 * math.sqrt(d.paste)))
    screen.fill()
    screen.level(3)
    screen.circle(cx, cy, math.max(1, R * 0.32 * math.sqrt(d.paste)))
    screen.stroke()
  end
  if d.gel then
    local gx = cx + math.cos(d.gel.th) * d.gel.r * R
    local gy = cy + math.sin(d.gel.th) * d.gel.r * R
    screen.level(4)
    screen.circle(gx, gy, math.max(1.5, R * 0.1))
    screen.fill()
  end
  -- the lugs
  for k = 1, Drum.LUGS do
    local a = (k - 1) / Drum.LUGS * 2 * math.pi
    local lx, ly = cx + math.cos(a) * (R + 2), cy + math.sin(a) * (R + 2)
    local hot = opts.lug == k
    screen.level(hot and 15 or 7)
    screen.rect(math.floor(lx) - 1, math.floor(ly) - 1, 2, 2)
    screen.fill()
    if opts.tension then
      -- each lug's tension, as a tick outward
      local t = d.lugs[k] / Drum.HEADS[d.hi].tmax
      local len = 2 + t * 9
      screen.level(hot and 15 or 5)
      screen.move(cx + math.cos(a) * (R + 4), cy + math.sin(a) * (R + 4))
      screen.line(cx + math.cos(a) * (R + 4 + len), cy + math.sin(a) * (R + 4 + len))
      screen.stroke()
    end
  end
  screen.aa(0)
end

-- the nodal lines of mode (m, n): m diameters, n - 1 circles
local function draw_nodal(m, n, cx, cy, R, axis, level)
  screen.aa(1)
  screen.level(level)
  for k = 0, m - 1 do
    local a = axis + (k + 0.5) / m * math.pi
    screen.move(cx - math.cos(a) * R, cy - math.sin(a) * R)
    screen.line(cx + math.cos(a) * R, cy + math.sin(a) * R)
  end
  screen.stroke()
  for k = 1, n - 1 do
    screen.circle(cx, cy, R * Drum.J[m][k] / Drum.J[m][n])
    screen.stroke()
  end
  screen.aa(0)
end

-- ---------------------------------------------------------------- the rack

local function rack_shell(k)
  local si, size = item_shell(k)
  return Drum.new(si, size, rack.head)
end

local function draw_rack()
  if rack.shelf == 1 then
    local si, size = item_shell(rack.item)
    local s = Drum.SHELLS[si]
    W.header("< " .. s.key .. " " .. ({ "small", "medium", "large" })[size] .. " >", nil)
    -- the shell from the side
    local D = s.sizes[size]
    local w = math.floor(D / 0.75 * 70)
    local x0 = 64 - w / 2
    local hgt = math.floor(math.min(30, 6 + s.depth / 0.45 * 24))
    screen.level(7)
    if s.air == "goblet" then
      screen.move(x0, 16) screen.line(x0 + w, 16)
      screen.line(x0 + w * 0.68, 16 + hgt * 0.55) screen.line(x0 + w * 0.8, 16 + hgt)
      screen.line(x0 + w * 0.2, 16 + hgt) screen.line(x0 + w * 0.32, 16 + hgt * 0.55)
      screen.close()
      screen.fill()
    elseif s.air == "kettle" then
      screen.aa(1)
      screen.move(x0, 16) screen.line(x0 + w, 16)
      screen.curve(x0 + w, 16 + hgt, x0, 16 + hgt, x0, 16)
      screen.fill()
      screen.aa(0)
    else
      screen.rect(x0, 16, w, hgt)
      screen.fill()
      screen.level(10)
      for yy = 18, 16 + hgt - 2, 4 do screen.move(x0, yy) screen.line(x0 + w, yy) end
      screen.stroke()
    end
    screen.level(13)
    screen.move(x0 - 1, 15.5) screen.line(x0 + w + 1, 15.5)
    screen.stroke()
    screen.level(10)
    screen.move(64, 52)
    screen.text_center(string.format("%d cm across, %d cm deep", math.floor(D * 100 + 0.5), math.floor(s.depth * 100 + 0.5)))
    screen.level(4)
    screen.move(64, 61)
    screen.text_center(s.blurb)
  else
    local h = Drum.HEADS[rack.head]
    W.header("< " .. h.key .. " head >", nil)
    screen.aa(1)
    screen.level(math.max(1, h.look - 6))
    screen.circle(64, 29, 15)
    screen.fill()
    screen.level(h.look)
    screen.circle(64, 29, 15)
    screen.stroke()
    screen.aa(0)
    screen.level(15)
    screen.move(92, 29)
    screen.text("in use")
    screen.level(10)
    screen.move(64, 52)
    screen.text_center(string.format("%.2f kg/m2, up to %d N/m", h.sigma, h.tmax))
    screen.level(4)
    screen.move(64, 61)
    screen.text_center(h.blurb)
  end
end

local function rack_key(n)
  if rack.shelf == 1 then
    local d = rack_shell(rack.item)
    for k = 1, Drum.LUGS do d.lugs[k] = Drum.HEADS[d.hi].tmax * 0.5 end
    if n == 3 then
      local f, a, r = d:voice(0.6, PLAY_ANGLE)
      play(W.BENCH_VOICE, f, a, r, 0, 0.8, STICKS[1])
    elseif n == 2 then
      if bench.drum and not W.ask("dtake", "a drum is on the bench: K2 again puts it aside") then return end
      local si, size = item_shell(rack.item)
      bench.drum = Drum.new(si, size, rack.head)
      bench.slot = sel
      cur.lug = 1
      W.set_page(2)
      W.dirty()
      W.say("a " .. Drum.SHELLS[si].key .. " with a " .. Drum.HEADS[rack.head].key .. " head, slack: tune its lugs")
    end
  else
    if n == 3 then
      local d = Drum.new(2, 2, rack.head)
      for k = 1, Drum.LUGS do d.lugs[k] = Drum.HEADS[rack.head].tmax * 0.5 end
      local f, a, r = d:voice(0.6, PLAY_ANGLE)
      play(W.BENCH_VOICE, f, a, r, 0, 0.8, STICKS[3])
    elseif n == 2 then
      W.say(Drum.HEADS[rack.head].key .. " for the next drum (the bench's: the head tool)")
      W.dirty()
    end
  end
end

-- ---------------------------------------------------------------- the bench

local HCX, HCY, HR = 38, 36, 21

local function draw_bench()
  local d = bench.drum
  if not d then
    W.header("the bench", nil)
    screen.level(4)
    screen.move(64, 30)
    screen.text_center("no drum on the bench")
    screen.level(3)
    screen.move(64, 42)
    screen.text_center("the rack has shells, or K2")
    screen.move(64, 50)
    screen.text_center("on a drum of the set")
    return
  end
  local tool = TOOLS[cur.tool]
  local right
  if tool == "lugs" then right = string.format("lug %d  %d N/m", cur.lug, math.floor(d.lugs[cur.lug] + 0.5))
  elseif tool == "all lugs" then right = string.format("%d N/m", math.floor((d:tension()) + 0.5))
  elseif tool == "paste" then right = string.format("%.1f layers", d.paste * 10)
  elseif tool == "gel" then right = d.gel and "on" or "none"
  else right = Drum.HEADS[rack.head].key end
  W.header(tool, right)
  draw_head(d, HCX, HCY, HR, { lug = tool == "lugs" and cur.lug or nil, tension = true })
  if tool == "gel" then
    local gx = HCX + math.cos(cur.gel_th) * cur.gel_r * HR
    local gy = HCY + math.sin(cur.gel_th) * cur.gel_r * HR
    screen.level(15)
    screen.aa(1)
    screen.circle(gx, gy, HR * 0.1 + 1)
    screen.stroke()
    screen.aa(0)
  end
  if shown and W.now() - shown.t < 1.6 then
    local a = 1 - (W.now() - shown.t) / 1.6
    draw_nodal(shown.m, shown.n, HCX, HCY, HR, shown.axis or 0, math.max(1, math.floor(15 * a)))
  end
  -- the tuner, in the right column
  local x = 72
  local note = W.target(bench.slot or sel)
  local f = d:pitch()
  local c = W.cents(f, W.hz(note))
  screen.level(6)
  screen.move(x, 16) screen.text("pitch " .. W.name_of(W.note_of(f)))
  screen.level(math.abs(c) <= 5 and 15 or 10)
  screen.move(x, 24) screen.text(math.abs(c) <= 5 and ("on " .. W.name_of(note)) or string.format("%+d c to %s", math.floor(c + 0.5), W.name_of(note)))
  local sp = d:split()
  screen.level(sp <= 3 and 15 or 10)
  screen.move(x, 34) screen.text(sp <= 3 and "even" or string.format("uneven %d c", math.floor(sp + 0.5)))
  if d.paste > 0 then
    local e2, e3 = d:harmonicity()
    local ok = math.abs(e2) < 12 and math.abs(e3) < 12
    screen.level(ok and 15 or 10)
    screen.move(x, 44) screen.text(ok and "in harmony" or string.format("%+d %+d c", math.floor(e2 + 0.5), math.floor(e3 + 0.5)))
  end
  local strain = d:strain()
  screen.level(strain > 0.9 and 15 or 4)
  screen.move(x, 54) screen.text(strain > 0.9 and "very tight!" or string.format("tension %d%%", math.floor(strain * 100)))
end

local function tap_bench(rs, th, near_lug)
  local d = bench.drum
  local f, a, r = d:voice(rs, th)
  play(W.BENCH_VOICE, f, a, r, 0, 0.75, STICKS[3])
  local m = loudest(d, rs, th, near_lug)
  if m then shown = { m = m.m, n = m.n, axis = m.axis, t = W.now() } end
end

local function bench_key(n)
  local d = bench.drum
  if not d then return end
  if W.held[1] and n == 2 then
    local tool = TOOLS[cur.tool]
    if tool == "paste" then
      d.paste = math.max(0, d.paste - 0.1)
      W.tool(3, 0.3)
      W.say("a layer scraped off")
      W.dirty()
      return
    elseif tool == "gel" then
      d.gel = nil
      W.say("the gel is off")
      W.dirty()
      return
    end
    local i = bench.slot or sel
    if drums[i] and not W.ask("dhang", "that place has a drum: K1+K2 again puts it aside") then return end
    drums[i] = d
    bench.drum, bench.slot = nil, nil
    sel = i
    W.set_page(3)
    W.dirty()
    W.say("in the set: " .. W.name_of(W.target(i)))
    U.strike(i, nil, 0.7)
    return
  elseif W.held[1] and n == 3 then
    if W.ask("dscrap", "K1+K3 again: the drum to the scrap heap") then
      bench.drum, bench.slot = nil, nil
      W.dirty()
      W.say("thrown away")
    end
    return
  end
  local tool = TOOLS[cur.tool]
  if n == 3 then
    if tool == "lugs" then
      tap_bench(0.82, (cur.lug - 1) / Drum.LUGS * 2 * math.pi, true)
    else
      tap_bench(0.35, PLAY_ANGLE)
    end
    return
  end
  if tool == "paste" then
    if d.paste >= 1.6 then W.say("there is no room for more") return end
    d.paste = d.paste + 0.1
    W.tool(3, 0.25)
    W.say(string.format("a layer of paste: %d", math.floor(d.paste * 10 + 0.5)))
    W.dirty()
  elseif tool == "gel" then
    d.gel = { r = cur.gel_r, th = cur.gel_th }
    W.say("a pad of gel")
    W.dirty()
  elseif tool == "head" then
    if not W.ask("rehead", "K2 again: a new " .. Drum.HEADS[rack.head].key .. " head (slack)") then return end
    local nd = Drum.new(d.si, d.size, rack.head)
    bench.drum = nd
    W.dirty()
    W.say("a new head, slack")
  else
    W.say("E3 turns the lug, K3 taps near it")
  end
end

local function check_split(d)
  if d:strain() > 1 then
    W.tool(5, 0.15)
    bench.drum = nil
    W.say("the head split: too tight", 3)
    return true
  end
  return false
end

local function bench_enc(n, d)
  local dr = bench.drum
  if n == 1 then cur.tool = util.clamp(cur.tool + d, 1, #TOOLS) return end
  if not dr then return end
  local tool = TOOLS[cur.tool]
  local step = W.held[1] and 0.003 or 0.015
  if tool == "lugs" then
    if n == 2 then cur.lug = (cur.lug - 1 + d) % Drum.LUGS + 1
    else
      dr.lugs[cur.lug] = math.max(50, dr.lugs[cur.lug] * (1 + d * step))
      if not check_split(dr) then W.tool(6, 0.06) end
    end
  elseif tool == "all lugs" then
    if n == 3 then
      for k = 1, Drum.LUGS do dr.lugs[k] = math.max(50, dr.lugs[k] * (1 + d * step)) end
      check_split(dr)
    end
  elseif tool == "gel" then
    if n == 2 then cur.gel_th = (cur.gel_th + d * math.pi / 12) % (2 * math.pi)
    else cur.gel_r = util.clamp(cur.gel_r + d * 0.05, 0, 0.92) end
  end
  W.dirty()
end

-- ---------------------------------------------------------------- the frame

local function draw_frame()
  local n = W.nslots()
  local note = W.target(sel)
  local d = drums[sel]
  local left
  if d then
    local c = W.cents(d:pitch(), W.hz(note))
    left = string.format("%s  %s  %s", W.name_of(note), Drum.SHELLS[d.si].key, math.abs(c) <= 5 and "ok" or string.format("%+d", math.floor(c + 0.5)))
  elseif bench.drum and bench.slot == sel then
    left = W.name_of(note) .. "  on the bench"
  else
    left = W.name_of(note) .. "  empty: K2"
  end
  W.header(left, nil)
  -- the drums as large as they are: one row, or two staggered when many
  local sw = 120 / n
  local two = n >= 6
  local rmax = two and math.min(sw * 0.95, 11) or math.min(sw / 2 - 2, 20)
  local big = 0.01
  for i = 1, n do if drums[i] then big = math.max(big, drums[i]:radius()) end end
  for i = 1, n do
    local cx = 4 + (i - 0.5) * sw
    local cy = two and ((i % 2 == 1) and 24 or 44) or 33
    local dd = drums[i]
    if dd then
      local R = math.max(3, rmax * dd:radius() / big)
      local g = U.glow(i)
      draw_head(dd, cx, cy, R, { bright = (i == sel and 2 or 0) + math.floor(g * 5) })
      if i == sel then
        -- where it will be struck
        local sr = (0.05 + 0.9 * ((strike_r - 0.05) / 0.9)) * R
        screen.level(15)
        screen.pixel(math.floor(cx + math.cos(PLAY_ANGLE) * sr), math.floor(cy + math.sin(PLAY_ANGLE) * sr))
        screen.fill()
        screen.level(12)
        screen.move(cx - R, cy - R - 3) screen.line(cx + R, cy - R - 3)
        screen.stroke()
      end
      if g > 0.05 then
        screen.aa(1)
        screen.level(math.floor(3 + g * 8))
        screen.circle(cx, cy, R + 1 + (1 - g) * 4)
        screen.stroke()
        screen.aa(0)
      end
    else
      local R = math.max(3, math.min(rmax, 10))
      screen.level(i == sel and 8 or 2)
      for k = 0, 15 do
        local a = k / 16 * 2 * math.pi
        screen.pixel(math.floor(cx + math.cos(a) * R), math.floor(cy + math.sin(a) * R))
      end
      screen.fill()
    end
  end
  screen.level(5)
  screen.move(1, 63)
  screen.text(STICKS[stick].name)
  screen.move(127, 63)
  screen.text_right(strike_r < 0.25 and "the centre" or (strike_r > 0.85 and "the rim" or string.format("%d%% out", math.floor(strike_r * 100))))
end

local function frame_key(n)
  if n == 3 then
    if drums[sel] then U.strike(sel, nil, 0.8) else W.say("no drum here: K2") end
  elseif n == 2 then
    if not drums[sel] then W.set_page(1) W.say("choose a shell for " .. W.name_of(W.target(sel))) return end
    if bench.drum and not W.ask("dbench", "a drum is on the bench: K2 again puts it aside") then return end
    bench.drum, bench.slot = drums[sel], sel
    drums[sel] = nil
    W.set_page(2)
    W.dirty()
    W.say("on the bench")
  end
end

local function frame_enc(n, d)
  if n == 1 then stick = util.clamp(stick + d, 1, #STICKS) W.say(STICKS[stick].name)
  elseif n == 2 then sel = util.clamp(sel + d, 1, W.nslots())
  else strike_r = util.clamp(strike_r + d * 0.05, 0.05, 0.95) end
end

-- ---------------------------------------------------------------- the module

function U.init(w) W = w end

function U.draw(page)
  if page == 1 then draw_rack() elseif page == 2 then draw_bench() else draw_frame() end
end

function U.enc(page, n, d)
  if page == 1 then
    if n == 3 then rack.shelf = util.clamp(rack.shelf + d, 1, 2)
    elseif n == 2 then
      if rack.shelf == 1 then rack.item = util.clamp(rack.item + d, 1, shells_count())
      else rack.head = util.clamp(rack.head + d, 1, #Drum.HEADS) end
    end
  elseif page == 2 then bench_enc(n, d)
  else frame_enc(n, d) end
end

function U.key(page, n, z)
  if z == 0 then return end
  if page == 1 then rack_key(n) elseif page == 2 then bench_key(n) else frame_key(n) end
end

function U.leave() end

function U.dump()
  local ds = {}
  for i, d in pairs(drums) do ds[#ds + 1] = { i = i, d = d:dump() } end
  return { drums = ds, bench = bench.drum and { d = bench.drum:dump(), slot = bench.slot } or nil,
    sel = sel, stick = stick, strike = strike_r, head = rack.head }
end

function U.load(t)
  if not t then return end
  drums = {}
  for _, x in ipairs(t.drums or {}) do drums[x.i] = Drum.load(x.d) end
  bench.drum, bench.slot = nil, nil
  if t.bench then bench.drum = Drum.load(t.bench.d) bench.slot = t.bench.slot end
  sel = t.sel or 1
  stick = t.stick or 1
  strike_r = t.strike or 0.65
  rack.head = t.head or 3
end

function U.clamp_sel() sel = util.clamp(sel, 1, W.nslots()) end

-- the workshop's own: a tabla tarang, a tabla for each note, pasted and even
function U.demo()
  drums = {}
  local n = W.nslots()
  for i = 1, n do
    local ft = W.hz(W.target(i))
    for size = 3, 1, -1 do
      local d = Drum.new(5, size, 1)
      d.paste = 1.0
      for k = 1, Drum.LUGS do d.lugs[k] = 1000 end
      local T = 1000 * (ft / d:pitch()) ^ 2
      if T < Drum.HEADS[1].tmax * 0.8 then
        for k = 1, Drum.LUGS do d.lugs[k] = T end
        drums[i] = d
        break
      end
    end
  end
end

function U.clear()
  drums = {}
end

return U
