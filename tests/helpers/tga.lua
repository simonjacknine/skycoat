-- Validate the actual on-disk pixel count independently of the Node exporter.
return function(path,visit)
    local file=assert(io.open(path:gsub("^Interface\\AddOns\\",""):gsub("\\","/"),"rb"))
    local data=file:read("*a")
    file:close()
    local b={data:byte(1,18)}
    assert(b[1]==0 and b[2]==0 and b[17]==32 and b[18]==40,path)
    local width,height=b[13]+256*b[14],b[15]+256*b[16]
    assert(width>0 and height>0,path)
    if b[3]==2 then
        assert(#data==18+4*width*height,path)
        if visit then
            for i=0,width*height-1 do visit(i%width,math.floor(i/width),data:byte(22+i*4),width,height) end
        end
    else
        assert(b[3]==10 and #data<18+4*width*height,path)
        local cursor=19
        for y=1,height do
            local remaining=width
            while remaining>0 do
                local tag=assert(data:byte(cursor),path)
                local count=tag%128+1
                assert(count<=remaining,path)
                if visit then
                    for i=0,count-1 do
                        local alpha=data:byte(cursor+4+(tag>=128 and 0 or i*4))
                        if alpha>0 then visit(width-remaining+i,y-1,alpha,width,height) end
                    end
                end
                cursor=cursor+1+(tag>=128 and 4 or 4*count)
                remaining=remaining-count
            end
        end
        assert(cursor==#data+1,path)
    end
    return width,height
end
