-- Just enough engine to run the game's own class builder, power grid and
-- device code: helpers that are C++ in the game, a game clock with threads,
-- and messages. Anything else the game files touch while loading becomes a
-- "hole": it can be called and indexed, and does nothing.

local hole = {}
setmetatable(hole, {
  __index = function() return hole end, __newindex = function() end,
  __call = function() return hole end, __concat = function() return "" end,
  __add = function() return 0 end, __sub = function() return 0 end,
  __mul = function() return 0 end, __div = function() return 0 end,
  __idiv = function() return 0 end, __unm = function() return 0 end,
  __len = function() return 0 end, __bor = function() return 0 end,
  __band = function() return 0 end, __bnot = function() return 0 end,
  __lt = function() return false end, __le = function() return false end,
})

-- The game's Lua iterates nil and false as empty tables.
local raw_pairs, raw_ipairs, raw_next = pairs, ipairs, next
function next(t, k) return raw_next(t or {}, k) end
function pairs(t) return raw_pairs(t or {}) end
function ipairs(t) return raw_ipairs(t or {}) end

empty_table = setmetatable({}, { __newindex = function() error("write to empty_table") end })
function empty_func() end
function return_true() return true end
function return_0() return 0 end
function return_100() return 100 end
function return_second(_, x) return x end
function assert(v, ...) return v, ... end   -- as in the release build

function MulDivRound(a, b, c) return (a * b + c // 2) // c end
function Min(a, b) return a < b and a or b end
function Max(a, b) return a > b and a or b end
function Clamp(x, a, b) return Min(Max(x, a), b) end
function procall(f, ...) return true, f(...) end   -- let errors reach the test

function table.find(t, a, b)
  for i, v in ipairs(t or {}) do
    if b == nil and v == a or b ~= nil and v[a] == b then return i end
  end
end
function table.insert_unique(t, v) if not table.find(t, v) then t[#t + 1] = v return true end end
function table.remove_entry(t, v) local i = t and table.find(t, v); if i then table.remove(t, i) end return i end
table.remove_value = table.remove_entry
function table.create_add(t, v) t = t or {}; t[#t + 1] = v; return t end
function table.create_add_unique(t, v) t = t or {}; table.insert_unique(t, v); return t end
function table.copy(t) local r = {}; for k, v in pairs(t) do r[k] = v end return r end
function table.icopy(t) local r = {}; for i, v in ipairs(t) do r[i] = v end return r end   -- array part only
function table.clear(t) for k in pairs(t) do t[k] = nil end return t end
function table.map(t, f) local r = {}; for k, v in pairs(t) do r[k] = f(v) end return r end
function table.keys(t) local r = {}; for k in pairs(t) do r[#r + 1] = k end return r end
function table.get(t, ...)
  for _, k in ipairs({ ... }) do t = type(t) == "table" and t[k] or nil end
  return t
end
function table.call_foreachi(t, f, ...)
  for _, v in ipairs(t) do local r = f(v, ...); if r then return r end end
end
function LastSetBit(x) for i = 0, 62 do if x & (1 << i) ~= 0 then return i end end end
function string.starts_with(s, p) return s:sub(1, #p) == p end

function SetupFuncCallTable(f)
  return setmetatable({}, { __call = function(_, ...) return f(...) end,
    __newindex = function(_, k, v) f(k, v) end })
end

---- messages
local handlers = {}
OnMsg = setmetatable({}, { __newindex = function(_, name, f)
  handlers[name] = handlers[name] or {}; table.insert(handlers[name], f)
end })
function Msg(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end
PostMsg = Msg
function MsgClear(name) handlers[name] = nil end

---- game clock and threads
local now, threads = 0, {}
function GameTime() return now end
function CreateGameTimeThread(f, ...)
  local args = table.pack(...)
  local th = { wake = now }
  th.co = coroutine.create(function() f(table.unpack(args, 1, args.n)) end)
  threads[#threads + 1] = th
  return th
end
function DeleteThread(th) if th then th.dead = true end end
function IsValidThread(th) return type(th) == "table" and th.co ~= nil and not th.dead end
function Sleep(ms) coroutine.yield(now + ms) end
function WaitWakeup() coroutine.yield(false) end
function Halt() coroutine.yield(false) end
function Wakeup(th) if th then th.wake = now end end
local current
function CurrentThread() return current end
PeriodicRepeatThreads = {}
function MapGameTimeRepeat(name, _, f)
  PeriodicRepeatThreads[name] = CreateGameTimeThread(function() while true do f() end end)
end
function MapVar(name, v) rawset(_G, name, v) end
GameVar, PersistableGlobals = MapVar, {}

-- Runs everything due up to `ms` from now.
function advance(ms)
  local stop, steps = now + ms, 0
  while true do
    local due
    for _, th in ipairs(threads) do
      if not th.dead and th.wake and th.wake <= stop and (not due or th.wake < due.wake) then due = th end
    end
    if not due then break end
    steps = steps + 1
    if steps > 20000 then error("threads never settle") end
    now = Max(now, due.wake)
    due.wake = false
    current = due
    local ok, wake = coroutine.resume(due.co)
    current = nil
    if not ok then error(wake) end
    if coroutine.status(due.co) == "dead" then due.dead = true
    else due.wake = due.wake or wake end
  end
  now = stop
end

---- objects
function IsKindOf(o, class)
  return type(o) == "table" and (o.class == class or (o.__ancestors or {})[class] == true)
end
function IsValid(o) return type(o) == "table" and o.__valid == true end
function IsBeingDestructed() return false end
function IsVirtual() return false end
function IsConstructionFinished() return true end
function ObjModified() end
ObjModifiedDelayed, PlayFX, ExecuteProcess, Notify = ObjModified, ObjModified, ObjModified, ObjModified
function SuspendPassEdits() end
ResumePassEdits = SuspendPassEdits
SuspendThreadDebugHook, ResumeThreadDebugHook, ResolveThreadDebugHook = empty_func, empty_func, empty_func
function T() return "" end

FirstLoad, Loading = true, true
Platform = {}
config = { Mods = true }
const = setmetatable({ HourDuration = 40000, DayDuration = 960000, SlabSizeX = 1, SlabSizeY = 1, SlabSizeZ = 1,
  Gameplay = { PowerDeviceConnectionSlabs = 1 } }, { __index = function() return hole end })
SavegameFixups, NetSyncEvents = {}, {}
Players = {}
-- Base object classes that live in files the tests don't need.
function define_base_classes()
  DefineClass.InitDone = { __parents = {} }
  function InitDone:new(o)
    o = setmetatable(o or {}, self); o.__valid = true
    if o.Init then o:Init() end
    return o
  end
  function InitDone:delete() self:Done(); self.__valid = false end
  InitDone.Init, InitDone.Done = empty_func, empty_func
  RecursiveCallMethods.Init, AutoResolveMethods.Init = "call", "call"
  AutoResolveMethods.Done = "call"
  DefineClass.Object = { __parents = { "InitDone" } }
  -- What a device needs from the rest of the engine.
  DefineClass.TestDevice = { __parents = { "Object" } }
  function TestDevice:IsSyncObject() return true end
  function TestDevice:IsVirtual() return false end
  function TestDevice:IsBeingMoved() return false end
  function TestDevice:IsDestroyed() return false end
  function TestDevice:IsValidPos() return true end
  function TestDevice:GetEntity() return "" end
  function TestDevice:HasMember(m) return self[m] ~= nil end
  function IsValidEntity() return false end
end
-- Parents from game files the tests don't load.
function OnMsg.ClassesGenerate(classdefs)
  for _, def in pairs(classdefs) do
    local parents = {}
    for _, p in ipairs(def.__parents or {}) do
      if classdefs[p] then parents[#parents + 1] = p end
    end
    def.__parents = parents
  end
end
function use_holes() setmetatable(_G, { __index = function() return hole end }) end
function stop_holes() setmetatable(_G, nil) end
