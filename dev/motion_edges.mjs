// Final coverage of a moving sprite, before packing or BC3 compression.
// Distances are local to one cell. The transparent filter gutter alone
// cannot hide a moving stroke crossing the boundary of the artwork.
function axis(size,kind,contact) {
    // A cropped bead has only its filter gutter and a couple of spare
    // pixels. Preserve its core even on a long, narrow drainage track.
    const air=kind==='air'
    const span=kind==='bead'?2.35:
        Math.min(size/2-1,air?18:10,Math.max(2.35,size*(air ? .18 : .12)+1))
    return Float64Array.from({length:size},(_,i)=>{
        if(i===0) return 0
        const distance=contact?size-1-i:Math.min(i,size-1-i)
        const t=Math.max(0,Math.min(1,(distance-.5)/(span-.5)))
        return t*t*(3-2*t)
    })
}

// 'air' gives diffuse streaks a long tail. 'fall' and 'bead' leave the upper
// contact intact where water gathers. Never apply this to static deposits
// or a fracture's exact first-pose silhouette.
export function featherMotion(sheet,columns,rows,kind='particle'){
    const {width,height,bytes}=sheet
    const w=width/columns,h=height/rows
    if(!Number.isInteger(w)||!Number.isInteger(h)||w<8||h<8) throw Error('Invalid motion grid')
    const horizontal=axis(w,kind,false)
    const vertical=axis(h,kind,kind==='fall'||kind==='bead')
    for(let y=0;y<height;y++){
        const dy=vertical[y%h]
        for(let x=0;x<width;x++){
            const offset=4*(y*width+x)+3
            if(!bytes[offset]) continue
            const amount=horizontal[x%w]*dy
            if(amount<1) bytes[offset]=Math.round(bytes[offset]*amount)
        }
    }
    return sheet
}
