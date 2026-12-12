-- Accelerated controls for the compass and target proofs. The model still owns
-- S04 and I05 eligibility, rest and repair. Only the I04 load cycle is time-compressed.
return function(s,t,rise,earlyThaw)
    local cold=rise(t,.1,5.6)
    local bank=rise(t,1.1,7)
    local thaw=rise(t,11,14.4)
    local rebuild=earlyThaw and 0 or rise(t,14.8,19.1)
    local dry=earlyThaw and rise(t,14.8,17.4) or rise(t,20,24.5)
    local last=earlyThaw and 17.4 or 24.5
    local deposit=(1-.64*thaw+.64*rebuild)*(1-dry)
    local warm=t>=11 and (earlyThaw or t<14.8 or t>=20)
    s.surfaceC=warm and 13 or -12
    s.kind=warm and "indoors" or (t<9.5 or t>=14.8) and "snow" or "clear"
    s.snow,s.frost=bank*deposit,cold*deposit
    s.fall=rise(t,.15,1.1)*(1-rise(t,8.3,9.5))+
        (earlyThaw and 0 or rise(t,14.8,15.4)*(1-rise(t,18.3,19.5)))
    s.wind=s.fall*.38
    if t>=7.8 and t<10.5 then
        s.kind="wind"
        s.wind=(.38+.62*rise(t,7.8,8.35))*(1-rise(t,9.95,10.5))
    end
    s.melt=(rise(t,11,11.55)*(1-rise(t,14.2,15.1))+rise(t,earlyThaw and 14.4 or 20,earlyThaw and 15 or 20.55)*(1-rise(t,last-.2,last+.6)))
    s.thawFilm=math.min(1,.74*thaw*(1-rebuild)+.76*dry)*(1-rise(t,last,last+3))
    s.icicleBreaks=t<7.7 and 0 or 1
    s.icicle=t<7.7 and .99*rise(t,2,7.3) or (.065+.52*rise(t,8.6,10.4)+.34*rebuild)*deposit
end
