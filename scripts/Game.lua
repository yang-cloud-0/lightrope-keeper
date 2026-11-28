-- Game.lua  一局游戏的全部逻辑（光绳、封印、暗影、波次、祝福）
local G = require "Gfx"
local Data = require "Data"
local Sfx = require "Sfx"
local Save = require "Save"
local Goals = require "Goals"

local Game = {}

local sqrt, floor, max, min, abs, sin, cos, pi = math.sqrt, math.floor, math.max, math.min, math.abs, math.sin, math.cos, math.pi

---@class RunState
local S = nil
Game.S = nil

-- ---------------------------------------------------------------------------
-- 工具
-- ---------------------------------------------------------------------------
local function makeRng(seed)
    local s = seed % 2147483647
    if s <= 0 then s = s + 2147483646 end
    return function()
        s = (s * 48271) % 2147483647
        return (s - 1) / 2147483646
    end
end

local function rnd(a, b) return a + (b - a) * S.rng() end
local function rndInt(a, b) return a + floor(S.rng() * (b - a + 1) * 0.999999) end

local function lv(id) return S.up[id] or 0 end
local function res(id) return S.res[id] == true end

local function segIntersect(ax, ay, bx, by, cx, cy, dx, dy)
    local rx, ry = bx - ax, by - ay
    local sx, sy = dx - cx, dy - cy
    local den = rx * sy - ry * sx
    if abs(den) < 1e-9 then return nil end
    local t = ((cx - ax) * sy - (cy - ay) * sx) / den
    local u = ((cx - ax) * ry - (cy - ay) * rx) / den
    if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
        return ax + rx * t, ay + ry * t
    end
    return nil
end

local function pointInPoly(px, py, poly)
    local inside = false
    local n = #poly
    local j = n
    for i = 1, n do
        local xi, yi = poly[i].x, poly[i].y
        local xj, yj = poly[j].x, poly[j].y
        if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi) then
            inside = not inside
        end
        j = i
    end
    return inside
end

local function distToSeg(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local l2 = dx * dx + dy * dy
    local t = 0
    if l2 > 0 then t = G.clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0, 1) end
    local qx, qy = ax + dx * t, ay + dy * t
    local ex, ey = px - qx, py - qy
    return sqrt(ex * ex + ey * ey), qx, qy
end

-- ---------------------------------------------------------------------------
-- 特效
-- ---------------------------------------------------------------------------
-- 估算飘字宽度：中文按 1 个字号，ASCII 按 0.55 个字号
local function textWidth(str, size)
    local wide, narrow = 0, 0
    for ch in str:gmatch("[\1-\127\194-\244][\128-\191]*") do
        if #ch > 1 then wide = wide + 1 else narrow = narrow + 1 end
    end
    return (wide + narrow * 0.55) * size
end

local function addText(x, y, str, color, size, life)
    local list = S.texts
    size = size or 26
    -- 横向夹进屏幕，避免靠边的飘字被裁掉
    local hw = textWidth(str, size * 1.1) * 0.5 + 12
    if G.W > hw * 2 then x = G.clamp(x, hw, G.W - hw) end
    y = G.clamp(y, 150 + (G.safeTop or 0), G.H - 60)
    -- 与刚出现的飘字重叠时向上错开，最多错开 4 层
    for _ = 1, 4 do
        local hit = false
        for _, o in ipairs(list) do
            if o.t < 0.45 and abs(o.y - y) < (o.size + size) * 0.5 and abs(o.x - x) < hw + textWidth(o.str, o.size) * 0.5 then
                hit = true
                break
            end
        end
        if not hit then break end
        y = y - size - 4
    end
    list[#list + 1] = { x = x, y = y, str = str, c = color or { 255, 255, 255 }, size = size or 26, t = 0, life = life or 0.9 }
end

local function burst(x, y, color, n, speed, size)
    local list = S.parts
    if #list > 260 then return end
    for i = 1, n do
        local a = math.random() * pi * 2
        local sp = (speed or 160) * (0.35 + math.random() * 0.75)
        list[#list + 1] = { x = x, y = y, vx = cos(a) * sp, vy = sin(a) * sp, t = 0, life = 0.35 + math.random() * 0.45, c = color, r = (size or 4) * (0.6 + math.random() * 0.8) }
    end
end

local function shake(v) S.shake = max(S.shake, v) end

function Game.Hint(str, dur)
    S.hint = str
    S.hintT = dur or 4
end

-- ---------------------------------------------------------------------------
-- 属性计算
-- ---------------------------------------------------------------------------
local function recalc()
    local st = S.stats
    local lantern = S.lantern.id
    local ropeMul = 1 + 0.22 * lv("rope")
    local speedMul = 1 + 0.18 * lv("swift")
    if lantern == "firefly" then
        ropeMul = ropeMul + 0.2
        speedMul = speedMul + 0.12
    end
    if S.mods.short then ropeMul = ropeMul * 0.75 end
    st.ropeLen = 880 * ropeMul
    st.speed = 1500 * speedMul
    st.power = 1 + 0.5 * lv("power") + (S.mods.thick and 0.5 or 0)
    st.maxMult = 2.2 + 0.5 * lv("focus")
    st.roundBonus = 1.25 + 0.25 * lv("round")
    st.magnet = 80 * (1 + 0.6 * lv("magnet"))
    local moteMul = 1 + 0.3 * lv("greed")
    if S.mods.short then moteMul = moteMul + 0.6 end
    if S.mods.swarm then moteMul = moteMul + 0.4 end
    st.moteMul = moteMul
    st.crit = 0.15 * lv("crit")
    st.choices = 3
    if lantern == "glass" then st.choices = st.choices + 1 end
    if S.mods.frail then st.choices = st.choices + 1 end
    st.toughCd = ({ 8, 5, 3 })[lv("tough")] or 0
    st.pulseCd = ({ 9, 7, 5 })[lv("pulse")] or 0
    if S.res and S.res.bastion and st.pulseCd > 0 then st.pulseCd = st.pulseCd * 0.7 end   -- 共鸣·坚城
end

-- ---------------------------------------------------------------------------
-- 波次
-- ---------------------------------------------------------------------------
local function queueSpawn(t, etype)
    S.queue[#S.queue + 1] = { t = t, type = etype }
end

local function buildWave(w)
    S.queue = {}
    local countMul = S.mods.swarm and 1.35 or 1
    if S.mode == "campaign" then
        local def = Data.CAMPAIGN_WAVES[w]
        for _, g in ipairs(def) do
            local n = g[2]
            if g[1] ~= "boss" then n = max(1, floor(n * countMul + 0.5)) end
            for i = 1, n do queueSpawn(g[4] + (i - 1) * g[3], g[1]) end
        end
    else
        local budget = (5 + w * 2.5) * countMul
        if w % 10 == 0 then
            queueSpawn(1.5, "boss")
            budget = budget * 0.5
        end
        local pool = {}
        for _, p in ipairs(Data.ENDLESS_POOL) do
            if w >= p.from then pool[#pool + 1] = p end
        end
        -- 每波挑 2~4 种暗影，成组出现
        local kinds = min(#pool, 2 + floor(S.rng() * 2.999))
        local picks = {}
        for i = 1, kinds do
            local idx = rndInt(1, #pool)
            picks[#picks + 1] = pool[idx]
        end
        local at = 0
        local guard = 0
        while budget > 0 and guard < 60 do
            guard = guard + 1
            local p = picks[rndInt(1, #picks)]
            local n = max(1, min(floor(budget / p.cost), rndInt(2, 5)))
            local gap = max(0.35, 1.5 - w * 0.04) * (p.cost > 2 and 1.8 or 1)
            for i = 1, n do queueSpawn(at + (i - 1) * gap, p.type) end
            budget = budget - n * p.cost
            at = at + rnd(1.5, 3.5)
        end
    end
    if S.mods.scissor then
        local n = 1 + floor(w / 4)
        for i = 1, n do queueSpawn(3 + i * 4, "cutter") end
    end
    table.sort(S.queue, function(a, b) return a.t < b.t end)
    S.waveT = 0
    S.waveTotal = #S.queue
end

local function spawnPos()
    local W, H = G.W, G.H
    local base = min(W, H) * 0.5 + 50
    local rx = min(W * 0.5 + 50, base + 230)
    local ry = min(H * 0.5 + 50, base + 230)
    local a = S.rng() * pi * 2
    return W * 0.5 + cos(a) * rx, H * 0.5 + sin(a) * ry
end

--- solo = true 时双生影不再自动生成同伴（复活、测试用）
function Game.SpawnEnemy(etype, x, y, solo)
    local def = Data.ENEMIES[etype]
    if not x then
        x, y = spawnPos()
        -- 首领从下半圈进场，避免压住顶部的波次文字与首领血条
        if etype == "boss" and y < G.H * 0.5 then y = G.H - y end
    end
    local w = S.wave
    local hp = def.hp
    local speed = def.speed
    if etype ~= "boss" then
        if S.mods.thick then hp = hp + 1 end
        if S.mode ~= "campaign" then
            hp = hp + floor((w - 1) / 6)
            speed = speed * min(1.6, 1 + 0.02 * (w - 1))
        end
    elseif S.mode ~= "campaign" then
        hp = hp + 25 * (floor(w / 10) - 1)
    end
    if S.mods.fast then speed = speed * 1.25 end
    local e = {
        type = etype, def = def, x = x, y = y, r = def.r, hp = hp, maxHp = hp, speed = speed,
        t = S.rng() * 10, born = 0, flash = 0, slowT = 0, kx = 0, ky = 0, dead = false,
        phase = 0, hidden = false, dizzy = 0, searAcc = 0, burnAcc = 0,
        summonT = 5, chargeT = 8, charging = 0, dashT = 0, armor = (etype == "shell"),
    }
    S.enemies[#S.enemies + 1] = e
    -- 精英：生命翻倍、体型更大，击破奖励翻倍
    if etype ~= "boss" and etype ~= "mini" and etype ~= "twin" and S.wave >= Data.ELITE_FROM
        and S.rng() < (S.mode == "campaign" and Data.ELITE_CHANCE_CAMPAIGN or Data.ELITE_CHANCE) then
        e.elite = true
        e.hp = e.hp * 2
        e.maxHp = e.hp
        e.r = def.r * 1.2
    end
    -- 双生影成对出现
    if etype == "twin" and not solo then
        local a = S.rng() * pi * 2
        local m = Game.SpawnEnemy("twin", x + cos(a) * 46, y + sin(a) * 46, true)
        e.mate, m.mate = m, e
    end
    if etype == "boss" then
        S.boss = e
        Game.Hint("夜魇降临！反复圈住它，小心冲撞", 5)
        Sfx.Play("wave", 0.9, 0.6)
        shake(14)
    end
    if not S.seen[etype] then
        S.seen[etype] = true
        if etype == "cutter" then Game.Hint("红色剪影会剪断光绳，趁它眩晕或抢先圈住它", 5)
        elseif etype == "shell" then Game.Hint("甲影的外壳只有小圈（聚光）才能击穿", 5)
        elseif etype == "phantom" then Game.Hint("隐影隐身时无法被封印，等它现形", 5)
        elseif etype == "bomber" then Game.Hint("爆影被击破会爆炸，把它和别的暗影圈在一起", 5)
        elseif etype == "splitter" then Game.Hint("裂影被击破后会分裂成两只碎影", 4)
        elseif etype == "healer" then Game.Hint("绿色愈影会给身边暗影回血，先封印它", 4)
        elseif etype == "leech" then Game.Hint("噬萤影会吞掉萤火，击破后吐出来", 4)
        elseif etype == "twin" then Game.Hint("双生影要一圈同时封住两只，否则会互相复活", 5)
        elseif etype == "blink" then Game.Hint("闪影亮起紫光时会向灯笼闪现一段", 4)
        end
    end
    return e
end

local function startWave(w)
    S.wave = w
    buildWave(w)
    S.banner = { str = (S.mode == "campaign" and w == #Data.CAMPAIGN_WAVES) and "最终夜 · 夜魇" or ("第 " .. w .. " 波"), t = 0 }
    -- 本波首次出现的暗影写在横幅副标题里
    local fresh, mark = {}, {}
    for _, q in ipairs(S.queue) do
        if q.type ~= "boss" and not S.seen[q.type] and not mark[q.type] then
            mark[q.type] = true
            fresh[#fresh + 1] = Data.ENEMIES[q.type].name
        end
    end
    if #fresh > 0 then S.banner.sub = "新暗影 · " .. table.concat(fresh, "、") end
    Sfx.Play("wave", 0.6)
end

-- ---------------------------------------------------------------------------
-- 开局
-- ---------------------------------------------------------------------------
function Game.Start(mode, opts)
    opts = opts or {}
    local seed = opts.seed or (os.time() % 100000 + floor(G.t * 1000))
    local lantern = Data.LANTERN_BY_ID[Save.data.lantern] or Data.LANTERNS[1]
    S = {
        mode = mode, mods = {}, modList = opts.mods or {}, rng = makeRng(seed),
        cx = G.W * 0.5, cy = G.H * 0.5,
        time = 0, wave = 0, waveT = 0, waveTotal = 0, queue = {}, interT = 1.2,
        enemies = {}, motes = {}, parts = {}, texts = {}, fields = {}, echoes = {}, bolts = {}, seals = {}, rings = {}, beacons = {},
        rope = { pts = {}, len = 0 },
        head = { x = G.W * 0.5, y = G.H * 0.5 + 200, active = false, stun = 0 },
        lantern = { id = lantern.id, def = lantern, hp = 5, maxHp = 5, hitT = 0, pulseT = 0 },
        up = {}, res = {}, stats = {}, xp = 0, level = 1, pending = 0, choices = nil,
        score = 0, kills = 0, bestCombo = 0, motesGot = 0, seals_n = 0,
        state = "run", win = false, shake = 0, hint = nil, hintT = 0, banner = nil,
        revives = {}, elites = 0, twinPairs = 0, tideN = 0,
        toughT = 0, beaconCd = 2.0, lanternGuardT = 0, seen = {}, boss = nil, overT = 0, newBest = false,
        rounds = 0, bossKills = 0, hitsTaken = 0, revived = false, reviveT = 0, newGoals = {}, goalReward = 0,
        tutorial = not Save.data.tutorialDone, firstSeal = false, slowmo = 0,
    }
    Game.S = S
    for _, id in ipairs(S.modList) do S.mods[id] = true end
    if lantern.id == "ever" then S.lantern.maxHp = 7 end
    if lantern.id == "glass" then S.lantern.maxHp = 4 end
    if lantern.id == "thunder" then S.up.chain = 1; S.up.crit = 1 end
    if S.mods.frail then S.lantern.maxHp = 3 end
    S.lantern.hp = S.lantern.maxHp
    recalc()
    if S.tutorial then
        Game.Hint("按住屏幕拖动，用光绳画圈，把暗影圈在里面", 30)
    elseif #S.modList > 0 then
        -- 每日一夜：开局提示今日词条及效果
        local parts = {}
        for _, id in ipairs(S.modList) do
            for _, m in ipairs(Data.MODIFIERS) do
                if m.id == id then parts[#parts + 1] = m.name .. "（" .. m.desc .. "）" end
            end
        end
        Game.Hint("今日词条：" .. table.concat(parts, "；"), 6)
    end
    print("[Game] start mode=" .. mode .. " seed=" .. seed .. " lantern=" .. lantern.id)
end

-- ---------------------------------------------------------------------------
-- 伤害与击破
-- ---------------------------------------------------------------------------
local dropMotes

function Game.Damage(e, amount, source)
    if e.dead then return false end
    e.hp = e.hp - amount
    e.flash = 0.18
    if e.hp <= 0.001 then
        Game.Kill(e, source)
        return true
    end
    return false
end

function Game.Kill(e, source)
    if e.dead then return end
    e.dead = true
    local def = e.def
    S.kills = S.kills + 1
    local eliteMul = e.elite and 2 or 1
    S.score = S.score + floor(def.score * (1 + 0.1 * (S.wave - 1)) * eliteMul)
    burst(e.x, e.y, def.color, e.type == "boss" and 60 or 12, e.type == "boss" and 420 or 200, e.type == "boss" and 8 or 4)
    S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = e.r * 0.6, r1 = e.r * 2.2, t = 0, life = 0.35, c = def.color }
    Sfx.Play("pop", 0.55, 0.9 + math.random() * 0.3)
    dropMotes(e.x, e.y, def.motes * eliteMul)
    if e.elite then
        S.elites = S.elites + 1
        addText(e.x, e.y - e.r - 20, "精英击破！", { 255, 214, 110 }, 26, 0.9)
    end
    if e.eaten and e.eaten > 0 then
        -- 噬萤影吐出吞下的萤火
        for _ = 1, e.eaten do
            local a = math.random() * pi * 2
            local sp = 80 + math.random() * 120
            S.motes[#S.motes + 1] = { x = e.x, y = e.y, vx = cos(a) * sp, vy = sin(a) * sp, t = 0, got = false, ph = math.random() * 6 }
        end
    end
    if e.type == "twin" then
        local mate = e.mate
        if mate and not mate.dead then
            -- 同伴还活着：2.5 秒后把它复活
            S.revives[#S.revives + 1] = { t = 2.5, mate = mate, dead = false }
        else
            for _, rec in ipairs(S.revives) do
                if rec.mate == e and not rec.dead then
                    rec.dead = true
                    S.twinPairs = S.twinPairs + 1
                    S.score = S.score + 60
                    addText(e.x, e.y - 40, "双生同封！+60", { 255, 210, 130 }, 30, 1.1)
                end
            end
        end
    end

    if e.type == "splitter" then
        for i = -1, 1, 2 do
            local m = Game.SpawnEnemy("mini", e.x + i * 16, e.y + rnd(-10, 10))
            m.kx, m.ky = i * 160, rnd(-80, 80)
            m.born = 1
        end
    elseif e.type == "bomber" then
        local R = 135
        S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = 20, r1 = R, t = 0, life = 0.4, c = { 255, 170, 80 }, fill = true }
        Sfx.Play("boom", 0.8)
        shake(8)
        for i = 1, #S.enemies do
            local o = S.enemies[i]
            if not o.dead and o ~= e then
                local dx, dy = o.x - e.x, o.y - e.y
                if dx * dx + dy * dy < (R + o.r) * (R + o.r) then
                    Game.Damage(o, 3, "bomb")
                end
            end
        end
    elseif e.type == "boss" then
        S.boss = nil
        S.bossKills = S.bossKills + 1
        shake(24)
        S.slowmo = 1.2
        Sfx.Play("boom", 1.0, 0.7)
        if S.mode == "campaign" then
            -- 夜魇倒下，其余暗影一并消散
            for i = 1, #S.enemies do
                local o = S.enemies[i]
                if not o.dead then
                    o.dead = true
                    burst(o.x, o.y, o.def.color, 8, 160, 4)
                end
            end
            S.queue = {}
            S.revives = {}
        end
    end

    if source == "seal" and lv("nova") > 0 then
        local R = 95
        local dmg = 0.5 * lv("nova")
        S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = 10, r1 = R, t = 0, life = 0.3, c = { 255, 130, 170 } }
        for i = 1, #S.enemies do
            local o = S.enemies[i]
            if not o.dead and o ~= e and not o.hidden then
                local dx, dy = o.x - e.x, o.y - e.y
                if dx * dx + dy * dy < (R + o.r) * (R + o.r) then
                    Game.Damage(o, dmg, "nova")
                end
            end
        end
        if res("wild") then
            -- 共鸣·燎原：击破处留下余烬火场
            S.fields[#S.fields + 1] = { x = e.x, y = e.y, r = 70, t = 0, life = 1.5, dps = max(1, lv("burn")) }
        end
    end
end

dropMotes = function(x, y, n)
    local total = n * S.stats.moteMul
    local count = floor(total)
    if S.rng() < total - count then count = count + 1 end
    for i = 1, count do
        local a = math.random() * pi * 2
        local sp = 60 + math.random() * 90
        S.motes[#S.motes + 1] = { x = x, y = y, vx = cos(a) * sp, vy = sin(a) * sp, t = 0, got = false, ph = math.random() * 6 }
    end
end

--- 共鸣·萤潮：以灯笼为中心的震波
local function tideWave()
    local R = 230
    S.rings[#S.rings + 1] = { x = S.cx, y = S.cy, r0 = 40, r1 = R, t = 0, life = 0.55, c = { 200, 255, 140 }, fill = true }
    addText(S.cx, S.cy - 110, "萤潮！", { 200, 255, 140 }, 30, 1.0)
    Sfx.Play("zap", 0.5, 0.8)
    for i = 1, #S.enemies do
        local o = S.enemies[i]
        if not o.dead and not o.hidden then
            local dx, dy = o.x - S.cx, o.y - S.cy
            local d = max(1, sqrt(dx * dx + dy * dy))
            if d < R + o.r then
                o.kx, o.ky = o.kx + dx / d * 300, o.ky + dy / d * 300
                Game.Damage(o, 1, "tide")
            end
        end
    end
end

local function gainMote(m)
    m.dead = true
    S.xp = S.xp + 1
    S.motesGot = S.motesGot + 1
    if res("tide") then
        S.tideN = S.tideN + 1
        if S.tideN >= 25 then
            S.tideN = 0
            tideWave()
        end
    end
    Sfx.Play("mote", 0.35, 1 + min(0.6, S.xp * 0.03))
    local need = 4 + S.level * 3
    if S.xp >= need then
        S.xp = S.xp - need
        S.level = S.level + 1
        S.pending = S.pending + 1
    end
end

function Game.XpNeed() return 4 + S.level * 3 end

local function hurtLantern(dmg)
    local L = S.lantern
    L.hp = L.hp - dmg
    L.hitT = 0.6
    shake(16)
    Sfx.Play("hurt", 0.9)
    burst(S.cx, S.cy, { 255, 120, 80 }, 18, 260, 5)
    addText(S.cx, S.cy - 90, "-" .. dmg, { 255, 110, 90 }, 40, 1.0)
    S.hitsTaken = S.hitsTaken + 1
    if L.hp <= 0 then
        L.hp = 0
        if not S.revived and Save.data.crystals >= Game.REVIVE_COST then
            -- 第一次灯灭：可以花萤晶续灯（以后也是激励视频的位置）
            S.state = "revive"
            S.reviveT = 7
            S.rope.pts = {}
            S.rope.len = 0
            S.head.active = false
        else
            Game.Finish(false)
        end
    end
end

Game.REVIVE_COST = 30

function Game.Revive()
    if S.state ~= "revive" then return end
    local d = Save.data
    if d.crystals < Game.REVIVE_COST then
        Game.Finish(false)
        return
    end
    d.crystals = d.crystals - Game.REVIVE_COST
    d.stats.revives = d.stats.revives + 1
    Save.Flush()
    S.revived = true
    S.state = "run"
    S.lantern.hp = math.min(S.lantern.maxHp, 2)
    S.lantern.hitT = 0
    -- 灯火重燃：震开并灼伤所有暗影
    S.rings[#S.rings + 1] = { x = S.cx, y = S.cy, r0 = 40, r1 = 520, t = 0, life = 0.7, c = { 255, 220, 150 }, fill = true }
    for i = 1, #S.enemies do
        local e = S.enemies[i]
        if not e.dead then
            local dx, dy = e.x - S.cx, e.y - S.cy
            local dist = max(1, sqrt(dx * dx + dy * dy))
            local k = e.type == "boss" and 300 or 700
            e.kx, e.ky = dx / dist * k, dy / dist * k
            e.dashT, e.charging = 0, 0
            if e.type ~= "boss" then Game.Damage(e, 2, "pulse") end
        end
    end
    addText(S.cx, S.cy - 120, "灯火重燃！", { 255, 230, 160 }, 44, 1.6)
    Sfx.Play("level", 0.9, 0.8)
    shake(12)
end

--- 窗口焦点变化：失焦时冻结续灯倒计时
function Game.SetFocus(focus)
    if not S then return end
    S.reviveFrozen = not focus
end

function Game.DeclineRevive()
    if S.state ~= "revive" then return end
    Game.Finish(false)
end

-- ---------------------------------------------------------------------------
-- 封印
-- ---------------------------------------------------------------------------
local COMBO_NAME = { [2] = "双封", [3] = "三连封", [4] = "四连封", [5] = "五连封" }

--- poly: {{x,y},...}；scale: 伤害系数（回响用）
function Game.Seal(poly, scale, isEcho)
    local n = #poly
    if n < 3 then return false end
    -- 面积、周长、质心
    local area2, perim, cxs, cys = 0, 0, 0, 0
    local j = n
    for i = 1, n do
        local a, b = poly[j], poly[i]
        local cr = a.x * b.y - b.x * a.y
        area2 = area2 + cr
        cxs = cxs + (a.x + b.x) * cr
        cys = cys + (a.y + b.y) * cr
        local dx, dy = b.x - a.x, b.y - a.y
        perim = perim + sqrt(dx * dx + dy * dy)
        j = i
    end
    local area = abs(area2) * 0.5
    if area < 700 then
        if not isEcho then
            local cx = (poly[1].x + poly[max(1, floor(n * 0.5))].x) * 0.5
            local cy = (poly[1].y + poly[max(1, floor(n * 0.5))].y) * 0.5
            burst(cx, cy, { 210, 225, 255 }, 4, 90, 2.5)
        end
        return false
    end
    local gx, gy = cxs / (3 * area2), cys / (3 * area2)
    local eqR = sqrt(area / pi)
    local roundness = 4 * pi * area / (perim * perim)
    local st = S.stats
    local tight = G.clamp((175 - eqR) / 150, 0, 1)
    local mult = 1 + tight * (st.maxMult - 1)
    local isRound = roundness >= 0.8
    if isRound then
        mult = mult * st.roundBonus
        if res("moon") then mult = mult * 1.2 end   -- 共鸣·满月
    end
    local isCrit = (not isEcho) and st.crit > 0 and math.random() < st.crit
    if isCrit then mult = mult * 2 end
    local dmg = st.power * mult * (scale or 1)

    local hits, kills, survivors = {}, 0, {}
    local enemies = S.enemies
    local count = #enemies
    for i = 1, count do
        local e = enemies[i]
        if not e.dead and not e.hidden and pointInPoly(e.x, e.y, poly) then
            hits[#hits + 1] = e
        end
    end
    for _, e in ipairs(hits) do
        if e.armor and tight < 0.5 and not (isRound and res("moon")) then
            addText(e.x, e.y - e.r - 16, "圈太大！", { 170, 210, 255 }, 24)
            e.flash = 0.1
            Sfx.Play("clink", 0.6)
            survivors[#survivors + 1] = e
        else
            if e.armor then
                e.armor = false
                burst(e.x, e.y, { 170, 210, 255 }, 10, 220, 4)
            end
            local dead = Game.Damage(e, dmg, "seal")
            if dead then
                kills = kills + 1
            else
                survivors[#survivors + 1] = e
                addText(e.x, e.y - e.r - 14, string.format("%.1f", dmg), { 255, 230, 150 }, 22, 0.7)
                local dx, dy = e.x - S.cx, e.y - S.cy
                local d = max(1, sqrt(dx * dx + dy * dy))
                if e.type == "boss" then
                    e.kx, e.ky = e.kx + dx / d * 160, e.ky + dy / d * 160
                    e.charging, e.dashT = 0, 0
                else
                    -- 普通暗影被封印冲击轻度震退
                    e.kx, e.ky = e.kx + dx / d * 210, e.ky + dy / d * 210
                end
            end
        end
    end

    -- 圈内萤火直接收下
    for i = 1, #S.motes do
        local m = S.motes[i]
        if not m.dead and pointInPoly(m.x, m.y, poly) then m.got = true end
    end

    -- 破阵模式：将灵阵光柱圈入闭合光绳即可引爆净光破暗
    if not isEcho and S.mode == "beacon" and S.beacons then
        for i = 1, #S.beacons do
            local b = S.beacons[i]
            if not b.dead and pointInPoly(b.x, b.y, poly) then
                b.dead = true
                local R = 250
                S.rings[#S.rings + 1] = { x = b.x, y = b.y, r0 = 26, r1 = R, t = 0, life = 0.52, c = { 130, 235, 255 }, fill = true }
                burst(b.x, b.y, { 160, 240, 255 }, 24, 340, 5)
                S.score = S.score + 150
                addText(b.x, b.y - 34, "灵阵破暗！+150", { 165, 245, 255 }, 32, 1.2)
                Sfx.Play("sealBig", 0.9, 1.15)
                shake(10)
                dropMotes(b.x, b.y, 5)
                for j = 1, #enemies do
                    local o = enemies[j]
                    if not o.dead and not o.hidden then
                        local dx, dy = o.x - b.x, o.y - b.y
                        local d2 = dx * dx + dy * dy
                        if d2 < (R + o.r) * (R + o.r) then
                            local d = max(1, sqrt(d2))
                            o.kx, o.ky = o.kx + dx / d * 360, o.ky + dy / d * 360
                            if Game.Damage(o, 3, "beacon") then kills = kills + 1 end
                        end
                    end
                end
            end
        end
    end

    -- 护灯震荡：一笔绕灯成圈且命中暗影时触发金光震退（6 秒冷却）
    if not isEcho and #hits > 0 and pointInPoly(S.cx, S.cy, poly) and (S.lanternGuardT or 0) <= 0 then
        S.lanternGuardT = 6.0
        local R = 175
        S.rings[#S.rings + 1] = { x = S.cx, y = S.cy, r0 = 42, r1 = R, t = 0, life = 0.45, c = { 255, 226, 130 }, fill = true }
        addText(S.cx, S.cy - 96, "护灯震荡！", { 255, 226, 130 }, 28, 1.0)
        for j = 1, #enemies do
            local o = enemies[j]
            if not o.dead and not o.hidden then
                local dx, dy = o.x - S.cx, o.y - S.cy
                local d = max(1, sqrt(dx * dx + dy * dy))
                if d < R + o.r then
                    o.kx, o.ky = o.kx + dx / d * 380, o.ky + dy / d * 380
                    Game.Damage(o, 1, "guard")
                end
            end
        end
    end

    -- 视觉
    S.seals[#S.seals + 1] = { poly = poly, gx = gx, gy = gy, t = 0, life = isEcho and 0.3 or 0.45, hit = #hits > 0, echo = isEcho }
    if #hits > 0 then
        local label = string.format("×%.1f", mult)
        if isCrit then label = "灵闪 " .. label end
        if isRound then label = label .. " 圆满" end
        local col = isCrit and { 255, 240, 120 } or (tight > 0.6 and { 255, 200, 110 } or { 220, 230, 255 })
        addText(gx, gy - 6, label, col, 24 + tight * 12, 0.9)
        if isRound and not isEcho then S.rounds = S.rounds + 1 end
        Sfx.Play(kills >= 3 and "sealBig" or "seal", 0.8, 0.9 + tight * 0.35)
        shake(3 + kills * 2)
        if not isEcho then S.seals_n = S.seals_n + 1 end
    elseif not isEcho then
        Sfx.Play("empty", 0.35)
    end
    if kills >= 2 then
        local bonus = 10 * kills * kills
        S.score = S.score + bonus
        S.bestCombo = max(S.bestCombo, kills)
        addText(gx, gy - 46, (COMBO_NAME[kills] or (kills .. " 连封")) .. "！+" .. bonus, { 255, 220, 120 }, 34, 1.2)
        dropMotes(gx, gy, kills - 1)
    elseif kills == 1 then
        S.bestCombo = max(S.bestCombo, 1)
    end

    if #hits > 0 then
        -- 雷链
        local cl = lv("chain")
        if cl > 0 then
            local cdmg = 0.5 + 0.5 * cl
            for _, e in ipairs(hits) do
                local from = e
                local jumps = ((cl >= 3) and 2 or 1) + (res("volt") and 1 or 0)   -- 共鸣·迅雷
                local used = {}
                for _ = 1, jumps do
                    local best, bd = nil, 340 * 340
                    for i = 1, #enemies do
                        local o = enemies[i]
                        if not o.dead and not o.hidden and not used[o] and o ~= from and not pointInPoly(o.x, o.y, poly) then
                            local dx, dy = o.x - from.x, o.y - from.y
                            local d2 = dx * dx + dy * dy
                            if d2 < bd then best, bd = o, d2 end
                        end
                    end
                    if not best then break end
                    used[best] = true
                    S.bolts[#S.bolts + 1] = { x1 = from.x, y1 = from.y, x2 = best.x, y2 = best.y, t = 0, life = 0.25, seed = math.random() * 100 }
                    local bd2 = cdmg
                    if res("storm") then
                        -- 共鸣·冰雷：对已减速目标伤害 ×1.5，并使其减速
                        if best.slowT > 0 then bd2 = cdmg * 1.5 end
                        best.slowT = max(best.slowT, 2)
                    end
                    Game.Damage(best, bd2, "chain")
                    Sfx.Play("zap", 0.4)
                    from = best
                end
            end
        end
        -- 霜缚
        local fl = lv("frost")
        if fl > 0 then
            local dur = ({ 2, 3.5, 5 })[fl]
            for _, e in ipairs(survivors) do
                if not e.dead then e.slowT = max(e.slowT, dur) end
            end
        end
    end
    if not isEcho then
        -- 余烬
        local bl = lv("burn")
        if bl > 0 and #hits > 0 then
            S.fields[#S.fields + 1] = { x = gx, y = gy, r = G.clamp(eqR, 45, 190), t = 0, life = 2.5, dps = bl }
        end
        -- 回响
        local el = lv("echo")
        if el > 0 and #hits > 0 then
            S.echoes[#S.echoes + 1] = { poly = poly, t = 0.6, scale = ({ 0.4, 0.7, 1.0 })[el] }
        end
    end

    if #hits > 0 and S.tutorial and not S.firstSeal then
        S.firstSeal = true
        Game.Hint("漂亮！圈越小、越圆，伤害越高", 6)
    end
    return true
end

local function clearRope()
    S.rope.pts = {}
    S.rope.len = 0
end

local function cutRope(e)
    if S.toughT <= 0 and S.stats.toughCd > 0 then
        S.toughT = S.stats.toughCd
        addText(e.x, e.y - 30, "韧绳抵挡！", { 230, 200, 150 }, 24)
        e.dizzy = 1.6
        Sfx.Play("clink", 0.7)
        return
    end
    clearRope()
    S.head.stun = 0.45
    e.dizzy = 1.4
    addText(S.head.x, S.head.y - 40, "光绳被剪断！", { 255, 110, 110 }, 28, 1.0)
    burst(e.x, e.y, { 255, 90, 90 }, 10, 240, 4)
    Sfx.Play("cut", 0.8)
    shake(7)
end

-- ---------------------------------------------------------------------------
-- 光绳更新
-- ---------------------------------------------------------------------------
local function updateRope(dt, ptr)
    local head = S.head
    local rope = S.rope
    if head.stun > 0 then
        head.stun = head.stun - dt
        head.active = false
        return
    end
    if not ptr.down then
        if head.active then
            head.active = false
            clearRope()
        end
        return
    end
    if not head.active then
        -- 新按下：光点跳到手指处，开始一条新绳
        head.active = true
        head.x, head.y = ptr.x, ptr.y
        clearRope()
        rope.pts[1] = { x = head.x, y = head.y }
        return
    end
    local dx, dy = ptr.x - head.x, ptr.y - head.y
    local d = sqrt(dx * dx + dy * dy)
    local step = S.stats.speed * dt
    if d > step then
        head.x = head.x + dx / d * step
        head.y = head.y + dy / d * step
    else
        head.x, head.y = ptr.x, ptr.y
    end
    local pts = rope.pts
    local n = #pts
    if n == 0 then
        pts[1] = { x = head.x, y = head.y }
        return
    end
    local last = pts[n]
    local mx, my = head.x - last.x, head.y - last.y
    local md = sqrt(mx * mx + my * my)
    if md < 7 then return end
    -- 新线段与旧线段相交 → 闭合成圈
    local nx, ny = head.x, head.y
    for i = n - 2, 1, -1 do
        local a, b = pts[i], pts[i + 1]
        local ix, iy = segIntersect(last.x, last.y, nx, ny, a.x, a.y, b.x, b.y)
        if ix then
            local poly = { { x = ix, y = iy } }
            for k = i + 1, n do poly[#poly + 1] = pts[k] end
            if Game.Seal(poly, 1, false) then
                clearRope()
                S.rope.pts[1] = { x = nx, y = ny }
                return
            end
            break
        end
    end
    pts[n + 1] = { x = nx, y = ny }
    rope.len = rope.len + md
    if #S.parts < 200 and math.random() < 0.32 then
        local lc = S.lantern.def.color
        S.parts[#S.parts + 1] = { x = nx, y = ny, vx = (math.random() - 0.5) * 40, vy = (math.random() - 0.5) * 40 - 16, t = 0, life = 0.28, c = lc, r = 2.4 }
    end
    -- 超出长度则从尾部收短
    local maxLen = S.stats.ropeLen
    while rope.len > maxLen and #pts > 2 do
        local a, b = pts[1], pts[2]
        local sx, sy = b.x - a.x, b.y - a.y
        local sl = sqrt(sx * sx + sy * sy)
        local over = rope.len - maxLen
        if sl <= over then
            table.remove(pts, 1)
            rope.len = rope.len - sl
        else
            a.x = a.x + sx / sl * over
            a.y = a.y + sy / sl * over
            rope.len = rope.len - over
            break
        end
    end
end

--- 到光绳的最近距离
local function ropeDist(x, y)
    local pts = S.rope.pts
    local best, bx, by = 1e9, x, y
    for i = 1, #pts - 1 do
        local d, qx, qy = distToSeg(x, y, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y)
        if d < best then best, bx, by = d, qx, qy end
    end
    return best, bx, by
end

-- ---------------------------------------------------------------------------
-- 暗影更新
-- ---------------------------------------------------------------------------
local function updateEnemy(e, dt)
    e.t = e.t + dt
    e.born = min(1, e.born + dt * 2)
    if e.flash > 0 then e.flash = e.flash - dt end
    local speed = e.speed
    if e.slowT > 0 then
        e.slowT = e.slowT - dt
        speed = speed * 0.5
    end
    local tx, ty = S.cx, S.cy
    local dx, dy = tx - e.x, ty - e.y
    local dist = max(1, sqrt(dx * dx + dy * dy))
    local ux, uy = dx / dist, dy / dist
    local vx, vy = ux * speed, uy * speed
    local etype = e.type

    if etype == "dart" then
        local wob = sin(e.t * 5) * 0.75
        vx, vy = (ux - uy * wob) * speed, (uy + ux * wob) * speed
    elseif etype == "cutter" then
        if e.dizzy > 0 then
            e.dizzy = e.dizzy - dt
            vx, vy = 0, 0
        elseif #S.rope.pts >= 2 then
            local d, qx, qy = ropeDist(e.x, e.y)
            if d < e.r + 3 then
                cutRope(e)
                vx, vy = 0, 0
            else
                local cxd, cyd = qx - e.x, qy - e.y
                vx, vy = cxd / d * speed, cyd / d * speed
            end
        else
            vx, vy = vx * 0.45, vy * 0.45
        end
    elseif etype == "phantom" then
        e.phase = (e.phase + dt) % 3.8
        e.hidden = e.phase > 2.3
    elseif etype == "healer" then
        -- 愈影：每 3 秒为 150 范围内受伤的暗影回复 1 点生命
        e.healT = (e.healT or 3) - dt
        if e.healT <= 0 then
            e.healT = 3
            for i = 1, #S.enemies do
                local o = S.enemies[i]
                if o ~= e and not o.dead and o.hp < o.maxHp then
                    local hx, hy = o.x - e.x, o.y - e.y
                    if hx * hx + hy * hy < 150 * 150 then
                        o.hp = min(o.maxHp, o.hp + 1)
                        addText(o.x, o.y - o.r - 12, "+1", { 120, 255, 170 }, 20, 0.6)
                    end
                end
            end
            S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = e.r, r1 = 150, t = 0, life = 0.5, c = { 120, 255, 170 } }
        end
    elseif etype == "leech" then
        -- 噬萤影：吞掉身边未被拾取的萤火，体型与速度随之增长
        local reach = e.r + 10
        for _, m in ipairs(S.motes) do
            if not m.dead and not m.got then
                local mx, my = m.x - e.x, m.y - e.y
                if mx * mx + my * my < reach * reach then
                    m.dead = true
                    e.eaten = (e.eaten or 0) + 1
                    e.r = min(e.def.r * 1.8, e.r + 1.5)
                    e.speed = min(e.def.speed * 1.6, e.speed * 1.04)
                end
            end
        end
    elseif etype == "blink" then
        -- 闪影：每 2.6 秒向灯笼闪现，闪现前 0.6 秒亮起预兆
        e.blinkT = (e.blinkT or 2.6) - dt
        e.blinkWarn = e.blinkT < 0.6
        if e.blinkT <= 0 then
            e.blinkT = 2.6
            local jump = min(130, dist - 120)
            if jump > 0 then
                burst(e.x, e.y, e.def.color, 6, 140, 3)
                e.x, e.y = e.x + ux * jump, e.y + uy * jump
                S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = 6, r1 = e.r + 26, t = 0, life = 0.3, c = e.def.color }
            end
        end
    elseif etype == "boss" then
        -- 二阶段：血量过半进入暴怒，召唤与冲撞更频繁
        if not e.enraged and e.hp <= e.maxHp * 0.5 then
            e.enraged = true
            e.summonT = min(e.summonT, 1.5)
            e.chargeT = min(e.chargeT, 3)
            S.banner = { str = "夜魇 · 狂", t = 0 }
            Game.Hint("夜魇暴怒：召唤更多随从，冲撞更频繁", 4)
            S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = e.r, r1 = e.r + 160, t = 0, life = 0.7, c = { 255, 60, 90 }, fill = true }
            Sfx.Play("wave", 0.9, 0.5)
            shake(16)
        end
        e.summonT = e.summonT - dt
        if e.summonT <= 0 then
            e.summonT = e.enraged and 5 or 7
            for i = 1, (e.enraged and 4 or 3) do
                local a = S.rng() * pi * 2
                local m = Game.SpawnEnemy(S.rng() < 0.3 and "dart" or "wisp", e.x + cos(a) * 90, e.y + sin(a) * 90)
                m.born = 0
            end
            S.rings[#S.rings + 1] = { x = e.x, y = e.y, r0 = e.r, r1 = e.r + 80, t = 0, life = 0.5, c = { 255, 80, 140 } }
        end
        if e.dashT > 0 then
            e.dashT = e.dashT - dt
            vx, vy = ux * 260, uy * 260
        elseif e.charging > 0 then
            e.charging = e.charging - dt
            vx, vy = 0, 0
            if e.charging <= 0 then
                e.dashT = 0.75
                Sfx.Play("boom", 0.5, 1.4)
            end
        else
            e.chargeT = e.chargeT - dt
            if e.chargeT <= 0 then
                e.chargeT = e.enraged and 6 or 9
                e.charging = e.enraged and 1.0 or 1.3
            end
        end
    end

    -- 击退
    if e.kx ~= 0 or e.ky ~= 0 then
        vx, vy = vx + e.kx, vy + e.ky
        local decay = max(0, 1 - dt * 5)
        e.kx, e.ky = e.kx * decay, e.ky * decay
        if abs(e.kx) < 2 and abs(e.ky) < 2 then e.kx, e.ky = 0, 0 end
    end
    e.x, e.y = e.x + vx * dt, e.y + vy * dt
    e.vx, e.vy = vx, vy

    -- 灼绳
    local sl = lv("sear")
    if sl > 0 and not e.hidden and #S.rope.pts >= 2 then
        local d = ropeDist(e.x, e.y)
        if d < e.r + 5 then
            if res("arc") then e.slowT = max(e.slowT, 0.5) end   -- 共鸣·长虹
            e.searAcc = e.searAcc + dt * sl * (res("arc") and 2 or 1)
            if e.searAcc >= 0.5 then
                e.searAcc = e.searAcc - 0.5
                burst(e.x, e.y, { 255, 160, 110 }, 3, 120, 3)
                if Game.Damage(e, 0.5, "sear") then return end
            end
        end
    end

    -- 首领不进入顶部 HUD 区（被击退时也夹住）
    if etype == "boss" then
        local minY = 245 + (G.safeTop or 0)
        if e.y < minY then
            e.y = minY
            if e.ky < 0 then e.ky = 0 end
        end
    end

    -- 撞上灯笼
    local ddx, ddy = S.cx - e.x, S.cy - e.y
    local hitR = 44 + e.r * 0.6
    if ddx * ddx + ddy * ddy < hitR * hitR then
        if etype == "boss" then
            hurtLantern(2)
            local d = max(1, sqrt(ddx * ddx + ddy * ddy))
            e.kx, e.ky = -ddx / d * 620, -ddy / d * 620
            e.dashT, e.charging = 0, 0
        else
            e.dead = true
            burst(e.x, e.y, e.def.color, 10, 180, 4)
            hurtLantern(e.def.dmg)
        end
    end
end

-- ---------------------------------------------------------------------------
-- 主更新
-- ---------------------------------------------------------------------------
local function sweep(list)
    local j = 1
    local n = #list
    for i = 1, n do
        local v = list[i]
        if not v.dead then
            if i ~= j then
                list[j] = v
                list[i] = nil
            end
            j = j + 1
        else
            list[i] = nil
        end
    end
end

local function updateFx(dt)
    for _, p in ipairs(S.parts) do
        p.t = p.t + dt
        p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
        p.vx, p.vy = p.vx * (1 - dt * 3), p.vy * (1 - dt * 3)
        if p.t >= p.life then p.dead = true end
    end
    sweep(S.parts)
    for _, t in ipairs(S.texts) do
        t.t = t.t + dt
        t.y = t.y - 42 * dt
        if t.t >= t.life then t.dead = true end
    end
    sweep(S.texts)
    for _, name in ipairs({ "seals", "bolts", "rings" }) do
        local list = S[name]
        for _, f in ipairs(list) do
            f.t = f.t + dt
            if f.t >= f.life then f.dead = true end
        end
        sweep(list)
    end
    if S.shake > 0 then S.shake = max(0, S.shake - dt * 40) end
    if S.hintT > 0 then
        S.hintT = S.hintT - dt
        if S.hintT <= 0 then S.hint = nil end
    end
    if S.banner then
        S.banner.t = S.banner.t + dt
        if S.banner.t > 2.4 then S.banner = nil end
    end
    if S.lantern.hitT > 0 then S.lantern.hitT = S.lantern.hitT - dt end
end

function Game.Update(rawDt, ptr)
    if not S then return end
    if S.state == "over" then
        S.overT = S.overT + rawDt
        updateFx(rawDt)
        return
    end
    if S.state == "revive" then
        -- 窗口失去焦点期间冻结续灯倒计时，回到游戏后继续计时
        if not S.reviveFrozen then S.reviveT = S.reviveT - rawDt end
        updateFx(rawDt)
        if S.reviveT <= 0 then Game.Finish(false) end
        return
    end
    if S.state == "levelup" then
        S.choiceT = (S.choiceT or 0) + rawDt
        updateFx(rawDt)
        -- AI 代守时自动选卡（给玩家 0.8 秒看清选项）
        if S.ai and S.choiceT > 0.8 and S.choices then Game.PickUpgrade(Game.AIChoose(S.choices)) end
        return
    end
    if S.state ~= "run" then return end
    local dt = min(rawDt, 0.05)
    if S.slowmo > 0 then
        S.slowmo = S.slowmo - rawDt
        dt = dt * 0.35
    end
    S.time = S.time + dt
    if S.mode == "walk" then
        -- 行灯：灯笼沿 8 字缓缓游走，暗影会跟着改道
        local k = min(1, S.time / 6)
        S.cx = G.W * 0.5 + sin(S.time * 0.21) * G.W * 0.27 * k
        S.cy = G.H * 0.5 + sin(S.time * 0.37 + 0.8) * G.H * 0.17 * k
    end

    updateRope(dt, ptr)
    if S.toughT > 0 then S.toughT = S.toughT - dt end
    if (S.lanternGuardT or 0) > 0 then S.lanternGuardT = S.lanternGuardT - dt end

    -- 破阵模式：周期生成灵阵光柱
    if S.mode == "beacon" and S.beacons then
        for _, b in ipairs(S.beacons) do
            b.t = b.t + dt
            if b.t >= b.life then b.dead = true end
        end
        sweep(S.beacons)
        S.beaconCd = S.beaconCd - dt
        if S.beaconCd <= 0 and #S.beacons < 2 then
            S.beaconCd = 5.5
            local a = S.rng() * pi * 2
            local dist = rnd(155, 255)
            local bx = G.clamp(S.cx + cos(a) * dist, 95, G.W - 95)
            local by = G.clamp(S.cy + sin(a) * dist, 220 + G.safeTop, G.H - 180 - G.safeBottom)
            S.beacons[#S.beacons + 1] = { x = bx, y = by, t = 0, life = 15, dead = false }
        end
    end

    -- 波次
    if S.interT > 0 then
        S.interT = S.interT - dt
        if S.interT <= 0 then startWave(S.wave + 1) end
    else
        S.waveT = S.waveT + dt
        local q = S.queue
        while #q > 0 and q[1].t <= S.waveT do
            Game.SpawnEnemy(q[1].type)
            table.remove(q, 1)
        end
    end

    -- 暗影（更新中可能产生新暗影，按当前数量遍历）
    local enemies = S.enemies
    local count = #enemies
    for i = 1, count do
        local e = enemies[i]
        if not e.dead then updateEnemy(e, dt) end
        if S.state ~= "run" then
            sweep(enemies)
            return
        end
    end
    sweep(enemies)

    -- 双生复苏
    for _, rec in ipairs(S.revives) do
        if not rec.dead then
            rec.t = rec.t - dt
            if rec.mate.dead then
                rec.dead = true
            elseif rec.t <= 0 then
                rec.dead = true
                local m = rec.mate
                local n = Game.SpawnEnemy("twin", m.x + 40, m.y, true)
                n.born = 0.4
                n.mate, m.mate = m, n
                S.rings[#S.rings + 1] = { x = n.x, y = n.y, r0 = 8, r1 = 60, t = 0, life = 0.4, c = { 255, 200, 120 } }
                addText(n.x, n.y - 36, "双生复苏！", { 255, 200, 120 }, 24, 0.9)
            end
        end
    end
    sweep(S.revives)

    -- 余烬区域
    for _, f in ipairs(S.fields) do
        f.t = f.t + dt
        f.acc = (f.acc or 0) + dt
        if f.acc >= 0.5 then
            f.acc = f.acc - 0.5
            for i = 1, #enemies do
                local e = enemies[i]
                if not e.dead and not e.hidden then
                    local dx, dy = e.x - f.x, e.y - f.y
                    if dx * dx + dy * dy < f.r * f.r then Game.Damage(e, f.dps * 0.5, "burn") end
                end
            end
        end
        if f.t >= f.life then f.dead = true end
    end
    sweep(S.fields)

    -- 回响
    for _, ec in ipairs(S.echoes) do
        ec.t = ec.t - dt
        if ec.t <= 0 then
            ec.dead = true
            Game.Seal(ec.poly, ec.scale, true)
        end
    end
    sweep(S.echoes)

    -- 守护脉冲
    local pcd = S.stats.pulseCd
    if pcd > 0 then
        S.lantern.pulseT = S.lantern.pulseT + dt
        if S.lantern.pulseT >= pcd then
            S.lantern.pulseT = 0
            local R = 250
            S.rings[#S.rings + 1] = { x = S.cx, y = S.cy, r0 = 40, r1 = R, t = 0, life = 0.5, c = { 255, 220, 150 } }
            Sfx.Play("zap", 0.4, 0.6)
            for i = 1, #enemies do
                local e = enemies[i]
                if not e.dead then
                    local dx, dy = e.x - S.cx, e.y - S.cy
                    local d = sqrt(dx * dx + dy * dy)
                    if d < R + e.r then
                        d = max(1, d)
                        local k = e.type == "boss" and 150 or 420
                        e.kx, e.ky = dx / d * k, dy / d * k
                        if not e.hidden then Game.Damage(e, res("bastion") and 2 or 1, "pulse") end
                    end
                end
            end
        end
    end
    sweep(enemies)

    -- 萤火
    local head = S.head
    local mag2 = S.stats.magnet * S.stats.magnet
    for _, m in ipairs(S.motes) do
        m.t = m.t + dt
        if m.got then
            local tx, ty = S.cx, S.cy
            if head.active then tx, ty = head.x, head.y end
            local dx, dy = tx - m.x, ty - m.y
            local d = max(1, sqrt(dx * dx + dy * dy))
            local sp = 900
            if d < sp * dt + 14 then
                gainMote(m)
            else
                m.x, m.y = m.x + dx / d * sp * dt, m.y + dy / d * sp * dt
            end
        else
            m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
            m.vx, m.vy = m.vx * (1 - dt * 2.5), m.vy * (1 - dt * 2.5)
            if head.active then
                local dx, dy = head.x - m.x, head.y - m.y
                if dx * dx + dy * dy < mag2 then m.got = true end
            end
            -- 放久了会自己慢慢飘回灯笼
            if m.t > 3.5 then
                local dx, dy = S.cx - m.x, S.cy - m.y
                local d = max(1, sqrt(dx * dx + dy * dy))
                m.x, m.y = m.x + dx / d * 110 * dt, m.y + dy / d * 110 * dt
                if d < 50 then m.got = true end
            end
        end
    end
    sweep(S.motes)

    updateFx(dt)

    -- 波次结束判定
    if S.interT <= 0 and S.wave > 0 and #S.queue == 0 and #enemies == 0 and #S.revives == 0 then
        local w = S.wave
        S.score = S.score + 50 * w
        addText(S.cx, S.cy - 150, "第 " .. w .. " 波守住了！+" .. (50 * w), { 190, 255, 200 }, 30, 1.6)
        -- 回春与守夜小歇可在同一波叠加生效，均不超过灯火上限
        local ml = lv("mend")
        local healY = S.cy - 100
        if ml > 0 and w % (4 - ml) == 0 and S.lantern.hp < S.lantern.maxHp then
            S.lantern.hp = S.lantern.hp + 1
            addText(S.cx, healY, "回春 +1", { 150, 255, 170 }, 28, 1.4)
            healY = healY + 40
        end
        if S.mode == "campaign" and (w == 4 or w == 8) and S.lantern.hp < S.lantern.maxHp then
            S.lantern.hp = S.lantern.hp + 1
            addText(S.cx, healY, "守夜小歇 +1", { 255, 224, 150 }, 28, 1.4)
        end
        if S.tutorial and w >= 2 then
            S.tutorial = false
            Save.data.tutorialDone = true
            Save.Flush()
        end
        if S.mode == "campaign" and w >= #Data.CAMPAIGN_WAVES then
            Game.Finish(true)
            return
        end
        S.interT = 2.4
    end

    -- 升级选择（没有按住时才弹出，避免打断画圈）
    if S.pending > 0 and S.state == "run" then
        S.pendingT = (S.pendingT or 0) + dt
        if not S.head.active or S.pendingT > 2.5 then
            S.pendingT = 0
            Game.OpenLevelUp()
        end
    end
end

-- ---------------------------------------------------------------------------
-- 祝福选择
-- ---------------------------------------------------------------------------
function Game.OpenLevelUp()
    local pool = {}
    for _, u in ipairs(Data.UPGRADES) do
        local l = lv(u.id)
        if l < Data.UPGRADE_MAX and not (u.id == "wick" and S.lantern.maxHp >= 9) then
            pool[#pool + 1] = u
        end
    end
    if #pool == 0 then
        S.pending = 0
        S.score = S.score + 200
        return
    end
    local choices = {}
    local n = min(S.stats.choices, #pool)
    for i = 1, n do
        local idx = rndInt(1, #pool)
        choices[#choices + 1] = pool[idx]
        table.remove(pool, idx)
    end
    S.choices = choices
    S.state = "levelup"
    S.choiceT = 0
    G.minPressTime = G.t
    clearRope()
    S.head.active = false
    Sfx.Play("level", 0.8)
end

--- 返回选择 u 后会新激活的共鸣（没有则返回 nil）
function Game.WouldResonate(u)
    local need = Data.RESONANCE_LEVEL
    for _, r in ipairs(Data.RESONANCES) do
        if not res(r.id) then
            local a, b = r.need[1], r.need[2]
            if u.id == a or u.id == b then
                local other = (u.id == a) and b or a
                if lv(u.id) + 1 >= need and lv(other) >= need then return r end
            end
        end
    end
    return nil
end

local function checkResonance()
    local need = Data.RESONANCE_LEVEL
    for _, r in ipairs(Data.RESONANCES) do
        if not res(r.id) and lv(r.need[1]) >= need and lv(r.need[2]) >= need then
            S.res[r.id] = true
            addText(S.cx, S.cy - 170, "共鸣 · " .. r.name .. "！", r.color, 38, 1.6)
            Game.Hint("祝福共鸣「" .. r.name .. "」：" .. r.desc, 5)
            S.rings[#S.rings + 1] = { x = S.cx, y = S.cy, r0 = 50, r1 = 230, t = 0, life = 0.6, c = r.color }
            Sfx.Play("level", 0.9, 1.2)
        end
    end
end

function Game.PickUpgrade(u)
    S.up[u.id] = lv(u.id) + 1
    if u.id == "wick" then
        S.lantern.maxHp = S.lantern.maxHp + 1
        S.lantern.hp = min(S.lantern.maxHp, S.lantern.hp + 1)
    end
    checkResonance()
    recalc()
    S.pending = S.pending - 1
    S.choices = nil
    S.state = "run"
    Sfx.Play("pick", 0.8)
    addText(S.cx, S.cy - 120, u.name .. " Lv." .. S.up[u.id], u.color, 32, 1.3)
    if S.pending > 0 then Game.OpenLevelUp() end
end

function Game.SetPaused(p)
    if not S then return end
    if p and S.state == "run" then
        S.state = "paused"
        clearRope()
        S.head.active = false
    elseif not p and S.state == "paused" then
        S.state = "run"
    end
end

-- ---------------------------------------------------------------------------
-- 结算
-- ---------------------------------------------------------------------------
function Game.Finish(win)
    if S.state == "over" then return end
    S.state = "over"
    S.win = win
    S.overT = 0
    clearRope()
    S.head.active = false
    if win then
        S.score = S.score + S.lantern.hp * 300
        Sfx.Play("win", 0.9)
    else
        Sfx.Play("lose", 0.9)
    end
    local d = Save.data
    local mode = S.mode
    -- 萤晶：收集到的萤火 + 波次奖励；使用过 AI 代守的对局萤晶只得四成
    S.crystals = floor(S.motesGot * 0.3) + S.wave * 2 + (win and 30 or 0)
    if S.aiUsed then S.crystals = floor(S.crystals * Data.AI_REWARD) end
    d.crystals = d.crystals + S.crystals
    d.lifetime = d.lifetime + S.crystals
    d.runs = d.runs + 1
    local fair = not S.aiUsed      -- 亲手守完的对局才计入纪录、段位与排行榜
    if win and fair then d.wins = d.wins + 1 end
    if mode == "daily" then
        local today = os.date("%Y%m%d")
        if d.dailyDate ~= today then
            d.dailyDate = today
            d.best.daily = 0
            d.bestWave.daily = 0
        end
    end
    if fair and S.score > (d.best[mode] or 0) then
        d.best[mode] = S.score
        S.newBest = true
    end
    local reached = win and S.wave or max(0, S.wave - 1)
    if fair and reached > (d.bestWave[mode] or 0) then d.bestWave[mode] = reached end
    -- 本局评级：守夜看是否天亮与是否掉灯火，其余模式看守过的波数
    if mode == "campaign" then
        S.grade = (win and S.hitsTaken == 0) and "S" or (win and "A" or (reached >= 8 and "B" or "C"))
    else
        S.grade = reached >= 20 and "S" or (reached >= 12 and "A" or (reached >= 6 and "B" or "C"))
    end
    -- 守夜段位：按评级加段位分，每日一夜 ×1.5
    S.rankGain = 0
    if fair then
        S.rankGain = floor(Data.RANK_GAIN[S.grade] * (mode == "daily" and 1.5 or 1))
        S.rankBefore = d.rankPts or 0
        d.rankPts = S.rankBefore + S.rankGain
    end
    d.tutorialDone = true
    -- 守夜手记
    local stt = d.stats
    stt.kills = stt.kills + S.kills
    stt.rounds = stt.rounds + S.rounds
    stt.bossKills = stt.bossKills + S.bossKills
    if S.bestCombo > stt.bestCombo then stt.bestCombo = S.bestCombo end
    stt.elites = (stt.elites or 0) + S.elites
    stt.twinPairs = (stt.twinPairs or 0) + S.twinPairs
    local nres = 0
    for _ in pairs(S.res) do nres = nres + 1 end
    S.resCount = nres
    if nres > (stt.bestRes or 0) then stt.bestRes = nres end
    if mode == "daily" then stt.dailyRuns = stt.dailyRuns + 1 end
    if fair and win and mode == "campaign" and S.hitsTaken == 0 then stt.noHitWins = stt.noHitWins + 1 end
    S.newGoals, S.goalReward = Goals.Check()
    Save.Flush()
    if fair then
        if mode == "endless" then Save.SubmitScore("lr_endless_best", S.score) end
        if mode == "campaign" then Save.SubmitScore("lr_campaign_best", S.score) end
    end
    print(string.format("[Game] finish win=%s score=%d wave=%d kills=%d ai=%s", tostring(win), S.score, S.wave, S.kills, tostring(S.aiUsed == true)))
end

-- ---------------------------------------------------------------------------
-- 对局倍速与 AI 代守
-- ---------------------------------------------------------------------------
Game.speed = 1

--- 在 1 → 1.5 → 2 倍之间切换，返回新的倍速
function Game.CycleSpeed()
    local list = Data.SPEEDS
    local idx = 1
    for i, v in ipairs(list) do
        if v == Game.speed then idx = i end
    end
    Game.speed = list[idx % #list + 1]
    return Game.speed
end

function Game.SetAI(on)
    if not S then return end
    S.ai = on and true or false
    S.aiState = nil
    if S.ai then
        S.aiUsed = true
        Game.Hint("AI 代守中：萤晶只得四成，不计入纪录、段位与排行榜", 4)
    end
    clearRope()
    S.head.active = false
end

function Game.AIOn() return S ~= nil and S.ai == true end

-- AI 选卡偏好：先选能触发共鸣的，再按此顺序
local AI_PICK = { "power", "focus", "round", "chain", "wick", "rope", "crit", "echo", "frost", "burn", "nova", "pulse", "swift", "magnet", "greed", "mend", "tough", "sear" }

local function aiChoose(choices)
    for _, u in ipairs(choices) do
        if Game.WouldResonate(u) then return u end
    end
    for _, id in ipairs(AI_PICK) do
        for _, u in ipairs(choices) do
            if u.id == id then return u end
        end
    end
    return choices[1]
end
Game.AIChoose = aiChoose

--- AI 代守：返回本帧的虚拟指针 {x, y, down}。
--- 做法：挑一个最危险的目标（离灯笼近、身边扎堆、剪影优先），绕它画一个闭合小圈，圈完松手再挑下一个。
function Game.AIPointer(dt)
    local A = S.aiState
    if not A then
        A = { phase = "pick", t = 0, x = S.cx, y = S.cy }
        S.aiState = A
    end
    local W, H = G.W, G.H
    if A.phase == "lift" then
        A.t = A.t - dt
        if A.t <= 0 then A.phase = "pick" end
        return { x = A.x, y = A.y, down = false }
    end
    if A.phase == "pick" then
        local best, bestScore = nil, -1e18
        for _, e in ipairs(S.enemies) do
            if not e.dead and not e.hidden and e.born >= 0.5 then
                local dx, dy = e.x - S.cx, e.y - S.cy
                local score = -sqrt(dx * dx + dy * dy)
                for _, o in ipairs(S.enemies) do
                    if o ~= e and not o.dead and not o.hidden then
                        local ox, oy = o.x - e.x, o.y - e.y
                        if ox * ox + oy * oy < 100 * 100 then score = score + 70 end
                    end
                end
                if e.type == "cutter" then score = score + 160 end
                if e.type == "healer" then score = score + 90 end
                if e.elite then score = score + 40 end
                -- 只挑整圈都画得进屏幕的目标（贴边的圈会被压扁，闭合不了）
                local m = G.clamp(e.r * 1.3 + 34, 52, 125) + 20
                if e.x > m and e.x < W - m and e.y > m + G.safeTop and e.y < H - m - G.safeBottom and score > bestScore then
                    best, bestScore = e, score
                end
            end
        end
        local tx, ty, R
        if best then
            tx, ty = best.x, best.y
            R = best.armor and 52 or G.clamp(best.r * 1.3 + 34, 52, 125)
            if best.type == "twin" and best.mate and not best.mate.dead then
                -- 双生影：以两只的中点为圆心，一圈套住两只
                tx, ty = (best.x + best.mate.x) * 0.5, (best.y + best.mate.y) * 0.5
                local mx, my = best.x - best.mate.x, best.y - best.mate.y
                R = G.clamp(sqrt(mx * mx + my * my) * 0.5 + 40, 60, 130)
            end
        elseif S.mode == "beacon" and S.beacons and #S.beacons > 0 then
            tx, ty, R = S.beacons[1].x, S.beacons[1].y, 60
        else
            return { x = A.x, y = A.y, down = false }
        end
        if best then
            -- 提前量：圆心放在目标约 0.3 秒后的位置
            tx, ty = tx + (best.vx or 0) * 0.3, ty + (best.vy or 0) * 0.3
        end
        A.target, A.tx, A.ty, A.R = best, tx, ty, R
        A.ang = S.rng() * pi * 2
        A.swept = 0
        A.phase = "draw"
        A.x = G.clamp(tx + cos(A.ang) * R, 16, W - 16)
        A.y = G.clamp(ty + sin(A.ang) * R, 16, H - 16)
        return { x = A.x, y = A.y, down = true }
    end
    -- draw：圆心在选定时就固定（已按目标速度提前量修正），按约 1000 像素/秒画圈；
    -- 圆心若跟着目标走，整圈会变成螺旋线，首尾可能交叉不上
    local tg = A.target
    local w = min(14, 1000 / A.R)
    A.ang = A.ang + w * dt
    A.swept = A.swept + w * dt
    A.x = G.clamp(A.tx + cos(A.ang) * A.R, 16, W - 16)
    A.y = G.clamp(A.ty + sin(A.ang) * A.R, 16, H - 16)
    if A.swept > pi * 2 + 0.7 or (tg and tg.dead and A.swept > pi) then
        A.phase, A.t = "lift", 0.08
        return { x = A.x, y = A.y, down = false }
    end
    return { x = A.x, y = A.y, down = true }
end

function Game.RopeDist(x, y) return ropeDist(x, y) end

return Game
