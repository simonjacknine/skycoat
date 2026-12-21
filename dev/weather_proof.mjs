import {encodeMovie} from './profile_preview.mjs'

export async function renderTransitions({out,step,fps,tile,board,label,magick,rgb}) {
    const w=1680,h=900
    const gold='#ecc28a',paper='#f2f6fa',muted='#a9bed0'
    const chapters=[
        ['Nebel zieht auf','H02','Die Schwaden ziehen über die Oberkante.','Namen und Kartenscheibe bleiben frei.'],
        ['Sandflug nach rechts','D01  /  D02','Körner lagern sich auf dem Rahmen ab.','An steilen Kanten rutschen sie weiter.'],
        ['Sandflug nach links','D01  /  D02','Die Böe wechselt die Richtung.','Lose Körner fallen weiter abwärts.'],
        ['Nasser Sand','D02  /  D03','Die Auflage bleibt am gleichen Ort.','Mit der Nässe werden die Rinnen dunkler.'],
        ['Trocknen und Abtrag','D03  /  D02','Der Sand wird heller und dünner.','Auch die letzten Körner verblassen.']
    ]
    const boxes=[['player',36,180],['target',36,452],['minimap',580,180],['tracker',1124,180]]
    const paint=proof=>boxes.map(([key,x,y])=>[tile(key,520,proof),x,y])
    const panel=paint(false),studio=paint(true)
    const cards=chapters.map(([title,ids,line,detail],i)=>board(w,h,
        label(36,54,22,gold,'SKYCOAT     /     WETTERÜBERGÄNGE','Sans-Bold'),
        label(34,130,54,paper,title,'Serif-Bold'),
        label(1455,120,28,gold,'0'+(i+1)+'   /   05','Sans-Bold'),
        label(1124,520,22,gold,ids,'Sans-Bold'),
        label(1124,582,23,paper,line),label(1124,624,23,paper,detail),
        ...chapters.map(([name],j)=>label(36+322*j,797,21,i===j?gold:muted,name,'Sans-Bold')),
        label(36,866,19,muted,'Forever UI Studio    ·    Offline-Vorschau mit vorgegebenen Materialwerten    ·    Zeitverlauf verkürzt')))
    const frame=(index,tiles=panel)=>{
        const scene=Math.floor(index/step)
        const back=Buffer.from(cards[scene])
        for(const [draw,x,y] of tiles) draw(back,w,index,x,y)
        for(let i=0;i<5;i++) for(let y=752;y<756;y++) for(let x=0;x<306;x++)
            back.writeUIntBE(index>=step*(i+x/306)?0xecc28a:0x314865,(y*w+36+322*i+x)*3,3)
        return back
    }
    const save=(path,image,height=h)=>magick([...rgb(w,height),'-strip',out+'/Skycoat-'+path+'.png'],image)
    save('Nebel',frame(step-1))
    save('Wetter-Studio',Buffer.concat(chapters.map((_,i)=>frame((i+1)*step-(i===4?33:1),studio))),5*h)
    await encodeMovie(out+'/Skycoat-Wetterwechsel.mp4',w+'x'+h,fps,step*chapters.length,frame)
}
