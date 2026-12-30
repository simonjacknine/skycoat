import test from 'node:test'
import assert from 'node:assert/strict'
import {execFileSync, spawnSync} from 'node:child_process'
import {copyFileSync, existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {tmpdir} from 'node:os'

const source = 'docs/art/WinterHarmony/header.flipbook.json'
const recipe = JSON.parse(readFileSync(source))
function workspace(t) {
    const dir = mkdtempSync(join(tmpdir(), 'skycoat-export-'))
    t.after(() => rmSync(dir, {recursive:true, force:true}))
    return dir
}
function cli(...args) {
    return execFileSync(process.execPath, ['dev/cli.mjs', ...args], {encoding:'utf8'})
}

test('The header manifest recreates all 32 cells and binds a private profile via Lua 5.1', t => {
    const out = join(workspace(t), 'package')
    assert.match(cli('check', source), /HeaderS01/)
    cli('export', source, out)
    assert.deepEqual(readFileSync(join(out,'Media/HeaderS01.tga')),
        readFileSync('Skycoat_Palettes/Media/Harmony/HeaderS01.tga'))
    bind(out)
})

function bind(out) {
    const program = [
        'from lupa.lua51 import LuaRuntime',
        'import sys',
        'LuaRuntime().execute(open("tests/helpers/manifest_profile.lua").read(), sys.argv[1])',
    ].join('\n')
    execFileSync(process.env.PYTHON || 'python',['-c',program,join(out,'minimapHeader.lua')])
}

test('Independent contributors can reuse the exporter with another profile and local PNG', t => {
    const dir = workspace(t), file = join(dir,'example.json'), out = join(dir,'proof')
    copyFileSync('docs/art/WinterHarmony/HeaderS01.png',join(dir,'Flakes.png'))
    const layer = {...recipe.layers[0], id:'Flakes'}
    delete layer.motionKey
    writeFileSync(file, JSON.stringify({...recipe, profile:'sideRail', layers:[layer]}))
    cli('preview',file,out)
    assert.deepEqual(readdirSync(out), ['Flakes.png'])
    const png=readFileSync(join(out,'Flakes.png'))
    assert.deepEqual([png.readUInt32BE(16),png.readUInt32BE(20)], [1024,256])
    cli('export',file,join(dir,'addon'))
    assert.match(readFileSync(join(dir,'addon/sideRail.lua'),'utf8'), /Flakes.tga/)
})

test('Invalid names, grids, effects and duplicate layers fail before creating output', t => {
    const dir = workspace(t), file = join(dir,'example.json'), out = join(dir,'export')
    copyFileSync('docs/art/WinterHarmony/HeaderS01.png',join(dir,'HeaderS01.png'))
    const layer = recipe.layers[0]
    for (const bad of [{version:2}, {profile:'../hidden'}, {layers:[layer,layer]},
        ...[{id:'../file'}, {class:'snow'}, {book:[4,8,33,1]}, {box:[0,0,0,4]},
            {book:[3,8,24,1]}, {motionKey:'x"\\n'}, {command:'untrusted'}]
            .map(change => ({layers:[{...layer,...change}]}))]) {
        writeFileSync(file,JSON.stringify({...recipe,...bad}))
        const result = spawnSync(process.execPath,['dev/cli.mjs','export',file,out])
        assert.equal(result.status,1,String(result.stderr))
        assert.ok(!existsSync(out))
    }
})

test('Artwork outside the playable range cannot hide a blank FlipBook', t => {
    const dir = workspace(t), file = join(dir,'empty.json')
    const layer = {...recipe.layers[0],book:[2,1,1,1]}
    const pixels = Buffer.alloc(16*8*4)
    pixels.fill(255,4*(4*16+12),4*(4*16+13))
    writeFileSync(join(dir,'HeaderS01.png'), execFileSync('magick',
        ['-size','16x8','-depth','8','rgba:-','png32:-'],{input:pixels}))
    writeFileSync(file, JSON.stringify({...recipe,layers:[layer]}))
    const result = spawnSync(process.execPath,['dev/cli.mjs','check',file],{encoding:'utf8'})
    assert.equal(result.status,1)
    assert.match(result.stderr,/empty/)
})

test('Moving and material layers share registration and reuse the full thaw pose', t => {
    const dir=workspace(t), file=join(dir,'mixed.json'), out=join(dir,'export')
    copyFileSync('docs/art/WinterHarmony/HeaderS01.png',join(dir,'HeaderS01.png'))
    for (const id of ['Dust','Full','Soft']) {
        writeFileSync(join(dir,id+'.png'),execFileSync('magick',['-size','32x8','xc:white','png:-']))
    }
    const bank={id:'Bank',class:'snow',box:[0,1,152,8],phases:['Dust','Full'],thaw:['Soft','Full']}
    const write=layer => writeFileSync(file,JSON.stringify({...recipe,layers:[recipe.layers[0],layer]}))
    for (const change of [{phases:[]},{thaw:['Soft']},{thaw:['../X','Full']},
        {thaw:['HeaderS01','Full']},{book:[1,1,1,1]}]) {
        write({...bank,...change})
        assert.throws(()=>cli('export',file,out))
        assert.ok(!existsSync(out))
    }
    write(bank)
    cli('export',file,out)
    assert.deepEqual(readdirSync(join(out,'Media')).sort(),['Dust.tga','Full.tga','HeaderS01.tga','Soft.tga'])
    bind(out)
})
