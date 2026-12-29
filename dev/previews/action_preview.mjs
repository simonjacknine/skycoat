import {execFileSync} from 'node:child_process'

// Keep the raw Studio pixels for inspection. Present the same artwork over
// a dark background for visibility, protecting the native green icons.
export function actionBackground({shot,regions},w,h,left,top) {
    const raw=execFileSync('magick',[shot,'-crop',w+'x'+h+'+'+left+'+'+top,'+repage','-depth','8','rgb:-'],{maxBuffer:32<<20})
    const base=Buffer.from(raw)
    const slots=Object.values(regions).filter(r=>/^mainSlot\d+Icon$/.test(r.id)).map(r=>r.pixelRange)
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) {
        const k=3*(w*j+i)
        const excess=base[k+1]-Math.max(base[k],base[k+2])
        if(excess<12 || slots.some(r=>i+left>r.left && i+left<r.right && j+top>r.top && j+top<r.bottom)) continue
        const a=Math.min(1,(excess-12)/180)
        const light=Math.exp(-(((i-w/2)/1450)**2+((j-170)/220)**2))
        base[k]=base[k]*(1-a)+(11+19*light)*a
        base[k+1]=(base[k+1]-excess)*(1-a)+(27+29*light)*a
        base[k+2]=base[k+2]*(1-a)+(41+39*light)*a
    }
    return {raw,base}
}
