-- Save.lua  存档：本地文件 + 云变量镜像（网页端刷新不丢）
local Save = {}

local FILE = "lightrope_save.json"
local CLOUD_KEY = "lightrope_save_v1"

Save.data = {
    crystals = 0,          -- 可用萤晶
    lifetime = 0,          -- 累计获得的萤晶（用于判断哪份存档更新）
    owned = { plain = true },
    lantern = "plain",
    best = { campaign = 0, endless = 0, daily = 0, walk = 0, beacon = 0, fight = 0 },
    bestWave = { campaign = 0, endless = 0, daily = 0, walk = 0, beacon = 0, fight = 0 },
    theme = "rain",
    rankPts = 0,           -- 守夜段位分
    speed = 1,             -- 上次使用的对局倍速
    dailyDate = "",
    wins = 0,
    runs = 0,
    tutorialDone = false,
    sound = true,
    music = true,
    stats = { kills = 0, rounds = 0, dailyRuns = 0, bossKills = 0, bestCombo = 0, noHitWins = 0, revives = 0, elites = 0, bestRes = 0, twinPairs = 0 },
    goals = {},
}

local function merge(dst, src)
    if type(src) ~= "table" then return end
    for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" then
            merge(dst[k], v)
        elseif dst[k] == nil or type(dst[k]) == type(v) then
            dst[k] = v
        end
    end
end

function Save.Load()
    local ok, err = pcall(function()
        if fileSystem:FileExists(FILE) then
            local file = File(FILE, FILE_READ)
            if file:IsOpen() then
                local text = file:ReadString()
                file:Close()
                local okJ, data = pcall(cjson.decode, text)
                if okJ then merge(Save.data, data) end
            end
        end
    end)
    if not ok then print("[Save] local load failed: " .. tostring(err)) end

    -- 云端镜像：如果云端累计进度更多，则采用云端
    pcall(function()
        if clientCloud == nil then return end
        clientCloud:Get(CLOUD_KEY, {
            ok = function(values, iscores)
                local cloud = values and values[CLOUD_KEY]
                if type(cloud) == "table" and (cloud.lifetime or 0) > (Save.data.lifetime or 0) then
                    merge(Save.data, cloud)
                    print("[Save] cloud save adopted")
                end
            end,
            error = function(code, reason)
                print("[Save] cloud get failed: " .. tostring(reason))
            end,
        })
    end)
end

function Save.Flush()
    local ok, err = pcall(function()
        local file = File(FILE, FILE_WRITE)
        if file:IsOpen() then
            file:WriteString(cjson.encode(Save.data))
            file:Close()
        end
    end)
    if not ok then print("[Save] local save failed: " .. tostring(err)) end
    pcall(function()
        if clientCloud == nil then return end
        clientCloud:Set(CLOUD_KEY, Save.data)
    end)
end

--- 上传排行榜分数（无尽模式）
function Save.SubmitScore(key, score)
    pcall(function()
        if clientCloud == nil then return end
        clientCloud:Get(key, {
            ok = function(values, iscores)
                local old = (iscores and iscores[key]) or 0
                if score > old then clientCloud:SetInt(key, math.floor(score)) end
            end,
            error = function() end,
        })
    end)
end

--- 读取排行榜前 N 名并补上昵称。cb(list|nil, myRank|nil, err|nil)，可能被回调多次
function Save.FetchRank(key, count, cb)
    local ok = pcall(function()
        if clientCloud == nil then
            cb(nil, nil, "排行榜需要在 TapTap 内打开游戏后可用")
            return
        end
        local myId = clientCloud.userId
        clientCloud:GetRankList(key, 0, count, {
            ok = function(rankList)
                local list, ids = {}, {}
                for i, item in ipairs(rankList or {}) do
                    list[#list + 1] = {
                        rank = i, userId = item.userId,
                        score = (item.iscore and item.iscore[key]) or 0,
                        isMe = item.userId == myId, name = "守夜人",
                    }
                    ids[#ids + 1] = item.userId
                end
                cb(list, nil, nil)
                if #ids > 0 and GetUserNickname then
                    pcall(GetUserNickname, {
                        userIds = ids,
                        onSuccess = function(nicknames)
                            local map = {}
                            for _, info in ipairs(nicknames or {}) do map[info.userId] = info.nickname end
                            for _, e in ipairs(list) do
                                local n = map[e.userId]
                                if n and n ~= "" then e.name = n end
                            end
                        end,
                        onError = function() end,
                    })
                end
                pcall(function()
                    clientCloud:GetUserRank(myId, key, {
                        ok = function(rank, value)
                            if rank then cb(list, { rank = rank, score = value or 0 }, nil) end
                        end,
                        error = function() end,
                    })
                end)
            end,
            error = function(code, reason)
                cb(nil, nil, "排行榜暂时取不到：" .. tostring(reason or code))
            end,
        })
    end)
    if not ok then cb(nil, nil, "排行榜暂时不可用") end
end

return Save
