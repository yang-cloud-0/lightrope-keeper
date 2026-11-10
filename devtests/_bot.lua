-- 自动化测试入口（不随正式版本发布）：机器人自动画圈
LR_TEST = LR_TEST or { autostart = true, mode = "campaign", steps = 6 }
local Game = require "Game"
local theta = 0
local lastLog = 0
function LR_PointerOverride()
    local S = Game.S
    if not S then return nil end
    if S.state == "levelup" and S.choices then
        if LR_TEST.noPick then return 0, 0, false end
        Game.PickUpgrade(S.choices[1])
        return 0, 0, false
    end
    if S.state == "over" then
        if not LR_TEST.reported then
            LR_TEST.reported = true
            print(string.format("[BOT] OVER win=%s wave=%d score=%d kills=%d time=%.0f hp=%d level=%d", tostring(S.win), S.wave, S.score, S.kills, S.time, S.lantern.hp, S.level))
        end
        return 0, 0, false
    end
    if S.time - lastLog > 20 then
        lastLog = S.time
        print(string.format("[BOT] t=%.0f wave=%d hp=%d/%d score=%d kills=%d lv=%d enemies=%d", S.time, S.wave, S.lantern.hp, S.lantern.maxHp, S.score, S.kills, S.level, #S.enemies))
    end
    local best, bd = nil, 1e18
    for _, e in ipairs(S.enemies) do
        if not e.dead and not e.hidden then
            local dx, dy = e.x - S.cx, e.y - S.cy
            local d = dx * dx + dy * dy
            if e.type == "cutter" then d = d * 0.3 end
            if d < bd then best, bd = e, d end
        end
    end
    if not best then return S.cx, S.cy + 200, false end
    theta = theta + (LR_TEST.omega or 0.2)
    local R = best.r + (LR_TEST.pad or 42)
    return best.x + math.cos(theta) * R, best.y + math.sin(theta) * R, true
end
require "main"
