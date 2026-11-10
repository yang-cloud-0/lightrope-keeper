-- 测试：不画圈让灯笼熄灭，验证续灯流程；LR_TEST.hold = true 时停在续灯弹层便于截图
LR_TEST = LR_TEST or { autostart = true, mode = "campaign", steps = 6 }
local Game = require "Game"
local Save = require "Save"
local n = 0
local logged = {}
local function logOnce(key, msg)
    if not logged[key] then
        logged[key] = true
        print("[BOT] " .. msg)
    end
end
function LR_PointerOverride()
    local S = Game.S
    if not S then return nil end
    if Save.data.crystals < 100 and not S.revived then Save.data.crystals = 100 end
    if S.state == "levelup" and S.choices then
        Game.PickUpgrade(S.choices[1])
    elseif S.state == "revive" then
        logOnce("revive", "revive offered at wave " .. S.wave .. " t=" .. string.format("%.0f", S.time))
        n = n + 1
        if not LR_TEST.hold and n > 30 then
            Game.Revive()
            logOnce("revived", string.format("revived hp=%d crystals=%d state=%s enemies=%d", S.lantern.hp, Save.data.crystals, S.state, #S.enemies))
        end
    elseif S.state == "over" then
        logOnce("over", string.format("OVER win=%s wave=%d revived=%s goals=%d reward=%d crystals=%d", tostring(S.win), S.wave, tostring(S.revived), #S.newGoals, S.goalReward, Save.data.crystals))
    end
    return 10, 10, false
end
require "main"
