-- Goals.lua  守夜手记：长期目标与萤晶奖励
local Save = require "Save"

local Goals = {}

local function ownedCount(d)
    local n = 0
    for _, v in pairs(d.owned) do
        if v then n = n + 1 end
    end
    return n
end

local function bestScore(d)
    -- 单局最高分取守夜、长夜、每日、行灯、破阵五种画圈模式中的最大值（墨斗计分方式不同，不计入）
    return math.max(d.best.campaign or 0, d.best.endless or 0, d.best.daily or 0, d.best.walk or 0, d.best.beacon or 0)
end

-- prog(d) 返回 当前值, 目标值
Goals.LIST = {
    { id = "first",     name = "初次封印",   desc = "封印 1 只暗影",          reward = 5,   prog = function(d) return d.stats.kills, 1 end },
    { id = "combo3",    name = "一网打尽",   desc = "一圈连封 3 只",          reward = 10,  prog = function(d) return d.stats.bestCombo, 3 end },
    { id = "combo5",    name = "天罗地网",   desc = "一圈连封 5 只",          reward = 30,  prog = function(d) return d.stats.bestCombo, 5 end },
    { id = "wave6",     name = "夜半",       desc = "守夜撑过第 6 波",        reward = 15,  prog = function(d) return d.bestWave.campaign or 0, 6 end },
    { id = "win",       name = "天亮了",     desc = "守夜守到天亮",           reward = 40,  prog = function(d) return d.wins, 1 end },
    { id = "boss",      name = "破魇",       desc = "击破夜魇",               reward = 30,  prog = function(d) return d.stats.bossKills, 1 end },
    { id = "nohit",     name = "灯火无损",   desc = "灯火一点不掉守到天亮",   reward = 80,  prog = function(d) return d.stats.noHitWins, 1 end },
    { id = "endless10", name = "长夜漫漫",   desc = "长夜撑过第 10 波",       reward = 40,  prog = function(d) return d.bestWave.endless or 0, 10 end },
    { id = "endless20", name = "不眠人",     desc = "长夜撑过第 20 波",       reward = 100, prog = function(d) return d.bestWave.endless or 0, 20 end },
    { id = "kills300",  name = "熟手",       desc = "累计封印 300 只",        reward = 30,  prog = function(d) return d.stats.kills, 300 end },
    { id = "kills1500", name = "老守夜人",   desc = "累计封印 1500 只",       reward = 80,  prog = function(d) return d.stats.kills, 1500 end },
    { id = "round40",   name = "画圆的人",   desc = "累计 40 次圆满封印",     reward = 25,  prog = function(d) return d.stats.rounds, 40 end },
    { id = "daily3",    name = "日日守夜",   desc = "完成 3 次每日一夜",      reward = 30,  prog = function(d) return d.stats.dailyRuns, 3 end },
    { id = "score8k",   name = "高手",       desc = "单局达到 8000 分",       reward = 40,  prog = function(d) return bestScore(d), 8000 end },
    { id = "runs10",    name = "常客",       desc = "守夜 10 次",             reward = 20,  prog = function(d) return d.runs, 10 end },
    { id = "fight3",    name = "初入江湖",   desc = "墨斗连胜 3 关",          reward = 20,  prog = function(d) return d.bestWave.fight or 0, 3 end },
    { id = "fight8",    name = "问鼎宗师",   desc = "墨斗击败墨衣宗师",       reward = 100, prog = function(d) return d.bestWave.fight or 0, 8 end },
    { id = "lanterns",  name = "灯笼收藏家", desc = "集齐 5 盏灯笼",          reward = 60,  prog = function(d) return ownedCount(d), 5 end },
    { id = "resonance", name = "共鸣者",     desc = "单局激活 2 种祝福共鸣",  reward = 30,  prog = function(d) return d.stats.bestRes or 0, 2 end },
    { id = "elite20",   name = "猎精",       desc = "累计击破 20 只精英暗影", reward = 30,  prog = function(d) return d.stats.elites or 0, 20 end },
    { id = "twins10",   name = "同生共灭",   desc = "累计一圈同封 10 对双生影", reward = 30, prog = function(d) return d.stats.twinPairs or 0, 10 end },
}

--- 检查并发放新达成的手记奖励，返回新达成的条目列表与奖励总和
function Goals.Check()
    local d = Save.data
    local fresh, total = {}, 0
    for _, g in ipairs(Goals.LIST) do
        if not d.goals[g.id] then
            local cur, target = g.prog(d)
            if (cur or 0) >= target then
                d.goals[g.id] = true
                d.crystals = d.crystals + g.reward
                d.lifetime = d.lifetime + g.reward
                fresh[#fresh + 1] = g
                total = total + g.reward
            end
        end
    end
    return fresh, total
end

--- 守夜段位：返回当前段位、下一段位（已满则为 nil）与到下一段位的进度 0..1
function Goals.RankInfo(pts)
    local Data = require "Data"
    pts = pts or Save.data.rankPts or 0
    local tiers = Data.RANK_TIERS
    local idx = 1
    for i, t in ipairs(tiers) do
        if pts >= t.pts then idx = i end
    end
    local cur, nxt = tiers[idx], tiers[idx + 1]
    local prog = 1
    if nxt then prog = (pts - cur.pts) / (nxt.pts - cur.pts) end
    return cur, nxt, prog, idx
end

function Goals.DoneCount()
    local n = 0
    for _, g in ipairs(Goals.LIST) do
        if Save.data.goals[g.id] then n = n + 1 end
    end
    return n, #Goals.LIST
end

return Goals
