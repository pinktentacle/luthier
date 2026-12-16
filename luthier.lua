-- luthier
-- make an instrument: bars,
-- a zither, drums, a flute
--
-- PARAMETERS > the workshop makes
-- chooses which; each keeps
-- its own rack, bench and frame
--
-- the frame (the instrument)
--   E2 a bar   K3 strike it
--   E3 where   E1 the mallet
--   K2 work on that bar
--   hold K1: a hand on the bars
-- the rack
--   E2 the material  E3 the size
--   K3 tap   K2 take it
-- the bench
--   E1 the tool  E2 where
--   E3 how much (K1+E3 width)
--   K2 cut   K3 tap
--   K1+K2 hang it in the frame
--   K1+K3 throw it away
-- K1+E1: rack / bench / frame

engine.name = "Luthier"

local textentry = require "textentry"
local fileselect = require "fileselect"
local MATS = include "lib/materials"
local Bar = include "lib/bar"
local DEMO = include "lib/demo"
local ZU = include "lib/ui_zither"
local DU = include "lib/ui_drums"
local WU = include "lib/ui_winds"
local Splash = include "lib/splash"

-- which workshop: 1 bars (this file), 2 a zither, 3 drums, 4 winds (their modules)
local FAMILIES = { "bars", "a zither", "drums", "a flute" }
local function family() return params:get("family") end
local function module()
  local f = family()
  return (f == 2 and ZU) or (f == 3 and DU) or (f == 4 and WU) or nil
end

local DATA = _path.data .. "luthier/"
local STATE = DATA .. "workshop.lua"
local FPS = 20
local MAX_SLOTS = 15
local BENCH_VOICE = 16

local PAGES = { "rack", "bench", "frame" }
local TOOLS = { "saw", "plane", "gouge", "drill", "resonator" }
local WIDTHS = { 0.06, 0.12, 0.22, 0.4, 0.65 }
local WIDTH_NAMES = { "narrow", "small", "medium", "wide", "an arch" }
local RES_KINDS = { "none", "tube", "gourd" }
local MALLETS = {
  { name = "yarn", contact = 0.0045, click = 0.0, gain = 1.5 },
  { name = "rubber", contact = 0.0018, click = 0.015, gain = 1.1 },
  { name = "plastic", contact = 0.0008, click = 0.04, gain = 0.9 },
  { name = "brass", contact = 0.0003, click = 0.07, gain = 0.75 },
}
local STYLES = { "marimba 1:4:10", "xylophone 1:3:6", "free" }
local STYLE_RATIOS = { { 4, 10 }, { 3, 6 }, {} }
local SCALES = {
  { "major", { 0, 2, 4, 5, 7, 9, 11 } },
  { "minor", { 0, 2, 3, 5, 7, 8, 10 } },
  { "major pentatonic", { 0, 2, 4, 7, 9 } },
  { "minor pentatonic", { 0, 3, 5, 7, 10 } },
  { "dorian", { 0, 2, 3, 5, 7, 9, 10 } },
  { "whole tone", { 0, 2, 4, 6, 8, 10 } },
  { "chromatic", { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 } },
}

local page = 3
local sel = 1
local slots = {}             -- slots[i] = { bar = Bar or nil }
local bench = { bar = nil, slot = nil }
local rack = { mi = 1, size = 2, seeds = {}, cache = {} }
local tool = 3
local cur = { x = 0.2, sx = 0.2, plane = 0.0003, gouge = 0.0015, width = 3 }
local mallet = 2
local strike = 0.1           -- 0 the middle of the bar .. 1 its end
local held = { false, false, false }
local message, message_until = nil, 0
local confirm = { what = nil, untill = 0 }
local now = 0
local dirty_state = false
local anim = { tap = nil, chips = {}, offcut = nil, crack = nil, glow = {}, mallet = nil }
local g = grid.connect()
-- the grid's keys across and down: 8 x 8, 16 x 8 or 16 x 16
local function grid_size()
  local c, r = g.cols or 0, g.rows or 0
  return c > 0 and math.min(c, 16) or 16, r > 0 and math.min(r, 16) or 8
end
local midi_out, midi_in
local hanging = {}
local ticker

local function P(id) return params:get(id) end
local function say(text, long) message, message_until = text, util.time() + (long or 1.8) end

-- the opening plays until splash_t0 + Splash.DUR, or a key
local splash_t0 = nil
local swallowed = {}         -- keys whose press ended the opening: their release is spent too

local function splashing()
  return splash_t0 ~= nil and util.time() < splash_t0 + Splash.DUR
end

-- the opening is over, in time or by a key: what was said at start is
-- shown from now, for as long as it was to be
local function end_splash()
  message_until = message_until + (util.time() - splash_t0)
  splash_t0 = nil
end

local function skip_splash()
  if splashing() then end_splash() return true end
  return false
end

-- ----------------------------------------------------------------- pitch

local function hz(note) return P("a4") * 2 ^ ((note - 69) / 12) end
local function note_of(f) return 69 + 12 * math.log(f / P("a4")) / math.log(2) end
-- note names with C4 = 60, as on a piano
local NAMES = { "C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B" }
local function name_of(n)
  n = math.floor(n + 0.5)
  return NAMES[n % 12 + 1] .. (math.floor(n / 12) - 1)
end
-- how close is close enough: the note, then each overtone
local TOLERANCE = { 5, 12, 25 }
local function cents(a, b) return 1200 * math.log(a / b) / math.log(2) end

local function nslots() return P("bars") end

local function target(i)
  local sc = SCALES[P("scale")][2]
  local k = i - 1
  return P("root") + sc[k % #sc + 1] + 12 * math.floor(k / #sc)
end

-- how far a bar is from what its slot asks: the fundamental in cents from
-- the note, the overtones in cents from the style's ratios
local function tuning(bar, note)
  local f = bar:modes().f
  local out = { { f = f[1], c = cents(f[1], hz(note)) } }
  local r = STYLE_RATIOS[P("style")]
  for k = 1, #r do
    if f[k + 1] then out[#out + 1] = { ratio = f[k + 1] / f[1], c = cents(f[k + 1] / f[1], r[k]) } end
  end
  return out
end

local function in_tune(t)
  for k, x in ipairs(t) do if math.abs(x.c) > TOLERANCE[k] then return false end end
  return true
end

-- ----------------------------------------------------------------- the sound

local function pan_of(i) return nslots() > 1 and ((i - 1) / (nslots() - 1) * 1.2 - 0.6) or 0 end

local function send_voice(v, bar, u, mounted, pan)
  local f, a, r, buzz = bar:voice(u, mounted)
  local args = { v }
  for k = 1, 6 do args[#args + 1] = f[k] end
  for k = 1, 6 do args[#args + 1] = a[k] end
  for k = 1, 6 do args[#args + 1] = r[k] end
  args[#args + 1] = pan or 0
  args[#args + 1] = buzz * P("buzz")
  engine.bar(table.unpack(args))
  return f, a, r
end

local function midi_note(f, vel)
  if midi_out == nil or P("midi_out") == 1 then return end
  local n = math.max(0, math.min(127, math.floor(note_of(f) + 0.5)))
  local ch = P("midi_out_ch")
  midi_out:note_on(n, vel, ch)
  hanging[n .. ":" .. ch] = { n, ch }
  clock.run(function()
    clock.sleep(P("midi_len"))
    if midi_out then midi_out:note_off(n, 0, ch) end
    hanging[n .. ":" .. ch] = nil
  end)
end

-- strike a bar of the frame; u = 0..1 along the bar
local function strike_slot(i, u, vel, from_midi)
  local s = slots[i]
  if not (s and s.bar) or s.bar.broken then return end
  local m = MALLETS[mallet]
  local f, a, r = send_voice(i, s.bar, u, true, pan_of(i))
  engine.hit(i, (vel or 0.8) * m.gain * P("level"), m.contact, m.click, 0)
  anim.glow[i] = { t = now, ring = r[1], amp = vel or 0.8 }
  anim.mallet = { slot = i, u = u, t = now }
  if not from_midi then midi_note(f[1], math.floor(util.clamp((vel or 0.8) * 127, 1, 127))) end
end

local function strike_u() return 0.5 - strike * 0.45 end

-- tap a bar on the bench or a plank on the rack (near its end: every mode speaks)
local function tap(bar)
  local m = MALLETS[mallet]
  local f, a, r = send_voice(BENCH_VOICE, bar, 0.07, false, 0)
  engine.hit(BENCH_VOICE, 0.8 * m.gain * P("level"), m.contact, m.click, 0)
  anim.tap = { t = now, f = f, r = r, bar = bar }
end

-- ----------------------------------------------------------------- the rack

local function seed_new() return math.random(1, 2000000000) end

local function plank(mi, size)
  rack.seeds[mi] = rack.seeds[mi] or {}
  local sd = rack.seeds[mi][size]
  if not sd then sd = seed_new() rack.seeds[mi][size] = sd end
  local key = mi .. ":" .. size .. ":" .. sd
  if not rack.cache[key] then rack.cache[key] = Bar.blank(MATS, mi, size, sd) end
  return rack.cache[key]
end

local function ask(what, text)
  if confirm.what == what and util.time() < confirm.untill then
    confirm.what = nil
    return true
  end
  confirm.what, confirm.untill = what, util.time() + 3
  say(text, 3)
  return false
end

-- the apprentice cuts a new blank to a length that sounds above the note,
-- by as much as hollowing it for the style will bring it down: a marimba's
-- deep arch halves the fundamental, a xylophone's takes a sixth off it
local ROUGH = { 1.9, 1.25, 1.12 }
local function rough_cut(bar, note)
  local want = hz(note) * ROUGH[P("style")]
  local f = bar:modes().f[1]
  if f >= want then
    return f > hz(note) * 1.02 and "short for this note: hollow it deep, or take a longer one" or nil
  end
  local L = bar:len() * math.sqrt(f / want)
  local c = (bar:len() - L) / 2
  bar:saw(bar.x0 + c)
  bar:saw(bar.x1 - c)
  return "the apprentice has cut it to length"
end

local function take()
  if bench.bar and not bench.bar.broken and not ask("take", "the bench is busy: K2 again puts that bar aside") then return end
  local b = plank(rack.mi, rack.size)
  rack.seeds[rack.mi][rack.size] = nil -- a new one comes in its place
  rack.cache = {}
  bench.bar, bench.slot = b, sel
  local note = target(sel)
  local said = "on the bench, for " .. name_of(note)
  if P("apprentice") == 2 then
    local r = rough_cut(b, note)
    if r then said = r end
  end
  cur.x = (b.x0 + b.x1) / 2
  cur.sx = b.x1 - 0.002
  page = 2
  dirty_state = true
  say(said, 2.5)
end

-- ----------------------------------------------------------------- the bench

local function chips(x0, x1, y, n)
  for _ = 1, n do
    anim.chips[#anim.chips + 1] = { x = x0 + math.random() * (x1 - x0), y = y, vx = (math.random() - 0.5) * 20,
      vy = -math.random() * 15, life = 0.6 + math.random() * 0.6 }
  end
end

-- the bar's place on the bench screen
local BX, BW, BY, BT = 6, 116, 12, 14
local function px_of(bar, x) return BX + x / bar.L0 * BW end

local function after_cut(bar, ok)
  dirty_state = true
  if not ok then
    anim.crack = { t = now }
    engine.tool(5, 0.15)
    say("it split. K1+K3 to throw it away", 3)
  end
end

local function apply_tool()
  local bar = bench.bar
  if not bar then say("nothing on the bench: K1+E1 to the rack") return end
  if bar.broken then say("it is split: K1+K3 to throw it away") return end
  local t = TOOLS[tool]
  if t == "saw" then
    local x = cur.sx
    local off = math.min(x - bar.x0, bar.x1 - x)
    if off > 0.1 * bar:len() and not ask("saw", string.format("K2 again: that cuts off %d mm", math.floor(off * 1000 + 0.5))) then return end
    local before0, before1 = bar.x0, bar.x1
    local cut = bar:saw(x)
    if cut <= 0 then say("the saw is off the bar") return end
    local left = bar.x0 ~= before0
    anim.offcut = { t = now, x0 = left and before0 or bar.x1, x1 = left and bar.x0 or before1, left = left, bar = bar }
    engine.tool(1, 0.5)
    say(string.format("%.1f mm off", cut * 1000))
    cur.sx = left and bar.x0 + 0.002 or bar.x1 - 0.002
    after_cut(bar, true)
  elseif t == "plane" then
    if bar:after_plane(cur.plane) < Bar.CRACK and not ask("crack", "it bends under the plane: K2 again and it splits") then return end
    local ok = bar:plane(cur.plane)
    engine.tool(2, 0.35)
    chips(px_of(bar, bar.x0), px_of(bar, bar.x1), BY + 2, 14)
    say(string.format("planed %.2f mm off", cur.plane * 1000))
    after_cut(bar, ok)
  elseif t == "gouge" then
    local w = WIDTHS[cur.width] * bar:len()
    if bar:after_gouge(cur.x, w, cur.gouge) < Bar.CRACK and not ask("crack", "too thin there: K2 again and it splits") then return end
    local ok = bar:gouge(cur.x, w, cur.gouge)
    engine.tool(3, 0.45)
    chips(px_of(bar, cur.x - w / 2), px_of(bar, cur.x + w / 2), BY + BT, 10)
    after_cut(bar, ok)
  elseif t == "drill" then
    local ok, why = bar:drill(cur.x)
    if ok then
      engine.tool(4, 0.5)
      chips(px_of(bar, cur.x) - 1, px_of(bar, cur.x) + 1, BY + BT / 2, 5)
      dirty_state = true
    else
      say(why)
    end
  elseif t == "resonator" then
    say("E2 the kind, E3 its length: it is tuned as you turn")
  end
end

local function hang()
  local bar = bench.bar
  if not bar then say("nothing on the bench") return end
  if bar.broken then say("not a split bar") return end
  local i = bench.slot or sel
  if slots[i].bar and not ask("hang", "that place is taken: K1+K2 again puts it aside") then return end
  slots[i].bar = bar
  bench.bar, bench.slot = nil, nil
  sel = i
  page = 3
  dirty_state = true
  say("hung in the frame: " .. name_of(target(i)))
  strike_slot(i, strike_u(), 0.7)
end

local function to_bench()
  local s = slots[sel]
  if not s.bar then page = 1 say("choose a plank for " .. name_of(target(sel))) return end
  if bench.bar and not bench.bar.broken and not ask("bench", "the bench is busy: K2 again puts that bar aside") then return end
  bench.bar, bench.slot = s.bar, sel
  s.bar = nil
  cur.x = (bench.bar.x0 + bench.bar.x1) / 2
  cur.sx = bench.bar.x1 - 0.002
  page = 2
  dirty_state = true
  say("on the bench")
end

-- ----------------------------------------------------------------- keeping it

local function snapshot()
  local st = { version = 1, sel = sel, page = page, tool = tool, mallet = mallet, strike = strike,
    cur = { x = cur.x, plane = cur.plane, gouge = cur.gouge, width = cur.width }, slots = {}, rack = rack.seeds }
  for i = 1, MAX_SLOTS do st.slots[i] = slots[i].bar and slots[i].bar:dump() or false end
  if bench.bar and not bench.bar.broken then st.bench = { bar = bench.bar:dump(), slot = bench.slot } end
  st.zither = ZU.dump()
  st.drums = DU.dump()
  st.winds = WU.dump()
  return st
end

local function restore(st)
  for i = 1, MAX_SLOTS do
    local d = st.slots and st.slots[i]
    slots[i] = { bar = (d and d ~= false) and Bar.load(MATS, d) or nil }
  end
  bench.bar, bench.slot = nil, nil
  if st.bench then
    bench.bar = Bar.load(MATS, st.bench.bar)
    bench.slot = st.bench.slot
    if bench.bar then cur.sx = bench.bar.x1 - 0.002 end
  end
  rack.seeds = st.rack or {}
  rack.cache = {}
  if st.zither then ZU.load(st.zither) else ZU.demo() end
  if st.drums then DU.load(st.drums) else DU.demo() end
  if st.winds then WU.load(st.winds) else WU.demo() end
  sel = st.sel or 1
  page = st.page or 3
  tool = st.tool or 3
  mallet = st.mallet or 2
  strike = st.strike or 0.1
  if st.cur then
    cur.x = st.cur.x or cur.x
    cur.plane = st.cur.plane or cur.plane
    cur.gouge = st.cur.gouge or cur.gouge
    cur.width = st.cur.width or cur.width
  end
end

local function save_state(file)
  local ok, err = pcall(tab.save, snapshot(), file or STATE)
  if not ok then print("luthier: could not save: " .. tostring(err)) end
  dirty_state = false
end

local function load_demo()
  for i = 1, MAX_SLOTS do slots[i] = { bar = nil } end
  for i, r in ipairs(DEMO) do slots[i].bar = Bar.from_recipe(MATS, r) end
  bench.bar, bench.slot = nil, nil
end

-- ----------------------------------------------------------------- drawing

local function header(left, right)
  screen.level(0)
  screen.rect(0, 0, 128, 8)
  screen.fill()
  screen.level(12)
  screen.move(1, 6)
  screen.text(left)
  if right then
    screen.level(6)
    screen.move(112, 6)
    screen.text_right(right)
  end
  -- which page: three dots
  for k = 1, 3 do
    screen.level(k == page and 15 or 3)
    screen.rect(115 + (k - 1) * 4, 3, 2, 2)
    screen.fill()
  end
end

local function draw_message()
  if not message or util.time() > message_until then return end
  local a = util.clamp((message_until - util.time()) / 0.4, 0, 1)
  -- as many lines as it needs
  local lines, w = { "" }, 0
  for word in message:gmatch("%S+") do
    local l = lines[#lines]
    local longer = l == "" and word or (l .. " " .. word)
    if l ~= "" and screen.text_extents(longer) > 124 then lines[#lines + 1] = word
    else lines[#lines] = longer end
  end
  for _, l in ipairs(lines) do w = math.max(w, (screen.text_extents(l))) end
  screen.level(0)
  screen.rect(0, 0, w + 4 > 113 and 128 or 113, 8 * #lines + (#lines > 1 and 1 or 0))
  screen.fill()
  screen.level(math.floor(14 * a + 1))
  for i, l in ipairs(lines) do
    screen.move(2, 8 * i - 2)
    screen.text(l)
  end
end

-- a bar's side view on the bench: thickness down from a flat top, the
-- grain cut where it was hollowed, a knot, holes, the felt it sits on
local function draw_bar_side(bar, wobble)
  local m = bar.m
  local c0, c1 = math.floor(px_of(bar, bar.x0)), math.ceil(px_of(bar, bar.x1)) - 1
  local L = bar:len()
  for px = c0, c1 do
    local x = (px + 0.5 - BX) / BW * bar.L0
    local u = (x - bar.x0) / L
    local h = bar:thick(math.max(bar.x0, math.min(bar.x1 - 1e-6, x))) * BT
    local dy = wobble and wobble(u) or 0
    local top = BY + dy
    if m.look == "glass" then
      screen.level(m.body)
      screen.rect(px, top, 1, h)
      screen.fill()
      screen.level(9)
      screen.pixel(px, top)
      screen.pixel(px, top + h - 1)
      screen.fill()
    else
      screen.level(m.body)
      screen.rect(px, top, 1, h)
      screen.fill()
      if m.look == "metal" then
        screen.level(15)
        screen.pixel(px, top)
        screen.fill()
        screen.level(math.max(1, m.body - 4))
        screen.pixel(px, top + h - 1)
        screen.fill()
      elseif m.look == "stone" then
        for yy = 0, math.floor(h) - 1 do
          if ((px * 73 + yy * 151 + bar.seed) % 11) < 2 then
            screen.level(m.grain)
            screen.pixel(px, top + yy)
            screen.fill()
          end
        end
      else
        -- the grain, at fixed depths of the ORIGINAL board
        screen.level(m.grain)
        for _, gd in ipairs(bar.grain) do
          local wav = math.sin(px * 0.21 + gd * 30) * 0.6
          local yy = gd * BT + wav
          if yy < h - 0.5 then screen.pixel(px, math.floor(top + yy)) end
        end
        screen.fill()
        if m.look == "bamboo" and (px - c0) % 37 == 18 then
          screen.level(m.grain)
          screen.rect(px, top, 1, h)
          screen.fill()
        end
      end
      -- its underside, lit from below a little
      screen.level(math.min(15, m.body + 4))
      screen.pixel(px, math.floor(top + h - 1))
      screen.fill()
    end
  end
  if bar.knot and bar.knot * bar.L0 > bar.x0 and bar.knot * bar.L0 < bar.x1 then
    local kx = px_of(bar, bar.knot * bar.L0)
    screen.level(math.min(15, m.grain + 3))
    screen.aa(1)
    screen.circle(kx, BY + BT * 0.45, 2.2)
    screen.stroke()
    screen.aa(0)
    screen.pixel(math.floor(kx), math.floor(BY + BT * 0.45))
    screen.fill()
  end
  for _, h in ipairs(bar.holes) do
    local hx = math.floor(px_of(bar, h))
    local hy = math.floor(BY + bar:thick(h) * BT / 2)
    screen.level(0)
    screen.rect(hx - 1, hy - 1, 2, 2)
    screen.fill()
  end
  if bar.broken then
    -- a crack, zigzagging down from the thinnest place
    local lo, at = 9, bar.x0
    for k = 1, 60 do
      local x = bar.x0 + (k - 0.5) / 60 * L
      if bar:thick(x) < lo then lo, at = bar:thick(x), x end
    end
    local cx = px_of(bar, at)
    screen.level(0)
    screen.move(cx, BY)
    for yy = 2, math.floor(lo * BT) + 2, 2 do screen.line(cx + ((yy % 4 == 0) and 1.5 or -1.5), BY + yy) end
    screen.stroke()
  end
end

local function felt(bar)
  local nd = bar:nodes(1)
  screen.level(4)
  for _, u in ipairs(nd) do
    local x = px_of(bar, bar.x0 + u * bar:len())
    local y = BY + bar:thick(bar.x0 + u * bar:len()) * BT
    screen.move(x - 2, y + 3)
    screen.line(x, y)
    screen.line(x + 2, y + 3)
    screen.close()
    screen.fill()
  end
end

-- the vibration you see when you tap it: slowed down, made large
local VIS = { 2 * math.pi * 3, 2 * math.pi * 5.3, 2 * math.pi * 8.1 }
local function wobble_now()
  local a = anim.tap
  if not (a and a.bar == bench.bar) then return nil end
  local dt = now - a.t
  if dt > 2.5 then anim.tap = nil return nil end
  local bar = a.bar
  return function(u)
    local y = 0
    for k = 1, 3 do
      local amp = (k == 1 and 2.2 or (k == 2 and 0.9 or 0.6)) * math.exp(-dt * (1 + k) * 1.2)
      y = y + amp * math.sin(dt * VIS[k]) * bar:phi(k, u)
    end
    return y
  end
end

local function needle(y, label, value, c, show, tol)
  screen.level(7)
  screen.move(1, y)
  screen.text(label)
  screen.level(12)
  screen.move(12, y)
  screen.text(value)
  local x0, x1 = 50, 104
  local mid = (x0 + x1) / 2
  screen.level(2)
  screen.move(x0, y - 2)
  screen.line(x1, y - 2)
  screen.stroke()
  screen.level(5)
  screen.move(mid, y - 5)
  screen.line(mid, y + 1)
  screen.stroke()
  if show then
    local p = util.clamp(c / 50, -1, 1) * (x1 - x0) / 2
    local good = math.abs(c) <= (tol or 5)
    screen.level(good and 15 or 9)
    screen.rect(math.floor(mid + p) - 1, y - 5, 3, 6)
    screen.fill()
    screen.level(good and 15 or 8)
    screen.move(127, y)
    screen.text_right(good and "ok" or string.format("%+d", math.floor(c + 0.5)))
  end
end

local function draw_tuner(bar)
  local note = target(bench.slot or sel)
  local t = tuning(bar, note)
  needle(44, "1", name_of(note_of(t[1].f)), t[1].c, true, TOLERANCE[1])
  local r = STYLE_RATIOS[P("style")]
  if t[2] then needle(52, "2", string.format("x%.2f", t[2].ratio), t[2].c, true, TOLERANCE[2])
  elseif not r[1] then
    screen.level(4) screen.move(1, 52) screen.text(string.format("%.1f Hz", t[1].f))
  end
  if t[3] then needle(60, "3", string.format("x%.2f", t[3].ratio), t[3].c, true, TOLERANCE[3]) end
end

local function draw_resonator(bar)
  local f1 = bar:modes().f[1]
  local kind = bar.res.kind
  if kind == "none" then
    screen.level(6)
    screen.move(1, 44)
    screen.text("E2: add a tube or a gourd")
    screen.level(4)
    screen.move(1, 52)
    screen.text(string.format("the bar: %.1f Hz", f1))
    return
  end
  local fr = bar:res_freq()
  local label = kind == "tube" and string.format("%d mm", math.floor(bar.res.len * 1000 + 0.5))
    or string.format("%.1f l", bar.res.vol)
  needle(44, "", label, cents(fr, f1), true)
  screen.level(5)
  screen.move(1, 52)
  screen.text(string.format("%.0f Hz for a bar of %.0f Hz", fr, f1))
  -- the resonance, and the bar's modes standing in it
  local y0 = 63
  screen.level(3)
  local prev
  for px = 0, 127 do
    local f = f1 * 2 ^ ((px - 20) / 22)
    local yy = y0 - bar:res_response(f) * 7
    if prev then screen.move(px - 1, prev) screen.line(px, yy) end
    prev = yy
  end
  screen.stroke()
  for _, f in ipairs(bar:modes().f) do
    local px = 20 + 22 * math.log(f / f1) / math.log(2)
    if px < 128 then
      screen.level(12)
      screen.move(px, y0)
      screen.line(px, y0 - 3)
      screen.stroke()
    end
  end
end

local function draw_tool(bar)
  local t = TOOLS[tool]
  local L = bar:len()
  if t == "saw" then
    local x = px_of(bar, cur.sx)
    screen.level(10)
    for yy = BY - 3, BY + BT + 2, 2 do screen.pixel(math.floor(x), yy) end
    screen.fill()
    screen.move(x - 2, BY - 4)
    screen.line(x + 2, BY - 4)
    screen.stroke()
  elseif t == "plane" then
    local d = cur.plane / bar.h0 * BT
    screen.level(9)
    for px = math.floor(px_of(bar, bar.x0)), math.floor(px_of(bar, bar.x1)) - 1, 2 do
      local x = (px - BX) / BW * bar.L0
      screen.pixel(px, math.floor(BY + bar:thick(x) * BT - d))
    end
    screen.fill()
  elseif t == "gouge" then
    local w = WIDTHS[cur.width] * L
    local d = cur.gouge / bar.h0
    -- what would go, darkened, and where the new surface would be
    local a0, a1 = math.floor(px_of(bar, cur.x - w / 2)), math.ceil(px_of(bar, cur.x + w / 2))
    for px = a0, a1 do
      local x = (px + 0.5 - BX) / BW * bar.L0
      local u = (x - cur.x) / (w / 2)
      if math.abs(u) <= 1 and x > bar.x0 and x < bar.x1 then
        local now_h = bar:thick(x) * BT
        local hh = math.max(0, (bar:thick(x) - d * 0.5 * (1 + math.cos(math.pi * u))) * BT)
        if now_h - hh >= 0.5 then
          screen.level(1)
          screen.rect(px, math.floor(BY + hh), 1, math.max(1, math.floor(now_h - hh)))
          screen.fill()
        end
        screen.level(13)
        screen.pixel(px, math.floor(BY + hh))
        screen.fill()
      end
    end
    screen.level(6)
    screen.move(px_of(bar, cur.x), BY + BT + 3)
    screen.line(px_of(bar, cur.x), BY + BT + 6)
    screen.stroke()
  elseif t == "drill" then
    local x = math.floor(px_of(bar, cur.x))
    local y = math.floor(BY + bar:thick(cur.x) * BT / 2)
    screen.level(12)
    screen.move(x - 3, y) screen.line(x - 1, y)
    screen.move(x + 1, y) screen.line(x + 3, y)
    screen.move(x, BY - 4) screen.line(x, BY - 1)
    screen.stroke()
  end
end

local function draw_bench()
  local bar = bench.bar
  if not bar then
    header("the bench", nil)
    screen.level(4)
    screen.move(64, 30)
    screen.text_center("nothing on the bench")
    screen.level(3)
    screen.move(64, 42)
    screen.text_center("K1+E1 to the rack, or K2")
    screen.move(64, 50)
    screen.text_center("on a bar of the frame")
    return
  end
  local t = TOOLS[tool]
  local right
  if t == "saw" then right = string.format("%.1f mm off", math.max(0, math.min(cur.sx - bar.x0, bar.x1 - cur.sx)) * 1000)
  elseif t == "plane" then right = string.format("%.2f mm", cur.plane * 1000)
  elseif t == "gouge" then right = string.format("%.1f mm %s", cur.gouge * 1000, WIDTH_NAMES[cur.width])
  elseif t == "drill" then right = string.format("%d%%", math.floor((cur.x - bar.x0) / bar:len() * 100 + 0.5))
  else right = bar.res.kind end
  header(t, right)
  -- the bench top
  screen.level(2)
  screen.move(0, BY + BT + 5)
  screen.line(127, BY + BT + 5)
  screen.stroke()
  felt(bar)
  draw_bar_side(bar, wobble_now())
  if t == "resonator" then draw_resonator(bar) else draw_tool(bar) draw_tuner(bar) end
  -- what fell off
  local o = anim.offcut
  if o and o.bar == bar then
    local dt = now - o.t
    if dt > 0.9 then anim.offcut = nil else
      local x0, x1 = px_of(bar, o.x0), px_of(bar, o.x1)
      local dx = (o.left and -1 or 1) * dt * 20
      screen.level(math.max(1, bar.m.body - math.floor(dt * 6)))
      screen.rect(math.floor(x0 + dx), math.floor(BY + 30 * dt * dt), math.max(1, math.floor(x1 - x0)), math.floor(BT * 0.9))
      screen.fill()
    end
  end
end

local function draw_plank(b, y, selected, wob)
  local m = b.m
  local longest = m.sizes[3]
  local w = math.floor(b.L0 / longest * 104)
  local h = math.max(2, math.floor(b.h0 / 0.03 * 7))
  local x0 = 64 - w / 2
  local dy = wob or 0
  screen.level(selected and m.body + 2 or math.max(1, m.body - 3))
  screen.rect(x0, y + dy, w, h)
  screen.fill()
  if m.look ~= "glass" and m.look ~= "metal" then
    screen.level(selected and m.grain or math.max(1, m.grain - 4))
    for _, gd in ipairs(b.grain) do
      for px = x0, x0 + w - 1, 3 do screen.pixel(px + (gd * 10 % 3), math.floor(y + dy + gd * h)) end
    end
    screen.fill()
  elseif m.look == "metal" then
    screen.level(selected and 15 or 6)
    screen.move(x0, y + dy)
    screen.line(x0 + w, y + dy)
    screen.stroke()
  else
    screen.level(selected and 10 or 4)
    screen.rect(x0 + 0.5, y + dy + 0.5, w - 1, h - 1)
    screen.stroke()
  end
  if b.knot then
    screen.level(selected and 15 or 6)
    screen.pixel(math.floor(x0 + b.knot * w), math.floor(y + dy + h / 2))
    screen.fill()
  end
  if selected then
    screen.level(10)
    screen.move(x0 - 4, y + dy) screen.line(x0 - 4, y + dy + h)
    screen.move(x0 + w + 3, y + dy) screen.line(x0 + w + 3, y + dy + h)
    screen.stroke()
  end
end

local function draw_rack()
  local m = MATS[rack.mi]
  header("< " .. m.key .. " >", nil)
  -- the wall's brackets
  screen.level(2)
  for _, x in ipairs({ 14, 114 }) do
    screen.move(x, 12) screen.line(x, 46)
  end
  screen.stroke()
  for s = 1, 3 do
    local b = plank(rack.mi, s)
    local wob = 0
    if anim.tap and anim.tap.bar == b then
      local dt = now - anim.tap.t
      if dt < 1.2 then wob = math.sin(dt * 40) * math.exp(-dt * 4) * 1.5 end
    end
    draw_plank(b, 12 + (s - 1) * 12, s == rack.size, wob)
  end
  local b = plank(rack.mi, rack.size)
  local f = b:modes().f[1]
  screen.level(10)
  screen.move(64, 52)
  screen.text_center(string.format("%d x %d mm%s: %s", math.floor(b.L0 * 1000), math.floor(b.h0 * 1000),
    b.knot and ", a knot" or "  as it is", name_of(note_of(f))))
  screen.level(4)
  screen.move(64, 61)
  screen.text_center(m.blurb)
end

local function draw_frame()
  local n = nslots()
  local s = slots[sel]
  local note = target(sel)
  local left
  if s.bar then
    local t = tuning(s.bar, note)
    local marks = ""
    for k, x in ipairs(t) do marks = marks .. (math.abs(x.c) <= TOLERANCE[k] and "o" or ".") end
    left = string.format("%s  %s  %+d  %s", name_of(note), s.bar.m.key, math.floor(t[1].c + 0.5), marks)
  elseif bench.bar and bench.slot == sel then
    left = name_of(note) .. "  on the bench"
  else
    left = name_of(note) .. "  empty: K2"
  end
  header(left, nil)
  -- the frame: bars hung on two rails at their nodes, tubes below
  local sw = math.floor(120 / n)
  local bw = util.clamp(sw - 2, 3, 9)
  local yc = 25
  local longest = 0
  for i = 1, n do
    local b = slots[i].bar
    if b then longest = math.max(longest, b:len()) end
  end
  if longest == 0 then longest = 0.45 end
  local tube_max = 0.05
  for i = 1, n do
    local b = slots[i].bar
    if b and b.res.kind == "tube" then tube_max = math.max(tube_max, b.res.len) end
  end
  local rails = { {}, {} }
  local tops = {}
  for i = 1, n do
    local cx = 4 + math.floor((i - 0.5) * sw)
    local b = slots[i].bar
    local lp
    if b then lp = math.max(6, b:len() / longest * 30)
    else lp = math.max(6, 30 * math.sqrt(hz(target(1)) / hz(target(i))) * 0.9) end
    local y0 = yc - lp / 2
    tops[i] = { cx = cx, y0 = y0, lp = lp }
    local na, nb = 0.224, 0.776
    if b and #b.holes == 2 then na, nb = (b.holes[1] - b.x0) / b:len(), (b.holes[2] - b.x0) / b:len() end
    rails[1][i] = y0 + na * lp
    rails[2][i] = y0 + nb * lp
  end
  screen.level(3)
  for r = 1, 2 do
    screen.move(2, rails[r][1])
    for i = 1, n do screen.line(tops[i].cx, rails[r][i]) end
    screen.line(126, rails[r][n])
  end
  screen.stroke()
  for i = 1, n do
    local b = slots[i].bar
    local T = tops[i]
    local x = T.cx - math.floor(bw / 2)
    local glow = 0
    local gl = anim.glow[i]
    if gl then
      local dt = now - gl.t
      glow = gl.amp * math.exp(-dt * 6.9 / math.max(0.2, gl.ring))
      if glow < 0.02 then anim.glow[i] = nil glow = 0 end
    end
    if b then
      local m = b.m
      local lvl = math.min(15, (i == sel and m.body + 2 or m.body) + math.floor(glow * 6))
      local y0, y1 = math.floor(T.y0), math.floor(T.y0 + T.lp) - 1
      if m.look == "glass" then
        screen.level(math.min(15, lvl + 4))
        screen.rect(x + 0.5, T.y0 + 0.5, bw - 1, T.lp - 1)
        screen.stroke()
        screen.level(math.min(15, lvl + 1))
        screen.move(x + 2, y0 + 2) screen.line(x + 2, y0 + 5)
        screen.stroke()
      else
        screen.level(lvl)
        screen.rect(x, T.y0, bw, T.lp)
        screen.fill()
        -- lit from the left: a bright edge, a shadowed one
        screen.level(math.min(15, lvl + 3))
        screen.move(x + 0.5, y0) screen.line(x + 0.5, y1 + 1)
        screen.stroke()
        screen.level(math.max(1, lvl - 3))
        screen.move(x + bw - 0.5, y0) screen.line(x + bw - 0.5, y1 + 1)
        screen.stroke()
        if m.look == "metal" then
          screen.level(15)
          screen.move(x + 1.5, y0) screen.line(x + 1.5, y1 + 1)
          screen.stroke()
        elseif m.look == "stone" then
          screen.level(m.grain)
          for yy = y0 + 1, y1 - 1, 2 do
            if ((yy * 37 + i * 11) % 5) < 2 then screen.pixel(x + 1 + (yy * 7 % math.max(1, bw - 2)), yy) end
          end
          screen.fill()
        else
          -- the grain, in dashes along the bar
          screen.level(math.min(15, lvl + 2))
          for k, gx in ipairs({ 2, bw - 3 }) do
            if gx > 0 and gx < bw - 1 then
              for yy = y0 + 2 + k, y1 - 2, 4 do screen.pixel(x + gx, yy) end
            end
          end
          screen.fill()
        end
      end
      -- the resonator below
      if b.res.kind == "tube" then
        local tl = math.max(2, b.res.len / tube_max * 14)
        screen.level(i == sel and 8 or 4)
        screen.rect(T.cx - 1.5, 40.5, 3, tl)
        screen.stroke()
      elseif b.res.kind == "gourd" then
        local rr = util.clamp(math.pow(b.res.vol, 1 / 3) * 2.5, 2, 6)
        screen.level(i == sel and 8 or 4)
        screen.aa(1)
        screen.circle(T.cx, 42 + rr, rr)
        screen.stroke()
        screen.aa(0)
      end
    else
      local lvl = (bench.bar and bench.slot == i) and 6 or 2
      screen.level(i == sel and lvl + 4 or lvl)
      for yy = math.floor(T.y0), math.floor(T.y0 + T.lp), 2 do
        screen.pixel(x, yy)
        screen.pixel(x + bw - 1, yy)
      end
      screen.fill()
    end
    if i == sel then
      screen.level(12)
      screen.move(x - 2, T.y0 - 2) screen.line(x + bw + 1, T.y0 - 2)
      screen.stroke()
      -- where the mallet will land
      if b then
        local yy = T.y0 + (0.5 - strike * 0.45) * T.lp
        screen.level(15)
        screen.pixel(x + bw + 1, math.floor(yy))
        screen.pixel(x + bw + 2, math.floor(yy))
        screen.fill()
      end
    end
  end
  -- a mallet coming down
  local ma = anim.mallet
  if ma and tops[ma.slot] then
    local dt = now - ma.t
    if dt < 0.25 then
      local T = tops[ma.slot]
      local yy = T.y0 + ma.u * T.lp
      local lift = math.abs(dt - 0.06) * 30
      screen.level(15)
      screen.aa(1)
      screen.circle(T.cx + 6 + lift, yy - lift, 1.8)
      screen.fill()
      screen.aa(0)
    else
      anim.mallet = nil
    end
  end
  screen.level(5)
  screen.move(1, 63)
  screen.text(MALLETS[mallet].name)
  screen.move(127, 63)
  screen.text_right(strike < 0.15 and "the middle" or (strike > 0.8 and "the end" or string.format("%d%% out", math.floor(strike * 100))))
end

local function draw_chips()
  local keep = {}
  for _, c in ipairs(anim.chips) do
    c.life = c.life - 1 / FPS
    c.vy = c.vy + 60 / FPS
    c.x, c.y = c.x + c.vx / FPS, c.y + c.vy / FPS
    if c.life > 0 and c.y < 64 then
      screen.level(math.floor(util.clamp(c.life * 10, 1, 9)))
      screen.pixel(math.floor(c.x), math.floor(c.y))
      keep[#keep + 1] = c
    end
  end
  screen.fill()
  anim.chips = keep
end

function redraw()
  if splashing() then
    Splash.draw(util.time() - splash_t0)
    screen.update()
    return
  end
  screen.clear()
  screen.aa(0)
  screen.line_width(1)
  screen.font_face(1)
  screen.font_size(8)
  local mod = module()
  if mod then mod.draw(page)
  elseif page == 1 then draw_rack()
  elseif page == 2 then draw_bench()
  else draw_frame() end
  draw_chips()
  draw_message()
  screen.update()
end

-- ----------------------------------------------------------------- grid

-- a column a place, as tall as the grid; more places than columns: they
-- stand on two floors, half as tall
local function grid_floors()
  local cols, rows = grid_size()
  return cols, rows // math.ceil(nslots() / cols)
end

local function grid_redraw()
  if g.device == nil then return end
  if splashing() then
    local cols, rows = grid_size()
    Splash.grid(g, util.time() - splash_t0, cols, rows)
    return
  end
  g:all(0)
  local n = nslots()
  local cols, h = grid_floors()
  local function led(i, k, l) g:led((i - 1) % cols + 1, (i - 1) // cols * h + k, l) end
  local mod = module()
  if mod then
    for i = 1, n do
      if mod.has(i) then
        local glow = mod.glow(i)
        local lit = math.floor(glow * h + 0.5)
        for y = 1, h do
          local lvl = (y == h) and 3 or 0
          if h + 1 - y <= lit then lvl = math.max(lvl, 4 + math.floor(glow * 11)) end
          led(i, y, util.clamp(lvl, 0, 15))
        end
      end
    end
    g:refresh()
    return
  end
  for i = 1, n do
    local b = slots[i].bar
    if b then
      local glow = 0
      local gl = anim.glow[i]
      if gl then glow = gl.amp * math.exp(-(now - gl.t) * 6.9 / math.max(0.2, gl.ring)) end
      local lit = math.floor(glow * h + 0.5)
      for y = 1, h do
        local lvl = (y == h) and 3 or 0
        if h + 1 - y <= lit then lvl = math.max(lvl, 4 + math.floor(glow * 11)) end
        if i == sel and y == h then lvl = math.max(lvl, 6) end
        led(i, y, util.clamp(lvl, 0, 15))
      end
    elseif bench.slot == i and bench.bar then
      led(i, h, 1)
    end
  end
  g:refresh()
end

-- a key: strike that bar, the bottom row in its middle, higher toward its end
g.key = function(x, y, z)
  -- a press that ends the opening is spent doing so, and its release too
  local id = x .. "," .. y
  if z == 1 and skip_splash() then swallowed[id] = true return end
  if z == 0 and swallowed[id] then swallowed[id] = nil return end
  local mod = module()
  -- the place, and how high in its column: 0 the bottom row, 1 the top
  local cols, h = grid_floors()
  local i, up = (y - 1) // h * cols + x, (h - 1 - (y - 1) % h) / (h - 1)
  -- a flute is blown for as long as the key is held
  if mod and mod.grid_key then mod.grid_key(i, up, z, id) return end
  if z ~= 1 or i > nslots() then return end
  if mod then
    -- a string: the bottom row plucks it in the middle, higher nearer the
    -- bridge; a drum: the bottom row strikes its centre, higher nearer the rim
    mod.strike(i, up, 0.85)
    return
  end
  sel = i
  local u = 0.5 - up * 0.45
  strike_slot(i, u, 0.85)
end

-- ----------------------------------------------------------------- midi

local function connect_midi()
  midi_out = (P("midi_out") > 1) and midi.connect(P("midi_out") - 1) or nil
  if midi_in then midi_in.event = nil end
  midi_in = (P("midi_in") > 1) and midi.connect(P("midi_in") - 1) or nil
  if midi_in then
    midi_in.event = function(data)
      local msg = midi.to_msg(data)
      local fm = module()
      if fm and fm.midi then
        local ch = P("midi_in_ch")
        if ch == 1 or msg.ch == ch - 1 then fm.midi(msg) end
        return
      end
      if msg.type ~= "note_on" or msg.vel == 0 then return end
      local ch = P("midi_in_ch")
      if ch > 1 and msg.ch ~= ch - 1 then return end
      local mod = module()
      if mod then mod.note_in(msg.note, msg.vel / 127) return end
      -- the bar whose note it is, or the nearest within a semitone
      local best, bd = nil, 1.5
      for i = 1, nslots() do
        local b = slots[i].bar
        if b and not b.broken then
          local d = math.abs(note_of(b:modes().f[1]) - msg.note)
          if d < bd then best, bd = i, d end
        end
      end
      if best then strike_slot(best, strike_u(), msg.vel / 127, true) end
    end
  end
end

local function all_notes_off()
  if midi_out == nil then return end
  for _, n in pairs(hanging) do midi_out:note_off(n[1], 0, n[2]) end
  hanging = {}
end

-- ----------------------------------------------------------------- controls

function enc(n, d)
  if skip_splash() then return end
  local mod = module()
  if held[1] and n == 1 then
    local was = page
    page = util.clamp(page + d, 1, 3)
    if mod and was == 2 and page ~= 2 then mod.leave() end
    return
  end
  if mod then mod.enc(page, n, d) return end
  if page == 3 then
    if n == 1 then
      mallet = util.clamp(mallet + d, 1, #MALLETS)
      say("mallet: " .. MALLETS[mallet].name)
    elseif n == 2 then
      sel = util.clamp(sel + d, 1, nslots())
    else
      strike = util.clamp(strike + d * 0.05, 0, 1)
    end
  elseif page == 1 then
    if n == 2 then
      rack.mi = util.clamp(rack.mi + d, 1, #MATS)
    elseif n == 3 then
      rack.size = util.clamp(rack.size + d, 1, 3)
    end
  else
    local bar = bench.bar
    if n == 1 then
      tool = util.clamp(tool + d, 1, #TOOLS)
      return
    end
    if not bar then return end
    local t = TOOLS[tool]
    if t == "resonator" then
      if n == 2 then
        local idx = ({ none = 1, tube = 2, gourd = 3 })[bar.res.kind] or 1
        bar.res.kind = RES_KINDS[util.clamp(idx + d, 1, 3)]
      elseif bar.res.kind == "tube" then
        bar.res.len = util.clamp(bar.res.len + d * (held[1] and 0.0002 or 0.001), 0.03, 1.2)
        if math.random() < 0.3 then engine.tool(6, 0.12) end
      elseif bar.res.kind == "gourd" then
        bar.res.vol = util.clamp(bar.res.vol * (1 + d * (held[1] and 0.005 or 0.025)), 0.1, 15)
      end
      dirty_state = true
      return
    end
    if t == "saw" then
      -- E2 coarse, E3 fine: the saw has its own place, near an end
      cur.sx = util.clamp(cur.sx + d * (n == 2 and bar.L0 / 200 or 0.0002), bar.x0, bar.x1)
      return
    end
    if n == 2 then
      cur.x = util.clamp(cur.x + d * bar.L0 / 200, bar.x0, bar.x1)
    elseif held[1] and t == "gouge" then
      cur.width = util.clamp(cur.width + d, 1, #WIDTHS)
    elseif t == "plane" then
      cur.plane = util.clamp(cur.plane + d * 0.00005, 0.00005, 0.003)
    elseif t == "gouge" then
      cur.gouge = util.clamp(cur.gouge + d * 0.0001, 0.0001, bar.h0 * 0.7)
    elseif t == "drill" then
      cur.x = util.clamp(cur.x + d * 0.0005, bar.x0, bar.x1)
    end
  end
end

function key(n, z)
  -- a press that ends the opening is spent doing so, and its release too
  -- (K1's would let go of a hand that was never put down)
  if z == 1 and skip_splash() then swallowed[n] = true return end
  if z == 0 and swallowed[n] then swallowed[n] = nil return end
  held[n] = (z == 1)
  if n == 1 then
    -- on the frame, K1 is a hand on the bars; let go anywhere, it lets go
    engine.damp(0, (z == 1 and page == 3) and 0.03 or 1)
    local fm = module()
    if fm and fm.hand then fm.hand(z == 1 and page == 3) end
    return
  end
  local mod = module()
  if mod then mod.key(page, n, z) return end
  if z == 0 then return end
  if page == 3 then
    if n == 2 then to_bench()
    elseif n == 3 then strike_slot(sel, strike_u(), 0.8) end
  elseif page == 1 then
    if n == 2 then take()
    elseif n == 3 then tap(plank(rack.mi, rack.size)) end
  else
    if held[1] and n == 2 then hang()
    elseif held[1] and n == 3 then
      if bench.bar and ask("scrap", "K1+K3 again: to the scrap bin") then
        bench.bar, bench.slot = nil, nil
        dirty_state = true
        say("thrown away")
      end
    elseif n == 2 then apply_tool()
    elseif n == 3 then
      if bench.bar and not bench.bar.broken then tap(bench.bar) end
    end
  end
end

-- ----------------------------------------------------------------- params

local function add_params()
  local midi_names = { "off" }
  for i = 1, 16 do
    local d = midi.vports[i]
    midi_names[#midi_names + 1] = i .. ": " .. ((d and d.name and d.name ~= "none") and d.name or "-")
  end
  local scale_names = {}
  for i, s in ipairs(SCALES) do scale_names[i] = s[1] end

  params:add_separator("luthier", "luthier")
  params:add_option("family", "the workshop makes", FAMILIES, 1)
  params:set_action("family", function()
    ZU.leave()
    WU.leave()
    if ZU.clamp_sel then ZU.clamp_sel() DU.clamp_sel() WU.clamp_sel() end
    say("the workshop makes " .. FAMILIES[family()])
  end)
  params:add_option("style", "bars tuned like a", STYLES, 1)
  params:add_number("bars", "places in the frame", 4, MAX_SLOTS, 8)
  params:set_action("bars", function()
    sel = util.clamp(sel, 1, nslots())
    ZU.clamp_sel() DU.clamp_sel() WU.clamp_sel()
  end)
  params:add_option("scale", "scale", scale_names, 1)
  params:add_number("root", "lowest note", 36, 84, 60, function(p) return name_of(p:get()) end)
  params:add_number("a4", "A4", 415, 466, 440, function(p) return p:get() .. " Hz" end)
  params:add_option("apprentice", "the apprentice cuts to length", { "no", "yes" }, 2)

  params:add_separator("luthier_play", "playing")
  params:add_control("level", "how hard", controlspec.new(0.1, 2, "lin", 0.01, 1))
  params:add_control("buzz", "gourd membranes", controlspec.new(0, 2, "lin", 0.01, 1))
  params:add_control("space", "the room", controlspec.new(0, 1, "lin", 0.01, 0.25))
  params:set_action("space", function(v) engine.space(v) end)
  params:add_control("volume", "volume", controlspec.new(0, 1.5, "lin", 0.01, 1))
  params:set_action("volume", function(v) engine.level(v) end)

  params:add_separator("luthier_midi", "midi")
  params:add_option("midi_out", "notes out to", midi_names, 1)
  params:set_action("midi_out", function() all_notes_off() connect_midi() end)
  params:add_number("midi_out_ch", "out channel", 1, 16, 1)
  params:add_control("midi_len", "note length", controlspec.new(0.05, 2, "exp", 0, 0.3, "s"))
  params:add_option("midi_in", "notes in from", midi_names, 1)
  params:set_action("midi_in", connect_midi)
  params:add_option("midi_in_ch", "in channel", { "all", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16" }, 1)

  params:add_separator("luthier_workshop", "the workshop")
  params:add_trigger("save_as", "keep this instrument as...")
  params:set_action("save_as", function()
    textentry.enter(function(name)
      if name and name ~= "" then
        local file = DATA .. name:gsub("[^%w%-_ ]", "") .. ".instrument"
        save_state(file)
        say("kept as " .. name)
      end
    end, "", "name this instrument")
  end)
  params:add_trigger("load", "bring back an instrument...")
  params:set_action("load", function()
    fileselect.enter(DATA, function(file)
      if file and file ~= "cancel" then
        local ok, st = pcall(tab.load, file)
        if ok and st then restore(st) say("brought back") dirty_state = true end
      end
    end)
  end)
  params:add_trigger("demo", "the workshop's own")
  params:set_action("demo", function()
    if ask("demo", "again: the workshop's own in the frame") then
      local mod = module()
      if mod then
        mod.demo()
      else
        load_demo()
        params:set("style", 1) params:set("bars", 8) params:set("scale", 1) params:set("root", 60) params:set("a4", 440)
      end
      dirty_state = true
      say("the workshop's own is in the frame")
    end
  end)
  params:add_trigger("new", "a new, empty frame")
  params:set_action("new", function()
    if ask("new", "again to empty the frame (keep it first?)") then
      local mod = module()
      if mod then mod.clear() else
        for i = 1, MAX_SLOTS do slots[i] = { bar = nil } end
      end
      dirty_state = true
      say("an empty frame")
    end
  end)
end

-- ----------------------------------------------------------------- life

local function tick()
  now = util.time()
  if splash_t0 and not splashing() then end_splash() end
  redraw()
  grid_redraw()
end

local function pad(t, n, fill)
  local o = {}
  for k = 1, n do o[k] = t[k] or fill end
  return o
end

local function send_modes(v, f, a, r, pan, buzz, send)
  local F, A, R = pad(f, 18, 1000), pad(a, 18, 0), pad(r, 18, 0.05)
  local args = { v, pan or 0, buzz or 0, send or 0 }
  for k = 1, 18 do args[#args + 1] = F[k] end
  for k = 1, 18 do args[#args + 1] = A[k] end
  for k = 1, 18 do args[#args + 1] = R[k] end
  engine.modes(table.unpack(args))
end

local function send_body(f, a, r)
  local F, A, R = pad(f, 7, 100), pad(a, 7, 0), pad(r, 7, 0.3)
  local args = {}
  for k = 1, 7 do args[#args + 1] = F[k] end
  for k = 1, 7 do args[#args + 1] = A[k] end
  for k = 1, 7 do args[#args + 1] = R[k] end
  engine.body(table.unpack(args))
end

local function context()
  return {
    P = P, say = say, ask = ask, header = header, needle = needle,
    name_of = name_of, note_of = note_of, hz = hz, cents = cents, target = target, nslots = nslots,
    held = held, FPS = FPS, BENCH_VOICE = BENCH_VOICE,
    page = function() return page end,
    set_page = function(p) page = p end,
    now = function() return now end,
    dirty = function() dirty_state = true end,
    midi_note = midi_note, pan_of = pan_of, chips = chips,
    send_modes = send_modes, send_body = send_body,
    hit = function(v, vel, contact, click, slap) engine.hit(v, vel, contact, click, slap) end,
    sweep = function(f, a) engine.sweep(f, a) end,
    tool = function(k, d) engine.tool(k, d) end,
  }
end

function init()
  splash_t0 = util.time()
  math.randomseed(os.time())
  for i = 1, MAX_SLOTS do slots[i] = { bar = nil } end
  local W = context()
  ZU.init(W)
  DU.init(W)
  WU.init(W)
  add_params()
  util.make_dir(DATA)
  if util.file_exists(DATA .. "params.pset") then params:read(DATA .. "params.pset") end
  params:bang()
  local loaded = false
  if util.file_exists(STATE) then
    local ok, st = pcall(tab.load, STATE)
    if ok and st and st.slots then restore(st) loaded = true end
  end
  if not loaded then
    load_demo()
    ZU.demo()
    DU.demo()
    WU.demo()
    say("the workshop's own: K3 to play, E2 to choose", 4)
  end
  sel = util.clamp(sel, 1, nslots())
  connect_midi()
  ticker = metro.init(tick, 1 / FPS)
  ticker:start()
  clock.run(function()
    while true do
      clock.sleep(20)
      if dirty_state then save_state() end
    end
  end)
end

function cleanup()
  save_state()
  params:write(DATA .. "params.pset")
  if ticker then ticker:stop() end
  all_notes_off()
end
