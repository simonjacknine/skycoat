local A={}
assert(loadfile("Skycoat/Core/Live.lua"))("Skycoat",A)
Enum={WeatherType={Clear=0,Rain=1,Snow=2,Sandstorm=3,Miscellaneous=4}}
local w
C_Weather={GetCurrentWeather=function() return w end}
local db={}
local function check(id,raw,kind,severity)
    w={type=id,intensity=raw}
    local k,n,i,r=A.readWeather(db)
    assert(k==kind and n==severity and i==id and r==raw)
end
check(0,90,"clear",nil)
check(4,90,"misc",1)
check(99,90,"unknown",nil)
check(1,.95,"rain",3)
for _,kind in ipairs({"rain","snow","sand"}) do
    local bands=kind=="sand" and {{0,nil},{.283,1},{1/3,1},{.334,2},{2/3,2},{.667,3},{1,3}}
        or {{0,nil},{.01,1},{.283,1},{.334,1},{.3999,1},{.4,2},{.667,2},{.6999,2},{.7,3},{1,3}}
    for _,pair in ipairs(bands) do
        local level,source=A.weatherLevel(kind,pair[1],db)
        assert(level==pair[2] and source=="native")
    end
    for _,raw in ipairs({-1,1.001,0/0,math.huge,-math.huge,"0.82",false}) do
        local level,source=A.weatherLevel(kind,raw,db)
        assert(level==1 and source=="fallback")
    end
    local level,source=A.weatherLevel(kind,.8,{[kind]={.1,.4}})
    assert(level==3 and source=="native","incomplete references masked the native reading")
end
assert(A.measure(db,"rain",1,14))
assert(A.measure(db,"rain",2,23))
assert(not A.measure(db,"rain",3,20))
assert(A.measure(db,"rain",3,41))
check(1,18,"rain",1); check(1,19,"rain",2); check(1,33,"rain",3)
check(1,nil,"rain",1); check(2,33,"snow",1)
assert(A.measure(db,"snow",3,1) and A.measure(db,"snow",1,9) and A.measure(db,"snow",2,4))
check(2,8,"snow",1); check(2,5,"snow",2); check(2,2,"snow",3)
local marker={}
issecretvalue=function(v) return v==marker end
w={type=1,intensity=marker}
local key,level,id,raw,source=A.readWeather(db)
assert(key=="rain" and level==1 and id==1 and raw==nil and source=="fallback")
w={type=marker,intensity=marker}
assert(A.readWeather(db)=="unknown")
C_Weather.GetCurrentWeather=function() error("unavailable") end
assert(A.readWeather(db)=="unknown")
GetGameTime=function() return 19,30 end
C_DateAndTime={IsDayTime=function() return false end}
local minute,day=A.readTime()
assert(minute==1170 and day==false)
GetGameTime=nil
minute,day=A.readTime()
assert(minute==nil and day==false)
print("Forever-Enums, sichere Ausfälle, beide Zeitsignale und messwertbasierte Einstufung geprüft.")
