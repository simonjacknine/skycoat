local _, A = ...

-- Shuffle whole chapters. Rain must still follow the dune, and the forge must
-- receive a cold, wet surface. Times are real preview seconds.
local places = {
    [1426]="Dun Morogh", [1429]="Elwynn Forest", [1434]="Stranglethorn Vale",
    [1446]="Tanaris", [1452]="Winterspring", [1455]="Ironforge",
}
local chapters = {
    {name="Winter", phases={
        {4, "frost", 1452, 1380}, {18, "snow", 1426, 390},
        {8, "rain", 1426, 480}, {5, "frost", 1452, 1380},
        {12, "indoors", 1455, 800},
    }},
    {name="Dunes", phases={
        {16, "sand", 1446, 780}, {2, "rain", 1446, 780, 1},
        {4, "clear", 1446, 780}, {7, "rain", 1429, 780},
        {6, "clear", 1446, 840},
    }},
    {name="Thunderstorm", phases={
        {3, "wind", 1429, 990}, {17, "storm", 1429, 1170}, {5, "rain", 1429, 1260},
    }},
    {name="Mist and sunlight", phases={
        {5, "fog", 1434, 1380}, {7, "fog", 1434, 390, 1},
        {5, "clear", 1434, 780}, {5, "clear", 1429, 1370},
    }},
}

local duration=0
for _,chapter in ipairs(chapters) do
    for _,phase in ipairs(chapter.phases) do duration=duration+phase[1] end
end
A.period.demo=duration

local plan,lastSeed,cursor
local function arrange(seed)
    local order={}
    for i,chapter in ipairs(chapters) do order[i]=chapter end
    local random=seed
    for i=#order,2,-1 do
        -- Advance the private stream between draws. Reusing the original seed
        -- with adjacent salts makes the draws correlate and skips chapter orders.
        random=A.hash(random,7900+i)
        local j=1+random%i
        order[i],order[j]=order[j],order[i]
    end
    plan,lastSeed,cursor={},seed,1
    local elapsed=0
    for _,chapter in ipairs(order) do
        local start=elapsed
        for _,phase in ipairs(chapter.phases) do
            elapsed=elapsed+phase[1]
            plan[#plan+1]={start=elapsed-phase[1],finish=elapsed,chapter=chapter.name,chapterStart=start,phase=phase}
        end
    end
    for i,entry in ipairs(plan) do
        local previous=plan[i==1 and #plan or i-1].phase[4]
        entry.fromMinute=previous
        entry.minuteChange=(entry.phase[4]-previous+720)%1440-720
    end
end
local function segment(t,seed)
    seed=seed or 1729
    if seed~=lastSeed then arrange(seed) end
    local offset=t%duration
    if offset<plan[cursor].start then cursor=1 end
    while offset>=plan[cursor].finish do cursor=cursor+1 end
    return plan[cursor],offset
end
function A.demoChapter(t,seed)
    local entry,offset=segment(t,seed)
    return entry.chapter,offset-entry.chapterStart
end
function A.demoScene(t,seed)
    local entry,offset=segment(t,seed)
    local phase=entry.phase
    local kind,zone,minute=phase[2],phase[3],phase[4]
    local age=offset-entry.start
    if entry.minuteChange~=0 and age<2 then
        minute=(entry.fromMinute+entry.minuteChange*A.smooth(age/2))%1440
    end
    local catalog=A.climateCatalog
    return minute,kind,kind~="clear" and kind~="indoors" and (phase[5] or 3) or nil,1,
        nil,catalog.maps[zone],places[zone],kind~="indoors" and catalog.ambientByMap[zone] or nil
end
