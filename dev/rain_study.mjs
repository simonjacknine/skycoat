// Driver proof on the untouched studio reference. Each frame uses the paths,
// opacities, geometry and native tile indices reported by the Lua fixture.
import {capture,compose,player} from './previews/profile_preview.mjs'
import {createRequire} from 'node:module'
const sharp=createRequire(import.meta.url)('sharp')
const frames=capture(20,6257,false,false,'rain',3)
const {raw,base,w,h}=player
const dir='docs/art/Rain/'
const photo=i=>compose(i,raw,frames)
const poses=[0,54,102,192]
await sharp(Buffer.concat(poses.map(photo)),{raw:{width:w,height:h*poses.length,channels:3}})
    .resize(w/2).png().toFile(dir+'Player.png')
const film=[]
for(let i=0;i<frames.length;i++){
    film.push(await sharp(compose(i,base,frames),{raw:{width:w,height:h,channels:3}})
        .resize(w/2).removeAlpha().raw().toBuffer())
}
await sharp(Buffer.concat(film),{raw:{width:w/2,height:h/2*frames.length,pageHeight:h/2,channels:3}})
    .webp({lossless:true,loop:1,delay:Array(frames.length).fill(50)}).toFile(dir+'Player.webp')
