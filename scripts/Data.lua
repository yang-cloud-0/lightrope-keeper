-- Data.lua  游戏静态数据：暗影、祝福、灯笼、波次、每日词条
local Data = {}

Data.TITLE = "光绳守夜人"
Data.VERSION = "0.2.0"

-- 暗影（敌人）定义。speed 单位：设计像素/秒
Data.ENEMIES = {
    wisp     = { name = "游影", r = 22, hp = 1,   speed = 46, dmg = 1, motes = 1, score = 10, color = { 120, 150, 255 } },
    dart     = { name = "疾影", r = 17, hp = 1,   speed = 96, dmg = 1, motes = 1, score = 15, color = { 120, 255, 220 } },
    brute    = { name = "厚影", r = 36, hp = 4,   speed = 30, dmg = 2, motes = 3, score = 40, color = { 190, 130, 255 } },
    splitter = { name = "裂影", r = 27, hp = 2,   speed = 42, dmg = 1, motes = 2, score = 25, color = { 255, 150, 220 } },
    mini     = { name = "碎影", r = 14, hp = 1,   speed = 70, dmg = 1, motes = 1, score = 8,  color = { 255, 170, 230 } },
    cutter   = { name = "剪影", r = 19, hp = 1,   speed = 105, dmg = 1, motes = 2, score = 30, color = { 255, 90, 90 } },
    shell    = { name = "甲影", r = 28, hp = 3,   speed = 34, dmg = 2, motes = 3, score = 45, color = { 150, 200, 255 } },
    bomber   = { name = "爆影", r = 24, hp = 2,   speed = 40, dmg = 2, motes = 2, score = 30, color = { 255, 170, 80 } },
    phantom  = { name = "隐影", r = 22, hp = 2,   speed = 52, dmg = 1, motes = 2, score = 35, color = { 170, 255, 170 } },
    boss     = { name = "夜魇", r = 70, hp = 60,  speed = 13, dmg = 5, motes = 20, score = 800, color = { 255, 80, 140 } },
}

-- 图鉴/提示文案
Data.ENEMY_TIPS = {
    wisp = "最普通的暗影，慢慢飘向灯笼。",
    dart = "速度很快，蛇形前进。",
    brute = "皮糙肉厚，需要小圈或多次封印。",
    splitter = "被击破后分裂成两只碎影。",
    cutter = "会冲向光绳并把它剪断！先下手为强。",
    shell = "外壳只有足够小的圈（聚光）才能击穿。",
    bomber = "被击破时爆炸，会波及周围暗影。",
    phantom = "时隐时现，隐身时无法被封印。",
    boss = "夜的尽头。会召唤暗影并冲撞。",
}

-- 祝福（局内升级），每项最多 3 级
Data.UPGRADES = {
    { id = "rope",   name = "长绳",   icon = "绳", color = { 255, 214, 120 }, desc = { "光绳长度 +22%", "光绳长度 +44%", "光绳长度 +66%" } },
    { id = "swift",  name = "迅光",   icon = "迅", color = { 140, 230, 255 }, desc = { "光点移动速度 +18%", "光点移动速度 +36%", "光点移动速度 +54%" } },
    { id = "power",  name = "炽光",   icon = "炽", color = { 255, 150, 90 },  desc = { "封印伤害 +0.5", "封印伤害 +1", "封印伤害 +1.5" } },
    { id = "focus",  name = "聚光",   icon = "聚", color = { 255, 240, 160 }, desc = { "小圈伤害倍率上限 +0.5", "小圈伤害倍率上限 +1", "小圈伤害倍率上限 +1.5" } },
    { id = "round",  name = "圆满",   icon = "圆", color = { 180, 255, 200 }, desc = { "画得够圆时额外 +25% 伤害", "画得够圆时额外 +50% 伤害", "画得够圆时额外 +75% 伤害" } },
    { id = "burn",   name = "余烬",   icon = "烬", color = { 255, 120, 70 },  desc = { "封印处燃烧 2.5 秒，每秒 1 伤害", "燃烧每秒 2 伤害", "燃烧每秒 3 伤害" } },
    { id = "echo",   name = "回响",   icon = "响", color = { 190, 170, 255 }, desc = { "0.6 秒后同一圈再封印一次（40% 伤害）", "回响伤害 70%", "回响伤害 100%" } },
    { id = "chain",  name = "雷链",   icon = "雷", color = { 150, 200, 255 }, desc = { "每只被封印的暗影向圈外最近目标放电（1 伤害）", "放电 1.5 伤害", "放电 2 伤害，并可弹射一次" } },
    { id = "frost",  name = "霜缚",   icon = "霜", color = { 170, 230, 255 }, desc = { "圈内幸存的暗影减速 50%，持续 2 秒", "减速持续 3.5 秒", "减速持续 5 秒" } },
    { id = "crit",   name = "灵闪",   icon = "闪", color = { 255, 230, 110 }, desc = { "封印有 15% 几率双倍伤害", "30% 几率双倍伤害", "45% 几率双倍伤害" } },
    { id = "wick",   name = "灯芯",   icon = "芯", color = { 255, 190, 130 }, desc = { "灯火上限 +1，并回复 1 点", "灯火上限 +1，并回复 1 点", "灯火上限 +1，并回复 1 点" } },
    { id = "pulse",  name = "守护脉冲", icon = "护", color = { 255, 220, 150 }, desc = { "灯笼每 9 秒释放一次冲击波", "每 7 秒释放一次冲击波", "每 5 秒释放一次冲击波" } },
    { id = "magnet", name = "引萤",   icon = "引", color = { 200, 255, 140 }, desc = { "萤火拾取范围 +60%", "萤火拾取范围 +120%", "萤火拾取范围 +180%" } },
    { id = "tough",  name = "韧绳",   icon = "韧", color = { 230, 200, 150 }, desc = { "每 8 秒抵挡一次剪断", "每 5 秒抵挡一次剪断", "每 3 秒抵挡一次剪断" } },
    { id = "sear",   name = "灼绳",   icon = "灼", color = { 255, 160, 110 }, desc = { "触碰光绳的暗影每秒受到 1 伤害", "触碰光绳每秒 2 伤害", "触碰光绳每秒 3 伤害" } },
    { id = "nova",   name = "爆散",   icon = "散", color = { 255, 130, 170 }, desc = { "被封印击破的暗影爆开，波及周围（0.5 伤害）", "爆散伤害 1", "爆散伤害 1.5" } },
    { id = "greed",  name = "贪萤",   icon = "萤", color = { 210, 255, 120 }, desc = { "萤火掉落 +30%", "萤火掉落 +60%", "萤火掉落 +90%" } },
    { id = "mend",   name = "回春",   icon = "春", color = { 150, 255, 170 }, desc = { "每清完 3 波回复 1 点灯火", "每清完 2 波回复 1 点灯火", "每清完 1 波回复 1 点灯火" } },
}
Data.UPGRADE_BY_ID = {}
for _, u in ipairs(Data.UPGRADES) do Data.UPGRADE_BY_ID[u.id] = u end
Data.UPGRADE_MAX = 3

-- 灯笼（局外解锁，开局特性）
Data.LANTERNS = {
    { id = "plain",  name = "素纸灯", cost = 0,   color = { 255, 200, 110 }, desc = "没有特别之处，胜在顺手。" },
    { id = "ever",   name = "长明灯", cost = 60,  color = { 255, 150, 90 },  desc = "灯火上限 +2。" },
    { id = "firefly", name = "流萤灯", cost = 140, color = { 190, 255, 130 }, desc = "光绳 +20%，光点速度 +12%。" },
    { id = "thunder", name = "引雷灯", cost = 240, color = { 150, 200, 255 }, desc = "开局自带 雷链 与 灵闪 各 1 级。" },
    { id = "glass",  name = "琉璃灯", cost = 360, color = { 220, 180, 255 }, desc = "每次祝福多一个选项，但灯火上限 -1。" },
}
Data.LANTERN_BY_ID = {}
for _, l in ipairs(Data.LANTERNS) do Data.LANTERN_BY_ID[l.id] = l end

-- 每日一夜的词条
Data.MODIFIERS = {
    { id = "short",  name = "短绳之夜", desc = "光绳 -25%，萤火 +60%" },
    { id = "fast",   name = "疾风之夜", desc = "暗影移动 +25%" },
    { id = "thick",  name = "浓雾之夜", desc = "暗影生命 +1，封印伤害 +0.5" },
    { id = "frail",  name = "残烛之夜", desc = "灯火上限只有 3，但祝福多一个选项" },
    { id = "swarm",  name = "群影之夜", desc = "暗影数量 +35%，萤火 +40%" },
    { id = "scissor", name = "剪影之夜", desc = "每一波都混入剪影" },
}

-- 守夜模式：12 波。每项 {type, count, gap(出生间隔秒), at(起始秒)}
Data.CAMPAIGN_WAVES = {
    { { "wisp", 5, 1.6, 0 } },
    { { "wisp", 6, 1.3, 0 }, { "dart", 3, 1.6, 4 } },
    { { "wisp", 6, 1.1, 0 }, { "brute", 2, 4.0, 2 }, { "dart", 3, 1.4, 7 } },
    { { "splitter", 4, 2.2, 0 }, { "wisp", 8, 1.0, 1 }, { "cutter", 1, 1, 8 } },
    { { "dart", 8, 0.9, 0 }, { "cutter", 2, 5.0, 3 }, { "brute", 2, 4.0, 5 } },
    { { "shell", 3, 3.5, 0 }, { "wisp", 10, 0.9, 1 }, { "splitter", 3, 2.5, 6 } },
    { { "bomber", 4, 2.6, 0 }, { "wisp", 10, 0.8, 0 }, { "dart", 6, 1.0, 6 }, { "cutter", 2, 4.0, 5 } },
    { { "phantom", 5, 2.2, 0 }, { "brute", 3, 3.5, 2 }, { "splitter", 4, 2.0, 6 }, { "wisp", 8, 0.8, 9 } },
    { { "shell", 4, 3.0, 0 }, { "bomber", 4, 2.5, 2 }, { "dart", 10, 0.8, 4 }, { "cutter", 3, 3.5, 3 } },
    { { "phantom", 6, 1.8, 0 }, { "splitter", 6, 1.8, 2 }, { "brute", 4, 3.0, 4 }, { "wisp", 12, 0.7, 8 } },
    { { "shell", 5, 2.6, 0 }, { "bomber", 6, 2.0, 1 }, { "cutter", 4, 3.0, 3 }, { "phantom", 5, 2.0, 8 }, { "dart", 12, 0.7, 10 } },
    { { "boss", 1, 1, 1.5 }, { "wisp", 8, 2.0, 4 }, { "dart", 6, 3.0, 10 }, { "splitter", 4, 5.0, 16 }, { "cutter", 3, 8.0, 12 } },
}

-- 无尽模式：按波次解锁的暗影与预算花费
Data.ENDLESS_POOL = {
    { type = "wisp",     cost = 1.0, from = 1 },
    { type = "dart",     cost = 1.4, from = 2 },
    { type = "brute",    cost = 3.0, from = 3 },
    { type = "splitter", cost = 2.4, from = 4 },
    { type = "cutter",   cost = 2.6, from = 4 },
    { type = "shell",    cost = 3.2, from = 6 },
    { type = "bomber",   cost = 2.4, from = 7 },
    { type = "phantom",  cost = 2.6, from = 8 },
}

Data.TIPS = {
    "圈越小，伤害倍率越高。",
    "画得越圆，还有额外的“圆满”加成。",
    "一圈同时封印 3 只以上，会有连封奖励。",
    "红色的剪影会剪断光绳，优先处理。",
    "甲影的外壳只怕小圈。",
    "把爆影和一群暗影圈在一起，一石多鸟。",
    "松开手指光绳会消散，可以借此瞬移到别处。",
    "萤火不仅是经验，也会攒成萤晶用来解锁新灯笼。",
}

return Data
