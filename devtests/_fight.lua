-- 测试：墨斗机器人。挡白招（尽量弹反）、闪红招、其余时间上前出招，自动选心法。
LR_TEST = LR_TEST or { autostart = true, screen = "fight", steps = 4 }
local lastLog = 0
function LR_FightInput(F)
    local held = {}
    local p, e = F.p, F.foe
    if F.phase == "pick" then return held end
    if F.time - lastLog > 10 then
        lastLog = F.time
        print(string.format("[BOT] t=%.0f stage=%d hp=%.0f foe=%s %.0f/%d score=%d parry=%d dodge=%d", F.time, F.stage, p.hp, e.def.name, e.hp, e.maxHp, F.score, F.parries, F.dodges))
    end
    local skill = LR_TEST.skill or 1
    if e.state == "windup" and e.move then
        local left = e.windupDur - e.st
        if e.move.kind == "red" then
            if left < 0.14 then held.dge = true end
            return held
        elseif e.move.kind == "white" then
            if left < 0.1 * skill + 0.02 then held.blk = true end
            if left > 0.3 and e.x - p.x <= 150 then held.atk = (math.floor(F.time * 12) % 2 == 0) end
            return held
        end
    end
    if e.state == "strike" and e.move and e.move.kind == "white" then
        held.blk = true
        return held
    end
    for _, d in ipairs(F.darts) do
        if not d.reflected and d.x - p.x < 90 and d.x > p.x then held.blk = true return held end
    end
    if e.x - p.x > 140 then
        held.right = true
    else
        held.atk = (math.floor(F.time * 12) % 2 == 0)
    end
    if p.en >= 100 then held.ult = true end
    return held
end
local Fight = require "Fight"
local G = require "Gfx"
local n = 0
function LR_PointerOverride()
    local F = Fight.S
    if F and F.phase == "pick" and F.choices and not LR_TEST.holdPick then
        -- 点第一张心法卡
        n = n + 1
        local y = G.H * 0.5 - 210 + 70
        if n > 30 and n < 40 then return G.W / 2, y, true end
        if n >= 40 then n = 0 end
        return G.W / 2, y, false
    end
    return 10, 10, false
end
require "main"
