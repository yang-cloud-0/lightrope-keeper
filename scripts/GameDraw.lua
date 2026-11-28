-- GameDraw.lua  对局画面：背景、灯笼、暗影、光绳、特效、HUD 与对局内弹层
local G = require "Gfx"
local Data = require "Data"
local Game = require "Game"
local Save = require "Save"
local Sfx = require "Sfx"
local Theme = require "Theme"
local Goals = require "Goals"

local D = {}
local nvgRGBA = G.tc

local sin, cos, pi, floor, max, min, sqrt = math.sin, math.cos, math.pi, math.floor, math.max, math.min, math.sqrt

-- ---------------------------------------------------------------------------
-- 背景（菜单与对局共用）
-- ---------------------------------------------------------------------------
function D.Background(cx, cy)
    -- 菜单与对局共用的全屏动态背景，由当前心情主题绘制
    Theme.Background(cx, cy)
end

-- ---------------------------------------------------------------------------
-- 灯笼
-- ---------------------------------------------------------------------------
function D.Lantern(x, y, color, hpRatio, hitT, scale)
    local vg = G.vg
    scale = scale or 1
    local flick = 1 + 0.06 * sin(G.t * 9) + 0.04 * sin(G.t * 23)
    local c = color
    if hitT and hitT > 0 then c = { 255, 110, 90 } end
    G.glow(x, y, 190 * scale * flick * (0.55 + 0.45 * hpRatio), c, 110)
    nvgSave(vg)
    nvgTranslate(vg, x, y)
    nvgScale(vg, scale, scale)
    -- 提手
    nvgBeginPath(vg)
    nvgMoveTo(vg, -14, -44)
    nvgQuadTo(vg, 0, -66, 14, -44)
    nvgStrokeColor(vg, nvgRGBA(90, 60, 40, 255))
    nvgStrokeWidth(vg, 4)
    nvgStroke(vg)
    -- 灯身
    nvgBeginPath(vg)
    nvgEllipse(vg, 0, 0, 36, 42)
    nvgFillPaint(vg, nvgRadialGradient(vg, 0, 4, 4, 44, G.rgba(255, 250, 220, 255), G.rgba(c[1], c[2] * 0.8, c[3] * 0.6, 255)))
    nvgFill(vg)
    -- 竹骨
    nvgStrokeColor(vg, nvgRGBA(120, 70, 40, 120))
    nvgStrokeWidth(vg, 2)
    for _, rx in ipairs({ 12, 24 }) do
        nvgBeginPath(vg)
        nvgEllipse(vg, 0, 0, rx, 42)
        nvgStroke(vg)
    end
    -- 上下盖
    G.rrect(-22, -48, 44, 10, 4, nvgRGBA(96, 58, 40, 255))
    G.rrect(-18, 38, 36, 9, 4, nvgRGBA(96, 58, 40, 255))
    -- 穗
    nvgBeginPath(vg)
    nvgMoveTo(vg, 0, 47)
    nvgLineTo(vg, sin(G.t * 2) * 3, 70)
    nvgStrokeColor(vg, nvgRGBA(220, 90, 70, 255))
    nvgStrokeWidth(vg, 3)
    nvgStroke(vg)
    -- 火苗
    local fh = 16 * flick
    nvgBeginPath(vg)
    nvgMoveTo(vg, 0, -fh)
    nvgQuadTo(vg, 9, 2, 0, 10)
    nvgQuadTo(vg, -9, 2, 0, -fh)
    nvgFillColor(vg, nvgRGBA(255, 255, 240, 235))
    nvgFill(vg)
    nvgRestore(vg)
end

-- ---------------------------------------------------------------------------
-- 暗影
-- ---------------------------------------------------------------------------
local BODY = { 16, 14, 34 }

local function eyes(r, c, a, spread, size)
    spread = spread or 0.36
    size = size or 0.15
    G.circle(-r * spread, -r * 0.1, r * size, G.col(c, a))
    G.circle(r * spread, -r * 0.1, r * size, G.col(c, a))
end

local function blob(r, wob, t, n)
    local vg = G.vg
    nvgBeginPath(vg)
    n = n or 10
    for i = 0, n do
        local a = i / n * pi * 2
        local rr = r * (1 + wob * sin(a * 3 + t * 3) + wob * 0.6 * sin(a * 5 - t * 2))
        local x, y = cos(a) * rr, sin(a) * rr
        if i == 0 then nvgMoveTo(vg, x, y) else nvgLineTo(vg, x, y) end
    end
    nvgClosePath(vg)
end

function D.Enemy(e)
    local vg = G.vg
    local def = e.def
    local c = def.color
    local r = e.r
    local alpha = e.born
    if e.hidden then alpha = alpha * 0.16 end
    local a255 = 255 * alpha
    local etype = e.type
    nvgSave(vg)
    nvgTranslate(vg, e.x, e.y)
    G.glow(0, 0, r * 2.4, c, 70 * alpha)
    local bodyCol = G.col(BODY, a255)
    if e.flash > 0 then bodyCol = G.rgba(255, 255, 255, a255) end
    local rim = G.col(c, 230 * alpha)

    if etype == "dart" then
        local ang = math.atan(e.vy or 0, e.vx or 1)
        nvgRotate(vg, ang)
        nvgBeginPath(vg)
        nvgMoveTo(vg, r * 1.3, 0)
        nvgLineTo(vg, -r, r * 0.8)
        nvgLineTo(vg, -r * 0.5, 0)
        nvgLineTo(vg, -r, -r * 0.8)
        nvgClosePath(vg)
        nvgFillColor(vg, bodyCol)
        nvgFill(vg)
        nvgStrokeColor(vg, rim)
        nvgStrokeWidth(vg, 2.5)
        nvgStroke(vg)
        G.circle(r * 0.3, 0, r * 0.2, G.col(c, a255))
    elseif etype == "cutter" then
        nvgSave(vg)
        nvgRotate(vg, e.dizzy > 0 and sin(e.t * 20) * 0.3 or e.t * 7)
        for i = 0, 2 do
            nvgRotate(vg, pi * 2 / 3)
            nvgBeginPath(vg)
            nvgMoveTo(vg, 0, -r * 0.3)
            nvgLineTo(vg, r * 1.45, 0)
            nvgLineTo(vg, 0, r * 0.3)
            nvgClosePath(vg)
            nvgFillColor(vg, G.col(c, 220 * alpha))
            nvgFill(vg)
        end
        nvgRestore(vg)
        G.circle(0, 0, r * 0.72, bodyCol)
        G.ring(0, 0, r * 0.72, rim, 2.5)
        if e.dizzy > 0 then
            G.text("@", 0, -r - 14 + sin(e.t * 10) * 3, 22, G.rgba(255, 230, 120, a255), "c", false)
            eyes(r * 0.7, { 255, 230, 120 }, a255, 0.4, 0.2)
        else
            eyes(r * 0.7, c, a255, 0.4, 0.2)
        end
    elseif etype == "boss" then
        local pulse = 1 + 0.04 * sin(e.t * (e.enraged and 7 or 3))
        if e.enraged then
            -- 暴怒：周身泛起赤色光晕
            G.glow(0, 0, r * 1.9, { 255, 60, 90 }, (90 + 50 * sin(e.t * 7)) * alpha)
        end
        if e.charging > 0 then
            -- 冲撞预警：指向灯笼的线
            local S = Game.S
            local dx, dy = S.cx - e.x, S.cy - e.y
            local d = max(1, sqrt(dx * dx + dy * dy))
            G.line(0, 0, dx / d * 260, dy / d * 260, G.rgba(255, 80, 120, 120 + 100 * sin(G.t * 30)), 8)
        end
        for i = 0, 9 do
            local a = i / 10 * pi * 2 + e.t * 0.4
            nvgBeginPath(vg)
            nvgMoveTo(vg, cos(a - 0.16) * r * 0.9, sin(a - 0.16) * r * 0.9)
            nvgLineTo(vg, cos(a) * r * (1.3 + 0.08 * sin(e.t * 4 + i)), sin(a) * r * (1.3 + 0.08 * sin(e.t * 4 + i)))
            nvgLineTo(vg, cos(a + 0.16) * r * 0.9, sin(a + 0.16) * r * 0.9)
            nvgClosePath(vg)
            nvgFillColor(vg, G.col(c, 200 * alpha))
            nvgFill(vg)
        end
        nvgScale(vg, pulse, pulse)
        blob(r, 0.03, e.t, 16)
        nvgFillColor(vg, bodyCol)
        nvgFill(vg)
        nvgStrokeColor(vg, rim)
        nvgStrokeWidth(vg, 4)
        nvgStroke(vg)
        eyes(r, c, a255, 0.36, 0.13)
        G.circle(0, -r * 0.42, r * 0.1, G.col(c, a255))
        nvgBeginPath(vg)
        nvgMoveTo(vg, -r * 0.34, r * 0.34)
        nvgQuadTo(vg, 0, r * 0.2, r * 0.34, r * 0.34)
        nvgStrokeColor(vg, G.col(c, a255))
        nvgStrokeWidth(vg, 4)
        nvgStroke(vg)
    else
        local wob = 0.06
        if etype == "splitter" then
            -- 双瓣
            nvgBeginPath(vg)
            nvgCircle(vg, -r * 0.42, 0, r * 0.72)
            nvgCircle(vg, r * 0.42, 0, r * 0.72)
            nvgFillColor(vg, bodyCol)
            nvgFill(vg)
            G.ring(-r * 0.42, 0, r * 0.72, rim, 2.5)
            G.ring(r * 0.42, 0, r * 0.72, rim, 2.5)
            G.circle(-r * 0.42, -2, r * 0.16, G.col(c, a255))
            G.circle(r * 0.42, -2, r * 0.16, G.col(c, a255))
        else
            if etype == "brute" then
                -- 角
                for i = -1, 1, 2 do
                    nvgBeginPath(vg)
                    nvgMoveTo(vg, i * r * 0.45, -r * 0.75)
                    nvgLineTo(vg, i * r * 0.95, -r * 1.35)
                    nvgLineTo(vg, i * r * 0.8, -r * 0.5)
                    nvgClosePath(vg)
                    nvgFillColor(vg, rim)
                    nvgFill(vg)
                end
                wob = 0.035
            end
            if etype == "wisp" or etype == "mini" or etype == "phantom" then
                -- 拖尾
                local vx, vy = e.vx or 0, e.vy or 0
                local sp = max(1, sqrt(vx * vx + vy * vy))
                nvgBeginPath(vg)
                nvgMoveTo(vg, -vy / sp * r * 0.7, vx / sp * r * 0.7)
                nvgLineTo(vg, -vx / sp * r * 2.0 + sin(e.t * 6) * 5, -vy / sp * r * 2.0 + cos(e.t * 6) * 5)
                nvgLineTo(vg, vy / sp * r * 0.7, -vx / sp * r * 0.7)
                nvgClosePath(vg)
                nvgFillColor(vg, G.col(BODY, a255 * 0.9))
                nvgFill(vg)
            end
            blob(r, wob, e.t, 12)
            nvgFillColor(vg, bodyCol)
            nvgFill(vg)
            nvgStrokeColor(vg, rim)
            nvgStrokeWidth(vg, etype == "brute" and 4 or 2.5)
            nvgStroke(vg)
            if etype == "bomber" then
                local p = 0.5 + 0.5 * sin(e.t * 6)
                G.glow(0, 0, r * 0.9, { 255, 190, 90 }, (120 + 120 * p) * alpha)
                G.circle(0, 0, r * (0.26 + 0.08 * p), G.rgba(255, 220, 140, a255))
            else
                eyes(r, c, a255)
            end
            if e.armor then
                for i = 0, 2 do
                    local a0 = i * pi * 2 / 3 + e.t * 0.8
                    nvgBeginPath(vg)
                    nvgArc(vg, 0, 0, r + 7, a0, a0 + 1.6, NVG_CW)
                    nvgStrokeColor(vg, G.rgba(190, 225, 255, 240 * alpha))
                    nvgStrokeWidth(vg, 5)
                    nvgStroke(vg)
                end
            end
        end
    end
    -- 新暗影的辨识标记与精英金边（仍在暗影的局部坐标系中）
    if etype == "healer" then
        local cc = G.rgba(150, 255, 190, a255)
        G.rrect(-3, -r - 22, 6, 18, 2, cc)
        G.rrect(-9, -r - 16, 18, 6, 2, cc)
        if e.healT and e.healT < 0.5 then
            local k = 1 - e.healT / 0.5
            G.ring(0, 0, r + 6 + 40 * k, G.rgba(120, 255, 170, 200 * (1 - k) * alpha), 3)
        end
    elseif etype == "leech" then
        G.ring(0, r * 0.3, r * 0.34, G.col(c, a255), 3)
        if (e.eaten or 0) > 0 then G.text(tostring(e.eaten), 0, -r - 14, 18, G.col(c, a255), "c", false) end
    elseif etype == "twin" then
        G.circle(0, -r - 8, 4, G.col(c, a255))
    elseif etype == "blink" and e.blinkWarn then
        local k = 0.5 + 0.5 * sin(G.t * 30)
        G.glow(0, 0, r * 2.2, { 205, 160, 255 }, 160 * k * alpha)
        G.ring(0, 0, r + 8, G.rgba(220, 180, 255, 230 * alpha), 3)
    end
    if e.elite then
        G.ring(0, 0, r + 9, G.rgba(255, 214, 110, 235 * alpha), 3)
        G.ring(0, 0, r + 15, G.rgba(255, 214, 110, 110 * alpha), 1.5)
    end
    nvgRestore(vg)

    if e.slowT > 0 then
        G.ring(e.x, e.y, r + 5, G.rgba(170, 230, 255, 170), 2)
    end
    -- 血条（多血暗影受伤后显示）
    if e.maxHp > 1 and e.hp < e.maxHp and not e.dead then
        local w = e.type == "boss" and 150 or r * 1.8
        local x, y = e.x - w / 2, e.y - r - (e.type == "boss" and 44 or 16)
        G.rrect(x, y, w, 6, 3, nvgRGBA(0, 0, 0, 160))
        G.rrect(x, y, max(3, w * e.hp / e.maxHp), 6, 3, G.col(c, 255))
    end
end

-- 灯笼与暗影是“实体”，不随主题改色
local lanternRaw, enemyRaw = D.Lantern, D.Enemy
function D.Lantern(x, y, color, hpRatio, hitT, scale)
    G.raw = true
    lanternRaw(x, y, color, hpRatio, hitT, scale)
    G.raw = false
end
function D.Enemy(e)
    G.raw = true
    enemyRaw(e)
    G.raw = false
end

-- ---------------------------------------------------------------------------
-- 光绳
-- ---------------------------------------------------------------------------
local function strokeRope(pts, hx, hy, color, w)
    local vg = G.vg
    nvgBeginPath(vg)
    nvgMoveTo(vg, pts[1].x, pts[1].y)
    for i = 2, #pts do nvgLineTo(vg, pts[i].x, pts[i].y) end
    nvgLineTo(vg, hx, hy)
    nvgStrokeColor(vg, color)
    nvgStrokeWidth(vg, w)
    nvgStroke(vg)
end

function D.Rope(S)
    local vg = G.vg
    local pts = S.rope.pts
    local head = S.head
    local lc = S.lantern.def.color
    if head.active and #pts >= 1 then
        nvgLineCap(vg, NVG_ROUND)
        nvgLineJoin(vg, NVG_ROUND)
        local full = S.rope.len / S.stats.ropeLen
        strokeRope(pts, head.x, head.y, G.col(lc, 40), 26)
        strokeRope(pts, head.x, head.y, G.col(lc, 110), 12)
        strokeRope(pts, head.x, head.y, G.rgba(255, 252, 235, 255), 4.5)
        -- 绳尾提示（接近上限时渐变为琥珀红）
        if full > 0.85 then
            local k = min(1, (full - 0.85) / 0.15)
            G.circle(pts[1].x, pts[1].y, 6 + 2 * k, G.rgba(255, 190 - 70 * k, 120 - 20 * k, 235))
        else
            G.circle(pts[1].x, pts[1].y, 5, G.col(lc, 220))
        end
    end
    if head.active then
        local pulse = 1 + 0.08 * sin(G.t * 10)
        G.glow(head.x, head.y, 54 * pulse, lc, 200)
        G.circle(head.x, head.y, 11, G.rgba(255, 255, 245, 255))
        if S.stats.toughCd > 0 and S.toughT <= 0 then
            G.ring(head.x, head.y, 20, G.rgba(230, 200, 150, 220), 3)
        end
    elseif head.stun > 0 then
        G.text("×", head.x, head.y, 40, G.rgba(255, 110, 110, 230))
    end
end

-- ---------------------------------------------------------------------------
-- 特效
-- ---------------------------------------------------------------------------
local function drawFx(S)
    local vg = G.vg
    for _, f in ipairs(S.fields) do
        local k = 1 - f.t / f.life
        G.glow(f.x, f.y, f.r, { 255, 120, 60 }, 110 * k, f.r * 0.5)
        G.ring(f.x, f.y, f.r * (0.96 + 0.04 * sin(G.t * 12)), G.rgba(255, 160, 90, 190 * k), 3)
    end
    for _, s in ipairs(S.seals) do
        local k = 1 - s.t / s.life
        local p = s.t / s.life
        local poly = s.poly
        nvgBeginPath(vg)
        nvgMoveTo(vg, poly[1].x, poly[1].y)
        for i = 2, #poly do nvgLineTo(vg, poly[i].x, poly[i].y) end
        nvgClosePath(vg)
        if s.echo then
            nvgFillColor(vg, G.rgba(190, 170, 255, 120 * k))
        elseif s.hit then
            nvgFillColor(vg, G.rgba(255, 236, 170, 175 * k))
        else
            nvgFillColor(vg, G.rgba(200, 215, 255, 60 * k))
        end
        nvgFill(vg)
        nvgStrokeColor(vg, G.rgba(255, 255, 240, 255 * k))
        nvgStrokeWidth(vg, 3 + 5 * k)
        nvgStroke(vg)
        if s.hit and s.gx and not s.echo then
            local shrink = max(0.15, 1 - p * 0.72)
            nvgBeginPath(vg)
            for i = 1, #poly do
                local vx = s.gx + (poly[i].x - s.gx) * shrink
                local vy = s.gy + (poly[i].y - s.gy) * shrink
                if i == 1 then nvgMoveTo(vg, vx, vy) else nvgLineTo(vg, vx, vy) end
            end
            nvgClosePath(vg)
            nvgStrokeColor(vg, G.rgba(255, 224, 130, 210 * k))
            nvgStrokeWidth(vg, 2.5)
            nvgStroke(vg)
        end
    end
    for _, b in ipairs(S.beacons or {}) do
        if not b.dead then
            local ratio = max(0, 1 - b.t / b.life)
            local pulse = 0.85 + 0.15 * sin(G.t * 6 + b.t)
            G.glow(b.x, b.y, 68 * pulse, { 120, 230, 255 }, 125)
            G.ring(b.x, b.y, 32 * pulse, G.rgba(140, 235, 255, 215), 2.5)
            nvgBeginPath(vg)
            nvgArc(vg, b.x, b.y, 39, -pi / 2, -pi / 2 + pi * 2 * ratio, NVG_CW)
            nvgStrokeColor(vg, G.rgba(255, 226, 130, 230))
            nvgStrokeWidth(vg, 3.5)
            nvgStroke(vg)
            G.circle(b.x, b.y, 12, G.rgba(220, 250, 255, 235))
            G.text("灵阵", b.x, b.y - 48, 18, G.rgba(165, 242, 255, 245))
        end
    end
    for _, ec in ipairs(S.echoes) do
        local poly = ec.poly
        nvgBeginPath(vg)
        nvgMoveTo(vg, poly[1].x, poly[1].y)
        for i = 2, #poly do nvgLineTo(vg, poly[i].x, poly[i].y) end
        nvgClosePath(vg)
        nvgStrokeColor(vg, G.rgba(190, 170, 255, 120 + 80 * sin(G.t * 20)))
        nvgStrokeWidth(vg, 2)
        nvgStroke(vg)
    end
    for _, r in ipairs(S.rings) do
        local k = r.t / r.life
        local rr = G.lerp(r.r0, r.r1, 1 - (1 - k) * (1 - k))
        if r.fill then G.glow(r.x, r.y, rr, r.c, 150 * (1 - k)) end
        G.ring(r.x, r.y, rr, G.col(r.c, 230 * (1 - k)), 2 + 4 * (1 - k))
    end
    for _, b in ipairs(S.bolts) do
        local k = 1 - b.t / b.life
        nvgBeginPath(vg)
        nvgMoveTo(vg, b.x1, b.y1)
        local dx, dy = b.x2 - b.x1, b.y2 - b.y1
        local len = max(1, sqrt(dx * dx + dy * dy))
        local nx, ny = -dy / len, dx / len
        for i = 1, 5 do
            local t = i / 6
            local off = sin(b.seed + i * 12.9898) * 16
            nvgLineTo(vg, b.x1 + dx * t + nx * off, b.y1 + dy * t + ny * off)
        end
        nvgLineTo(vg, b.x2, b.y2)
        nvgStrokeColor(vg, G.rgba(180, 220, 255, 255 * k))
        nvgStrokeWidth(vg, 2 + 3 * k)
        nvgStroke(vg)
    end
    G.raw = true
    for _, p in ipairs(S.parts) do
        local k = 1 - p.t / p.life
        G.circle(p.x, p.y, p.r * k + 0.5, G.col(p.c, 255 * k))
    end
    G.raw = false
end

local function drawMotes(S)
    for _, m in ipairs(S.motes) do
        local tw = 0.7 + 0.3 * sin(G.t * 6 + m.ph)
        G.glow(m.x, m.y, 20, { 200, 255, 140 }, 150 * tw)
        G.circle(m.x, m.y, 4.5, nvgRGBA(240, 255, 200, 255))
    end
end

-- ---------------------------------------------------------------------------
-- HUD
-- ---------------------------------------------------------------------------
local function drawHud(S)
    local W, H = G.W, G.H
    local L = S.lantern
    local top = 26 + G.safeTop
    -- 灯火（生命）
    for i = 1, L.maxHp do
        local x, y = 34 + (i - 1) * 34, top + 26
        if i <= L.hp then
            G.glow(x, y, 20, { 255, 180, 90 }, 150)
            nvgBeginPath(G.vg)
            nvgMoveTo(G.vg, x, y - 15)
            nvgQuadTo(G.vg, x + 12, y + 2, x, y + 12)
            nvgQuadTo(G.vg, x - 12, y + 2, x, y - 15)
            nvgFillColor(G.vg, nvgRGBA(255, 214, 130, 255))
            nvgFill(G.vg)
        else
            G.ring(x, y, 9, nvgRGBA(255, 214, 130, 70), 2)
        end
    end
    -- 波次与分数
    local waveStr
    if S.mode == "campaign" then
        waveStr = "第 " .. max(1, S.wave) .. " / " .. #Data.CAMPAIGN_WAVES .. " 波"
    elseif S.mode == "beacon" then
        waveStr = "破阵 · 第 " .. max(1, S.wave) .. " 波"
    else
        waveStr = "第 " .. max(1, S.wave) .. " 波"
    end
    G.text(waveStr, W / 2, top + 16, 24, nvgRGBA(200, 212, 245, 255))
    G.text(tostring(S.score), W / 2, top + 54, 40, nvgRGBA(255, 244, 214, 255))
    -- 经验条
    local need = Game.XpNeed()
    local bx, by, bw = 24, top + 92, W - 48
    G.rrect(bx, by, bw, 10, 5, nvgRGBA(255, 255, 255, 30))
    -- 经验条：渐变填充 + 前端光点
    local xw = max(10, bw * min(1, S.xp / need))
    nvgBeginPath(G.vg)
    nvgRoundedRect(G.vg, bx, by, xw, 10, 5)
    nvgFillPaint(G.vg, nvgLinearGradient(G.vg, bx, by, bx + xw, by, nvgRGBA(110, 210, 160, 230), nvgRGBA(220, 255, 150, 250)))
    nvgFill(G.vg)
    G.glow(bx + xw, by + 5, 16, { 220, 255, 150 }, 150 + 60 * sin(G.t * 5))
    if S.pending > 0 then
        G.text("祝福就绪！松手领取", bx, by + 26, 21, G.rgba(255, 236, 150, 200 + 55 * sin(G.t * 10)), "l")
    else
        G.text("祝福 Lv." .. S.level, bx, by + 26, 19, nvgRGBA(200, 255, 160, 220), "l")
    end
    if S.modList and #S.modList > 0 then
        local names = {}
        for _, id in ipairs(S.modList) do
            for _, m in ipairs(Data.MODIFIERS) do
                if m.id == id then names[#names + 1] = m.name end
            end
        end
        G.text(table.concat(names, " · "), W - 24, by + 26, 19, nvgRGBA(255, 190, 150, 220), "r")
    end
    -- 已获得的祝福
    local n = 0
    for _, u in ipairs(Data.UPGRADES) do
        local l = S.up[u.id]
        if l and l > 0 then
            local x = 34 + (n % 12) * 54
            local y = H - 52 - G.safeBottom - floor(n / 12) * 54
            G.circle(x, y, 21, nvgRGBA(14, 20, 40, 210))
            G.ring(x, y, 21, G.col(u.color, 200), 2)
            G.text(u.icon, x, y - 1, 22, G.col(u.color, 255), "c", false)
            for k = 1, l do
                G.circle(x - 10 + (k - 1) * 10, y + 27, 3, G.col(u.color, 255))
            end
            n = n + 1
        end
    end
    -- 已激活的祝福共鸣
    local rnames = {}
    for _, r in ipairs(Data.RESONANCES) do
        if S.res and S.res[r.id] then rnames[#rnames + 1] = r.name end
    end
    -- 底部祝福图标与共鸣文字区域的上沿，提示条要放在它上方
    local rows = max(1, floor((n - 1) / 12) + 1)
    local hudTop = H - G.safeBottom
    if n > 0 then hudTop = H - 52 - G.safeBottom - (rows - 1) * 54 - 21 end
    if #rnames > 0 then
        local ry = H - 52 - G.safeBottom - (rows - 1) * 54 - 44
        G.text("共鸣 " .. table.concat(rnames, " · "), 16, ry, 19, nvgRGBA(255, 226, 150, 235), "l")
        hudTop = ry - 12
    end
    -- 提示
    if S.hint then
        local a = min(1, S.hintT) * 255
        nvgFontFace(G.vg, "sans")
        nvgFontSize(G.vg, 25)
        local tw = nvgTextBounds(G.vg, 0, 0, S.hint)
        local half = (tw + 48 <= W - 30) and 26 or 44
        local y = min(H - 150 - G.safeBottom, hudTop - 10 - half)
        local fill, edge = nvgRGBA(10, 14, 30, floor(190 * a / 255)), nvgRGBA(255, 214, 130, floor(120 * a / 255))
        if tw + 48 <= W - 30 then
            G.rrect(W / 2 - (tw + 48) / 2, y - 26, tw + 48, 52, 26, fill, edge, 1.5)
            G.text(S.hint, W / 2, y, 25, G.rgba(255, 240, 210, a))
        else
            -- 长提示（如每日词条说明）自动换成两行显示，避免超出屏幕
            local w = W - 30
            G.rrect(W / 2 - w / 2, y - 44, w, 88, 26, fill, edge, 1.5)
            G.textBox(S.hint, W / 2 - w / 2 + 24, y - 29, w - 48, 21, G.rgba(255, 240, 210, a), "ct")
        end
    end
    -- 波次横幅
    if S.banner then
        local t = S.banner.t
        local a = min(1, t * 3) * min(1, (2.4 - t) * 2)
        local y = H * 0.27 - (1 - min(1, t * 3)) * 20
        G.text(S.banner.str, W / 2, y, 54, G.rgba(255, 236, 190, 255 * a))
        -- 两侧展开的装饰线
        nvgFontFace(G.vg, "sans")
        nvgFontSize(G.vg, 54)
        local tw = nvgTextBounds(G.vg, 0, 0, S.banner.str)
        local lw = 80 * min(1, t * 2)
        local lc = G.rgba(255, 214, 130, 200 * a)
        G.line(W / 2 - tw / 2 - 24 - lw, y, W / 2 - tw / 2 - 24, y, lc, 2)
        G.line(W / 2 + tw / 2 + 24, y, W / 2 + tw / 2 + 24 + lw, y, lc, 2)
        G.circle(W / 2 - tw / 2 - 24 - lw, y, 3, lc)
        G.circle(W / 2 + tw / 2 + 24 + lw, y, 3, lc)
        if S.banner.sub then
            G.text(S.banner.sub, W / 2, y + 52, 24, G.rgba(255, 190, 150, 255 * a))
        end
    end
    -- 首领血条
    if S.boss and not S.boss.dead then
        local b = S.boss
        local w = W - 160
        local x, y = 80, top + 150
        G.rrect(x, y, w, 14, 7, nvgRGBA(0, 0, 0, 170), nvgRGBA(255, 80, 140, 200), 1.5)
        G.rrect(x, y, max(8, w * b.hp / b.maxHp), 14, 7, nvgRGBA(255, 80, 140, 255))
        G.text(b.enraged and "夜魇 · 狂" or "夜魇", W / 2, y - 16, 22, nvgRGBA(255, 150, 190, 255))
    end
end

-- 新手引导：围着第一只暗影画虚线圈
local function drawTutorial(S)
    if not S.tutorial or S.firstSeal then return end
    local e = S.enemies[1]
    if not e then return end
    local vg = G.vg
    local R = e.r + 60
    local a0 = G.t * 2.4
    for i = 0, 15 do
        local a = a0 + i * pi * 2 / 16
        local k = i / 15
        G.circle(e.x + cos(a) * R, e.y + sin(a) * R, 3 + 3 * k, G.rgba(255, 236, 170, 60 + 190 * k))
    end
    local hx, hy = e.x + cos(a0 + pi * 2 * 15 / 16) * R, e.y + sin(a0 + pi * 2 * 15 / 16) * R
    G.glow(hx, hy, 30, { 255, 236, 170 }, 200)
end

-- ---------------------------------------------------------------------------
-- 弹层
-- ---------------------------------------------------------------------------
local function drawLevelUp(S)
    local W, H = G.W, G.H
    G.dim(175)
    G.text("选择一份祝福", W / 2, H * 0.5 - 330, 46, nvgRGBA(255, 236, 190, 255))
    G.text("萤火汇聚，灯火更盛", W / 2, H * 0.5 - 282, 22, nvgRGBA(190, 205, 240, 220))
    local n = #S.choices
    local cw = min(W - 80, 600)
    local ch = n >= 4 and 124 or 144
    local gap = 20
    local y0 = H * 0.5 - 240
    for i, u in ipairs(S.choices) do
        local x, y = W / 2 - cw / 2, y0 + (i - 1) * (ch + gap)
        local cur = S.up[u.id] or 0
        local p = G.ptr
        local hover = G.inRect(p.x, p.y, x, y, cw, ch)
        local held = hover and p.down and p.pressTime >= G.minPressTime
        local oy = held and 3 or 0
        G.rrect(x, y + oy, cw, ch, 22, nvgRGBA(18, 24, 48, 240), G.col(u.color, held and 255 or 170), held and 4 or 2)
        G.glow(x + 70, y + ch / 2 + oy, 60, u.color, 70)
        G.circle(x + 70, y + ch / 2 + oy, 38, nvgRGBA(10, 14, 30, 255))
        G.ring(x + 70, y + ch / 2 + oy, 38, G.col(u.color, 255), 3)
        G.text(u.icon, x + 70, y + ch / 2 - 2 + oy, 40, G.col(u.color, 255), "c", false)
        G.text(u.name, x + 130, y + 38 + oy, 32, nvgRGBA(255, 248, 230, 255), "l")
        local lvStr = cur == 0 and "新" or ("Lv." .. cur .. " → " .. (cur + 1))
        G.text(lvStr, x + cw - 24, y + 38 + oy, 22, G.col(u.color, 255), "r")
        local rz = Game.WouldResonate(u)
        if rz then
            -- 选它会激活祝福共鸣：在说明后追加提示
            -- 选它会激活祝福共鸣：在标题行中间放一枚共鸣徽记，说明文字保持原样，避免换行把括号拆开
            local px = x + cw * 0.62
            G.rrect(px - 78, y + 22 + oy, 156, 32, 16, G.col(rz.color, 45 + 25 * sin(G.t * 5)), G.col(rz.color, 230), 2)
            G.text("激活共鸣·" .. rz.name, px, y + 38 + oy, 20, G.col(rz.color, 255))
        end
        G.textBox(u.desc[cur + 1], x + 130, y + 64 + oy, cw - 154, 23, nvgRGBA(205, 215, 240, 255), "lt")
        if S.choiceT > 0.25 and not G.uiBlocked and p.released and hover and G.inRect(p.px, p.py, x, y, cw, ch) and p.pressTime >= G.minPressTime then
            G.uiBlocked = true
            Game.PickUpgrade(u)
            G.minPressTime = G.t
            return
        end
    end
end

local function statRow(label, value, x, y, w)
    G.text(label, x, y, 25, nvgRGBA(190, 205, 240, 255), "l")
    G.text(value, x + w, y, 27, nvgRGBA(255, 244, 214, 255), "r")
end

local function drawResult(S)
    local W, H = G.W, G.H
    local k = min(1, S.overT / 0.6)
    G.dim(190 * k)
    if S.overT < 0.6 then return nil end
    local title = S.win and "天亮了" or "灯灭了"
    local sub
    if S.win then
        sub = "你守住了整个长夜"
    elseif S.mode == "campaign" then
        sub = "倒在第 " .. S.wave .. " 波"
    else
        sub = "坚持到第 " .. S.wave .. " 波"
    end
    local cy = H * 0.5
    G.text(title, W / 2, cy - 330, 72, S.win and nvgRGBA(255, 230, 160, 255) or nvgRGBA(200, 205, 235, 255))
    G.text(sub, W / 2, cy - 268, 26, nvgRGBA(190, 205, 240, 230))
    local pw = min(W - 100, 520)
    local px, py = W / 2 - pw / 2, cy - 220
    G.rrect(px, py, pw, 330, 24, nvgRGBA(16, 22, 46, 235), nvgRGBA(255, 214, 130, 120), 2)
    G.text(tostring(S.score), W / 2, py + 58, 68, nvgRGBA(255, 244, 214, 255))
    if S.grade then
        -- 本局评级徽章
        local gc = ({ S = { 255, 214, 110 }, A = { 200, 255, 160 }, B = { 160, 200, 255 }, C = { 190, 190, 210 } })[S.grade]
        local gx, gy = px + pw - 54, py + 54
        G.glow(gx, gy, 52, gc, 90)
        G.circle(gx, gy, 32, nvgRGBA(14, 20, 40, 240))
        G.ring(gx, gy, 32, G.col(gc, 255), 3)
        G.text(S.grade, gx, gy, 40, G.col(gc, 255), "c", false)
        G.text(S.aiUsed and "AI 代守" or ("段位 +" .. (S.rankGain or 0)), gx, gy + 48, 17, nvgRGBA(190, 205, 240, 230), "c", false)
    end
    if S.newBest then
        G.text("新纪录！", W / 2, py + 108, 24, nvgRGBA(255, 200, 110, 200 + 55 * sin(G.t * 6)))
    else
        G.text("最高 " .. (Save.data.best[S.mode] or 0), W / 2, py + 108, 22, nvgRGBA(170, 185, 220, 230))
    end
    local rx, rw = px + 40, pw - 80
    statRow("封印暗影", tostring(S.kills), rx, py + 156, rw)
    statRow("最大连封", tostring(S.bestCombo), rx, py + 198, rw)
    statRow("收集萤火", tostring(S.motesGot), rx, py + 240, rw)
    statRow("获得萤晶", "+" .. tostring(S.crystals or 0), rx, py + 282, rw)
    -- 可解锁提示
    local tip = Data.TIPS[(S.kills + S.wave) % #Data.TIPS + 1]
    for _, l in ipairs(Data.LANTERNS) do
        if not Save.data.owned[l.id] and Save.data.crystals >= l.cost then
            tip = "萤晶足够解锁「" .. l.name .. "」了，去灯笼铺看看"
            break
        end
    end
    -- 优先提示段位晋升，其次是 AI 代守的收益说明
    local special = nil
    if S.aiUsed then special = "AI 代守：萤晶四成，不计纪录、段位与排行榜" end
    if S.rankGain and S.rankGain > 0 and S.rankBefore then
        local before = Goals.RankInfo(S.rankBefore)
        local now = Goals.RankInfo(Save.data.rankPts)
        if now.name ~= before.name then special = "段位晋升「" .. now.name .. "」！" end
    end
    if special then
        G.textBox(special, W / 2 - pw / 2, py + 350, pw, 23, G.rgba(255, 226, 140, 215 + 40 * sin(G.t * 5)), "ct")
    elseif S.newGoals and #S.newGoals > 0 then
        local names = {}
        for i, g in ipairs(S.newGoals) do
            if i <= 3 then names[#names + 1] = "「" .. g.name .. "」" end
        end
        tip = "手记达成 " .. table.concat(names, "") .. (#S.newGoals > 3 and " 等" or "") .. " +" .. S.goalReward .. " 萤晶"
        G.textBox(tip, W / 2 - pw / 2, py + 350, pw, 23, G.rgba(255, 226, 140, 215 + 40 * sin(G.t * 5)), "ct")
    else
        G.textBox(tip, W / 2 - pw / 2, py + 350, pw, 22, nvgRGBA(200, 255, 170, 230), "ct")
    end
    local bw = (pw - 20) / 2
    local by = py + 420
    local action = nil
    if G.button("再守一夜", px, by, bw, 84, { color = { 255, 200, 110 } }) then action = "retry" end
    if G.button("返回", px + bw + 20, by, bw, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "menu" end
    return action
end

local function drawRevive(S)
    local W, H = G.W, G.H
    G.dim(190)
    local cy = H * 0.5
    G.text("灯火将熄", W / 2, cy - 250, 68, nvgRGBA(255, 190, 150, 255))
    G.text("用萤晶续上灯芯，把暗影震开，再守一会儿", W / 2, cy - 188, 24, nvgRGBA(205, 215, 240, 240))
    -- 倒计时环
    local k = max(0, S.reviveT / 7)
    G.ring(W / 2, cy - 70, 62, nvgRGBA(255, 255, 255, 40), 8)
    nvgBeginPath(G.vg)
    nvgArc(G.vg, W / 2, cy - 70, 62, -pi / 2, -pi / 2 + pi * 2 * k, NVG_CW)
    nvgStrokeColor(G.vg, nvgRGBA(255, 214, 130, 255))
    nvgStrokeWidth(G.vg, 8)
    nvgStroke(G.vg)
    G.text(tostring(math.ceil(S.reviveT)), W / 2, cy - 72, 56, nvgRGBA(255, 244, 214, 255))
    local bw = min(W - 160, 440)
    local x = W / 2 - bw / 2
    local action = nil
    if G.button("续  灯", x, cy + 40, bw, 100, { sub = "花费 " .. Game.REVIVE_COST .. " 萤晶 · 现有 " .. Save.data.crystals, size = 36 }) then action = "revive" end
    if G.button("就到这里", x, cy + 164, bw, 76, { ghost = true, size = 26, color = { 170, 190, 240 } }) then action = "giveup" end
    return action
end

local function drawPaused(S)
    local W, H = G.W, G.H
    G.dim(185)
    G.text("暂停", W / 2, H * 0.5 - 250, 60, nvgRGBA(255, 236, 190, 255))
    local bw = min(W - 160, 420)
    local x = W / 2 - bw / 2
    local y = H * 0.5 - 170
    local action = nil
    if G.button("继续", x, y, bw, 84) then action = "resume" end
    if G.button("重新开始", x, y + 104, bw, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "retry" end
    if G.button("返回主菜单", x, y + 208, bw, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "menu" end
    if G.button("音效：" .. (Save.data.sound and "开" or "关"), x, y + 332, bw / 2 - 10, 70, { ghost = true, size = 24, color = { 200, 255, 160 } }) then action = "sound" end
    if G.button("音乐：" .. (Save.data.music and "开" or "关"), x + bw / 2 + 10, y + 332, bw / 2 - 10, 70, { ghost = true, size = 24, color = { 200, 255, 160 } }) then action = "music" end
    -- 祝福共鸣一览：两项都到 Lv.2 自动激活
    local ly = y + 436
    G.text("祝福共鸣（两项都到 Lv.2 自动激活）", W / 2, ly, 20, nvgRGBA(190, 205, 240, 230))
    local cw = min(W - 60, 640)
    local cx0 = W / 2 - cw / 2
    for i, r in ipairs(Data.RESONANCES) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local on = S.res and S.res[r.id]
        local a = Data.UPGRADE_BY_ID[r.need[1]].name
        local b = Data.UPGRADE_BY_ID[r.need[2]].name
        local str = (on and "✓ " or "· ") .. r.name .. " = " .. a .. " + " .. b
        G.text(str, cx0 + col * cw / 2 + 20, ly + 40 + row * 34, 20, on and G.col(r.color, 255) or nvgRGBA(150, 165, 200, 210), "l", false)
    end
    return action
end

-- ---------------------------------------------------------------------------
-- 入口：绘制整局画面，返回界面动作（"retry"/"menu"/...）或 nil
-- ---------------------------------------------------------------------------
function D.Draw()
    local S = Game.S
    if not S then return nil end
    local vg = G.vg
    local W = G.W
    nvgSave(vg)
    if S.shake > 0 then
        nvgTranslate(vg, (math.random() - 0.5) * S.shake, (math.random() - 0.5) * S.shake)
    end
    D.Background(S.cx, S.cy)
    drawFx(S)
    drawMotes(S)
    -- 双生影之间的牵连线
    for _, e in ipairs(S.enemies) do
        local m = e.mate
        if m and not e.dead and not m.dead and e.x <= m.x then
            G.line(e.x, e.y, m.x, m.y, G.rgba(255, 200, 120, 90 + 50 * sin(G.t * 5)), 2)
        end
    end
    for _, e in ipairs(S.enemies) do
        if not e.dead then D.Enemy(e) end
    end
    D.Rope(S)
    local L = S.lantern
    D.Lantern(S.cx, S.cy, L.def.color, L.hp / L.maxHp, L.hitT, 1)
    if S.stats.pulseCd > 0 then
        local k = L.pulseT / S.stats.pulseCd
        nvgBeginPath(vg)
        nvgArc(vg, S.cx, S.cy, 62, -pi / 2, -pi / 2 + pi * 2 * k, NVG_CW)
        nvgStrokeColor(vg, nvgRGBA(255, 220, 150, 150))
        nvgStrokeWidth(vg, 3)
        nvgStroke(vg)
    end
    drawTutorial(S)
    for _, t in ipairs(S.texts) do
        local k = t.t / t.life
        local a = k < 0.7 and 255 or 255 * (1 - (k - 0.7) / 0.3)
        local sc = 1 + 0.4 * max(0, 1 - t.t * 8)
        G.text(t.str, t.x, t.y, t.size * sc, G.col(t.c, a))
    end
    nvgRestore(vg)

    -- 灯火只剩 1 点：屏幕四周泛起红色脉动，提醒优先封印贴近灯笼的暗影
    if S.state == "run" and L.hp == 1 and L.maxHp > 1 then
        local a = 70 + 50 * sin(G.t * 6)
        G.raw = true
        nvgBeginPath(vg)
        nvgRect(vg, 0, 0, W, G.H)
        nvgFillPaint(vg, nvgBoxGradient(vg, 70, 70, W - 140, G.H - 140, 90, 180, G.rgba(255, 60, 50, 0), G.rgba(255, 60, 50, a)))
        nvgFill(vg)
        G.raw = false
    end

    drawHud(S)

    local action = nil
    if S.state == "run" then
        if G.button("II", W - 84, 22 + G.safeTop, 60, 60, { ghost = true, size = 26, color = { 200, 212, 245 }, radius = 18 }) then
            action = "pause"
        end
        -- 倍速与 AI 代守开关
        local sp = Game.speed
        if G.button("×" .. (sp == 1.5 and "1.5" or tostring(floor(sp))), W - 154, 22 + G.safeTop, 60, 60, { ghost = true, size = sp == 1.5 and 21 or 24, color = sp == 1 and { 200, 212, 245 } or { 255, 196, 90 }, radius = 18 }) then
            action = "speed"
        end
        local aiOn = Game.AIOn()
        if G.button("AI", W - 224, 22 + G.safeTop, 60, 60, { ghost = not aiOn, size = 22, color = { 170, 255, 200 }, radius = 18 }) then
            action = "ai"
        end
        if aiOn then
            G.text("AI 代守中 · 萤晶四成", W - 24, 144 + G.safeTop + ((S.modList and #S.modList > 0) and 24 or 0), 19, G.rgba(170, 255, 200, 190 + 60 * sin(G.t * 4)), "r")
        end
    elseif S.state == "levelup" then
        drawLevelUp(S)
    elseif S.state == "paused" then
        action = drawPaused(S)
    elseif S.state == "revive" then
        action = drawRevive(S)
    elseif S.state == "over" then
        action = drawResult(S)
    end
    return action
end

return D
