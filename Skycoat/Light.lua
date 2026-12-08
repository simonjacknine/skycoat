local _, A = ...

local function mix(old,target,speed)
    old=old or 0
    return math.abs(old-target)<.00015 and target or old+(target-old)*speed
end

function A.mixLight(out,minute,nativeDay,dt)
    local target=out.target
    if not target or target.minute~=minute or target.nativeDay~=nativeDay then
        target=target or {}
        out.target=target
        target.minute,target.nativeDay=minute,nativeDay
        target.dawn,target.day,target.dusk,target.moon=A.light(minute,nativeDay)
        local direction=minute and 2*math.pi*(minute-360)/1440 or (nativeDay and math.pi*.5 or math.pi*1.5)
        target.x,target.y=math.cos(direction),math.sin(direction)
    elseif out.settled then return end
    local speed=dt and 1-math.exp(-dt/1.1) or 1
    if not out.ready then speed=1; out.ready=true end
    local dawn,day=mix(out.dawn,target.dawn,speed),mix(out.day,target.day,speed)
    local dusk,moon=mix(out.dusk,target.dusk,speed),mix(out.moon,target.moon,speed)
    out.dawn,out.day,out.dusk,out.moon=dawn,day,dusk,moon
    out.x,out.y=mix(out.x,target.x,speed),mix(out.y,target.y,speed)
    out.settled=dawn==target.dawn and day==target.day and dusk==target.dusk and moon==target.moon
        and out.x==target.x and out.y==target.y
    local a,b,c,d=.64*dawn,.085*day,.83*dusk,.67*moon
    local total=a+b+c+d
    local divisor=math.max(.00001,total)
    out.r=(a*.99+b+c+d*.40)/divisor
    out.g=(a*.59+b*.97+c*.49+d*.65)/divisor
    out.b=(a*.73+b*.88+c*.22+d)/divisor
    out.power=total
    out.sun=day+.54*dawn+.28*dusk
end
