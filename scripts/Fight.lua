-- Fight.lua  墨斗：单挑格斗玩法（攻 / 挡 / 闪 / 弹反 / 绝招 + 心法构筑）
-- 规则：白光的招可以挡，卡准时机按下「挡」就是弹反；红光的招挡不住，只能闪。
local G = require "Gfx"
local Theme = require "Theme"
local Sfx = require "Sfx"
local Save = require "Save"
local Goals = require "Goals"

local Fight = {}
local nvgRGBA = G.tc

local sin, cos, pi, floor, max, min, abs = math.sin, math.cos, math.pi, math.floor, math.max, math.min, math.abs

---@class FightState
local F = nil
Fight.S = nil

-- ---------------------------------------------------------------------------
-- 对手
-- move: kind = white(可挡) / red(必闪) / dart(暗器，可挡可弹回)
-- ---------------------------------------------------------------------------
local FOES = {
    { name = "拦路山贼", hp = 60, speed = 90, color = { 176, 128, 72 }, hat = "band", weapon = "blade", gap = { 0.9, 1.4 },
      moves = { { kind = "white", windup = 0.62, dmg = 12, range = 128, recover = 0.75 } } },
    { name = "双匕刺客", hp = 70, speed = 150, color = { 120, 200, 170 }, hat = "mask", weapon = "daggers", gap = { 0.7, 1.2 },
      moves = { { kind = "white", windup = 0.42, dmg = 8, range = 110, recover = 0.7, hits = { 0.26 }, lunge = 40 } } },
    { name = "铁锤力士", hp = 120, speed = 70, color = { 200, 110, 90 }, hat = "bald", weapon = "hammer", gap = { 1.0, 1.5 }, scale = 1.18,
      moves = { { kind = "red", windup = 0.85, dmg = 30, range = 150, recover = 1.0 }, { kind = "white", windup = 0.55, dmg = 12, range = 120, recover = 0.7 } } },
    { name = "塞外镖师", hp = 75, speed = 120, color = { 150, 150, 220 }, hat = "douli", weapon = "blade", gap = { 0.8, 1.3 }, keep = 330,
      moves = { { kind = "dart", windup = 0.5, dmg = 9, range = 460, recover = 0.5 }, { kind = "dart", windup = 0.4, dmg = 9, range = 460, recover = 0.6, hits = { 0.3 } }, { kind = "white", windup = 0.5, dmg = 11, range = 120, recover = 0.8 } } },
    { name = "长枪客", hp = 105, speed = 100, color = { 120, 180, 230 }, hat = "knot", weapon = "spear", gap = { 0.7, 1.2 },
      moves = { { kind = "white", windup = 0.5, dmg = 13, range = 190, recover = 0.7, lunge = 30 }, { kind = "red", windup = 0.75, dmg = 24, range = 200, recover = 0.9 } } },
    { name = "影卫", hp = 100, speed = 170, color = { 170, 130, 220 }, hat = "mask", weapon = "daggers", gap = { 0.5, 1.0 }, guard = 0.25,
      moves = { { kind = "white", windup = 0.36, dmg = 8, range = 110, recover = 0.6, hits = { 0.22, 0.22 }, lunge = 30 }, { kind = "dart", windup = 0.4, dmg = 9, range = 420, recover = 0.5 }, { kind = "red", windup = 0.6, dmg = 22, range = 170, recover = 0.9, lunge = 90 } } },
    { name = "剑痴", hp = 135, speed = 130, color = { 230, 200, 120 }, hat = "knot", weapon = "sword", gap = { 0.5, 1.0 }, guard = 0.35,
      moves = { { kind = "white", windup = 0.42, dmg = 10, range = 130, recover = 0.7, hits = { 0.28, 0.28 }, lunge = 24 }, { kind = "red", windup = 0.65, dmg = 26, range = 230, recover = 1.0, lunge = 140 } } },
    { name = "墨衣宗师", hp = 230, speed = 140, color = { 220, 70, 70 }, hat = "crown", weapon = "sword", gap = { 0.45, 0.9 }, guard = 0.4, scale = 1.12, boss = true,
      moves = { { kind = "white", windup = 0.4, dmg = 11, range = 135, recover = 0.65, hits = { 0.26, 0.26 }, lunge = 26 }, { kind = "red", windup = 0.7, dmg = 30, range = 260, recover = 1.0, lunge = 170 }, { kind = "dart", windup = 0.38, dmg = 10, range = 460, recover = 0.45, hits = { 0.22, 0.22 } }, { kind = "red", windup = 0.9, dmg = 34, range = 160, recover = 1.1 } } },
}

-- 心法（每关之后三选一，每种最多 3 层）
local PERKS = {
    { id = "edge",  name = "锋锐", icon = "锋", color = { 255, 150, 90 },  desc = "出招伤害 +20%" },
    { id = "bone",  name = "铁骨", icon = "骨", color = { 255, 190, 130 }, desc = "气血上限 +25，并回复 25" },
    { id = "flow",  name = "回气", icon = "气", color = { 150, 220, 255 }, desc = "弹反与见切获得的内力 +50%" },
    { id = "blood", name = "饮血", icon = "血", color = { 255, 120, 130 }, desc = "造成伤害的 10% 回复气血" },
    { id = "chase", name = "追击", icon = "追", color = { 255, 220, 120 }, desc = "对破绽中的对手伤害再 +35%" },
    { id = "light", name = "轻身", icon = "轻", color = { 170, 255, 200 }, desc = "闪避冷却 -25%，位移更远" },
    { id = "calm",  name = "凝神", icon = "凝", color = { 200, 190, 255 }, desc = "弹反的时机更宽（+0.05 秒）" },
    { id = "wave",  name = "剑气", icon = "罡", color = { 150, 200, 255 }, desc = "三连最后一击放出剑气（远程 8 伤害）" },
    { id = "iron",  name = "不屈", icon = "屈", color = { 230, 200, 150 }, desc = "每关一次，致命伤后留 1 点气血" },
}

local function lv(id) return F.perks[id] or 0 end

local function addText(x, y, str, c, size, life)
    F.texts[#F.texts + 1] = { x = x, y = y, str = str, c = c or { 255, 255, 255 }, size = size or 28, t = 0, life = life or 0.9 }
end

local function spark(x, y, c, n, sp)
    if #F.parts > 200 then return end
    for i = 1, n do
        local a = math.random() * pi * 2
        local v = (sp or 260) * (0.3 + math.random() * 0.8)
        F.parts[#F.parts + 1] = { x = x, y = y, vx = cos(a) * v, vy = sin(a) * v - 80, t = 0, life = 0.25 + math.random() * 0.35, c = c, r = 2 + math.random() * 3 }
    end
end

local function shake(v) F.shake = max(F.shake, v) end
local function hitstop(v) F.stop = max(F.stop, v) end

-- ---------------------------------------------------------------------------
-- 开局与换关
-- ---------------------------------------------------------------------------
local function groundY() return G.H * 0.6 end

local function spawnFoe(stage)
    local loop = floor((stage - 1) / #FOES)
    local def = FOES[(stage - 1) % #FOES + 1]
    local hpMul = 1 + 0.4 * loop
    F.foe = {
        def = def, x = G.W - 130, hp = floor(def.hp * hpMul), maxHp = floor(def.hp * hpMul),
        state = "approach", st = 0, wait = 1.0, move = nil, hitQueue = {}, flash = 0, kx = 0,
        dmgMul = 1 + 0.2 * loop, spdMul = 0.92 ^ loop, t = 0, strikeT = 0, dead = false,
    }
    F.darts = {}
    F.phase = "intro"
    F.phaseT = 0
    F.ironUsed = false
    local p = F.p
    p.x = 130
    p.state, p.st, p.combo, p.inv = "idle", 0, 0, 0
end

function Fight.Start()
    F = {
        stage = 1, score = 0, parries = 0, dodges = 0, perks = {}, texts = {}, parts = {}, darts = {},
        p = { x = 130, hp = 100, maxHp = 100, en = 0, state = "idle", st = 0, combo = 0, queued = false, blockStart = -9, dodgeCd = 0, inv = 0, dodgeDir = -1, flash = 0, hitDone = false, counterHit = false, t = 0 },
        foe = nil, phase = "intro", phaseT = 0, shake = 0, stop = 0, time = 0, slow = 0, counterT = 0, ultBeamT = 0,
        held = {}, prev = {}, choices = nil, paused = false, over = false, overT = 0, crystals = 0, newBest = false,
        hint = (Save.data.bestWave.fight or 0) < 1, newGoals = {}, goalReward = 0, ironUsed = false,
    }
    Fight.S = F
    spawnFoe(1)
    print("[Fight] start")
end

-- ---------------------------------------------------------------------------
-- 输入：多点触控按钮 + 键盘
-- ---------------------------------------------------------------------------
local BTN = {}
local function layoutButtons()
    local W, H = G.W, G.H
    local b = H - G.safeBottom
    BTN.left  = { x = 78, y = b - 150, r = 58, label = "◀", key = "A" }
    BTN.right = { x = 228, y = b - 150, r = 58, label = "▶", key = "D" }
    BTN.atk   = { x = W - 104, y = b - 160, r = 72, label = "攻", key = "J" }
    BTN.blk   = { x = W - 256, y = b - 122, r = 56, label = "挡", key = "K" }
    BTN.dge   = { x = W - 222, y = b - 262, r = 56, label = "闪", key = "L" }
    BTN.ult   = { x = W - 84, y = b - 316, r = 50, label = "绝", key = "I" }
end

local function readInput(points)
    local held = {}
    for name, b in pairs(BTN) do
        for _, pt in ipairs(points) do
            local dx, dy = pt.x - b.x, pt.y - b.y
            if dx * dx + dy * dy <= (b.r + 8) * (b.r + 8) then
                held[name] = true
                break
            end
        end
    end
    if input:GetKeyDown(KEY_A) or input:GetKeyDown(KEY_LEFT) then held.left = true end
    if input:GetKeyDown(KEY_D) or input:GetKeyDown(KEY_RIGHT) then held.right = true end
    if input:GetKeyDown(KEY_J) then held.atk = true end
    if input:GetKeyDown(KEY_K) then held.blk = true end
    if input:GetKeyDown(KEY_L) or input:GetKeyDown(KEY_SPACE) then held.dge = true end
    if input:GetKeyDown(KEY_I) then held.ult = true end
    return held
end

-- ---------------------------------------------------------------------------
-- 伤害结算
-- ---------------------------------------------------------------------------
local function parryWindow() return 0.17 + 0.05 * lv("calm") end
local function gainEn(v) F.p.en = min(100, F.p.en + v) end

local function finish()
    if F.over then return end
    F.over = true
    F.overT = 0
    local d = Save.data
    local cleared = F.stage - 1
    F.crystals = cleared * 6 + F.parries
    d.crystals = d.crystals + F.crystals
    d.lifetime = d.lifetime + F.crystals
    d.runs = d.runs + 1
    if F.score > (d.best.fight or 0) then
        d.best.fight = F.score
        F.newBest = true
    end
    if cleared > (d.bestWave.fight or 0) then d.bestWave.fight = cleared end
    -- 守夜段位：墨斗每胜一关 +3 段位分
    F.rankGain = cleared * 3
    d.rankPts = (d.rankPts or 0) + F.rankGain
    F.newGoals, F.goalReward = Goals.Check()
    Save.Flush()
    Save.SubmitScore("lr_fight_best", F.score)
    Sfx.Play("lose", 0.9)
    print(string.format("[Fight] over stage=%d score=%d parries=%d dodges=%d", F.stage, F.score, F.parries, F.dodges))
end

local function hurtPlayer(dmg, heavy)
    local p = F.p
    p.hp = p.hp - dmg
    p.flash = 0.2
    p.state, p.st = "hurt", 0
    p.combo = 0
    addText(p.x, groundY() - 200, "-" .. floor(dmg), { 255, 110, 90 }, 34)
    spark(p.x, groundY() - 100, { 255, 120, 90 }, 10)
    shake(heavy and 18 or 9)
    hitstop(heavy and 0.12 or 0.06)
    Sfx.Play(heavy and "heavy" or "hit", 0.9)
    if p.hp <= 0 then
        if lv("iron") > 0 and not F.ironUsed then
            F.ironUsed = true
            p.hp = 1
            p.inv = 1.0
            addText(p.x, groundY() - 240, "不屈！", { 230, 200, 150 }, 36, 1.2)
        else
            p.hp = 0
            p.state = "dead"
            F.slow = 1.0
            finish()
        end
    end
end

local function staggerFoe(dur)
    local e = F.foe
    e.state, e.st = "stagger", 0
    e.staggerDur = dur
    e.hitQueue = {}
end

local function hurtFoe(dmg, opts)
    local e = F.foe
    if e.dead then return end
    opts = opts or {}
    if e.state == "stagger" then dmg = dmg * (1.5 + 0.35 * lv("chase")) end
    -- 有些对手会架开你的攻击
    if not opts.sure and e.def.guard and (e.state == "approach" or e.state == "recover") and e.state ~= "stagger" and math.random() < e.def.guard then
        addText(e.x, groundY() - 210, "架开", { 200, 210, 230 }, 26)
        spark(e.x - 30, groundY() - 110, { 230, 235, 255 }, 8)
        Sfx.Play("clang", 0.7)
        e.wait = min(e.wait, 0.25)
        return
    end
    e.hp = e.hp - dmg
    e.flash = 0.15
    e.kx = 220
    local crit = e.state == "stagger"
    addText(e.x + (math.random() - 0.5) * 30, groundY() - 200, tostring(floor(dmg + 0.5)), crit and { 255, 220, 110 } or { 240, 240, 250 }, crit and 36 or 28)
    spark(e.x, groundY() - 100, e.def.color, crit and 12 or 7)
    hitstop(crit and 0.07 or 0.045)
    shake(crit and 8 or 4)
    Sfx.Play("hit", 0.7, 1.1)
    gainEn(6)
    F.score = F.score + floor(dmg)
    local p = F.p
    if lv("blood") > 0 then p.hp = min(p.maxHp, p.hp + dmg * 0.1 * lv("blood")) end
    if e.hp <= 0 then
        e.hp = 0
        e.dead = true
        e.state, e.st = "dead", 0
        F.phase, F.phaseT = "win", 0
        F.slow = 0.9
        F.darts = {}
        F.score = F.score + 100 * F.stage
        shake(16)
        Sfx.Play("sealBig", 0.9)
        addText(G.W / 2, groundY() - 300, "胜", { 255, 220, 120 }, 96, 1.4)
    end
end

--- 对手的一次打击落下
local function foeStrike(move)
    local e, p = F.foe, F.p
    local gy = groundY()
    if move.kind == "dart" then
        F.darts[#F.darts + 1] = { x = e.x - 40, y = gy - 110, v = -560, dmg = move.dmg * e.dmgMul, reflected = false }
        Sfx.Play("swing", 0.5, 1.5)
        return
    end
    Sfx.Play(move.kind == "red" and "heavy" or "swing", 0.6, move.kind == "red" and 1.2 or 1)
    if move.lunge then e.x = max(p.x + 70, e.x - move.lunge) end
    local dist = e.x - p.x
    if dist > move.range + 24 then return end
    if p.inv > 0 then
        if p.state == "dodge" and not p.dodgeBonus then
            p.dodgeBonus = true
            F.dodges = F.dodges + 1
            gainEn(move.kind == "red" and 22 * (1 + 0.5 * lv("flow")) or 8)
            addText(p.x, gy - 230, move.kind == "red" and "见切！" or "闪开", { 170, 255, 200 }, move.kind == "red" and 38 or 26)
            if move.kind == "red" then
                e.recoverBonus = 0.5
                F.slow = max(F.slow, 0.35)
            end
        end
        return
    end
    local dmg = move.dmg * e.dmgMul
    if p.state == "block" and move.kind == "white" then
        if F.time - p.blockStart <= parryWindow() then
            F.parries = F.parries + 1
            F.score = F.score + 30
            F.counterT = 1.15
            gainEn(26 * (1 + 0.5 * lv("flow")))
            addText(p.x + 40, gy - 240, "弹反！可追击", { 255, 230, 130 }, 40, 1.0)
            spark(p.x + 50, gy - 120, { 255, 240, 180 }, 20, 440)
            hitstop(0.16)
            shake(10)
            F.slow = max(F.slow, 0.45)
            Sfx.Play("parry", 1.0)
            staggerFoe(1.3)
        else
            p.hp = max(1, p.hp - dmg * 0.15)
            p.x = max(60, p.x - 22)
            spark(p.x + 46, gy - 120, { 230, 235, 255 }, 7)
            Sfx.Play("clang", 0.8)
            shake(4)
            addText(p.x + 30, gy - 210, "格挡", { 200, 210, 230 }, 24, 0.6)
        end
        return
    end
    if p.state == "block" and move.kind == "red" then
        addText(p.x, gy - 250, "破防！", { 255, 110, 90 }, 34)
    end
    hurtPlayer(dmg, move.kind == "red")
    p.x = max(60, p.x - (move.kind == "red" and 90 or 40))
end

-- ---------------------------------------------------------------------------
-- 更新
-- ---------------------------------------------------------------------------
local ATK = {
    { dur = 0.30, hitAt = 0.10, dmg = 8, lunge = 26 },
    { dur = 0.30, hitAt = 0.10, dmg = 9, lunge = 26 },
    { dur = 0.44, hitAt = 0.14, dmg = 15, lunge = 44 },
}

local function startAttack(n, counter)
    local p = F.p
    p.state, p.st, p.combo, p.hitDone, p.queued = "atk", 0, n, false, false
    p.counterHit = not not counter
    if counter then
        F.counterT = 0
        addText(p.x + 20, groundY() - 210, "追击斩！", { 255, 224, 120 }, 34, 0.85)
    end
    Sfx.Play("swing", 0.55, counter and 1.25 or (0.95 + n * 0.08))
end

local function updatePlayer(dt, held, pressed)
    local p, e = F.p, F.foe
    p.t = p.t + dt
    p.st = p.st + dt
    if F.counterT and F.counterT > 0 then F.counterT = max(0, F.counterT - dt) end
    if F.ultBeamT and F.ultBeamT > 0 then F.ultBeamT = max(0, F.ultBeamT - dt) end
    if p.flash > 0 then p.flash = p.flash - dt end
    if p.inv > 0 then p.inv = p.inv - dt end
    if p.dodgeCd > 0 then p.dodgeCd = p.dodgeCd - dt end
    local dmgMul = 1 + 0.2 * lv("edge")
    local s = p.state

    if s == "dead" then return end
    if s == "hurt" then
        if p.st >= 0.3 then p.state, p.st = "idle", 0 end
        return
    end
    if s == "ult" then
        local u = p.st / 0.42
        if u < 0.5 then p.x = p.x + (p.ultTo - p.x) * min(1, dt * 22) end
        if not p.hitDone and p.st >= 0.16 then
            p.hitDone = true
            F.ultBeamT = 0.42
            Sfx.Play("ult", 1.0)
            hurtFoe(40 * dmgMul, { sure = true })
            if not e.dead then staggerFoe(0.9) end
            shake(20)
            hitstop(0.14)
        end
        if p.st >= 0.5 then p.state, p.st = "idle", 0 end
        return
    end
    if s == "dodge" then
        local sp = (640 + 110 * lv("light")) * (1 - p.st / 0.26 * 0.5)
        p.x = p.x + p.dodgeDir * sp * dt
        if p.st >= 0.26 then p.state, p.st = "idle", 0 end
        return
    end
    if s == "atk" then
        local a = ATK[min(p.combo, 3)]
        local lunge = p.counterHit and (a.lunge + 48) or a.lunge
        if p.st < a.hitAt then p.x = p.x + lunge / a.hitAt * dt end
        if not p.hitDone and p.st >= a.hitAt then
            p.hitDone = true
            if e.x - p.x <= (p.counterHit and 178 or 150) and not e.dead then
                hurtFoe(a.dmg * dmgMul * (p.counterHit and 1.6 or 1))
            end
            if (p.combo >= 3 and lv("wave") > 0) or p.counterHit then
                local wdmg = p.counterHit and (10 * dmgMul) or (8 * lv("wave") * dmgMul)
                F.darts[#F.darts + 1] = { x = p.x + 60, y = groundY() - 110, v = 780, dmg = wdmg, reflected = true, wave = true }
            end
        end
        if pressed.atk and p.st > 0.08 then p.queued = true end
        if pressed.dge and p.dodgeCd <= 0 and p.st >= a.hitAt then s = "idle" end      -- 闪避可取消收招
        if p.st >= a.dur then
            if p.queued and p.combo < 3 then
                startAttack(p.combo + 1, false)
                return
            end
            p.state, p.st, p.combo, p.counterHit = "idle", 0, 0, false
        end
        if s ~= "idle" then return end
        p.state, p.st, p.combo, p.counterHit = "idle", 0, 0, false
    end
    if s == "block" then
        if not held.blk then
            p.state, p.st = "idle", 0
        else
            if pressed.atk and F.counterT and F.counterT > 0 then
                startAttack(3, true)
                return
            elseif pressed.dge and p.dodgeCd <= 0 then
                -- 允许从格挡直接闪
            else
                return
            end
        end
    end

    -- idle / walk
    if pressed.ult and p.en >= 100 then
        p.en = 0
        p.state, p.st, p.hitDone = "ult", 0, false
        p.inv = 0.55
        p.ultTo = max(60, e.x - 96)
        addText(p.x, groundY() - 250, "绝 · 一线天", { 255, 230, 130 }, 40, 1.0)
        return
    end
    if pressed.dge and p.dodgeCd <= 0 then
        p.state, p.st = "dodge", 0
        p.dodgeDir = held.right and 1 or -1
        p.inv = 0.24
        p.dodgeBonus = false
        p.dodgeCd = 0.62 * (1 - 0.25 * min(3, lv("light")) * 0.8)
        Sfx.Play("dodge", 0.6)
        return
    end
    if held.blk then
        p.state, p.st = "block", 0
        p.blockStart = F.time
        return
    end
    if pressed.atk then
        if F.counterT and F.counterT > 0 then
            startAttack(3, true)
        else
            startAttack(1, false)
        end
        return
    end
    local mv = 0
    if held.left then mv = mv - 1 end
    if held.right then mv = mv + 1 end
    p.x = p.x + mv * 270 * dt
    p.state = mv ~= 0 and "walk" or "idle"
end

local function chooseMove(e)
    local dist = e.x - F.p.x
    local list = e.def.moves
    local m = list[math.random(1, #list)]
    -- 距离远时更愿意用暗器；贴身时不用
    if m.kind == "dart" and dist < 170 then
        for _ = 1, 3 do
            m = list[math.random(1, #list)]
            if m.kind ~= "dart" then break end
        end
    end
    -- 宗师半血后出手更快
    return m
end

local function updateFoe(dt)
    local e, p = F.foe, F.p
    e.t = e.t + dt
    e.st = e.st + dt
    if e.flash > 0 then e.flash = e.flash - dt end
    if e.kx > 0 then
        e.x = e.x + e.kx * dt
        e.kx = max(0, e.kx - 1400 * dt)
    end
    local def = e.def
    local fast = (def.boss and e.hp < e.maxHp * 0.5) and 0.8 or 1
    local spd = e.spdMul * fast
    if e.state == "dead" then return end
    if e.state == "stagger" then
        if e.st >= e.staggerDur then
            e.state, e.st = "approach", 0
            e.wait = 0.5
        end
        return
    end
    if e.state == "approach" then
        e.wait = e.wait - dt
        if not e.move then e.move = chooseMove(e) end
        local m = e.move
        local dist = e.x - p.x
        local want = m.range * 0.86
        if def.keep and m.kind == "dart" then want = def.keep end
        if dist > want + 10 then
            e.x = e.x - def.speed * dt
            e.walking = true
        elseif def.keep and m.kind == "dart" and dist < want - 60 and e.x < G.W - 70 then
            e.x = e.x + def.speed * 0.8 * dt
            e.walking = true
        else
            e.walking = false
        end
        if e.wait <= 0 and (e.x - p.x) <= m.range then
            e.state, e.st = "windup", 0
            e.windupDur = m.windup * spd
            Sfx.Play("tok", m.kind == "red" and 0.9 or 0.5, m.kind == "red" and 0.6 or 1.2)
        end
        return
    end
    if e.state == "windup" then
        if e.st >= e.windupDur then
            local m = e.move
            e.state, e.st = "strike", 0
            e.hitQueue = { 0 }
            local acc = 0
            if m.hits then
                for _, d in ipairs(m.hits) do
                    acc = acc + d * spd
                    e.hitQueue[#e.hitQueue + 1] = acc
                end
            end
            e.strikeEnd = acc + 0.16
            e.strikeT = 0
        end
        return
    end
    if e.state == "strike" then
        while #e.hitQueue > 0 and e.hitQueue[1] <= e.st do
            table.remove(e.hitQueue, 1)
            e.strikeT = 0.16
            foeStrike(e.move)
            if e.state ~= "strike" then return end
        end
        if e.strikeT > 0 then e.strikeT = e.strikeT - dt end
        if e.st >= e.strikeEnd then
            e.state, e.st = "recover", 0
            e.recoverDur = e.move.recover * spd + (e.recoverBonus or 0)
            e.recoverBonus = nil
        end
        return
    end
    if e.state == "recover" then
        if e.st >= e.recoverDur then
            e.state, e.st = "approach", 0
            e.move = nil
            e.wait = (def.gap[1] + math.random() * (def.gap[2] - def.gap[1])) * spd
        end
    end
end

local function updateDarts(dt)
    local p, e = F.p, F.foe
    local gy = groundY()
    for _, d in ipairs(F.darts) do
        d.x = d.x + d.v * dt
        if d.reflected then
            if not e.dead and abs(d.x - e.x) < 40 then
                d.dead = true
                hurtFoe(d.dmg, { sure = true })
            end
        elseif abs(d.x - p.x) < 34 then
            d.dead = true
            if p.inv > 0 then
                d.dead = false
                d.passed = true
            elseif p.state == "block" then
                if F.time - p.blockStart <= parryWindow() + 0.04 then
                    d.dead = false
                    d.reflected = true
                    d.v = 820
                    d.dmg = 15
                    F.parries = F.parries + 1
                    F.counterT = 1.15
                    gainEn(18 * (1 + 0.5 * lv("flow")))
                    addText(p.x + 40, gy - 240, "弹回！可追击", { 255, 230, 130 }, 36)
                    spark(p.x + 46, gy - 112, { 255, 240, 180 }, 12, 360)
                    hitstop(0.1)
                    Sfx.Play("parry", 0.9, 1.2)
                else
                    spark(p.x + 46, gy - 112, { 230, 235, 255 }, 6)
                    Sfx.Play("clang", 0.6, 1.3)
                end
            else
                hurtPlayer(d.dmg, false)
            end
        end
        if d.passed and abs(d.x - p.x) >= 34 then d.passed = nil end
        if d.x < -40 or d.x > G.W + 40 then d.dead = true end
    end
    local j = 1
    for i = 1, #F.darts do
        local d = F.darts[i]
        if not d.dead then
            F.darts[j] = d
            j = j + 1
        end
    end
    for i = #F.darts, j, -1 do F.darts[i] = nil end
end

local function sweepFx(dt)
    local function run(list, fn)
        local j = 1
        for i = 1, #list do
            local v = list[i]
            v.t = v.t + dt
            fn(v)
            if v.t < v.life then
                list[j] = v
                j = j + 1
            end
        end
        for i = #list, j, -1 do list[i] = nil end
    end
    run(F.parts, function(p)
        p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
        p.vy = p.vy + 700 * dt
    end)
    run(F.texts, function(t) t.y = t.y - 46 * dt end)
    if F.shake > 0 then F.shake = max(0, F.shake - dt * 50) end
end

local function openPick()
    local pool = {}
    for _, k in ipairs(PERKS) do
        if lv(k.id) < 3 and not (k.id == "iron" and lv("iron") >= 1) then pool[#pool + 1] = k end
    end
    local choices = {}
    for _ = 1, min(3, #pool) do
        local idx = math.random(1, #pool)
        choices[#choices + 1] = pool[idx]
        table.remove(pool, idx)
    end
    F.choices = choices
    F.phase, F.phaseT = "pick", 0
    G.minPressTime = G.t
    Sfx.Play("level", 0.8)
end

local function pickPerk(k)
    F.perks[k.id] = lv(k.id) + 1
    local p = F.p
    if k.id == "bone" then
        p.maxHp = p.maxHp + 25
        p.hp = min(p.maxHp, p.hp + 25)
    end
    p.hp = min(p.maxHp, p.hp + p.maxHp * 0.3)
    F.choices = nil
    F.stage = F.stage + 1
    Sfx.Play("pick", 0.8)
    spawnFoe(F.stage)
    G.minPressTime = G.t
end

function Fight.Update(rawDt, points)
    if not F then return end
    layoutButtons()
    if F.paused then return end
    if F.over then
        F.overT = F.overT + rawDt
        sweepFx(rawDt)
        return
    end
    if F.phase == "pick" then
        F.phaseT = F.phaseT + rawDt
        return
    end
    local held
    if LR_FightInput then held = LR_FightInput(F) or {} else held = readInput(points) end
    local pressed = {}
    for k, v in pairs(held) do
        if v and not F.prev[k] then pressed[k] = true end
    end
    F.prev = held
    F.held = held

    if F.stop > 0 then
        F.stop = F.stop - rawDt
        -- 顿帧期间仍然记住按键
        if pressed.atk then F.p.queued = true end
        return
    end
    local dt = min(rawDt, 0.05)
    if F.slow > 0 then
        F.slow = F.slow - rawDt
        dt = dt * 0.4
    end
    F.time = F.time + dt
    F.phaseT = F.phaseT + dt

    if F.phase == "intro" then
        if F.phaseT > 1.3 then F.phase, F.phaseT = "fight", 0 end
        sweepFx(dt)
        return
    end
    if F.phase == "win" then
        updatePlayer(dt, {}, {})
        F.foe.st = F.foe.st + dt
        sweepFx(dt)
        if F.phaseT > 1.5 then openPick() end
        return
    end

    updatePlayer(dt, held, pressed)
    updateFoe(dt)
    updateDarts(dt)
    -- 不能穿过对手、不能出场
    local p, e = F.p, F.foe
    if p.x > e.x - 62 then
        local mid = (p.x + e.x) * 0.5
        p.x = mid - 31
        e.x = mid + 31
    end
    p.x = G.clamp(p.x, 60, G.W - 130)
    e.x = G.clamp(e.x, 130, G.W - 60)
    if p.x > e.x - 62 then p.x = e.x - 62 end
    sweepFx(dt)
end

-- ---------------------------------------------------------------------------
-- 绘制：水墨剪影人物
-- ---------------------------------------------------------------------------
local function colA(c, a) return nvgRGBA(floor(c[1]), floor(c[2]), floor(c[3]), floor(max(0, min(255, a)))) end

--- pose: lean, sword(武器角度，0 向前，负数向上), step, alpha, trail = {a0, a1}, glow = {r,g,b} | nil
local function drawFighter(x, gy, facing, pose, style)
    local vg = G.vg
    local th = Theme.cur
    local fg = pose.flash and { 255, 255, 255 } or th.fg
    if pose.flash and th.light then fg = { 200, 60, 44 } end
    local al = (pose.alpha or 1) * 255
    local sc = style.scale or 1
    G.raw = true
    -- 影子
    nvgBeginPath(vg)
    nvgEllipse(vg, x, gy + 4, 54 * sc, 9)
    nvgFillColor(vg, colA(th.light and { 40, 36, 34 } or { 0, 0, 0 }, 70 * (pose.alpha or 1)))
    nvgFill(vg)

    nvgSave(vg)
    nvgTranslate(vg, x, gy + (pose.drop or 0))
    nvgScale(vg, facing * sc, sc)
    nvgRotate(vg, pose.tilt or 0)
    local lean = pose.lean or 0
    local hipX, hipY = -lean * 8, -74
    local neckX, neckY = lean * 34, -138
    local step = pose.step or 0
    nvgLineCap(vg, NVG_ROUND)
    nvgLineJoin(vg, NVG_ROUND)
    -- 披风
    local sway = sin(G.t * 3 + x * 0.01) * 6
    nvgBeginPath(vg)
    nvgMoveTo(vg, neckX - 4, neckY + 4)
    nvgQuadTo(vg, neckX - 46, neckY + 30, hipX - 52 - sway - lean * 30, hipY + 34)
    nvgLineTo(vg, hipX - 18, hipY + 44)
    nvgLineTo(vg, hipX + 14, hipY + 6)
    nvgClosePath(vg)
    nvgFillColor(vg, colA(style.color, al * 0.9))
    nvgFill(vg)
    -- 腿（大腿+小腿屈膝动态步态）
    local backFootX = -22 - step
    local frontFootX = 24 + step
    local kneeBend = 10 + abs(lean) * 14 + (step ~= 0 and 4 or 0)
    nvgBeginPath(vg)
    nvgMoveTo(vg, hipX - 4, hipY)
    nvgLineTo(vg, (hipX + backFootX) * 0.5 - 4, hipY * 0.5 - kneeBend * 0.3)
    nvgLineTo(vg, backFootX, 0)
    nvgMoveTo(vg, hipX + 4, hipY)
    nvgLineTo(vg, (hipX + frontFootX) * 0.5 + kneeBend * 0.6, hipY * 0.5 - kneeBend * 0.4)
    nvgLineTo(vg, frontFootX, 0)
    nvgStrokeColor(vg, colA(fg, al))
    nvgStrokeWidth(vg, 10.5)
    nvgStroke(vg)
    -- 躯干（袍）
    nvgBeginPath(vg)
    nvgMoveTo(vg, neckX - 14, neckY)
    nvgLineTo(vg, neckX + 14, neckY + 2)
    nvgLineTo(vg, hipX + 22, hipY + 26)
    nvgLineTo(vg, hipX - 22, hipY + 26)
    nvgClosePath(vg)
    nvgFillColor(vg, colA(fg, al))
    nvgFill(vg)
    -- 腰带
    G.line(hipX - 20, hipY + 4, hipX + 20, hipY + 6, colA(style.color, al), 6)
    -- 头
    local hx, hy = neckX + lean * 6, neckY - 20
    G.circle(hx, hy, 17, colA(fg, al))
    local hat = style.hat
    if hat == "douli" then
        nvgBeginPath(vg)
        nvgMoveTo(vg, hx - 40, hy - 6)
        nvgLineTo(vg, hx, hy - 34)
        nvgLineTo(vg, hx + 40, hy - 6)
        nvgClosePath(vg)
        nvgFillColor(vg, colA(style.color, al))
        nvgFill(vg)
    elseif hat == "band" then
        G.line(hx - 17, hy - 6, hx + 17, hy - 6, colA(style.color, al), 6)
        G.line(hx - 17, hy - 6, hx - 36 - sway, hy + 2, colA(style.color, al), 4)
    elseif hat == "mask" then
        G.rrect(hx - 4, hy - 4, 22, 12, 4, colA(style.color, al))
    elseif hat == "knot" then
        G.circle(hx - 4, hy - 20, 8, colA(fg, al))
        G.line(hx - 14, hy - 16, hx + 8, hy - 16, colA(style.color, al), 4)
    elseif hat == "crown" then
        nvgBeginPath(vg)
        nvgMoveTo(vg, hx - 16, hy - 12)
        nvgLineTo(vg, hx - 12, hy - 34)
        nvgLineTo(vg, hx - 2, hy - 20)
        nvgLineTo(vg, hx + 6, hy - 36)
        nvgLineTo(vg, hx + 14, hy - 12)
        nvgClosePath(vg)
        nvgFillColor(vg, colA(style.color, al))
        nvgFill(vg)
    end
    -- 手臂与兵器
    local sx, sy = neckX + 4, neckY + 12
    local ang = pose.sword or -0.5
    local reach = pose.reach or 30
    local handX, handY = sx + cos(ang * 0.55 + 0.25) * reach, sy + sin(ang * 0.55 + 0.25) * reach
    G.line(sx, sy, handX, handY, colA(fg, al), 9)
    local wl = ({ sword = 84, blade = 78, daggers = 46, hammer = 80, spear = 132 })[style.weapon] or 80
    local tipX, tipY = handX + cos(ang) * wl, handY + sin(ang) * wl
    if pose.trail then
        local a0, a1 = pose.trail[1], pose.trail[2]
        local ta = pose.trailA or 1
        local tc = pose.glow or th.accent
        -- 双层月牙剑气：外层染光 + 锋刃亮白弧
        nvgBeginPath(vg)
        nvgMoveTo(vg, handX + cos(a0) * 24, handY + sin(a0) * 24)
        nvgArc(vg, handX, handY, wl + 14, a0, a1, a1 > a0 and NVG_CW or NVG_CCW)
        nvgLineTo(vg, handX + cos(a1) * 24, handY + sin(a1) * 24)
        nvgClosePath(vg)
        nvgFillColor(vg, colA(tc, 145 * ta))
        nvgFill(vg)
        nvgBeginPath(vg)
        nvgArc(vg, handX, handY, wl + 10, a0, a1, a1 > a0 and NVG_CW or NVG_CCW)
        nvgStrokeColor(vg, colA({ 255, 252, 235 }, 225 * ta))
        nvgStrokeWidth(vg, 4.5)
        nvgStroke(vg)
    end
    local wc = pose.glow or fg
    if pose.glow then
        nvgBeginPath(vg)
        nvgCircle(vg, tipX, tipY, 46)
        nvgFillPaint(vg, nvgRadialGradient(vg, tipX, tipY, 2, 46, colA(pose.glow, 200), colA(pose.glow, 0)))
        nvgFill(vg)
    end
    if style.weapon == "hammer" then
        G.line(handX, handY, tipX, tipY, colA(fg, al), 7)
        G.circle(tipX, tipY, 22, colA(wc, al))
    elseif style.weapon == "spear" then
        G.line(handX - cos(ang) * 30, handY - sin(ang) * 30, tipX, tipY, colA(fg, al), 5)
        G.circle(tipX, tipY, 7, colA(wc, al))
    elseif style.weapon == "daggers" then
        G.line(handX, handY, tipX, tipY, colA(wc, al), 6)
        G.line(sx - 6, sy + 6, sx + 18 + cos(ang + 0.5) * 40, sy + 22 + sin(ang + 0.5) * 40, colA(wc, al), 6)
    else
        G.line(handX, handY, tipX, tipY, colA(wc, al), style.weapon == "blade" and 9 or 6)
        G.line(handX - sin(ang) * 9, handY + cos(ang) * 9, handX + sin(ang) * 9, handY - cos(ang) * 9, colA(style.color, al), 5)
    end
    if pose.guard then
        nvgBeginPath(vg)
        nvgArc(vg, 30, -100, 66, -1.1, 1.1, NVG_CW)
        nvgStrokeColor(vg, colA(th.accent, 150 + 80 * sin(G.t * 16)))
        nvgStrokeWidth(vg, 5)
        nvgStroke(vg)
    end
    nvgRestore(vg)
    G.raw = false
end

local PLAYER_STYLE = { color = { 190, 50, 38 }, hat = "douli", weapon = "sword" }

local function playerPose(p)
    local pose = { lean = 0, sword = -0.5 + sin(p.t * 2) * 0.05, step = 0 }
    local s = p.state
    if s == "walk" then
        pose.step = sin(p.t * 14) * 12
    elseif s == "atk" then
        local a = ATK[min(p.combo, 3)]
        local u = p.st / a.dur
        local w = a.hitAt / a.dur
        if p.combo == 1 then
            if u < w then pose.sword = G.lerp(-0.5, -2.1, u / w) else
                pose.sword = G.lerp(-2.1, 0.8, min(1, (u - w) / 0.2))
                pose.trail = { -2.1, pose.sword }
            end
        elseif p.combo == 2 then
            if u < w then pose.sword = G.lerp(0.8, 1.2, u / w) else
                pose.sword = G.lerp(1.2, -1.8, min(1, (u - w) / 0.2))
                pose.trail = { 1.2, pose.sword }
            end
        else
            pose.sword = 0
            pose.reach = u < w and G.lerp(10, 20, u / w) or 52
            if u >= w then pose.trail = { -0.25, 0.25 } end
        end
        pose.trailA = max(0, 1 - (u - w) / 0.5)
        if p.counterHit then pose.glow = { 255, 224, 120 } end
        pose.lean = p.counterHit and 0.72 or 0.5
        pose.step = p.counterHit and 22 or 14
    elseif s == "block" then
        pose.sword = -1.45
        pose.reach = 40
        pose.guard = true
        pose.lean = -0.1
    elseif s == "dodge" then
        pose.lean = -0.5 * p.dodgeDir * -1
        pose.alpha = 0.55
        pose.step = 16
    elseif s == "hurt" then
        pose.lean = -0.6
        pose.sword = 0.9
    elseif s == "ult" then
        pose.sword = 0
        pose.reach = 52
        pose.lean = 0.8
        pose.trail = { -0.5, 0.5 }
        pose.glow = { 255, 230, 130 }
    elseif s == "dead" then
        pose.tilt = -1.2 * min(1, p.st * 2)
        pose.drop = 10
        pose.sword = 1.2
    end
    if p.flash > 0 then pose.flash = true end
    return pose
end

local function foePose(e)
    local pose = { lean = 0, sword = -0.6 + sin(e.t * 2.4) * 0.06, step = 0 }
    local s = e.state
    local m = e.move
    if s == "approach" and e.walking then
        pose.step = sin(e.t * 12) * 11
    elseif s == "windup" and m then
        local u = e.st / e.windupDur
        pose.sword = G.lerp(-0.6, -2.3, min(1, u * 1.6)) + sin(e.t * 50) * 0.04 * u
        pose.lean = -0.25 * u
        pose.glow = m.kind == "red" and { 255, 70, 60 } or { 255, 255, 255 }
        if m.kind == "dart" then
            pose.sword = -1.0
            pose.reach = 14
        end
    elseif s == "strike" and m then
        if m.kind == "dart" then
            pose.sword = -0.1
            pose.reach = 46
        else
            local u = 1 - max(0, e.strikeT) / 0.16
            pose.sword = G.lerp(-2.3, 0.9, u)
            pose.trail = { -2.3, pose.sword }
            pose.trailA = 1
            pose.glow = m.kind == "red" and { 255, 70, 60 } or nil
        end
        pose.lean = 0.5
        pose.step = 14
    elseif s == "recover" then
        pose.sword = 0.9
        pose.lean = 0.3
    elseif s == "stagger" then
        pose.lean = -0.5 + sin(e.t * 18) * 0.08
        pose.sword = 1.3
    elseif s == "dead" then
        pose.tilt = -1.3 * min(1, e.st * 2.2)
        pose.drop = 12
        pose.alpha = max(0, 1 - e.st * 0.7)
        pose.sword = 1.2
    end
    if e.flash > 0 then pose.flash = true end
    return pose
end

local function bar(x, y, w, h, ratio, c, rightAlign)
    G.rrect(x, y, w, h, h / 2, nvgRGBA(0, 0, 0, 120), nvgRGBA(255, 255, 255, 60), 1.5)
    local fw = max(h, w * G.clamp(ratio, 0, 1))
    G.raw = true
    G.rrect(rightAlign and (x + w - fw) or x, y, fw, h, h / 2, colA(c, 255))
    G.raw = false
end

local function drawButtons()
    local th = Theme.cur
    local p = F.p
    G.raw = true
    for name, b in pairs(BTN) do
        local held = F.held[name]
        local ready = true
        if name == "ult" then ready = p.en >= 100 end
        if name == "dge" then ready = p.dodgeCd <= 0 end
        local a = ready and 1 or 0.4
        local c = (name == "atk" or (name == "ult" and ready)) and th.accent or th.fg
        nvgBeginPath(G.vg)
        nvgCircle(G.vg, b.x, b.y, b.r)
        nvgFillColor(G.vg, colA(th.paper, held and 250 or 170))
        nvgFill(G.vg)
        nvgStrokeColor(G.vg, colA(c, 230 * a))
        nvgStrokeWidth(G.vg, held and 6 or 3.5)
        nvgStroke(G.vg)
        if name == "ult" then
            nvgBeginPath(G.vg)
            nvgArc(G.vg, b.x, b.y, b.r - 8, -pi / 2, -pi / 2 + pi * 2 * p.en / 100, NVG_CW)
            nvgStrokeColor(G.vg, colA(th.accent, 255))
            nvgStrokeWidth(G.vg, 6)
            nvgStroke(G.vg)
            if ready then
                nvgBeginPath(G.vg)
                nvgCircle(G.vg, b.x, b.y, b.r + 8 + 4 * sin(G.t * 8))
                nvgStrokeColor(G.vg, colA(th.accent, 160))
                nvgStrokeWidth(G.vg, 3)
                nvgStroke(G.vg)
            end
        end
        if name == "left" or name == "right" then
            local dir = name == "left" and -1 or 1
            nvgBeginPath(G.vg)
            nvgMoveTo(G.vg, b.x + dir * 24, b.y)
            nvgLineTo(G.vg, b.x - dir * 14, b.y - 24)
            nvgLineTo(G.vg, b.x - dir * 14, b.y + 24)
            nvgClosePath(G.vg)
            nvgFillColor(G.vg, colA(c, 255 * a))
            nvgFill(G.vg)
        else
            nvgFontFace(G.vg, "sans")
            nvgFontSize(G.vg, b.r * 0.82)
            nvgTextAlign(G.vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgFillColor(G.vg, colA(c, 255 * a))
            nvgText(G.vg, b.x, b.y, b.label, nil)
        end
        if b.key then
            nvgFontFace(G.vg, "sans")
            nvgFontSize(G.vg, 15)
            nvgTextAlign(G.vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgFillColor(G.vg, colA(c, 165 * a))
            nvgText(G.vg, b.x, b.y + b.r + (name == "ult" and 13 or -14), b.key, nil)
        end
    end
    G.raw = false
end

local function drawPick()
    local W, H = G.W, G.H
    G.dim(170)
    G.text("悟得一门心法", W / 2, H * 0.5 - 300, 46, nvgRGBA(255, 236, 190, 255))
    G.text("气血已回复三成", W / 2, H * 0.5 - 252, 22, nvgRGBA(190, 205, 240, 230))
    local cw, ch = min(W - 80, 600), 144
    local p = G.ptr
    for i, k in ipairs(F.choices) do
        local x, y = W / 2 - cw / 2, H * 0.5 - 210 + (i - 1) * (ch + 20)
        local hover = G.inRect(p.x, p.y, x, y, cw, ch)
        local held = hover and p.down and p.pressTime >= G.minPressTime
        local cur = lv(k.id)
        G.rrect(x, y, cw, ch, 22, nvgRGBA(18, 24, 48, 240), G.col(k.color, held and 255 or 170), held and 4 or 2)
        G.circle(x + 70, y + ch / 2, 38, nvgRGBA(10, 14, 30, 255))
        G.ring(x + 70, y + ch / 2, 38, G.col(k.color, 255), 3)
        G.text(k.icon, x + 70, y + ch / 2 - 2, 40, G.col(k.color, 255), "c", false)
        G.text(k.name, x + 130, y + 40, 32, nvgRGBA(255, 248, 230, 255), "l")
        G.text(cur == 0 and "新" or ("第 " .. (cur + 1) .. " 层"), x + cw - 24, y + 40, 22, G.col(k.color, 255), "r")
        G.textBox(k.desc, x + 130, y + 66, cw - 154, 23, nvgRGBA(205, 215, 240, 255), "lt")
        if F.phaseT > 0.3 and not G.uiBlocked and p.released and hover and G.inRect(p.px, p.py, x, y, cw, ch) and p.pressTime >= G.minPressTime then
            G.uiBlocked = true
            pickPerk(k)
            return
        end
    end
end

local function drawOver()
    local W, H = G.W, G.H
    G.dim(190 * min(1, F.overT / 0.6))
    if F.overT < 0.7 then return nil end
    local cy = H * 0.5
    G.text("败", W / 2, cy - 320, 110, nvgRGBA(255, 190, 150, 255))
    G.text("止步第 " .. F.stage .. " 关 · " .. F.foe.def.name, W / 2, cy - 236, 26, nvgRGBA(190, 205, 240, 230))
    local pw = min(W - 100, 520)
    local px, py = W / 2 - pw / 2, cy - 190
    G.rrect(px, py, pw, 290, 24, nvgRGBA(16, 22, 46, 235), nvgRGBA(255, 214, 130, 120), 2)
    G.text(tostring(F.score), W / 2, py + 58, 68, nvgRGBA(255, 244, 214, 255))
    G.text(F.newBest and "新纪录！" or ("最高 " .. (Save.data.best.fight or 0)), W / 2, py + 108, 22, nvgRGBA(255, 214, 130, 230))
    local function row(label, value, y)
        G.text(label, px + 40, y, 25, nvgRGBA(190, 205, 240, 255), "l")
        G.text(value, px + pw - 40, y, 27, nvgRGBA(255, 244, 214, 255), "r")
    end
    row("弹反", tostring(F.parries), py + 156)
    row("见切", tostring(F.dodges), py + 198)
    row("获得萤晶", "+" .. F.crystals .. " · 段位 +" .. (F.rankGain or 0), py + 240)
    if F.newGoals and #F.newGoals > 0 then
        G.text("手记达成「" .. F.newGoals[1].name .. "」 +" .. F.goalReward .. " 萤晶", W / 2, py + 312, 23, nvgRGBA(255, 226, 140, 240))
    else
        G.text("白光可挡，红光必闪；弹反之后是最好的出手时机", W / 2, py + 312, 21, nvgRGBA(200, 255, 170, 230))
    end
    local bw = (pw - 20) / 2
    local action = nil
    if G.button("再战", px, py + 350, bw, 84, { color = { 255, 200, 110 } }) then action = "retry" end
    if G.button("返回", px + bw + 20, py + 350, bw, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "menu" end
    return action
end

function Fight.Draw()
    if not F then return nil end
    local vg = G.vg
    local W, H = G.W, G.H
    local gy = groundY()
    local th = Theme.cur
    layoutButtons()
    nvgSave(vg)
    if F.shake > 0 then nvgTranslate(vg, (math.random() - 0.5) * F.shake, (math.random() - 0.5) * F.shake) end
    Theme.Background(W / 2, gy - 40)
    -- 擂台地面：一笔横墨
    G.raw = true
    nvgBeginPath(vg)
    nvgMoveTo(vg, 20, gy + 8)
    nvgQuadTo(vg, W / 2, gy + 2, W - 20, gy + 10)
    nvgStrokeColor(vg, colA(th.fg, 200))
    nvgStrokeWidth(vg, 7)
    nvgLineCap(vg, NVG_ROUND)
    nvgStroke(vg)
    nvgBeginPath(vg)
    nvgRect(vg, 0, gy + 10, W, 150)
    nvgFillPaint(vg, nvgLinearGradient(vg, 0, gy + 10, 0, gy + 160, colA(th.fg, 46), colA(th.fg, 0)))
    nvgFill(vg)
    G.raw = false

    local p, e = F.p, F.foe
    -- 红招的范围预警
    if e.state == "windup" and e.move and e.move.kind == "red" then
        local u = min(1, e.st / e.windupDur)
        local reach = e.move.range + (e.move.lunge or 0) + 24
        G.raw = true
        G.rrect(e.x - reach, gy - 8, reach, 26, 8, colA({ 255, 70, 60 }, 55 + 75 * u), colA({ 255, 90, 80 }, 180 + 70 * u), 2)
        G.rrect(e.x - reach * u, gy + 10, reach * u, 8, 4, colA({ 255, 80, 70 }, 220))
        G.raw = false
    end
    local es = { color = e.def.color, hat = e.def.hat, weapon = e.def.weapon, scale = e.def.scale }
    drawFighter(e.x, gy, -1, foePose(e), es)
    if p.state == "dodge" then
        local gp = playerPose(p)
        gp.alpha = 0.22
        drawFighter(p.x - p.dodgeDir * 46, gy, 1, gp, PLAYER_STYLE)
        drawFighter(p.x - p.dodgeDir * 92, gy, 1, gp, PLAYER_STYLE)
    end
    drawFighter(p.x, gy, 1, playerPose(p), PLAYER_STYLE)

    -- 绝 · 一线天 横贯剑光
    if F.ultBeamT and F.ultBeamT > 0 then
        local k = F.ultBeamT / 0.42
        G.raw = true
        G.line(16, gy - 112, W - 16, gy - 112, colA({ 255, 232, 130 }, 240 * k), 14 * k)
        G.line(16, gy - 112, W - 16, gy - 112, colA({ 255, 255, 245 }, 255 * k), 5 * k)
        G.raw = false
    end

    -- 头顶的招式提示
    if e.state == "windup" and e.move then
        local red = e.move.kind == "red"
        local y = gy - 230 * (e.def.scale or 1)
        G.raw = true
        local c = red and { 255, 70, 60 } or (th.light and { 30, 28, 32 } or { 255, 255, 255 })
        G.circle(e.x, y, 26 + 3 * sin(G.t * 24), colA(c, 60))
        nvgFontFace(vg, "sans")
        nvgFontSize(vg, 40)
        nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgFillColor(vg, colA(c, 255))
        nvgText(vg, e.x, y, red and "闪" or (e.move.kind == "dart" and "镖" or "挡"), nil)
        G.raw = false
    elseif e.state == "stagger" then
        G.text("破绽", e.x, gy - 230 * (e.def.scale or 1), 30, nvgRGBA(255, 220, 110, 200 + 55 * sin(G.t * 14)))
    end
    -- 暗器与剑气
    G.raw = true
    for _, d in ipairs(F.darts) do
        if d.wave then
            nvgBeginPath(vg)
            nvgArc(vg, d.x - 20, d.y, 40, -0.9, 0.9, NVG_CW)
            nvgStrokeColor(vg, colA(th.accent, 230))
            nvgStrokeWidth(vg, 6)
            nvgStroke(vg)
        else
            local c = d.reflected and th.accent or th.fg
            G.line(d.x - 16, d.y, d.x + 16, d.y, colA(c, 255), 5)
            G.line(d.x, d.y, d.x - (d.v > 0 and 46 or -46), d.y, colA(c, 90), 3)
        end
    end
    for _, pt in ipairs(F.parts) do
        local k = 1 - pt.t / pt.life
        G.circle(pt.x, pt.y, pt.r * k + 0.5, colA(pt.c, 255 * k))
    end
    G.raw = false
    for _, t in ipairs(F.texts) do
        local k = t.t / t.life
        local a = k < 0.7 and 255 or 255 * (1 - (k - 0.7) / 0.3)
        G.raw = true
        nvgFontFace(vg, "sans")
        nvgFontSize(vg, t.size * (1 + 0.4 * max(0, 1 - t.t * 8)))
        nvgTextAlign(vg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        local tc = t.c
        if th.light then tc = { t.c[1] * 0.62, t.c[2] * 0.42, t.c[3] * 0.34 } end
        nvgFillColor(vg, colA(tc, a))
        nvgText(vg, t.x, t.y, t.str, nil)
        G.raw = false
    end
    nvgRestore(vg)

    -- HUD
    local top = 30 + G.safeTop
    local bw = W * 0.5 - 80
    bar(24, top + 30, bw, 20, p.hp / p.maxHp, { 110, 200, 130 })
    bar(24, top + 58, bw * 0.7, 10, p.en / 100, th.accent)
    G.text("无名剑客  " .. floor(p.hp + 0.5), 28, top + 10, 21, nvgRGBA(235, 240, 255, 255), "l")
    bar(W - 24 - bw, top + 30, bw, 20, e.hp / e.maxHp, e.def.color, true)
    G.text(e.def.name, W - 28, top + 10, 21, nvgRGBA(235, 240, 255, 255), "r")
    G.text("第 " .. F.stage .. " 关", W / 2, top + 96, 24, nvgRGBA(200, 212, 245, 255))
    G.text(tostring(F.score), W / 2, top + 132, 34, nvgRGBA(255, 244, 214, 255))
    -- 已悟心法
    local n = 0
    for _, k in ipairs(PERKS) do
        local l = F.perks[k.id]
        if l then
            local x, y = 40 + n * 50, top + 104
            G.circle(x, y, 19, nvgRGBA(14, 20, 40, 210))
            G.ring(x, y, 19, G.col(k.color, 200), 2)
            G.text(k.icon, x, y - 1, 20, G.col(k.color, 255), "c", false)
            if l > 1 then G.text(tostring(l), x + 15, y + 15, 16, nvgRGBA(255, 255, 255, 255), "c", false) end
            n = n + 1
            if n >= 5 then break end
        end
    end

    if F.phase == "intro" then
        local a = min(1, F.phaseT * 3) * min(1, (1.3 - F.phaseT) * 3)
        G.text("第 " .. F.stage .. " 关", W / 2, H * 0.24, 34, G.rgba(200, 212, 245, 255 * a))
        G.text(e.def.name, W / 2, H * 0.24 + 60, 68, G.rgba(255, 236, 190, 255 * a))
    end
    if F.hint and F.phase == "fight" and F.stage == 1 then
        local y = min(gy + 110, H - G.safeBottom - 410)
        G.rrect(W / 2 - 300, y - 30, 600, 60, 30, nvgRGBA(10, 14, 30, 190), nvgRGBA(255, 214, 130, 120), 1.5)
        G.text("头顶亮「挡」就按住挡，卡准就是弹反；亮「闪」必须闪开", W / 2, y, 21, nvgRGBA(255, 240, 210, 255))
    end

    local action = nil
    if not F.over and F.phase ~= "pick" then drawButtons() end
    if F.over then
        action = drawOver()
    elseif F.phase == "pick" then
        drawPick()
    elseif F.paused then
        G.dim(185)
        G.text("暂停", W / 2, H * 0.5 - 240, 60, nvgRGBA(255, 236, 190, 255))
        local w2 = min(W - 160, 420)
        local x, y = W / 2 - w2 / 2, H * 0.5 - 160
        if G.button("继续", x, y, w2, 84) then action = "resume" end
        if G.button("重新开始", x, y + 104, w2, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "retry" end
        if G.button("返回主菜单", x, y + 208, w2, 84, { ghost = true, color = { 170, 190, 240 } }) then action = "menu" end
        if G.button("音效：" .. (Save.data.sound and "开" or "关"), x, y + 324, w2 / 2 - 10, 70, { ghost = true, size = 24, color = { 200, 255, 160 } }) then action = "sound" end
        if G.button("音乐：" .. (Save.data.music and "开" or "关"), x + w2 / 2 + 10, y + 324, w2 / 2 - 10, 70, { ghost = true, size = 24, color = { 200, 255, 160 } }) then action = "music" end
    else
        if G.button("II", W / 2 - 30, top + 160, 60, 50, { ghost = true, size = 22, color = { 200, 212, 245 }, radius = 14 }) then action = "pause" end
    end
    return action
end

function Fight.SetPaused(v)
    if F and not F.over and F.phase ~= "pick" then
        F.paused = v
        G.minPressTime = G.t
    end
end

return Fight
