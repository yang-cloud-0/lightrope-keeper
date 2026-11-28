-- ============================================================================
-- 光绳守夜人  ——  画圈封印的竖屏 Roguelike
-- 入口：生命周期、输入、分辨率适配、菜单界面
-- 渲染：纯 NanoVG（模式 A：设计分辨率 720×1280，CONTAIN 缩放 + 响应式布局）
-- ============================================================================
local G = require "Gfx"
local Data = require "Data"
local Save = require "Save"
local Sfx = require "Sfx"
local Game = require "Game"
local GameDraw = require "GameDraw"
local Goals = require "Goals"
local Theme = require "Theme"
local Fight = require "Fight"
local RainMenu = require "RainMenu"
local nvgRGBA = G.tc

local DESIGN_W, DESIGN_H = 720, 1280

---@type NVGContextWrapper
local vg_ = nil
local physW_, physH_, dpr_ = 720, 1280, 1.0
local logicalW_, logicalH_ = 720, 1280
local screen_ = "menu"      -- menu / lanterns / help / game
local lastMode_ = "campaign"
local lastOpts_ = {}
local wasDown_ = false
local ignorePress_ = false  -- 本次按下起始于按钮区域，不传给对局
local goalsPage_ = 1
local toast_ = nil
local toastT_ = 0

local sin, cos, pi, floor, max, min = math.sin, math.cos, math.pi, math.floor, math.max, math.min

-- ---------------------------------------------------------------------------
-- 分辨率
-- ---------------------------------------------------------------------------
local function RecalcLayout()
    physW_, physH_ = graphics:GetWidth(), graphics:GetHeight()
    dpr_ = graphics:GetDPR()
    if dpr_ <= 0 then dpr_ = 1 end
    logicalW_, logicalH_ = physW_ / dpr_, physH_ / dpr_
    G.scale = min(logicalW_ / DESIGN_W, logicalH_ / DESIGN_H)
    G.W = logicalW_ / G.scale
    G.H = logicalH_ / G.scale
    if Game.S then
        Game.S.cx, Game.S.cy = G.W * 0.5, G.H * 0.5
    end
    -- 安全区与 TapTap 胶囊避让
    local top, bottom = 0, 0
    pcall(function()
        local r = GetSafeAreaInsets(false)
        if r then
            top = (r.top or 0) / dpr_ / G.scale
            bottom = (r.bottom or 0) / dpr_ / G.scale
        end
    end)
    pcall(function()
        local rect = sdk and sdk:GetNativeExitMenuRect()
        if rect and rect.bottom then
            top = max(top, rect.bottom * G.H + 6)
        end
    end)
    G.safeTop = G.clamp(top, 0, 160)
    G.safeBottom = G.clamp(bottom, 0, 120)
    print(string.format("[Layout] %dx%d dpr=%.2f design=%.0fx%.0f safeTop=%.0f safeBottom=%.0f", physW_, physH_, dpr_, G.W, G.H, G.safeTop, G.safeBottom))
end

local function SetScreen(name)
    screen_ = name
    G.minPressTime = G.t
end

local function Toast(str)
    toast_ = str
    toastT_ = 2.2
end

-- ---------------------------------------------------------------------------
-- 每日一夜
-- ---------------------------------------------------------------------------
local function DailyInfo()
    local today = tonumber(os.date("%Y%m%d")) or 20260101
    local s = today % 2147483647
    local function r()
        s = (s * 48271) % 2147483647
        return s / 2147483647
    end
    r(); r()
    local n = #Data.MODIFIERS
    local a = 1 + floor(r() * n * 0.9999)
    local b = 1 + floor(r() * (n - 1) * 0.9999)
    if b >= a then b = b + 1 end
    return today, { Data.MODIFIERS[a], Data.MODIFIERS[b] }
end

local function StartGame(mode)
    local opts = {}
    if mode == "daily" then
        local seed, mods = DailyInfo()
        opts.seed = seed
        opts.mods = { mods[1].id, mods[2].id }
        if Save.data.dailyDate ~= tostring(seed) then
            Save.data.dailyDate = tostring(seed)
            Save.data.best.daily = 0
            Save.data.bestWave.daily = 0
        end
    end
    lastMode_, lastOpts_ = mode, opts
    Game.Start(mode, opts)
    SetScreen("game")
end

-- ---------------------------------------------------------------------------
-- 生命周期
-- ---------------------------------------------------------------------------
function Start()
    graphics.windowTitle = Data.TITLE
    math.randomseed(os.time())

    vg_ = nvgCreate(1)
    if vg_ == nil then
        print("ERROR: Failed to create NanoVG context")
        return
    end
    G.vg = vg_
    if nvgCreateFont(vg_, "sans", "Fonts/MiSans-Regular.ttf") == -1 then
        print("ERROR: Could not load font")
    end

    RecalcLayout()
    Save.Load()
    Sfx.Init()
    Sfx.enabled = Save.data.sound
    Sfx.musicEnabled = Save.data.music
    -- Launch into rain menu on fresh save; remember user's chosen theme across sessions.
    Theme.Set((LR_TEST and LR_TEST.theme) or Save.data.theme or "rain")
    Sfx.SetTrack(Theme.cur.music)
    for _, v in ipairs(Data.SPEEDS) do
        if v == Save.data.speed then Game.speed = v end
    end

    input.mouseVisible = true

    SubscribeToEvent(vg_, "NanoVGRender", "HandleRender")
    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent("KeyDown", "HandleKeyDown")
    SubscribeToEvent("ScreenMode", "HandleScreenMode")
    SubscribeToEvent("InputFocus", "HandleInputFocus")

    if LR_TEST and LR_TEST.autostart then
        if LR_TEST.screen == "fight" then
            Fight.Start()
            SetScreen("fight")
        elseif LR_TEST.screen then SetScreen(LR_TEST.screen) else StartGame(LR_TEST.mode or "campaign") end
    end
    print("=== " .. Data.TITLE .. " v" .. Data.VERSION .. " started ===")
end

function Stop()
    Save.Flush()
    if vg_ ~= nil then
        nvgDelete(vg_)
        vg_ = nil
    end
end

function HandleScreenMode(eventType, eventData)
    RecalcLayout()
end

---@param eventType string
---@param eventData InputFocusEventData
function HandleInputFocus(eventType, eventData)
    local focus = eventData:GetBool("Focus")
    if LR_TEST then return end
    if screen_ == "game" then Game.SetFocus(focus) end
    if not focus and screen_ == "game" then Game.SetPaused(true) end
    if not focus and screen_ == "fight" then Fight.SetPaused(true) end
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    local key = eventData:GetInt("Key")
    if key == KEY_ESCAPE or key == KEY_P then
        if screen_ == "game" and Game.S then
            if Game.S.state == "run" then Game.SetPaused(true)
            elseif Game.S.state == "paused" then Game.SetPaused(false) end
            G.minPressTime = G.t
        elseif screen_ == "fight" then
            Fight.SetPaused(not (Fight.S and Fight.S.paused))
        elseif screen_ == "menu" and Theme.cur.id == "rain" then
            RainMenu.CloseModals()
        elseif screen_ ~= "menu" then
            SetScreen("menu")
        end
    end
end

-- ---------------------------------------------------------------------------
-- 输入：触摸优先，其次鼠标；统一转成设计空间坐标
-- ---------------------------------------------------------------------------
local function ReadPointer()
    local p = G.ptr
    local down = false
    local ix, iy = nil, nil
    if input:GetNumTouches() > 0 then
        local touch = input:GetTouch(0)
        local pos = touch.position
        ix, iy = pos.x, pos.y
        down = true
    elseif input:GetMouseButtonDown(MOUSEB_LEFT) then
        local pos = input.mousePosition
        ix, iy = pos.x, pos.y
        down = true
    else
        local pos = input.mousePosition
        ix, iy = pos.x, pos.y
    end
    -- 自动化测试可以接管指针
    if LR_PointerOverride then
        local ox, oy, od = LR_PointerOverride()
        if ox then
            p.x, p.y = ox, oy
            down = od
            ix = nil
        end
    end
    if ix then
        p.x = ix / dpr_ / G.scale
        p.y = iy / dpr_ / G.scale
    end
    p.pressed = down and not wasDown_
    p.released = (not down) and wasDown_
    if p.pressed then
        p.px, p.py = p.x, p.y
        p.pressTime = G.t
        Sfx.PlayMusic()
    end
    p.down = down
    wasDown_ = down
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    local dt = eventData:GetFloat("TimeStep")
    G.t = G.t + dt
    if graphics:GetWidth() ~= physW_ or graphics:GetHeight() ~= physH_ then RecalcLayout() end
    ReadPointer()
    local p = G.ptr
    if toastT_ > 0 then toastT_ = toastT_ - dt end

    if screen_ == "fight" then
        -- 墨斗支持多指：收集所有触点
        local pts = {}
        local nt = input:GetNumTouches()
        for i = 0, nt - 1 do
            local pos = input:GetTouch(i).position
            pts[#pts + 1] = { x = pos.x / dpr_ / G.scale, y = pos.y / dpr_ / G.scale }
        end
        if nt == 0 and p.down then pts[1] = { x = p.x, y = p.y } end
        local steps = (LR_TEST and LR_TEST.steps) or 1
        for _ = 1, steps do Fight.Update(steps > 1 and 1 / 60 or dt, pts) end
        return
    end
    if screen_ == "game" and Game.S then
        if LR_TEST and LR_TEST.steps then
            -- 自动化测试：加速模拟
            for _ = 1, LR_TEST.steps do
                local ox, oy, od = LR_PointerOverride()
                Game.Update(1 / 60, { x = ox, y = oy, down = od })
            end
            return
        end
        -- 从右上角 AI / 倍速 / 暂停键上按下的手指不画绳
        if p.pressed then
            ignorePress_ = G.inRect(p.x, p.y, G.W - 236, 10 + G.safeTop, 236, 84) or p.pressTime < G.minPressTime
        end
        local gp = p
        if ignorePress_ or p.pressTime < G.minPressTime then
            gp = { x = p.x, y = p.y, down = false }
        end
        if Game.S.state == "run" then
            -- 倍速：把一帧拆成若干小步推进；AI 代守时由 AI 提供虚拟指针
            local spd = Game.speed
            local n = spd > 1 and 2 or 1
            local sdt = dt * spd / n
            for _ = 1, n do
                local ip = gp
                if Game.AIOn() then ip = Game.AIPointer(sdt) end
                Game.Update(sdt, ip)
                if Game.S.state ~= "run" then break end
            end
        else
            Game.Update(dt, gp)
        end
    end
end

-- ---------------------------------------------------------------------------
-- 菜单界面
-- ---------------------------------------------------------------------------
local function DrawCrystals()
    local x, y = 28, 34 + G.safeTop
    G.rrect(x, y, 170, 52, 26, nvgRGBA(14, 20, 40, 200), nvgRGBA(200, 255, 140, 120), 1.5)
    G.glow(x + 30, y + 26, 22, { 200, 255, 140 }, 180)
    G.circle(x + 30, y + 26, 7, nvgRGBA(235, 255, 190, 255))
    G.text(tostring(Save.data.crystals), x + 56, y + 26, 26, nvgRGBA(225, 255, 190, 255), "l")
end

local RAW = nvgRGBA == G.tc and (function(r, g, b, a) local was = G.raw; G.raw = true; local c = G.tc(r, g, b, a); G.raw = was; return c end) or nvgRGBA
local LoadRank, RankTab

local function ApplyTheme(id)
    Theme.Set(id)
    Save.data.theme = Theme.cur.id
    Sfx.SetTrack(Theme.cur.music)
end

--- 朱砂印章
local function Seal(x, y, size, ch)
    G.raw = true
    local c = Theme.cur.accent
    G.rrect(x - size / 2, y - size / 2, size, size, size * 0.18, RAW(c[1], c[2], c[3], 235))
    nvgFontFace(vg_, "sans")
    nvgFontSize(vg_, size * 0.7)
    nvgTextAlign(vg_, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    local p = Theme.cur.light and { 244, 236, 220 } or Theme.cur.paper
    nvgFillColor(vg_, RAW(p[1], p[2], p[3], 255))
    nvgText(vg_, x, y, ch, nil)
    G.raw = false
end

local function DrawMenu()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    local usableH = H - G.safeTop - G.safeBottom
    local midY = top + usableH * 0.5
    GameDraw.Background(cx, midY - 255)
    DrawCrystals()
    -- 守夜段位：点击查看段位与排行榜
    local tier = Goals.RankInfo()
    if G.button("段位 · " .. tier.name, 208, 34 + top, 150, 52, { ghost = true, size = 20, color = tier.color }) then
        Sfx.Play("tok")
        LoadRank(RankTab())
        SetScreen("rank")
    end

    -- 音效/音乐开关
    if G.button(Save.data.sound and "音效 开" or "音效 关", W - 250, 34 + top, 106, 52, { ghost = true, size = 20, color = { 200, 212, 245 } }) then
        Save.data.sound = not Save.data.sound
        Sfx.enabled = Save.data.sound
        Save.Flush()
        Sfx.Play("tok")
    end
    if G.button(Save.data.music and "音乐 开" or "音乐 关", W - 134, 34 + top, 106, 52, { ghost = true, size = 20, color = { 200, 212, 245 } }) then
        Save.data.music = not Save.data.music
        Sfx.SetMusic(Save.data.music)
        Save.Flush()
        Sfx.Play("tok")
    end

    -- 标题
    local ty = max(130 + top, midY - 468)
    G.text(Data.TITLE, cx - 26, ty, 82, nvgRGBA(255, 236, 190, 255))
    Seal(cx + 236, ty + 6, 54, "夜")
    G.text("一 盏 灯  ·  一 笔 封 夜  ·  拔 剑 破 妄", cx, ty + 66, 20, nvgRGBA(190, 205, 240, 230))

    -- 演示：光点绕灯画圈（实时反映当前装备灯笼与主题）
    local ly = ty + 188
    local lantern = Data.LANTERN_BY_ID[Save.data.lantern] or Data.LANTERNS[1]
    local R = 88
    local a0 = G.t * 2.2
    local vg = vg_
    nvgLineCap(vg, NVG_ROUND)
    for pass = 1, 2 do
        nvgBeginPath(vg)
        for i = 0, 40 do
            local a = a0 - i * 0.12
            local rr = R + 6 * sin(a * 3 + G.t)
            local x, y = cx + cos(a) * rr, ly + sin(a) * rr * 0.90
            if i == 0 then nvgMoveTo(vg, x, y) else nvgLineTo(vg, x, y) end
        end
        nvgStrokeColor(vg, pass == 1 and G.col(lantern.color, 72) or nvgRGBA(255, 252, 235, 232))
        nvgStrokeWidth(vg, pass == 1 and 14 or 4)
        nvgStroke(vg)
    end
    for k = 1, 4 do
        local sa = a0 - k * 0.85
        local sr = R + 6 * sin(sa * 3 + G.t)
        G.circle(cx + cos(sa) * sr, ly + sin(sa) * sr * 0.90, 3.2 - k * 0.5, G.col(lantern.color, 200 - k * 35))
    end
    local hr = R + 6 * sin(a0 * 3 + G.t)
    G.glow(cx + cos(a0) * hr, ly + sin(a0) * hr * 0.90, 38, lantern.color, 205)
    G.circle(cx + cos(a0) * hr, ly + sin(a0) * hr * 0.90, 9, nvgRGBA(255, 255, 245, 255))
    GameDraw.Lantern(cx, ly, lantern.color, 1, 0, 0.92)

    -- 玩法
    local d = Save.data
    local bw = min(W - 76, 588)
    local bx = cx - bw / 2
    local by = ly + 136
    local unlockedEarly = (d.bestWave.campaign or 0) >= 2 or d.wins > 0
    local unlocked = (d.bestWave.campaign or 0) >= 3 or d.wins > 0
    G.text("— 光 绳 守 夜 —", cx, by - 20, 19, nvgRGBA(190, 205, 240, 205))
    local campSub
    if d.wins > 0 then campSub = "已守到天亮 " .. d.wins .. " 次 · 最高 " .. d.best.campaign
    elseif (d.bestWave.campaign or 0) > 0 then campSub = "最远守过第 " .. d.bestWave.campaign .. " 波 · 共 12 波"
    else campSub = "画圈封印暗影 · 绕灯护阵 · 12 波天亮" end
    if G.button("守  夜", bx, by, bw, 88, { sub = campSub, size = 34 }) then
        Sfx.Play("tok")
        StartGame("campaign")
    end
    local gap4 = 10
    local tw = (bw - gap4 * 3) / 4
    local lock2, lock3 = "过第 2 波", "过第 3 波"
    if G.button("长夜", bx, by + 98, tw, 76, { sub = unlocked and "无尽波次" or lock3, size = 24, color = { 150, 180, 255 }, disabled = not unlocked }) then
        Sfx.Play("tok")
        StartGame("endless")
    end
    if G.button("行灯", bx + tw + gap4, by + 98, tw, 76, { sub = unlockedEarly and "灯笼游走" or lock2, size = 24, color = { 170, 255, 200 }, disabled = not unlockedEarly }) then
        Sfx.Play("tok")
        StartGame("walk")
    end
    if G.button("破阵", bx + (tw + gap4) * 2, by + 98, tw, 76, { sub = unlockedEarly and "圈阵爆破" or lock2, size = 24, color = { 255, 214, 130 }, disabled = not unlockedEarly }) then
        Sfx.Play("tok")
        StartGame("beacon")
    end
    local _, mods = DailyInfo()
    if G.button("每日", bx + (tw + gap4) * 3, by + 98, tw, 76, { sub = unlocked and mods[1].name or lock3, size = 24, color = { 255, 150, 170 }, disabled = not unlocked }) then
        Sfx.Play("tok")
        StartGame("daily")
    end
    G.text("— 墨 斗 单 挑 —", cx, by + 202, 19, nvgRGBA(190, 205, 240, 205))
    local fsub = (d.bestWave.fight or 0) > 0 and ("最远连胜 " .. d.bestWave.fight .. " 关 · 最高 " .. d.best.fight) or "攻 · 挡 · 闪 · 弹反追击斩"
    if G.button("拔  剑", bx, by + 220, bw, 88, { sub = fsub, size = 34, color = { 255, 130, 110 } }) then
        Sfx.Play("swing")
        Fight.Start()
        SetScreen("fight")
    end
    local qw = (bw - 36) / 4
    local qy = by + 324
    if G.button("灯笼铺", bx, qy, qw, 68, { ghost = true, size = 22, color = { 200, 255, 160 } }) then
        Sfx.Play("tok")
        SetScreen("lanterns")
    end
    if G.button("图鉴", bx + (qw + 12), qy, qw, 68, { ghost = true, size = 22, color = { 200, 212, 245 } }) then
        Sfx.Play("tok")
        SetScreen("help")
    end
    local gDone, gTotal = Goals.DoneCount()
    if G.button("手记 " .. gDone .. "/" .. gTotal, bx + (qw + 12) * 2, qy, qw, 68, { ghost = true, size = 22, color = { 255, 214, 130 } }) then
        Sfx.Play("tok")
        SetScreen("goals")
    end
    if G.button("排行榜", bx + (qw + 12) * 3, qy, qw, 68, { ghost = true, size = 22, color = { 255, 170, 190 } }) then
        Sfx.Play("tok")
        LoadRank(RankTab())
        SetScreen("rank")
    end
    -- 心情主题
    if G.button("心情 · " .. Theme.cur.name, bx, qy + 80, bw, 70, { ghost = true, sub = "水墨 · 冰蓝 · 雨夜 · 萤火（全套画面与配乐）", size = 25, color = { 255, 214, 130 } }) then
        Sfx.Play("tok")
        SetScreen("themes")
    end
    G.text("v" .. Data.VERSION, cx, H - 46 - G.safeBottom, 18, nvgRGBA(150, 165, 200, 190), nil, false)
end

local function DrawThemes()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    GameDraw.Background(cx, H * 0.5)
    G.dim(90)
    G.text("今天是什么心情", cx, 118 + top, 50, nvgRGBA(255, 236, 190, 255))
    G.text("整套画面、配色和配乐一起换，随时可以再改", cx, 168 + top, 22, nvgRGBA(190, 205, 240, 230))
    local cw = min(W - 60, 620)
    local ch = 172
    local x = cx - cw / 2
    local y0 = 216 + top
    for i, t in ipairs(Theme.LIST) do
        local y = y0 + (i - 1) * (ch + 16)
        local using = Theme.cur.id == t.id
        G.rrect(x, y, cw, ch, 22, nvgRGBA(18, 24, 48, 225), using and nvgRGBA(255, 214, 130, 255) or nvgRGBA(150, 165, 200, 110), using and 3 or 1.5)
        -- 色卡
        G.raw = true
        for k, c in ipairs(t.swatch) do
            G.circle(x + 50 + (k - 1) * 34, y + 52, 22, RAW(c[1], c[2], c[3], 255))
            G.ring(x + 50 + (k - 1) * 34, y + 52, 22, RAW(128, 128, 128, 160), 1.5)
        end
        G.raw = false
        G.text(t.name, x + 170, y + 50, 34, nvgRGBA(255, 248, 230, 255), "l")
        G.textBox(t.mood, x + 34, y + 96, cw - 210, 21, nvgRGBA(205, 215, 240, 255), "lt")
        if using then
            G.text("当前", x + cw - 96, y + ch / 2, 28, nvgRGBA(255, 214, 130, 255))
        elseif G.button("换上", x + cw - 170, y + ch / 2 - 36, 144, 72, { size = 26 }) then
            ApplyTheme(t.id)
            Save.Flush()
            Sfx.Play("pick")
        end
    end
    local backY = min(y0 + 4 * (ch + 16) + 12, H - G.safeBottom - 96)
    if G.button("返回", cx - 130, backY, 260, 76, { ghost = true, color = { 170, 190, 240 } }) then
        Sfx.Play("back")
        SetScreen("menu")
    end
end

local function DrawLanterns()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    GameDraw.Background(cx, H * 0.5)
    G.dim(120)
    DrawCrystals()
    G.text("灯笼铺", cx, 128 + top, 54, nvgRGBA(255, 236, 190, 255))
    G.text("用萤晶换一盏新灯，开局就不一样", cx, 178 + top, 22, nvgRGBA(190, 205, 240, 230))
    local d = Save.data
    local cw = min(W - 60, 620)
    local ch = 146
    local x = cx - cw / 2
    local y0 = 224 + top
    for i, l in ipairs(Data.LANTERNS) do
        local y = y0 + (i - 1) * (ch + 16)
        local owned = d.owned[l.id]
        local using = d.lantern == l.id
        G.rrect(x, y, cw, ch, 22, nvgRGBA(18, 24, 48, 235), G.col(l.color, using and 255 or 110), using and 3 or 1.5)
        GameDraw.Lantern(x + 70, y + ch / 2 + 4, l.color, 0.5, 0, 0.72)
        G.text(l.name, x + 140, y + 42, 32, nvgRGBA(255, 248, 230, 255), "l")
        G.textBox(l.desc, x + 140, y + 68, cw - 322, 21, nvgRGBA(205, 215, 240, 255), "lt")
        local bx, bw2 = x + cw - 172, 150
        if using then
            G.text("使用中", bx + bw2 / 2, y + ch / 2, 26, G.col(l.color, 255))
        elseif owned then
            if G.button("选用", bx, y + ch / 2 - 34, bw2, 68, { ghost = true, size = 26, color = l.color }) then
                d.lantern = l.id
                Save.Flush()
                Sfx.Play("pick")
            end
        else
            local can = d.crystals >= l.cost
            if G.button("解锁", bx, y + ch / 2 - 40, bw2, 80, { sub = l.cost .. " 萤晶", size = 26, color = can and { 200, 255, 140 } or { 150, 150, 170 } }) then
                if can then
                    d.crystals = d.crystals - l.cost
                    d.owned[l.id] = true
                    d.lantern = l.id
                    local fresh, reward = Goals.Check()
                    Save.Flush()
                    Sfx.Play("buy")
                    if #fresh > 0 then
                        Toast("解锁「" .. l.name .. "」 · 手记达成 +" .. reward)
                    else
                        Toast("解锁了「" .. l.name .. "」")
                    end
                else
                    Sfx.Play("empty")
                    Toast("萤晶不够，多守几夜吧")
                end
            end
        end
    end
    local backY = min(y0 + 5 * (ch + 16) + 12, H - G.safeBottom - 96)
    if G.button("返回", cx - 130, backY, 260, 76, { ghost = true, color = { 170, 190, 240 } }) then
        Sfx.Play("back")
        SetScreen("menu")
    end
end

local HELP_ORDER = { "wisp", "dart", "brute", "splitter", "mini", "cutter", "shell", "bomber", "phantom", "healer", "leech", "twin", "blink", "boss" }
local HELP_PER_PAGE = 7
local helpPage_ = 1

--- 图鉴：前几页是暗影，最后一页是祝福共鸣
local function DrawHelp()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    GameDraw.Background(cx, H * 0.5)
    G.dim(140)
    local enemyPages = math.ceil(#HELP_ORDER / HELP_PER_PAGE)
    local totalPages = enemyPages + 1
    helpPage_ = G.clamp(helpPage_, 1, totalPages)
    local cw = min(W - 60, 640)
    local x = cx - cw / 2
    local y0 = 204 + top
    local rowH = 104
    if helpPage_ <= enemyPages then
        G.text("暗影图鉴", cx, 84 + top, 50, nvgRGBA(255, 236, 190, 255))
        G.textBox("按住拖动画出光绳，首尾交叉成圈即可封印圈内的暗影。圈越小、越圆，伤害越高；松手光绳消散。", x, 122 + top, cw, 21, nvgRGBA(205, 215, 240, 255), "ct")
        local startIdx = (helpPage_ - 1) * HELP_PER_PAGE + 1
        for i = startIdx, min(#HELP_ORDER, startIdx + HELP_PER_PAGE - 1) do
            local id = HELP_ORDER[i]
            local def = Data.ENEMIES[id]
            local y = y0 + (i - startIdx) * rowH
            G.rrect(x, y, cw, rowH - 10, 18, nvgRGBA(18, 24, 48, 220), G.col(def.color, 90), 1.5)
            local e = {
                type = id, def = def, x = x + 52, y = y + (rowH - 10) / 2, r = min(def.r, 27), hp = 1, maxHp = 1, t = G.t + i,
                born = 1, flash = 0, slowT = 0, dizzy = 0, hidden = false, armor = (id == "shell"),
                vx = -40, vy = 0, charging = 0, dead = false,
            }
            if id == "phantom" then e.hidden = (G.t % 3.8) > 2.3 end
            if id == "blink" then e.blinkWarn = (G.t % 2.6) > 2.0 end
            GameDraw.Enemy(e)
            G.text(def.name, x + 104, y + 26, 26, G.col(def.color, 255), "l")
            G.text("生命 " .. def.hp, x + cw - 20, y + 26, 19, nvgRGBA(175, 192, 225, 220), "r", false)
            G.textBox(Data.ENEMY_TIPS[id], x + 104, y + 46, cw - 126, 20, nvgRGBA(205, 215, 240, 255), "lt")
        end
    else
        G.text("祝福共鸣", cx, 84 + top, 50, nvgRGBA(255, 236, 190, 255))
        G.textBox("局内两项相关祝福都升到 Lv." .. Data.RESONANCE_LEVEL .. " 时自动激活组合效果，本局有效。选卡时会提示哪张卡能触发共鸣。", x, 122 + top, cw, 21, nvgRGBA(205, 215, 240, 255), "ct")
        for i, r in ipairs(Data.RESONANCES) do
            local y = y0 + (i - 1) * rowH
            G.rrect(x, y, cw, rowH - 10, 18, nvgRGBA(18, 24, 48, 220), G.col(r.color, 110), 1.5)
            G.glow(x + 52, y + (rowH - 10) / 2, 34, r.color, 90)
            G.text(r.name, x + 52, y + (rowH - 10) / 2, 28, G.col(r.color, 255), "c")
            local a = Data.UPGRADE_BY_ID[r.need[1]].name
            local b = Data.UPGRADE_BY_ID[r.need[2]].name
            G.text(a .. " + " .. b, x + 104, y + 26, 24, nvgRGBA(255, 244, 214, 255), "l")
            G.textBox(r.desc, x + 104, y + 46, cw - 126, 20, nvgRGBA(205, 215, 240, 255), "lt")
        end
    end
    local navY = min(y0 + HELP_PER_PAGE * rowH + 14, H - G.safeBottom - 96)
    G.text("第 " .. helpPage_ .. " / " .. totalPages .. " 页", cx, navY - 14, 20, nvgRGBA(185, 200, 230, 210))
    if G.button("上一页", x, navY + 6, 160, 72, { ghost = true, size = 24, disabled = helpPage_ <= 1, color = { 190, 210, 245 } }) then
        Sfx.Play("click")
        helpPage_ = helpPage_ - 1
    end
    if G.button("返回", cx - 100, navY + 6, 200, 72, { ghost = true, size = 26, color = { 170, 190, 240 } }) then
        Sfx.Play("back")
        SetScreen("menu")
    end
    if G.button("下一页", x + cw - 160, navY + 6, 160, 72, { ghost = true, size = 24, disabled = helpPage_ >= totalPages, color = { 190, 210, 245 } }) then
        Sfx.Play("click")
        helpPage_ = helpPage_ + 1
    end
end

local function DrawGoals()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    GameDraw.Background(cx, H * 0.5)
    G.dim(140)
    DrawCrystals()
    local done, total = Goals.DoneCount()
    G.text("守夜手记", cx, 128 + top, 52, nvgRGBA(255, 236, 190, 255))
    G.text("已达成 " .. done .. " / " .. total .. " · 达成即得萤晶", cx, 176 + top, 22, nvgRGBA(190, 205, 240, 230))
    local perPage = 9
    local totalPages = max(1, math.ceil(#Goals.LIST / perPage))
    goalsPage_ = G.clamp(goalsPage_, 1, totalPages)
    local startIdx = (goalsPage_ - 1) * perPage + 1
    local endIdx = min(#Goals.LIST, startIdx + perPage - 1)

    local cw = min(W - 50, 660)
    local x = cx - cw / 2
    local y0 = 222 + top
    local rowH = 88
    local d = Save.data
    for idx = startIdx, endIdx do
        local slot = idx - startIdx
        local g = Goals.LIST[idx]
        local y = y0 + slot * rowH
        local ok = d.goals[g.id]
        local cur, target = g.prog(d)
        cur = min(cur or 0, target)
        G.rrect(x, y, cw, rowH - 10, 16, nvgRGBA(18, 24, 48, 225), ok and nvgRGBA(255, 214, 130, 165) or nvgRGBA(120, 135, 180, 70), 1.5)
        if ok then
            G.circle(x + 34, y + (rowH - 10) / 2, 14, nvgRGBA(255, 214, 130, 255))
            G.text("✓", x + 34, y + (rowH - 10) / 2, 20, nvgRGBA(40, 26, 10, 255), "c", false)
        else
            G.ring(x + 34, y + (rowH - 10) / 2, 13, nvgRGBA(150, 165, 200, 160), 2)
        end
        G.text(g.name, x + 64, y + 26, 26, ok and nvgRGBA(255, 236, 190, 255) or nvgRGBA(235, 240, 255, 255), "l")
        local descStr = g.desc
        if not ok and target > 1 then descStr = descStr .. "（" .. cur .. "/" .. target .. "）" end
        G.text(descStr, x + 64, y + 54, 20, nvgRGBA(185, 200, 230, 245), "l", false)
        G.text((ok and "已领 " or "+") .. g.reward .. " 萤晶", x + cw - 20, y + (rowH - 10) / 2, 22, ok and nvgRGBA(150, 165, 200, 200) or nvgRGBA(200, 255, 140, 255), "r", false)
    end

    local navY = min(y0 + perPage * rowH + 14, H - G.safeBottom - 96)
    G.text("第 " .. goalsPage_ .. " / " .. totalPages .. " 页", cx, navY - 18, 20, nvgRGBA(185, 200, 230, 210))
    if G.button("上一页", x, navY + 6, 160, 72, { ghost = true, size = 24, disabled = goalsPage_ <= 1, color = { 190, 210, 245 } }) then
        Sfx.Play("click")
        goalsPage_ = goalsPage_ - 1
    end
    if G.button("返回", cx - 100, navY + 6, 200, 72, { ghost = true, size = 26, color = { 170, 190, 240 } }) then
        Sfx.Play("back")
        SetScreen("menu")
    end
    if G.button("下一页", x + cw - 160, navY + 6, 160, 72, { ghost = true, size = 24, disabled = goalsPage_ >= totalPages, color = { 190, 210, 245 } }) then
        Sfx.Play("click")
        goalsPage_ = goalsPage_ + 1
    end
end

local RANK_TABS = {
    { key = "lr_endless_best", name = "长夜榜" },
    { key = "lr_campaign_best", name = "守夜榜" },
    { key = "lr_fight_best", name = "墨斗榜" },
}
local rank_ = { tab = 1, list = nil, mine = nil, err = nil, loading = false, token = 0 }

LoadRank = function(tab)
    rank_.tab = tab
    rank_.list, rank_.mine, rank_.err = nil, nil, nil
    rank_.loading = true
    rank_.token = rank_.token + 1
    local token = rank_.token
    Save.FetchRank(RANK_TABS[tab].key, 15, function(list, mine, err)
        if token ~= rank_.token then return end
        rank_.loading = false
        if err then rank_.err = err end
        if list then rank_.list = list end
        if mine then rank_.mine = mine end
    end)
end

RankTab = function() return rank_.tab end

local function DrawRank()
    local W, H = G.W, G.H
    local cx = W / 2
    local top = G.safeTop
    GameDraw.Background(cx, H * 0.5)
    G.dim(140)
    G.text("段位与排行", cx, 104 + top, 52, nvgRGBA(255, 236, 190, 255))
    local cw = min(W - 60, 620)
    local x = cx - cw / 2
    -- 我的守夜段位
    local tier, nxt, prog = Goals.RankInfo()
    local pts = Save.data.rankPts or 0
    local cy0 = 150 + top
    G.rrect(x, cy0, cw, 96, 20, nvgRGBA(16, 22, 46, 225), G.col(tier.color, 170), 2)
    G.glow(x + 50, cy0 + 40, 42, tier.color, 110)
    G.text(tier.name, x + 50, cy0 + 40, 30, G.col(tier.color, 255))
    G.text("守夜段位 · " .. pts .. " 分", x + 100, cy0 + 26, 22, nvgRGBA(235, 240, 255, 255), "l")
    local barW = cw - 124
    G.rrect(x + 100, cy0 + 50, barW, 10, 5, nvgRGBA(255, 255, 255, 30))
    G.rrect(x + 100, cy0 + 50, max(10, barW * prog), 10, 5, G.col(tier.color, 230))
    G.text(nxt and ("距「" .. nxt.name .. "」还差 " .. (nxt.pts - pts) .. " 分") or "已达最高段位", x + cw - 20, cy0 + 26, 18, nvgRGBA(185, 200, 230, 220), "r", false)
    G.text("评级得分 S30 · A20 · B10 · C3，每日 ×1.5，墨斗每关 3 分", x + cw / 2, cy0 + 76, 18, nvgRGBA(190, 202, 232, 235), "c", false)
    local tw = (cw - 32) / 3
    for i, t in ipairs(RANK_TABS) do
        local sel = rank_.tab == i
        if G.button(t.name, x + (i - 1) * (tw + 16), 262 + top, tw, 62, { ghost = not sel, size = 26, color = sel and { 255, 200, 110 } or { 170, 190, 240 } }) and not sel then
            Sfx.Play("click")
            LoadRank(i)
        end
    end
    local y0 = 348 + top
    local availH = H - G.safeBottom - 148 - y0
    local rowH = min(48, floor(availH / 15))
    G.rrect(x, y0 - 8, cw, 15 * rowH + 16, 20, nvgRGBA(16, 22, 46, 225), nvgRGBA(255, 214, 130, 80), 1.5)
    if rank_.list and #rank_.list > 0 then
        for i, e in ipairs(rank_.list) do
            local y = y0 + (i - 1) * rowH + rowH / 2
            if e.isMe then G.rrect(x + 6, y - rowH / 2 + 3, cw - 12, rowH - 6, 12, nvgRGBA(255, 214, 130, 40)) end
            local rc = i == 1 and nvgRGBA(255, 214, 110, 255) or (i <= 3 and nvgRGBA(220, 230, 255, 255) or nvgRGBA(160, 175, 210, 255))
            G.text(tostring(i), x + 40, y, i <= 3 and 26 or 22, rc, "c", false)
            G.text(e.name .. (e.isMe and "（我）" or ""), x + 80, y, 22, nvgRGBA(235, 240, 255, 255), "l", false)
            G.text(tostring(e.score), x + cw - 24, y, 24, nvgRGBA(255, 244, 214, 255), "r", false)
        end
    else
        local msg = "正在点灯查看……"
        if not rank_.loading then msg = rank_.err or "还没有人上榜，去当第一个守夜人" end
        G.textBox(msg, x + 30, y0 + 15 * rowH * 0.42, cw - 60, 24, nvgRGBA(190, 205, 240, 230), "ct")
    end
    local by = min(y0 + 15 * rowH + 22, H - G.safeBottom - 126)
    if rank_.mine then
        G.text("我的名次  第 " .. tostring(rank_.mine.rank) .. " 名 · " .. tostring(rank_.mine.score) .. " 分", cx, by + 10, 24, nvgRGBA(200, 255, 170, 240))
    else
        local best = ({ Save.data.best.endless, Save.data.best.campaign, Save.data.best.fight })[rank_.tab] or 0
        G.text("我的最高分  " .. best, cx, by + 10, 24, nvgRGBA(200, 255, 170, 240))
    end
    if G.button("返回", cx - 130, by + 38, 260, 74, { ghost = true, color = { 170, 190, 240 } }) then
        Sfx.Play("back")
        SetScreen("menu")
    end
end

--- 演示 / 自动化测试用：跳转界面或换主题
function LR_Goto(what, arg)
    if what == "theme" then ApplyTheme(arg)
    elseif what == "fight" then Fight.Start(); SetScreen("fight")
    elseif what == "menu" or what == "themes" then SetScreen(what)
    else StartGame(what) end
end

local function HandleGameAction(action)
    if not action then return end
    Sfx.Play("click")
    if action == "pause" then
        Game.SetPaused(true)
    elseif action == "resume" then
        Game.SetPaused(false)
    elseif action == "retry" then
        Game.Start(lastMode_, lastOpts_)
    elseif action == "menu" then
        SetScreen("menu")
    elseif action == "speed" then
        Save.data.speed = Game.CycleSpeed()
        Save.Flush()
    elseif action == "ai" then
        Game.SetAI(not Game.AIOn())
    elseif action == "revive" then
        Game.Revive()
    elseif action == "giveup" then
        Game.DeclineRevive()
    elseif action == "sound" then
        Save.data.sound = not Save.data.sound
        Sfx.enabled = Save.data.sound
        Save.Flush()
    elseif action == "music" then
        Save.data.music = not Save.data.music
        Sfx.SetMusic(Save.data.music)
        Save.Flush()
    end
    G.minPressTime = G.t
end

function HandleRender(eventType, eventData)
    if vg_ == nil then return end
    nvgBeginFrame(vg_, logicalW_, logicalH_, dpr_)
    nvgScale(vg_, G.scale, G.scale)
    G.uiBlocked = false

    if screen_ == "menu" then
        DrawMenu()
    elseif screen_ == "lanterns" then
        DrawLanterns()
    elseif screen_ == "help" then
        DrawHelp()
    elseif screen_ == "goals" then
        DrawGoals()
    elseif screen_ == "rank" then
        DrawRank()
    elseif screen_ == "themes" then
        DrawThemes()
    elseif screen_ == "fight" then
        local act = Fight.Draw()
        if act == "retry" then
            Sfx.Play("click")
            Fight.Start()
            G.minPressTime = G.t
        elseif act == "menu" then
            Sfx.Play("back")
            SetScreen("menu")
        elseif act == "pause" then
            Sfx.Play("click")
            Fight.SetPaused(true)
        elseif act == "resume" then
            Sfx.Play("click")
            Fight.SetPaused(false)
        elseif act == "sound" then
            Sfx.Play("click")
            Save.data.sound = not Save.data.sound
            Sfx.enabled = Save.data.sound
            Save.Flush()
        elseif act == "music" then
            Sfx.Play("click")
            Save.data.music = not Save.data.music
            Sfx.SetMusic(Save.data.music)
            Save.Flush()
        end
    elseif screen_ == "game" then
        HandleGameAction(GameDraw.Draw())
    end

    if toastT_ > 0 and toast_ then
        local a = min(1, toastT_ * 2)
        local W = G.W
        G.rrect(W / 2 - 220, G.H - 190, 440, 60, 30, G.rgba(10, 14, 30, 220 * a), G.rgba(200, 255, 140, 160 * a), 1.5)
        G.text(toast_, W / 2, G.H - 160, 24, G.rgba(230, 255, 200, 255 * a))
    end

    nvgEndFrame(vg_)
    -- 点击只在产生它的那一帧有效
    G.ptr.released = false
    G.ptr.pressed = false
end



