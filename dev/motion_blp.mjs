// Decode the single BC3 level produced by motion_art for offline QA. Match
// profile_preview's top-left BGRA layout, including its 18-byte pixel offset.
import {readFileSync} from 'node:fs'

export function readMotionBLP(file){
    return decodeMotionBLP(readFileSync(file),file)
}

export function decodeMotionBLP(src,file="buffer"){
    const width=src.readUInt32LE(12),height=src.readUInt32LE(16)
    let offset=src.readUInt32LE(20)
    if(src.toString('ascii',0,4)!=='BLP2'||src.readUInt32LE(4)!==1||
        src.readUInt32LE(8)!==0x070802 || offset!==1172 || width%4 || height%4 ||
        src.readUInt32LE(84)!==width*height || src.length!==offset+width*height)
        throw Error('Invalid single-level BC3 file '+file)
    const d=Buffer.alloc(18+4*width*height)
    const a=new Uint8Array(8),colors=new Uint8Array(12)
    for(let y=0;y<height;y+=4)for(let x=0;x<width;x+=4,offset+=16){
        a[0]=src[offset]
        a[1]=src[offset+1]
        a[6]=0
        a[7]=255
        const n=a[0]>a[1]?7:5
        for(let i=1;i<n;i++)a[i+1]=((n-i)*a[0]+i*a[1])/n
        let alphas=src.readUIntLE(offset+2,6),indices=src.readUInt32LE(offset+12)
        for(let i=0;i<2;i++){
            const c=src.readUInt16LE(offset+8+2*i)
            colors[i*3]=Math.round(255*(c&31)/31)
            colors[i*3+1]=Math.round(255*((c>>5)&63)/63)
            colors[i*3+2]=Math.round(255*(c>>11)/31)
        }
        for(let i=0;i<3;i++){
            colors[i+6]=(2*colors[i]+colors[i+3])/3
            colors[i+9]=(colors[i]+2*colors[i+3])/3
        }
        for(let k=0;k<16;k++){
            const p=18+4*((y+(k>>2))*width+x+(k&3))
            const c=(indices&3)*3
            d[p]=colors[c]
            d[p+1]=colors[c+1]
            d[p+2]=colors[c+2]
            d[p+3]=a[alphas%8]
            alphas=Math.floor(alphas/8)
            indices>>>=2
        }
    }
    return {width,height,d}
}
