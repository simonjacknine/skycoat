param(
    [string]$Repository = (Split-Path -Parent $PSScriptRoot)
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

public static class SnowMasterExport {
    private static Bitmap Canvas(int width,int height) {
        return new Bitmap(width,height,PixelFormat.Format32bppArgb);
    }

    private static double Clamp(double x) { return Math.Min(1,Math.Max(0,x)); }

    public static Bitmap Mask(Bitmap material, bool thaw, bool soft) {
        var mask=Canvas(material.Width,material.Height);
        for(int x=0;x<material.Width;x++) {
            int top=material.Height,bottom=-1;
            for(int y=0;y<material.Height;y++) {
                if(material.GetPixel(x,y).A>(soft ? 16 : 0)) { top=Math.Min(y,top); bottom=y; }
            }
            if(bottom<top) continue;
            for(int y=top;y<=bottom;y++) {
                var pixel=material.GetPixel(x,y);
                if(pixel.A==0) continue;
                double fromBase=(bottom-y)/(double)Math.Max(1,bottom-top);
                double texture=thaw ? .12*Math.Cos(x*.47)+.10*Math.Cos(x*.17) : .09*Math.Cos(x*.13);
                double threshold=Clamp((thaw ? .23 : .12)+.70*fromBase+texture);
                if(soft) threshold=Clamp(.04+.93*fromBase+(thaw ? .08*Math.Cos(x*.055) : .035*Math.Cos(x*.045)));
                int grey=(int)Math.Round(255*threshold);
                mask.SetPixel(x,y,Color.FromArgb(pixel.A,grey,grey,grey));
            }
        }
        return mask;
    }

    public static Bitmap Pose(Bitmap material,Bitmap mask,double amount,bool thaw) {
        if(amount>=1) return new Bitmap(material);
        var pose=Canvas(material.Width,material.Height);
        for(int y=0;y<material.Height;y++) for(int x=0;x<material.Width;x++) {
            var c=material.GetPixel(x,y);
            if(c.A==0) continue;
            double coverage=Clamp(0.5+(amount-mask.GetPixel(x,y).R/255.0)*9);
            int alpha=(int)Math.Round(c.A*coverage);
            if(alpha==0) continue;
            double tint=thaw ? (1-amount)*.13 : 0;
            pose.SetPixel(x,y,Color.FromArgb(alpha,(int)(c.R*(1-tint)),
                (int)(c.G*(1-tint*.75)),(int)(c.B*(1-tint*.38))));
        }
        return pose;
    }

    public static Bitmap[] Break(Bitmap source,int cut) {
        var cracked=Canvas(source.Width,source.Height);
        var rest=Canvas(source.Width,source.Height);
        var fragment=Canvas(source.Width,source.Height);
        for(int y=0;y<source.Height;y++) for(int x=0;x<source.Width;x++){
            var c=source.GetPixel(x,y);
            if(c.A==0) continue;
            int edge=cut+(new[]{0,-1,0,1,1,0,-1})[y%7];
            if(x==edge) c=Color.FromArgb(c.A,c.R*66/100,c.G*71/100,c.B*78/100);
            cracked.SetPixel(x,y,c);
            (x<=edge ? fragment : rest).SetPixel(x,y,c);
        }
        return new[]{cracked,rest,fragment};
    }

    public static Bitmap ThawRest(Bitmap rest,Bitmap thaw) {
        var pose=Canvas(rest.Width,rest.Height);
        for(int y=0;y<rest.Height;y++) for(int x=0;x<rest.Width;x++) {
            var r=rest.GetPixel(x,y);
            var t=thaw.GetPixel(x,y);
            int a=Math.Min(r.A,t.A);
            if(a>0) pose.SetPixel(x,y,Color.FromArgb(a,t.R,t.G,t.B));
        }
        return pose;
    }

    public static Bitmap Rebuild(Bitmap visibleRest,Bitmap material,Bitmap growthMask,double amount) {
        if(amount<=0) return (Bitmap)visibleRest.Clone();
        if(amount>=1) return new Bitmap(material);
        var pose=Canvas(material.Width,material.Height);
        for(int y=0;y<material.Height;y++) for(int x=0;x<material.Width;x++) {
            var rest=visibleRest.GetPixel(x,y);
            var full=material.GetPixel(x,y);
            if(full.A==0) continue;
            double fill=Clamp((amount-growthMask.GetPixel(x,y).R/255.0)*2+amount);
            int alpha=(int)Math.Round(rest.A+(full.A-rest.A)*fill);
            if(alpha==0) continue;
            if(rest.A==0) pose.SetPixel(x,y,Color.FromArgb(alpha,full.R,full.G,full.B));
            else pose.SetPixel(x,y,Color.FromArgb(alpha,
                (int)Math.Round(rest.R+(full.R-rest.R)*fill),
                (int)Math.Round(rest.G+(full.G-rest.G)*fill),
                (int)Math.Round(rest.B+(full.B-rest.B)*fill)));
        }
        return pose;
    }

    public static Bitmap Atlas(Bitmap fragment,int columns,int rows,int frames,int size,
            int offsetX,int offsetY,double pixelsPerUI,double[] pivot,int hold,double[][] path) {
        var atlas=Canvas(columns*size,rows*size);
        for(int frame=0;frame<frames;frame++) {
            using(var cell=Canvas(size,size)) {
                if(frame<hold) {
                    for(int y=0;y<size;y++) for(int x=0;x<size;x++) {
                        int sx=x+offsetX,sy=y+offsetY;
                        if(sx<0 || sy<0 || sx>=fragment.Width || sy>=fragment.Height) continue;
                        var c=fragment.GetPixel(sx,sy);
                        if(c.A>0) cell.SetPixel(x,y,c);
                    }
                } else using(var g=Graphics.FromImage(cell)) {
                    double time=(frame-hold+1)/(double)(frames-hold);
                    int k=0;
                    while(k+2<path.Length && time>path[k+1][0]) k++;
                    double coverage=(time-path[k][0])/(path[k+1][0]-path[k][0]);
                    double dx=path[k][1]+(path[k+1][1]-path[k][1])*coverage;
                    double dy=path[k][2]+(path[k+1][2]-path[k][2])*coverage;
                    double degrees=path[k][3]+(path[k+1][3]-path[k][3])*coverage;
                    float px=(float)(pivot[0]*pixelsPerUI),py=(float)(pivot[1]*pixelsPerUI);
                    g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                    g.CompositingMode=CompositingMode.SourceCopy;
                    g.TranslateTransform((float)(-offsetX+px+dx*pixelsPerUI),(float)(-offsetY+py-dy*pixelsPerUI));
                    g.RotateTransform((float)degrees);
                    g.DrawImage(fragment,new RectangleF(-px,-py,fragment.Width,fragment.Height));
                }
                int left=frame%columns*size,top=frame/columns*size;
                for(int y=0;y<size;y++) for(int x=0;x<size;x++) {
                    var c=cell.GetPixel(x,y);
                    if(c.A>0) atlas.SetPixel(left+x,top+y,c);
                }
            }
        }
        return atlas;
    }

    public static void Tga(Bitmap bmp,string path) {
        using(var file=new BinaryWriter(File.Create(path))) {
            file.Write(new byte[]{0,0,2,0,0,0,0,0,0,0,0,0});
            file.Write((ushort)bmp.Width); file.Write((ushort)bmp.Height);
            file.Write((byte)32); file.Write((byte)40);
            for(int y=0;y<bmp.Height;y++) for(int x=0;x<bmp.Width;x++) {
                var c=bmp.GetPixel(x,y);
                // Map the warm painted highlights to the diffuse light on
                // the other S02 banks. Shade cracks, debris and rests with
                // the identical transfer curve. Alpha stays bit-exact.
                double l=.32*c.R+.55*c.G+.13*c.B;
                double cold=Clamp((l-60)/130);
                byte r=(byte)Math.Round(c.R+(l*.965-c.R)*cold);
                byte g=(byte)Math.Round(c.G+(Math.Min(255,l+6)-c.G)*cold);
                byte b=(byte)Math.Round(c.B+(Math.Min(255,Math.Max(c.B,l+22))-c.B)*cold);
                file.Write(b); file.Write(g); file.Write(r); file.Write(c.A);
            }
        }
    }
}
"@
$art=Join-Path $Repository 'docs/art/PlayerFrame-S02'
$media=Join-Path $Repository 'Skycoat_Palettes/Media/PlayerFrame'
$layers=[Collections.Generic.List[string]]::new()
$folders=@($art) + @(Get-ChildItem -LiteralPath $art -Directory -Filter 'V??' | Sort-Object Name | ForEach-Object FullName)
foreach($folder in $folders){
    $master=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $folder 'master.json') | ConvertFrom-Json
    $material=[Drawing.Bitmap]::new((Join-Path $folder $master.material))
    function Open-Mask($Spec,[bool]$Thaw) {
        $file=Join-Path $folder $Spec.mask
        if(Test-Path -LiteralPath $file){return [Drawing.Bitmap]::new($file)}
        $bitmap=[SnowMasterExport]::Mask($material,$Thaw,$master.variant -ne 'V01')
        $bitmap.Save($file,[Drawing.Imaging.ImageFormat]::Png)
        return $bitmap
    }
    $growthMask=Open-Mask $master.growth $false
    $thawMask=Open-Mask $master.thaw $true
    $growth=@{}
    $thaw=@{}
    $runtimeGrowing=[Collections.Generic.List[string]]::new()
    $runtimeThaw=[Collections.Generic.List[string]]::new()

    function Write-Phase([Drawing.Bitmap]$Bitmap,[string]$Name) {
        [SnowMasterExport]::Tga($Bitmap,(Join-Path $media "PlayerFrame$Name.tga"))
    }
    function TextureList([string[]]$Names) {
        return ($Names | ForEach-Object { 'texture("' + $_ + '")' }) -join (','+[Environment]::NewLine+'                    ')
    }

    $prefix=$master.effect+$master.variant
    for($i=1;$i -le $master.growth.count;$i++){
        $growth[$i]=[SnowMasterExport]::Pose($material,$growthMask,$i/$master.growth.count,$false)
        $name=if($i -eq $master.growth.count){$prefix+'Full'}else{$prefix+('Grow{0:00}' -f $i)}
        Write-Phase $growth[$i] $name
        $runtimeGrowing.Add($name)
    }
    for($i=1;$i -le $master.thaw.count;$i++){
        $thaw[$i]=[SnowMasterExport]::Pose($material,$thawMask,$i/$master.thaw.count,$true)
        $name=if($i -eq $master.thaw.count){$prefix+'Full'}else{$prefix+('Thaw{0:00}' -f $i)}
        if($i -lt $master.thaw.count){ Write-Phase $thaw[$i] $name }
        $runtimeThaw.Add($name)
    }

    $branches=@($master.breaks | Where-Object enabled)
    if($branches.Count -gt 1){throw 'This palette exporter supports one active preview branch per profile.'}
    $states=Join-Path $folder 'states'
    New-Item -ItemType Directory -Force -Path $states | Out-Null
    $fracture=''
    if($branches.Count -eq 1){
        $branch=$branches[0]
        if($branch.trigger -ne 'seededWind'){throw 'Unsupported fracture trigger.'}
        $motion=$branch.motion
        $pixelRatio=$master.canvas.widthPx/$master.canvas.widthUI
        $stageLua=[Collections.Generic.List[string]]::new()
        $motionPoints=[double[][]]::new($motion.keyframes.Count)
        for($i=0;$i -lt $motionPoints.Length;$i++){
            $key=$motion.keyframes[$i]
            $motionPoints[$i]=@($key.progress,$key.xUI,$key.yUI,$key.clockwiseDegrees)
        }
        foreach($stage in $branch.eligibleGrowthPhases){
            $images=[SnowMasterExport]::Break($growth[[int]$stage],$branch.cutColumnPx)
            $sourceStem=$branch.id+('-{0:00}' -f $stage)
            $variants=@('crack','rest','fragment')
            for($i=0;$i -lt $variants.Count;$i++){
                $images[$i].Save((Join-Path $states ($sourceStem+'-'+$variants[$i]+'.png')),[Drawing.Imaging.ImageFormat]::Png)
            }
            $rebuild=$master.rebuildPreview
            if($rebuild.branch -eq $branch.id -and $rebuild.breakPhase -eq $stage){
                $restSource=[SnowMasterExport]::ThawRest($images[1],$thaw[[int]$rebuild.exampleVisibleRestThawPhase])
                for($i=0;$i -le $rebuild.steps;$i++){
                    $snapshot=[SnowMasterExport]::Rebuild($restSource,$material,$growthMask,$i/$rebuild.steps)
                    $snapshot.Save((Join-Path $states ($sourceStem+('-rebuild-{0:00}.png' -f $i))),[Drawing.Imaging.ImageFormat]::Png)
                    $snapshot.Dispose()
                }
                $restSource.Dispose()
            }
            $stem=$branch.effect+$master.variant+$branch.id+('Stage{0:00}' -f $stage)
            $atlas=[SnowMasterExport]::Atlas($images[2],$motion.columns,$motion.rows,$motion.frames,
                $motion.cellPx,$motion.canvasOffsetPx[0],$motion.canvasOffsetPx[1],$pixelRatio,
                [double[]]$motion.pivotUIFromCanvasTopLeft,$motion.crackHoldFrames,$motionPoints)
            Write-Phase $images[0] ($stem+'Crack')
            Write-Phase $images[1] ($stem+'Rest')
            Write-Phase $atlas ($stem+'Motion')
            $after=[Collections.Generic.List[string]]::new()
            for($i=1;$i -le $master.thaw.count;$i++){
                $name=$stem+'Rest'
                if($i -lt $stage){
                    $pose=[SnowMasterExport]::ThawRest($images[1],$thaw[$i])
                    $name=$stem+('Thaw{0:00}' -f $i)
                    Write-Phase $pose $name
                    $pose.Dispose()
                }
                $after.Add($name)
            }
            $afterLua=TextureList $after
            $stageLua.Add(@"
            {
                phase = $stage,
                cracked = texture("$($stem)Crack"),
                texture = texture("$($stem)Motion"),
                rest = texture("$($stem)Rest"),
                after = {$afterLua},
            },
"@)
            $atlas.Dispose()
            foreach($image in $images){$image.Dispose()}
        }
        $cellWidth=$motion.cellPx/$pixelRatio
        $cellHeight=$motion.cellPx*$master.canvas.heightUI/$master.canvas.heightPx
        $offsetX=$motion.canvasOffsetPx[0]/$pixelRatio
        $offsetY=-$motion.canvasOffsetPx[1]*$master.canvas.heightUI/$master.canvas.heightPx
        $stages=$stageLua -join [Environment]::NewLine
        $fracture=@"
    fracture = {
        x = 0, y = 0, seconds = $($motion.seconds), fadeSeconds = $($motion.fadeSeconds),
        flipbook = { columns = $($motion.columns), rows = $($motion.rows), frames = $($motion.frames),
            offsetX = $offsetX, offsetY = $offsetY, width = $cellWidth, height = $cellHeight },
        stages = {
$stages
        },
    },
"@
    }
    $growthLua=TextureList $runtimeGrowing
    $thawLua=TextureList $runtimeThaw
    $snowCover=if($master.snowCover){'true'}else{'nil'}
    $layers.Add(@"
{
    snowCover = $snowCover,
    class = "$($master.class)",
    point = "$($master.anchor.point)",
    relativePoint = "$($master.anchor.relativePoint)",
    x = $($master.anchor.x),
    y = $($master.anchor.y),
    width = $($master.canvas.widthUI),
    height = $($master.canvas.heightUI),
    phases = {$growthLua},
    thaw = {$thawLua},
$fracture
},
"@)
    foreach($bitmap in $growth.Values){$bitmap.Dispose()}
    foreach($bitmap in $thaw.Values){$bitmap.Dispose()}
    $material.Dispose()
    $growthMask.Dispose()
    $thawMask.Dispose()
}
$lua=@"
-- Generated by dev/export_playerframe_snow.ps1 from the palette master.
local addonName, palette = ...
local media = "Interface\\AddOns\\" .. addonName .. "\\Media\\PlayerFrame\\PlayerFrame"

local function texture(name)
    return media .. name .. ".tga"
end

local layers = {
$($layers -join [Environment]::NewLine)
}

palette.playerSnow = layers
"@
[IO.File]::WriteAllText((Join-Path $Repository 'Skycoat_Palettes/PlayerFrameSnow.lua'), $lua + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
