-- Compressed weather controls. The normal renderer and fracture model choose
-- the actual poses. Native groups advance at their authored speed.
return function(s,t,rise,earlyThaw)
    local wet=rise(t,.3,2)
    local frost=rise(t,2,4.7)
    local melt=rise(t,5.3,8.35)
    local freeze=earlyThaw and 0 or rise(t,8.5,11.3)
    local snow=rise(t,11.9,15.2)
    local dry=rise(t,16.3,20.55)
    local solid=frost*(1-melt*.63)+freeze*.63
    if earlyThaw then solid=solid*(1-rise(t,8.5,11.2)) end
    s.kind=t<2 and "rain" or t<5.3 and "frost" or (earlyThaw or t<8.5) and "clear"
        or t<11.9 and "frost" or t<16.3 and "snow" or "indoors"
    s.surfaceC=(s.kind=="rain" or s.kind=="clear" or s.kind=="indoors") and 12 or -12
    s.rain=wet*(1-rise(t,1.7,2.4))
    s.wet=wet*(1-frost)
    s.ice=solid*(1-dry)
    s.frost=s.ice*.82
    s.melt=(rise(t,5.3,6)*(1-rise(t,7.85,8.65))+rise(t,16.3,17)*(1-rise(t,19.5,20.7)))
    s.thawFilm=melt*(1-freeze)*.72+.75*dry*(1-rise(t,20.55,23.5))
    if earlyThaw then s.thawFilm=.72*melt*(1-rise(t,10.6,13)) end
    s.snow=snow*(1-dry)
    s.icicle=snow*(1-dry)*.99
    s.fall=rise(t,11.65,12.55)*(1-rise(t,15.55,16.3))
    s.wind=s.fall*.54
end
