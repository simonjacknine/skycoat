// The exposed end of the name and status rails is one rounded bevel.
// Evaluate the same contour at the individual resolutions of I01–I03.
import {over} from './pipeline/atlas.mjs'
const {abs,cos,hypot,max,min,sin}=Math
const sat=t=>max(0,min(1,t))
const soft=t=>sat(t)**2*(3-2*sat(t))

export function endBevel({end,top,bottom,left},x,y) {
    const inset=end===left?x-end:end-x
    const across=min(y-top,bottom-y)
    const radius=3.1
    const a=radius-inset,b=radius-across
    const distance=hypot(max(0,a),max(0,b))+min(0,max(a,b))-radius
    return {inset,distance,blend:soft((10-inset)/6)}
}

// Extend a glint round the bend. The side has one cloudy shoulder which
// continues into the thicker breakable shell, even in the ice-only pose.
export function endGlaze(bytes,k,edge,y) {
    const {distance:d,inset:u,blend}=edge
    const light=.5+.3*sin(.27*y+.23*u)+.2*cos(.51*u-.14*y)
    const width=1.38+.55*light
    const shine=soft(1-abs(d-.65-.15*sin(.43*y))/.78)
    const value=.18+.30*light+.20*soft(-d)+.52*shine
    const a=soft((width+.65-abs(d))/1.18)*(.72+.18*light+.09*shine)
    // Cross-fade straight-alpha artwork using premultiplied weights.
    const old=(1-blend)*bytes[k+3]/255
    const opacity=old+a*blend
    if(!opacity) return bytes.fill(0,k,k+4)
    const tone=sat(value)
    const mix=(c,v)=>Math.round((bytes[k+c]*old+v*a*blend)/opacity)
    bytes[k]=mix(0,89+162*tone)
    bytes[k+1]=mix(1,148+104*tone)
    bytes[k+2]=mix(2,195+60*tone)
    bytes[k+3]=Math.round(255*opacity)
}

// The detachable part is rounded in elevation and tapers back into the
// metal before the corners. Use a single specular edge along its length.
export function sideShell(bytes,k,outward,t) {
    if(t<=0 || t>=1) return
    const shoulder=sin(Math.PI*t)
    const sweep=.53*sin(9*t-.5)+.27*cos(16*t+.4)
    const reach=1.06+shoulder**.8*(3.25+sweep)
    const u=(outward+.96)/(reach+.96)
    const a=soft((reach-outward+.22)/.87)*soft((outward+.96)/1.7)
        *soft(min(t,1-t)*5.5)
    if(!a) return
    const rim=soft(1-abs(outward-reach+.57)/.76)
    const fold=soft(1-abs(u-.48-.14*sin(9*t))/.25)
    const facet=.08*sin(21*t+4*u)+.05*cos(32*t-6*u)
    const shade=sat(.39+.15*cos(10*t+.8)+.11*sin(6*u+5*t)+.18*fold+.52*rim+facet)
    over(bytes,k,93+153*shade,146+104*shade,196+59*shade,a*(.61+.28*shade))
}

// I03 only carries ice hanging from the lower horizontal contact.
export function fringeEnd(edge) {
    return soft((edge.inset-.45)/4.3)
}
