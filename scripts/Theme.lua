-- Theme.lua  心情主题：整套配色映射 + 背景画法 + 配乐。玩家可随时切换。
-- 做法：所有界面颜色都经过 G.tc() 走当前主题的 map()；暗影、灯笼等“实体”用原色绘制。
local G = require "Gfx"

local Theme = {}

local sin, cos, pi, floor, max, min = math.sin, math.cos, math.pi, math.floor, math.max, math.min
local RGBA = nvgRGBA

local function lerp(a, b, t) return a + (b - a) * t end

-- ---------------------------------------------------------------------------
-- 颜色映射
-- ---------------------------------------------------------------------------
local PAPER = { 236, 228, 208 }
local INK = { 30, 28, 32 }

local function mapInk(r, g, b)
    local mx, mn = max(r, g, b), min(r, g, b)
    if mx < 100 then
        -- 深色底板 → 宣纸
        local k = 0.05 + (mx / 100) * 0.08
        return lerp(PAPER[1], INK[1], k), lerp(PAPER[2], INK[2], k), lerp(PAPER[3], INK[3], k)
    end
    local sat = (mx - mn) / mx
    if sat < 0.42 then
        -- 浅色文字 / 中性色 → 墨色，越亮越浓
        local L = (0.299 * r + 0.587 * g + 0.114 * b) / 255
        local k = L ^ 0.8
        return lerp(PAPER[1], INK[1], k), lerp(PAPER[2], INK[2], k), lerp(PAPER[3], INK[3], k)
    end
    if r >= g and g >= b and g > 0.62 * r then
        return 178, 44, 36          -- 金黄系 → 朱砂
    end
    if g >= r and g >= b then
        return r * 0.32, g * 0.5, b * 0.42   -- 绿 → 石绿
    end
    return r * 0.72, g * 0.66, b * 0.72
end

local function mapIce(r, g, b)
    local mx, mn = max(r, g, b), min(r, g, b)
    if mx < 100 then return r * 0.6, g * 1.05 + 4, b * 1.25 + 8 end
    local sat = (mx - mn) / mx
    if r > b and sat > 0.2 then
        -- 暖色 → 冰蓝
        return b * 0.9 + 20, g * 0.95 + 12, r
    end
    return r * 0.86, g * 0.98, min(255, b * 1.04 + 6)
end

local function mapRain(r, g, b)
    local mx, mn = max(r, g, b), min(r, g, b)
    local L = 0.299 * r + 0.587 * g + 0.114 * b
    if mx < 100 then return L * 0.8 + 6, L * 0.88 + 9, L * 0.96 + 14 end
    local sat = (mx - mn) / mx
    if r >= g and g >= b and sat > 0.42 then
        return r, g * 0.9, b * 0.75      -- 路灯般的暖黄保留
    end
    return lerp(r, L * 0.92, 0.5), lerp(g, L * 1.0, 0.5), lerp(b, min(255, L * 1.1), 0.5)
end

-- ---------------------------------------------------------------------------
-- 背景
-- ---------------------------------------------------------------------------
local seeds_ = nil
local function seeds()
    if seeds_ then return seeds_ end
    seeds_ = {}
    for i = 1, 90 do
        seeds_[i] = { x = math.random(), y = math.random(), a = math.random(), b = math.random(), c = math.random() }
    end
    return seeds_
end

local function fillRect(x, y, w, h, paint)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgRect(vg, x, y, w, h)
    nvgFillPaint(vg, paint)
    nvgFill(vg)
end

local function glow(x, y, r, cr, cg, cb, a)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgCircle(vg, x, y, r)
    nvgFillPaint(vg, nvgRadialGradient(vg, x, y, 0, r, RGBA(cr, cg, cb, floor(a)), RGBA(cr, cg, cb, 0)))
    nvgFill(vg)
end

--- 一层远山剪影
local function ridge(baseY, amp, freq, phase, color, W, H, fade)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgMoveTo(vg, 0, H)
    local n = 36
    for i = 0, n do
        local u = i / n
        local y = baseY - amp * (0.55 * sin(u * freq + phase) + 0.3 * sin(u * freq * 2.3 + phase * 1.7) + 0.15 * sin(u * freq * 5.1 + phase))
        nvgLineTo(vg, u * W, y)
    end
    nvgLineTo(vg, W, H)
    nvgClosePath(vg)
    if fade then
        nvgFillPaint(vg, nvgLinearGradient(vg, 0, baseY - amp * 0.5, 0, H, color, fade))
    else
        nvgFillColor(vg, color)
    end
    nvgFill(vg)
end

local function bgFirefly(cx, cy, W, H)
    local vg = G.vg
    local sd = seeds()
    fillRect(0, 0, W, H, nvgLinearGradient(vg, 0, 0, 0, H, RGBA(9, 12, 34, 255), RGBA(16, 30, 48, 255)))
    glow(W * 0.84, H * 0.19, 260, 120, 140, 220, 46)
    G.circle(W * 0.84, H * 0.19, 34, RGBA(226, 232, 255, 230))
    G.circle(W * 0.84 + 12, H * 0.19 - 8, 30, RGBA(13, 17, 42, 255))
    for i = 1, 70 do
        local s = sd[i]
        local a = 90 + 110 * sin(G.t * (0.5 + s.a * 1.5) + s.b * 6.28)
        G.circle(s.x * W, s.y * H, 0.6 + s.c * 1.6, RGBA(210, 225, 255, floor(max(20, a))))
    end
    glow(cx, cy, min(W, H) * 0.75, 255, 190, 110, 34)
    for i = 71, 84 do
        local f = sd[i]
        local sp = 0.2 + f.a * 0.4
        local x = (f.x + sin(G.t * sp + f.b * 6) * 0.05) * W
        local y = (f.y + cos(G.t * sp * 0.8 + f.b * 6) * 0.04) * H
        local a = 0.5 + 0.5 * sin(G.t * 2 * sp + f.b * 12)
        glow(x, y, 16 + f.c * 12, 200, 255, 140, 60 * a)
        G.circle(x, y, 1.5 + f.c, RGBA(230, 255, 180, floor(200 * a)))
    end
    ridge(H - 30, 22, 9, 1.3, RGBA(6, 10, 22, 255), W, H)
end

local function bgInk(cx, cy, W, H)
    local vg = G.vg
    local sd = seeds()
    fillRect(0, 0, W, H, nvgLinearGradient(vg, 0, 0, 0, H, RGBA(242, 235, 218, 255), RGBA(226, 216, 194, 255)))
    -- 纸纹
    for i = 1, 40 do
        local s = sd[i]
        G.rrect(s.x * W, s.y * H, 30 + s.a * 90, 1.2, 0.6, RGBA(120, 100, 70, 14))
    end
    -- 朱日
    glow(W * 0.8, H * 0.25, 150, 200, 60, 40, 40)
    G.circle(W * 0.8, H * 0.25, 46, RGBA(196, 58, 44, 215))
    -- 远山三叠，淡墨到浓墨
    ridge(H * 0.36, 70, 7, 0.6 + G.t * 0.004, RGBA(60, 66, 74, 60), W, H * 0.52, RGBA(60, 66, 74, 0))
    ridge(H * 0.40, 90, 5, 2.4, RGBA(50, 54, 62, 84), W, H * 0.56, RGBA(50, 54, 62, 0))
    -- 云气
    for i = 41, 48 do
        local s = sd[i]
        local x = ((s.x + G.t * 0.006 * (0.4 + s.a)) % 1.3 - 0.15) * W
        local y = H * (0.3 + s.y * 0.22)
        nvgBeginPath(vg)
        nvgEllipse(vg, x, y, 150 + s.b * 120, 18 + s.c * 14)
        nvgFillPaint(vg, nvgRadialGradient(vg, x, y, 4, 190 + s.b * 100, RGBA(244, 238, 224, 150), RGBA(244, 238, 224, 0)))
        nvgFill(vg)
    end
    -- 地面墨晕
    glow(cx, cy, min(W, H) * 0.7, 120, 96, 60, 30)
    for i = 1, 3 do
        G.ring(cx, cy, 120 + i * 95, RGBA(40, 36, 34, 22 - i * 5), 1.5)
    end
    -- 近景：竹
    for k = 0, 2 do
        local bx = 26 + k * 34
        local sway = sin(G.t * 0.7 + k) * 5
        nvgBeginPath(vg)
        nvgMoveTo(vg, bx, H)
        nvgQuadTo(vg, bx + sway * 0.5, H * 0.8, bx + sway, H * (0.62 + k * 0.03))
        nvgStrokeColor(vg, RGBA(34, 40, 36, 150 - k * 30))
        nvgStrokeWidth(vg, 7 - k)
        nvgStroke(vg)
        for j = 0, 4 do
            local ly = H * (0.66 + k * 0.03) + j * 44
            local lx = bx + sway * (1 - j * 0.2)
            nvgBeginPath(vg)
            nvgMoveTo(vg, lx, ly)
            nvgQuadTo(vg, lx + 34, ly - 14 + sin(G.t + j) * 3, lx + 66, ly + 6)
            nvgQuadTo(vg, lx + 30, ly + 2, lx, ly)
            nvgFillColor(vg, RGBA(34, 40, 36, 120 - k * 25))
            nvgFill(vg)
        end
    end
    ridge(H - 26, 20, 11, 4.1, RGBA(28, 28, 32, 235), W, H)
    -- 飘落的墨点 / 花瓣
    for i = 60, 72 do
        local s = sd[i]
        local y = ((s.y + G.t * (0.02 + s.a * 0.03)) % 1) * H
        local x = (s.x + sin(G.t * 0.6 + s.b * 6) * 0.03) * W
        G.circle(x, y, 2 + s.c * 2.5, RGBA(190, 70, 60, 110))
    end
end

local function bgIce(cx, cy, W, H)
    local vg = G.vg
    local sd = seeds()
    fillRect(0, 0, W, H, nvgLinearGradient(vg, 0, 0, 0, H, RGBA(6, 20, 46, 255), RGBA(14, 52, 84, 255)))
    -- 极光
    for k = 0, 2 do
        nvgBeginPath(vg)
        local y0 = H * (0.12 + k * 0.07)
        nvgMoveTo(vg, 0, y0)
        for i = 0, 24 do
            local u = i / 24
            nvgLineTo(vg, u * W, y0 + sin(u * 5 + G.t * 0.3 + k * 2) * 40)
        end
        for i = 24, 0, -1 do
            local u = i / 24
            nvgLineTo(vg, u * W, y0 + 120 + sin(u * 4 + G.t * 0.25 + k) * 50)
        end
        nvgClosePath(vg)
        nvgFillPaint(vg, nvgLinearGradient(vg, 0, y0 - 40, 0, y0 + 170, RGBA(90, 255, 220, 46 - k * 10), RGBA(90, 160, 255, 0)))
        nvgFill(vg)
    end
    ridge(H * 0.44, 110, 6, 1.1, RGBA(120, 180, 230, 50), W, H * 0.6, RGBA(120, 180, 230, 0))
    ridge(H * 0.47, 80, 9, 3.0, RGBA(170, 220, 255, 56), W, H * 0.62, RGBA(170, 220, 255, 0))
    glow(cx, cy, min(W, H) * 0.75, 120, 210, 255, 36)
    for i = 1, 3 do
        G.ring(cx, cy, 120 + i * 95, RGBA(190, 235, 255, 26 - i * 5), 1.5)
    end
    -- 飘雪
    for i = 1, 70 do
        local s = sd[i]
        local y = ((s.y + G.t * (0.03 + s.a * 0.05)) % 1) * H
        local x = (s.x + sin(G.t * 0.5 + s.b * 6) * 0.04) * W
        G.circle(x, y, 1 + s.c * 2.4, RGBA(230, 245, 255, floor(120 + 100 * s.a)))
    end
    ridge(H - 28, 18, 13, 2.2, RGBA(200, 232, 250, 235), W, H)
end

local function bgRain(cx, cy, W, H)
    local vg = G.vg
    local sd = seeds()
    fillRect(0, 0, W, H, nvgLinearGradient(vg, 0, 0, 0, H, RGBA(14, 19, 30, 255), RGBA(26, 35, 48, 255)))
    -- 偶尔的远天微光
    local ft = (G.t % 17)
    if ft < 0.25 then
        fillRect(0, 0, W, H, nvgLinearGradient(vg, 0, 0, 0, H, RGBA(190, 210, 250, floor(55 * (1 - ft * 4))), RGBA(190, 210, 250, 0)))
    end
    -- 月霭微晕（偏向右上留白，不遮标题）
    glow(W * 0.82, H * 0.22, 220, 120, 150, 195, 32)
    -- 远处屋檐剪影与柔和檐灯
    ridge(H * 0.36, 22, 3, 0.5, RGBA(9, 13, 21, 240), W, H * 0.44)
    for k = 0, 3 do
        local x = W * (0.12 + k * 0.26)
        local y = H * 0.368 + sin(k * 2.1) * 8
        glow(x, y, 56, 255, 188, 108, 46 + 10 * sin(G.t * 2 + k))
        G.circle(x, y, 4.2, RGBA(255, 220, 156, 215))
    end
    -- 灯下湿地的柔暖反光
    glow(cx, cy, min(W, H) * 0.72, 255, 192, 118, 46)
    nvgBeginPath(vg)
    nvgEllipse(vg, cx, cy + 118, 165, 28)
    nvgFillPaint(vg, nvgRadialGradient(vg, cx, cy + 118, 4, 170, RGBA(255, 200, 130, 52), RGBA(255, 200, 130, 0)))
    nvgFill(vg)
    -- 水洼涟漪
    for i = 60, 76 do
        local s = sd[i]
        local ph = (G.t * (0.5 + s.a * 0.5) + s.b * 3) % 1.6
        if ph < 1 then
            nvgBeginPath(vg)
            nvgEllipse(vg, s.x * W, H * (0.5 + s.y * 0.46), 6 + ph * 34, (6 + ph * 34) * 0.32)
            nvgStrokeColor(vg, RGBA(170, 194, 220, floor(86 * (1 - ph))))
            nvgStrokeWidth(vg, 1.4)
            nvgStroke(vg)
        end
    end
    -- 细密斜雨丝
    nvgBeginPath(vg)
    for i = 1, 68 do
        local s = sd[i]
        local y = ((s.y + G.t * (0.9 + s.a * 0.6)) % 1.1 - 0.05) * H
        local x = ((s.x - G.t * 0.08) % 1.1 - 0.05) * W
        local len = 26 + s.c * 34
        nvgMoveTo(vg, x, y)
        nvgLineTo(vg, x - len * 0.18, y + len)
    end
    nvgStrokeColor(vg, RGBA(175, 196, 226, 68))
    nvgStrokeWidth(vg, 1.35)
    nvgStroke(vg)
    ridge(H - 26, 14, 8, 5.0, RGBA(8, 10, 16, 255), W, H)
end

-- ---------------------------------------------------------------------------
-- 主题表
-- fg/fg2：人物剪影与强调线的原色；accent：点缀色；light：是否浅色底
-- ---------------------------------------------------------------------------
Theme.LIST = {
    {
        id = "ink", name = "水墨江湖", mood = "宣纸、远山、朱砂印。静下来，落一笔。",
        light = true, map = mapInk, bg = bgInk, music = "audio/music/ink_loop.ogg",
        fg = { 30, 28, 32 }, fg2 = { 96, 90, 86 }, accent = { 190, 50, 38 }, paper = { 236, 228, 208 },
        swatch = { { 236, 228, 208 }, { 30, 28, 32 }, { 190, 50, 38 } },
    },
    {
        id = "ice", name = "冰蓝极夜", mood = "极光、落雪、清冷的铃。想一个人待会儿的时候。",
        light = false, map = mapIce, bg = bgIce, music = "audio/music/ice_loop.ogg",
        fg = { 226, 244, 255 }, fg2 = { 130, 180, 220 }, accent = { 110, 220, 255 }, paper = { 10, 30, 58 },
        swatch = { { 10, 34, 64 }, { 150, 225, 255 }, { 230, 246, 255 } },
    },
    {
        id = "rain", name = "雨夜听灯", mood = "檐下雨声，一盏暖灯。适合慢一点。",
        light = false, map = mapRain, bg = bgRain, music = "audio/music/rain_loop.ogg",
        fg = { 222, 228, 236 }, fg2 = { 130, 142, 158 }, accent = { 255, 196, 120 }, paper = { 24, 30, 40 },
        swatch = { { 24, 30, 40 }, { 150, 165, 185 }, { 255, 196, 120 } },
    },
    {
        id = "firefly", name = "萤火长夜", mood = "星空、流萤、暖色的光。最初的那个夜晚。",
        light = false, map = nil, bg = bgFirefly, music = "audio/music/night_loop.ogg",
        fg = { 238, 240, 252 }, fg2 = { 150, 165, 205 }, accent = { 255, 208, 120 }, paper = { 16, 22, 46 },
        swatch = { { 12, 18, 40 }, { 255, 208, 120 }, { 200, 255, 140 } },
    },
}
Theme.BY_ID = {}
for _, t in ipairs(Theme.LIST) do Theme.BY_ID[t.id] = t end

Theme.cur = Theme.LIST[1]

function Theme.Set(id)
    Theme.cur = Theme.BY_ID[id] or Theme.LIST[1]
    G.theme = Theme.cur
end

function Theme.Background(cx, cy)
    G.raw = true
    Theme.cur.bg(cx, cy, G.W, G.H)
    G.raw = false
end

--- 原色取用（不经映射）
function Theme.Fg(a) local c = Theme.cur.fg; return RGBA(c[1], c[2], c[3], floor(a or 255)) end
function Theme.Fg2(a) local c = Theme.cur.fg2; return RGBA(c[1], c[2], c[3], floor(a or 255)) end
function Theme.Accent(a) local c = Theme.cur.accent; return RGBA(c[1], c[2], c[3], floor(a or 255)) end
function Theme.Paper(a) local c = Theme.cur.paper; return RGBA(c[1], c[2], c[3], floor(a or 255)) end

G.theme = Theme.cur

return Theme
