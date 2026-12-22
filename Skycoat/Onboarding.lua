local addon, A = ...
local media = "Interface\\AddOns\\" .. addon .. "\\Media\\Onboarding\\"
local speeds = {25, 100, 150}
local sheets = {"Slow", "Normal", "Fast"}
local ui, draft

local function labels()
    if GetLocale() == "deDE" then
        return {
            step="Schritt %d von 2", standard="Standard", keep="%d %% beibehalten",
            skip="Überspringen", back="Zurück", next="Weiter", apply="Übernehmen",
            later="Später in den Einstellungen änderbar.", time="%s · Aufbau im Zeitraffer",
            [1]={
                title="Wie intensiv möchtest du Skycoat erleben?",
                detail="Drei Stufen im selben Schneefall. Deine Wahl gilt für jedes Wetter.",
                {"Dezent", "Schnee und Reif zeichnen die Kanten nach."},
                {"Ausgewogen", "Schnee rutscht ab, lange Eiszapfen lösen sich."},
                {"Immersiv", "Schnee und Frost reichen bis ins Porträt und auf die Leisten."},
            },
            [2]={
                title="Wie schnell sollen sich Effekte aufbauen?",
                detail="Auch Tauen und Trocknen folgen diesem Tempo. Die Flocken fallen gleich schnell.",
                {"25 % · Langsam", "Schnee und Eis brauchen viermal so lange."},
                {"100 % · Normal", "Schnee und Eis wachsen im gewohnten Tempo."},
                {"150 % · Schnell", "Schnee und Eis wachsen 50 % schneller."},
            },
        }
    end
    return {
        step="Step %d of 2", standard="Default", keep="Keep %d%%",
        skip="Skip", back="Back", next="Next", apply="Apply",
        later="You can change both in Settings.", time="%s · Time-lapse",
        [1]={
            title="How much weather would you like to see?",
            detail="Compare three levels in the same snowfall. Your choice applies to all weather.",
            {"Subtle", "Snow and frost trace the edges."},
            {"Balanced", "Snow slips from ledges and long icicles break away."},
            {"Immersive", "Snow and frost reach into portraits and across bars."},
        },
        [2]={
            title="How quickly should effects build up?",
            detail="This also controls melting and drying. Flakes fall at the same speed.",
            {"25% · Slow", "Snow and ice take four times as long to build up."},
            {"100% · Normal", "Snow and ice build up at the usual rate."},
            {"150% · Fast", "Snow and ice build up 50% faster."},
        },
    }
end

local function place(region, parent, x,y,w,h)
    region:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    region:SetSize(w,h)
    return region
end

local function text(parent,x,y,w,h,font,align)
    local label=place(parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight"),parent,x,y,w,h)
    label:SetJustifyH(align or "CENTER")
    label:SetJustifyV("MIDDLE")
    label:SetTextColor(.78,.85,.92)
    return label
end

local function strip(parent,x,y,w,h,r,g,b)
    local line=place(parent:CreateTexture(nil,"OVERLAY"),parent,x,y,w,h)
    line:SetColorTexture(r,g,b,1)
    return line
end

-- Coordinates in the compressed panel atlas produced by dev/onboarding_art.mjs.
local function crop(t,x,y,w,h)
    t:SetTexCoord(x/1024,(x+w)/1024,y/1024,(y+h)/1024)
end

local function art(parent,layer,x,y,w,h,u,v,tw,th)
    local t=place(parent:CreateTexture(nil,layer),parent,x,y,w,h)
    ui.skins[#ui.skins+1]={texture=t,u,v,tw,th}
    return t
end

local function symbol(t,i)
    crop(t,44*i,866,40,40)
end

local function highlight(b)
    b.mark:SetShown(b.over or b.focused or false)
end

local function button(frame,x,y,w,h,click)
    local b=place(CreateFrame("Button",nil,frame),frame,x,y,w,h)
    b.mark=strip(b,w*.25,h+2,w*.5,2,.61,.88,1)
    b.mark:Hide()
    b:SetScript("OnEnter", function() b.over=true; highlight(b) end)
    b:SetScript("OnLeave", function() b.over=false; highlight(b); b:SetAlpha(1) end)
    b:SetScript("OnMouseDown", function() b:SetAlpha(.78) end)
    b:SetScript("OnMouseUp", function() b:SetAlpha(1) end)
    b:SetScript("OnClick",click)
    return b
end

local function control(frame,x,primary,click)
    local b=button(frame,x,516,180,58,click)
    art(b,"BACKGROUND",0,0,180,58,560,primary and 608 or 728,356,115)
    b.label=text(b,28,8,124,39,"GameFontHighlightLarge")
    if primary then b.label:SetTextColor(.06,.14,.22) else b.label:SetTextColor(.98,.99,1) end
    b.icon=art(b,"ARTWORK",primary and 117 or 41,19,17,17,primary and 132 or 176,866,40,40)
    if primary then b.icon:SetVertexColor(.06,.14,.22) end
    return b
end

local function roundButton(frame,x,index,click)
    local b=button(frame,x,41,43,42,click)
    art(b,"BACKGROUND",0,0,43,42,920,608,96,93)
    b.icon=art(b,"ARTWORK",12,12,19,19,index*44,866,40,40)
    return b
end

-- Poses are precomputed. The three previews never run a second weather model.
local function stopPreviews()
    A.profileTextures.cancel(ui)
    ui.previewLevel=nil
    for i,group in ipairs(ui.groups) do
        group:Stop()
        ui.cards[i].image:SetTexture(nil)
    end
end

-- Treat each page as a single comparison. A slow sheet must never give
-- another card a head start, especially when comparing simulation rates.
local previews={expired=stopPreviews}
function previews.ready(view)
    for _,card in ipairs(view.cards) do
        if not card.image:IsObjectLoaded() then return false end
    end
    return true
end
function previews.publish(view)
    for i,group in ipairs(view.groups) do
        view.cards[i].image:SetAlpha(1)
        if not draft.still then group:Play() end
    end
end

local function playPreviews()
    local textures=A.profileTextures
    textures.cancel(ui)
    local first=draft.step==1
    local level=first and 0 or draft.level
    local cell=draft.still and (first and 21 or 43) or 0
    local u,v=cell%8/8,math.floor(cell/8)/8
    symbol(ui.motion.icon,draft.still and 2 or 1)
    for i,group in ipairs(ui.groups) do
        local image=ui.cards[i].image
        group:Stop()
        image:SetAlpha(0)
        if ui.previewLevel~=level then
            local name=first and (i.."Show") or (level..sheets[i])
            if image:SetTexture(media.."Preview"..name..".blp")==false then return stopPreviews() end
        end
        image:SetTexCoord(u,u+.125,v,v+.125)
    end
    ui.previewLevel=level
    if textures.supported(ui.cards[1].image) and textures.wait(ui,previews) then return end
    previews.publish(ui)
end

local function selected()
    if draft.step==1 then return draft.level end
    for i,rate in ipairs(speeds) do if rate==draft.rate then return i end end
    return 4 -- preserve a custom rate until the player explicitly chooses another
end

local function selectChoice(index)
    if draft.step==1 then
        draft.level=index
    else
        draft.rate=speeds[index] or draft.custom
    end
    for i,card in ipairs(ui.cards) do
        crop(card.bg,index==i and 280 or 0,608,272,248)
        if index==i then card.title:SetTextColor(1,.87,.61) else card.title:SetTextColor(.96,.97,1) end
    end
    ui.keep.check:SetShown(index==4)
end

local function focus(index)
    draft.focus=index
    for i,b in ipairs(ui.order) do
        b.focused=index==i
        highlight(b)
    end
end

local function showStep(step)
    draft.step=step
    local first=step==1
    local t=ui.copy
    ui.step:SetText(t.step:format(step))
    ui.progress:SetAlpha(first and .28 or 1)
    ui.title:SetText(t[step].title)
    ui.detail:SetText(t[step].detail)
    for i,card in ipairs(ui.cards) do
        card.title:SetText(t[step][i][1])
        card.desc:SetText(t[step][i][2])
    end
    ui.next.label:SetText(first and t.next or t.apply)
    ui.back.label:SetText(first and t.skip or t.back)
    -- Only the short labels share the available space with navigation arrows.
    ui.back.icon:SetShown(not first)
    ui.next.icon:SetShown(first)
    ui.next.label:ClearAllPoints()
    ui.back.label:ClearAllPoints()
    ui.next.label:SetPoint("CENTER",ui.next,"CENTER",first and -10 or 0,1)
    ui.back.label:SetPoint("CENTER",ui.back,"CENTER",first and 0 or 10,1)
    ui.keep:SetShown(not first and draft.custom~=nil)
    if draft.custom then ui.keep.label:SetText(t.keep:format(draft.custom)) end
    ui.note:SetText(first and t.later or t.time:format(t[1][draft.level][1]))
    ui.note:ClearAllPoints()
    ui.note:SetPoint("CENTER",ui.frame,"TOP",0,ui.keep:IsShown() and -524 or -545)
    focus(nil)
    selectChoice(selected())
    playPreviews()
end

local function finish(which)
    if not draft then return end
    local choice=draft
    draft=nil
    ui.frame:Hide()
    choice[which](choice.level,choice.rate)
end

local function proceed()
    if draft.step==1 then showStep(2) else finish("apply") end
end

local function keyDown(frame,key)
    if not draft or InCombatLockdown() then return end
    local chat=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local direction=key=="LEFT" or key=="UP"
    if chat or not (direction or key=="RIGHT" or key=="DOWN" or key=="TAB" or
        key=="ENTER" or (key=="SPACE" and draft.focus) or key=="ESCAPE") then
        frame:SetPropagateKeyboardInput(true)
        return
    end
    frame:SetPropagateKeyboardInput(false)
    if key=="ESCAPE" then
        finish("cancel")
    elseif key=="TAB" then
        local delta=IsShiftKeyDown and IsShiftKeyDown() and -1 or 1
        local i=draft.focus or selected()
        repeat i=(i-1+delta)%#ui.order+1 until ui.order[i]:IsShown()
        focus(i)
    elseif key=="ENTER" or key=="SPACE" then
        if not draft.focus or (key=="ENTER" and draft.focus==selected()) then
            proceed()
        elseif draft.focus<=4 then
            -- Unlike a pointer click, selecting by keyboard keeps focus on the choice.
            selectChoice(draft.focus)
        else
            local b=ui.order[draft.focus]
            b:GetScript("OnClick")(b,"LeftButton")
        end
    else
        local count=ui.keep:IsShown() and 4 or 3
        local i=(selected()-1+(direction and -1 or 1))%count+1
        selectChoice(i)
        focus(i)
    end
end

local function scale(frame)
    frame:SetScale(math.min(1,UIParent:GetWidth()/980,UIParent:GetHeight()/640))
end

local function create()
    local frame=CreateFrame("Frame","SkycoatOnboarding",UIParent)
    frame:Hide()
    frame:SetFrameStrata("DIALOG")
    frame:SetSize(940,600)
    frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
    frame:EnableMouse(true)
    frame:EnableKeyboard(true)
    frame:SetPropagateKeyboardInput(true)
    ui={frame=frame,copy=labels(),cards={},groups={},skins={}}
    A.onboarding=ui
    art(frame,"BACKGROUND",0,0,940,600,0,0,940,600)
    ui.brand=place(frame:CreateTexture(nil,"ARTWORK"),frame,280,15,380,94)
    strip(frame,44,60,24,4,.93,.77,.51)
    ui.progress=strip(frame,72,60,24,4,.93,.77,.51)
    ui.step=text(frame,107,48,150,28,"GameFontHighlight","LEFT")
    ui.title=text(frame,40,109,860,43,"GameFontNormalHuge2")
    ui.title:SetTextColor(1,.96,.89)
    ui.detail=text(frame,40,152,860,32,"GameFontHighlightLarge")
    ui.note=text(frame,294,530,352,28)
    for i=1,3 do
        local card=button(frame,44+(i-1)*290,215,272,248,function() focus(nil); selectChoice(i) end)
        ui.cards[i]=card
        card.bg=art(card,"BACKGROUND",0,0,272,248,0,608,272,248)
        card.image=place(card:CreateTexture(nil,"ARTWORK"),card,3,4,266,144)
        card.title=text(card,17,158,202,34,"GameFontNormalHuge","LEFT")
        card.desc=text(card,17,194,238,44,"GameFontHighlight","LEFT")
        card.desc:SetJustifyV("TOP")
        local group=card.image:CreateAnimationGroup()
        ui.groups[i]=group
        local book=group:CreateAnimation("FlipBook")
        book:SetOrder(1)
        book:SetFlipBookRows(8)
        book:SetFlipBookColumns(8)
        book:SetFlipBookFrames(54)
        book:SetDuration(7.2)
        group:SetLooping("REPEAT")
    end
    art(ui.cards[2],"OVERLAY",82,-12,108,24,560,852,108,24)
    local badge=text(ui.cards[2],84,-12,104,24)
    badge:SetText(ui.copy.standard)
    badge:SetTextColor(1,.88,.62)
    ui.motion=roundButton(frame,800,1,function() draft.still=not draft.still; playPreviews() end)
    ui.close=roundButton(frame,854,0,function() finish("cancel") end)
    ui.next=control(frame,716,true,proceed)
    ui.back=control(frame,44,false,function()
        if draft.step==1 then finish("skip") else showStep(1) end
    end)
    ui.keep=button(frame,357,539,226,32,function() focus(nil); selectChoice(4) end)
    ui.keep.label=text(ui.keep,18,0,190,32,"GameFontHighlightLarge")
    ui.keep.label:SetTextColor(1,.87,.61)
    ui.keep.check=art(ui.keep,"ARTWORK",2,6,20,20,220,866,40,40)
    ui.order={ui.cards[1],ui.cards[2],ui.cards[3],ui.keep,ui.back,ui.next,ui.motion,ui.close}
    frame:SetScript("OnKeyDown",keyDown)
    frame:SetScript("OnShow",function()
        scale(frame)
        for _,skin in ipairs(ui.skins) do
            skin.texture:SetTexture(media.."Art.blp")
            crop(skin.texture,unpack(skin))
        end
        ui.brand:SetTexture(media.."Brand.tga")
        ui.brand:SetTexCoord(2/512,382/512,2/128,96/128)
        showStep(draft.step)
    end)
    frame:SetScript("OnHide",function()
        stopPreviews()
        ui.brand:SetTexture(nil)
        for _,skin in ipairs(ui.skins) do skin.texture:SetTexture(nil) end
        for _,b in ipairs(ui.order) do b.over=false; b:SetAlpha(1) end
        if draft and not draft.suspended and not frame:IsShown() then finish("cancel") end
    end)
    frame:SetScript("OnEvent",function() if frame:IsVisible() then scale(frame) end end)
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
end

function A.showOnboarding(db,apply,skip,cancel)
    if not ui then create() end
    draft={step=1,level=db.effekt,rate=db.simulationSpeed,still=db.reduced or db.effectSpeed==0,
        apply=apply,skip=skip,cancel=cancel}
    if db.simulationSpeed~=25 and db.simulationSpeed~=100 and db.simulationSpeed~=150 then
        draft.custom=db.simulationSpeed
    end
    ui.frame:Show()
end

function A.suspendOnboarding()
    draft.suspended=true
    ui.frame:Hide()
end

function A.resumeOnboarding()
    draft.suspended=nil
    ui.frame:Show()
end

function A.cancelOnboarding()
    finish("cancel")
end
