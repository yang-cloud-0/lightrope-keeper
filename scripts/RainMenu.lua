-- PNG-driven rain menu. Hit regions follow existing Gfx input semantics.
local G = require 'Gfx'
local M = {}
local images = {}

local function image(file, x, y, w, h)
    local handle = images[file]
    if not handle then
        handle = nvgCreateImage(G.vg, 'image/premium_v2/rain/' .. file, 0)
        assert(handle and handle > 0, 'Rain menu PNG failed: ' .. file)
        images[file] = handle
        print('[RainMenu] PNG loaded: ' .. file)
    end
    nvgBeginPath(G.vg)
    nvgRect(G.vg, x, y, w, h)
    nvgFillPaint(G.vg, nvgImagePattern(G.vg, x, y, w, h, 0, handle, 1))
    nvgFill(G.vg)
end

local function hit(x, y, w, h)
    local p = G.ptr
    local inside = G.inRect(p.x, p.y, x, y, w, h)
    local origin = G.inRect(p.px, p.py, x, y, w, h)
    local click = not G.uiBlocked and p.released and inside and origin and p.pressTime >= G.minPressTime
    if click then G.uiBlocked = true end
    return click, inside and origin and p.down
end

M.HitTest = hit

function M.CloseModals()
    if M.settingsOpen or M.modesOpen then
        M.settingsOpen = false
        M.modesOpen = false
        G.minPressTime = G.t
        return true
    end
    return false
end

function M.Draw(crystals, settings)
    local W, H = G.W, G.H
    local s = math.min(W / 720, (H - G.safeTop - G.safeBottom) / 1280)
    local ox, oy = (W - 720 * s) / 2, G.safeTop + (H - G.safeTop - G.safeBottom - 1280 * s) / 2
    local function pic(file, x, y, w, h) image(file, ox + x * s, oy + y * s, w * s, h * s) end
    local function text(t, x, y, size, r, g, b, shadow, align)
        G.text(t, ox + x * s, oy + y * s, size * s, nvgRGBA(r, g, b, 255), align, shadow)
    end
    local function button(file, x, y, w, h, label, sub, disabled)
        local clicked, held = false, false
        if not disabled then
            clicked, held = hit(ox + x * s, oy + y * s, w * s, h * s)
        end
        pic(held and file == 'button_primary.png' and 'button_primary_pressed.png' or file, x, y, w, h)
        if label then
            local alpha = disabled and 120 or 255
            local lr, lg, lb = 18, 15, 11
            if file == 'button_secondary.png' then
                lr, lg, lb = 245, 236, 214
            end
            if sub then
                G.text(label, ox + (x + w / 2) * s, oy + (y + h / 2 - 12) * s, 32 * s, nvgRGBA(lr, lg, lb, alpha), nil, false)
                G.text(sub, ox + (x + w / 2) * s, oy + (y + h / 2 + 18) * s, 18 * s, nvgRGBA(lr, lg, lb, math.floor(alpha * 0.8)), nil, false)
            else
                G.text(label, ox + (x + w / 2) * s, oy + (y + h / 2) * s, (file == 'button_primary.png' and 40 or 30) * s, nvgRGBA(lr, lg, lb, alpha), nil, false)
            end
        end
        return clicked
    end

    -- COVER keeps the lantern proportions intact at taller aspect ratios.
    local cover = math.max(W / 720, H / 1280)
    image('rain_menu_scene_720x1280.png', (W - 720 * cover) / 2, (H - 1280 * cover) / 2, 720 * cover, 1280 * cover)
    pic('title_logo_brush.png', 55, 125, 610, 610 * 120 / 560)
    text('一盏灯 · 一笔封夜', 360, 285, 25, 228, 213, 188)

    -- 左上角萤晶胶囊底框，保证高对比度
    G.rrect(ox + 34 * s, oy + 42 * s, 178 * s, 50 * s, 25 * s, nvgRGBA(12, 16, 28, 185), nvgRGBA(228, 206, 156, 130), 1.5)
    G.glow(ox + 62 * s, oy + 67 * s, 18 * s, { 200, 255, 140 }, 160)
    G.circle(ox + 62 * s, oy + 67 * s, 6 * s, nvgRGBA(235, 255, 190, 255))
    text('萤晶 ' .. tostring(crystals), 82, 67, 23, 255, 245, 222, true, 'l')

    local function modalBtn(x, y, w, h, label, sub, disabled)
        local clicked, held = false, false
        if not disabled then
            clicked, held = hit(ox + x * s, oy + y * s, w * s, h * s)
        end
        local off = held and 2 or 0
        local a = disabled and 115 or 255
        G.rrect(ox + x * s, oy + (y + off) * s, w * s, h * s, 18 * s,
            nvgRGBA(18, 30, 42, disabled and 165 or 230),
            nvgRGBA(228, 200, 134, disabled and 75 or (held and 255 or 170)), 1.8)
        if sub then
            G.text(label, ox + (x + w / 2) * s, oy + (y + h / 2 - 12 + off) * s, 28 * s, nvgRGBA(252, 242, 218, a), nil, true)
            G.text(sub, ox + (x + w / 2) * s, oy + (y + h / 2 + 17 + off) * s, 17 * s, nvgRGBA(210, 202, 182, math.floor(a * 0.85)), nil, false)
        else
            G.text(label, ox + (x + w / 2) * s, oy + (y + h / 2 + off) * s, 28 * s, nvgRGBA(252, 242, 218, a), nil, true)
        end
        return clicked
    end

    if M.settingsOpen then
        G.dim(155)
        G.rrect(ox + 90 * s, oy + 340 * s, 540 * s, 590 * s, 26 * s, nvgRGBA(12, 18, 30, 244), nvgRGBA(228, 200, 134, 200), 2)
        text('雨夜设置', 360, 410, 36, 255, 242, 212)
        if modalBtn(145, 470, 430, 84, '音乐：' .. ((settings and settings.music) and '开' or '关')) then return 'toggleMusic' end
        if modalBtn(145, 574, 430, 84, '音效：' .. ((settings and settings.sound) and '开' or '关')) then return 'toggleSound' end
        if modalBtn(145, 678, 430, 84, '排行总榜') then
            M.settingsOpen = false
            return 'rank'
        end
        if modalBtn(195, 792, 330, 74, '返回菜单') then
            M.settingsOpen = false
            G.minPressTime = G.t
        elseif G.ptr.released and not G.uiBlocked and not G.inRect(G.ptr.x, G.ptr.y, ox + 90 * s, oy + 340 * s, 540 * s, 590 * s) and G.ptr.pressTime >= G.minPressTime then
            M.settingsOpen = false
            G.minPressTime = G.t
        end
        return nil
    end

    if M.modesOpen then
        G.dim(155)
        G.rrect(ox + 85 * s, oy + 260 * s, 550 * s, 790 * s, 26 * s, nvgRGBA(12, 18, 30, 244), nvgRGBA(228, 200, 134, 200), 2)
        text('更多夜色与榜单', 360, 328, 34, 255, 242, 212)
        local d = settings or {}
        local unlocked = ((d.bestWave and d.bestWave.campaign) or 0) >= 3 or (d.wins or 0) > 0
        local lockTip = '守夜撑过第 3 波解锁'
        if modalBtn(140, 386, 440, 90, '长夜（无尽）', unlocked and '无尽波次与首领试炼' or lockTip, not unlocked) then
            M.modesOpen = false
            return 'endless'
        end
        if modalBtn(140, 492, 440, 90, '行灯（游走）', unlocked and '灯笼随夜色缓缓移动' or lockTip, not unlocked) then
            M.modesOpen = false
            return 'walk'
        end
        if modalBtn(140, 598, 440, 90, '每日一夜', unlocked and '当日固定词条挑战' or lockTip, not unlocked) then
            M.modesOpen = false
            return 'daily'
        end
        if modalBtn(140, 704, 440, 90, '墨斗单挑', '拔剑对决 · 攻挡闪弹反') then
            M.modesOpen = false
            return 'fight'
        end
        if modalBtn(140, 810, 440, 90, '排行榜') then
            M.modesOpen = false
            return 'rank'
        end
        if modalBtn(195, 926, 330, 74, '返回菜单') then
            M.modesOpen = false
            G.minPressTime = G.t
        elseif G.ptr.released and not G.uiBlocked and not G.inRect(G.ptr.x, G.ptr.y, ox + 85 * s, oy + 260 * s, 550 * s, 790 * s) and G.ptr.pressTime >= G.minPressTime then
            M.modesOpen = false
            G.minPressTime = G.t
        end
        return nil
    end

    pic('icon_settings.png', 604, 34, 70, 70)
    if hit(ox + 590 * s, oy + 24 * s, 98 * s, 94 * s) then
        M.settingsOpen = true
        G.minPressTime = G.t
        return nil
    end

    -- 更多模式与排行榜胶囊按钮，位于副标题下方、不遮挡灯笼
    G.rrect(ox + 210 * s, oy + 324 * s, 300 * s, 48 * s, 24 * s, nvgRGBA(16, 22, 36, 185), nvgRGBA(228, 206, 156, 145), 1.5)
    text('长夜 · 行灯 · 每日 · 榜单', 360, 348, 21, 245, 232, 204)
    if hit(ox + 210 * s, oy + 324 * s, 300 * s, 48 * s) then
        M.modesOpen = true
        M.minPressTime = G.t
        return nil
    end

    local action
    if button('button_primary.png', 105, 926, 510, 110, '开始守夜') then action = 'start' end
    local icons = {
        { 'lantern',  '灯笼铺', 'lanterns', 78 },
        { 'codex',    '图鉴',   'help',     219 },
        { 'sword',    '拔剑',   'fight',    360 },
        { 'journal',  '手记',   'goals',    501 },
        { 'blessing', '主题',   'themes',   642 },
    }
    for _, v in ipairs(icons) do
        if v[1] == 'sword' then
            local sx, sy = ox + v[4] * s, oy + 1106 * s
            local vg = G.vg
            G.raw = true
            G.circle(sx, sy, 44 * s, nvgRGBA(12, 30, 32, 240))
            G.ring(sx, sy, 44 * s, nvgRGBA(230, 198, 124, 245), 2.5 * s)
            G.ring(sx, sy, 39 * s, nvgRGBA(205, 168, 96, 120), 1.2 * s)
            nvgLineCap(vg, NVG_ROUND)
            for _, dir in ipairs({ -1, 1 }) do
                nvgBeginPath(vg)
                nvgMoveTo(vg, sx - dir * 18 * s, sy + 18 * s)
                nvgLineTo(vg, sx + dir * 18 * s, sy - 18 * s)
                nvgStrokeColor(vg, nvgRGBA(248, 226, 170, 255))
                nvgStrokeWidth(vg, 4.2 * s)
                nvgStroke(vg)
                nvgBeginPath(vg)
                nvgMoveTo(vg, sx - dir * 15 * s, sy + 7 * s)
                nvgLineTo(vg, sx - dir * 7 * s, sy + 15 * s)
                nvgStrokeColor(vg, nvgRGBA(226, 182, 112, 255))
                nvgStrokeWidth(vg, 3.6 * s)
                nvgStroke(vg)
            end
            G.raw = false
        else
            pic('icon_' .. v[1] .. '.png', v[4] - 50, 1056, 100, 100)
        end
        text(v[2], v[4], 1182, 25, 255, 245, 222)
        if hit(ox + (v[4] - 66) * s, oy + 1046 * s, 132 * s, 166 * s) then action = v[3] end
    end
    text('— 雨夜听灯 —', 360, 1248, 20, 228, 213, 188)
    if action then print('[RainMenu] action=' .. action) end
    return action
end

return M
