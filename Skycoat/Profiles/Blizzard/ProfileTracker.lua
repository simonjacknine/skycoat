local _, A = ...
local art = A.profileArtwork
local near = art.near
local primary = "UI-QuestTracker-Primary-Objective-Header"
local classic = primary.."-C60"
local begin,watch,visible = art.observer("tracker",{primary,classic})

-- The same primary header name appears on QuestTracker and QuestTrackerC60.
-- Both use a 300 x 40 tile centered on the 260 x 32 header.
local function layoutFor(name,file)
    if name == primary:lower() or name == classic:lower() then
        if file == 8268356 or file == 8268353 then return classic end
        if name == primary:lower() and (file == 5320671 or file == 5320674) then return primary end
    end
end

-- ObjectiveTrackerContainerHeaderTemplate reserves the left label and two
-- right-side buttons even while the filter or minimize button is hidden.
local function control(region,kind,header,parent,point,relative,x,w,h,scale)
    if not watch(region,kind,header,"local") or not art.anchored(region,point,parent,relative,x,0)
        or not near(region:GetEffectiveScale(),scale) then return false end
    local width,height = region:GetSize()
    return near(width,w) and (h and near(height,h) or not h and A.finite(height) and height <= 32)
end

local function resolve()
    if not begin() then return end
    local owner = ObjectiveTrackerFrame
    -- Changes in the height of quest contents leave the fixed header alone.
    if not watch(owner,"Frame",nil,"contents") or not visible(owner) then return end
    local header = owner.Header
    if not watch(header,"Frame",owner) or not visible(header) then return end
    local bg = header.Background
    if not watch(bg,"Texture",header,"local",art.textureChanges) or not visible(bg) then return end
    local file,info = art.sheet(bg)
    local id = layoutFor(A.edgeAtlas(bg),file)
    if not id or not A.hasWeatherProfile("tracker",id) or not near(info.width,300) or not near(info.height,40)
        or not art.unmasked(bg) or not art.original(bg,300,40) or not art.anchored(bg,"CENTER",header,"CENTER",0,0) then return end
    local x,y,w,h = header:GetRect()
    local bx,by,bw,bh = bg:GetRect()
    local scale = header:GetEffectiveScale()
    if not A.finite(scale) or scale <= 0 or not near(bg:GetEffectiveScale(),scale)
        or not A.finite(x) or not A.finite(y) or not near(w,260) or not near(h,32)
        or not near(bx,x-20) or not near(by,y-4) or not near(bw,300) or not near(bh,40) then return end
    if not control(header.Text,"FontString",header,header,"LEFT","LEFT",7,208,nil,scale)
        or not control(header.MinimizeButton,"Button",header,header,"RIGHT","RIGHT",-1,18,19,scale)
        or not control(header.FilterButton,"Button",header,header.MinimizeButton,"RIGHT","LEFT",-2,18,19,scale) then return end
    return id,header,bg,300,40
end

A.registerBuiltinWeatherTarget("tracker",resolve)
