local C=dofile("tests/client.lua")
local bar=dofile("tests/action_fixture.lua")(C)
bar.layout{x=540,y=90,rows=2,endcaps=false,paging=false}
local A=C.load()
local function frames(category)
    local list={}
    for i=1,3 do
        local id=category..i
        list[i]={id=id, path="Palette\\"..category.."\\"..id..".blp"}
    end
    return list
end
assert(A.useDepositPalette,"the renderer must accept ordered material artwork")
A.useDepositPalette({cold=frames("Cold"),snow=frames("Snow"),thaw=frames("Thaw")})
local s=A.newState(1729)
local l,options={}, {effekt=2,reduced=true,blitz=false}
A.mixLight(l,720,true)
local tracker=A.runtime.surfaces.tracker
local edge=A.runtime.edges.actionbar
local function draw(mass)
    s.sites.snow[1].mass=mass
    s.sites.frost[1].mass=mass
    tracker:draw(s,l,options,0,false)
    edge:draw(s,l,options,0,false)
end
s.surfaceC=-8
draw(.12)
local snow,frost,bank=tracker.snow[1],tracker.frost[1],edge.pool.bank[1]
assert(snow.texture.path=="Snow1" and frost.texture.path=="Cold1" and bank.t.path=="Snow1")
draw(1/3)
assert(snow.texture.path=="Snow2" and bank.t.path=="Snow2")
local writes=0
local setTexture=bank.t.SetTexture
function bank.t:SetTexture(path) writes=writes+1; setTexture(self,path) end
draw(.60)
assert(writes==0,"a stable stage may not rebind the texture")
draw(1)
assert(writes==1 and bank.t.path=="Snow3")
s.surfaceC=4
s.melt=.1
draw(.95)
assert(bank.t.path=="Thaw1" and frost.texture.path=="Thaw1")
draw(.14)
assert(bank.t.path=="Thaw3" and snow.texture.path=="Thaw3")
s.surfaceC=-3
draw(.14)
assert(frost.texture.path=="Cold1" and bank.t.path=="Snow1","refreezing despite residual meltwater")
draw(0)
assert(not bank.shown and snow.alpha==0 and frost.alpha==0)
-- Exercise the ordinary simulation and a restored snapshot before its first tick.
local function weather(kind,temperature,seconds)
    for i=1,seconds*4 do A.advance(s,720,kind,3,1,.25,true,temperature) end
    tracker:draw(s,l,options,0,false)
end
weather("snow",-14,60)
assert(snow.texture.path:match("^Snow") and frost.texture.path:match("^Cold"))
weather("clear",15,15)
assert(s.depositWarmth>0 and s.melt>0 and snow.texture.path:match("^Thaw"))
local warmFrame=snow.texture.path
s=A.restoreState(A.saveState(s),7)
tracker:draw(s,l,options,0,false)
assert(snow.texture.path==warmFrame)
weather("snow",-14,30)
assert(s.depositWarmth==0 and snow.texture.path:match("^Snow"))
print("Ordered cold, snow and thaw stages reuse the live renderer's textures.")

-- A bottom-rooted patch on an outer ledge has a separate, thin plate in
-- the masked native rim. Use the alpha cells of the plate that was bound.
local nativePack={cold=frames("Rime"),snow=frames("Cap"),thaw=frames("Melt")}
for _,sequence in pairs(nativePack) do
    for _,frame in ipairs(sequence) do
        frame.coverage="ffffffffffffffff"
        frame.native={id=frame.id.."Native",path="Palette\\Native\\"..frame.id.."Native.blp",
            ink={14,0x0000ffff,0x0000ffff,0x0000ffff,0x0000ffff}}
    end
end
A.useDepositPalette(nativePack)
options.wischen=true
s=A.newState(1729)
s.sites.snow[1].shape,s.sites.frost[1].shape=793,793
s.surfaceC=-8
draw(.8)
assert(snow.asset=="Cap3Native" and bank.asset=="Cap3","each layer must bind its own registration")
assert(frost.asset=="Rime3Native")
local function brush(left,right)
    return tracker:brush(s,A.runtime.edges.tracker,snow.x+left*snow.size,snow.y,
        snow.x+right*snow.size,snow.y,1,true,0)
end
assert(not brush(.02,.24),"the transparent side of the native stamp must stay clear")
assert(brush(-.24,-.02),"a stroke on native ink must remove the local cap")
s.surfaceC,s.melt=4,.1
s.sites.snow[2].mass=.9
draw(.8)
assert(tracker.snow[2].asset=="Melt1Native" and bank.asset=="Melt1")
print("Inner plates bind separate registered art and brush only their visible ink.")

-- Sunlight can already melt an exposed snow cap while the weather-only
-- frost and sheltered runoff bank retain their cold phases.
A.useDepositPalette({cold=frames("Cold"),snow=frames("Snow"),thaw=frames("Thaw"),
    drift=frames("Drift"),heap=frames("Heap"),rimFrost=frames("Hoar")})
s=A.newState(123)
weather("snow",nil,60)
local snowBefore,frostBefore=s.sites.snow[1].mass,s.sites.frost[1].mass
local function phases(snowPhase,frostPhase,driftPhase,heapPhase,hoarPhase)
    tracker:draw(s,l,options,0,false)
    edge:draw(s,l,options,0,false)
    local function phase(q,expected)
        assert(q.t and q.shown or q.texture and q.alpha>0)
        assert(q.asset:match("^"..expected),q.asset.." should use "..expected)
    end
    phase(snow,snowPhase); phase(frost,frostPhase)
    phase(edge.pool.bank[1],snowPhase); phase(edge.pool.ice[1],frostPhase)
    phase(edge.pool.cornice[1],driftPhase); phase(edge.pool.toe[1],heapPhase)
    phase(edge.pool.hoar[1],hoarPhase)
end
weather("clear",nil,.25)
assert(s.sites.snow[1].mass<snowBefore and s.sites.frost[1].mass==frostBefore and s.melt>0)
phases("Thaw","Cold","Drift","Heap","Hoar")
s=A.restoreState(A.saveState(s),7)
phases("Thaw","Cold","Drift","Heap","Hoar")
weather("clear",nil,1.75)
assert(s.cold>.42 and s.cold<.58 and s.sites.frost[1].mass==frostBefore)
phases("Thaw","Cold","Thaw","Thaw","Hoar")
s=A.restoreState(A.saveState(s),7)
phases("Thaw","Cold","Thaw","Thaw","Hoar")
weather("clear",nil,1)
assert(s.sites.frost[1].mass<frostBefore)
phases("Thaw","Thaw","Thaw","Thaw","Thaw")

-- A warm runoff bank melts even when all exposed sites are empty and hence
-- produce no world-wide meltwater signal.
s=A.newState(123)
A.advance(s,720,"clear",1,1,.25,true,12)
A.restoreRunoff(s)
local corner=s.runoff.actionbar[1]
corner.bank=.3
s.runoffActive=corner.bank
A.advance(s,720,"clear",1,1,.25,true,12)
assert(corner.bank<.3 and corner.bank>0 and s.melt==0)
edge:draw(s,l,options,0,false)
assert(edge.pool.cornice[1].asset:match("^Thaw"))
s=A.restoreState(A.saveState(s),7)
edge:draw(s,l,options,0,false)
assert(edge.pool.cornice[1].asset:match("^Thaw"))
print("Solar snowmelt, frozen hoar and sheltered route thaw retain their own phase on reload.")
