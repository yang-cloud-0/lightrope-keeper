local G=require 'Gfx'
local Menu=require 'RainMenu'
local Theme=require 'Theme'
V.atFrame(120,function()
    local oldPointer, oldBlocked, oldPress = G.ptr, G.uiBlocked, G.minPressTime
    G.minPressTime=10
    G.ptr={x=360,y=981,px=360,py=981,released=true,down=false,pressTime=11}
    G.uiBlocked=false
    V.assert(Menu.HitTest(105,926,510,110)==true,'primary button accepts release inside')
    V.assert(Menu.HitTest(105,926,510,110)==false,'one release cannot trigger twice')
    G.uiBlocked=false; G.ptr.px=0
    V.assert(Menu.HitTest(105,926,510,110)==false,'dragging in from outside cannot click')
    G.ptr.px=360; G.ptr.pressTime=9
    V.assert(Menu.HitTest(105,926,510,110)==false,'old-screen press cannot click')
    G.ptr.pressTime=11; G.ptr.down=true; G.ptr.released=false
    local clicked,held=Menu.HitTest(105,926,510,110)
    V.assert(not clicked and held,'hold selects PNG pressed state without activating')
    Theme.Set('ice'); V.assert(Theme.cur.id=='ice','switch away from rain')
    Theme.Set('rain'); V.assert(Theme.cur.id=='rain','switch back to rain')
    local Game = require 'Game'
    local Fight = require 'Fight'
    Game.Start('beacon', { seed = 123 })
    Game.S.beacons = { { x = 360, y = 400, t = 0, life = 15, dead = false } }
    Game.SpawnEnemy('wisp', 370, 410)
    local sealed = Game.Seal({ {x=290,y=330}, {x=430,y=330}, {x=430,y=470}, {x=290,y=470} }, 1, false)
    V.assert(sealed and Game.S.beacons[1].dead and Game.S.score >= 150, 'beacon mode detonates encircled beacon')
    Fight.Start()
    Fight.S.counterT = 1.0
    Fight.Update(0.016, {})
    V.assert(Fight.S.counterT > 0, 'fight counter window active')
    G.ptr, G.uiBlocked, G.minPressTime = oldPointer, oldBlocked, oldPress
    V.finish()
end)

