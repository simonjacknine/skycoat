local _, A = ...

local function smooth(x)
    x = math.max(0, math.min(1, x))
    return x*x*(3-2*x)
end
A.smooth = smooth

local modulus = 2147483647
-- A private Park–Miller sequence. Products stay exact in Lua 5.1 doubles.
function A.hash(seed, salt)
    local n = ((seed + salt*69621) % (modulus-1))+1
    n=(n*48271)%modulus
    return (n*48271)%modulus
end
function A.unit(seed, salt) return A.hash(seed,salt)/modulus end

local exp=math.exp
local function approach(value, target, rate, dt)
    if value==target then return target end
    local v=target+(value-target)*exp(-rate*dt)
    if math.abs(target-v)<.00025 then return target end
    return v
end
A.approach=approach
