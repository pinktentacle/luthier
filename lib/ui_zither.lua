-- luthier: the zither's workshop — its rack, its bench, the instrument
--
-- The rack: tops of five woods, strings of five kinds. The bench: the top,
-- free, to plane, scrape, brace, cut a soundhole in, and tune by its
-- Chladni figures — a speaker under it swept in frequency, sand dancing
-- off where it moves and gathering where it does not. The frame: the box
-- with its strings, tuned at the pegs.

local Zither = include "lib/zither"

local U = {}
local W

local z                                  -- the instrument in the frame
local bench = { top = nil }              -- a top on the bench
local rack = { shelf = 1, wood = 1, kind = 2, seeds = {}, cache = {} }
local cur = { si = 2, tool = 1, plane = 0.0001, sx = 0.3, sy = 0.175, bdir = 1, bpos = 0.2, hx = 0.18, hr = 0.03,
  freq = 60, speaker = false }
local sel, how, pluck_at = 1, 2, 0.15
local HOWS = { "finger", "plectrum", "hammer" }
local TOOLS = { "plane", "scraper", "brace", "soundhole", "sand" }
local glow = {}
local sand = {}
local tapped = nil
local last_peg = 0

-- ---------------------------------------------------------------- helpers

local function seed_new() return math.random(1, 2000000000) end

local function rack_top(wi)
  rack.seeds[wi] = rack.seeds[wi] or seed_new()
  local key = wi .. ":" .. rack.seeds[wi]
  if not rack.cache[key] then rack.cache[key] = Zither.new_top(wi, rack.seeds[wi]) end
  return rack.cache[key]
end

local function play(v, f, a, r, pan, send, vel, contact, click)
  W.send_modes(v, f, a, r, pan or 0, 0, send or 0)
  W.hit(v, vel, contact, click, 0)
end

local CONTACT = { finger = { 0.0028, 0.0 }, plectrum = { 0.0006, 0.05 }, hammer = { 0.0011, 0.03 } }

local function body_to_engine()
  local f, a, r = z:body_voice()
  W.send_body(f, a, r)
end

local function sprinkle()
  sand = {}
  for _ = 1, 340 do sand[#sand + 1] = { x = math.random(), y = math.random() } end
end

-- ---------------------------------------------------------------- playing

function U.has(i) return z.strings[i] ~= nil and z.top and z.glued end

function U.strike(i, u, vel, from_midi)
  if not U.has(i) then return end
  local p = u and (0.04 + 0.46 * (1 - u)) or pluck_at
  local n = W.nslots()
  local f, a, r = z:voice(i, n, p, HOWS[how])
  if #f == 0 then return end
  body_to_engine()
  local c = CONTACT[HOWS[how]]
  play(i, f, a, r, W.pan_of(i), 0.35, (vel or 0.8) * W.P("level"), c[1], c[2])
  glow[i] = { t = W.now(), ring = r[1], amp = vel or 0.8 }
  if not from_midi then W.midi_note(f[1], math.floor(math.min(127, (vel or 0.8) * 127))) end
end

function U.glow(i)
  local g = glow[i]
  if not g then return 0 end
  local v = g.amp * math.exp(-(W.now() - g.t) * 6.9 / math.max(0.2, g.ring))
  if v < 0.02 then glow[i] = nil return 0 end
  return v
end

function U.note_in(note, vel)
  local best, bd = nil, 1.5
  for i = 1, W.nslots() do
    if U.has(i) then
      local d = math.abs(W.note_of(z:f0(i, W.nslots())) - note)
      if d < bd then best, bd = i, d end
    end
  end
  if best then U.strike(best, nil, vel, true) end
end

-- ---------------------------------------------------------------- the rack

local function draw_rack()
  local shelf = rack.shelf
  if shelf == 1 then
    local w = Zither.WOODS[rack.wood]
    W.header("< " .. w.key .. " top >", nil)
    local t = rack_top(rack.wood)
    -- the board, seen from above, its grain along it
    local x0, y0, bw, bh = 20, 13, 88, 30
    screen.level(w.body - 2)
    screen.rect(x0, y0, bw, bh)
    screen.fill()
    screen.level(w.grain - 2)
    local s = t.seed % 7
    for yy = y0 + 2, y0 + bh - 2, 3 do
      for xx = x0, x0 + bw - 1, 2 do
        if math.sin(xx * 0.09 + yy * 0.7 + s) > 0.2 then screen.pixel(xx, yy) end
      end
    end
    screen.fill()
    local wob = 0
    if tapped and tapped.what == t and W.now() - tapped.t < 1 then
      local dt = W.now() - tapped.t
      wob = math.sin(dt * 30) * math.exp(-dt * 5) * 2
    end
    screen.level(math.min(15, w.grain + 2))
    screen.rect(x0 + 0.5, y0 + 0.5 + wob, bw - 1, bh - 1)
    screen.stroke()
    screen.level(10)
    screen.move(64, 52)
    screen.text_center(string.format("%.1f mm  %.2f g/cm3", w.h * 1000, w.rho / 1000))
    screen.level(4)
    screen.move(64, 61)
    screen.text_center(w.blurb)
  else
    local s = Zither.STRINGS[rack.kind]
    W.header("< " .. s.key .. " strings >", nil)
    -- a coil of it
    screen.aa(1)
    for k = 0, 5 do
      screen.level(math.max(1, s.look - k * 2))
      screen.circle(64, 28, 13 - k * 1.6)
      screen.stroke()
    end
    screen.aa(0)
    if rack.kind == cur.si then
      screen.level(15)
      screen.move(90, 28)
      screen.text("in use")
    end
    screen.level(10)
    screen.move(64, 52)
    screen.text_center(string.format("for %d N, breaks at %.1f GPa", s.T, s.smax / 1e9))
    screen.level(4)
    screen.move(64, 61)
    screen.text_center(s.blurb)
  end
end

local function rack_key(n)
  if rack.shelf == 1 then
    local t = rack_top(rack.wood)
    if n == 3 then
      local f, a, r = Zither.tap_voice(t, 0.3, 0.3)
      play(W.BENCH_VOICE, f, a, r, 0, 0, 0.8, 0.0015, 0.02)
      tapped = { what = t, t = W.now() }
    elseif n == 2 then
      if bench.top and not bench.top.cracked and not W.ask("ztake", "a top is on the bench: K2 again puts it aside") then return end
      bench.top = t
      rack.seeds[rack.wood] = nil
      rack.cache = {}
      sand = {}
      W.set_page(2)
      W.dirty()
      W.say("a " .. Zither.WOODS[t.wi].key .. " top on the bench")
    end
  else
    if n == 3 then
      -- how it sounds: an A3 on a plain board
      local tmp = Zither.new()
      tmp:string_it(1, 1, rack.kind, 220)
      tmp.strings[1].T = Zither.STRINGS[rack.kind].T
      local f, a, r = tmp:voice(1, 1, 0.15, "plectrum")
      play(W.BENCH_VOICE, f, a, r, 0, 0, 0.8, 0.0006, 0.04)
    elseif n == 2 then
      cur.si = rack.kind
      W.dirty()
      W.say(Zither.STRINGS[cur.si].key .. " for the next strings: K2 on the frame")
    end
  end
end

-- ---------------------------------------------------------------- the bench

local PX, PY, PW, PH = 2, 10, 84, 49   -- the top on the screen

local function to_px(x, y) return PX + x / Zither.BOX.a * PW, PY + y / Zither.BOX.b * PH end

-- which free mode the speaker is near, and how near (0..1)
local function resonance(plate)
  local md = plate:modes(8)
  local best, g = nil, 0
  for k, f in ipairs(md.f) do
    local q = 30
    local v = 1 / math.sqrt(1 + q * q * (cur.freq / f - f / cur.freq) ^ 2)
    if v > g then best, g = k, v end
  end
  return best, g
end

local function step_sand(plate)
  if not cur.speaker or #sand == 0 then return end
  local k, g = resonance(plate)
  if not k or g < 0.04 then
    for _, s in ipairs(sand) do
      s.x = math.max(0, math.min(1, s.x + (math.random() - 0.5) * 0.004))
      s.y = math.max(0, math.min(1, s.y + (math.random() - 0.5) * 0.004))
    end
    return
  end
  local Wf = plate:field(k, 60, 35)
  for _, s in ipairs(sand) do
    local a = math.max(1, math.min(60, math.floor(s.x * 60) + 1))
    local b = math.max(1, math.min(35, math.floor(s.y * 35) + 1))
    local v = math.abs(Wf[a][b])
    -- sand jumps where it moves, and settles where it does not
    local ga = math.abs(Wf[math.min(60, a + 1)][b]) - math.abs(Wf[math.max(1, a - 1)][b])
    local gb = math.abs(Wf[a][math.min(35, b + 1)]) - math.abs(Wf[a][math.max(1, b - 1)])
    local hop = v * g * 0.02
    s.x = math.max(0, math.min(1, s.x - ga * g * 0.03 + (math.random() - 0.5) * hop))
    s.y = math.max(0, math.min(1, s.y - gb * g * 0.05 + (math.random() - 0.5) * hop))
  end
end

local function draw_bench()
  local t = bench.top
  if not t then
    W.header("the bench", nil)
    screen.level(4)
    screen.move(64, 28)
    screen.text_center("no top on the bench")
    screen.level(3)
    screen.move(64, 40)
    screen.text_center("the rack has tops; K1+K2")
    screen.move(64, 48)
    screen.text_center("on the frame takes one off")
    return
  end
  local p = t.plate
  local w = Zither.WOODS[t.wi]
  local tool = TOOLS[cur.tool]
  local right
  if tool == "plane" then right = string.format("%.2f mm", cur.plane * 1000)
  elseif tool == "scraper" then right = string.format("%.1f mm", p.th[p:cell_of(cur.sx, cur.sy)][select(2, p:cell_of(cur.sx, cur.sy))] * 1000)
  elseif tool == "brace" then right = cur.bdir == 1 and "across" or "along"
  elseif tool == "soundhole" then right = string.format("r %d mm", math.floor(cur.hr * 1000 + 0.5))
  else right = string.format("%.1f Hz%s", cur.freq, cur.speaker and " on" or "") end
  W.header(tool, right)
  -- the top: darker where thinner, its grain along it
  for cx = 1, p.nx do
    for cy = 1, p.ny do
      local x0, y0 = to_px((cx - 1) / p.nx * Zither.BOX.a, (cy - 1) / p.ny * Zither.BOX.b)
      local x1, y1 = to_px(cx / p.nx * Zither.BOX.a, cy / p.ny * Zither.BOX.b)
      if not p:in_hole(cx, cy) then
        local lvl = math.max(1, math.floor(1 + (p.th[cx][cy] / w.h) * 4))
        screen.level(lvl)
        screen.rect(math.floor(x0), math.floor(y0), math.ceil(x1 - x0), math.ceil(y1 - y0))
        screen.fill()
      end
    end
  end
  screen.level(math.max(1, w.grain - 6))
  for yy = PY + 3, PY + PH - 2, 5 do
    for xx = PX, PX + PW - 1, 3 do screen.pixel(xx, yy) end
  end
  screen.fill()
  if p.hole then
    local hx, hy = to_px(p.hole.x, p.hole.y)
    screen.level(0)
    screen.aa(1)
    screen.circle(hx, hy, p.hole.r / Zither.BOX.a * PW)
    screen.fill()
    screen.level(6)
    screen.circle(hx, hy, p.hole.r / Zither.BOX.a * PW)
    screen.stroke()
    screen.aa(0)
  end
  screen.level(7)
  for _, br in ipairs(p.braces) do
    if br.dir == "across" then
      local x = to_px(br.pos, 0)
      for yy = PY, PY + PH - 1, 2 do screen.pixel(math.floor(x), yy) end
    else
      local _, y = to_px(0, br.pos)
      for xx = PX, PX + PW - 1, 2 do screen.pixel(xx, math.floor(y)) end
    end
  end
  screen.fill()
  screen.level(math.min(15, w.grain))
  screen.rect(PX + 0.5, PY + 0.5, PW - 1, PH - 1)
  screen.stroke()
  -- the sand
  if #sand > 0 then
    screen.level(13)
    for _, s in ipairs(sand) do
      local x, y = to_px(s.x * Zither.BOX.a, s.y * Zither.BOX.b)
      screen.pixel(math.floor(x), math.floor(y))
    end
    screen.fill()
  end
  -- the tool, where it would go
  if tool == "scraper" then
    local x, y = to_px(cur.sx, cur.sy)
    screen.level(15)
    screen.move(x - 3, y) screen.line(x - 1, y)
    screen.move(x + 1, y) screen.line(x + 3, y)
    screen.move(x, y - 3) screen.line(x, y - 1)
    screen.move(x, y + 1) screen.line(x, y + 3)
    screen.stroke()
  elseif tool == "brace" then
    screen.level(12)
    if cur.bdir == 1 then
      local x = to_px(cur.bpos * Zither.BOX.a, 0)
      screen.move(x, PY) screen.line(x, PY + PH)
    else
      local _, y = to_px(0, cur.bpos * Zither.BOX.b)
      screen.move(PX, y) screen.line(PX + PW, y)
    end
    screen.stroke()
  elseif tool == "soundhole" then
    local hx, hy = to_px(p.hole and p.hole.x or cur.hx, p.hole and p.hole.y or Zither.BOX.b / 2)
    screen.level(12)
    screen.aa(1)
    screen.circle(hx, hy, cur.hr / Zither.BOX.a * PW)
    screen.stroke()
    screen.aa(0)
  end
  -- the right column: the free top's modes, and how the box will sound
  local md = p:modes(8)
  local x = 90
  screen.level(6)
  screen.move(x, 16) screen.text(string.format("m2 %d", math.floor(md.f[2] + 0.5)))
  screen.move(x, 24) screen.text(string.format("m5 %d", math.floor(md.f[5] + 0.5)))
  local ring = 1200 * math.log(md.f[5] / md.f[2] / 2) / math.log(2)
  local good = math.abs(ring) <= 15
  screen.level(good and 15 or 10)
  screen.move(x, 32) screen.text(string.format("x%.2f", md.f[5] / md.f[2]))
  screen.move(x, 40) screen.text(good and "octave ok" or string.format("%+d c", math.floor(ring + 0.5)))
  if p.hole then
    local A = math.pi * p.hole.r ^ 2
    local V = Zither.BOX.a * Zither.BOX.b * Zither.BOX.depth
    local fa = 343 / (2 * math.pi) * math.sqrt(A / (V * (p:mean_thick() + 1.7 * p.hole.r)))
    -- the air in the box, through the hole: the deepest it can speak
    screen.level(6)
    screen.move(x, 50) screen.text(string.format("air %d", math.floor(fa + 0.5)))
    screen.level(10)
    screen.move(x, 58) screen.text("  " .. W.name_of(W.note_of(fa)))
  else
    screen.level(3)
    screen.move(x, 50) screen.text("no hole")
  end
  if p.cracked then
    screen.level(15)
    screen.move(PX + PW / 2, PY + PH / 2 + 3)
    screen.text_center("cracked")
  end
end

local function after(p)
  if p:thinnest() < 0.0012 then
    p.cracked = true
    bench.top.cracked = true
    W.tool(5, 0.15)
    W.say("it cracked: K1+K3 to throw it away", 3)
  end
  sand = (#sand > 0) and sand or {}
  W.dirty()
end

local function bench_key(n)
  local t = bench.top
  if not t then return end
  local p = t.plate
  if W.held[1] and n == 2 then
    if t.cracked then W.say("not a cracked top") return end
    if z.top and z.glued and not W.ask("glue", "the box has a top: K1+K2 again puts it aside") then return end
    z.top, z.glued = t, true
    z.bcache = nil
    bench.top = nil
    sand = {}
    W.set_page(3)
    W.dirty()
    W.say("glued on the box")
    return
  elseif W.held[1] and n == 3 then
    if W.ask("zscrap", "K1+K3 again: the top to the scrap bin") then
      bench.top = nil
      sand = {}
      W.dirty()
      W.say("thrown away")
    end
    return
  end
  if n == 3 then
    local f, a, r = Zither.tap_voice(t, cur.sx / Zither.BOX.a, cur.sy / Zither.BOX.b)
    play(W.BENCH_VOICE, f, a, r, 0, 0, 0.8, 0.0015, 0.02)
    return
  end
  if t.cracked then W.say("it is cracked") return end
  local tool = TOOLS[cur.tool]
  if tool == "plane" then
    p:plane(cur.plane)
    W.tool(2, 0.35)
    W.chips(PX, PX + PW, PY + 4, 16)
    after(p)
  elseif tool == "scraper" then
    p:scrape(cur.sx, cur.sy, 0.00015, 0.045)
    W.tool(3, 0.3)
    local x, y = to_px(cur.sx, cur.sy)
    W.chips(x - 3, x + 3, y, 6)
    after(p)
  elseif tool == "brace" then
    local pos = cur.bdir == 1 and cur.bpos * Zither.BOX.a or cur.bpos * Zither.BOX.b
    if p:brace(cur.bdir == 1 and "across" or "along", pos) then
      W.tool(6, 0.3)
      W.say("a brace glued " .. (cur.bdir == 1 and "across the grain" or "along it"))
      W.dirty()
    else
      W.say("six braces are enough")
    end
  elseif tool == "soundhole" then
    local ok = p:cut_hole(p.hole and p.hole.x or cur.hx, p.hole and p.hole.y or Zither.BOX.b / 2, cur.hr)
    if ok then W.tool(4, 0.6) W.dirty() W.say(string.format("a hole of %d mm", math.floor(cur.hr * 2000 + 0.5)))
    else W.say("a hole only grows") end
  elseif tool == "sand" then
    cur.speaker = not cur.speaker
    if cur.speaker and #sand == 0 then sprinkle() end
    if not cur.speaker then W.sweep(cur.freq, 0) end
    W.say(cur.speaker and "the speaker is on: E2 sweeps" or "the speaker is off")
  end
end

local function bench_enc(n, d)
  local t = bench.top
  if n == 1 then
    cur.tool = util.clamp(cur.tool + d, 1, #TOOLS)
    if TOOLS[cur.tool] ~= "sand" and cur.speaker then cur.speaker = false W.sweep(cur.freq, 0) end
    return
  end
  if not t then return end
  local tool = TOOLS[cur.tool]
  if tool == "plane" then
    if n == 3 then cur.plane = util.clamp(cur.plane + d * 0.00005, 0.00005, 0.0005) end
  elseif tool == "scraper" then
    if n == 2 then cur.sx = util.clamp(cur.sx + d * 0.01, 0, Zither.BOX.a)
    else cur.sy = util.clamp(cur.sy + d * 0.01, 0, Zither.BOX.b) end
  elseif tool == "brace" then
    if n == 2 then cur.bpos = util.clamp(cur.bpos + d * 0.02, 0.04, 0.96)
    else cur.bdir = util.clamp(cur.bdir + d, 1, 2) end
  elseif tool == "soundhole" then
    if n == 2 and not t.plate.hole then cur.hx = util.clamp(cur.hx + d * 0.01, 0.06, Zither.BOX.a - 0.06)
    elseif n == 3 then cur.hr = util.clamp(cur.hr + d * 0.002, 0.01, 0.07) end
  elseif tool == "sand" then
    if n == 2 then
      cur.freq = util.clamp(cur.freq * 2 ^ (d / (W.held[1] and 192 or 48)), 10, 1500)
    end
  end
end

-- ---------------------------------------------------------------- the frame

local BX0, BY0, BXW, BYH = 4, 11, 120, 44  -- the box on the screen

local function draw_frame()
  local n = W.nslots()
  local note = W.target(sel)
  local st = z.strings[sel]
  local left
  if not (z.top and z.glued) then
    left = "no top: K1+E1 to the rack"
  elseif st then
    local f = z:f0(sel, n)
    local c = W.cents(f, W.hz(note))
    left = string.format("%s  %s  %s", W.name_of(note), Zither.STRINGS[st.si].key,
      math.abs(c) <= 3 and "ok" or string.format("%+d", math.floor(c + 0.5)))
  else
    left = W.name_of(note) .. "  no string: K2"
  end
  W.header(left, nil)
  -- the box, from above: the top's wood, the soundhole, the bridge
  local top = z.top
  local w = top and Zither.WOODS[top.wi]
  if top and z.glued then
    screen.level(math.max(1, w.body - 6))
    screen.rect(BX0, BY0, BXW, BYH)
    screen.fill()
    screen.level(math.max(1, w.grain - 7))
    for yy = BY0 + 2, BY0 + BYH - 2, 4 do
      for xx = BX0, BX0 + BXW - 1, 4 do screen.pixel(xx + (yy % 3), yy) end
    end
    screen.fill()
    local p = top.plate
    if p.hole then
      screen.level(0)
      screen.aa(1)
      screen.circle(BX0 + p.hole.x / Zither.BOX.a * BXW, BY0 + p.hole.y / Zither.BOX.b * BYH, p.hole.r / Zither.BOX.a * BXW)
      screen.fill()
      screen.aa(0)
    end
  end
  screen.level(top and z.glued and 8 or 4)
  screen.rect(BX0 + 0.5, BY0 + 0.5, BXW - 1, BYH - 1)
  screen.stroke()
  -- the strings: from the pins at the left to the bridge, shorter as they rise
  for i = 1, n do
    local y = BY0 + 3 + (i - 0.5) / n * (BYH - 6)
    local L = z:length(i, n)
    local x0 = BX0 + 4
    local x1 = x0 + L / Zither.LONG * (BXW - 10)
    screen.level(i == sel and 12 or 4)
    screen.rect(x0 - 2, math.floor(y) - 1, 2, 2) -- the pin
    screen.fill()
    screen.level(6)
    screen.move(x1 + 0.5, y - 2) screen.line(x1 + 0.5, y + 2) -- the bridge
    screen.stroke()
    local s = z.strings[i]
    if s then
      local g = U.glow(i)
      local lvl = (i == sel) and 15 or math.max(2, Zither.STRINGS[s.si].look - 7)
      screen.level(math.min(15, lvl + math.floor(g * 6)))
      if g > 0.02 then
        local dt = W.now() - glow[i].t
        local amp = g * 2.2 * math.cos(dt * 2 * math.pi * 7)
        screen.move(x0, y)
        for k = 1, 12 do screen.line(x0 + (x1 - x0) * k / 12, y + amp * math.sin(math.pi * k / 12)) end
      else
        screen.move(x0, y + 0.5) screen.line(x1, y + 0.5)
      end
      screen.stroke()
      if i == sel then
        -- where it is plucked
        local px = x1 - pluck_at * (x1 - x0)
        screen.level(15)
        screen.pixel(math.floor(px), math.floor(y) - 2)
        screen.fill()
        if z:strain(i) > 0.9 then
          screen.level(15)
          screen.move(x1 + 4, y + 2)
          screen.text("!")
        end
      end
    elseif i == sel then
      screen.level(5)
      for xx = math.floor(x0), math.floor(x1), 3 do screen.pixel(xx, math.floor(y)) end
      screen.fill()
    end
  end
  screen.level(5)
  screen.move(1, 63)
  screen.text(HOWS[how])
  screen.move(127, 63)
  screen.text_right(pluck_at < 0.1 and "near the bridge" or (pluck_at > 0.4 and "the middle" or string.format("%d%% in", math.floor(pluck_at * 100))))
end

local function frame_key(n)
  local nn = W.nslots()
  if W.held[1] and n == 2 then
    if not (z.top and z.glued) then W.say("there is no top") return end
    if bench.top and not bench.top.cracked and not W.ask("unglue", "a top is on the bench: K1+K2 again puts it aside") then return end
    bench.top = z.top
    z.glued, z.top = false, nil
    z.bcache = nil
    W.set_page(2)
    W.dirty()
    W.say("the top is off, on the bench")
    return
  end
  if n == 3 then
    if not (z.top and z.glued) then W.say("no top yet: the rack has tops") return end
    if not z.strings[sel] then W.say("no string here: K2") return end
    U.strike(sel, nil, 0.8)
  elseif n == 2 then
    if not (z.top and z.glued) then W.set_page(1) rack.shelf = 1 W.say("the box needs a top") return end
    if z.strings[sel] and not W.ask("restring", "K2 again: a new " .. Zither.STRINGS[cur.si].key .. " string") then return end
    z:string_it(sel, nn, cur.si, W.hz(W.target(sel)))
    W.dirty()
    W.say(Zither.STRINGS[cur.si].key .. " strung: E3 turns the peg")
  end
end

local function frame_enc(n, d)
  local nn = W.nslots()
  if W.held[1] and n == 2 then
    pluck_at = util.clamp(pluck_at + d * 0.02, 0.04, 0.5)
    return
  end
  if n == 1 then
    how = util.clamp(how + d, 1, #HOWS)
    W.say(HOWS[how])
  elseif n == 2 then
    sel = util.clamp(sel + d, 1, nn)
  elseif n == 3 then
    if not z.strings[sel] then return end
    local r = z:tune(sel, d * (W.held[1] and 1 or 5))
    if r == "snap" then
      W.tool(5, 0.2)
      glow[sel] = nil
      W.say("snap! too tight: K2 for a new one", 3)
    else
      if z:strain(sel) > 0.9 then W.say("it is very tight") end
      -- you hear it as you turn
      if W.now() - last_peg > 0.45 then
        last_peg = W.now()
        U.strike(sel, nil, 0.45, true)
      end
    end
    W.dirty()
  end
end

-- ---------------------------------------------------------------- the module

function U.init(w)
  W = w
  z = Zither.new()
end

function U.draw(page)
  if page == 1 then draw_rack()
  elseif page == 2 then
    if bench.top then step_sand(bench.top.plate) end
    -- the speaker: a tone, louder at a resonance
    if cur.speaker and bench.top then
      local _, g = resonance(bench.top.plate)
      W.sweep(cur.freq, 0.05 + 0.25 * g)
    end
    draw_bench()
  else draw_frame() end
end

function U.enc(page, n, d)
  if page == 1 then
    if n == 3 then rack.shelf = util.clamp(rack.shelf + d, 1, 2)
    elseif n == 2 then
      if rack.shelf == 1 then rack.wood = util.clamp(rack.wood + d, 1, #Zither.WOODS)
      else rack.kind = util.clamp(rack.kind + d, 1, #Zither.STRINGS) end
    end
  elseif page == 2 then bench_enc(n, d)
  else frame_enc(n, d) end
end

function U.key(page, n, z_)
  if z_ == 0 then return end
  if page == 1 then rack_key(n)
  elseif page == 2 then bench_key(n)
  else frame_key(n) end
end

-- the speaker stops when you leave the bench
function U.leave()
  if cur.speaker then cur.speaker = false W.sweep(cur.freq, 0) end
end

function U.dump()
  return { z = z:dump(), bench = bench.top and { wi = bench.top.wi, seed = bench.top.seed, plate = bench.top.plate:dump(),
    cracked = bench.top.cracked } or nil, si = cur.si, sel = sel, how = how, pluck = pluck_at, seeds = rack.seeds }
end

function U.load(d)
  if not d then return end
  z = Zither.load(d.z)
  bench.top = nil
  if d.bench then
    bench.top = Zither.new_top(d.bench.wi, d.bench.seed or 0)
    bench.top.plate:load(d.bench.plate)
    bench.top.cracked = d.bench.cracked
    bench.top.plate.cracked = d.bench.cracked
  end
  cur.si = d.si or cur.si
  sel = d.sel or 1
  how = d.how or 2
  pluck_at = d.pluck or 0.15
  rack.seeds = d.seeds or {}
  rack.cache = {}
end

function U.clamp_sel() sel = util.clamp(sel, 1, W.nslots()) end

-- the workshop's own zither: a spruce top with two braces across and a
-- soundhole, nylon strings tuned to their notes
function U.demo()
  z = Zither.new()
  local t = Zither.new_top(1, 0)
  t.plate:brace("across", 0.2)
  t.plate:brace("across", 0.4)
  t.plate:cut_hole(0.18, Zither.BOX.b / 2, 0.045)
  z.top, z.glued = t, true
  local n = W.nslots()
  for i = 1, n do
    local f = W.hz(W.target(i))
    local st = z:string_it(i, n, 2, f)
    st.T = z:mu(st) * (2 * z:length(i, n) * f) ^ 2
  end
  cur.si = 2
end

function U.clear()
  z = Zither.new()
end

return U
