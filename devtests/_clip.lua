-- 宣传实机片段：LR_CLIP = "menu" | "seal" | "walk" | "fight" | "rain"，每段只演一种玩法，由外部录屏后拼接
local clip = LR_CLIP
local THEME = { menu = "ink", seal = "ink", walk = "ice", fight = "ink", rain = "rain" }
LR_TEST = { autostart = (clip == "menu"), screen = (clip == "menu") and "menu" or nil, theme = THEME[clip] }
math.randomseed(20261111)

local Game = require "Game"
local Fight = require "Fight"
local G = require "Gfx"
local stage, theta, clickN, t0 = 0, 0, 0, nil
local seeded = false
local function at(t) return G.t - (t0 or 0) >= t end

function LR_FightInput(F)
    local held = {}
    local p, e = F.p, F.foe
    if e.state == "windup" and e.move then
        local left = e.windupDur - e.st
        if e.move.kind == "red" then if left < 0.16 then held.dge = true end return held end
        if e.move.kind == "white" then if left < 0.11 then held.blk = true end return held end
    end
    if e.state == "strike" and e.move and e.move.kind == "white" then held.blk = true return held end
    for _, d in ipairs(F.darts) do
        if not d.reflected and d.x - p.x < 80 and d.x > p.x then held.blk = true return held end
    end
    if e.x - p.x > 140 then held.right = true else held.atk = (math.floor(F.time * 7) % 2 == 0) end
    if p.en >= 100 then held.ult = true end
    return held
end

function LR_PointerOverride()
    if not t0 then t0 = G.t end
    if clip == "menu" then return 10, 10, false end
    if stage == 0 and at(0.8) then
        stage = 1
        if clip == "fight" or clip == "rain" then
            LR_Goto("fight")
        else
            LR_Goto("campaign")
            if clip == "walk" then LR_Goto("walk") end
        end
    end
    if clip == "fight" or clip == "rain" then
        local F = Fight.S
        if F and F.phase == "pick" and F.choices then
            clickN = clickN + 1
            local y = G.H * 0.5 - 210 + 70
            if clickN > 50 and clickN < 60 then return G.W / 2, y, true end
            if clickN >= 60 then clickN = 0 end
            return G.W / 2, y, false
        end
        return 10, 10, false
    end
    local S = Game.S
    if not S then return G.W * 0.5, G.H * 0.9, false end
    -- 开场直接放几只暗影，省去前几秒空等，确保一开头就是画圈封印
    if (clip == "seal" or clip == "walk") and not seeded and at(1.2) then
        seeded = true
        Game.SpawnEnemy("wisp", G.W * 0.30, G.H * 0.36).born = 1
        Game.SpawnEnemy("wisp", G.W * 0.46, G.H * 0.40).born = 1
        Game.SpawnEnemy("dart", G.W * 0.38, G.H * 0.48).born = 1
        Game.SpawnEnemy("splitter", G.W * 0.70, G.H * 0.62).born = 1
        Game.SpawnEnemy("brute", G.W * 0.62, G.H * 0.74).born = 1
    end
    if S.state == "levelup" and S.choices then
        clickN = clickN + 1
        local y = G.H * 0.5 - 240 + 70
        if clickN > 45 and clickN < 55 then return G.W / 2, y, true end
        if clickN >= 55 then clickN = 0 end
        return G.W / 2, y, false
    end
    clickN = 0
    local best, bd = nil, 1e18
    for _, e in ipairs(S.enemies) do
        local dx, dy = e.x - S.cx, e.y - S.cy
        local d = dx * dx + dy * dy
        if not e.dead and not e.hidden and e.born > 0.9 and d < bd then best, bd = e, d end
    end
    if not best then return S.cx, S.cy + 220, false end
    theta = theta + 0.105
    local R = best.r + 58
    return best.x + math.cos(theta) * R, best.y + math.sin(theta) * R, true
end

require "main"
