"""Replay identical Lua 5.1 workloads against a Skycoat checkout or ZIP (requires lupa)."""
import argparse
import os
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory
from time import perf_counter
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
SCENES = ("clear", "snow", "rain", "sand")
REPLAY_SETUP = """
local dofileOriginal=dofile
function dofile(path)
    if path:sub(1,6)=="tests/" then path=fixture..path:sub(6) end
    return dofileOriginal(path)
end
local C
local kind=assert(({clear=0,snow=2,rain=1,sand=3})[scene])
local function setup(client)
    C=client
    dofile("tests/fixtures/tracker_fixture.lua")(C,8268353)
    local units=dofile("tests/fixtures/unit_fixture.lua")(C)
    dofile("tests/fixtures/target_frame_fixture.lua")(units,8036209)
    local atlas=C_Texture.GetAtlasInfo
    function C_Texture.GetAtlasInfo(name)
        if name:lower()=="ui-hud-unitframe-player-portraiton" then return {width=198,height=71} end
        return atlas(name)
    end
    SkycoatDB.player,SkycoatDB.target,SkycoatDB.tracker=true,true,true
    SkycoatDB.effectSetupComplete,SkycoatDB.effekt=true,3
    C.weather={type=kind,intensity=kind==0 and 0 or .9}
    C.hour,C.minute,C.day=19,30,false
end
local activeTimer
local function cancel(t) if activeTimer==t then activeTimer=nil end end
local timer={Cancel=cancel}
C_Timer={NewTimer=function(delay,callback)
    activeTimer=timer
    timer.at,timer.callback=C.clock+delay,callback
    return timer
end}
function GetTimePreciseSec() return sampleTime() end
function debugprofilestop() return sampleTime()*1000 end
-- The fixture installs native animation mocks and loads the native HUD and shared palettes.
local _,A=dofile("tests/fixtures/action_winter_fixture.lua")(1729,true,true,setup)
local driver
for _,frame in ipairs(C.frames) do if frame.events.WEATHER_CHANGED then driver=frame end end
assert(driver,"missing weather driver")
local dt=1/120
local function step()
    C.clock=C.clock+dt
    if activeTimer and C.clock>=timer.at then activeTimer=nil; timer.callback(timer) end
    local update=driver:GetScript("OnUpdate")
    if update then update(driver,dt); return 1 end
    return 0
end
"""
REPLAY_WARMUP = """
for i=1,warmupFrames or 1200 do step() end
local R=A.runtime
local function checkScene()
    for _,key in ipairs({"player","target","actionbar","tracker"}) do
        assert(A.profileRenderer:isBound(key),"profile missing: "..key)
    end
    local channel=({snow="fall",rain="rain",sand="blow"})[scene]
    if channel then
        assert(R.real[channel]>0 and A.profileRenderer:visibleRegionCount()>0,scene)
    end
end
"""
REPLAY = REPLAY_SETUP + REPLAY_WARMUP + """
local samples={}
for i=1,frames do samples[i]=0 end
collectgarbage("collect")
if allocations then collectgarbage("stop") end
local before=collectgarbage("count")
local total,updates=0,0
for i=1,frames do
    local start=sampleTime()
    updates=updates+step()
    local elapsed=(sampleTime()-start)*1000
    samples[i],total=elapsed,total+elapsed
end
local rate=(collectgarbage("count")-before)/(frames*dt)
collectgarbage("restart")
local retained=0
if allocations then
    collectgarbage("collect")
    retained=collectgarbage("count")-before
end
checkScene()
table.sort(samples)
return total/frames,samples[math.ceil(.95*frames)],samples[frames],rate,updates,retained
"""


def sample(package, scene, seconds, allocations, warmup=10):
    prev = Path.cwd()
    os.chdir(package)
    try:
        rt = LuaRuntime(unpack_returned_tuples=True)
        rt.globals().fixture = (ROOT / "tests").as_posix()
        rt.globals().sampleTime = perf_counter
        rt.globals().scene = scene
        rt.globals().frames = seconds * 120
        rt.globals().warmupFrames = warmup * 120
        rt.globals().allocations = allocations
        return rt.execute(REPLAY)
    finally:
        os.chdir(prev)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packages", nargs="+", type=Path)
    parser.add_argument("--seconds", type=int, default=20)
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--warmup", type=int, default=10, help="warm-up duration in simulated seconds")
    args = parser.parse_args()
    if min(args.seconds, args.runs) < 1 or args.warmup < 0:
        parser.error("seconds and runs must be positive and warmup must be nonnegative")
    with TemporaryDirectory() as tmp:
        roots = []
        for i, path in enumerate(args.packages):
            root = path.resolve()
            if root.is_file():
                root = Path(tmp) / str(i)
                with ZipFile(path) as archive:
                    for name in archive.namelist():
                        if name.startswith(("Skycoat/", "Skycoat_Palettes/", "Skycoat_Preview/", "Skycoat_BetterBlizzFrames/")) and name.endswith((".lua", ".toc")):
                            dest = (root / name).resolve()
                            if root not in dest.parents:
                                raise ValueError(name)
                            dest.parent.mkdir(parents=True, exist_ok=True)
                            dest.write_bytes(archive.read(name))
            roots.append((path.name or "checkout", root))
        print("scene,package,mean_ms,p95_ms,peak_ms,allocated_KiB_s,updates,retained_KiB", flush=True)
        for scene in SCENES:
            rows = {root: [] for _, root in roots}
            for n in range(args.runs):
                for _, root in (roots if n % 2 == 0 else reversed(roots)):
                    rows[root].append(sample(root, scene, args.seconds, False, args.warmup))
            for name, root in roots:
                memory = sample(root, scene, args.seconds, True, args.warmup)
                avg, p95, peak, _, updates, _ = map(median, zip(*rows[root]))
                print(f"{scene},{name},{avg:.4f},{p95:.4f},{peak:.4f},{memory[3]:.2f},{updates:g},{memory[5]:.2f}", flush=True)


if __name__ == "__main__":
    main()
