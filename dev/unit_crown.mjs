// One outward distance from the metal and one inward distance from the
// snow surface. Blend distances at the joint, never two opaque paintings.
const {abs,atan2,cos,exp,hypot,max,min,PI,sin}=Math
const sat=t=>max(0,min(1,t))
const soft=t=>sat(t)**2*(3-2*sat(t))
const join=(a,b,k)=>min(a,b)-.25*k*sat(1-abs(a-b)/k)**2

// Each swell is a centre, width and rise. Angles increase away from the
// name plate. Rail positions are local x in the measured FrameTexture.
function height(u,swells) {
    let h=0
    for(const [center,width,rise] of swells) h+=rise*exp(-(((u-center)/width)**2))
    return h
}

export function unitCrown({center:[cx,cy],contact},rail,{arc,reach,banks,floor,gap},x,y) {
    const side=rail.end>cx?1:-1
    const u=side*(x-cx),angle=atan2(-u,cy-y)*180/PI
    if(y>=cy || angle>=reach || side*(x-rail.end)>3.4) return
    const radial=hypot(u,cy-y)-contact
    const cap=(2.1+height(angle,arc)+.32*sin(angle*.15))*soft((reach-angle)/24)
    let seat=radial,outer=radial-cap
    let roll=0,endDepth=0
    if(u>=0) {
        const run=side*(rail.end-x)
        const fade=gap?soft((abs(x-gap[0])-gap[1])/12):1
        const bank=(floor+height(x,banks)+.38*sin(.227*x)+.21*cos(.37*x))*fade
        const d=rail.top-y
        // A single turned end, rolled down just over the bevel. There is
        // no separate hanging corner that can stack with I05 or the lip.
        roll=soft((6-run)/8)
        const lift=2.2*roll
        endDepth=bank+lift
        seat=join(radial,d+lift,4)
        const radius=max(.2,(bank+lift)*.5)
        const tip=(hypot(max(0,4-run)/6.7,(d+lift-radius)/radius)-1)*radius
        const edge=run<4?tip:d-bank
        outer=join(outer,edge,7)
    }
    if(seat<=-.45 || outer>=.55 || seat-outer<.1) return
    const depth=seat-outer
    const v=sat(seat/(depth+roll*(endDepth-depth)))
    const alpha=soft((seat+.45)/.95)*soft((.55-outer)/1.1)*soft(depth/1.35)
    if(alpha<.003) return
    // Snow has a diffuse blue underside, one broad top light and restrained
    // grain. Neither the brushwork nor the pores move the outer silhouette.
    const grain=.44*sin(2.42*x+1.39*y)+.35*cos(3.21*y-.83*x)+.21*sin(4.4*x-2*y)
    const stroke=.5*sin(.32*x+.56*y)+.3*cos(.54*x-.33*y)+.2*sin(.19*x+y)
    const fold=sin(.18*x+.33*y+.7*sin(.23*x))
    const lit=sat(.08+.76*soft((v+.03+.07*fold)/.9)+.09*soft(seat/1.4)
        +.056*stroke+.048*grain+.065*fold+.055*soft((1.1+outer)/1.1))
    const delay=sat(.025+.89*v+.024*sin(.084*x+.12*y))
    return {alpha,rgb:[139+108*lit,170+81*lit,205+50*lit],delay,wet:sat(delay+.065+.04*cos(.09*x))}
}
