-- Two consecutive 75-second intervals. Keep the same material state across
-- each change of weather or location, including masked indoor precipitation.
local C,A=dofile("tests/fixtures/player_winter_fixture.lua")(6257,true,true)
assert(A.profileRenderer:bind("player",true))
local kinds={"clear","rain","snow","sand","misc","unknown"}
local places={
    {"Dun Morogh",-12}, {"Duskwood",10}, {"Elwynn Forest",18}, {"Silithus",36},
    {"indoors",20,true}, {"Coldridge Pass",-12,true}, {"Ruins of Lordaeron",20,true},
}
local fields={"snow","fall","frost","ice","wet","rain","dust","blow","wind","airWind",
    "charge","mist","melt","thawFilm","cold","icicle"}
local steps,weathers,climates=0,0,0
local function run(s,index,raw,place)
    local zone,temperature,indoors=unpack(place)
    C.weather={type=index-1,intensity=raw}
    local kind,level,_,_,source=A.readWeather({})
    assert(kind==kinds[index],kind)
    local power=not indoors and source=="native" and raw or 0
    if indoors then kind,level="indoors",nil end
    local ambient=A.climateCatalog.ambientByName[zone]
    local label=zone.." / "..kind.." / "..raw
    for _=1,300 do
        local snow=s.snow
        A.advanceWeather(s,120,kind,level,1,.25,false,temperature,ambient,power)
        for _,field in ipairs(fields) do
            local value=s[field]
            if not (value>=0 and value<=1) then error(label.." invalid "..field) end
        end
        assert(s.charge==0 and (s.blow==0 or s.airWind==0),label)
        if s.surfaceC<=0 or s.coldShelter then assert(s.snow>=snow-1e-8,label) end
        steps=steps+1
    end
    local input=A.weatherInputs(120,false,kind,level,1,power)
    assert(s.rain==input.rain and s.fall==input.snow and s.airWind==input.airWind,label)
    local fog=ambient and (not indoors or ambient.indoorFog) and ambient.fog or 0
    assert(s.mist==math.max(input.mist,fog),label)
    if indoors then assert(s.blow==0 and s.wind==0 and s.mist==fog,label) end
end
for _,place in ipairs(places) do
    for from=1,#kinds do
        for to=1,#kinds do
            if from~=to then
                for _,power in ipairs({0,.283,.5,.8,1}) do
                    local s=A.newWeatherState(6257)
                    run(s,from,1,place)
                    run(s,to,power,place)
                    weathers=weathers+1
                end
            end
        end
        for _,destination in ipairs(places) do
            if place~=destination then
                local s=A.newWeatherState(6257)
                run(s,from,1,place)
                run(s,from,1,destination)
                climates=climates+1
            end
        end
    end
end
assert(weathers==1050 and climates==252 and steps==781200)
print(weathers.." weather and "..climates.." climate transitions passed in "..steps.." steps.")
