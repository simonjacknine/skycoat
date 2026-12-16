// Wet metal contacts, in the same top-left UI coordinates as the rain master.
// Each line starts on the conductor. The first number is its relative energy,
// the second its tangent in degrees for the reflected glint. The remaining
// pairs are waypoints of the discharge, leading away from the contact.
const paths={
    Player:[
        [1,0,165,11,171,-1,167,-5,177,-13,178,-23],
        [.84,37,56,11,72,5,79,6,92,-2,111,8],
        [.59,82,5,38,-5,31,0,20,12,15],
        [.76,-32,54,60,67,69,76,68,85,75,99,69,117,72],
        [.57,0,168,58,158,66,158,76,140,84],
    ],
    Target:[
        [.91,0,20,8,11,-4,14,-10,5,-17],
        [.72,-26,143,4,126,-6,111,1,100,-6,78,-3],
        [.8,68,186,18,198,23,195,32,202,37],
    ],
    Ring:[
        [.95,-37,60,47,45,37,47,23,31,11,14,16],
        [.63,31,185,41,194,26,208,24,222,10],
        [.85,78,228,107,246,121,238,140,243,152,221,169],
        [.79,57,38,181,31,194,16,197,8,215],
        [.58,-27,175,218,191,216,198,225,222,220],
    ],
    Header:[[.75,0,98,1,107,-5,116,-6,122,-14],[.52,0,25,1,15,-5,7,-4]],
    Tracker:[
        [1,0,214,7,222,-5,218,-13,233,-22],
        [.8,0,54,7,75,-3,94,5,110,4,122,8],
        [.69,0,225,34,214,26,220,17,214,7],
        [.62,0,209,34,192,42,183,39,161,45],
    ],
    Left:[[.89,-54,51,29,39,24,37,15,23,12,14,1],[.71,-42,61,15,76,9,83,0,91,3]],
    Right:[[.8,56,103,29,113,22,121,21,131,8,144,5],[.71,26,90,12,75,2,68,4,59,-3]],
    WyvernLeft:[[.8,-28,49,30,37,26,40,17,27,6,12,11],[.65,-40,77,32,79,19,91,7]],
    WyvernRight:[[.79,31,107,32,120,28,119,21,129,12,141,12],[.7,38,81,36,77,21,68,18,63,8]],
    XP:[[.75,0,111,-3,131,-13,160,-8,179,-17,209,-7],[.55,0,862,-3,837,-12,816,-6,790,-15]],
    XPLeft:[[.74,0,109,-3,128,-12,159,-8,180,-17,205,-8]],
    XPRight:[[.73,0,352,-3,327,-13,306,-6,280,-15]],
    Grid:[[.72,0,388,-2,404,-9,424,-5,446,-10,459,-4]],
    GridB:[[.74,0,119,-2,138,-10,150,-5,174,-9,190,-4]],
    Main:[[.68,0,51,-2,66,-10,78,-6,96,-10],[.55,0,513,-2,498,-9,477,-5,465,-9]],
    Sill:[[.52,0,348,28,334,17,316,22,299,14,276,19]],
    NextWindow:[[.58,0,214,94,204,99,186,97,163,103]],
    NextH:[[.63,0,93,0,109,-9,127,-6,143,-11]],
    Compass:[[.5,-38,12,12,6,11,3,3],[.58,60,53,18,60,25,57,30,61,40,53,44]],
    Head:[[.64,0,38,-2,29,-10,21,-6,12,-11,5,-7]],
    NextV:[[.65,-60,5,16,-2,12,3,4,0,-8],[.49,40,49,7,55,0,59,3]],
}

// Subdivide normal to the current channel so near-vertical and shallow
// strokes have the same texture. New tips stay fixed across the pulse.
function fracture(points,x,y,u,v,rand){
    const dx=u-x,dy=v-y
    if(dx*dx+dy*dy<=10){
        points.push([u,v])
        return
    }
    const a=.38+.24*rand(),s=.38*(rand()-.5)
    const mx=x+dx*a-dy*s,my=y+dy*a+dx*s
    fracture(points,x,y,mx,my,rand)
    fracture(points,mx,my,u,v,rand)
}

const core=[249,254,255],plasma=[168,222,255],haze=[89,161,251]
export function strike(name,{line},t,rand,spec){
    // One return stroke. Leave the final cell dark before the pulse expires.
    const decay=Math.max(0,1-t*8/7)**2.4
    if(!decay) return
    const [,,width,height]=spec.box
    const [w,h]=spec.cell
    const size=Math.max(1,width/w,height/h)
    function channel(points,energy,branch){
        // Paint neighbouring wide coronas at a lower density than the core.
        // A fork loses its blue halo first, then the narrow filament.
        const layers=branch?[[1.25,haze,.12],[.36,plasma,.81]]:
            [[5.6,haze,.018],[2.5,haze,.09],[1.16,plasma,.37],[.49,core,1]]
        for(const [radius,color,a] of layers){
            for(let i=1;i<points.length;i++){
                const tip=1-(i-.5)/(points.length-1)
                const fade=branch?tip:.21+.79*Math.sqrt(tip)
                line(...points[i-1],...points[i],radius*size*(.6+.4*fade),color,a*energy*fade*decay)
            }
        }
    }
    for(const [energy,degrees,x,y,...route] of paths[name]){
        const points=[[x,y]]
        for(let i=0;i<route.length;i+=2)
            fracture(points,...points.at(-1),route[i],route[i+1],rand)
        const sign=rand()<.5?1:-1
        for(let i=3;i<points.length-2;i+=5+Math.floor(rand()*5)){
            const [a,b]=points[i],dx=a-points[i-3][0],dy=b-points[i-3][1]
            const angle=Math.atan2(dy,dx)+sign*(.39+rand()*.78)
            const length=Math.min(18,points.length)*(.65+.85*rand())
            const fork=[[a,b]]
            fracture(fork,a,b,a+length*Math.cos(angle),b+length*Math.sin(angle),rand)
            channel(fork,energy*.79,true)
        }
        channel(points,energy,false)
        const dx=Math.cos(degrees*Math.PI/180),dy=Math.sin(degrees*Math.PI/180)
        for(const [l,r,c,a] of [[6,3,haze,.09],[4,1.3,plasma,.25],[2,.45,core,.75]]){
            line(x-dx*l,y-dy*l,x+dx*l,y+dy*l,r*size,c,a*energy*decay)
        }
    }
}
