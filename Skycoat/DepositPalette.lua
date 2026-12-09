local _, A = ...
local floor,min,max=math.floor,math.min,math.max
local required={cold=true,snow=true,thaw=true}
local kinds={"cold","snow","thaw","icicle","slide","arcSlide","fracture","drift","mist","wind","flake","heap","rimFrost","glaze"}
A.paletteSequences={}
A.paletteArtwork={}

local function register(artwork,frame)
    assert(frame.id and frame.path and not artwork[frame.id],"invalid deposit frame")
    artwork[frame.id]=frame
end

-- PaletteMedia.lua supplies frames in visual order. Index the thaw sequence
-- backwards once, so every draw can use remaining material as its only index.
function A.useDepositPalette(frames)
    local sequences,artwork={},{}
    for _,kind in ipairs(kinds) do
        local list=frames[kind]
        if required[kind] or list then
            assert(type(list)=="table" and #list>0,"missing deposit palette: "..kind)
            local ordered={}
            for i,frame in ipairs(list) do
                register(artwork,frame)
                if frame.native then register(artwork,frame.native) end
                ordered[kind=="thaw" and #list-i+1 or i]=frame.id
            end
            sequences[kind]=ordered
        end
    end
    A.paletteSequences,A.paletteArtwork=sequences,artwork
end

function A.depositPalettes(s)
    local palettes=A.paletteSequences
    if not palettes.snow then return end
    if s.melt>0 then
        local warmth=s.depositWarmth
        if warmth==nil then
            -- A restored snapshot can be drawn before its first simulation tick.
            local cold=s.cold or 0
            warmth=max(0,1-cold/.42)
            if s.surfaceC then
                local _,restoredWarmth=A.surfaceFactors(s.surfaceC,s.climateMemory,max(0,(cold-.42)/.58),warmth)
                warmth=restoredWarmth
            end
        end
        if warmth>0 then return palettes.thaw,palettes.thaw end
        if s.solarSnowThaw then return palettes.thaw,palettes.cold end
    end
    return palettes.snow,palettes.cold
end

function A.depositStage(frames,mass)
    if frames then return frames[min(#frames,1+floor(max(0,mass)*#frames))] end
end

function A.winterAir(s)
    if s.kind=="sand" or s.blow>.015 then return false end
    if s.kind~="fog" and s.fall<.015 and s.snow<.015 then return false end
    if s.surfaceC then return s.surfaceC<0 end
    return s.kind=="snow" or s.cold>.42
end

function A.materialTexture(asset)
    local frame=A.paletteArtwork[asset]
    return frame and frame.path or asset..".tga"
end
