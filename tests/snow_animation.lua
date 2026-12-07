local C=dofile("tests/client.lua")
local A=C.load()
local segment={x1=-100,x2=100,y1=0,y2=0,nx=0,ny=1,len=200}
local g={groups={top={segment,length=200}},blocks={},trackerGuard={},owner=UIParent,anchor=UIParent,
    width=1000,height=1000,scale=1,screenX=500,screenY=500}
local edge={key="tracker",geom=g,pool={flakes={}}}
function edge:clearQuad(x,y,nx,ny,w,h) return A.edgeClear(self.geom,x,y,nx,ny,w/2,h/2) end
local instance={nativeAllowed=true}
local groups,starts,stops=0,0,0
local function noop() end
local texture={SetAlpha=noop,SetPoint=noop,Hide=noop}
function texture:CreateAnimationGroup()
    groups=groups+1
    return {
        CreateAnimation=function() return {SetOrder=noop,SetOffset=noop,SetDuration=noop,
            SetFromAlpha=noop,SetToAlpha=noop} end,
        SetScript=function(self,event,fn) self[event]=fn end,
        Play=function() starts=starts+1 end,
        Stop=function() stops=stops+1 end,
    }
end
local r={t=texture,owner={},x=0,y=10,alpha=.8}
edge.pool.flakes[1]=r
local function start()
    return A.nativeSnowflake(edge,instance,1,r,1,7,.2,.4,.5,4,12,.8,2,.2,true,.3)
end
local function keep(phase)
    return A.keepNativeSnowflake(edge,instance,1,1,7,phase,.4,.5,4,12,.8,2,.2,true,.3)
end
assert(start()==r and starts==1 and not A.nativeSnowflakeHit(r))
local old=r.snowGroup.OnFinished
C.clock=C.clock+.1
assert(keep(.24)==r)
instance.nativeAllowed=false
assert(not keep(.24) and stops==1 and A.nativeSnowflakeHit(r))
assert(not start())
instance.nativeAllowed=true
assert(start()==r and groups==1)
local lease=r.snowLease
old()
assert(r.snowLease==lease)
assert(not keep(.38)) -- model moved ahead of real time
assert(start()==r)
edge.geom={groups=g.groups,blocks=g.blocks}
assert(not keep(.2))
g.blocks={{left=-2,right=2,bottom=2,top=3}}
edge.geom=g
assert(not start()) -- the far end of this flight intersects the block
g.blocks={}
InCombatLockdown=function() return true end
assert(not start())
InCombatLockdown=function() return false end
assert(start()==r)
local current=r.snowLease
r.snowGroup.OnFinished()
assert(not r.snowLease and r.x==current.x and r.alpha==current.alpha)
r.snowGroup.Play=function() error("unavailable") end
assert(not start() and r.snowUnavailable and not r.snowLease)
assert(not start() and groups==1)

-- Exercise the packaged driver with animation support on its texture regions.
local tracker=A.runtime.edges.tracker
local region=getmetatable(tracker.frame:CreateTexture()).__index
region.CreateAnimationGroup=texture.CreateAnimationGroup
local header=ObjectiveTrackerFrame.Header
local obstacle=C.native(header,"Button",900,450,28,12)
header.FilterButton=obstacle
obstacle.visible=false
C.command("snowfall native")
C.command("brush off")
C.command("seed 1729")
C.command("test night snow heavy")
local baseline=starts
local function waitForFlight()
    for i=1,240 do
        C.run(1/30,30)
        if A.hasTrackerFlights() then return end
    end
    error("no native flight started")
end
waitForFlight()
assert(starts>baseline and tracker.snowfallInstance)
assert(A.hasTrackerFlights())
-- A previously hidden real tracker control moves into the top band.
-- Advance the guard clock without giving the usual layout tick a turn.
obstacle.x,obstacle.y,obstacle.visible=header.Background.x,header.Background.y+23,true
C.clock=C.clock+.001
assert(not A.guardTrackerFlights())
for _,flake in pairs(tracker.pool.flakes) do
    assert(not flake.snowLease)
end
assert(A.runtime.dirtyKeys and A.runtime.dirtyKeys.tracker)
obstacle.visible=false
waitForFlight()
local previousEdit=EditModeManagerFrame
EditModeManagerFrame={IsEditModeActive=function() return true end}
assert(not A.guardTrackerFlights())
EditModeManagerFrame=previousEdit
waitForFlight()
C.command("brush on")
C.run(.3,30)
for _,flake in pairs(tracker.pool.flakes) do
    assert(not flake.snowLease)
end
print("Native tracker flight clearance, cancellation, reuse and completion passed.")
