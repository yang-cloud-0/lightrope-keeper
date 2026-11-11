-- 商店截图：搭好受控场景后冻结，再由外部截图。用法：先设 LR_SHOT，再 require "_shot"
-- seal / boss / levelup：画圈玩法；red / parry：墨斗；menu / themes：界面
local shot = LR_SHOT
local THEME = { seal = "ink", boss = "ice", levelup = "firefly", red = "ink", parry = "rain", menu = "ink", themes = "ink" }
LR_TEST = { autostart = (shot == "menu" or shot == "themes"), screen = shot, theme = THEME[shot] }
math.randomseed(20261111)

local Game = require "Game"
local Fight = require "Fight"
local G = require "Gfx"

local stage, t0, tsetup, n = 0, nil, 0, 0

local function frozenLog(why)
    print("[SHOT] frozen " .. why .. " t=" .. string.format("%.1f", G.t))
end

local function circlePoly(cx, cy, r, k)
    local poly = {}
    for i = 0, k - 1 do
        local a = i / k * math.pi * 2
        poly[#poly + 1] = { x = cx + math.cos(a) * r, y = cy + math.sin(a) * r * 0.96 }
    end
    return poly
end

local function put(etype, x, y, hp)
    local e = Game.SpawnEnemy(etype, x, y)
    e.born = 1
    if hp then e.hp = hp end
    return e
end

local function dress(S, score, wave, level, ups, hp, maxHp)
    S.interT = 999
    S.tutorial = false
    S.hint, S.hintT, S.banner = nil, 0, nil
    S.wave, S.score, S.level, S.xp = wave, score, level, 3
    S.up = ups
    S.lantern.maxHp, S.lantern.hp = maxHp, hp
    S.shake = 0
end

local UPS = { rope = 2, power = 1, chain = 2, burn = 1, echo = 1, frost = 1, pulse = 2, tough = 1 }

local function freezeGame(S)
    Game.Update = function() end
    S.shake, S.hint, S.hintT = 0, nil, 0
end

-- 墨斗机器人
function LR_FightInput(F)
    local held = {}
    local p, e = F.p, F.foe
    F.hint = false
    if F.phase == "pick" then return held end
    if e.state == "windup" and e.move then
        local left = e.windupDur - e.st
        if e.move.kind == "red" then
            if left < 0.14 then held.dge = true end
            return held
        elseif e.move.kind == "white" then
            if left < 0.1 then held.blk = true end
            if left > 0.3 and e.x - p.x <= 150 then held.atk = (math.floor(F.time * 12) % 2 == 0) end
            return held
        end
    end
    if e.state == "strike" and e.move and e.move.kind == "white" then held.blk = true return held end
    for _, d in ipairs(F.darts) do
        if not d.reflected and d.x - p.x < 90 and d.x > p.x then held.blk = true return held end
    end
    if e.x - p.x > 140 then held.right = true else held.atk = (math.floor(F.time * 12) % 2 == 0) end
    if p.en >= 100 then held.ult = true end
    return held
end

local function fightCondition(F)
    local e, p = F.foe, F.p
    if shot == "red" then
        return F.stage >= 3 and e.state == "windup" and e.move and e.move.kind == "red"
            and e.st / e.windupDur > 0.5 and p.hp >= 70 and F.phase == "fight"
    end
    if shot == "parry" then
        if F.stage < 2 or e.state ~= "stagger" then return false end
        for _, t in ipairs(F.texts) do
            if t.str == "弹反！" and t.t < 0.25 then return true end
        end
    end
    return false
end

function LR_PointerOverride()
    if not t0 then t0 = G.t end
    local now = G.t - t0
    if shot == "menu" or shot == "themes" then return 10, 10, false end

    if shot == "red" or shot == "parry" then
        if stage == 0 and now > 0.6 then
            stage = 1
            LR_Goto("fight")
        end
        local F = Fight.S
        if F then
            F.hint = false
            if F.phase == "pick" and F.choices then
                n = n + 1
                local y = G.H * 0.5 - 210 + 70
                if n > 30 and n < 40 then return G.W / 2, y, true end
                if n >= 40 then n = 0 end
                return G.W / 2, y, false
            end
            if stage == 1 and fightCondition(F) then
                stage = 2
                Fight.Update = function() end
                F.shake, F.stop = 0, 0
                frozenLog(shot)
            end
        end
        return 10, 10, false
    end

    -- 画圈玩法
    if stage == 0 and now > 0.6 then
        stage = 1
        LR_Goto("campaign")
        tsetup = G.t
    end
    local S = Game.S
    if stage == 1 and S and G.t - tsetup > 0.2 then
        stage = 2
        tsetup = G.t
        if shot == "seal" then
            dress(S, 3820, 5, 6, UPS, 5, 6)
            local a = { put("wisp", 178, 396), put("wisp", 240, 402), put("dart", 204, 458), put("splitter", 256, 452) }
            put("brute", 540, 840)
            put("dart", 486, 800)
            put("shell", 520, 906)
            put("cutter", 560, 420)
            put("bomber", 130, 880)
            put("wisp", 330, 1040)
            put("wisp", 600, 620)
            Game.Seal(circlePoly(214, 428, 88, 28), 1, false)
        elseif shot == "boss" then
            dress(S, 9210, 12, 11, { rope = 3, power = 2, chain = 2, burn = 2, echo = 2, frost = 1, pulse = 3, tough = 2, crit = 1, nova = 1 }, 3, 7)
            local b = put("boss", 360, 300, 31)
            b.summonT, b.chargeT, b.charging = 99, 99, 2.5
            put("wisp", 560, 700)
            put("wisp", 600, 760)
            put("dart", 540, 830)
            put("dart", 170, 760)
            put("splitter", 140, 980)
            Game.Seal(circlePoly(572, 760, 80, 28), 1, false)
        elseif shot == "levelup" then
            dress(S, 2480, 4, 5, { rope = 1, power = 1, chain = 1, burn = 1 }, 5, 6)
            put("wisp", 190, 430)
            put("wisp", 250, 470)
            put("brute", 540, 880)
            put("dart", 480, 760)
            put("shell", 160, 900)
            Game.Seal(circlePoly(220, 450, 84, 28), 1, false)
        end
    end
    if stage == 2 and G.t - tsetup > 0.3 then
        stage = 3
        S.hint, S.hintT, S.banner = nil, 0, nil
        if shot == "levelup" then S.texts = {} end
        if shot == "levelup" then
            Game.OpenLevelUp()
            frozenLog("levelup")
        else
            freezeGame(S)
            if shot == "seal" then
                -- 另一群暗影正被光绳圈住：画出一段未闭合的绳
                local cx, cy, r = 520, 850, 112
                S.head.active = true
                S.rope.pts = {}
                local last
                for i = 0, 40 do
                    local ang = -2.4 + i / 40 * 5.3
                    last = { x = cx + math.cos(ang) * r, y = cy + math.sin(ang) * r * 0.95 }
                    S.rope.pts[#S.rope.pts + 1] = last
                end
                S.rope.len = 700
                S.head.x, S.head.y = last.x, last.y
            end
            frozenLog(shot)
        end
    end
    return 10, 10, false
end

require "main"
