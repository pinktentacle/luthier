-- luthier: the winds' workshop — tubes, the bench, the flute
--
-- The rack: tubes of five materials in three bores. The bench: the tube
-- from the side, the window at the left; a saw for its length, a drill and
-- a file for its holes, wax to close a hole a little; under it, the whole
-- scale at a glance — each fingering's note, and its octave. The frame:
-- the flute, played one note at a time, blown as long as the key is held.

local Flute = include "lib/flute"

local U = {}
local W

local flute                                -- the flute in the frame
local bench = { flute = nil }
local rack = { ti = 1, bi = 2 }
local cur = { tool = 2, x = 0.3, sx = 0.6, d = 0.009, k = 1 }
local sel, P, how = 1, 1.0, 1
local HOWS = { "tongued", "breathed", "vibrato" }
local TOOLS = { "saw", "drill", "file", "wax" }
local playing = nil                        -- { k, fl, from }
local held = {}                            -- what grid and midi hold, in order
local puffs = {}

local function n_notes() return W.nslots() end
local function max_holes() return W.nslots() - 1 end

-- ---------------------------------------------------------------- blowing

local function send(fl, k, p)
  local pitch, amps, res, noise, reg = fl:voice(k, n_notes(), p)
  if not pitch then return nil end
  local args = { pitch, noise, (HOWS[how] == "vibrato") and 1 or 0 }
  for i = 1, 8 do args[#args + 1] = amps[i] * W.P("level") end
  for i = 1, 4 do args[#args + 1] = res[i] end
  engine.wind(table.unpack(args))
  return pitch, reg
end

local function attack()
  local h = HOWS[how]
  if h == "tongued" then return 0.02, 0.35 end
  if h == "breathed" then return 0.09, 0.05 end
  return 0.04, 0.2
end

local function blow(fl, k, p, from)
  if not fl or fl.cracked then return end
  local pitch = send(fl, k, p or P)
  if not pitch then return end
  local att, chiff = attack()
  if playing then
    -- a new note while blowing: slurred, or tongued
    if HOWS[how] == "tongued" then engine.breath(1, att, chiff) end
  else
    engine.breath(1, att, chiff)
  end
  playing = { k = k, fl = fl, from = from, p = p or P }
  if from ~= "midi" then W.midi_note(pitch, 100) end
end

local function stop()
  if playing then engine.breath(0, 0.05, 0) end
  playing = nil
end

-- ---------------------------------------------------------------- playing (the module's interface)

function U.has(i) return flute ~= nil and i <= n_notes() end

function U.glow(i)
  if playing and playing.fl == flute and playing.k == i then return 0.8 end
  return 0
end

-- a short note (if something calls it as it would a bar)
function U.strike(i, u, vel)
  if not flute then return end
  blow(flute, i, 0.8 + (u or 0.3), "strike")
  clock.run(function() clock.sleep(0.6) if playing and playing.from == "strike" then stop() end end)
end

function U.note_in(note, vel) end

-- the grid: hold to blow, harder the higher in the column (up: 0 its bottom
-- row, 1 its top); the last key held sounds. key: the grid's key, by name
function U.grid_key(k, up, z, key)
  if not flute then return end
  if z == 1 then
    if k > n_notes() then return end
    for i = #held, 1, -1 do if held[i].key == key then table.remove(held, i) end end
    local p = 0.8 + up * 1.1
    held[#held + 1] = { key = key, k = k, p = p }
    sel = k
    blow(flute, k, p, "grid")
  else
    local was_held = false
    for i = #held, 1, -1 do
      if held[i].key == key then table.remove(held, i); was_held = true end
    end
    if not was_held and k > n_notes() then return end
    if #held > 0 then
      local h = held[#held]
      blow(flute, h.k, h.p, "grid")
    elseif playing and playing.from == "grid" then
      stop()
    end
  end
end

-- midi: the fingering whose note, or whose octave, it is
function U.midi(msg)
  if not flute then return end
  local n = n_notes()
  if msg.type == "note_on" and msg.vel > 0 then
    local best, bd, bp = nil, 1.5, 1
    for k = 1, n do
      local f = flute:pitch(k, n)
      if f then
        local d = math.abs(W.note_of(f) - msg.note)
        if d < bd then best, bd, bp = k, d, 0.7 + msg.vel / 127 * 0.6 end
        local d2 = math.abs(W.note_of(f) + 12 - msg.note)
        if d2 < bd then best, bd, bp = k, d2, 1.6 end
      end
    end
    if best then
      held[#held + 1] = { key = "m" .. msg.note, k = best, p = bp }
      sel = best
      blow(flute, best, bp, "midi")
    end
  elseif msg.type == "note_off" or (msg.type == "note_on" and msg.vel == 0) then
    for i = #held, 1, -1 do if held[i].key == "m" .. msg.note then table.remove(held, i) end end
    if #held > 0 then
      local h = held[#held]
      blow(flute, h.k, h.p, "midi")
    elseif playing and playing.from == "midi" then
      stop()
    end
  end
end

-- K1 held on the frame: stop blowing
function U.hand(on) if on then stop() held = {} end end

-- ---------------------------------------------------------------- drawing a flute

-- a tube from the side between x0 and x1, centred on y, h tall
local function draw_tube(fl, x0, x1, y, h, opts)
  local t = Flute.TUBES[fl.ti]
  local top, bot = y - h / 2, y + h / 2
  screen.level(math.max(1, t.body - 6))
  screen.rect(x0, top, x1 - x0, h)
  screen.fill()
  screen.level(t.body)
  screen.move(x0, top + 0.5) screen.line(x1, top + 0.5)
  screen.move(x0, bot - 0.5) screen.line(x1, bot - 0.5)
  screen.stroke()
  if t.key == "bamboo" or t.key == "cane" then
    -- its nodes
    screen.level(math.min(15, t.body + 2))
    for xx = x0 + 30, x1 - 4, 34 do screen.move(xx + 0.5, top) screen.line(xx + 0.5, bot) end
    screen.stroke()
  end
  -- the block and the window at the top end
  screen.level(math.min(15, t.body + 3))
  screen.rect(x0, top, 4, h)
  screen.fill()
  screen.level(0)
  screen.rect(x0 + 4, top, 3, 2)
  screen.fill()
  screen.level(15)
  screen.pixel(x0 + 7, top)
  screen.fill()
  -- the holes
  local scale = (x1 - x0) / fl.L
  local open = {}
  if opts.fingering then
    for i, hh in ipairs(fl:sorted()) do open[hh] = i <= opts.fingering - 1 end
  end
  for _, hh in ipairs(fl.holes) do
    local hx = x0 + hh.x * scale
    local r = math.max(1.2, hh.d / 2 * scale * opts.zoom)
    screen.aa(1)
    if opts.fingering and not open[hh] then
      -- a finger over it
      screen.level(12)
      screen.circle(hx, top + 0.5, r + 0.6)
      screen.fill()
    else
      screen.level(0)
      screen.circle(hx, top + 0.5, r)
      screen.fill()
      screen.level(t.body)
      screen.circle(hx, top + 0.5, r)
      screen.stroke()
      if (hh.wax or 0) > 0 then
        screen.level(6)
        screen.circle(hx, top + 0.5, r * math.min(1, hh.wax / hh.d * 2))
        screen.fill()
      end
    end
    screen.aa(0)
  end
  return scale
end

local function draw_puffs(x0, x1, y, fl, scale)
  if playing and playing.fl == fl and math.random() < 0.8 then
    -- air leaves by the window, the first open hole and the end
    local exits = { { x0 + 6, y - 4, 0, -1 } }
    local first = fl:sorted()[playing.k - 1]
    if first then exits[#exits + 1] = { x0 + first.x * scale, y - 4, 0, -1 } else exits[#exits + 1] = { x1, y, 1, 0 } end
    local e = exits[math.random(#exits)]
    puffs[#puffs + 1] = { x = e[1], y = e[2], vx = e[3] * 12 + (math.random() - 0.5) * 6, vy = e[4] * 12 + (math.random() - 0.5) * 4, life = 0.6 }
  end
  local keep = {}
  for _, p in ipairs(puffs) do
    p.life = p.life - 1 / W.FPS
    p.x, p.y = p.x + p.vx / W.FPS, p.y + p.vy / W.FPS
    if p.life > 0 then
      screen.level(math.floor(p.life * 12) + 1)
      screen.pixel(math.floor(p.x), math.floor(p.y))
      keep[#keep + 1] = p
    end
  end
  screen.fill()
  puffs = keep
end

-- ---------------------------------------------------------------- the rack

local rack_notes = {}
local function draw_rack()
  local t = Flute.TUBES[rack.ti]
  W.header("< " .. t.key .. " >", nil)
  local key = rack.ti .. ":" .. rack.bi
  if not rack_notes[key] then rack_notes[key] = Flute.new(rack.ti, rack.bi):pitch(1, 1) or false end
  for b = 1, 3 do
    local h = math.floor(Flute.BORES[b] * 300)
    local tmp = Flute.new(rack.ti, b)
    draw_tube(tmp, 10, 118, 16 + (b - 1) * 11, h, { zoom = 1 })
    if b == rack.bi then
      screen.level(12)
      screen.move(5, 16 + (b - 1) * 11 - h / 2) screen.line(5, 16 + (b - 1) * 11 + h / 2)
      screen.stroke()
    end
  end
  local f = rack_notes[key]
  screen.level(10)
  screen.move(64, 52)
  screen.text_center(string.format("%d mm bore, %d cm: %s", math.floor(Flute.BORES[rack.bi] * 1000 + 0.5), math.floor(Flute.L0 * 100), f and W.name_of(W.note_of(f)) or "?"))
  screen.level(4)
  screen.move(64, 61)
  screen.text_center(t.blurb)
end

local function rack_key(n, z)
  if n == 3 then
    local fl = Flute.new(rack.ti, rack.bi)
    if z == 1 then blow(fl, 1, 1.0, "rack") else stop() end
    return
  end
  if z == 0 then return end
  if n == 2 then
    if bench.flute and not bench.flute.cracked and not W.ask("wtake", "a tube is on the bench: K2 again puts it aside") then return end
    local fl = Flute.new(rack.ti, rack.bi)
    local said = "a " .. Flute.TUBES[rack.ti].key .. " tube on the bench"
    if W.P("apprentice") == 2 then
      if fl:cut_for(W.hz(W.target(1)) * 0.985) then said = "the apprentice has cut it for " .. W.name_of(W.target(1))
      else said = "too short for " .. W.name_of(W.target(1)) .. ": it will sound higher" end
    end
    bench.flute = fl
    cur.sx = fl.L - 0.002
    cur.x = fl.L * 0.6
    cur.k = 1
    W.set_page(2)
    W.dirty()
    W.say(said, 2.5)
  end
end

-- ---------------------------------------------------------------- the bench

local TX0, TX1, TY, TH = 4, 124, 18, 8

local function draw_bench()
  local fl = bench.flute
  if not fl then
    W.header("the bench", nil)
    screen.level(4)
    screen.move(64, 30)
    screen.text_center("no tube on the bench")
    screen.level(3)
    screen.move(64, 42)
    screen.text_center("the rack has tubes, or K2")
    screen.move(64, 50)
    screen.text_center("on the flute in the frame")
    return
  end
  local n = n_notes()
  local tool = TOOLS[cur.tool]
  local right
  if tool == "saw" then right = string.format("%d mm off", math.floor((fl.L - cur.sx) * 1000 + 0.5))
  elseif tool == "drill" then right = string.format("%.1f mm", cur.d * 1000)
  else
    local h = Flute.hole_at(fl, cur.x)
    right = h and string.format("%.1f mm%s", h.d * 1000, (h.wax or 0) > 0 and string.format(" -%.1f", h.wax * 1000) or "") or "no hole"
  end
  W.header(tool, right)
  local x1 = TX0 + fl.L / Flute.L0 * (TX1 - TX0)
  local scale = draw_tube(fl, TX0, x1, TY, TH, { zoom = 1.6, fingering = cur.k })
  draw_puffs(TX0, x1, TY, fl, scale)
  -- the tool
  if tool == "saw" then
    local x = TX0 + cur.sx * scale
    screen.level(12)
    for yy = TY - TH / 2 - 3, TY + TH / 2 + 2, 2 do screen.pixel(math.floor(x), yy) end
    screen.fill()
  else
    local x = TX0 + cur.x * scale
    screen.level(15)
    screen.move(x + 0.5, TY - TH / 2 - 5) screen.line(x + 0.5, TY - TH / 2 - 2)
    screen.stroke()
    if tool == "drill" then
      screen.level(8)
      screen.aa(1)
      screen.circle(x, TY - TH / 2 + 0.5, math.max(1.2, cur.d / 2 * scale * 1.6))
      screen.stroke()
      screen.aa(0)
    end
  end
  if fl.cracked then
    screen.level(15)
    screen.move(64, TY + 1)
    screen.text_center("cracked")
  end
  -- the scale at a glance: each fingering's note (a dot) and octave (a dash)
  local nt = fl:notes(n)
  local y0 = 45
  screen.level(3)
  screen.move(TX0, y0 + 0.5) screen.line(TX1, y0 + 0.5)
  screen.stroke()
  local sw = (TX1 - TX0) / n
  for k = 1, n do
    local cx = math.floor(TX0 + (k - 0.5) * sw)
    local r = nt.res[k]
    if k == cur.k then
      screen.level(4)
      screen.rect(cx - 2, 31, 5, 27)
      screen.stroke()
    end
    if r and r[1] then
      local c = W.cents(r[1].f, W.hz(W.target(k)))
      local yy = y0 - util.clamp(c / 50, -1, 1) * 12
      screen.level(math.abs(c) <= 5 and 15 or 9)
      screen.rect(cx - 1, math.floor(yy) - 1, 3, 3)
      screen.fill()
      if r[2] then
        local oc = 1200 * math.log(r[2].f / (2 * r[1].f)) / math.log(2)
        local oy = y0 - util.clamp(oc / 50, -1, 1) * 12
        screen.level(math.abs(oc) <= 10 and 12 or 6)
        screen.move(cx - 2, math.floor(oy) + 0.5) screen.line(cx + 3, math.floor(oy) + 0.5)
        screen.stroke()
      end
    end
  end
  -- the chosen fingering, in words
  local r = nt.res[cur.k]
  screen.level(10)
  screen.move(1, 63)
  if r and r[1] then
    local c = W.cents(r[1].f, W.hz(W.target(cur.k)))
    local oc = r[2] and (1200 * math.log(r[2].f / (2 * r[1].f)) / math.log(2)) or 0
    screen.text(string.format("%s %s  octave %s", W.name_of(W.target(cur.k)),
      math.abs(c) <= 5 and "ok" or string.format("%+d", math.floor(c + 0.5)),
      math.abs(oc) <= 10 and "ok" or string.format("%+d", math.floor(oc + 0.5))))
  end
end

local function bench_key(n, z)
  local fl = bench.flute
  if n == 3 and not W.held[1] then
    if not fl or fl.cracked then return end
    if z == 1 then blow(fl, cur.k, P, "bench") else stop() end
    return
  end
  if z == 0 or not fl then return end
  if W.held[1] and n == 2 then
    if fl.cracked then W.say("not a cracked tube") return end
    if flute and not W.ask("whang", "the frame has a flute: K1+K2 again puts it aside") then return end
    stop()
    flute = fl
    bench.flute = nil
    sel = util.clamp(sel, 1, n_notes())
    W.set_page(3)
    W.dirty()
    W.say("the flute is ready")
    return
  elseif W.held[1] and n == 3 then
    if W.ask("wscrap", "K1+K3 again: the tube to the scrap heap") then
      stop()
      bench.flute = nil
      W.dirty()
      W.say("thrown away")
    end
    return
  end
  if fl.cracked then W.say("it is cracked") return end
  local tool = TOOLS[cur.tool]
  if tool == "saw" then
    local off = fl.L - cur.sx
    if off > 0.06 and not W.ask("wsaw", string.format("K2 again: that cuts off %d mm", math.floor(off * 1000 + 0.5))) then return end
    local ok, why = fl:saw(cur.sx)
    if ok then W.tool(1, 0.5) W.say(string.format("%.1f mm off", why * 1000)) cur.sx = fl.L - 0.002 W.dirty()
    else W.say(why) end
  elseif tool == "drill" then
    local ok, why = fl:drill(cur.x, cur.d, max_holes())
    if ok then
      W.tool(4, 0.5)
      W.chips(TX0 + cur.x / Flute.L0 * (TX1 - TX0) - 1, TX0 + cur.x / Flute.L0 * (TX1 - TX0) + 1, TY - 3, 5)
      if why == "crack" then W.tool(5, 0.15) W.say("too close: the wall between cracked", 3) end
      W.dirty()
    else W.say(why) end
  elseif tool == "file" then
    local ok, h = fl:file(cur.x)
    if ok then W.tool(3, 0.3) W.say(string.format("filed to %.1f mm", h.d * 1000)) W.dirty() else W.say(h) end
  elseif tool == "wax" then
    local ok, h = fl:wax(cur.x, true)
    if ok then W.say("a dab of wax (E3 left scrapes it)") W.dirty() else W.say(h) end
  end
end

local function bench_enc(n, d)
  local fl = bench.flute
  if n == 1 then cur.tool = util.clamp(cur.tool + d, 1, #TOOLS) return end
  if not fl then return end
  if W.held[1] and n == 3 then
    cur.k = util.clamp(cur.k + d, 1, n_notes())
    if playing and playing.from == "bench" then blow(fl, cur.k, P, "bench") end
    return
  end
  local tool = TOOLS[cur.tool]
  if n == 2 then
    if tool == "saw" then cur.sx = util.clamp(cur.sx + d * 0.001, 0.08, fl.L)
    else cur.x = util.clamp(cur.x + d * 0.001, 0.05, fl.L) end
  elseif n == 3 then
    if tool == "drill" then cur.d = util.clamp(cur.d + d * 0.0005, 0.003, 0.02)
    elseif tool == "wax" and d < 0 then
      local ok = fl:wax(cur.x, false)
      if ok then W.say("the wax is off") W.dirty() end
    else
      cur.k = util.clamp(cur.k + d, 1, n_notes())
      if playing and playing.from == "bench" then blow(fl, cur.k, P, "bench") end
    end
  end
end

-- ---------------------------------------------------------------- the frame

local function pressure_name(p)
  if p < 0.8 then return "soft" end
  if p < 1.2 then return "normal" end
  if p < 1.45 then return "strong" end
  return "overblown"
end

local function draw_frame()
  local n = n_notes()
  local note = W.target(sel)
  local left
  if flute then
    local f = flute:pitch(sel, n)
    local c = f and W.cents(f, W.hz(note)) or 0
    left = string.format("%s  %s  %s", W.name_of(note), Flute.TUBES[flute.ti].key, math.abs(c) <= 5 and "ok" or string.format("%+d", math.floor(c + 0.5)))
    if playing and playing.fl == flute then
      local p = flute:voice(playing.k, n, playing.p)
      if p then left = left .. "  " .. W.name_of(W.note_of(p)) end
    end
  else
    left = "no flute: K2 for the rack"
  end
  W.header(left, nil)
  if flute then
    local x1 = 124
    local scale = draw_tube(flute, 6, x1, 28, 10, { zoom = 1.8, fingering = sel })
    draw_puffs(6, x1, 28, flute, scale)
    -- the scale, as fingerings to choose
    local sw = 116 / n
    for k = 1, n do
      local cx = math.floor(6 + (k - 0.5) * sw)
      screen.level(k == sel and 15 or 4)
      screen.rect(cx - 1, 42, 3, 3)
      if k == sel then screen.fill() else screen.stroke() end
      if sw >= 10 then
        local nm = W.name_of(W.target(k)):gsub("%d", "")
        screen.level(k == sel and 12 or 3)
        screen.move(cx + 1, 54)
        screen.text_center(nm)
      end
    end
  end
  screen.level(5)
  screen.move(1, 63)
  screen.text(HOWS[how])
  screen.move(127, 63)
  screen.text_right(pressure_name(P))
end

local function frame_key(n, z)
  if n == 3 then
    if not flute then if z == 1 then W.say("no flute yet: the rack has tubes") end return end
    if z == 1 then blow(flute, sel, P, "key") else if playing and playing.from == "key" then stop() end end
    return
  end
  if z == 0 then return end
  if n == 2 then
    if not flute then W.set_page(1) return end
    if bench.flute and not bench.flute.cracked and not W.ask("wbench", "a tube is on the bench: K2 again puts it aside") then return end
    stop()
    bench.flute = flute
    flute = nil
    cur.x = bench.flute.L * 0.5
    cur.sx = bench.flute.L - 0.002
    W.set_page(2)
    W.dirty()
    W.say("on the bench")
  end
end

local function frame_enc(n, d)
  if n == 1 then how = util.clamp(how + d, 1, #HOWS) W.say(HOWS[how])
  elseif n == 2 then
    sel = util.clamp(sel + d, 1, n_notes())
    if playing and playing.fl == flute then blow(flute, sel, P, playing.from) end
  else
    P = util.clamp(P + d * 0.05, 0.6, 2.0)
    if playing and playing.fl == flute then
      playing.p = P
      send(flute, playing.k, P)
    end
  end
end

-- ---------------------------------------------------------------- the module

function U.init(w) W = w end

function U.draw(page)
  if page == 1 then draw_rack() elseif page == 2 then draw_bench() else draw_frame() end
end

function U.enc(page, n, d)
  if page == 1 then
    if n == 2 then rack.ti = util.clamp(rack.ti + d, 1, #Flute.TUBES)
    elseif n == 3 then rack.bi = util.clamp(rack.bi + d, 1, 3) end
  elseif page == 2 then bench_enc(n, d)
  else frame_enc(n, d) end
end

function U.key(page, n, z)
  if page == 1 then rack_key(n, z) elseif page == 2 then bench_key(n, z) else frame_key(n, z) end
end

function U.leave() stop() held = {} end

function U.dump()
  return { flute = flute and flute:dump() or nil, bench = bench.flute and bench.flute:dump() or nil,
    ti = rack.ti, bi = rack.bi, sel = sel, P = P, how = how, k = cur.k }
end

function U.load(t)
  if not t then return end
  flute = Flute.load(t.flute)
  bench.flute = Flute.load(t.bench)
  rack.ti, rack.bi = t.ti or 1, t.bi or 2
  sel, P, how, cur.k = t.sel or 1, t.P or 1.0, t.how or 1, t.k or 1
end

function U.clamp_sel()
  sel = util.clamp(sel, 1, n_notes())
  cur.k = util.clamp(cur.k, 1, n_notes())
end

-- the workshop's own: a bamboo flute made for the notes of the frame
function U.demo()
  local hz = {}
  for k = 1, n_notes() do hz[k] = W.hz(W.target(k)) end
  flute = Flute.design(1, 2, hz)
end

function U.clear()
  stop()
  flute = nil
end

return U
