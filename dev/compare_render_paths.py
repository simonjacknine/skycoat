"""Count Lua 5.1 instructions and compare visible texture state on two checkouts."""
import argparse
from hashlib import sha256
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

from profile_frames import REPLAY_SETUP, REPLAY_WARMUP, ROOT


REPLAY = REPLAY_SETUP + r"""
local counts, getinfo = {}, debug.getinfo
local function countInstruction()
    local fn=getinfo(2,"f").func
    counts[fn]=(counts[fn] or 0)+1
end

-- Read the state submitted by both renderers after each frame, outside the
-- instruction counter. Number frame/texture slots in creation and paint order.
local frameIDs={}
local fields={"path","atlas","sub","layer","blend","x","y","w","h","angle","alpha","r","g","b"}
local function snapshot()
    local result={}
    local function add(value)
        if type(value)=="number" then value=string.format("%.17g",value) end
        result[#result+1]=tostring(value)
    end
    local function anchor(obj)
        if type(obj)~="table" then add(obj); return end
        local x,y=obj.x,obj.y
        if obj.GetCenter then x,y=obj:GetCenter() end
        add(frameIDs[obj]); add(obj.atlas); add(obj.path)
        add(x); add(y); add(obj.w); add(obj.h)
        add(obj.GetEffectiveScale and obj:GetEffectiveScale())
    end
    local function texture(t)
        for _,field in ipairs(fields) do add(t[field]) end
        for i=1,8 do add(t.uv and t.uv[i]); add(t.offsets and t.offsets[i]) end
        add(t.point); add(t.relativePoint); anchor(t.all)
    end
    for i,f in ipairs(C.frames) do frameIDs[f]=i end
    local visible=0
    for i,f in ipairs(C.frames) do
        if f:IsVisible() then
            for j,t in ipairs(f.textures) do
                if t.shown and t.alpha>0 and (t.path or t.atlas) then
                    visible=visible+1
                    add(i); add(j); add(f:GetFrameStrata()); add(f:GetFrameLevel())
                    add(f:GetEffectiveAlpha()); anchor(f.anchor or f.parent)
                    add(f.x); add(f.y); add(f.w); add(f.h); add(f:GetEffectiveScale())
                    texture(t)
                    add(#t.masks)
                    for _,mask in ipairs(t.masks) do texture(mask) end
                end
            end
        end
    end
    hashFrame(table.concat(result,"|"))
    return visible
end

-- Observe the anchor for ordinary SetPoint calls as well as SetAllPoints.
local setPoint=region.SetPoint
function region:SetPoint(point,target,relativePoint,x,y)
    setPoint(self,point,target,relativePoint,x,y)
    self.point,self.relativePoint,self.all=point,relativePoint,target
end
function region:SetTexCoord(...) self.uv={...} end
""" + REPLAY_WARMUP + """

local visible=0
for i=1,frames do
    debug.sethook(countInstruction,"",1)
    step()
    debug.sethook()
    visible=visible+snapshot()
end

local total,check=0,0
local rows={}
for fn,n in pairs(counts) do
    local info=getinfo(fn,"S")
    local source=info.source
    if source:sub(1,9)=="@Skycoat/" then
        total=total+n
        rows[#rows+1]={source:sub(2),info.linedefined,n}
        if fn==A.edgeClear then check=n end
    end
end
return rows,total,check,visible
"""


def replay(checkout, scene, seconds):
    previous = Path.cwd()
    os.chdir(checkout)
    try:
        runtime = LuaRuntime(unpack_returned_tuples=True)
        digest = sha256()

        def hash_frame(state):
            digest.update(state.encode())
            digest.update(b"\n")

        lua = runtime.globals()
        lua.fixture = (ROOT / "tests").as_posix()
        lua.sampleTime = lambda: 0  # Hold the CPU budget clock constant.
        lua.scene = scene
        lua.frames = seconds * 120
        lua.hashFrame = hash_frame
        rows, total, check, visible = runtime.execute(REPLAY)
        paths = []
        clip = check
        sources = {}
        for row in rows.values():
            source, line, count = row[1], row[2], row[3]
            if source not in sources:
                sources[source] = Path(source).read_text(encoding="utf-8").splitlines()
            name = sources[source][line - 1].strip()
            paths.append((count, f"{source}:{line} {name}"))
            if source == "Skycoat/EdgeLayout.lua" and name.startswith("local function touchesBlock("):
                clip += count
        return total, clip, visible, digest.hexdigest(), sorted(paths, reverse=True)
    finally:
        os.chdir(previous)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("updated", type=Path)
    parser.add_argument("--seconds", type=int, default=10)
    parser.add_argument("--scenes", nargs="+", choices=("clear", "snow", "brush", "rain", "sand"),
                        default=("clear", "snow", "brush", "rain", "sand"))
    args = parser.parse_args()
    if args.seconds < 1:
        parser.error("seconds must be positive")

    for scene in args.scenes:
        before = replay(args.baseline.resolve(), scene, args.seconds)
        after = replay(args.updated.resolve(), scene, args.seconds)
        assert before[2:4] == after[2:4], f"{scene}: visible texture state differs"
        print(f"{scene}: Lua {before[0]:,} -> {after[0]:,}; clipping {before[1]:,} -> {after[1]:,}; "
              f"{before[2]:,} identical visible texture states; SHA-256 {before[3]}", flush=True)
        for count, name in before[4][:8]:
            print(f"  {count:>10,}  {100 * count / before[0]:5.1f}%  {name}", flush=True)


if __name__ == "__main__":
    main()
