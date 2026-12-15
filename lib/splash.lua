-- the opening: the umdze's cymbals roll, the upper one bouncing on the
-- lower like a ball, quicker and quicker; a breath, the great stroke, and
-- its ring sweeps over the court and leaves the title behind it, while the
-- long horns lying across the court begin their call. Silent; any key
-- skips it.

local Title = include("lib/title")

local S = {}

S.DUR = 3.3
local WORD = "cham"
local SC = 3
local TY = 5                    -- the title's ascender line
local CX, CY = 64, 37           -- the cymbals: the lower one's rim
local ROLL0, D0, QUICKEN = 0.2, 0.26, 0.76
local H0, HB = 14, 16           -- the first bounce's height, and the breath's
local GREAT = 1.55
local SWEEP = 140               -- how fast the great stroke's ring spreads (px/s)
local HORN0, HORN2 = 1.9, 2.25  -- the first horn, then the second under it
local SUB0 = 2.35
-- the two dungchen lying across the court: mouthpiece, then bell
local HORNS = { { 6, 42, 100, 46 }, { 14, 48, 112, 52 } }

local function ease(x) x = util.clamp(x, 0, 1); return 1 - (1 - x) ^ 3 end
local function lv(x) return util.clamp(math.floor(x + 0.5), 0, 15) end

-- the same sweep every time
local function hash(i, k)
  local h = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
  return h - math.floor(h)
end

local cells, x0, strokes, last_roll
local function layout()
  if cells then return end
  cells = Title.cell_list(WORD, SC)
  x0 = math.floor(64 - Title.cells(WORD) * SC / 2)
  -- the roll: each gap shorter than the one before, each stroke softer
  strokes = {}
  local t, d = ROLL0, D0
  while d > 0.035 do
    strokes[#strokes + 1] = { t = t, a = 0.45 + 0.55 * d / D0 }
    t = t + d
    d = d * QUICKEN
  end
  strokes[#strokes + 1] = { t = t, a = 0.45 }
  last_roll = t
  strokes[#strokes + 1] = { t = GREAT, a = 1, great = true }
  -- when the great stroke's ring (flat, seen across the court) reaches
  -- each cell of the title
  for n, c in ipairs(cells) do
    local dx = x0 + c[1] + SC / 2 - CX
    local dy = (TY + c[2] + SC / 2 - CY) / 0.4
    c.t = GREAT + math.max(0, math.sqrt(dx * dx + dy * dy) - 12) / SWEEP + hash(n, 1) * 0.03
  end
end

-- how high the upper cymbal is over the lower one
local function lift(t)
  if t < ROLL0 then return H0 * (1 - (t / ROLL0) ^ 2) end
  if t < last_roll then
    -- a bouncing ball: the shorter the gap, the lower the bounce
    for k = 1, #strokes - 2 do
      local a, b = strokes[k].t, strokes[k + 1].t
      if t < b then
        local u = (t - a) / (b - a)
        return H0 * ((b - a) / D0) ^ 2 * 4 * u * (1 - u)
      end
    end
  end
  if t < GREAT then
    -- a breath: raised high, held, brought down hard
    local u = (t - last_roll) / (GREAT - last_roll)
    if u < 0.75 then return HB * ease(u / 0.75) end
    return HB * (1 - ((u - 0.75) / 0.25) ^ 2)
  end
  -- then held a little apart, so they ring
  return 2 * ease((t - GREAT - 0.1) / 0.3)
end

-- one cymbal seen edge on: the rim, the dome, the boss the strap goes through
local function cymbal(y, up, l)
  screen.level(lv(l))
  screen.rect(CX - 9, y, 19, 1)
  screen.rect(CX - 4, up and y - 1 or y + 1, 9, 1)
  screen.rect(CX - 1, up and y - 2 or y + 2, 3, 1)
  screen.fill()
end

local function ellipse(cx, cy, rx, ry)
  for k = 0, 28 do
    local a = k / 28 * 2 * math.pi
    local x, y = cx + rx * math.cos(a), cy + ry * math.sin(a)
    if k == 0 then screen.move(x, y) else screen.line(x, y) end
  end
  screen.stroke()
end

-- a horn: the tube widening to its bell; sounding, its breath runs along
-- it and the sound leaves the bell
local function horn(h, t, on, l0)
  local mx, my, bx, by = h[1], h[2], h[3], h[4]
  for x = mx, bx do
    local f = (x - mx) / (bx - mx)
    local y = math.floor(my + (by - my) * f + 0.5)
    local w = 1 + math.floor(f * 2.4)
    local run = 0.5 + 0.5 * math.sin((x - mx) * 0.45 - t * 16)
    screen.level(lv((3 + on * (3 + 5 * run)) * l0))
    screen.rect(x, y - w // 2, 1, w)
    screen.fill()
  end
  screen.level(lv((4 + 11 * on) * l0))
  screen.rect(bx + 1, by - 2, 2, 5)
  screen.fill()
  -- its stand, two thirds along
  local sx = math.floor(mx + (bx - mx) * 0.62)
  screen.level(lv(2 * l0))
  screen.rect(sx, math.floor(my + (by - my) * 0.62 + 0.5) + 2, 1, 2)
  screen.fill()
  if on > 0 then
    for j = 0, 2 do
      local d = ((t - HORN0) * 24 + j * 5) % 15
      local hh = 1 + d * 0.15
      screen.level(lv(6 * on * (1 - d / 15) * l0))
      screen.move(bx + 4 + d, by - hh)
      screen.line(bx + 4 + d, by + hh + 1)
      screen.stroke()
    end
  end
end

function S.draw(t)
  layout()
  screen.clear()
  screen.aa(0)
  screen.line_width(1)
  local fade = 1
  if t > S.DUR - 0.4 then fade = util.clamp((S.DUR - t) / 0.4, 0, 1) end
  local open = util.clamp(t / 0.25, 0, 1)
  -- the horns, quiet until after the great stroke
  horn(HORNS[1], t, ease((t - HORN0) / 0.3), open * fade)
  horn(HORNS[2], t, ease((t - HORN2) / 0.3), open * fade)
  -- each stroke's ring, spreading flat over the court
  local hit = 0
  for _, s in ipairs(strokes) do
    local a = t - s.t
    if a >= 0 then hit = math.exp(-a / 0.06) * s.a end
    local life = s.great and 0.7 or 0.35
    if a >= 0 and a < life then
      local rx = 12 + a * (s.great and SWEEP or 110)
      screen.level(lv((s.great and 12 or 7) * s.a * (1 - a / life) * fade))
      ellipse(CX, CY - 1, rx, rx * 0.4)
    end
  end
  -- the cymbals; they go once the rite has begun
  local cl = open * fade * (1 - util.clamp((t - GREAT - 0.4) / 0.5, 0, 1))
  if cl > 0 then
    local h = math.floor(lift(t) + 0.5)
    local l = (10 + 5 * hit) * cl
    cymbal(CY, false, l)
    cymbal(CY - 1 - h, true, l)
    if hit > 0.3 then
      screen.level(lv(15 * hit * cl))
      screen.rect(CX - 11, CY - 1, 1, 1)
      screen.rect(CX + 11, CY - 1, 1, 1)
      screen.fill()
    end
  end
  -- the title, left behind by the great stroke's ring
  for _, c in ipairs(cells) do
    local a = t - c.t
    if a >= 0 then
      screen.level(lv((6 + 9 * ease(a / 0.15)) * fade))
      screen.rect(x0 + c[1], TY + c[2], SC, SC)
      screen.fill()
    end
  end
  -- the line under it
  if t > SUB0 then
    screen.font_face(1)
    screen.font_size(8)
    screen.level(lv(util.clamp((t - SUB0) / 0.35, 0, 1) * 10 * fade))
    screen.move(64, 63)
    screen.text_center("a feast day in the courtyard")
  end
end

-- the grid: a ripple from the middle at each stroke of the roll, a wide
-- one for the great stroke, then the horns' drone low along the bottom
function S.grid(g, t, cols, rows)
  layout()
  local fade = util.clamp(S.DUR - t, 0, 1)
  for kx = 1, cols do
    for ky = 1, rows do
      -- on sixteen by eight, whatever the grid's size
      local x, y = (kx - 0.5) * 16 / cols + 0.5, (ky - 0.5) * 8 / rows + 0.5
      local l = 0
      local d = math.sqrt((x - 8.5) ^ 2 + ((y - 4.5) * 1.5) ^ 2)
      for _, s in ipairs(strokes) do
        local a = t - s.t
        local life = s.great and 0.7 or 0.35
        if a >= 0 and a < life then
          local r = a * (s.great and 22 or 16)
          l = math.max(l, (1 - math.min(1, math.abs(d - r))) * (1 - a / life) * (s.great and 9 or 6) * s.a)
        end
      end
      if y > 6.5 and t > HORN0 then
        l = math.max(l, (2 + math.sin(x * 0.6 - t * 6)) * util.clamp((t - HORN0) / 0.4, 0, 1))
      end
      g:led(kx, ky, lv(l * fade))
    end
  end
end

return S
