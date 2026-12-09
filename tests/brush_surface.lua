local C=dofile("tests/client.lua")
local A=C.load()
local surfaces,edges=A.runtime.surfaces,A.runtime.edges
assert(type(surfaces.tracker.brush)=="function","the masked native surface needs a swept brush")
local light={}
A.mixLight(light,720,true)
local options={effekt=3,reduced=false,blitz=false,wischen=true}
local clock=10
local function state()
    return A.newState(1729)
end
local function draw(key,s)
    surfaces[key]:draw(s,light,options,clock,false)
end
local hits,wakes={},{}
for _,key in ipairs({"tracker","minimap"}) do
    edges[key].brushWake=function(_,expires) wakes[#wakes+1]=expires end
    edges[key].brushBurst=function(_,kind,x,y,nx,ny,dx,dy,mass,reduced,at)
        assert(mass>0 and dx*dx+dy*dy>0 and at==clock and reduced==options.reduced)
        assert(math.abs(nx*nx+ny*ny-1)<.001)
        hits[#hits+1]={kind=kind,x=x,y=y,nx=nx,ny=ny,mass=mass}
    end
end
local function brush(key,s,x0,y0,x1,y1,force)
    return surfaces[key]:brush(s,edges[key],x0,y0,x1,y1,force or 1,options.reduced,clock)
end

-- Sample the alpha actually shipped to WoW independently of the brush masks.
local textures={}
local function uint32(data,pos)
    local a,b,c,d=data:byte(pos,pos+3)
    return a+256*b+65536*c+16777216*d
end
local function alpha(asset,u,v)
    if u<0 or v<0 or u>=1 or v>=1 then return 0 end
    local image=textures[asset]
    if not image then
        local path=A.materialTexture(asset):gsub("\\","/")
        local f=assert(io.open("Skycoat/Media/"..path,"rb"))
        local data=f:read("*a"); f:close()
        if data:sub(1,4)=="BLP2" then
            assert(data:byte(9)==2 and data:byte(11)==7,"expected BC3")
            image={w=uint32(data,13),h=uint32(data,17),offset=uint32(data,21)+1,data=data}
        else
            assert(data:byte(3)==2 and data:byte(17)==32 and data:byte(18)==8)
            image={w=data:byte(13)+256*data:byte(14),h=data:byte(15)+256*data:byte(16),data=data}
        end
        textures[asset]=image
    end
    local x,y=math.floor(u*image.w),math.floor(v*image.h)
    if not image.offset then return image.data:byte(22+4*((image.h-1-y)*image.w+x)) end
    local block=image.offset+16*(math.floor(y/4)*math.ceil(image.w/4)+math.floor(x/4))
    local lo,hi=image.data:byte(block,block+1)
    local bit=3*((y%4)*4+x%4)
    local byte=block+2+math.floor(bit/8)
    local code=math.floor((image.data:byte(byte)+256*image.data:byte(byte+1))/2^(bit%8))%8
    if code==0 then return lo elseif code==1 then return hi end
    if lo>hi then return ((8-code)*lo+(code-1)*hi)/7 end
    if code<6 then return ((6-code)*lo+(code-1)*hi)/5 end
    return code==6 and 0 or 255
end
local function spriteInk(r,x,y)
    local dx,dy=x-r.x,y-r.y
    local c,s=math.cos(r.angle),math.sin(r.angle)
    return alpha(r.asset,.5+(dx*c+dy*s)/r.size,.5+(dx*s-dy*c)/(r.height or r.size))
end
local function assertContact(key,r,kind,direction)
    local surface,hit=surfaces[key],assert(hits[#hits])
    assert(hit.kind==kind and (not direction or hit.ny*direction>.99),"incorrect material or normal")
    local scale=surface.frame:GetEffectiveScale()/surface.art:GetEffectiveScale()
    assert(spriteInk(r,hit.x/scale,hit.y/scale)>6,"a transparent part of the material reported a hit")
    local mask=key=="tracker" and "HeaderMask" or "MapMask"
    assert(alpha(mask,.5+hit.x/surface.w,.5-hit.y/surface.h)>15,"contact outside the painted cutout")
end

local s=state()
local tracker,map=surfaces.tracker,surfaces.minimap
s.sites.snow[1].mass,s.sites.snow[1].shape=1,793
draw("tracker",s); draw("minimap",s)
local snow=tracker.snow[1]
local x,y,size=snow.x,snow.y,snow.size
local function trackerSweep(row)
    return brush("tracker",s,row.x-row.size*.56,row.y,row.x+row.size*.56,row.y)
end
assert(not brush("tracker",s,x-5,0,x+5,0),"tracker text inside the large powder texture")
assert(not brush("tracker",s,x-2,y+size*.28,x+2,y+size*.28),"transparent area above tracker")
assert(snow.alpha>0 and tracker.crust[1].alpha>0 and tracker.glints[1].alpha>0 and #hits==0)
local other=map.snow[1].alpha
assert(trackerSweep(snow),"the stroke crossed the deposit between its endpoints")
assertContact("tracker",snow,"snow",1)
assert(hits[#hits].mass==1 and s.sites.snow[1].mass==1)
draw("tracker",s); draw("minimap",s)
assert(snow.alpha==0 and tracker.crust[1].alpha==0 and tracker.glints[1].alpha==0,
    "crust and reflected snow must disappear with the local site")
assert(map.snow[1].alpha==other,"wiping a tracker deposit moved the minimap deposit")
assert(not brush("tracker",s,x-size*.56,y,x+size*.56,y),"the cleared patch was hit again")

-- The arc is barely one UI unit wide. Find a visible angle on the original
-- powder art, then sweep across the ring with both endpoints outside its mask.
snow=map.snow[1]
local angle,best=nil,-1
local function ringPoint(a,radius)
    return map.w*radius*math.cos(a),map.h*(215/226*radius*math.sin(a)-.012)
end
for step=-36,36 do
    local a=snow.theta+step*.003
    local px,py=ringPoint(a,.456)
    local ink=spriteInk(snow,px,py)*alpha("MapMask",.5+px/map.w,.5-py/map.h)
    if ink>best then angle,best=a,ink end
end
assert(best>10000)
local ax,ay=ringPoint(angle,.42)
local mx,my=ringPoint(angle,.444)
local bx,by=ringPoint(angle,.485)
assert(not brush("minimap",s,ax,ay,mx,my),"map interior inside the sprite square")
local px,py=ringPoint(angle,.456)
local cx,cy=map.art:GetCenter()
local pin=C.native(Minimap,"Button",cx+px,cy+py,8,8)
assert(not brush("minimap",s,ax,ay,bx,by),"a newly visible native pin owns this arc")
pin.visible=false
MinimapCompassTexture.atlas="UI-HUD-Minimap-Frame-Pointer"
MinimapCompassTextureUnderlay.visible=true
C.layout("EDIT_MODE_LAYOUTS_UPDATED")
draw("minimap",s)
C.facing=angle
assert(map.rotating and not brush("minimap",s,ax,ay,bx,by),"rotating compass notch")
C.facing=math.abs((math.deg(angle)+45)%90-45)<22.5 and math.pi/4 or 0
assert(brush("minimap",s,ax,ay,bx,by),"the open section of the moving compass ring")
assertContact("minimap",snow,"snow")
local hit=hits[#hits]
assert(hit.nx*math.cos(angle)+hit.ny*math.sin(angle)>.99)

-- Water beads leave actual holes along an otherwise legal metal rail. Its
-- bonded ice and the neighbouring hoarfrost survive the removal of liquid.
s=state()
local wet,ice=s.sites.wet[1],s.sites.frost[1]
wet.mass,wet.ice,wet.shape=.55,.45,9921
ice.mass,ice.shape=.84,wet.shape
draw("tracker",s)
local row=tracker.wet[1]
local gap
for i=-35,35 do
    local testX=row.x+row.size*i/100
    if spriteInk(row,testX-.4,row.y)==0 and spriteInk(row,testX,row.y)==0
        and spriteInk(row,testX+.4,row.y)==0 then gap=testX; break end
end
assert(gap and not brush("tracker",s,gap-.2,row.y,gap+.2,row.y),"empty space between beads")
local glazeAlpha,glazeSize=tracker.glaze[1].alpha,tracker.glaze[1].size
local frostAlpha=tracker.frost[1].alpha
assert(trackerSweep(row)); assertContact("tracker",row,"water",1)
assert(hits[#hits].mass==.55 and wet.ice==.45 and ice.mass==.84)
draw("tracker",s)
assert(tracker.glaze[1].alpha==glazeAlpha and tracker.glaze[1].size==glazeSize and tracker.frost[1].alpha==frostAlpha)
assert(not trackerSweep(row),"frozen beads and hoarfrost must never release liquid")

s=state()
s.sites.dust[3].shape,s.sites.dust[3].mass=9887,.95
draw("tracker",s)
local grit=tracker.dust[3]
assert(not grit.top and trackerSweep(grit),"sand on the lower tracker rail")
assertContact("tracker",grit,"sand",-1)
draw("tracker",s); assert(grit.alpha==0)
s=state(); s.condensation=.84
draw("tracker",s)
local film=tracker.condensate[1]
local filmX,filmY=film.x,film.y
local neighbour=tracker.condensate[A.slots].alpha
assert(brush("tracker",s,filmX-3,filmY,filmX+3,filmY)); assertContact("tracker",film,"water",1)
draw("tracker",s)
assert(film.alpha==0 and tracker.condensate[A.slots].alpha==neighbour and s.condensation==.84)

s=state()
local site=s.sites.snow[1]
site.shape,site.mass=793,1
draw("tracker",s)
site.shape=15499
assert(not trackerSweep(tracker.snow[1]),"a stale shape cannot remove a new deposit")

-- A swept moving particle disappears immediately. In reduced motion its
-- quiet replacement is bounded in time, and disabling input drops any hold.
for _,source in ipairs({{"rain","drops","water"},{"fall","flakes","snow"},{"blow","grains","sand"}}) do
    s=state(); s[source[1]]=.08
    options.reduced=true
    draw("tracker",s)
    row=tracker[source[2]][1]
    local alphaBefore=row.alpha
    assert(alphaBefore>.08 and trackerSweep(row) and row.alpha==0)
    assertContact("tracker",row,source[3],1)
    assert(wakes[#wakes]==clock+.65,"the idle painter must wake for the next particle")
    clock=clock+.19; draw("tracker",s); assert(row.alpha==0)
    options.wischen=false; draw("tracker",s)
    assert(row.alpha==alphaBefore and not trackerSweep(row))
    options.wischen=true; draw("tracker",s); assert(trackerSweep(row))
    clock=clock+.70; draw("tracker",s); assert(row.alpha==alphaBefore)
    assert(trackerSweep(row)); tracker:clearBrush(); draw("tracker",s); assert(row.alpha==alphaBefore)
end
options.reduced=false

local header=ObjectiveTrackerFrame.Header
local art=header.Background
art.scale=1.12; art.x,art.y=header.x/art.scale,header.y/art.scale
C.layout("UI_SCALE_CHANGED")
s=state(); s.sites.wet[1].shape,s.sites.wet[1].mass=793,.94
draw("tracker",s)
row=tracker.wet[1]
local scale=tracker.frame:GetEffectiveScale()/art:GetEffectiveScale()
assert(scale<1 and brush("tracker",s,(row.x-.55*row.size)*scale,row.y*scale,(row.x+.55*row.size)*scale,row.y*scale))
assertContact("tracker",row,"water",1)
C.command("modul tracker aus")
assert(not brush("tracker",s,filmX-10,filmY,filmX+10,filmY),"a disabled native module reacted")
print("Visible native ink, swept contact, compass guards, tracker text, local snow, sand, liquid, film and bonded ice verified")
