import test from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {readFileSync,readdirSync} from 'node:fs'
import {readTGA} from '../../dev/pipeline/tga.mjs'

const docs=new URL('../../docs/art/BetterBlizzFrames/Elite/',import.meta.url)
const palette=new URL('../../Skycoat_BetterBlizzFrames/',import.meta.url)
const media=new URL('Media/BBFElite/',palette)
const json=name=>JSON.parse(readFileSync(new URL(name,docs)))
const refs=json('reference.json')
const shapes=['gold','silver','winged']

test('Separate BBF dragons retain all four original Studio measurements and their registered capture evidence',()=>{
    const hash=name=>createHash('sha256').update(readFileSync(new URL(name,docs))).digest('hex')
    assert.deepEqual(refs.variants.map(v=>v.unit+'-'+v.bar).sort(),
        ['player-big','player-normal','target-big','target-normal'])
    for(const v of refs.variants){
        const spec=json(v.studioExport)
        assert.equal(hash(v.studioExport),v.sha256)
        assert.equal(spec.sample.unit,v.unit)
        assert.equal(spec.sample.bigHealthbar,v.bar==='big')
        const dragon=spec.regions.find(row=>row.id===v.anchor)
        assert.equal(dragon.resource,refs.atlas)
        for(const [region,bounds] of [[dragon,v.dragonLTRBpx],
            [spec.regions.find(row=>row.id.endsWith('.LevelBackgroundCircle')),v.levelLTRBpx]]){
            for(const [i,edge] of ['left','top','right','bottom'].entries()){
                const px=region.previewPx[edge]+spec.previewOriginPx[i%2?'y':'x']
                assert.ok(Math.abs(bounds[i]-px)<.01,v.studioExport+' '+region.id+' '+edge)
            }
        }
        assert.ok(v.screenshots.green&&v.screenshots.white)
        for(const [color,shot] of Object.entries(v.screenshots)){
            if(v.unit==='player'&&v.bar==='big'){
                assert.equal(shot.fingerprint,'player-big-'+color+'.json')
                const data=readFileSync(new URL(shot.fingerprint,docs),'utf8').replaceAll('\r\n','\n')
                assert.equal(createHash('sha256').update(data).digest('hex'),shot.sha256)
                const evidence=JSON.parse(data)
                assert.equal(evidence.background,color)
                assert.equal(evidence.studioExportSHA256,v.sha256)
                assert.deepEqual(evidence.screenPx,refs.resolutionPx)
                assert.deepEqual(evidence.boundsLTRBpx,v.referenceLTRBpx.map(Math.round))
                for(const key of ['pixelsSHA256','sourceSHA256'])assert.match(evidence[key],/^[a-f0-9]{64}$/)
            }else assert.equal(hash(shot.filename),shot.sha256)
        }
    }
})

test('The palette loads the separate Elite materials once',()=>{
    const toc=readFileSync(new URL('Skycoat_BetterBlizzFrames.toc',palette),'utf8').split(/\r?\n/)
    for(const file of ['BBFElite','BBFClassic','BBFPortrait','BBFRainData']){
        const path='Palettes/'+file+'.lua'
        assert.equal(toc.filter(line=>line.trim().replaceAll('\\','/')===path).length,1,path)
        const code=readFileSync(new URL(path,palette),'utf8')
        assert.match(code,/local addon,palette=\.\.\.\s+palette\.onPalettes\(function\(\)/,path)
    }
    const lua=readFileSync(new URL('Palettes/BBFElite.lua',palette),'utf8')
    assert.ok(lua.includes('Media\\\\BBFElite\\\\'))
    for(const shape of shapes)assert.ok(lua.includes(shape),shape+' is absent from the palette')
})

// Project the measured level centres into the unmirrored dragon canvas.
// The screenshots show silver. The wider winged sheet has separate owner
// anchors in BBF, so its mirror axis and top are different.
function levelCenters(shape){
    return refs.variants.map(v=>{
        const spec=json(v.studioExport)
        const level=spec.regions.find(row=>row.id.endsWith('.LevelBackgroundCircle')).localUI
        const owner=spec.nativeFrameBounds.localUI
        const dragon=spec.regions.find(row=>row.id===v.anchor).localUI
        const player=v.unit==='player',winged=shape==='winged'
        const left=winged?owner.left+(player?-13:133):dragon.left
        const top=winged?owner.top+(player?5:4):dragon.top
        const x=(level.left+level.right)/2-left,y=(level.top+level.bottom)/2-top
        return [player?(winged?110:100)-x:x,y,player&&winged?91/90:1]
    })
}

test('Elite stages build up inside their own contours and keep both level numbers clear',()=>{
    const master=json('master.json')
    const [w,h]=master.canvasPx,[ox,oy]=master.originUI
    assert.deepEqual(master.canvasPx,[256,256])
    assert.deepEqual(master.originUI,[-8,-12])
    assert.equal(master.scale,2)
    assert.deepEqual(Object.keys(master.contours).sort(),shapes)
    assert.deepEqual(master.layers.flatMap(layer=>[layer.id,layer.wet].filter(Boolean)).sort(),
        ['D02','D03','I01','R03','S02'])
    const expected=[],silhouettes=new Set()
    for(const shape of shapes){
        const centers=levelCenters(shape)
        for(const layer of master.layers){
            assert.ok(Number.isInteger(layer.stages)&&layer.stages>0)
            for(const kind of [layer.id,layer.wet].filter(Boolean)){
                let previous=0
                for(let stage=1;stage<=layer.stages;stage++){
                    const file=shape+kind+'V01P'+stage+'.tga'
                    expected.push(file)
                    const b=readTGA(new URL(file,media))
                    assert.deepEqual([b.readUInt16LE(12),b.readUInt16LE(14)],[w,h],file)
                    const snow=kind==='S02'&&stage===layer.stages?Buffer.alloc(w*h):null
                    let mass=0
                    for(let i=0;i<w*h;i++){
                        const a=b[21+4*i]
                        if(!a)continue
                        const u=i%w,v=Math.floor(i/w)
                        if(!u||!v||u===w-1||v===h-1)assert.fail(file+' reaches the canvas edge')
                        const x=ox+(u+.5)/master.scale,y=oy+(v+.5)/master.scale
                        for(const [cx,cy,sy] of centers){
                            if((x-cx)**2+(y*sy-cy)**2<13**2)assert.fail(file+' crosses level plate at '+x+','+y)
                        }
                        if(snow)snow[i]=a>32?1:0
                        mass+=a
                    }
                    assert.ok(mass>previous,file+' does not build up')
                    previous=mass
                    if(snow)silhouettes.add(createHash('sha256').update(snow).digest('hex'))
                }
            }
        }
    }
    assert.equal(silhouettes.size,shapes.length,'Full snow must follow three different outlines')
    assert.deepEqual(readdirSync(media).filter(name=>name.endsWith('.tga')).sort(),expected.sort())
})
