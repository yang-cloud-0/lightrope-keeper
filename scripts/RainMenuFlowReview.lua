LR_TEST={theme='rain'}
require 'main'
local G=require 'Gfx'
local Menu=require 'RainMenu'
local Theme=require 'Theme'
local Save=require 'Save'
-- This review run does not persist test theme selections.
Save.Flush=function() end
local render=HandleRender
local draw=Menu.Draw
local button=G.button
local stage,frames=0,0
local function click(x,y)
    G.ptr={x=x,y=y,px=x,py=y,down=false,released=true,pressed=false,pressTime=G.t}
end
Menu.Draw=function(crystals)
    if stage==0 and frames>90 then
        local s=math.min(G.W/720,(G.H-G.safeTop-G.safeBottom)/1280)
        click((G.W-720*s)/2+610*s,G.safeTop+(G.H-G.safeTop-G.safeBottom-1280*s)/2+1139*s)
        stage=1
    elseif stage==4 then
        local s=math.min(G.W/720,(G.H-G.safeTop-G.safeBottom)/1280)
        click((G.W-720*s)/2+360*s,G.safeTop+(G.H-G.safeTop-G.safeBottom-1280*s)/2+981*s)
        stage=5
    end
    return draw(crystals)
end
G.button=function(label,x,y,w,h,opts)
    if (stage==1 and label=='换上' and y>450 and y<500)
        or (stage==2 and label=='换上' and y>640 and y<700)
        or (stage==3 and label=='返回') then click(x+w/2,y+h/2) end
    local result=button(label,x,y,w,h,opts)
    if result then
        if stage==1 and label=='换上' then stage=11
        elseif stage==2 and label=='换上' then stage=12
        elseif stage==3 and label=='返回' then stage=4 end
    end
    return result
end
function HandleRender(a,b)
    frames=frames+1
    render(a,b)
    if stage==11 then assert(Theme.cur.id=='ice'); print('[RainFlow] switched to ice'); stage=2
    elseif stage==12 then assert(Theme.cur.id=='rain'); print('[RainFlow] switched back to rain'); stage=3
    elseif stage==5 then assert(require('Game').S~=nil); print('[RainFlow] PASS: menu -> themes -> ice -> rain -> return -> start game'); stage=6 end
    if frames==500 then assert(stage==6,'RainFlow did not finish, stage='..stage) end
end
