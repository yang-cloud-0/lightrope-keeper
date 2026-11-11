-- Sfx.lua  音效与背景音乐
local Sfx = {}

---@type Scene
local scene_ = nil
local sources_ = {}
local next_ = 1
---@type SoundSource
local musicSource_ = nil
local sounds_ = {}
local lastPlay_ = {}

Sfx.enabled = true
Sfx.musicEnabled = true

local FILES = {
    click = "audio/sfx/click.ogg",
    back = "audio/sfx/back.ogg",
    seal = "audio/sfx/seal.wav",
    sealBig = "audio/sfx/seal_big.wav",
    empty = "audio/sfx/empty.wav",
    pop = "audio/sfx/pop.wav",
    mote = "audio/sfx/mote.wav",
    hurt = "audio/sfx/hurt.wav",
    cut = "audio/sfx/cut.wav",
    level = "audio/sfx/level.wav",
    pick = "audio/sfx/pick.ogg",
    wave = "audio/sfx/wave.wav",
    boom = "audio/sfx/boom.wav",
    zap = "audio/sfx/zap.wav",
    clink = "audio/sfx/clink.wav",
    win = "audio/sfx/win.wav",
    lose = "audio/sfx/lose.wav",
    buy = "audio/sfx/buy.ogg",
    swing = "audio/sfx/swing.wav",
    dodge = "audio/sfx/dodge.wav",
    clang = "audio/sfx/clang.wav",
    parry = "audio/sfx/parry.wav",
    hit = "audio/sfx/hit.wav",
    heavy = "audio/sfx/heavy.wav",
    ult = "audio/sfx/ult.wav",
    tok = "audio/sfx/tok.wav",
}
local MUSIC = "audio/music/night_loop.ogg"

function Sfx.Init()
    scene_ = Scene()
    for i = 1, 10 do
        local node = scene_:CreateChild("Sfx" .. i)
        local src = node:CreateComponent("SoundSource") --[[@as SoundSource]]
        src:SetSoundType(SOUND_EFFECT)
        sources_[i] = src
    end
    local mnode = scene_:CreateChild("Music")
    musicSource_ = mnode:CreateComponent("SoundSource") --[[@as SoundSource]]
    musicSource_:SetSoundType(SOUND_MUSIC)
    for name, path in pairs(FILES) do
        local s = cache:GetResource("Sound", path)
        if s then sounds_[name] = s else print("[Sfx] missing sound: " .. path) end
    end
end

--- 播放音效。pitch 为倍率（1 = 原速）
function Sfx.Play(name, gain, pitch)
    if not Sfx.enabled then return end
    local s = sounds_[name]
    if not s then return end
    local now = time:GetElapsedTime()
    if lastPlay_[name] and now - lastPlay_[name] < 0.04 then return end
    lastPlay_[name] = now
    local src = sources_[next_]
    next_ = next_ % #sources_ + 1
    local freq = 0
    if pitch and pitch ~= 1 then freq = s:GetFrequency() * pitch end
    src:Play(s, freq, gain or 0.8)
end

local curTrack_ = nil

--- 播放（或切换到）当前曲目
function Sfx.PlayMusic()
    if not musicSource_ then return end
    if not Sfx.musicEnabled then
        musicSource_:Stop()
        curTrack_ = nil
        return
    end
    if curTrack_ == MUSIC and musicSource_:IsPlaying() then return end
    local s = cache:GetResource("Sound", MUSIC)
    if not s then
        print("[Sfx] missing music: " .. MUSIC)
        return
    end
    s.looped = true
    musicSource_:Play(s, 0, 0.55)
    curTrack_ = MUSIC
end

function Sfx.SetTrack(path)
    MUSIC = path
    Sfx.PlayMusic()
end

function Sfx.SetMusic(on)
    Sfx.musicEnabled = on
    Sfx.PlayMusic()
end

return Sfx
