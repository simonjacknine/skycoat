local _, A = ...

function A.mixLight(out,minute,nativeDay,dt)
    local dawn,day,dusk,moon=A.light(minute,nativeDay)
    local direction=minute and 2*math.pi*(minute-360)/1440 or (nativeDay and math.pi*.5 or math.pi*1.5)
    local speed=dt and 1-math.exp(-dt/1.1) or 1
    if not out.ready then speed=1; out.ready=true end
    local function mix(name,target)
        local old=out[name] or 0
        out[name]=math.abs(old-target)<.00015 and target or old+(target-old)*speed
    end
    mix("dawn",dawn); mix("day",day); mix("dusk",dusk); mix("moon",moon)
    mix("x",math.cos(direction)); mix("y",math.sin(direction))
    dawn,day,dusk,moon=out.dawn,out.day,out.dusk,out.moon
    local a,b,c,d=.64*dawn,.085*day,.83*dusk,.67*moon
    local total=a+b+c+d
    local divisor=math.max(.00001,total)
    out.r=(a*.99+b+c+d*.40)/divisor
    out.g=(a*.59+b*.97+c*.49+d*.65)/divisor
    out.b=(a*.73+b*.88+c*.22+d)/divisor
    out.power=total
    out.sun=day+.54*dawn+.28*dusk
end
