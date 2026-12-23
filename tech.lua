-- ===== FILE: 01_core.lua =====
-- ============================================================================
-- TECH HUB v1.0.0 - Standalone Blox Fruits Toolkit
-- Self-contained: khong loadstring tu URL, khong tai UI ngoai, khong webhook.
-- Hotkeys mac dinh: RightShift = an/hien menu | End = go hoan toan script.
-- ============================================================================

local Env = (type(getgenv) == "function" and getgenv()) or _G
local Old = rawget(Env, "Tech")
if type(Old) == "table" and type(Old.Destroy) == "function" then
    pcall(Old.Destroy)
end

local function GS(name)
    local ok, service = pcall(function()
        return game:GetService(name)
    end)
    if ok then return service end
    return nil
end

local S = {
    Players = GS("Players"),
    RS = GS("ReplicatedStorage"),
    Run = GS("RunService"),
    Tween = GS("TweenService"),
    UIS = GS("UserInputService"),
    Http = GS("HttpService"),
    Teleport = GS("TeleportService"),
    Lighting = GS("Lighting"),
    CoreGui = GS("CoreGui"),
    StarterGui = GS("StarterGui"),
    Stats = GS("Stats"),
    VU = GS("VirtualUser"),
    VIM = GS("VirtualInputManager"),
}

local plr = S.Players and S.Players.LocalPlayer
if not plr then
    error("[Tech] Khong tim thay LocalPlayer. Hay chay script trong client Blox Fruits.")
end

local HUB = {
    Name = "Tech",
    Version = "1.0.0",
    Alive = true,
    Conns = {},
    Threads = {},
    UIRefs = {},       -- key -> list function(val) cap nhat visual control
    ChangeHooks = {},  -- key -> list function(newVal, oldVal)
    Logs = {},
    ErrorLog = {},
    Status = "San sang",
    StatusErr = false,
    CurrentTarget = nil,
    TargetLabel = "--",
    HoldCF = nil,
    HoldUntil = 0,
    FarmNoclip = false,
    ActiveTween = nil,
    TweenGoalPos = nil,
    TweenBusyTag = nil,
    ManualTweens = {},
    VisitedServers = {},
    SetSpawnAuto = false,
    LastManualTp = 0,
    SavedSpots = {},
    SavedSpotOrder = {},
    UILayoutDirty = false,
    FarmKeys = {
        "AutoLevel", "AutoMob", "FarmNear", "AutoBoss", "AutoMastery",
        "AutoMaterial", "AutoChest", "AutoRaid", "AutoFruitDrop",
        "AutoSequence", "AutoSeaEvent",
    },
    FarmModeByKey = {
        AutoLevel = "Level", AutoMob = "Mob", FarmNear = "Near",
        AutoBoss = "Boss", AutoMastery = "Mastery", AutoMaterial = "Material",
        AutoChest = "Chest", AutoRaid = "Raid", AutoFruitDrop = "Fruit",
        AutoSequence = "Sequence", AutoSeaEvent = "SeaEvent",
    },
    PrefKeys = {
        Weapon = true, UseSpecificWeapon = true, SelectedTool = true,
        Height = true, FarmPos = true, TweenSpeed = true, Bring = true,
        BringRange = true, RandomPos = true, FastAttack = true,
        AttackDelay = true, SkillZ = true, SkillX = true, SkillC = true,
        SkillV = true, SkillDelay = true, Boss = true, BossQuest = true,
        SelectedMob = true, MobUseQuest = true, Material = true,
        MaterialMob = true, RaidChip = true, RaidStopFrag = true,
        StatCap = true, StatBatch = true, MasteryMode = true, MasteryCat = true,
        SupportCat = true, HealthSwitch = true, MasteryMob = true,
        MasteryTool = true, MasterySkills = true, SeaEventType = true,
        SeaHeight = true, HopMaxPlayers = true, AntiAFK = true,
        LowCpu = true, UIKeyName = true, AutoStoreFruit = true,
        AutoAbandonOther = true,
    },
    DirtyConfig = false,
    LastConfigChange = 0,
    Destroyed = false,
}

-- Forward declarations: cac module gan gia tri truoc khi Boot chay.
local Defaults, Bounds, Choices, Config
local Data, Util, Move, Combat, QuestSys, Farm
local Items, Shop, PlayerMod, Vis, UI
local API = {}

local function CleanCopyDefaults(src)
    local out = {}
    for k, v in pairs(src) do out[k] = v end
    return out
end

Config = {}

local function AddLog(text, isErr)
    local msg = "[" .. tostring(HUB.Name) .. "] " .. tostring(text)
    if isErr then
        if type(warn) == "function" then warn(msg) end
    elseif Config and Config.PrintLogs == true then
        if type(print) == "function" then print(msg) end
    end
    local line = string.format("%.1f %s", os.clock(), tostring(text))
    HUB.Logs[#HUB.Logs + 1] = line
    if #HUB.Logs > 80 then table.remove(HUB.Logs, 1) end
    if isErr then
        HUB.ErrorLog[#HUB.ErrorLog + 1] = line
        if #HUB.ErrorLog > 40 then table.remove(HUB.ErrorLog, 1) end
    end
end

local function SetStatus(text, isErr)
    HUB.Status = tostring(text or "")
    HUB.StatusErr = isErr and true or false
end

local function TrackConn(conn)
    if conn then HUB.Conns[#HUB.Conns + 1] = conn end
    return conn
end

local function SafeBind(signal, fn)
    if not signal or type(signal.Connect) ~= "function" then return nil end
    local ok, conn = pcall(function() return signal:Connect(fn) end)
    if ok and conn then return TrackConn(conn) end
    local ok2, conn2 = pcall(function() return signal:connect(fn) end)
    if ok2 and conn2 then return TrackConn(conn2) end
    return nil
end

-- ============================================================================
-- Util: phep kiem tra an toan dung chung cho toan bo script
-- ============================================================================
Util = {}
Util.InWorkspaceCacheT = 0

function Util.InWorkspace(inst)
    if not inst then return false end
    local cur = inst
    for _ = 1, 80 do
        if cur == workspace then return true end
        local ok, par = pcall(function() return cur.Parent end)
        if not ok or not par then return false end
        cur = par
    end
    return false
end

function Util.CleanMob(name)
    local s = tostring(name or "")
    s = s:gsub("%s*%[[Ll][Vv]%.%s*%d+%]", "")
    s = s:gsub("%s*%[[Ll][Vv]%.%s*MAX%]", "")
    s = s:gsub("%s*%[[Ll]evel%s*%d+%]", "")
    s = s:gsub("%s*%([Ll][Vv]%.%s*%d+%)", "")
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+$", "")
    return s
end

function Util.ToList(v)
    if v == nil then return {} end
    if type(v) == "table" then return v end
    return { v }
end

-- So sanh ten mob: bo duoi [Lv. ...], khong nham "Pirate" voi "Pirate Millionaire".
function Util.SameMob(a, b)
    local na = Util.CleanMob(a):lower()
    local nb = Util.CleanMob(b):lower()
    if na == "" or nb == "" then return false end
    if na == nb then return true end
    -- Xu ly so nhieu don gian: "Trainees" vs "Trainee", "Bandits" vs "Bandit"
    local sa = na:gsub("s$", "")
    local sb = nb:gsub("s$", "")
    if #sa >= 3 and sa == sb then return true end
    return false
end

function Util.MatchMobName(instName, mobOrList)
    for _, target in ipairs(Util.ToList(mobOrList)) do
        if target and Util.SameMob(instName, target) then return true end
    end
    return false
end

-- Chi dung cho nhan GUI quest (vd "Defeat 8 Bandits", "Defeat Orbitus").
-- So khop dung cum ten quai sau "Defeat N" (khong nham "Pirate" voi "Pirate Millionaire").
function Util.TitleHasMob(title, mobOrList)
    local clean = Util.CleanMob(title):lower()
    if clean == "" then return false end
    local rest = clean:match("defeat%s+%d+%s+(.+)$") or clean
    rest = rest:gsub("^%s+", ""):gsub("%s+$", "")
    if rest == "" then return false end
    for _, m in ipairs(Util.ToList(mobOrList)) do
        local key = Util.CleanMob(m):lower()
        if #key >= 3 then
            if rest == key or Util.SameMob(rest, key) then return true end
        end
    end
    return false
end

function Util.Humanoid(model)
    if not model then return nil end
    local ok, hum = pcall(function() return model:FindFirstChildOfClass("Humanoid") end)
    if ok and hum then return hum end
    local h = model:FindFirstChild("Humanoid")
    return h
end

function Util.Alive(model)
    if not model or not Util.InWorkspace(model) then return false end
    local hum = Util.Humanoid(model)
    if hum then
        local ok, hp = pcall(function() return hum.Health end)
        if ok and tonumber(hp) and hp <= 0 then return false end
        return true
    end
    local hv = model:FindFirstChild("Health")
    if hv then
        local ok, val = pcall(function() return tonumber(hv.Value) end)
        if ok and val ~= nil then return val > 0 end
    end
    return false
end

function Util.HealthInfo(model)
    local hum = Util.Humanoid(model)
    if hum then
        local hp = tonumber(hum.Health) or 0
        local mh = tonumber(hum.MaxHealth) or math.max(hp, 1)
        return hp, mh
    end
    local hv = model and model:FindFirstChild("Health")
    if hv then
        local hp = tonumber(hv.Value) or 0
        local mv = model:FindFirstChild("MaxHealth")
        local mh = (mv and tonumber(mv.Value)) or model:GetAttribute("MaxHealth") or math.max(hp, 1)
        if mh <= 0 then mh = math.max(hp, 1) end
        return hp, mh
    end
    return 0, 1
end

function Util.ToCFrame(v)
    if v == nil then return nil end
    local t = typeof(v)
    if t == "CFrame" then return v end
    if t == "Vector3" then return CFrame.new(v) end
    if type(v) == "table" and t ~= "Vector3" and v.Position then
        return Util.ToCFrame(v.Position)
    end
    if type(v) == "table" and v.X and v.Y and v.Z and t ~= "CFrame" then
        local ok, cf = pcall(function() return CFrame.new(v.X, v.Y, v.Z) end)
        if ok then return cf end
    end
    local okP, cfP = pcall(function() return v:GetPivot() end)
    if okP and cfP then return cfP end
    local okC, cfC = pcall(function() return v.CFrame end)
    if okC and cfC then return Util.ToCFrame(cfC) end
    local okPos, posV = pcall(function() return v.Position end)
    if okPos and posV then return Util.ToCFrame(posV) end
    return nil
end

function Util.RootPart(model)
    if not model then return nil end
    local root = model:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then return root end
    local okP, pp = pcall(function() return model.PrimaryPart end)
    if okP and pp and pp:IsA("BasePart") then return pp end
    local okB, bp = pcall(function() return model:FindFirstChildWhichIsA("BasePart", true) end)
    if okB and bp then return bp end
    if model:IsA("BasePart") then return model end
    return nil
end

function Util.PosOf(obj)
    local cf = Util.ToCFrame(obj)
    return cf and cf.Position or nil
end

function Util.LookAt(pos, targetPos)
    if not pos then return nil end
    local lp = targetPos or (pos + Vector3.new(0, 0, -1))
    local ok, cf = pcall(function() return CFrame.lookAt(pos, lp) end)
    if ok and cf then return cf end
    return CFrame.new(pos)
end

function Util.MyChar()
    return plr.Character
end

function Util.MyRoot()
    local c = plr.Character
    return c and c:FindFirstChild("HumanoidRootPart") or nil
end

function Util.MyHum()
    local c = plr.Character
    return c and Util.Humanoid(c) or nil
end

function Util.CharAlive()
    local hum = Util.MyHum()
    local root = Util.MyRoot()
    return (hum ~= nil and hum.Health > 0 and root ~= nil), root, hum
end

function Util.Level()
    local ok, v = pcall(function()
        local d = plr:FindFirstChild("Data")
        local lv = d and d:FindFirstChild("Level")
        return lv and tonumber(lv.Value) or nil
    end)
    if ok and v then return v end
    local ok2, v2 = pcall(function()
        local ls = plr:FindFirstChild("leaderstats")
        local lv = ls and (ls:FindFirstChild("Level") or ls:FindFirstChild("Lvl"))
        return lv and tonumber(lv.Value) or 1
    end)
    if ok2 and v2 then return v2 end
    return 1
end

function Util.TeamName()
    local t = plr.Team
    return t and tostring(t.Name) or ""
end

function Util.DataNumber(names)
    for _, n in ipairs(names) do
        local ok, v = pcall(function()
            local d = plr:FindFirstChild("Data")
            local obj = d and d:FindFirstChild(n)
            if obj then return tonumber(obj.Value) end
        end)
        if ok and v ~= nil then return v end
        local ok2, v2 = pcall(function()
            local ls = plr:FindFirstChild("leaderstats")
            local obj = ls and ls:FindFirstChild(n)
            if obj then return tonumber(obj.Value) end
        end)
        if ok2 and v2 ~= nil then return v2 end
    end
    return 0
end

Util.Unpack = function(list)
    local u = table.unpack or unpack
    return u(list)
end

function Util.InvokeCommF(list)
    local ok, res = pcall(function()
        local rem = S.RS and S.RS:FindFirstChild("Remotes")
        local cf = rem and rem:FindFirstChild("CommF_")
        if not cf then error("CommF_ missing") end
        return cf:InvokeServer(Util.Unpack(list))
    end)
    if ok then return true, res end
    return false, res
end

function Util.InvokeNet(pathName, argsList)
    local ok, res = pcall(function()
        local mods = S.RS and S.RS:FindFirstChild("Modules")
        local net = mods and mods:FindFirstChild("Net")
        local rem = net and net:FindFirstChild(pathName)
        if not rem and net and pathName and pathName:find("/", 1, true) then
            local folderName, itemName = pathName:match("^([^/]+)/(.+)$")
            local subF = folderName and net:FindFirstChild(folderName)
            rem = (subF and subF:FindFirstChild(itemName)) or nil
        end
        if not rem then error("Net remote missing: " .. tostring(pathName)) end
        return rem:InvokeServer(Util.Unpack(argsList or {}))
    end)
    if ok then return true, res end
    return false, res
end

function Util.ToLoop(label, interval, checkFn, stepFn)
    local th = task.spawn(function()
        while HUB.Alive and not HUB.Destroyed do
            task.wait(interval or 0.3)
            if HUB.Alive and not HUB.Destroyed then
                local canRun = true
                if checkFn then
                    local okC, pass = pcall(checkFn)
                    canRun = (okC and pass and true or false)
                    if not okC then
                        AddLog(label .. " (dieu kien): " .. tostring(pass), true)
                        task.wait(2)
                    end
                end
                if canRun and HUB.Alive and not HUB.Destroyed then
                    local ok, err = pcall(stepFn)
                    if not ok then
                        AddLog(label .. ": " .. tostring(err), true)
                        SetStatus(label .. " bi loi (xem Cai dat)", true)
                        task.wait(2)
                    end
                end
            end
        end
    end)
    if th then HUB.Threads[#HUB.Threads + 1] = th end
    return th
end

function Util.SetHold(cf)
    HUB.HoldCF = cf
end

-- Muc tieu spawn: _WorldOrigin.EnemySpawns la nguon toa do chuan cua game (cap nhat theo rework).
function Util.EnemySpawnFolder()
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local f = (wo and wo:FindFirstChild("EnemySpawns")) or workspace:FindFirstChild("EnemySpawns")
    return f
end

-- Config Setter trung tam: moi toggle/slider/dropdown deu di qua day.
local function FireList(list, a, b)
    if not list then return end
    for _, fn in ipairs(list) do pcall(fn, a, b) end
end

function API.Set(key, value)
    if Defaults[key] == nil then
        AddLog("Config key la khong ton tai: " .. tostring(key), true)
        return false
    end
    local defType = type(Defaults[key])
    if type(value) ~= defType then return false end
    if defType == "number" and (value ~= value or value == math.huge or value == -math.huge) then
        value = Defaults[key]
    end
    if defType == "number" and Bounds[key] then
        local mn, mx = Bounds[key][1], Bounds[key][2]
        if value < mn then value = mn end
        if value > mx then value = mx end
        if value ~= value or value == math.huge or value == -math.huge then value = Defaults[key] end
    end

    local old = Config[key]
    if HUB.FarmModeByKey[key] and value == true then
        -- Hai loai farm cung luc se giat vi tri / bring nguoc nhau -> khoa loai tru nhau.
        for _, other in ipairs(HUB.FarmKeys) do
            if other ~= key and Config[other] then
                Config[other] = false
                FireList(HUB.UIRefs[other], false)
            end
        end
        if Farm and Farm.OnExclusiveSwitch then pcall(Farm.OnExclusiveSwitch, key) end
    end

    Config[key] = value
    if key == "Material" and Farm and Farm.SyncMaterialMob then
        pcall(Farm.SyncMaterialMob)
    end

    FireList(HUB.ChangeHooks[key], value, old)
    FireList(HUB.UIRefs[key], value)

    if HUB.PrefKeys[key] then
        HUB.DirtyConfig = true
        HUB.LastConfigChange = os.clock()
    end
    return true
end

function API.Get(key)
    return Config[key]
end

local function GetCurrentFarmMode()
    for _, k in ipairs(HUB.FarmKeys) do
        if Config[k] then return HUB.FarmModeByKey[k], k end
    end
    return "None", nil
end
HUB.GetFarmMode = GetCurrentFarmMode
API.GetFarmMode = GetCurrentFarmMode

local function OnChange(key, fn)
    HUB.ChangeHooks[key] = HUB.ChangeHooks[key] or {}
    HUB.ChangeHooks[key][#HUB.ChangeHooks[key] + 1] = fn
end
HUB.OnChange = OnChange

-- ===== FILE: 02_data.lua =====
-- ============================================================================
-- DATA: PlaceId, Quest fallback (chuan 2026 + live Quests module override),
-- Boss, Material, Raid, Entrance va Config Defaults.
-- ============================================================================
Data = (function()
    local M = {}
    local function V(x, y, z) return Vector3.new(x, y, z) end

    M.PlaceToSea = {
        [2753915549] = 1, [85211729168715] = 1,
        [4442272183] = 2, [79091703265657] = 2,
        [7449423635] = 3, [100117331123089] = 3,
    }

    M.SeaMin = { [1] = 0, [2] = 700, [3] = 1500 }
    M.SeaMax = { [1] = 699, [2] = 1499, [3] = 99999 }
    M.NormalGrindCap = 2800

    M.BossList = {
        [1] = {
            "The Gorilla King", "Chef", "Bobby", "The Saw", "Yeti", "Mob Leader", "Mob Boss",
            "Vice Admiral", "Saber Expert", "Warden", "Chief Warden", "Swan",
            "Magma General", "Magma Admiral", "Fishman Lord", "Sky Warlord",
            "Wysper", "Lightning God", "Thunder God", "Cyborg", "Ice Admiral",
            "Greybeard",
        },
        [2] = {
            "Diamond", "Jeremy", "Fajita", "Orbitus", "Don Swan", "Smoke Admiral",
            "Awakened Ice Admiral", "Tide Keeper", "Darkbeard", "Cursed Captain", "Order",
        },
        [3] = {
            "Stone", "Hydra Leader", "Kilo Admiral", "Captain Elephant",
            "Beautiful Pirate", "Cake Queen", "Dough King", "Longma", "Soul Reaper",
            "rip_indra True Form", "Tyrant of the Skies", "Island Empress",
        },
    }

    -- Ten cu trong hub goc tuong ung boss moi sau Update 30 (Sea 1 rework).
    M.BossAliases = {
        Bobby = { "Bobby", "Chef" },
        Wysper = { "Wysper", "Sky Warlord" },
        ["Sky Warlord"] = { "Sky Warlord", "Wysper" },
        ["Thunder God"] = { "Thunder God", "Lightning God" },
        ["Lightning God"] = { "Lightning God", "Thunder God" },
        ["Magma Admiral"] = { "Magma Admiral", "Magma General" },
        ["Magma General"] = { "Magma General", "Magma Admiral" },
        ["Mob Leader"] = { "Mob Leader", "Mob Boss" },
        ["Mob Boss"] = { "Mob Boss", "Mob Leader" },
        ["Fajita"] = { "Fajita", "Orbitus" },
        ["Orbitus"] = { "Orbitus", "Fajita" },
    }

    M.BossQuestNpc = {
        ["The Gorilla King"] = "Adventurer",
        Chef = "Pirate Adventurer", Bobby = "Pirate Adventurer",
        Yeti = "Villager", ["Vice Admiral"] = "Marine", Warden = "Head Jailer",
        ["Magma Admiral"] = "The Mayor", ["Magma General"] = "The Mayor",
        ["Fishman Lord"] = "King Neptune", Wysper = "Mole", ["Sky Warlord"] = "Mole",
        ["Thunder God"] = "Sky Quest Giver 2", ["Lightning God"] = "Sky Quest Giver 2",
        Cyborg = "Freezeburg Quest Giver",
        Diamond = "Area 1 Quest Giver", Jeremy = "Area 2 Quest Giver",
        ["Smoke Admiral"] = "Ice Quest Giver",
        ["Awakened Ice Admiral"] = "Frost Quest Giver",
        ["Tide Keeper"] = "Forgotten Quest Giver",
        Stone = "Pirate Port Quest Giver", ["Hydra Leader"] = "Hydra Town Quest Giver",
        ["Kilo Admiral"] = "Marine Tree Quest Giver",
        ["Captain Elephant"] = "Deep Forest Quest Giver",
        ["Beautiful Pirate"] = "Deep Forest Area 2 Quest Giver",
        ["Cake Queen"] = "Ice Cream Quest Giver",
        ["Orbitus"] = "Marine Quest Giver", ["Fajita"] = "Marine Quest Giver",
    }

    -- Toa do du phong lay tu ban user dan (chi dung sau khi EnemySpawns/NPCs live khong co).
    M.BossPos = {
        ["The Gorilla King"] = V(-1100, 20, -510),
        Bobby = V(-1087, 47, 4040), Chef = V(-1087, 47, 4040),
        ["The Saw"] = V(-785, 72, 1604), Yeti = V(1219, 138, -1488),
        ["Mob Leader"] = V(-2845, 8, 5357), ["Vice Admiral"] = V(-5007, 88, 4353),
        ["Saber Expert"] = V(-1459, 30, -51),
        Warden = V(5278, 3, 944), ["Chief Warden"] = V(5207, 1, 815),
        Swan = V(5325, 7, 720),
        ["Magma Admiral"] = V(-5766, 83, 8718), ["Magma General"] = V(-5766, 83, 8718),
        ["Fishman Lord"] = V(61260, 31, 1193), Wysper = V(-7866, 5576, -547),
        ["Sky Warlord"] = V(-7866, 5576, -547),
        ["Thunder God"] = V(-7995, 5761, -2089), ["Lightning God"] = V(-7995, 5761, -2089),
        Cyborg = V(6094, 74, 3826), Greybeard = V(-5081, 85, 4257),
        ["Don Swan"] = V(2285, 15, 905),
        Stone = V(-712, 100, 5712),
    }

    M.MaterialList = {
        [1] = { "Leather + Scrap Metal", "Angel Wings", "Magma Ore", "Fish Tail" },
        [2] = { "Leather + Scrap Metal", "Radioactive Material", "Ectoplasm", "Mystic Droplet", "Magma Ore", "Vampire Fang" },
        [3] = { "Scrap Metal", "Demonic Wisp", "Conjured Cocoa", "Dragon Scale", "Gunpowder", "Fish Tail", "Mini Tusk" },
    }

    M.MaterialMobs = {
        ["Leather + Scrap Metal"] = {
            [1] = { "Brute", "Pirate", "Gorilla" },
            [2] = { "Swan Pirate", "Raider", "Mercenary" },
            [3] = { "Pirate Millionaire", "Pistol Billionaire" },
        },
        ["Angel Wings"] = { [1] = { "Shanda", "Royal Squad", "Royal Soldier", "God's Guard", "Sky Warlord", "Wysper", "Lightning God", "Thunder God" } },
        ["Magma Ore"] = {
            [1] = { "Military Spy", "Military Soldier", "Magma General", "Magma Admiral" },
            [2] = { "Magma Ninja", "Lava Pirate" },
        },
        ["Fish Tail"] = {
            [1] = { "Fishman Warrior", "Fishman Commando" },
            [3] = { "Fishman Raider", "Fishman Captain" },
        },
        ["Radioactive Material"] = { [2] = { "Factory Staff" } },
        ["Ectoplasm"] = { [2] = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" } },
        ["Mystic Droplet"] = { [2] = { "Water Fighter", "Sea Soldier" } },
        ["Vampire Fang"] = { [2] = { "Vampire", "Zombie" } },
        ["Scrap Metal"] = { [3] = { "Pirate Millionaire", "Pistol Billionaire", "Marine Commodore", "Musketeer Pirate" } },
        ["Demonic Wisp"] = { [3] = { "Demonic Soul", "Reborn Skeleton", "Living Zombie", "Posessed Mummy", "Possessed Mummy" } },
        ["Conjured Cocoa"] = { [3] = { "Cocoa Warrior", "Chocolate Bar Battler", "Sweet Thief" } },
        ["Dragon Scale"] = { [3] = { "Dragon Crew Warrior", "Dragon Crew Archer", "Hydra Enforcer", "Venomous Assailant" } },
        ["Gunpowder"] = { [3] = { "Pistol Billionaire", "Musketeer Pirate", "Pirate Millionaire" } },
        ["Mini Tusk"] = { [3] = { "Mythological Pirate" } },
    }

    M.DungeonTables = {
        "Flame", "Ice", "Quake", "Light", "Dark", "String", "Rumble", "Magma",
        "Human: Buddha", "Sand", "Bird: Phoenix", "Dough",
    }

    M.MarineStarter = { min = 0, mob = "Trainee", qnpc = "Marine Leader", q = "MarineQuest", qi = 1, mobs = { "Trainee", "Trainees" } }

    -- Danh sach level tu Bang Quest chinh thuc (den 2725 / cap EXP 2800).
    -- q/qpos chi la fallback: QuestSys luon uu tien module Quests va EnemySpawns cua game.
    local function Q(min, mob, qnpc, q, qi, pos, mobs)
        return { min = min, mob = mob, qnpc = qnpc, q = q, qi = qi, pos = pos, mobs = mobs or { mob } }
    end

    M.LevelDB = { [1] = {}, [2] = {}, [3] = {} }
    local s1 = M.LevelDB[1]
    local l1 = {
        Q(0, "Bandit", "Bandit Quest Giver", "BanditQuest1", 1, nil),
        Q(10, "Monkey", "Adventurer", "JungleQuest", 1, nil),
        Q(15, "Gorilla", "Adventurer", "JungleQuest", 2, nil),
        Q(20, "The Gorilla King", "Adventurer", "JungleQuest", 3, V(-1129, 40, -525), { "The Gorilla King", "Gorilla King" }),
        Q(30, "Pirate", "Pirate Adventurer", "BuggyQuest1", 1, nil),
        Q(40, "Brute", "Pirate Adventurer", "BuggyQuest1", 2, nil),
        Q(55, "Chef", "Pirate Adventurer", "BuggyQuest1", 3, nil, { "Chef", "Bobby" }),
        Q(60, "Desert Bandit", "Desert Adventurer", "DesertQuest", 1, nil),
        Q(75, "Desert Officer", "Desert Adventurer", "DesertQuest", 2, nil),
        Q(90, "Snow Bandit", "Villager", "SnowQuest", 1, nil),
        Q(100, "Snowman", "Villager", "SnowQuest", 2, nil),
        Q(105, "Yeti", "Villager", "SnowQuest", 3, nil),
        Q(120, "Chief Petty Officer", "Marine", "MarineQuest2", 1, nil),
        Q(130, "Vice Admiral", "Marine", "MarineQuest2", 2, nil),
        Q(150, "Sky Bandit", "Sky Adventurer", "SkyQuest", 1, nil),
        Q(175, "Dark Master", "Sky Adventurer", "SkyQuest", 2, nil),
        Q(190, "Prisoner", "Jail Keeper", "PrisonerQuest", 1, nil),
        Q(210, "Dangerous Prisoner", "Jail Keeper", "PrisonerQuest", 2, nil),
        Q(225, "Ruthless Prisoner", "Head Jailer", nil, 1, nil),
        Q(230, "Warden", "Head Jailer", "ImpelQuest", 1, V(5278, 3, 944)),
        Q(250, "Toga Warrior", "Colosseum Quest Giver", "ColosseumQuest", 1, nil),
        Q(275, "Gladiator", "Colosseum Quest Giver", "ColosseumQuest", 2, nil),
        Q(300, "Military Soldier", "The Mayor", "MagmaQuest", 1, nil),
        Q(325, "Military Spy", "The Mayor", "MagmaQuest", 2, nil),
        Q(350, "Magma General", "The Mayor", "MagmaQuest", 3, nil, { "Magma General", "Magma Admiral" }),
        Q(375, "Fishman Warrior", "King Neptune", "FishmanQuest", 1, V(60878, 18, 1544)),
        Q(400, "Fishman Commando", "King Neptune", "FishmanQuest", 2, nil),
        Q(425, "Fishman Lord", "King Neptune", "FishmanQuest", 3, V(61260, 31, 1193)),
        Q(450, "God's Guard", "Mole", "SkyExp1Quest", 1, nil),
        Q(475, "Shanda", "Mole", "SkyExp1Quest", 2, nil),
        Q(500, "Sky Warlord", "Mole", "SkyExp1Quest", 3, nil, { "Sky Warlord", "Wysper" }),
        Q(525, "Royal Squad", "Sky Quest Giver 2", "SkyExp2Quest", 1, nil),
        Q(550, "Royal Soldier", "Sky Quest Giver 2", "SkyExp2Quest", 2, nil),
        Q(575, "Lightning God", "Sky Quest Giver 2", "SkyExp2Quest", 3, nil, { "Lightning God", "Thunder God" }),
        Q(625, "Galley Pirate", "Freezeburg Quest Giver", "FountainQuest", 1, nil),
        Q(650, "Galley Captain", "Freezeburg Quest Giver", "FountainQuest", 2, nil),
        Q(675, "Cyborg", "Freezeburg Quest Giver", "FountainQuest", 3, V(6094, 74, 3826)),
    }
    for _, v in ipairs(l1) do s1[#s1 + 1] = v end

    local s2 = M.LevelDB[2]
    local l2 = {
        Q(700, "Raider", "Area 1 Quest Giver", "Area1Quest", 1, V(-737, 39, 2393)),
        Q(725, "Mercenary", "Area 1 Quest Giver", "Area1Quest", 2, V(-1598, 126, 2255)),
        Q(750, "Diamond", "Area 1 Quest Giver", "Area1Quest", 3, V(-1577, 198, 14)),
        Q(775, "Swan Pirate", "Area 2 Quest Giver", "Area2Quest", 1, V(1065, 138, 1325)),
        Q(800, "Factory Staff", "Area 2 Quest Giver", "Area2Quest", 2, V(-150, 73, 1700)),
        Q(850, "Jeremy", "Area 2 Quest Giver", "Area2Quest", 3, V(2007, 449, 854)),
        Q(875, "Marine Lieutenant", "Marine Quest Giver", nil, 1, V(-2800, 75, -4200)),
        Q(900, "Marine Captain", "Marine Quest Giver", nil, 1, nil),
        Q(925, "Orbitus", "Marine Quest Giver", nil, 1, nil),
        Q(950, "Zombie", "Graveyard Quest Giver", nil, 1, nil),
        Q(975, "Vampire", "Graveyard Quest Giver", nil, 1, nil),
        Q(1000, "Snow Trooper", "Snow Quest Giver", "SnowMountainQuest", 1, nil),
        Q(1050, "Winter Warrior", "Snow Quest Giver", "SnowMountainQuest", 2, V(1234, 457, -5174)),
        Q(1100, "Lab Subordinate", "Ice Quest Giver", "IceSideQuest", 1, nil),
        Q(1125, "Horned Warrior", "Ice Quest Giver", "IceSideQuest", 2, nil),
        Q(1150, "Smoke Admiral", "Ice Quest Giver", "IceSideQuest", 3, nil),
        Q(1175, "Magma Ninja", "Fire Quest Giver", "FireSideQuest", 1, nil),
        Q(1200, "Lava Pirate", "Fire Quest Giver", "FireSideQuest", 2, nil),
        Q(1250, "Ship Deckhand", "Rear Crew Quest Giver", nil, 1, nil),
        Q(1275, "Ship Engineer", "Rear Crew Quest Giver", nil, 1, nil),
        Q(1300, "Ship Steward", "Front Crew Quest Giver", nil, 1, nil),
        Q(1325, "Ship Officer", "Front Crew Quest Giver", nil, 1, nil),
        Q(1350, "Arctic Warrior", "Frost Quest Giver", nil, 1, nil),
        Q(1375, "Snow Lurker", "Frost Quest Giver", nil, 1, nil),
        Q(1400, "Awakened Ice Admiral", "Frost Quest Giver", nil, 1, nil),
        Q(1425, "Sea Soldier", "Forgotten Quest Giver", "ForgottenQuest", 1, V(-3185, 59, -9664)),
        Q(1450, "Water Fighter", "Forgotten Quest Giver", "ForgottenQuest", 2, nil),
        Q(1475, "Tide Keeper", "Forgotten Quest Giver", "ForgottenQuest", 3, nil),
    }
    for _, v in ipairs(l2) do s2[#s2 + 1] = v end

    local s3 = M.LevelDB[3]
    local l3 = {
        Q(1500, "Pirate Millionaire", "Pirate Port Quest Giver", "PiratePortQuest", 1, V(-712, 99, 5712)),
        Q(1525, "Pistol Billionaire", "Pirate Port Quest Giver", "PiratePortQuest", 2, V(-723, 147, 5932)),
        Q(1550, "Stone", "Pirate Port Quest Giver", "PiratePortQuest", 3, nil),
        Q(1575, "Dragon Crew Warrior", "Dragon Crew Quest Giver", "DragonCrewQuest", 1, V(7021, 56, -730)),
        Q(1600, "Dragon Crew Archer", "Dragon Crew Quest Giver", "DragonCrewQuest", 2, V(6625, 378, 244)),
        Q(1625, "Hydra Enforcer", "Hydra Town Quest Giver", "VenomCrewQuest", 1, V(4581, 1001, 705)),
        Q(1650, "Venomous Assailant", "Hydra Town Quest Giver", "VenomCrewQuest", 2, V(4902, 670, 39)),
        Q(1675, "Hydra Leader", "Hydra Town Quest Giver", "VenomCrewQuest", 3, nil),
        Q(1700, "Marine Commodore", "Marine Tree Quest Giver", nil, 1, V(2401, 123, -7589)),
        Q(1725, "Marine Rear Admiral", "Marine Tree Quest Giver", nil, 1, V(3588, 229, -7085)),
        Q(1750, "Kilo Admiral", "Marine Tree Quest Giver", nil, 1, nil),
        Q(1775, "Fishman Raider", "Turtle Adventure Quest Giver", nil, 1, V(-10941, 332, -8760)),
        Q(1800, "Fishman Captain", "Turtle Adventure Quest Giver", nil, 1, V(-11035, 332, -9087)),
        Q(1825, "Forest Pirate", "Deep Forest Quest Giver", nil, 1, V(-13446, 413, -7760)),
        Q(1850, "Mythological Pirate", "Deep Forest Quest Giver", nil, 1, V(-13510, 584, -6987)),
        Q(1875, "Captain Elephant", "Deep Forest Quest Giver", nil, 1, V(-13450, 450, -7500)),
        Q(1900, "Jungle Pirate", "Deep Forest Area 2 Quest Giver", nil, 1, V(-11778, 426, -10592)),
        Q(1925, "Musketeer Pirate", "Deep Forest Area 2 Quest Giver", nil, 1, V(-13282, 496, -9565)),
        Q(1950, "Beautiful Pirate", "Deep Forest Area 2 Quest Giver", nil, 1, nil),
        Q(1975, "Reborn Skeleton", "Haunted Castle Quest Giver 1", nil, 1, V(-8764, 142, 5963)),
        Q(2000, "Living Zombie", "Haunted Castle Quest Giver 1", nil, 1, V(-10227, 421, 6161)),
        Q(2025, "Demonic Soul", "Haunted Castle Quest Giver 2", nil, 1, V(-9579, 6, 6194)),
        Q(2050, "Possessed Mummy", "Haunted Castle Quest Giver 2", nil, 1, V(-9579, 6, 6194), { "Posessed Mummy", "Possessed Mummy" }),
        Q(2075, "Peanut Scout", "Peanut Quest Giver", nil, 1, V(-1993, 187, -10103)),
        Q(2100, "Peanut President", "Peanut Quest Giver", nil, 1, V(-2215, 159, -10474)),
        Q(2125, "Ice Cream Chef", "Ice Cream Quest Giver", nil, 1, V(-877, 118, -11032)),
        Q(2150, "Ice Cream Commander", "Ice Cream Quest Giver", nil, 1, V(-877, 118, -11032)),
        Q(2175, "Cake Queen", "Ice Cream Quest Giver", nil, 1, nil),
        Q(2200, "Cookie Crafter", "Cake Quest Giver 1", nil, 1, V(-2021, 38, -12028)),
        Q(2225, "Cake Guard", "Cake Quest Giver 1", nil, 1, V(-2024, 38, -12026)),
        Q(2250, "Baking Staff", "Cake Quest Giver 2", nil, 1, V(-1932, 38, -12848)),
        Q(2275, "Head Baker", "Cake Quest Giver 2", nil, 1, V(-1932, 38, -12848)),
        Q(2300, "Cocoa Warrior", "Chocolate Quest Giver 1", nil, 1, V(95, 73, -12309)),
        Q(2325, "Chocolate Bar Battler", "Chocolate Quest Giver 1", nil, 1, V(647, 42, -12401)),
        Q(2350, "Sweet Thief", "Chocolate Quest Giver 2", nil, 1, V(116, 36, -12478)),
        Q(2375, "Candy Rebel", "Chocolate Quest Giver 2", nil, 1, V(47, 61, -12889)),
        Q(2400, "Candy Pirate", "Candy Cane Quest Giver", nil, 1, nil),
        Q(2425, "Snow Demon", "Candy Cane Quest Giver", nil, 1, nil),
        Q(2450, "Isle Outlaw", "Tiki Quest Giver 1", "TikiQuest1", 1, V(-16443, 116, -264)),
        Q(2475, "Island Boy", "Tiki Quest Giver 1", "TikiQuest1", 2, nil),
        Q(2500, "Sun-kissed Warrior", "Tiki Quest Giver 2", "TikiQuest2", 1, nil),
        Q(2525, "Isle Champion", "Tiki Quest Giver 2", "TikiQuest2", 2, nil),
        Q(2550, "Serpent Hunter", "Tiki Quest Giver 3", "TikiQuest3", 1, V(-16665, 105, 1580)),
        Q(2575, "Skull Slayer", "Tiki Quest Giver 3", "TikiQuest3", 2, nil),
        Q(2600, "Reef Bandit", "Submerged Quest Giver 1", "SubmergedQuest1", 1, nil),
        Q(2625, "Coral Pirate", "Submerged Quest Giver 1", "SubmergedQuest1", 2, nil),
        Q(2650, "Sea Chanter", "Submerged Quest Giver 2", "SubmergedQuest2", 1, nil),
        Q(2675, "Ocean Prophet", "Submerged Quest Giver 2", "SubmergedQuest2", 2, nil),
        Q(2700, "High Disciple", "Submerged Quest Giver 3", "SubmergedQuest3", 1, nil),
        Q(2725, "Grand Devotee", "Submerged Quest Giver 3", "SubmergedQuest3", 2, nil),
    }
    for _, v in ipairs(l3) do s3[#s3 + 1] = v end

    for sea = 1, 3 do
        local list = M.LevelDB[sea]
        table.sort(list, function(a, b) return a.min < b.min end)
        for i, e in ipairs(list) do
            local nxt = list[i + 1]
            e.max = nxt and (nxt.min - 1) or M.SeaMax[sea]
        end
    end

    M.PosMsExtra = {
        ["Pirate Millionaire"] = V(-712.83, 98.58, 5711.95),
        ["Pistol Billionaire"] = V(-723.43, 147.43, 5931.99),
        ["Dragon Crew Warrior"] = V(7021.5, 55.76, -730.13),
        ["Dragon Crew Archer"] = V(6625, 378, 244),
        ["Venomous Assailant"] = V(4902, 670, 39),
        ["Marine Commodore"] = V(2401, 123, -7589),
        ["Marine Rear Admiral"] = V(3588, 229, -7085),
        ["Fishman Raider"] = V(-10941, 332, -8760),
        ["Fishman Captain"] = V(-11035, 332, -9087),
        ["Forest Pirate"] = V(-13446, 413, -7760),
        ["Mythological Pirate"] = V(-13510, 584, -6987),
        ["Jungle Pirate"] = V(-11778, 426, -10592),
        ["Musketeer Pirate"] = V(-13282, 496, -9565),
        ["Reborn Skeleton"] = V(-8764, 142, 5963),
        ["Living Zombie"] = V(-10227, 421, 6161),
        ["Demonic Soul"] = V(-9579, 6, 6194),
        ["Posessed Mummy"] = V(-9579, 6, 6194),
        ["Possessed Mummy"] = V(-9579, 6, 6194),
        ["Peanut Scout"] = V(-1993, 187, -10103),
        ["Peanut President"] = V(-2215, 159, -10474),
        ["Ice Cream Chef"] = V(-877, 118, -11032),
        ["Ice Cream Commander"] = V(-877, 118, -11032),
        ["Cookie Crafter"] = V(-2021, 38, -12028),
        ["Cake Guard"] = V(-2024, 38, -12026),
        ["Baking Staff"] = V(-1932, 38, -12848),
        ["Head Baker"] = V(-1932, 38, -12848),
        ["Cocoa Warrior"] = V(95, 73, -12309),
        ["Chocolate Bar Battler"] = V(647, 42, -12401),
        ["Sweet Thief"] = V(116, 36, -12478),
        ["Candy Rebel"] = V(47, 61, -12889),
        ["Ghost"] = V(5251, 5, 1111),
    }

    -- Cac entrance trong doan user dan; bo check Valkyrie Helm bi dat sai cho cua hub goc.
    M.Entrances = {
        [1] = {
            V(-7894, 5547, -380), V(-4607, 874, -1667),
            V(61163, 11, 1819), V(4050, -1, -1814),
            V(-1242, 4.8, 3901),
        },
        [2] = {
            V(-390, 332, 673), V(2285, 15, 905),
            V(923, 126, 32852), V(-6509, 83, -133),
        },
        [3] = {
            V(5657.88, 1013.08, -335.5), V(-12462, 375, -7552),
            V(-5036, 315, -3179), V(28286, 14897, 103),
        },
    }

    M.SpecialSpots = {
        [1] = {
            { name = "Pirate Village (Entrance)", pos = V(-1242, 15, 3901) },
            { name = "Underwater Entrance", pos = V(61163, 20, 1819) },
            { name = "Upper Skylands Entrance", pos = V(-7894, 5547, -380) },
        },
        [2] = {
            { name = "Swan Mansion", pos = V(-390, 332, 673) },
            { name = "Swan Room (Don Swan)", pos = V(2285, 15, 905) },
            { name = "Cursed Ship", pos = V(923, 126, 32852) },
        },
        [3] = {
            { name = "Submarine Worker (Sub Port 01)", cf = CFrame.new(-16271.126, 25.5847301, 1371.98755) },
            { name = "Hydra Island Entrance", pos = V(5657.88, 1013.08, -335.5) },
            { name = "Mansion", pos = V(-12462, 375, -7552) },
            { name = "Castle on the Sea", pos = V(-5036, 315, -3179) },
            { name = "Temple of Time (Top Great Tree)", pos = V(28310, 14897, 109.5) },
            { name = "Tiki Outpost", pos = V(-16547, 62, -173) },
        },
    }

    M.SubmarineNpcCF = CFrame.new(-16271.126, 25.5847301, 1371.98755)
    M.SubmergedCenter = V(10641.09, -1953.93, 9825.07)
    M.RaidTables = M.DungeonTables
    M.SequencePresets = {
        { label = "Bartilo (Swan Pirate -> Jeremy)", value = "Swan Pirate,Jeremy" },
        { label = "Citizen / Fish (Forest Pirate -> Captain Elephant)", value = "Forest Pirate,Captain Elephant" },
        { label = "Human V3 (Fajita -> Jeremy -> Diamond)", value = "Fajita,Jeremy,Diamond" },
        { label = "Mastery (Cookie Crafter -> Reborn Skeleton)", value = "Cookie Crafter,Reborn Skeleton" },
        { label = "Tushita / Mini Tusk area (Mythological Pirate)", value = "Mythological Pirate" },
    }

    M.SeaEventTypes = {
        "Sea Beast", "Leviathan", "Shark", "Terrorshark", "Piranha",
        "Fish Crew", "Haunted Crew", "FishBoat", "PirateGrandBrigade",
    }

    return M
end)()

Defaults = {
    -- Nhom farm (loai tru nhau qua API.Set)
    AutoLevel = false, AutoMob = false, FarmNear = false, AutoBoss = false,
    AutoMastery = false, AutoMaterial = false, AutoChest = false, AutoRaid = false,
    AutoFruitDrop = false, AutoSequence = false, AutoSeaEvent = false,
    AutoKillAura = false,

    -- Chung cua farm
    Weapon = "Melee", UseSpecificWeapon = false, SelectedTool = "",
    Height = 30, FarmPos = "Above", TweenSpeed = 280, InstantTP = false,
    Bring = true, BringRange = 250, RandomPos = false,
    FastAttack = true, AttackDelay = 0.15, AutoSkills = false,
    SkillZ = true, SkillX = true, SkillC = true, SkillV = false, SkillDelay = 1.5,
    AutoBuso = false, SafeMode = false, SafeHP = 30, SafeHeight = 350,
    AvoidPlayers = false, AvoidRange = 350, AvoidSameTeam = false,
    AutoAbandonOther = false, AutoSeaTravel = false,

    -- Boss / Mob / Sequence
    Boss = "The Gorilla King", BossQuest = false, HopBossMissing = false,
    BossHopDelay = 30, SelectedMob = "Bandit", MobUseQuest = false,
    NearRange = 500, HopWhenNoMob = false, MobHopDelay = 25,
    SequencePreset = "Bartilo (Swan Pirate -> Jeremy)",
    SequenceCustom = "Swan Pirate,Jeremy", SequenceCycle = true,

    -- Mastery
    MasteryMode = "Weaken", MasteryCat = "Blox Fruit", SupportCat = "Melee",
    HealthSwitch = 35, MasteryMob = "Auto", MasteryTool = "Auto",
    MasterySkills = false, MasteryTarget = 0,

    -- Material
    Material = "Leather + Scrap Metal", MaterialMob = "Auto",

    -- Raid
    RaidChip = "Flame", AutoBuyChip = false, AutoAwaken = false,
    RaidStopFrag = 0,

    -- Fruit & Items
    AutoStoreFruit = false, AutoRandomFruit = false, RandomFruitDelay = 7200,
    ChestHop = false,

    -- Stats
    StatMelee = false, StatDefense = false, StatSword = false,
    StatGun = false, StatFruit = false, StatCap = 2800, StatBatch = 100,
    AutoSubmergedTravel = true, SequenceStepTime = 300,

    -- Sea event
    SeaEventType = "Sea Beast", SeaHeight = 80, HopSeaEvent = false,
    SeaEventHopDelay = 60,

    -- Nhan vat & di chuyen
    WalkSpeedOn = false, WalkSpeed = 50, JumpPowerOn = false, JumpPower = 100,
    InfJump = false, Fly = false, FlySpeed = 80, Noclip = false,
    InfiniteEnergy = false, AntiAFK = true,
    TeamChoice = "Pirates", AutoTeam = false,

    -- Teleport
    IslandSel = "", NpcSel = "", SpecialSel = "", CustomXYZ = "", PlayerSel = "",
    FruitBuyName = "Kitsune-Kitsune", BagFruitSel = "", StoredFruitSel = "",
    FruitNotify = false, MoonTex = "",

    -- ESP / FPS / Server
    MobESP = false, PlayerESP = false, ChestESP = false, FruitESP = false,
    ESPRange = 1500, FullBright = false, LowCpu = false,
    HopMaxPlayers = 12, AutoHop = false, AutoHopMinutes = 15,

    -- He thong / UI
    UIKeyName = "RightShift", PrintLogs = false, AutoSave = true,
}

Bounds = {
    Height = { 8, 150 }, TweenSpeed = { 60, 1000 }, BringRange = { 30, 600 },
    AttackDelay = { 0.05, 1.5 }, SkillDelay = { 0.3, 15 }, SafeHP = { 10, 80 },
    SafeHeight = { 100, 2000 }, AvoidRange = { 50, 3000 }, BossHopDelay = { 5, 600 },
    NearRange = { 50, 2500 }, MobHopDelay = { 5, 300 }, HealthSwitch = { 5, 90 },
    MasteryTarget = { 0, 600 }, RaidStopFrag = { 0, 1000000 },
    RandomFruitDelay = { 10, 7300 }, StatCap = { 100, 3000 }, StatBatch = { 1, 500 },
    SequenceStepTime = { 30, 3600 },
    SeaHeight = { 20, 500 }, SeaEventHopDelay = { 15, 900 },
    WalkSpeed = { 16, 300 }, JumpPower = { 40, 400 }, FlySpeed = { 20, 350 },
    ESPRange = { 100, 10000 }, HopMaxPlayers = { 1, 100 }, AutoHopMinutes = { 1, 120 },
}

Choices = {
    Weapon = { "Melee", "Sword", "Blox Fruit", "Gun" },
    FarmPos = { "Above", "Behind", "Front", "Below", "Side" },
    MasteryMode = { "Weaken", "Direct" },
    MasteryCat = { "Melee", "Sword", "Blox Fruit", "Gun" },
    SupportCat = { "Melee", "Sword", "Blox Fruit", "Gun" },
    TeamChoice = { "Pirates", "Marines" },
}

-- ===== FILE: 03_quests.lua =====
-- ============================================================================
-- QUEST SYSTEM + DANH MUC MOB / TOA DO
-- Uu tien module Quests & GuideModule that cua game, fallback Data.LevelDB.
-- Khong bao gio AbandonQuest chi vi title GUI khac (tranh spam va mat quest tay).
-- ============================================================================
QuestSys = (function()
    local Q = {}
    local QuestModule = nil
    local GuideModule = nil
    local TriedModuleAt = 0
    local QuestRowsCache = nil
    local QuestRowsSea = 0
    local QuestRowsAt = 0
    local SpawnCache = {}      -- key -> { t = os.clock(), list = {Vector3,...} }
    local SpawnNpcCache = {}   -- npcName -> { t = os.clock(), pos = Vector3|nil }
    local MobListCache, MobListAt, MobListSea = {}, 0, 0

    Q.LastStartKey = nil
    Q.LastStartAt = 0
    Q.OwnedKey = nil
    Q.OwnedAt = 0
    Q.LastAbandonAt = 0

    local function Now() return os.clock() end

    function Q.SeaNum()
        local pid = tonumber(game.PlaceId) or 0
        if Data.PlaceToSea[pid] then return Data.PlaceToSea[pid] end
        local lv = Util.Level()
        if lv < 700 then return 1 end
        if lv < 1500 then return 2 end
        return 3
    end

    function Q.CurrentSeaBand()
        local sea = Q.SeaNum()
        return sea, Data.SeaMin[sea] or 0, Data.SeaMax[sea] or 99999
    end

    function Q.LoadModules(force)
        local t = Now()
        if not force and (t - TriedModuleAt) < 60 and (QuestModule or GuideModule) then
            return QuestModule, GuideModule
        end
        TriedModuleAt = t
        if not QuestModule and S.RS then
            local m = S.RS:FindFirstChild("Quests")
            if m then
                local ok, res = pcall(require, m)
                if ok and type(res) == "table" then QuestModule = res end
            end
        end
        if not GuideModule and S.RS then
            local g = S.RS:FindFirstChild("GuideModule")
            if g then
                local ok, res = pcall(require, g)
                if ok and type(res) == "table" then GuideModule = res end
            end
        end
        return QuestModule, GuideModule
    end

    local function IsBadQuestId(id)
        local s = tostring(id or "")
        if s == "" then return true end
        -- Chuoi can item (Citizen/Flower) khong phu hop auto farm EXP.
        if s:find("Citizen", 1, true) then return true end
        return false
    end

    -- Doc module Quests: { [id] = { [idx] = { LevelReq=..., Task={ Mob = count } } } }
    function Q.GetLiveRows(sea)
        Q.LoadModules(false)
        if not QuestModule then return nil end
        local t = Now()
        if QuestRowsCache and QuestRowsSea == sea and (t - QuestRowsAt) < 30 then
            return QuestRowsCache
        end

        -- Tap ten mob co spawn san trong _WorldOrigin.EnemySpawns (build 1 lan cho 1 lan cache).
        local spawnNames = {}
        local sp = Util.EnemySpawnFolder()
        if sp then
            for _, c in ipairs(sp:GetChildren()) do
                spawnNames[Util.CleanMob(c.Name):lower()] = true
            end
        end

        local seaMin = Data.SeaMin[sea] or 0
        local seaMax = Data.SeaMax[sea] or 99999
        local known = {}
        for _, r in ipairs(Data.LevelDB[sea] or {}) do
            for _, m in ipairs(r.mobs or { r.mob }) do
                known[Util.CleanMob(m):lower()] = true
                known[(Util.CleanMob(m):lower():gsub("s$", ""))] = true
            end
        end
        local function isKnownMob(cleanMob)
            local lc = cleanMob:lower()
            if known[lc] or known[(lc:gsub("s$", ""))] then return true end
            if next(spawnNames) == nil then return true end -- chua load spawn -> van cho qua
            if spawnNames[lc] or spawnNames[(lc:gsub("s$", ""))] then return true end
            return false
        end

        local out = {}
        for id, group in pairs(QuestModule) do
            if type(id) == "string" and type(group) == "table" and not IsBadQuestId(id) then
                for idx, entry in pairs(group) do
                    local inum = tonumber(idx)
                    if type(entry) == "table" and inum then
                        local lv = tonumber(entry.LevelReq) or tonumber(entry.Level) or 0
                        local taskT = entry.Task
                        local mobs = {}
                        local counts = {}
                        if type(taskT) == "table" then
                            for k, v in pairs(taskT) do
                                if type(k) == "string" and (type(v) == "number" or tonumber(v)) then
                                    local cleanMob = Util.CleanMob(k)
                                    mobs[#mobs + 1] = cleanMob
                                    counts[cleanMob] = tonumber(v) or 8
                                end
                            end
                        end
                        if #mobs > 0 and lv >= seaMin and lv <= seaMax then
                            table.sort(mobs)
                            local m0 = mobs[1]
                            if isKnownMob(m0) then
                                out[#out + 1] = {
                                    q = id, qi = inum, min = lv, max = lv,
                                    mob = m0, mobs = mobs, count = counts[m0] or 8,
                                    qnpc = nil, pos = nil, live = true,
                                }
                            end
                        end
                    end
                end
            end
        end
        table.sort(out, function(a, b)
            if a.min ~= b.min then return a.min < b.min end
            return tostring(a.q) < tostring(b.q)
        end)
        QuestRowsCache = out
        QuestRowsSea = sea
        QuestRowsAt = t
        return out
    end

    function Q.GetFallbackRows(sea)
        local out = {}
        for _, r in ipairs(Data.LevelDB[sea] or {}) do
            out[#out + 1] = {
                q = r.q, qi = r.qi, min = r.min, max = r.max,
                mob = r.mob, mobs = r.mobs or { r.mob },
                count = 8, qnpc = r.qnpc, pos = r.pos, live = false,
            }
        end
        return out
    end

    -- Tra ve danh sach quest cua Sea hien tai + nguon ("module" hoac "fallback").
    function Q.RowsForSea(sea, forceRefresh)
        if forceRefresh then
            QuestRowsCache = nil
            QuestRowsAt = 0
            MobListAt = 0
        end
        local live = Q.GetLiveRows(sea)
        if live and #live > 0 then return live, "module" end
        return Q.GetFallbackRows(sea), "fallback"
    end

    -- Chon dong level tot nhat <= level cua nguoi choi (chi tin live module khi module co du lieu).
    function Q.PickLevelRow(level)
        local sea, seaMin = Q.CurrentSeaBand()
        level = tonumber(level) or Util.Level()
        local rows, source = Q.RowsForSea(sea)
        local best = nil
        for _, r in ipairs(rows) do
            if r.min <= level and r.min >= seaMin then
                if not best or r.min > best.min or (r.min == best.min and tostring(r.q) < tostring(best.q)) then
                    best = r
                end
            end
        end
        -- Copy qnpc / toa do hint tu LevelDB neu cung (q, qi).
        if best then
            for _, fb in ipairs(Data.LevelDB[sea] or {}) do
                if fb.q == best.q and fb.qi == best.qi then
                    if not best.qnpc then best.qnpc = fb.qnpc end
                    if not best.pos then best.pos = fb.pos end
                    break
                end
            end
        end
        if level < 10 and Util.TeamName():lower():find("marine", 1, true) and source == "fallback" then
            return Data.MarineStarter, source, sea
        end
        return best, source, sea
    end

    function Q.ShouldDoQuest(row)
        if not row then return false end
        -- Update 30: tren cap 2800 quest leve-thuong khong con EXP -> farm mob truc tiep cho nhanh.
        if Util.Level() >= Data.NormalGrindCap then return false end
        return true
    end

    function Q.MobNames(sea, includeBosses)
        local t = Now()
        sea = sea or Q.SeaNum()
        if MobListSea ~= sea or (t - MobListAt) > 20 then
            MobListCache = {}
            local seen = {}
            local function add(n)
                n = tostring(n or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if n ~= "" and not seen[n] then
                    seen[n] = true
                    MobListCache[#MobListCache + 1] = n
                end
            end
            for _, r in ipairs(Data.LevelDB[sea] or {}) do
                for _, m in ipairs(r.mobs or { r.mob }) do add(m) end
            end
            local rows = Q.GetLiveRows(sea)
            if rows then
                for _, r in ipairs(rows) do add(r.mob) end
            end
            if includeBosses ~= false then
                for _, b in ipairs(Data.BossList[sea] or {}) do add(b) end
            end
            local sp = Util.EnemySpawnFolder()
            if sp then
                for _, e in ipairs(sp:GetChildren()) do
                    local nm = Util.CleanMob(e.Name)
                    if nm ~= "" then add(nm) end
                end
            end
            local env = workspace:FindFirstChild("Enemies")
            if env then
                for _, e in ipairs(env:GetChildren()) do
                    local nm = Util.CleanMob(e.Name)
                    if nm ~= "" then add(nm) end
                end
            end
            table.sort(MobListCache)
            MobListAt = t
            MobListSea = sea
        end
        return MobListCache
    end
    Data.MobNames = Q.MobNames

    function Q.RowForMob(mobName, preferSea)
        local curSea = Q.SeaNum()
        preferSea = tonumber(preferSea) or curSea
        local want = { mobName }
        local al = Data.BossAliases[mobName]
        if al then for _, a in ipairs(al) do want[#want + 1] = a end end
        local function rowHasWant(r)
            if Util.MatchMobName(r.mob, want) then return true end
            for _, m in ipairs(r.mobs or {}) do
                if Util.MatchMobName(m, want) then return true end
            end
            return false
        end

        -- 1) Uu tien module Quests LIVE (co qi/q dung cua ban game hien tai, tranh LevelDB q=nil).
        local liveSeas = { preferSea }
        if curSea ~= preferSea then liveSeas[#liveSeas + 1] = curSea end
        for _, s in ipairs(liveSeas) do
            local live = Q.GetLiveRows(s)
            if live then
                for _, r in ipairs(live) do
                    if rowHasWant(r) and r.q and r.qi then
                        return { q = r.q, qi = r.qi, min = r.min, mob = r.mob, mobs = r.mobs, qnpc = r.qnpc, pos = r.pos }, s
                    end
                end
            end
        end

        -- 2) Fallback LevelDB noi bo (uu tien Sea yeu cau roi den cac Sea khac).
        local seaOrder = { preferSea }
        for s = 1, 3 do
            if s ~= preferSea then seaOrder[#seaOrder + 1] = s end
        end
        for _, s in ipairs(seaOrder) do
            for _, r in ipairs(Data.LevelDB[s] or {}) do
                if rowHasWant(r) then return r, s end
            end
        end
        return nil, preferSea
    end

    function Q.BossAliases(name) return Data.BossAliases[name] or { name } end

    -- Tim quest boss trong module Quests that (quet Task truc tiep, khong loc theo isKnownMob cua LevelDB
    -- vi EnemySpawns chi chua mob thuong con Boss thi khong co trong EnemySpawns).
    function Q.BossQuestRow(bossName)
        if not bossName or bossName == "" then return nil end
        Q.LoadModules(false)
        if not QuestModule then return nil end
        local sea = Q.SeaNum()
        local seaMin = Data.SeaMin[sea] or 0
        local seaMax = Data.SeaMax[sea] or 99999
        local al = Data.BossAliases[bossName] or { bossName }
        if not Data.BossAliases[bossName] then al = { bossName } end
        local cands = {}
        for id, group in pairs(QuestModule) do
            if type(id) == "string" and type(group) == "table" and not IsBadQuestId(id) then
                for idx, entry in pairs(group) do
                    local inum = tonumber(idx)
                    if type(entry) == "table" and inum and type(entry.Task) == "table" then
                        local lv = tonumber(entry.LevelReq) or tonumber(entry.Level) or 0
                        local mobs = {}
                        local hit = false
                        for k, v in pairs(entry.Task) do
                            if type(k) == "string" and (type(v) == "number" or tonumber(v)) then
                                local cm = Util.CleanMob(k)
                                mobs[#mobs + 1] = cm
                                for _, target in ipairs(al) do
                                    if Util.SameMob(cm, target) then hit = true end
                                end
                            end
                        end
                        if hit and lv >= seaMin and lv <= seaMax then
                            table.sort(mobs)
                            cands[#cands + 1] = {
                                q = id, qi = inum, min = lv,
                                mob = al[1], mobs = mobs,
                                qnpc = Data.BossQuestNpc[bossName] or Data.BossQuestNpc[al[2]] or Data.BossQuestNpc[al[3]],
                            }
                        end
                    end
                end
            end
        end
        table.sort(cands, function(a, b)
            if a.min ~= b.min then return a.min < b.min end
            return tostring(a.q) < tostring(b.q)
        end)
        return cands[1]
    end

    -- GUI Quest hien tai (chi doc, tuyet doi an toan khi chua mo GUI).
    function Q.ActiveQuestInfo()
        local ok, vis, title = pcall(function()
            local pg = plr:FindFirstChild("PlayerGui")
            local main = pg and pg:FindFirstChild("Main")
            local qg = main and main:FindFirstChild("Quest")
            if not qg then return false, "" end
            local v = qg.Visible and true or false
            local t = ""
            local cont = qg:FindFirstChild("Container")
            local qt = cont and cont:FindFirstChild("QuestTitle")
            local tl = qt and qt:FindFirstChild("Title")
            if tl then t = tostring(tl.Text or "") end
            return v, t
        end)
        if ok then return vis, title or "" end
        return false, ""
    end

    local function NormName(s)
        return tostring(s or ""):lower():gsub("%s+", "")
    end

    function Q.FindNpcPos(npcName)
        if not npcName or npcName == "" then return nil end
        local want = npcName:lower()
        local wantNorm = NormName(npcName)
        local cache = SpawnNpcCache[npcName]
        if cache and (Now() - cache.t) < 15 then return cache.pos end

        -- 1) Uu tien model NPC that co trong workspace.NPCs / workspace cua Sea hien tai (tranh vi tri cua Sea khac trong GuideModule).
        local found = nil
        local function exactIn(kids)
            for _, m in ipairs(kids) do
                if (m:IsA("Model") or m:IsA("BasePart")) and m ~= plr.Character then
                    local nm = m.Name
                    if nm == npcName or nm:lower() == want or NormName(nm) == wantNorm then
                        local p = Util.PosOf(m)
                        if p then return p end
                    end
                end
            end
            return nil
        end
        local npcFolder = workspace:FindFirstChild("NPCs")
        if npcFolder then found = exactIn(npcFolder:GetChildren()) end
        if not found then found = exactIn(workspace:GetChildren()) end
        if not found then
            for _, m in ipairs(workspace:GetChildren()) do
                if m:IsA("Model") and m ~= plr.Character and not m:FindFirstChildOfClass("Humanoid") then
                    local ok, direct = pcall(function() return m:FindFirstChild(npcName) end)
                    if ok and direct then
                        local p = Util.PosOf(direct)
                        if p then found = p break end
                    end
                end
            end
        end

        -- 2) GuideModule NPCList: ten chuan xac truoc, sau do moi partial co dieu kien chat.
        if not found then
            Q.LoadModules(false)
            if GuideModule and type(GuideModule.Data) == "table" then
                local list = GuideModule.Data.NPCList
                if type(list) == "table" then
                    for _, n in ipairs(list) do
                        if type(n) == "table" then
                            local rawNm = tostring(n.NPCName or n.Name or "")
                            if rawNm:lower() == want or NormName(rawNm) == wantNorm then
                                local p = n.Position
                                if typeof(p) == "CFrame" then p = p.Position end
                                if typeof(p) == "Vector3" then found = p break end
                            end
                        end
                    end
                    if not found and #want >= 6 then
                        for _, n in ipairs(list) do
                            if type(n) == "table" then
                                local nm = tostring(n.NPCName or n.Name or ""):lower()
                                if nm ~= "" and (#nm - #want <= 12 and #want - #nm <= 12) and (nm:find(want, 1, true) or want:find(nm, 1, true)) then
                                    local p = n.Position
                                    if typeof(p) == "CFrame" then p = p.Position end
                                    if typeof(p) == "Vector3" then found = p break end
                                end
                            end
                        end
                    end
                end
            end
        end

        SpawnNpcCache[npcName] = { t = Now(), pos = found }
        return found
    end

    function Q.FindNpcForRow(row)
        if not row then return nil end
        local mobs = row.mobs or { row.mob }
        local spawnPos = row.pos or (Q.MobFarmPos(mobs)) or nil

        -- Uu tien npc qnpc da biet cua LevelDB neu toa do do nam CUNG DAO khu vuc spawn quai (cach < 2500 studs).
        if row.qnpc then
            local p = Q.FindNpcPos(row.qnpc)
            if p then
                if not spawnPos or (p - spawnPos).Magnitude <= 2500 then return p end
            end
        end
        -- Fallback: NPC trong GuideModule.NPCList khop Levels, chon cai GAN spawn mob nhat (khong lay entry dau tien tuy tien).
        Q.LoadModules(false)
        local bestGuide, bestGuideD = nil, 2500
        if GuideModule and type(GuideModule.Data) == "table" and type(GuideModule.Data.NPCList) == "table" and spawnPos then
            for _, n in ipairs(GuideModule.Data.NPCList) do
                if type(n) == "table" and n.Position then
                    local lv = n.Levels
                    local hit = false
                    if type(lv) == "table" then
                        for _, v in ipairs(lv) do
                            if v == row.q or (row.min and tonumber(v) == tonumber(row.min)) then hit = true break end
                        end
                    elseif lv == row.q or (row.min and tonumber(lv) == tonumber(row.min)) then
                        hit = true
                    end
                    if hit then
                        local pos = n.Position
                        if typeof(pos) == "CFrame" then pos = pos.Position end
                        if typeof(pos) == "Vector3" then
                            local d = (pos - spawnPos).Magnitude
                            if d < bestGuideD then bestGuideD, bestGuide = d, pos end
                        end
                    end
                end
            end
            if bestGuide then return bestGuide end
        end
        -- Tim NPC quest gan diem spawn cua mob (co Humanoid / Quest / Giver trong ten, bo qua Shop/Dealer).
        local best, bestD = nil, (spawnPos and 1500 or 380)
        local function consider(m)
            if not (m:IsA("Model") or m:IsA("BasePart")) then return end
            local nm = m.Name
            if nm:find("Dealer", 1, true) or nm:find("Shop", 1, true) or nm:find("Blacksmith", 1, true) then return end
            local isGiver = nm:find("Quest", 1, true) ~= nil or nm:find("Giver", 1, true) ~= nil
                or Util.Humanoid(m) ~= nil
            if not isGiver then return end
            local p = Util.PosOf(m)
            if p then
                local d = spawnPos and (p - spawnPos).Magnitude or math.huge
                if not spawnPos then
                    local _, r = Util.CharAlive()
                    if r then d = (p - r.Position).Magnitude end
                end
                if d < bestD then bestD, best = d, p end
            end
        end
        local npcs = workspace:FindFirstChild("NPCs")
        if npcs then for _, m in ipairs(npcs:GetChildren()) do consider(m) end end
        for _, m in ipairs(workspace:GetChildren()) do consider(m) end
        return best
    end

    function Q.FindMobSpawns(mobNames)
        local key = table.concat(Util.ToList(mobNames), "|")
        local c = SpawnCache[key]
        if c and (Now() - c.t) < 12 then return c.list end
        local list = {}
        local function scan(folder)
            if not folder then return end
            for _, inst in ipairs(folder:GetChildren()) do
                if Util.MatchMobName(inst.Name, mobNames) then
                    local p = Util.PosOf(inst)
                    if p then
                        local dup = false
                        for _, old in ipairs(list) do
                            if (old - p).Magnitude < 18 then dup = true break end
                        end
                        if not dup then list[#list + 1] = p end
                    end
                end
            end
        end
        scan(Util.EnemySpawnFolder())
        if #list == 0 then
            local wo = workspace:FindFirstChild("_WorldOrigin")
            if wo then
                for _, ch in ipairs(wo:GetChildren()) do
                    if ch:IsA("Folder") and ch ~= Util.EnemySpawnFolder() then
                        local ok = pcall(scan, ch)
                        local _ = ok
                    end
                end
            end
        end
        SpawnCache[key] = { t = Now(), list = list }
        return list
    end

    function Q.MobFarmPos(mobNames)
        local list = Q.FindMobSpawns(mobNames)
        if #list > 0 then
            local root = Util.MyRoot()
            if root then
                local best, bd = list[1], math.huge
                local rp = root.Position
                for _, p in ipairs(list) do
                    local d = (p - rp).Magnitude
                    if d < bd then bd, best = d, p end
                end
                return best, list
            end
            return list[1], list
        end
        for _, nm in ipairs(Util.ToList(mobNames)) do
            local ex = Data.PosMsExtra[nm]
            if ex then return ex, {} end
            for s = 1, 3 do
                for _, r in ipairs(Data.LevelDB[s] or {}) do
                    if (r.mob == nm or Util.MatchMobName(nm, r.mobs)) and r.pos then
                        return r.pos, {}
                    end
                end
            end
            if Data.BossPos[nm] then return Data.BossPos[nm], {} end
            for _, al in ipairs(Data.BossAliases[nm] or {}) do
                if Data.BossPos[al] then return Data.BossPos[al], {} end
            end
        end
        return nil, {}
    end

    function Q.FindLiveMob(mobNames, currentTarget, maxDist)
        local env = workspace:FindFirstChild("Enemies")
        if not env then return nil end
        local root = Util.MyRoot()
        local myPos = root and root.Position or Vector3.new(0, 0, 0)
        if currentTarget and Util.Alive(currentTarget) and Util.MatchMobName(currentTarget.Name, mobNames) then
            local okP, p = pcall(function() return Util.PosOf(currentTarget) end)
            if okP and p then
                local d = (p - myPos).Magnitude
                if not maxDist or d <= maxDist then return currentTarget end
            end
        end
        local best, bestD = nil, (maxDist or math.huge)
        local kids = env:GetChildren()
        for i = 1, #kids do
            local m = kids[i]
            if Util.Alive(m) and Util.MatchMobName(m.Name, mobNames) then
                local p = Util.PosOf(m)
                if p then
                    local d = (p - myPos).Magnitude
                    if d < bestD then bestD, best = d, m end
                end
            end
        end
        return best
    end

    function Q.CountLiveMobs(mobNames)
        local env = workspace:FindFirstChild("Enemies")
        if not env then return 0 end
        local n = 0
        for _, m in ipairs(env:GetChildren()) do
            if Util.Alive(m) and Util.MatchMobName(m.Name, mobNames) then n = n + 1 end
        end
        return n
    end

    -- StartQuest co cooldown theo key (tranh spam remote; StartQuest tu thay quest cu).
    function Q.TryStart(row)
        if not row or not row.q or not row.qi then return false, false end
        if not Q.ShouldDoQuest(row) then return false, false end
        local key = tostring(row.q) .. "#" .. tostring(row.qi)
        local t = Now()
        local vis, title = Q.ActiveQuestInfo()
        if vis and Util.TitleHasMob(title, row.mobs or row.mob) then
            Q.OwnedKey = key
            Q.OwnedAt = t
            Q.LastStartKey = key
            Q.LastStartAt = t
            return true, false
        end
        if Q.LastStartKey == key and (t - Q.LastStartAt) < 8 then
            return true, false
        end
        Q.LastStartKey = key
        Q.LastStartAt = t
        local ok, res = Util.InvokeCommF({ "StartQuest", row.q, row.qi })
        local good = ok and res ~= false
        if good then
            Q.OwnedKey = key
            Q.OwnedAt = t
        end
        return good, good
    end

    -- Chi goi AbandonQuest thu cong (nut UI) hoac AutoAbandonOther=true co cooldown 45s.
    function Q.Abandon(manual)
        local t = Now()
        if not manual and not Config.AutoAbandonOther then return false end
        if not manual and (t - Q.LastAbandonAt) < 45 then return false end
        local vis = Q.ActiveQuestInfo()
        if not vis and not manual then return false end
        Q.LastAbandonAt = t
        local ok, res = Util.InvokeCommF({ "AbandonQuest" })
        if ok and res ~= false then
            Q.OwnedKey = nil
            Q.LastStartKey = nil
            Q.LastStartAt = 0
        end
        return ok
    end

    function Q.SetSpawnPoint() return Util.InvokeCommF({ "SetSpawnPoint" }) end
    function Q.SetLastSpawnPoint() return Util.InvokeCommF({ "SetLastSpawnPoint" }) end

    return Q
end)()

-- ===== FILE: 04_move_combat.lua =====
-- ============================================================================
-- MOVE: tween rieng biet voi teleport tay, noclip chi khi can, bring co gioi han
-- va khoi phuc vi tri cu, requestEntrance va di chuyen Submerged (guard pcall).
-- ============================================================================
Move = (function()
    local M = {}
    local noclipOrig = setmetatable({}, { __mode = "k" })
    local noclipActive = false
    local broughtOrigins = setmetatable({}, { __mode = "k" })
    local broughtLast = setmetatable({}, { __mode = "k" })
    local slotAngles = setmetatable({}, { __mode = "k" })
    local slotSeq = 0
    local holdingAutoRotate = nil
    local holdingHum = nil
    local lastEntrance = 0
    local lastSubTravel = 0

    local function Now() return os.clock() end

    local function SetCharCFrame(char, root, cf)
        local ok = char ~= nil and pcall(function() char:PivotTo(cf) end)
        if not ok and root then pcall(function() root.CFrame = cf end) end
        pcall(function()
            if root.AssemblyLinearVelocity then root.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end
        end)
        pcall(function()
            if root.Velocity then root.Velocity = Vector3.new(0, 0, 0) end
        end)
    end

    function M.WantsNoclip()
        if Config.Noclip or (Config.Fly and HUB.FlyNoclip) then return true end
        if HUB.FarmNoclip then return true end
        return false
    end

    local function RestoreNoclip()
        for part, orig in pairs(noclipOrig) do
            if part then pcall(function() part.CanCollide = orig end) end
        end
        noclipOrig = setmetatable({}, { __mode = "k" })
        noclipActive = false
    end
    M.RestoreNoclip = RestoreNoclip

    function M.StepNoclip()
        if not M.WantsNoclip() then
            if noclipActive then RestoreNoclip() end
            return
        end
        local char = Util.MyChar()
        if not char then return end
        noclipActive = true
        for _, v in ipairs(char:GetChildren()) do
            if v:IsA("BasePart") then
                if noclipOrig[v] == nil then
                    local ok, val = pcall(function() return v.CanCollide end)
                    noclipOrig[v] = (ok and type(val) == "boolean") and val or true
                end
                pcall(function() v.CanCollide = false end)
            end
        end
    end

    function M.TP(posOrCF)
        local ok, root = Util.CharAlive()
        local char = Util.MyChar()
        if not ok or not char then return false end
        local cf = Util.ToCFrame(posOrCF)
        if not cf then return false end
        M.ClearHold()
        local pos = cf.Position
        local targetCF = posOrCF
        if typeof(targetCF) ~= "CFrame" then
            targetCF = CFrame.new(pos) * (cf - pos)
        end
        -- Giu noclip 0.4s sau khi TP de khong ket tuong.
        HUB.FarmNoclip = true
        SetCharCFrame(char, root, targetCF)
        task.delay(0.4, function()
            if not (HUB.ActiveTween and not HUB.ActiveTween.cancel) then
                HUB.FarmNoclip = false
            end
        end)
        return true
    end

    function M.ClearHold()
        HUB.HoldCF = nil
        HUB.HoldUntil = 0
        local hum = holdingHum
        holdingHum = nil
        local restoreVal = (holdingAutoRotate ~= false)
        holdingAutoRotate = nil
        if hum and hum.Parent then
            pcall(function() hum.AutoRotate = restoreVal end)
        else
            local ch = Util.MyChar()
            local h2 = ch and Util.Humanoid(ch)
            if h2 then pcall(function() h2.AutoRotate = true end) end
        end
    end

    function M.StopTween()
        if HUB.ActiveTween then HUB.ActiveTween.cancel = true end
        HUB.ActiveTween = nil
        HUB.TweenGoalPos = nil
        HUB.FarmNoclip = false
        M.ClearHold()
    end

    -- Giu vi tri & huong mat vao mob MOI KHUNG HINH (Stepped) khi dang HoldAt, tranh AutoRotate xoay nguoc hoac trong luc roi xuong.
    function M.HoldStep()
        if HUB.HoldCF == nil or (HUB.HoldUntil or 0) < Now() or M.IsTweening() or Config.Fly then
            if holdingHum or HUB.HoldCF then M.ClearHold() end
            return
        end
        local alive, root = Util.CharAlive()
        local char = Util.MyChar()
        if not alive or not char then return end
        local hum = Util.Humanoid(char) or char:FindFirstChild("Humanoid")
        if hum and (holdingHum ~= hum) then
            holdingHum = hum
            local okA, ar = pcall(function() return hum.AutoRotate end)
            holdingAutoRotate = (okA and type(ar) == "boolean") and ar or true
        end
        if hum then pcall(function() hum.AutoRotate = false end) end
        SetCharCFrame(char, root, HUB.HoldCF)
    end

    function M.IsTweening()
        return HUB.ActiveTween ~= nil and not HUB.ActiveTween.cancel
    end

    -- Tween bước bằng CFrame (mem, bỏ qua vật cản bằng noclip tạm thởi, co timeout chống treo).
    -- opts: speed, tolerance, instant, allowInstant, keepRunning
    function M.TweenTo(goal, opts)
        opts = opts or {}
        local cf = Util.ToCFrame(goal)
        if not cf then return false end
        local goalPos = cf.Position
        M.ClearHold()
        local useInstant = opts.instant
        if useInstant == nil then
            if opts.manual then
                useInstant = Config.InstantTP
            else
                useInstant = Config.InstantTP and opts.allowInstant ~= false
            end
        end
        if useInstant then
            M.StopTween()
            return M.TP(goalPos)
        end

        local ok, root = Util.CharAlive()
        local char = Util.MyChar()
        if not ok or not char then return false end

        if HUB.ActiveTween then HUB.ActiveTween.cancel = true end
        local token = { cancel = false }
        HUB.ActiveTween = token
        HUB.TweenGoalPos = goalPos
        HUB.FarmNoclip = true

        local speed = tonumber(opts.speed) or tonumber(Config.TweenSpeed) or 280
        if speed < 20 then speed = 20 end
        local tol = tonumber(opts.tolerance) or 6

        local dist0 = (goalPos - root.Position).Magnitude
        local timeout = (dist0 / speed) * 1.6 + (tonumber(opts.extraTimeout) or 12)
        if timeout > 90 then timeout = 90 end
        local started = Now()
        local lastCheckT = started
        local lastCheckPos = root.Position
        local lastGoodCf = cf

        token.lastT = started
        while HUB.Alive and not token.cancel do
            task.wait(0.03)
            local alive, r2 = Util.CharAlive()
            if not alive then break end
            root = r2
            char = Util.MyChar() or char
            local t = Now()
            local dt = math.min(0.25, math.max(0.01, t - (token.lastT or started)))
            token.lastT = t
            local myPos = root.Position
            local delta = goalPos - myPos
            local dist = delta.Magnitude
            if dist <= tol then
                SetCharCFrame(char, root, lastGoodCf)
                break
            end
            if (t - started) > timeout then
                break
            end

            -- Chong ket vat can: neu 1.2s gan nhu dung yen thi nhac len va lech nhe.
            if (t - lastCheckT) >= 1.2 then
                local moved = (myPos - lastCheckPos).Magnitude
                if moved < 4 and dist > 25 then
                    myPos = myPos + Vector3.new(6, 8, 6)
                end
                lastCheckT = t
                lastCheckPos = myPos
            end

            local dir = Vector3.new(delta.X / dist, delta.Y / dist, delta.Z / dist)
            local step = math.min(dist, speed * dt)
            local nextPos = myPos + Vector3.new(dir.X * step, dir.Y * step, dir.Z * step)
            local look = Util.LookAt(nextPos, Vector3.new(goalPos.X, nextPos.Y, goalPos.Z))
            local nextCF = look or CFrame.new(nextPos)
            lastGoodCf = nextCF
            SetCharCFrame(char, root, nextCF)
        end

        if HUB.ActiveTween == token then
            HUB.ActiveTween = nil
            HUB.TweenGoalPos = nil
            HUB.FarmNoclip = false
        end
        local alive2, r3 = Util.CharAlive()
        if alive2 then
            return (goalPos - r3.Position).Magnitude <= math.max(tol, 12)
        end
        return false
    end

    -- Phien ban khong chan vong lap chinh cua Farm (chay song song qua task.spawn).
    function M.TweenAsync(goal, opts)
        opts = opts or {}
        local snapshot = {}
        for k, v in pairs(opts) do snapshot[k] = v end
        local goalCopy = Util.ToCFrame(goal)
        task.spawn(function()
            M.TweenTo(goalCopy, snapshot)
        end)
    end

    -- Buoc giu vi tri va LUON quay mat ve phia mob; luu HUB.HoldCF de HoldStep giu on dinh tung khung hinh.
    function M.HoldAt(targetCF, mobPos)
        local ok, root = Util.CharAlive()
        local char = Util.MyChar()
        if not ok or not char or not targetCF then return false end
        local myPos = root.Position
        local goalPos = targetCF.Position
        local d = (goalPos - myPos).Magnitude
        local pos = goalPos
        if d > 35 then
            pos = Vector3.new(
                myPos.X + (goalPos.X - myPos.X) * 0.75,
                myPos.Y + (goalPos.Y - myPos.Y) * 0.75,
                myPos.Z + (goalPos.Z - myPos.Z) * 0.75
            )
        end
        local lp = mobPos or goalPos
        local dx, dy, dz = lp.X - pos.X, (lp.Y + 1) - pos.Y, lp.Z - pos.Z
        if (dx * dx + dy * dy + dz * dz) < 0.04 then
            lp = Vector3.new(pos.X, pos.Y - 5, pos.Z)
        end
        local lookTarget = Vector3.new(lp.X, lp.Y + (mobPos and 1 or 0), lp.Z)
        local cf = Util.LookAt(pos, lookTarget) or targetCF
        HUB.HoldCF = cf
        HUB.HoldUntil = Now() + 0.6
        local hum = Util.Humanoid(char) or char:FindFirstChild("Humanoid")
        if hum then
            if holdingHum ~= hum then
                holdingHum = hum
                local okA, ar = pcall(function() return hum.AutoRotate end)
                holdingAutoRotate = (okA and type(ar) == "boolean") and ar or true
            end
            pcall(function() hum.AutoRotate = false end)
        end
        SetCharCFrame(char, root, cf)
        return true
    end

    -- Manual teleport: huy tween farm dang chay, danh dau LastManualTp de farm nhuong 3s.
    function M.ManualTeleport(posOrCF, opts)
        opts = opts or {}
        M.StopTween()
        HUB.LastManualTp = Now()
        local cf = Util.ToCFrame(posOrCF)
        if not cf then return false end
        local ok, root = Util.CharAlive()
        if not ok then return false end
        local d = (cf.Position - root.Position).Magnitude
        local isTP
        if opts.instant ~= nil then
            isTP = opts.instant
        else
            isTP = Config.InstantTP or d < 120
        end
        local res
        if isTP then
            res = M.TP(cf.Position)
        else
            res = M.TweenTo(cf.Position, { speed = math.max(Config.TweenSpeed, opts.speed or 650), tolerance = 10 })
        end
        HUB.LastManualTp = Now()
        return res
    end

    -- requestEntrance de vao cac vung phong/dia nguc duoi bien nhu bang goc (bo qua guard Valkyrie Helm cua hub cu).
    function M.RequestEntrance(pos)
        local t = Now()
        if (t - lastEntrance) < 2 then return false end
        lastEntrance = t
        local p = pos
        if typeof(p) == "CFrame" then p = p.Position end
        if typeof(p) ~= "Vector3" then return false end
        local ok = Util.InvokeCommF({ "requestEntrance", p })
        return ok
    end

    -- Bring mob: keo mob cung ten ve vong tron CO DINH quanh groundPos (khong quay vong lung tung).
    -- Luu vi tri ban dau de tra lai khi tat farm hoac Unload; toi da 8 con/luot; khong doi WalkSpeed.
    function M.BringMobs(mobNames, groundPos)
        if not Config.Bring or not groundPos then return 0 end
        local env = workspace:FindFirstChild("Enemies")
        if not env then return 0 end
        local alive, myRoot = Util.CharAlive()
        if not alive then return 0 end
        local range = tonumber(Config.BringRange) or 250
        local t = Now()
        local n = 0
        for _, m in ipairs(env:GetChildren()) do
            if n >= 8 then break end
            if Util.Alive(m) and Util.MatchMobName(m.Name, mobNames) then
                local mr = m:FindFirstChild("HumanoidRootPart") or Util.RootPart(m)
                local mp = (mr and mr.Position) or Util.PosOf(m)
                if mp then
                    local dGoal = (mp - groundPos).Magnitude
                    local dMe = (mp - myRoot.Position).Magnitude
                    if dGoal <= range or dMe <= math.min(range, 350) then
                        if (t - (broughtLast[m] or 0)) >= 0.35 then
                            if not broughtOrigins[m] then
                                broughtOrigins[m] = mp
                            end
                            if not slotAngles[m] then
                                slotSeq = slotSeq + 1
                                slotAngles[m] = (slotSeq * 2.39996) % (math.pi * 2)
                            end
                            broughtLast[m] = t
                            local ang = slotAngles[m]
                            local r = 2.5
                            local slot = Vector3.new(groundPos.X + math.cos(ang) * r, groundPos.Y, groundPos.Z + math.sin(ang) * r)
                            local hm = Util.Humanoid(m)
                            if hm then pcall(function() hm.Sit = false end) end
                            if (mp - slot).Magnitude > 3 then
                                pcall(function()
                                    m:PivotTo(Util.LookAt(slot, myRoot.Position) or CFrame.new(slot))
                                end)
                                pcall(function()
                                    mr.CFrame = Util.LookAt(slot, myRoot.Position) or CFrame.new(slot)
                                end)
                                n = n + 1
                            end
                        end
                    end
                end
            end
        end
        return n
    end

    function M.RestoreBrought()
        for m, pos in pairs(broughtOrigins) do
            if m and pos and m.Parent then
                local mp = Util.PosOf(m)
                if mp and (mp - pos).Magnitude < 2000 then
                    pcall(function() m:PivotTo(CFrame.new(pos)) end)
                    local mr = m:FindFirstChild("HumanoidRootPart") or Util.RootPart(m)
                    if mr then pcall(function() mr.CFrame = CFrame.new(pos) end) end
                end
            end
        end
        broughtOrigins = setmetatable({}, { __mode = "k" })
        broughtLast = setmetatable({}, { __mode = "k" })
        slotAngles = setmetatable({}, { __mode = "k" })
    end

    -- Di chuyen giua 3 bien bang CommF_ (TravelMain/TravelDressrosa/TravelZou).
    function M.TravelToSea(seaNum)
        local cmds = {
            [1] = { { "TravelMain" }, { "TravelBack" } },
            [2] = { { "TravelDressrosa" } },
            [3] = { { "TravelZou" } },
        }
        local list = cmds[tonumber(seaNum) or 1] or cmds[1]
        for _, args in ipairs(list) do
            local ok, res = Util.InvokeCommF(args)
            if ok and res ~= false then
                AddLog("Da gui di chuyen den Sea " .. tostring(seaNum))
                SetStatus("Dang di chuyen sang Sea " .. tostring(seaNum))
                return true
            end
        end
        AddLog("Remote travel Sea " .. tostring(seaNum) .. " khong kha dung (thu button manual trong game).", true)
        return false
    end

    function M.InSubmerged()
        local _, root = Util.CharAlive()
        if not root then return false end
        local p = root.Position
        if p.Y < -1200 and p.X > 4000 and p.X < 20000 and p.Z > 3000 and p.Z < 18000 then
            return true
        end
        local c = Data.SubmergedCenter
        if c then return (p - c).Magnitude < 6500 and p.Y < -800 end
        return false
    end

    function M.GoSubmerged()
        local t = Now()
        if (t - lastSubTravel) < 15 then return false end
        lastSubTravel = t
        if M.InSubmerged() then
            AddLog("Ban dang o Submerged roi.")
            return true
        end
        -- Uu tien remote SubmarineWorkerSpeak neu NPC/module Net hoat dong; fallback bay toi Sub Port roi goi lai.
        local ok, res = Util.InvokeNet("RF/SubmarineWorkerSpeak", { "TravelToSubmergedIsland" })
        if (not ok) or res == false then
            -- Thu tim NPC Submarine Worker gan nhat de bay toi (phai doi ty trong luc yeu cau NPC).
            local npcPos = QuestSys.FindNpcPos("Submarine Worker") or QuestSys.FindNpcPos("Submarine Worker NPC")
            if npcPos then
                M.ManualTeleport(npcPos + Vector3.new(0, 6, 8), { instant = false, speed = 500 })
            elseif Data.SubmarineNpcCF then
                M.ManualTeleport(Data.SubmarineNpcCF.Position, { instant = false, speed = 500 })
            end
            task.wait(1.2)
            ok, res = Util.InvokeNet("RF/SubmarineWorkerSpeak", { "TravelToSubmergedIsland" })
            ok = (ok and res ~= false)
        end
        if ok then
            AddLog("Da goi TravelToSubmergedIsland.")
            SetStatus("Dang xuong Submerged Island")
        else
            AddLog("Khong goi duoc SubmarineWorkerSpeak (remote doi ten / chua mo Submerged?).", true)
        end
        return ok
    end

    return M
end)()

-- ============================================================================
-- COMBAT: equip theo Tool/ToolTip, tool:Activate() uu tien, VIM skill co guard,
-- haki va mastery doc duoc gi thi doc. Khong hook __namecall toan cuc.
-- ============================================================================
Combat = (function()
    local C = {}
    local lastEquipCheck = 0
    local lastEquipKey = nil
    local nextAttackAt = 0
    local lastSkillAt = 0
    local lastBusoAt = 0

    local function Now() return os.clock() end

    function C.ToolTipOf(tool)
        if not tool then return "" end
        local ok, tip = pcall(function() return tool.ToolTip end)
        if ok and type(tip) == "string" and tip ~= "" then return tip end
        return ""
    end

    function C.IsCategory(tool, cat)
        if not tool or not cat or cat == "" or cat == "Auto" then return false end
        local tip = C.ToolTipOf(tool)
        if tip == cat then return true end
        return false
    end

    function C.CurrentTool()
        local char = Util.MyChar()
        if not char then return nil end
        for _, v in ipairs(char:GetChildren()) do
            if v:IsA("Tool") then return v end
        end
        return nil
    end

    local function ScanTools()
        local list = {}
        local seen = {}
        local function scan(folder)
            if not folder then return end
            for _, v in ipairs(folder:GetChildren()) do
                if v:IsA("Tool") and not seen[v] then
                    seen[v] = true
                    list[#list + 1] = v
                end
            end
        end
        scan(plr:FindFirstChild("Backpack"))
        scan(Util.MyChar())
        return list
    end

    function C.ToolNames()
        local names = {}
        local seen = {}
        for _, t in ipairs(ScanTools()) do
            if not seen[t.Name] then
                seen[t.Name] = true
                names[#names + 1] = t.Name
            end
        end
        table.sort(names)
        if #names == 0 then names[1] = "(chua co vu khi)" end
        return names
    end

    function C.FindTool(cat, specificName)
        local tools = ScanTools()
        if specificName and specificName ~= "" and specificName ~= "Auto" then
            for _, t in ipairs(tools) do
                if t.Name == specificName then return t end
            end
        end
        for _, t in ipairs(tools) do
            if C.IsCategory(t, cat) then return t end
        end
        return nil
    end

    function C.EquipTool(tool)
        if not tool then return nil end
        local char = Util.MyChar()
        local hum = Util.MyHum()
        if not char or not hum then return nil end
        if tool.Parent == char then return tool end
        local ok = pcall(function() hum:EquipTool(tool) end)
        if not ok or tool.Parent ~= char then
            pcall(function() tool.Parent = char end)
        end
        if tool.Parent == char then return tool end
        return nil
    end

    local lastMissingAt = 0
    local lastMissingCat = ""

    function C.EnsureEquipped(cat, useSpecific, specificName, force)
        local t = Now()
        cat = cat or "Melee"
        local spec = (useSpecific and specificName and specificName ~= "") and specificName or nil
        local cur = C.CurrentTool()
        if cur then
            if spec and cur.Name == spec then return cur end
            if not spec and C.IsCategory(cur, cat) then return cur end
        end
        local key = tostring(cat) .. "|" .. tostring(spec or "")
        if not force and lastEquipKey == key and (t - lastEquipCheck) < 0.4 then
            return cur
        end
        lastEquipCheck = t
        lastEquipKey = key
        local tool = C.FindTool(cat, spec)
        if not tool and not spec then
            -- Neu tui khong co loai vu khi dang chon (vd chon Sword ma khong co Sword), tu dung vu khi san co de khong dung im.
            if (t - lastMissingAt) > 6 or lastMissingCat ~= cat then
                lastMissingAt = t
                lastMissingCat = cat
                SetStatus("Khong co vu khi ToolTip '" .. tostring(cat) .. "' trong tui -> dung tam vu khi dang co.", true)
            end
            for _, otherCat in ipairs({ "Melee", "Sword", "Blox Fruit", "Gun" }) do
                if otherCat ~= cat then
                    local alt = C.FindTool(otherCat, nil)
                    if alt then tool = alt break end
                end
            end
        end
        if not tool then return cur end
        return C.EquipTool(tool) or C.CurrentTool()
    end

    function C.EquipConfiguredWeapon(force)
        return C.EnsureEquipped(Config.Weapon, Config.UseSpecificWeapon, Config.SelectedTool, force)
    end

    local lastNoToolMsg = 0
    local lastCfTryAt = -10
    local cfModule = nil

    function C.Attack(opts)
        opts = opts or {}
        local t = Now()
        local delay = tonumber(opts.delay) or tonumber(Config.AttackDelay) or 0.15
        if delay < 0.05 then delay = 0.05 end
        if not opts.ignoreCd and t < nextAttackAt then return false end
        local cat = opts.cat or Config.Weapon or "Melee"
        local spec, useSpec = Config.SelectedTool, Config.UseSpecificWeapon
        if opts.cat then
            useSpec = false
            spec = nil
            if opts.specific then useSpec, spec = true, opts.specific end
        end
        local tool = C.EnsureEquipped(cat, useSpec, spec, opts.forceEquip)
        if not tool then tool = C.CurrentTool() end
        if not tool then
            nextAttackAt = t + 0.6
            if (t - lastNoToolMsg) > 4 then
                lastNoToolMsg = t
                SetStatus("Chua co vu khi (Tool) trong Backpack nhan vat -> can co it nhat Combat/Melee trong tui de danh.", true)
            end
            return false
        end
        nextAttackAt = t + delay

        local char = Util.MyChar()
        if not char then return false end
        if tool.Parent ~= char then
            C.EquipTool(tool)
        end
        local held = C.CurrentTool()
        if held then tool = held end

        -- Xoa trang thai Stun/Sit ngan giu M1 khi bi quai huc lui (best-effort).
        pcall(function()
            local st = char:FindFirstChild("Stun")
            if st then st.Value = false end
        end)
        pcall(function()
            local hm = Util.MyHum() or char:FindFirstChild("Humanoid")
            if hm and hm.Sit then hm.Sit = false end
        end)

        -- Huong camera vao quai khi dung Gun / Blox Fruit de M1 bay vao muc tieu.
        if (cat == "Gun" or cat == "Blox Fruit") and opts.aimPos then
            pcall(function()
                local cam = workspace.CurrentCamera
                if cam then
                    local cp = cam.CFrame.Position
                    local tp = Vector3.new(opts.aimPos.X, opts.aimPos.Y + 1, opts.aimPos.Z)
                    cam.CFrame = CFrame.lookAt(cp, tp)
                end
            end)
        end

        -- 1) Kich hoat handler Activated cua tool (can thiet cho Blox Fruit / mot so vu khi).
        pcall(function() tool:Activate() end)

        -- FastAttack: neu ban game hien co CombatFramework thi dung truc tiep controller danh cua game
        -- (tra cooldown giua cac lan danh); moi loi deu bi pcall chan an toan.
        if Config.FastAttack and (cat == "Melee" or cat == "Sword") then
            if not cfModule and (t - lastCfTryAt) >= 5 then
                lastCfTryAt = t
                pcall(function()
                    local ps = plr and plr:FindFirstChild("PlayerScripts")
                    local mod = ps and ps:FindFirstChild("CombatFramework")
                    if mod then
                        local okR, res = pcall(require, mod)
                        if okR and type(res) == "table" then cfModule = res end
                    end
                end)
            end
            if cfModule then
                pcall(function()
                    local ac = cfModule.activeController
                    if ac and ac.attack then
                        ac.timeToNextAttack = 0
                        ac.blocking = false
                        ac:attack()
                    end
                end)
            end
        end

        -- 2) Click chuot trai qua VirtualUser: Melee & Sword M1 trong Blox Fruits chay qua CombatFramework
        -- lang nghe nut chuot trai (Button1), KHONG phai chi Tool.Activated -> thieu buoc nay la vo khong trung.
        local vu = S.VU
        if vu then
            local camCF = nil
            pcall(function() camCF = workspace.CurrentCamera and workspace.CurrentCamera.CFrame end)
            local clickPos = Vector2.new(0, 0)
            local okBtn = pcall(function()
                if vu.CaptureController then pcall(function() vu:CaptureController() end) end
                vu:Button1Down(clickPos, camCF)
                vu:Button1Up(clickPos, camCF)
            end)
            if not okBtn then
                okBtn = pcall(function()
                    vu:Button1Down(clickPos)
                    vu:Button1Up(clickPos)
                end)
            end
            if not okBtn then
                pcall(function()
                    vu:CaptureController()
                    vu:ClickButton1(clickPos)
                end)
            end
        elseif S.VIM then
            -- Du phong nho neu executor chi co VirtualInputManager.
            pcall(function()
                S.VIM:SendMouseButtonEvent(Vector2.new(0, 0), 0, true, game, 1)
                S.VIM:SendMouseButtonEvent(Vector2.new(0, 0), 0, false, game, 1)
            end)
        end

        if opts.skills == true or (opts.skills == nil and Config.AutoSkills) then
            C.UseSkills(opts.skillsFilter)
        end
        return true
    end

    -- Tam dung gan muc tieu & tam danh hop ly theo tung loai vu khi:
    -- Melee/Sword dung sat quai (khong bay cao 30 studs goi dam len khong), Gun moi bay cao.
    function C.AttackProfile(cat)
        cat = cat or Config.Weapon or "Melee"
        if cat == "Melee" then
            return { hoverY = 5, hoverDist = 2.5, closeGap = 24, hitRange = 20 }
        elseif cat == "Sword" then
            return { hoverY = 5.5, hoverDist = 3, closeGap = 26, hitRange = 22 }
        elseif cat == "Gun" then
            local gh = tonumber(Config.Height) or 30
            gh = math.max(12, math.min(gh, 32))
            return { hoverY = gh, hoverDist = 0, closeGap = 60, hitRange = 230 }
        else
            local fh = tonumber(Config.Height) or 30
            fh = math.max(8, math.min(fh, 16))
            return { hoverY = fh, hoverDist = 3, closeGap = 40, hitRange = 85 }
        end
    end

    local SKILL_ORDER = {
        { key = "Z", cfg = "SkillZ" },
        { key = "X", cfg = "SkillX" },
        { key = "C", cfg = "SkillC" },
        { key = "V", cfg = "SkillV" },
    }
    local skillIdx = 0

    function C.UseSkills(filterTable)
        local t = Now()
        local cd = tonumber(Config.SkillDelay) or 1.5
        if (t - lastSkillAt) < cd then return false end
        local vim = S.VIM
        if not vim then return false end
        local n = #SKILL_ORDER
        for offset = 1, n do
            local idx = ((skillIdx + offset - 1) % n) + 1
            local s = SKILL_ORDER[idx]
            local enabled = filterTable and filterTable[s.key] or (not filterTable and Config[s.cfg])
            if enabled then
                skillIdx = (idx % n) + 1
                local ok = pcall(function()
                    local kc = Enum.KeyCode[s.key]
                    task.spawn(function()
                        pcall(function() vim:SendKeyEvent(true, kc, false, game) end)
                        task.wait(0.06)
                        pcall(function() vim:SendKeyEvent(false, kc, false, game) end)
                    end)
                end)
                if ok then lastSkillAt = t end
                return ok
            end
        end
        return false
    end

    function C.MasteryLevel(tool)
        if not tool then return nil end
        for _, n in ipairs({ "Level", "Mastery" }) do
            local ok, val = pcall(function()
                local v = tool:FindFirstChild(n)
                return v and tonumber(v.Value) or nil
            end)
            if ok and val then return val end
            local ok2, av = pcall(function() return tool:GetAttribute(n) end)
            if ok2 and tonumber(av) then return tonumber(av) end
        end
        return nil
    end

    -- Buso co kiem tra value "Buso" trong Character (khong bam mu gay tat haki dang bat).
    function C.BusoOnce()
        local char = Util.MyChar()
        if not char then return false end
        local has = char:FindFirstChild("Buso") ~= nil
        if has then return true end
        local ok = Util.InvokeCommF({ "Buso" })
        return ok
    end

    function C.AutoBusoTick()
        if not Config.AutoBuso then return end
        local t = Now()
        if (t - lastBusoAt) < 10 then return end
        lastBusoAt = t
        pcall(C.BusoOnce)
    end

    function C.ObservationOnce()
        local okE = false
        pcall(function()
            local rem = S.RS and S.RS:FindFirstChild("Remotes")
            local ce = rem and rem:FindFirstChild("CommE_")
            if ce then
                ce:FireServer("Ken")
                okE = true
            end
        end)
        if okE then return true end
        local ok = Util.InvokeCommF({ "Ken" })
        return ok
    end

    -- Cong thuc vi tri cua FarmPos: Above / Below / Behind / Front / Side (khoang cach hop ly de M1/Sword trung).
    function C.FarmCFrame(mobObj, mobPos, cat)
        local rootM = mobObj and (mobObj:FindFirstChild("HumanoidRootPart") or Util.RootPart(mobObj)) or nil
        local pos = mobPos
        if mobObj then pos = (rootM and rootM.Position) or Util.PosOf(mobObj) or mobPos end
        if not pos then return nil end
        local useCat = cat or Config.Weapon
        local prof = C.AttackProfile(useCat)
        local h = tonumber(Config.Height) or 30
        h = math.max(4, math.min(h, 150))
        local mode = Config.FarmPos or "Above"
        local offset
        local look = Vector3.new(pos.X, pos.Y + 1, pos.Z)

        local fwdX, fwdZ = 0, -1
        if rootM then
            local ok, cf = pcall(function() return rootM.CFrame end)
            if ok and cf then
                local lv = cf.LookVector
                local l = math.sqrt((lv.X or 0) ^ 2 + (lv.Z or 0) ^ 2)
                if l and l > 0.05 then fwdX, fwdZ = lv.X / l, lv.Z / l end
            end
        end

        if mode == "Below" then
            offset = Vector3.new(0, -math.min(h, 3), prof.hoverDist)
        elseif mode == "Behind" then
            local dBack = prof.hoverDist + 2.5
            offset = Vector3.new(-fwdX * dBack, math.min(h, prof.hoverY), -fwdZ * dBack)
        elseif mode == "Front" then
            local dFront = prof.hoverDist + 3
            offset = Vector3.new(fwdX * dFront, math.min(h, prof.hoverY), fwdZ * dFront)
        elseif mode == "Side" then
            local dSide = prof.hoverDist + 3
            offset = Vector3.new(dSide * fwdZ, math.min(h, prof.hoverY), -dSide * fwdX)
        else
            offset = Vector3.new(0, math.min(h, prof.hoverY), prof.hoverDist)
        end

        local target = pos + offset
        local dx, dy, dz = look.X - target.X, look.Y - target.Y, look.Z - target.Z
        if (dx * dx + dy * dy + dz * dz) < 0.04 then
            look = Vector3.new(target.X, target.Y, target.Z - 5)
        end
        return Util.LookAt(target, look)
    end

    return C
end)()

-- ===== FILE: 05_farm.lua =====
-- ============================================================================
-- FARM CORE: 11 che do loai tru nhau + Kill Aura / SafeMode / AvoidPlayers.
-- Tat ca vong lap chay tick khong chan (ngoai task.wait ngan trong loop wrapper).
-- ============================================================================

-- Bo tro tuong tac vat the trong the gioi (all pcall, chi dung ham neu executor co).
function Util.TouchObject(inst)
    local part = inst
    if inst and inst:IsA("Model") then
        part = Util.RootPart(inst) or inst.PrimaryPart
    end
    if not part then return false end
    local did = false
    pcall(function()
        if type(firetouchinterest) == "function" then
            local _, root = Util.CharAlive()
            if root then
                firetouchinterest(root, part, 0)
                firetouchinterest(root, part, 1)
                did = true
            end
        end
    end)
    if not did then
        -- Fallback cho executor khong co firetouchinterest: ban tin hieu Touched client-side.
        local _, root = Util.CharAlive()
        if root and part.Touched then
            pcall(function() part.Touched:Fire(root, 0) end)
            did = true
        end
    end
    return did
end

function Util.PromptInObject(inst)
    if not inst then return false end
    local ok, prompts = pcall(function()
        local out = {}
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("ProximityPrompt") then out[#out + 1] = d end
        end
        return out
    end)
    local n = 0
    if ok and prompts then
        for _, pr in ipairs(prompts) do
            local done = false
            pcall(function()
                if type(fireproximityprompt) == "function" then
                    fireproximityprompt(pr)
                    done = true
                end
            end)
            if not done then
                pcall(function() pr:InputHoldBegin(); pr:InputHoldEnd(); done = true end)
            end
            if done then n = n + 1 end
        end
    end
    return n > 0
end

-- Danh sach fruit dang roi tren san (chi model co dau hieu fruit, khong quet 100k descendants moi tick).
function Util.FindDroppedFruits()
    local out = {}
    local function isFruitModel(o)
        if not o:IsA("Model") and not o:IsA("BasePart") then return false end
        local n = o.Name or ""
        -- Ten fruit trong Blox Fruits thuong dang X-X (vd Flame-Flame, T-Rex-T-Rex, Kitsune-Kitsune).
        if n:match("^(.+)%-%1$") then return true end
        if n == "Fruit" or n == "Blox Fruit" or n:find("FruitSpawn", 1, true) then return true end
        return false
    end
    for _, o in ipairs(workspace:GetChildren()) do
        if isFruitModel(o) then
            local p = Util.PosOf(o)
            if p then out[#out + 1] = { model = o, obj = o, pos = p, name = o.Name } end
        end
    end
    return out
end

Farm = (function()
    local F = {}
    local Now = os.clock

    F.st = {
        activeMode = "None", target = nil, lastHop = 0,
        seqIndex = 1, stepStart = Now(), sawAlive = false, sawQuest = false,
        lastChipTry = 0, lastRaidStart = 0, lastQGrace = 0,
        skipChest = setmetatable({}, { __mode = "k" }),
        lastChestProg = Now(), chestTries = {}, lastMobGoneAt = Now(),
        qTries = {}, qSkipUntil = {}, goneSince = nil,
    }

    local function ResetState(mode)
        if Move and Move.RestoreBrought then pcall(Move.RestoreBrought) end
        F.st.target = nil
        F.st.seqIndex = 1
        F.st.stepStart = Now()
        F.st.sawAlive = false
        F.st.sawQuest = false
        F.st.lastQGrace = 0
        F.st.chestTries = {}
        F.st.lastChestProg = Now()
        F.st.lastMobGoneAt = Now()
        F.st.qTries = {}
        F.st.qSkipUntil = {}
        F.st.goneSince = nil
        HUB.CurrentTarget = nil
        HUB.TargetLabel = "--"
        F.st.activeMode = mode or "None"
    end
    F.ResetState = ResetState

    function F.OnExclusiveSwitch(key)
        ResetState(key and HUB.FarmModeByKey[key] or "None")
        if Move and Move.StopTween then pcall(Move.StopTween) end
        SetStatus(key and ("Dang chay: " .. tostring(key)) or "Da tat farm")
    end

    function F.SyncMaterialMob()
        Config.MaterialMob = "Auto"
        for _, fn in ipairs(HUB.UIRefs["MaterialMob"] or {}) do pcall(fn, "Auto") end
    end

    local function SeaHasBoss(sea, bossName)
        for _, b in ipairs(Data.BossList[sea] or {}) do
            if b == bossName then return true end
            for _, al in ipairs(Data.BossAliases[b] or { b }) do
                if al == bossName then return true end
            end
        end
        return false
    end

    -- 1. SafeMode: mau xuong thap thi bay cao hoi mau, tam dung danh.
    local safeHold = false
    function F.SafeTick()
        if not Config.SafeMode then
            if safeHold then safeHold = false end
            return false
        end
        local alive, root, hum = Util.CharAlive()
        if not alive then safeHold = false return true end
        local mh = math.max(tonumber(hum.MaxHealth) or 100, 1)
        local hpPct = (tonumber(hum.Health) or mh) / mh * 100
        if safeHold and hpPct >= math.min(95, Config.SafeHP + 15) then
            safeHold = false
            HUB.FarmNoclip = false
            return false
        end
        if not safeHold and hpPct > Config.SafeHP then return false end
        safeHold = true
        HUB.FarmNoclip = true
        if Move.IsTweening() then Move.StopTween() end
        Move.HoldAt(CFrame.new(root.Position.X, root.Position.Y + Config.SafeHeight, root.Position.Z), nil)
        HUB.TargetLabel = "SafeMode dang hoi mau"
        SetStatus(string.format("SafeMode: HP %.0f%% -> bay len cao hoi mau", hpPct))
        return true
    end

    -- 2. AvoidPlayers: tranh nguoi choi trong tam (tuy chon bo qua dong team).
    local lastAvoid = 0
    function F.AvoidPlayersTick()
        if not Config.AvoidPlayers then return false end
        local alive, root = Util.CharAlive()
        if not alive then return false end
        local t = Now()
        if (t - lastAvoid) < 6 then return false end
        local range = Config.AvoidRange or 350
        local players = S.Players and S.Players:GetPlayers() or {}
        for _, p in ipairs(players) do
            if p ~= plr and p.Character then
                local sameTeam = (p.Team and plr.Team and p.Team == plr.Team)
                if not (Config.AvoidSameTeam and sameTeam) then
                    local pr = p.Character:FindFirstChild("HumanoidRootPart")
                    local pp = pr and pr.Position or nil
                    if not pp then
                        local ok, pv = pcall(function() return p.Character:GetPivot().Position end)
                        if ok then pp = pv end
                    end
                    if pp and (pp - root.Position).Magnitude <= range then
                        lastAvoid = t
                        local away = Vector3.new(root.Position.X - pp.X, 0, root.Position.Z - pp.Z)
                        local l = away.Magnitude
                        if l < 1 then away = Vector3.new(1, 0, 1) l = away.Magnitude end
                        local dir = Vector3.new(away.X / l, 0, away.Z / l)
                        local dest = root.Position + Vector3.new(dir.X * 600, 180, dir.Z * 600)
                        Move.StopTween()
                        Move.TP(dest)
                        SetStatus("AvoidPlayers: da tranh nguoi choi gan do")
                        return true
                    end
                end
            end
        end
        return false
    end

    local function TryAutoHop(reason, delaySec, enabled)
        if not enabled then return false end
        local t = Now()
        local cd = delaySec or 60
        if (t - (F.st.lastMobGoneAt or t)) >= cd and (t - F.st.lastHop) > 15 then
            F.st.lastHop = t
            F.st.lastMobGoneAt = t
            if Items and Items.ServerHop then
                pcall(Items.ServerHop, reason)
            end
            return true
        end
        return false
    end

    -- Di chuyen toi vi tri farm + giu do cao (khong lam gi qua 3s sau manual teleport tay).
    local function GoAndFight(mobs, groundPos, opts)
        opts = opts or {}
        local alive, root = Util.CharAlive()
        if not alive then
            F.st.target = nil
            SetStatus("Dang doi hoi sinh...")
            return
        end
        local mobPos, model = nil, nil
        if opts.forceModel and Util.Alive(opts.forceModel) then
            model = opts.forceModel
        elseif type(mobs) == "table" and mobs[1] then
            model = QuestSys.FindLiveMob(mobs, F.st.target, opts.maxMobDist)
        end
        local mobsList = mobs
        if model then
            F.st.target = model
            mobPos = Util.PosOf(model)
            groundPos = mobPos or groundPos
            HUB.CurrentTarget = model
            local hp, mh = Util.HealthInfo(model)
            HUB.TargetLabel = Util.CleanMob(model.Name) .. " [" .. math.floor(hp) .. "/" .. math.floor(mh) .. "]"
            SetStatus("Dang danh: " .. tostring(HUB.TargetLabel))
        else
            F.st.target = nil
            HUB.CurrentTarget = nil
            HUB.TargetLabel = "Cho mob respawn: " .. tostring((mobsList and mobsList[1]) or "?")
        end

        if groundPos then
            local atkCat = (opts.attackOpts and opts.attackOpts.cat) or Config.Weapon or "Melee"
            local prof = (Combat.AttackProfile and Combat.AttackProfile(atkCat)) or { hoverY = 5, closeGap = 24, hitRange = 20 }
            local desired = Combat.FarmCFrame(model, groundPos, atkCat)
            -- RandomPos: doi goc don xung quanh quai dinh ky 1.5s de neh skill AoE, van o trong hitRange va quay mat vao quai.
            if Config.RandomPos and model and mobPos then
                local nowR = Now()
                if not F.st.randPosOff or (nowR - (F.st.randPosAt or 0)) >= 1.5 then
                    local ang = math.random() * math.pi * 2
                    local maxR = math.min(6, (prof.hitRange or 20) * 0.25)
                    local rad = 2 + math.random() * math.max(0.5, maxR - 2)
                    F.st.randPosOff = Vector3.new(math.cos(ang) * rad, 0, math.sin(ang) * rad)
                    F.st.randPosAt = nowR
                end
                local rp = mobPos + F.st.randPosOff + Vector3.new(0, prof.hoverY or 5, 0)
                desired = (Util.LookAt and Util.LookAt(rp, mobPos)) or CFrame.new(rp)
            end
            local hoverPos = desired and desired.Position or (groundPos + Vector3.new(0, prof.hoverY or 5, prof.hoverDist or 2))
            local gp = hoverPos
            local d = (gp - root.Position).Magnitude
            if d > (prof.closeGap or 24) then
                if Move.ClearHold then pcall(Move.ClearHold) end
                local restart = true
                if Move.IsTweening() and HUB.TweenGoalPos and (HUB.TweenGoalPos - gp).Magnitude < 35 then
                    restart = false
                end
                if restart then
                    HUB.FarmNoclip = true
                    Move.TweenAsync(gp, { speed = math.max(tonumber(Config.TweenSpeed) or 280, 180), tolerance = 3 })
                end
            else
                -- Da vao gan muc tieu: dung tween, khoa vi tri + mat nhin thang vao quai tung khung hinh.
                if Move.IsTweening() then Move.StopTween() end
                HUB.FarmNoclip = (Config.FarmPos == "Below")
                Move.HoldAt(desired or CFrame.new(gp), mobPos or groundPos)
            end

            if model and mobPos then
                local distToMob = (mobPos - root.Position).Magnitude
                if distToMob <= (prof.hitRange or 20) then
                    local aopts = opts.attackOpts and {
                        cat = opts.attackOpts.cat,
                        specific = opts.attackOpts.specific,
                        skills = opts.attackOpts.skills,
                        delay = opts.attackOpts.delay,
                    } or {}
                    aopts.aimPos = mobPos
                    Combat.Attack(aopts)
                end
                if Config.Bring then
                    Move.BringMobs(mobsList or {}, groundPos)
                end
            end
        end
        return model
    end

    -- Nhan quest neu chua co quest dung mob (khong abandon; StartQuest tu thay quest cu).
    -- Tra ve true neu dang ban viec nhan quest o NPC (skip danh mob tick nay).
    local function EnsureQuest(row, mobs)
        if not row or not row.q or not row.qi then return false end
        if not QuestSys.ShouldDoQuest(row) then return false end
        if row.min and Util.Level() < tonumber(row.min) then return false end
        local vis, title = QuestSys.ActiveQuestInfo()
        local rMobs = row.mobs or mobs or { row.mob }
        local qKey = tostring(row.q) .. "#" .. tostring(row.qi)
        if vis and Util.TitleHasMob(title, rMobs) then
            F.st.lastQGrace = 0
            F.st.qTries[qKey] = 0
            return false
        end
        local t = Now()
        if (F.st.qSkipUntil[qKey] or 0) > t then
            -- StartQuest bi server tu choi nhieu lan lien tiep -> farm mob truc tiep thay vi bay di bay lai NPC.
            return false
        end
        if (F.st.lastQGrace or 0) > t then
            -- Doi ngan sau lan goi StartQuest gan nhat de game cap nhat GUI quest.
            return false
        end
        local npcPos = QuestSys.FindNpcForRow(row)
        if not npcPos then
            SetStatus("Khong tim thay NPC quest -> farm mob truc tiep")
            return false
        end
        local _, root = Util.CharAlive()
        if not root then return true end
        local d = (npcPos - root.Position).Magnitude
        if d > 45 then
            local restart = true
            if Move.IsTweening() and HUB.TweenGoalPos and (HUB.TweenGoalPos - npcPos).Magnitude < 60 then
                restart = false
            end
            if restart then
                Move.TweenAsync(npcPos + Vector3.new(0, 5, 8), { speed = math.max(Config.TweenSpeed, 200), tolerance = 8 })
            end
            HUB.TargetLabel = "Den NPC nhan quest"
            SetStatus("Dang bay toi NPC nhan quest cho " .. tostring(rMobs[1]))
            return true
        end
        if Move.IsTweening() then Move.StopTween() end
        Move.HoldAt(CFrame.new(npcPos.X, npcPos.Y + 5, npcPos.Z + 8), npcPos)
        local ok = QuestSys.TryStart(row)
        F.st.qTries[qKey] = (F.st.qTries[qKey] or 0) + 1
        F.st.lastQGrace = t + (ok and 6 or 10)
        if F.st.qTries[qKey] >= 4 then
            F.st.qSkipUntil[qKey] = t + 120
            F.st.qTries[qKey] = 0
            AddLog("Quest " .. tostring(row.q) .. "#" .. tostring(row.qi) .. " khong duoc game chap nhan (du Lv / sai NPC / remote tra loi am) -> chuyen sang farm mob truc tiep 120s.")
        end
        SetStatus("Da goi StartQuest (" .. tostring(row.q) .. ", " .. tostring(row.qi) .. ")")
        return true
    end

    local function UseQuestFlag(flag, row)
        return (flag and true or false) and row ~= nil
    end

    -- MobStep chung cho Mob / Material / Boss / Mastery (mob thuong).
    function F.MobStep(mobNames, opts)
        opts = opts or {}
        local mobs = opts.mobs or mobNames
        if UseQuestFlag(opts.useQuest, opts.row) then
            if EnsureQuest(opts.row, opts.row.mobs or mobs) then return true end
        end
        local ground = opts.groundPos or QuestSys.MobFarmPos(mobs)
        return GoAndFight(mobs, ground, opts)
    end

    -- ======================= CAC CHE DO FARM =======================

    function F.StepLevel()
        local level = Util.Level()
        local sea = QuestSys.SeaNum()
        local expectedSea = level < 700 and 1 or (level < 1500 and 2 or 3)
        if Config.AutoSeaTravel and expectedSea ~= sea then
            if (Now() - (F.st.lastSeaTravelAt or 0)) > 30 then
                F.st.lastSeaTravelAt = Now()
                Move.TravelToSea(expectedSea)
            end
            SetStatus("Lv " .. level .. " -> dang chuyen sang Sea " .. expectedSea)
            return
        end
        local row, source = QuestSys.PickLevelRow(level)
        if not row then
            row = Data.LevelDB[sea][1]
        end
        local mobs = row.mobs or { row.mob }
        if row.min and row.min >= 2600 and Config.AutoSubmergedTravel and sea == 3 then
            if not Move.InSubmerged() then
                local nowT = Now()
                if nowT - (F.st.lastSubTry or 0) >= 20 then
                    F.st.lastSubTry = nowT
                    SetStatus("Target Submerged (Lv " .. row.min .. ") -> dang di chuyen xuong...")
                    task.spawn(function() pcall(Move.GoSubmerged) end)
                end
                -- Farm mob gan do trong luc di chuyen / khi chua vao duoc Submerged (khong chan FarmCore, khong dung im).
                F.StepNear()
                return
            end
        end
        local useQ = QuestSys.ShouldDoQuest(row)
        if level >= Data.NormalGrindCap then
            -- Cap 2800: farm mob manh nhat khong can StartQuest.
            useQ = false
        end
        if useQ and Config.AutoAbandonOther then
            local vis, title = QuestSys.ActiveQuestInfo()
            if vis and not Util.TitleHasMob(title, mobs) then
                pcall(function() QuestSys.Abandon(false) end)
            end
        end
        if F.MobStep(mobs, { useQuest = useQ, row = row }) then return end
        local tag = useQ and "Quest+EXP" or (level >= Data.NormalGrindCap and "San mob (Lv>=2800)" or "Farm mob")
        local curSt = HUB.Status or ""
        if not curSt:find("NPC", 1, true) and not curSt:find("quest", 1, true) and not curSt:find("Cho", 1, true) then
            SetStatus(tag .. " [" .. source .. "]: " .. tostring(row.mob) .. " (Lv" .. tostring(row.min) .. ")")
        end
    end

    local function CleanAliases(mobName)
        local list = {}
        local seen = {}
        local function add(n)
            if n and not seen[n] then seen[n] = true list[#list + 1] = n end
        end
        add(mobName)
        local al = Data.BossAliases[mobName]
        if al then for _, x in ipairs(al) do add(x) end end
        return list
    end

    function F.StepMob()
        local mobName = Config.SelectedMob ~= "" and Config.SelectedMob or "Bandit"
        local mobs = CleanAliases(mobName)
        local row = nil
        if Config.MobUseQuest then
            row = QuestSys.RowForMob(mobName, QuestSys.SeaNum())
        end
        F.MobStep(mobs, { useQuest = Config.MobUseQuest and row ~= nil, row = row })
        if QuestSys.FindLiveMob(mobs, F.st.target, nil) then
            F.st.lastMobGoneAt = Now()
        elseif Config.HopWhenNoMob then
            TryAutoHop("Khong co mob: " .. tostring(mobName), Config.MobHopDelay, true)
        end
    end

    function F.StepNear()
        local env = workspace:FindFirstChild("Enemies")
        local alive, root = Util.CharAlive()
        if not alive or not env then return end
        local range = Config.NearRange or 500
        local best, bestD = nil, range
        for _, m in ipairs(env:GetChildren()) do
            if Util.Alive(m) then
                local p = Util.PosOf(m)
                if p then
                    local d = (p - root.Position).Magnitude
                    if d < bestD then bestD, best = d, m end
                end
            end
        end
        if best then
            F.st.lastMobGoneAt = Now()
            local nm = Util.CleanMob(best.Name)
            GoAndFight({ nm }, Util.PosOf(best), { forceModel = best })
        else
            if Config.HopWhenNoMob then
                TryAutoHop("Khong co mob gan day", Config.MobHopDelay, true)
            end
            HUB.TargetLabel = "Khong co mob trong " .. tostring(range) .. " studs"
            SetStatus("FarmNear: dang dung cho mob gan ban (pham vi " .. tostring(range) .. ")")
        end
    end

    function F.StepBoss()
        local boss = Config.Boss or "The Gorilla King"
        local al = CleanAliases(boss)
        local sea = QuestSys.SeaNum()
        local inSea = SeaHasBoss(sea, boss) or SeaHasBoss(sea, Config.Boss)

        if Config.BossQuest then
            local bRow = QuestSys.BossQuestRow(boss)
            if bRow and QuestSys.ShouldDoQuest(bRow) then
                if EnsureQuest(bRow, bRow.mobs or al) then return end
            end
        end

        local liveBoss = QuestSys.FindLiveMob(al, F.st.target, nil)
        local ground = nil
        if liveBoss then
            ground = Util.PosOf(liveBoss)
            F.st.lastMobGoneAt = Now()
        elseif inSea then
            -- Chi dung BossPos cua Sea hien tai (tranh bay toi toa do Sea khac duoi bien).
            ground = QuestSys.MobFarmPos(al)
        else
            local spawns = QuestSys.FindMobSpawns(al)
            ground = spawns[1]
        end

        GoAndFight(al, ground)
        if not liveBoss then
            HUB.TargetLabel = "Cho boss: " .. boss
            if not ground then
                SetStatus("Boss khong o Sea nay / chua co toa do spawn: " .. boss .. " (hay chon Boss cua Sea " .. sea .. ")")
            elseif Config.HopBossMissing then
                TryAutoHop("Boss chua xuat hien", Config.BossHopDelay, true)
            end
        end
    end

    function F.StepMastery()
        -- Muc tieu kiem mastery: auto chon mob cap phu hop level hoac mob user chon.
        local mobs
        if Config.MasteryMob ~= "Auto" and Config.MasteryMob ~= "" then
            mobs = CleanAliases(Config.MasteryMob)
        else
            local row = QuestSys.PickLevelRow(Util.Level())
            mobs = row and (row.mobs or { row.mob }) or { "Bandit" }
        end
        -- Kiem tra Level mastery neu Tool co luu.
        if Config.MasteryTarget and Config.MasteryTarget > 0 then
            local tool = Combat.FindTool(Config.MasteryCat, Config.MasteryTool ~= "Auto" and Config.MasteryTool or nil)
            local ml = Combat.MasteryLevel(tool)
            if ml and ml >= Config.MasteryTarget then
                API.Set("AutoMastery", false)
                AddLog("Da dat mastery " .. ml .. " (muc tieu " .. Config.MasteryTarget .. ") -> tat AutoMastery.")
                return
            end
        end

        local ground = QuestSys.MobFarmPos(mobs)
        local mob = QuestSys.FindLiveMob(mobs, F.st.target, nil)
        local mPos = (mob and Util.PosOf(mob)) or ground
        local hpPct = 1
        if mob then
            local hp, mh = Util.HealthInfo(mob)
            hpPct = (mh > 0) and (hp / mh) or 1
        end

        local useSupport = (Config.MasteryMode == "Weaken" and mob ~= nil and hpPct > (Config.HealthSwitch / 100))
        local cat = useSupport and Config.SupportCat or Config.MasteryCat
        local specific = nil
        if not useSupport and Config.MasteryTool and Config.MasteryTool ~= "Auto" then
            specific = Config.MasteryTool
        end
        Combat.EnsureEquipped(cat, specific ~= nil, specific, useSupport ~= F.st.lastSupportState)
        F.st.lastSupportState = useSupport

        GoAndFight(mobs, mPos, {
            forceModel = mob,
            attackOpts = {
                cat = cat, specific = specific,
                skills = (not useSupport) and (Config.MasterySkills or Config.AutoSkills),
            },
        })
        if mob then
            HUB.TargetLabel = string.format("%s | %s %s (HP %.0f%%)",
                Util.CleanMob(mob.Name),
                useSupport and "Weaken" or "Ket lieu",
                tostring(cat), hpPct * 100)
        end
    end

    function F.StepMaterial()
        local mat = Config.Material or "Leather + Scrap Metal"
        local mobs = nil
        if Config.MaterialMob and Config.MaterialMob ~= "" and Config.MaterialMob ~= "Auto" then
            mobs = CleanAliases(Config.MaterialMob)
        else
            local sea = QuestSys.SeaNum()
            local map = Data.MaterialMobs[mat]
            local list = map and (map[sea] or map[1] or map[2] or map[3])
            mobs = list or { "Bandit" }
        end
        -- Kiem tra vat lieu co thuoc Sea hien tai khong (Mini Tusk = Sea 3, Radioactive = Sea 2...).
        local sea = QuestSys.SeaNum()
        local inList = false
        for _, mName in ipairs(Data.MaterialList[sea] or {}) do
            if mName == mat then inList = true break end
        end
        if not inList and Config.MaterialMob == "Auto" then
            local targetSea = nil
            for s = 1, 3 do
                if Data.MaterialMobs[mat] and Data.MaterialMobs[mat][s] then targetSea = s break end
            end
            if targetSea then
                if Config.AutoSeaTravel and sea ~= targetSea and (Now() - (F.st.lastMatTravel or 0)) > 45 then
                    F.st.lastMatTravel = Now()
                    Move.TravelToSea(targetSea)
                end
                SetStatus("Vat lieu '" .. mat .. "' thuoc Sea " .. targetSea .. " (ban o Sea " .. sea .. "). Doi Sea / bat AutoSeaTravel hoac chon MaterialMob khac.")
                return
            end
        end
        local ground = QuestSys.MobFarmPos(mobs)
        local mob = GoAndFight(mobs, ground)
        if not mob and not ground then
            SetStatus("Khong tim thay spawn mob cho " .. mat .. " o Sea hien tai (thu sang dung Sea / chon MaterialMob).")
        end
    end

    -- ======================= CHEST FARM =======================
    local chestCache, chestCacheAt = {}, 0

    local function IsChestObj(o)
        local n = (o.Name or ""):lower()
        if n:find("chest", 1, true) then
            return (o:IsA("BasePart") or o:IsA("Model"))
        end
        return false
    end

    function F.ListChests(force)
        local t = Now()
        if not force and (t - chestCacheAt) < 6 then return chestCache end
        local out = {}
        local function addList(kids)
            for _, o in ipairs(kids) do
                if IsChestObj(o) and Util.InWorkspace(o) then out[#out + 1] = o end
            end
        end
        addList(workspace:GetChildren())
        if #out == 0 then
            local cf = workspace:FindFirstChild("Chests") or workspace:FindFirstChild("Chest")
            if cf then addList(cf:GetChildren()) end
        end
        chestCache = out
        chestCacheAt = t
        return out
    end

    function F.StepChest()
        local alive, root = Util.CharAlive()
        if not alive then return end
        local list = F.ListChests(false)
        local t = Now()
        local best, bestD = nil, math.huge
        local foundAlive = 0
        for _, c in ipairs(list) do
            if Util.InWorkspace(c) then
                foundAlive = foundAlive + 1
                local p = Util.PosOf(c)
                local skipUntil = F.st.chestTries[c] or 0
                if p and skipUntil < t then
                    local d = (p - root.Position).Magnitude
                    if d < bestD then bestD, best = d, (c) end
                end
            end
        end
        if not best then
            HUB.TargetLabel = "Het chest gan day"
            if Config.ChestHop then
                TryAutoHop("Het chest", 15, true)
            else
                SetStatus("AutoChest: cho chest moi (hoac bat ChestHop de doi server khi het). So hien thi: " .. foundAlive)
            end
            return
        end
        local pos = Util.PosOf(best)
        if not pos then return end
        HUB.CurrentTarget = best
        HUB.TargetLabel = "Chest: " .. best.Name
        SetStatus("AutoChest -> " .. best.Name .. " (" .. math.floor(bestD) .. " studs)")

        local d = bestD
        if d > 30 then
            if not Move.IsTweening() then
                Move.TweenAsync(pos, { speed = math.max(Config.TweenSpeed, 350), tolerance = 3 })
            end
        else
            if Move.IsTweening() then Move.StopTween() end
            Move.TP(pos)
            -- Kich hoat touch / prompt de nhat chac chan (deu boc pcall).
            pcall(Util.TouchObject, best)
            pcall(Util.PromptInObject, best)
            F.st.chestFirstT = F.st.chestFirstT or {}
            local firstTry = F.st.chestFirstT[best]
            if not firstTry then
                F.st.chestFirstT[best] = t
            elseif (t - firstTry) > 6 then
                -- Chest van chua bi nhat sau 6s dung tai cho (khoa map/server) -> bo qua 120s.
                F.st.chestTries[best] = t + 120
                F.st.chestFirstT[best] = nil
            end
            task.wait(0.15)
            chestCacheAt = 0
        end
    end

    -- ======================= RAID =======================
    local function HasMicrochip()
        local char = Util.MyChar()
        local bp = plr:FindFirstChild("Backpack")
        for _, folder in ipairs({ bp, char }) do
            if folder then
                for _, v in ipairs(folder:GetChildren()) do
                    if v:IsA("Tool") and (v.Name:find("Microchip", 1, true) or v.Name:find("Chip", 1, true)) then
                        return v
                    end
                end
            end
        end
        return nil
    end

    function F.SelectOrBuyChip(force)
        local t = Now()
        if not force and (t - (F.st.lastChipTry or 0)) < 25 then return false end
        F.st.lastChipTry = t
        local chipTool = HasMicrochip()
        if chipTool then
            Combat.EquipTool(chipTool)
        elseif Config.AutoBuyChip then
            Util.InvokeCommF({ "RaidsNpc", "Buy", Config.RaidChip })
        else
            -- Van thu Select (mot so phien ban select chip qua giao dien microchip co san trong inventory data).
        end
        local ok, res = Util.InvokeCommF({ "RaidsNpc", "Select", Config.RaidChip })
        if not ok and chipTool then
            -- Fallback bang CommE_ neu client moi dung event cho microchip.
            pcall(function()
                local rem = S.RS and S.RS:FindFirstChild("Remotes")
                local ce = rem and rem:FindFirstChild("CommE_")
                if ce then ce:FireServer("RaidsNpc", "Select", Config.RaidChip) end
            end)
        end
        return ok, res
    end

    function F.StartRaidGuarded()
        local t = Now()
        if (t - (F.st.lastRaidStart or 0)) < 20 then return false end
        F.st.lastRaidStart = t
        F.SelectOrBuyChip(true)
        local ok, res = Util.InvokeCommF({ "RaidsNpc", "Start" })
        if ok and type(res) == "string" and res ~= "" then
            SetStatus("Raid remote tra ve: " .. res)
        end
        return ok
    end

    function F.StepRaid()
        local stopFrag = Config.RaidStopFrag or 0
        if stopFrag > 0 and Util.DataNumber({ "Fragments" }) >= stopFrag then
            API.Set("AutoRaid", false)
            AddLog("Da dat muc tieu Fragments (" .. stopFrag .. ") -> tat AutoRaid.")
            return
        end
        F.SelectOrBuyChip(false)

        -- Tim quai raid trong Enemies truoc; neu trong thi tim model quai co Humanoid ngoai workspace (raids cu).
        local mobs = {}
        local env = workspace:FindFirstChild("Enemies")
        if env then
            for _, m in ipairs(env:GetChildren()) do
                if Util.Alive(m) then mobs[#mobs + 1] = m end
            end
        end
        if #mobs == 0 then
            for _, m in ipairs(workspace:GetChildren()) do
                if m:IsA("Model") and Util.Humanoid(m) then
                    local isPlrChar = false
                    if S.Players and S.Players.GetPlayerFromCharacter then
                        pcall(function() isPlrChar = S.Players:GetPlayerFromCharacter(m) ~= nil end)
                    end
                    if not isPlrChar and Util.Alive(m) then mobs[#mobs + 1] = m end
                end
            end
        end

        local _, root = Util.CharAlive()
        if not root then return end
        local best, bestD = nil, math.huge
        for _, m in ipairs(mobs) do
            local p = Util.PosOf(m)
            if p then
                local d = (p - root.Position).Magnitude
                if d < bestD then bestD, best = d, m end
            end
        end

        if best then
            F.st.target = best
            HUB.CurrentTarget = best
            HUB.TargetLabel = "Raid: " .. Util.CleanMob(best.Name) .. " (" .. #mobs .. " con)"
            SetStatus(HUB.TargetLabel)
            local mPos = Util.PosOf(best)
            -- Trong raid dung Height vua phai de AoE trung nhieu con, khong can Bring ngoai spawn.
            local oldBring = Config.Bring
            Config.Bring = false
            GoAndFight({ Util.CleanMob(best.Name) }, mPos, { forceModel = best })
            Config.Bring = oldBring
        else
            HUB.TargetLabel = "Raid: cho vao / cho quai..."
            SetStatus("AutoRaid: chua thay quai raid (kiem tra da co Microchip & vao doi, hoac dat StartRaid neu cho thich hop)")
            -- Thu chon chip + bam start neu nguoi choi dang o ngoai va co san chip san tui.
            if not (env and #env:GetChildren() > 0) then
                F.StartRaidGuarded()
            end
        end
    end

    -- ======================= SEQUENCE =======================
    local function ParseSequence()
        local str = Config.SequenceCustom or ""
        if Config.SequencePreset and Config.SequencePreset ~= "Custom" then
            for _, p in ipairs(Data.SequencePresets) do
                if p.label == Config.SequencePreset then str = p.value break end
            end
        end
        local out = {}
        for token in tostring(str):gmatch("[^,]+") do
            local s = token:gsub("^%s+", ""):gsub("%s+$", "")
            if s ~= "" then out[#out + 1] = s end
        end
        if #out == 0 then out[1] = Config.SelectedMob or "Bandit" end
        return out
    end

    function F.StepSequence()
        local list = ParseSequence()
        if F.st.seqIndex > #list then F.st.seqIndex = 1 end
        local stepMob = list[F.st.seqIndex]
        local mobs = CleanAliases(stepMob)
        local t = Now()
        local live = QuestSys.FindLiveMob(mobs, F.st.target, nil)
        if live then F.st.sawAlive = true end

        -- Chi bam quest neu row tim duoc va nguoi choi du Lv.
        local row = QuestSys.RowForMob(stepMob, QuestSys.SeaNum())
        local doQ = (row ~= nil and row.q ~= nil) and (row.min == nil or row.min <= Util.Level()) and QuestSys.ShouldDoQuest(row)

        local vis, title = QuestSys.ActiveQuestInfo()
        local isBossLike = SeaHasBoss(QuestSys.SeaNum(), stepMob) or (Data.BossPos[stepMob] ~= nil and not (row and row.min and row.min % 25 == 0 and row.min % 75 ~= 0))

        -- Hoan thanh quest -> sang buoc tiep.
        if F.st.sawQuest and not vis then
            if (t - (F.st.lastQuestSeenAt or t)) > 3 then
                F.NextSeq(#list)
                return
            end
        end
        if vis and Util.TitleHasMob(title, mobs) then
            F.st.sawQuest = true
            F.st.lastQuestSeenAt = t
        end

        -- Boss/cuc bo mot con: thay song roi thay chet (khong con sau 3s lien tuc) -> sang buoc tiep.
        if live then
            F.st.goneSince = nil
        elseif F.st.sawAlive and not live and not vis and (t - F.st.stepStart) > 5 then
            F.st.goneSince = F.st.goneSince or t
            if (t - F.st.goneSince) >= (isBossLike and 3 or 5) then
                AddLog("Sequence: da xong muc tieu " .. tostring(stepMob) .. " -> sang buoc tiep.")
                F.NextSeq(#list)
                return
            end
        end

        -- Timeout cho buoc (mac dinh 300s) de khong ket mai 1 mob quest.
        if (t - F.st.stepStart) >= (Config.SequenceStepTime or 300) then
            AddLog("Sequence: het thoi gian buoc " .. stepMob .. " -> sang buoc tiep.")
            F.NextSeq(#list)
            return
        end

        if doQ and EnsureQuest(row, row.mobs or mobs) then
            SetStatus("Sequence buoc " .. F.st.seqIndex .. "/" .. #list .. ": nhan quest " .. stepMob)
            return
        end
        local ground = QuestSys.MobFarmPos(mobs)
        GoAndFight(mobs, ground)
        SetStatus("Sequence [" .. F.st.seqIndex .. "/" .. #list .. "] " .. stepMob .. " | buoc sau: " .. list[(F.st.seqIndex % #list) + 1])
    end

    function F.NextSeq(total)
        F.st.seqIndex = F.st.seqIndex + 1
        F.st.stepStart = Now()
        F.st.sawAlive = false
        F.st.sawQuest = false
        F.st.killedAt = nil
        F.st.goneSince = nil
        F.st.lastQGrace = 0
        F.st.target = nil
        if F.st.seqIndex > total then
            if Config.SequenceCycle then
                F.st.seqIndex = 1
            else
                F.st.seqIndex = 1
                API.Set("AutoSequence", false)
                AddLog("Hoan thanh chuoi Sequence!")
            end
        end
    end

    -- ======================= SEA EVENT =======================
    local function SeaEnemyMatch(obj, kind)
        local n = obj.Name:lower()
        if kind == "Sea Beast" or kind == "SeaBeast" then
            return n:find("sea", 1, true) and n:find("beast", 1, true) or n:find("seabeast", 1, true) or n == "sea beast"
        elseif kind == "Leviathan" then
            return n:find("leviathan", 1, true) ~= nil
        elseif kind == "Shark" then
            return n == "shark" or n:find("shark", 1, true) ~= nil and not n:find("terror", 1, true)
        elseif kind == "Terrorshark" then
            return n:find("terror", 1, true) ~= nil and n:find("shark", 1, true) ~= nil
        elseif kind == "Piranha" then
            return n:find("piranha", 1, true) ~= nil
        elseif kind == "Fish Crew" then
            return n:find("fish", 1, true) ~= nil and (n:find("crew", 1, true) or n:find("pirate", 1, true))
        elseif kind == "Haunted Crew" then
            return n:find("haunted", 1, true) ~= nil or n:find("ghost", 1, true) ~= nil
        elseif kind == "FishBoat" then
            return n:find("fish", 1, true) ~= nil or n:find("boat", 1, true) ~= nil or n:find("ship", 1, true) ~= nil
        elseif kind == "PirateGrandBrigade" then
            return n:find("brigade", 1, true) ~= nil or n:find("pirate", 1, true) ~= nil
        end
        return false
    end

    local function EnemyRootPos(m)
        -- SeaBeast trong game co than phan BasePart / PrimaryPart / HumanoidRootPart, guard ky.
        local okP, p = pcall(function()
            local h = m:FindFirstChild("HumanoidRootPart")
            if h then return h.Position end
            local b = m:FindFirstChild("Beast") or m:FindFirstChild("Head")
            if b and b:IsA("BasePart") then return b.Position end
            local prim = m.PrimaryPart
            if prim then return prim.Position end
            local cf = m:GetPivot()
            return cf.Position
        end)
        if okP and p then return p end
        return Util.PosOf(m)
    end

    function F.FindSeaEvent(kind)
        kind = kind or Config.SeaEventType or "Sea Beast"
        local found = {}
        local function scanFolder(folder)
            if not folder then return end
            for _, m in ipairs(folder:GetChildren()) do
                if SeaEnemyMatch(m, kind) and Util.Alive(m) then
                    local p = EnemyRootPos(m)
                    if p then found[#found + 1] = { model = m, pos = p } end
                end
            end
        end
        local sb = workspace:FindFirstChild("SeaBeasts")
        scanFolder(sb)
        if kind ~= "Sea Beast" then
            scanFolder(workspace:FindFirstChild("Boats"))
            scanFolder(workspace:FindFirstChild("Enemies"))
            scanFolder(workspace)
        end
        -- Neu user chon Sea Beast nhung ten model khac, mo rong sang workspace de tim voi Alive hop le.
        if #found == 0 and (kind == "Sea Beast" or kind == "Leviathan") then
            for _, m in ipairs(workspace:GetChildren()) do
                if (m:IsA("Model")) and SeaEnemyMatch(m, kind) and Util.Alive(m) then
                    local p = EnemyRootPos(m)
                    if p then found[#found + 1] = { model = m, pos = p } end
                end
            end
        end
        return found
    end

    function F.StepSeaEvent()
        local kind = Config.SeaEventType or "Sea Beast"
        local list = F.FindSeaEvent(kind)
        local alive, root = Util.CharAlive()
        if not alive then return end
        local target, bestD = nil, math.huge
        for _, e in ipairs(list) do
            local d = (e.pos - root.Position).Magnitude
            if d < bestD then bestD, target = d, e end
        end
        if not target then
            HUB.TargetLabel = "Khong co " .. kind
            SetStatus("Dang tim " .. kind .. " (hammua: Sea Events / spawn theo game)...")
            if Config.HopSeaEvent then TryAutoHop("Khong thay Sea Event", Config.SeaEventHopDelay, true) end
            return
        end
        HUB.CurrentTarget = target.model
        local hp, mh = Util.HealthInfo(target.model)
        HUB.TargetLabel = target.model.Name .. " [" .. math.floor(hp) .. "/" .. math.floor(mh) .. "]"
        SetStatus("Dang danh Sea Event: " .. kind .. " (" .. math.floor(bestD) .. " studs)")

        local pos = target.pos
        -- Giu do cao tren mat nuoc, cho Leviathan/Sea Beast dung SeaHeight.
        local weapon = Config.Weapon or "Melee"
        local melee = (weapon == "Melee" or weapon == "Sword")
        local prof = (Combat.AttackProfile and Combat.AttackProfile(weapon)) or { hitRange = 20, hoverY = 5 }
        local atkDist = prof.hitRange or 25
        local desiredPos
        if melee then
            -- Vung danh can: bay sat phia tren boss de M1 cham duoc (tranh bug bay 80 studs nen khong bao gio cham).
            local yHover = math.max(4, math.min(prof.hoverY or 5, 9))
            desiredPos = pos + Vector3.new(0, yHover, 2)
            atkDist = math.max(atkDist, yHover + 6)
        else
            local yOff = (kind == "Sea Beast" or kind == "Leviathan") and (Config.SeaHeight or 80) or (Config.Height or 30)
            desiredPos = pos + Vector3.new(0, yOff, 0)
            if weapon == "Gun" then
                atkDist = math.max(atkDist, yOff + 350)
            elseif weapon == "Blox Fruit" then
                atkDist = math.max(atkDist, yOff + 120)
            end
        end
        local d = (desiredPos - root.Position).Magnitude
        if d > (melee and 16 or 50) then
            if not Move.IsTweening() then
                Move.TweenAsync(desiredPos, { speed = math.max(tonumber(Config.TweenSpeed) or 250, 280), tolerance = 3 })
            end
        else
            if Move.IsTweening() then Move.StopTween() end
            local lookPos = melee and Vector3.new(pos.X, pos.Y, pos.Z) or Vector3.new(pos.X, desiredPos.Y, pos.Z)
            local holdCF = Util.LookAt(desiredPos, lookPos) or CFrame.new(desiredPos)
            Move.HoldAt(holdCF, pos)
        end
        if (root.Position - pos).Magnitude <= atkDist then
            Combat.Attack({ cat = weapon, aimPos = pos })
        elseif melee then
            SetStatus("Dang ap sat danh " .. kind .. " bang " .. weapon .. " (cach " .. math.floor((root.Position - pos).Magnitude) .. " studs)")
        end
    end

    -- ======================= FRUIT DROP =======================
    function F.StepFruitDrop()
        local list = Util.FindDroppedFruits and Util.FindDroppedFruits() or {}
        local alive, root = Util.CharAlive()
        if not alive then return end
        local best, bestP, bestD = nil, nil, math.huge
        for _, item in ipairs(list) do
            local pos = item.pos
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < bestD then bestD, best, bestP = d, item, pos end
            end
        end
        if not best then
            HUB.TargetLabel = "Khong co fruit tren san"
            SetStatus("AutoFruitDrop: dang quet fruit roi tren map...")
            return
        end
        HUB.CurrentTarget = best.model or best.obj
        HUB.TargetLabel = "Nhat fruit: " .. tostring(best.name or "Fruit")
        SetStatus(HUB.TargetLabel)
        if bestD > 18 then
            Move.TweenAsync(bestP, { speed = math.max(Config.TweenSpeed, 350), tolerance = 4 })
        else
            if Move.IsTweening() then Move.StopTween() end
            Move.TP(bestP)
            if best.model then
                Util.PromptInObject(best.model)
                Util.TouchObject(best.model)
            end
            task.wait(0.15)
        end
    end

    -- Kill Aura doc lap (chi danh mob rat gan, KHONG di chuyen nhan vat, KHONG xung dot mode).
    local killAuraNext = 0
    function F.KillAuraTick()
        if not Config.AutoKillAura then return end
        local t = Now()
        if t < killAuraNext then return end
        local env = workspace:FindFirstChild("Enemies")
        local alive, root = Util.CharAlive()
        if not env or not alive then return end
        local n = 0
        for _, m in ipairs(env:GetChildren()) do
            if n >= 6 then break end
            if Util.Alive(m) then
                local p = Util.PosOf(m)
                if p and (p - root.Position).Magnitude < 28 then
                    Combat.Attack({ delay = Config.AttackDelay, skills = false })
                    n = n + 1
                    killAuraNext = t + (Config.AttackDelay or 0.15)
                    break
                end
            end
        end
    end

    -- Dispatcher 1 vong lap duy nhat cho tat ca che do farm.
    function F.Dispatch()
        if HUB.Destroyed or not HUB.Alive then return end
        local mode = GetCurrentFarmMode()
        if mode == "None" then
            if F.st.activeMode ~= "None" then
                ResetState("None")
                if Move.IsTweening() then Move.StopTween() end
                HUB.FarmNoclip = false
                SetStatus("Da dung farm (Stop All / tat mode)")
            end
            return
        end
        if F.st.activeMode ~= mode then ResetState(mode) end
        if (Now() - HUB.LastManualTp) < 3 then
            HUB.FarmNoclip = false
            SetStatus("Nhuong 3s sau teleport tay...")
            return
        end
        if F.SafeTick() then return end
        if F.AvoidPlayersTick() then return end

        local map = {
            Level = F.StepLevel, Mob = F.StepMob, Near = F.StepNear,
            Boss = F.StepBoss, Mastery = F.StepMastery, Material = F.StepMaterial,
            Chest = F.StepChest, Raid = F.StepRaid, Fruit = F.StepFruitDrop,
            Sequence = F.StepSequence, SeaEvent = F.StepSeaEvent,
        }
        local fn = map[mode]
        if fn then fn() end
    end

    return F
end)()

-- ===== FILE: 06_items_shop.lua =====
-- ============================================================================
-- ITEMS / FRUITS / SHOP / PLAYER MOD / TELEPORT / SERVER HOP
-- Remote phu thuoc noi dung game -> luon boc pcall va ghi log/status ro rang.
-- ============================================================================

Items = (function()
    local M = {}
    M.RareFruits = { "Dragon-Dragon", "Gas-Gas", "Yeti-Yeti", "Kitsune-Kitsune", "T-Rex-T-Rex" }

    M.FruitNames = {
        "Flame-Flame", "Ice-Ice", "Quake-Quake", "Light-Light", "Dark-Dark",
        "Sand-Sand", "Magma-Magma", "Smoke-Smoke", "Spike-Spike", "Spring-Spring",
        "Kilo-Kilo", "Spin-Spin", "Rocket-Rocket", "Blade-Blade", "Chop-Chop",
        "Bomb-Bomb", "Falcon-Falcon", "Revive-Revive", "Diamond-Diamond",
        "Barrier-Barrier", "String-String", "Phoenix-Phoenix", "Rumble-Rumble",
        "Paw-Paw", "Gravity-Gravity", "Buddha-Buddha", "Shadow-Shadow", "Venom-Venom",
        "Control-Control", "Spirit-Spirit", "Love-Love", "Portal-Portal",
        "Sound-Sound", "Leopard-Leopard", "Dough-Dough", "Dragon-Dragon",
        "Gas-Gas", "Yeti-Yeti", "Kitsune-Kitsune", "T-Rex-T-Rex", "Mammoth-Mammoth",
    }

    local function Now() return os.clock() end

    function M.AttrString(tool, key)
        local ok, v = pcall(function() return tool:GetAttribute(key) end)
        if ok and type(v) == "string" and v ~= "" then return v end
        local ok2, v2 = pcall(function()
            local c = tool:FindFirstChild(key)
            if c and c.Value then return tostring(c.Value) end
            return nil
        end)
        if ok2 and v2 and v2 ~= "" then return v2 end
        return nil
    end

    -- Phan biet fruit vat ly (an / nhat duoc) voi tool nang luong fruit dang trang bi mastery.
    function M.IsPhysicalFruit(tool)
        if not tool or not tool:IsA("Tool") then return false end
        local orig = M.AttrString(tool, "OriginalName")
        if orig and orig ~= "" then return true end
        if tool:FindFirstChild("EatRemote") then return true end
        return false
    end

    function M.OriginalName(tool)
        return M.AttrString(tool, "OriginalName") or tool.Name
    end

    function M.BagFruits()
        local list = {}
        local seen = {}
        local function scan(folder)
            if not folder then return end
            for _, t in ipairs(folder:GetChildren()) do
                if M.IsPhysicalFruit(t) and not seen[t] then
                    seen[t] = true
                    list[#list + 1] = { tool = t, orig = M.OriginalName(t), label = M.OriginalName(t) }
                end
            end
        end
        scan(plr:FindFirstChild("Backpack"))
        scan(Util.MyChar())
        return list
    end

    function M.BagFruitChoices()
        local out = {}
        local seen = {}
        for _, it in ipairs(M.BagFruits()) do
            if not seen[it.label] then
                seen[it.label] = true
                out[#out + 1] = it.label
            end
        end
        table.sort(out)
        if #out == 0 then out[1] = "(khong co fruit vat ly trong bag)" end
        return out
    end

    function M.StoreTool(tool)
        if not M.IsPhysicalFruit(tool) then return false end
        local orig = M.OriginalName(tool)
        local ok, res = Util.InvokeCommF({ "StoreFruit", orig, tool })
        return ok and res ~= false
    end

    function M.StoreAll(manual)
        local list = M.BagFruits()
        if #list == 0 then
            if manual then
                AddLog("Khong co fruit vat ly nao trong Backpack de cat.")
                SetStatus("Bag khong co fruit vat ly (chi co tool nang luong thi khong can cat).")
            end
            return 0
        end
        local n = 0
        for _, it in ipairs(list) do
            if M.StoreTool(it.tool) then n = n + 1 end
        end
        if n > 0 or manual then
            AddLog("Da goi StoreFruit cho " .. tostring(n) .. "/" .. tostring(#list) .. " fruit.")
            SetStatus("StoreFruit: da gui " .. tostring(n) .. "/" .. tostring(#list) .. " fruit vao Inventory.")
        end
        return n
    end

    -- GetFruits tu server co nhieu dinh dang -> chuan hoa thanh { {name=..., count=...}, ... }
    function M.GetStoredList()
        local ok, res = Util.InvokeCommF({ "GetFruits" })
        if not ok or type(res) ~= "table" then return {}, false end
        local out, seen = {}, {}
        local function add(name, count)
            name = tostring(name or "")
            if name ~= "" and name ~= "nil" and not seen[name] then
                seen[name] = true
                out[#out + 1] = { name = name, count = tonumber(count) or 1 }
            end
        end
        for k, v in pairs(res) do
            if type(v) == "table" then
                local nm = v.Name or v.FruitName or v.name or (type(k) == "string" and k) or nil
                local ct = v.Count or v.Amount or v.amount or 1
                if nm then add(nm, ct) end
            elseif type(v) == "string" then
                add(v, 1)
            elseif type(k) == "string" and (type(v) == "number" or v == true) then
                add(k, type(v) == "number" and v or 1)
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out, true
    end

    local lastStoredCache, storedCacheAt = {}, 0
    function M.RefreshStoredCache()
        local l, ok = M.GetStoredList()
        if ok then lastStoredCache = l end
        storedCacheAt = Now()
        return lastStoredCache, ok
    end
    function M.StoredChoices(refresh)
        local t = Now()
        if refresh or (t - storedCacheAt) > 30 then
            M.RefreshStoredCache()
        end
        local out = {}
        for _, r in ipairs(lastStoredCache) do
            out[#out + 1] = r.name .. (r.count > 1 and (" x" .. r.count) or "")
        end
        if #out == 0 then out[1] = "(bam Refresh de tai Inventory)" end
        return out
    end

    function M.RawStoredName(sel)
        if not sel then return "" end
        return (tostring(sel):gsub("%s+x%d+$", ""))
    end

    function M.TakeStored(sel)
        local name = M.RawStoredName(sel)
        if name == "" or name:find("^%(") then
            SetStatus("Chon fruit hop le trong danh sach Stored (bam Refresh truoc).", true)
            return false
        end
        -- Thu ten chuan khong co hau to - cu kiep? Server thuong nhan ten hien thi. Thu thang ten truoc.
        local ok, res = Util.InvokeCommF({ "TakeFruit", name })
        if (not ok) or res == false then
            ok, res = Util.InvokeCommF({ "UnstoreFruit", name })
        end
        local good = (ok and res ~= false)
        AddLog("TakeFruit '" .. name .. "': " .. tostring(res or good))
        SetStatus("Da goi lay fruit '" .. name .. "' (" .. tostring(res or good) .. ")")
        task.delay(1.5, function() pcall(M.RefreshStoredCache) end)
        return good
    end

    function M.EatFruitTool(tool)
        if not M.IsPhysicalFruit(tool) then return false end
        local er = tool:FindFirstChild("EatRemote")
        if er then
            local ok1 = pcall(function() er:InvokeServer() end)
            if ok1 then return true end
            local ok2 = pcall(function() er:FireServer() end)
            if ok2 then return true end
        end
        local t = Combat.EquipTool(tool)
        if t then pcall(function() t:Activate() end) return true end
        return false
    end

    function M.EatSelectedFromBag(selLabel)
        local name = M.RawStoredName(selLabel)
        for _, it in ipairs(M.BagFruits()) do
            if it.label == name then
                local ok = M.EatFruitTool(it.tool)
                SetStatus("An fruit '" .. it.orig .. "': " .. tostring(ok))
                return ok
            end
        end
        SetStatus("Khong tim thay fruit vat ly '" .. tostring(name) .. "' trong Backpack.", true)
        return false
    end

    function M.BuySpecificFruit(name)
        name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if name == "" then return false end
        local tries = {
            { "BuyBloxFruit", name },
            { "BuyFruit", name },
        }
        for _, args in ipairs(tries) do
            local ok, res = Util.InvokeCommF(args)
            if ok and res ~= false then
                AddLog("Mua fruit '" .. name .. "': " .. tostring(res ~= nil and res or "da gui lenh"))
                SetStatus("Buy " .. name .. ": " .. tostring(res ~= nil and res or "da goi remote (xem bag)"))
                return true
            end
        end
        SetStatus("Mua " .. name .. " that bai (server hien tai khong nhan BuyBloxFruit / het Beli).", true)
        return false
    end

    function M.BuyRandomFruit(manual)
        local tries = {
            { "Cousin", "Buy" },
            { "BuyRandomFruit" },
        }
        for _, args in ipairs(tries) do
            local ok, res = Util.InvokeCommF(args)
            if ok and res ~= false then
                local msg = tostring(res ~= nil and res or "da goi Gacha")
                SetStatus("Random fruit: " .. msg)
                AddLog("Random fruit: " .. msg)
                return true
            end
        end
        if manual then
            SetStatus("Gacha random hien chua kha dung (co the doi remote sau Update / chua du cooldown).", true)
        end
        return false
    end

    -- ================= SERVER HOP (CHI KHI USER BAT HOAC BAM NUT) =================
    local hopping = false
    function M.ServerHop(reason, manual)
        if hopping then return false end
        local nowT = os.time()
        -- Hop tu dong chi cho phep khi co toggle dieu kien bat; nut tay luon cho phep.
        if not manual then
            local allowed = Config.HopBossMissing or Config.HopWhenNoMob or Config.ChestHop or Config.HopSeaEvent or Config.AutoHop
            if not allowed then return false end
        end
        local _ = nowT
        hopping = true
        task.spawn(function()
            local okHop = pcall(function()
                -- 1) __ServerBrowser trong getgenv/_G neu hub moi truong cung cap san danh sach JobId.
                local envG = (type(getgenv) == "function" and getgenv()) or _G
                local sb = envG and rawget(envG, "__ServerBrowser")
                local candidateIds = {}
                if type(sb) == "table" then
                    for _, v in ipairs(sb) do
                        if type(v) == "string" and v ~= tostring(game.JobId) then candidateIds[#candidateIds + 1] = v end
                    end
                end

                -- 2) Public Roblox Servers API qua HttpGet + JSONDecode (co cursor neu trang 1 toan server full).
                local cursor = nil
                for page = 1, 3 do
                    if #candidateIds > 0 then break end
                    local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
                    if cursor then url = url .. "&cursor=" .. tostring(cursor) end
                    local okG, body = pcall(function() return game:HttpGet(url) end)
                    if okG and type(body) == "string" and S.Http then
                        local okJ, data = pcall(function() return S.Http:JSONDecode(body) end)
                        if okJ and type(data) == "table" and type(data.data) == "table" then
                            for _, srv in ipairs(data.data) do
                                local playing = tonumber(srv.playing) or 999
                                local maxp = tonumber(srv.maxPlayers) or 12
                                local id = tostring(srv.id or "")
                                local jid = tostring(game.JobId or "")
                                local notVisited = true
                                for _, vv in ipairs(HUB.VisitedServers) do
                                    if vv == id then notVisited = false break end
                                end
                                if id ~= "" and id ~= jid and notVisited and playing < maxp and playing <= (Config.HopMaxPlayers or 12) then
                                    candidateIds[#candidateIds + 1] = id
                                end
                            end
                            cursor = data.nextPageCursor
                        end
                    end
                    if not cursor then break end
                end

                if #candidateIds == 0 then
                    error("Khong tim thay server con cho trong danh sach cong khai.")
                end

                -- Chon ngau nhien 1 server trong danh sach hop le.
                math.randomseed(math.floor(os.clock() * 1000) % 1000000 + 1)
                local jobId = candidateIds[math.random(1, #candidateIds)]
                HUB.VisitedServers[#HUB.VisitedServers + 1] = jobId
                if #HUB.VisitedServers > 60 then table.remove(HUB.VisitedServers, 1) end
                AddLog("ServerHop (" .. tostring(reason or "manual") .. ") -> " .. jobId)
                SetStatus("Dang chuyen server (" .. tostring(reason or "hop") .. ")...")
                if not S.Teleport then error("TeleportService khong kha dung") end
                local okT, errT = pcall(function()
                    S.Teleport:TeleportToPlaceInstance(game.PlaceId, jobId, plr)
                end)
                if not okT then
                    -- Fallback TeleportService:Teleport
                    S.Teleport:Teleport(game.PlaceId, plr)
                end
                local _ = errT
            end)
            task.wait(4)
            hopping = false
            if not okHop then AddLog("ServerHop that bai hoac bi huy (HTTP hop tre / game chan).", true) end
        end)
        return true
    end

    return M
end)()

Shop = (function()
    local SMod = {}

    function SMod.SetTeam(team)
        local ok, res = Util.InvokeCommF({ "SetTeam", team })
        local good = (ok and res ~= false)
        SetStatus("SetTeam (" .. tostring(team) .. "): " .. tostring(res ~= nil and res or good), not good)
        return good
    end

    local lastAutoTeamAt = 0
    function SMod.AutoTeamTick(force)
        if not Config.AutoTeam and not force then return false end
        local want = tostring(Config.TeamChoice or "Pirates")
        local cur = Util.TeamName()
        if not force and cur ~= "" then return false end
        local nowT = os.clock()
        if not force and (nowT - lastAutoTeamAt) < 30 then return false end
        lastAutoTeamAt = nowT
        return SMod.SetTeam(want)
    end

    function SMod.BuyBuso()
        local ok, res = Util.InvokeCommF({ "BuyHaki" })
        local good = (ok and res ~= false)
        SetStatus("BuyHaki (Buso): " .. tostring(res ~= nil and res or good), not good)
        return good
    end

    function SMod.RefundStats()
        local ok, res = Util.InvokeCommF({ "RefundStats" })
        if (not ok) or res == false then ok, res = Util.InvokeCommF({ "ResetStats" }) end
        local good = (ok and res ~= false)
        SetStatus("Reset/Refund Stats: " .. tostring(res ~= nil and res or good), not good)
        return good
    end

    -- Mua chip Basic bang cach bay den Mysterious Scientist va bam prompt (neu co).
    function SMod.BuyBasicChipAtNpc()
        local npcPos = QuestSys.FindNpcPos("Mysterious Scientist")
        local npcModel = nil
        local npcs = workspace:FindFirstChild("NPCs")
        local function findIn(folder)
            if not folder then return nil end
            for _, m in ipairs(folder:GetChildren()) do
                if m.Name == "Mysterious Scientist" then return m end
            end
            return nil
        end
        npcModel = findIn(npcs) or findIn(workspace)
        if npcPos then
            Move.ManualTeleport(npcPos + Vector3.new(0, 3, 5))
            task.delay(1.5, function()
                if npcModel then pcall(Util.PromptInObject, npcModel) end
            end)
            SetStatus("Da den Mysterious Scientist (Lv 1100+, $100k, cooldown 2h) - prompt se tu bam neu executor ho tro.")
        else
            -- Fallback thu remote commF pho bien cua Raid Scientist.
            local ok, res = Util.InvokeCommF({ "RaidsNpc", "Buy", "Microchip" })
            if (not ok) or res == false then
                SetStatus("Khong tim thay NPC Mysterious Scientist trong map nay (hay chuyen Sea / den hop mua chip).", true)
            else
                SetStatus("Da thu mua Microchip qua RaidsNpc: " .. tostring(res or true))
            end
        end
        return npcPos ~= nil
    end

    function SMod.LawChip()
        local ok, res = Util.InvokeCommF({ "BlackbeardReward", "Microchip", "2" })
        local good = (ok and res ~= false)
        SetStatus("Law chip (BlackbeardReward 2): " .. tostring(res ~= nil and res or good), not good)
        return good
    end

    function SMod.StartRaidButton()
        local ok, res = Util.InvokeCommF({ "RaidsNpc", "Start" })
        if (not ok) or res == false then ok, res = Util.InvokeCommF({ "StartRaid" }) end
        local good = (ok and res ~= false)
        SetStatus("Start Raid (best-effort): " .. tostring(res ~= nil and res or good), not good)
        return good
    end

    HUB.OnChange("AutoTeam", function(on)
        if on then
            task.spawn(function() pcall(SMod.AutoTeamTick, true) end)
        end
    end)

    return SMod
end)()

PlayerMod = (function()
    local P = {}
    local savedChar = nil
    local origWS, origJP = nil, nil
    local flyLastT = 0

    function P.Init()
        if S.UIS and S.UIS.JumpRequest then
            SafeBind(S.UIS.JumpRequest, function()
                if not Config.InfJump or HUB.Destroyed then return end
                local hum = Util.MyHum()
                if hum then
                    pcall(function()
                        hum:ChangeState(Enum.HumanoidStateType.Jumping)
                    end)
                    pcall(function() hum.Jump = true end)
                end
            end)
        end
    end

    function P.RestoreCharStats()
        if savedChar then
            local hum = Util.Humanoid(savedChar)
            if hum then
                if origWS then pcall(function() hum.WalkSpeed = origWS end) end
                if origJP then
                    pcall(function() hum.JumpPower = origJP end)
                    pcall(function() hum.UseJumpPower = true end)
                end
            end
        end
        savedChar, origWS, origJP = nil, nil, nil
    end

    function P.NeedsPhysRestore()
        return savedChar ~= nil
    end

    function P.PhysTick()
        local char = Util.MyChar()
        local hum = Util.MyHum()
        if not char or not hum then P.RestoreCharStats() return end
        if not Config.WalkSpeedOn and not Config.JumpPowerOn and not Config.InfiniteEnergy then
            if savedChar then P.RestoreCharStats() end
            return
        end
        if savedChar ~= char then
            P.RestoreCharStats()
            savedChar = char
            origWS = tonumber(hum.WalkSpeed) or 16
            origJP = tonumber(hum.JumpPower) or 50
        end

        if Config.WalkSpeedOn then
            pcall(function() hum.WalkSpeed = Config.WalkSpeed end)
        elseif origWS then
            pcall(function()
                if math.abs((hum.WalkSpeed or 0) - Config.WalkSpeed) < 0.5 then hum.WalkSpeed = origWS end
            end)
        end

        if Config.JumpPowerOn then
            pcall(function() hum.UseJumpPower = true end)
            pcall(function() hum.JumpPower = Config.JumpPower end)
        elseif origJP then
            pcall(function()
                if math.abs((hum.JumpPower or 0) - Config.JumpPower) < 0.5 then hum.JumpPower = origJP end
            end)
        end

        if Config.InfiniteEnergy then
            pcall(function()
                local en = char:FindFirstChild("Energy") or hum:FindFirstChild("Energy")
                if not en then
                    local d = plr:FindFirstChild("Data")
                    en = plr:FindFirstChild("Energy") or (d and d:FindFirstChild("Energy"))
                end
                if en and en.Value ~= nil then
                    local maxV = 10000
                    if en.MaxValue and tonumber(en.MaxValue) and tonumber(en.MaxValue) > 100 then maxV = tonumber(en.MaxValue) end
                    en.Value = maxV
                end
            end)
        end
    end

    function P.FlyTick()
        local mode = GetCurrentFarmMode()
        if not Config.Fly or mode ~= "None" then
            if HUB.FlyNoclip then HUB.FlyNoclip = false end
            flyLastT = 0
            return
        end
        local alive, root = Util.CharAlive()
        local char = Util.MyChar()
        if not alive or not char then return end
        HUB.FlyNoclip = true
        local t = os.clock()
        local dt = flyLastT > 0 and math.min(0.2, math.max(0.01, t - flyLastT)) or 0.05
        flyLastT = t

        local camCF = nil
        pcall(function() camCF = workspace.CurrentCamera and workspace.CurrentCamera.CFrame end)
        local fwd = Vector3.new(0, 0, -1)
        local right = Vector3.new(1, 0, 0)
        if camCF then
            local okL, lv = pcall(function() return camCF.LookVector end)
            local okR, rv = pcall(function() return camCF.RightVector end)
            if okL and lv then fwd = Vector3.new(lv.X, lv.Y, lv.Z) end
            if okR and rv then right = Vector3.new(rv.X, 0, rv.Z) end
        end

        local mx, my, mz = 0, 0, 0
        local function down(name)
            local ok, b = pcall(function() return S.UIS and S.UIS:IsKeyDown(Enum.KeyCode[name]) end)
            return ok and b
        end
        if down("W") then mx = mx + fwd.X my = my + fwd.Y mz = mz + fwd.Z end
        if down("S") then mx = mx - fwd.X my = my - fwd.Y mz = mz - fwd.Z end
        if down("D") then mx = mx + right.X mz = mz + right.Z end
        if down("A") then mx = mx - right.X mz = mz - right.Z end
        if down("Space") then my = my + 1 end
        if down("LeftControl") or down("LeftShift") then my = my - 1 end

        local speed = Config.FlySpeed or 80
        local pos = root.Position
        if mx ~= 0 or my ~= 0 or mz ~= 0 then
            local len = math.sqrt(mx * mx + my * my + mz * mz)
            pos = pos + Vector3.new(mx / len * speed * dt, my / len * speed * dt, mz / len * speed * dt)
        end
        pcall(function()
            char:PivotTo(CFrame.new(pos))
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            root.Velocity = Vector3.new(0, 0, 0)
        end)
    end

    local STAT_MAP = {
        { key = "StatMelee", arg = "Melee", find = { "Melee" } },
        { key = "StatDefense", arg = "Defense", find = { "Defense" } },
        { key = "StatSword", arg = "Sword", find = { "Sword" } },
        { key = "StatGun", arg = "Gun", find = { "Gun" } },
        { key = "StatFruit", arg = "Demon Fruit", find = { "Demon Fruit", "Blox Fruit", "Fruit" } },
    }

    function P.StatCurrent(names)
        local ok, val = pcall(function()
            local d = plr:FindFirstChild("Data")
            if d then
                for _, n in ipairs(names) do
                    local o = d:FindFirstChild(n)
                    if o and o.Value then return tonumber(o.Value) end
                end
            end
            return nil
        end)
        if ok and val then return val end
        return nil
    end

    function P.StatsTick()
        local any = Config.StatMelee or Config.StatDefense or Config.StatSword or Config.StatGun or Config.StatFruit
        if not any then return end
        local points = Util.DataNumber({ "Points" })
        if points <= 0 then return end
        local cap = math.min(Util.Level(), Config.StatCap or 2800)
        local remaining = points
        local batch = math.max(1, math.min(Config.StatBatch or 100, 500))
        local did = 0
        for _, s in ipairs(STAT_MAP) do
            if Config[s.key] and remaining > 0 then
                local cur = P.StatCurrent(s.find)
                local room = batch
                if cur then room = math.max(0, math.min(batch, cap - cur)) end
                local sendN = math.min(remaining, room)
                if sendN > 0 then
                    local ok, res = Util.InvokeCommF({ "AddPoint", s.arg, sendN })
                    if ok and res ~= false then
                        remaining = remaining - sendN
                        did = did + sendN
                    else
                        break
                    end
                end
            end
        end
        if did > 0 then
            SetStatus("Auto Stats: vua cong " .. tostring(did) .. " diem (con lai ~" .. tostring(remaining) .. ")")
        end
    end

    return P
end)()


-- Khi tat WalkSpeedOn / JumpPowerOn, khoi phuc ngay gia tri goc va xoa cache neu ca hai deu tat.
do
    local function MaybeRestorePhys()
        if (not Config.WalkSpeedOn) and (not Config.JumpPowerOn) then
            if PlayerMod and PlayerMod.RestoreCharStats then pcall(PlayerMod.RestoreCharStats) end
        end
    end
    HUB.OnChange("Fly", function(on) if not on then HUB.FlyNoclip = false end end)
    HUB.OnChange("WalkSpeedOn", function(on) if not on then MaybeRestorePhys() end end)
    HUB.OnChange("JumpPowerOn", function(on) if not on then MaybeRestorePhys() end end)
end

-- ===== FILE: 07_vis_teleport.lua =====
-- ============================================================================
-- TELEPORT DATA (live Locations / NPCs / Player / SavedSpots) + ESP & VISUAL
-- ============================================================================
PlayerMod.IslandStatic = {
    [1] = {
        { name = "Starter / Pirate Island", pos = Vector3.new(1059, 18, 1550) },
        { name = "Jungle (Monkey)", pos = Vector3.new(-1598, 40, 147) },
        { name = "Colosseum", pos = Vector3.new(-1292, 56, -3339) },
        { name = "Magma Village", pos = Vector3.new(-5313, 11, 8515) },
        { name = "Prison", pos = Vector3.new(-5333, 7, 3145) },
        { name = "Fishman Island Gate", pos = Vector3.new(61122, 18, 1569) },
        { name = "Sky Island Gate", pos = Vector3.new(-7894, 5547, -380) },
        { name = "Frozen Village", pos = Vector3.new(1250, 12, -1330) },
    },
    [2] = {
        { name = "Swan Mansion", pos = Vector3.new(-390, 332, 673) },
        { name = "Don Swan Room", pos = Vector3.new(2285, 15, 905) },
        { name = "Cursed Ship", pos = Vector3.new(923, 126, 32852) },
        { name = "Hot and Cold Entrance", pos = Vector3.new(-390, 332, 673) },
    },
    [3] = {
        { name = "Port Town / Pirate Port", pos = Vector3.new(-712, 99, 5712) },
        { name = "Hydra Island", pos = Vector3.new(5657, 1013, -335) },
        { name = "Great Tree / Mansion", pos = Vector3.new(-12462, 375, -7552) },
        { name = "Castle on the Sea", pos = Vector3.new(-5036, 315, -3179) },
        { name = "Temple of Time", pos = Vector3.new(28310, 14897, 110) },
        { name = "Tiki Outpost", pos = Vector3.new(-16547, 62, -173) },
        { name = "Sub Port (Submerged)", cf = Data.SubmarineNpcCF },
    },
}

function PlayerMod.IslandNames()
    local sea = QuestSys.SeaNum()
    local names, seen = {}, {}
    local loc = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    if loc then
        for _, c in ipairs(loc:GetChildren()) do
            local p = Util.PosOf(c)
            if p and not seen[c.Name] then
                seen[c.Name] = true
                names[#names + 1] = c.Name
            end
        end
    end
    for _, it in ipairs(PlayerMod.IslandStatic[sea] or {}) do
        if not seen[it.name] then
            seen[it.name] = true
            names[#names + 1] = it.name
        end
    end
    if #names == 0 then names[1] = "(chua load Locations)" end
    table.sort(names, function(a, b)
        if a:find("^%(") and not b:find("^%(") then return false end
        return a < b
    end)
    return names
end

function PlayerMod.IslandPos(name)
    local locFolder = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    if locFolder and name then
        local m = locFolder:FindFirstChild(name)
        if m then
            local p = Util.PosOf(m)
            if p then return p end
        end
    end
    local sea = QuestSys.SeaNum()
    for _, it in ipairs(PlayerMod.IslandStatic[sea] or {}) do
        if it.name == name then
            if it.cf then return it.cf.Position end
            return it.pos
        end
    end
    return nil
end

local npcNamesCache, npcNamesAt = {}, 0
function PlayerMod.NpcChoices()
    local t = os.clock()
    if (t - npcNamesAt) > 20 or #npcNamesCache == 0 then
        local seen, list = {}, {}
        local function add(n)
            n = tostring(n or "")
            if n ~= "" and not seen[n] then
                seen[n] = true
                list[#list + 1] = n
            end
        end
        local npcs = workspace:FindFirstChild("NPCs")
        if npcs then for _, m in ipairs(npcs:GetChildren()) do add(m.Name) end end
        for _, m in ipairs(workspace:GetChildren()) do
            if m:IsA("Model") and (m.Name:find("Quest", 1, true) or m.Name:find("Giver", 1, true) or m.Name:find("Dealer", 1, true)) then
                add(m.Name)
            end
        end
        QuestSys.LoadModules(false)
        -- GuideModule qua QuestSys de lay ten day du neu co.
        local gm = S.RS and S.RS:FindFirstChild("GuideModule")
        if gm then
            local ok, mod = pcall(require, gm)
            if ok and type(mod) == "table" and type(mod.Data) == "table" and type(mod.Data.NPCList) == "table" then
                for _, n in ipairs(mod.Data.NPCList) do
                    if type(n) == "table" and n.NPCName then add(n.NPCName) end
                end
            end
        end
        table.sort(list)
        npcNamesCache = list
        npcNamesAt = t
    end
    if #npcNamesCache == 0 then return { "(khong thay NPC)" } end
    return npcNamesCache
end

function PlayerMod.PlayerChoices()
    local list = {}
    if S.Players then
        for _, p in ipairs(S.Players:GetPlayers()) do
            if p ~= plr then list[#list + 1] = p.Name end
        end
    end
    table.sort(list)
    if #list == 0 then list[1] = "(khong co player khac)" end
    return list
end

function PlayerMod.PlayerPos(name)
    if not S.Players or not name then return nil end
    local ok, target = pcall(function() return S.Players:FindFirstChild(name) end)
    if ok and target and target ~= plr then
        local c = target.Character
        if c then
            local r = c:FindFirstChild("HumanoidRootPart") or Util.RootPart(c)
            return (r and r.Position) or Util.PosOf(c)
        end
    end
    return nil
end

function PlayerMod.SpecialChoices()
    local sea = QuestSys.SeaNum()
    local list = {}
    for _, s in ipairs(Data.SpecialSpots[sea] or {}) do list[#list + 1] = s.name end
    if #list == 0 then list[1] = "(trong)" end
    return list
end

function PlayerMod.SpecialSpot(name)
    local sea = QuestSys.SeaNum()
    for _, s in ipairs(Data.SpecialSpots[sea] or {}) do
        if s.name == name then return s end
    end
    return nil
end

function PlayerMod.ParseXYZ(str)
    local a, b, c = tostring(str or ""):match("(-?[%d%.]+)%s*[,;%s]%s*(-?[%d%.]+)%s*[,;%s]%s*(-?[%d%.]+)")
    local x, y, z = tonumber(a), tonumber(b), tonumber(c)
    if x and y and z then return Vector3.new(x, y, z) end
    return nil
end

-- ============================================================================
-- VISUAL & ESP (tu don dep, mot vong lap duy nhat cap nhat pool co san)
-- ============================================================================
Vis = (function()
    local V = {}
    local pool = {}
    local container = nil
    local lightSaved = false
    local fullBrightApplied = false
    local origLight = {}
    local moonSaved = false
    local origMoon = {}
    local origClock = 0

    function V.Container()
        if container and container.Parent then return container end
        container = nil
        local parent = nil
        pcall(function()
            if S.CoreGui then
                local f = Instance.new("Folder")
                f.Name = "TechESP_Host"
                f.Parent = S.CoreGui
                parent = f
            end
        end)
        if not parent then
            pcall(function()
                local pg = plr:FindFirstChild("PlayerGui")
                local f = Instance.new("Folder")
                f.Name = "TechESP_Host"
                f.Parent = pg
                parent = f
            end)
        end
        container = parent
        return container
    end

    local function MakeItem()
        local gui = Instance.new("BillboardGui")
        gui.Name = "TechESP"
        gui.AlwaysOnTop = true
        gui.Size = UDim2.new(0, 180, 0, 36)
        gui.StudsOffset = Vector3.new(0, 3.5, 0)
        gui.MaxDistance = 1500
        gui.Enabled = false

        local bg = Instance.new("Frame")
        bg.Name = "Bg"
        bg.Size = UDim2.new(1, 0, 1, 0)
        bg.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
        bg.BackgroundTransparency = 0.3
        bg.BorderSizePixel = 0
        bg.Parent = gui

        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextScaled = true
        label.Text = ""
        label.Parent = bg

        gui.Parent = V.Container()
        return { gui = gui, bg = bg, label = label }
    end

    local function AdorneePart(model)
        if not model then return nil end
        local ok, p = pcall(function()
            if model:IsA("BasePart") then return model end
            local h = model:FindFirstChild("HumanoidRootPart")
            if h then return h end
            local r = Util.RootPart(model)
            return r
        end)
        if ok then return p end
        return nil
    end

    function V.RefreshESP()
        if not (Config.MobESP or Config.PlayerESP or Config.ChestESP or Config.FruitESP) then
            for i = 1, #pool do
                pcall(function() pool[i].gui.Enabled = false pool[i].gui.Adornee = nil end)
            end
            return
        end
        local _, myRoot = Util.CharAlive()
        local myPos = myRoot and myRoot.Position or Vector3.new(0, 0, 0)
        local range = Config.ESPRange or 1500
        local targets = {}

        local function push(model, label, color, showHp, modelName)
            local part = AdorneePart(model)
            local p = part and part.Position or Util.PosOf(model)
            if not part or not p then return end
            local d = (p - myPos).Magnitude
            if d <= range then
                targets[#targets + 1] = { part = part, d = d, label = label, model = modelName or label, color = color, showHp = showHp, name = label }
            end
        end

        if Config.MobESP then
            local env = workspace:FindFirstChild("Enemies")
            if env then
                for _, m in ipairs(env:GetChildren()) do
                    if Util.Alive(m) then
                        local nm = Util.CleanMob(m.Name)
                        push(m, nm, Color3.fromRGB(110, 255, 140), true)
                    end
                end
            end
        end
        if Config.PlayerESP and S.Players then
            for _, p in ipairs(S.Players:GetPlayers()) do
                if p ~= plr and p.Character then
                    local c = p.Character
                    if Util.Alive(c) then
                        push(c, p.DisplayName or p.Name, Color3.fromRGB(255, 90, 90), false)
                    end
                end
            end
        end
        if Config.ChestESP and Farm and Farm.ListChests then
            local chests = Farm.ListChests(false)
            for _, c in ipairs(chests) do
                push(c, "Chest (" .. c.Name .. ")", Color3.fromRGB(255, 220, 70), false)
            end
        end
        if Config.FruitESP and Util.FindDroppedFruits then
            local fruits = Util.FindDroppedFruits()
            for _, f in ipairs(fruits) do
                local o = f.model or f.obj
                push(o, f.name or "Fruit", Color3.fromRGB(90, 235, 255), false)
            end
        end

        table.sort(targets, function(a, b) return a.d < b.d end)
        local used = 0
        local limit = math.min(#targets, 110)
        for i = 1, limit do
            local t = targets[i]
            local slot = pool[i]
            if not slot then
                slot = MakeItem()
                pool[i] = slot
            end
            pcall(function()
                local hpPart = ""
                if t.showHp then
                    local hp, mh = Util.HealthInfo(t.part.Parent)
                    if mh and mh > 0 then hpPart = " " .. math.floor(hp / mh * 100) .. "%" end
                end
                slot.label.Text = t.label .. hpPart .. "\n" .. math.floor(t.d) .. "m"
                slot.bg.BackgroundColor3 = t.color
                slot.label.TextColor3 = Color3.fromRGB(255, 255, 255)
                slot.gui.MaxDistance = range
                slot.gui.Adornee = t.part
                slot.gui.Enabled = true
            end)
            used = i
        end
        for i = used + 1, #pool do
            pcall(function() pool[i].gui.Enabled = false pool[i].gui.Adornee = nil end)
        end
    end

    function V.Cleanup()
        for i = 1, #pool do
            local slot = pool[i]
            if slot and slot.gui then
                pcall(function() slot.gui:Destroy() end)
            end
        end
        pool = {}
        if container then
            pcall(function() container:Destroy() end)
            container = nil
        end
        V.RestoreLighting()
        V.RestoreMoon()
    end

    local function SaveLightingOnce()
        if lightSaved then return end
        lightSaved = true
        pcall(function() origLight.Brightness = S.Lighting.Brightness end)
        pcall(function() origLight.ClockTime = S.Lighting.ClockTime end)
        pcall(function() origLight.FogEnd = S.Lighting.FogEnd end)
        pcall(function() origLight.GlobalShadows = S.Lighting.GlobalShadows end)
        pcall(function() origLight.Decoration = workspace.Terrain.Decoration end)
        pcall(function()
            local s = settings()
            origLight.QualityLevel = s.Rendering.QualityLevel
        end)
    end

    function V.ApplyLighting()
        local need = Config.FullBright or Config.LowCpu
        if not need then
            V.RestoreLighting()
            return
        end
        SaveLightingOnce()
        if not S.Lighting then return end
        if not Config.FullBright and fullBrightApplied then
            -- FullBright vua tat nhung LowCpu con bat: tra lai mau sang goc cua FullBright thay vi giu lai.
            pcall(function() S.Lighting.Brightness = origLight.Brightness end)
            pcall(function() S.Lighting.ClockTime = origLight.ClockTime end)
            pcall(function() S.Lighting.FogEnd = origLight.FogEnd end)
            pcall(function() S.Lighting.GlobalShadows = origLight.GlobalShadows end)
            fullBrightApplied = false
        end
        if Config.FullBright then
            fullBrightApplied = true
            pcall(function() S.Lighting.Brightness = 3 end)
            pcall(function() S.Lighting.ClockTime = 14 end)
            pcall(function() S.Lighting.FogEnd = 1000000 end)
            pcall(function() S.Lighting.GlobalShadows = false end)
        end
        if Config.LowCpu then
            pcall(function() S.Lighting.GlobalShadows = false end)
            pcall(function() workspace.Terrain.Decoration = false end)
            pcall(function()
                local s = settings()
                s.Rendering.QualityLevel = Enum.QualityLevel.Level01
            end)
        end
    end

    function V.RestoreLighting()
        if not lightSaved then return end
        if S.Lighting then
            if origLight.Brightness then pcall(function() S.Lighting.Brightness = origLight.Brightness end) end
            if origLight.ClockTime then pcall(function() S.Lighting.ClockTime = origLight.ClockTime end) end
            if origLight.FogEnd then pcall(function() S.Lighting.FogEnd = origLight.FogEnd end) end
            if origLight.GlobalShadows ~= nil then pcall(function() S.Lighting.GlobalShadows = origLight.GlobalShadows end) end
        end
        if origLight.Decoration ~= nil then pcall(function() workspace.Terrain.Decoration = origLight.Decoration end) end
        if origLight.QualityLevel then
            pcall(function()
                local s = settings()
                s.Rendering.QualityLevel = origLight.QualityLevel
            end)
        end
        lightSaved = false
        fullBrightApplied = false
        origLight = {}
    end

    function V.SaveMoonOnce()
        if moonSaved then return end
        moonSaved = true
        origMoon.skies = {}
        pcall(function() origClock = S.Lighting.ClockTime end)
        pcall(function() origMoon.brightness = S.Lighting.Brightness end)
        if not S.Lighting then return end
        for _, nm in ipairs({ "FantasySky", "Sky" }) do
            local sk = S.Lighting:FindFirstChild(nm)
            if sk then
                local ok, tex = pcall(function() return sk.MoonTextureId end)
                if ok then origMoon.skies[sk] = tex end
            end
        end
    end

    function V.ApplyMoonTex(raw)
        local id = tostring(raw or Config.MoonTex or ""):gsub("%s+", "")
        if id == "" then
            SetStatus("Nhap ID texture mat trang vao o textbox truoc (vd: 123456789).", true)
            return false
        end
        if not id:find("^rbxassetid://") then
            id = id:gsub("rbxasset://", "")
            if not id:find("^rbxasset://") then id = "rbxassetid://" .. id:gsub("%D", "") end
        end
        if id == "rbxassetid://" then
            SetStatus("ID texture khong hop le (can chu so).", true)
            return false
        end
        V.SaveMoonOnce()
        local applied = 0
        if S.Lighting then
            -- Day du 3 Sea: Sea1/2 FantasySky, Sea3 Sky (chi set cai nao ton tai trong Lighting).
            for _, nm in ipairs({ "FantasySky", "Sky" }) do
                local sk = S.Lighting:FindFirstChild(nm)
                if sk then
                    local ok = pcall(function() sk.MoonTextureId = id end)
                    if ok then applied = applied + 1 end
                end
            end
            pcall(function() S.Lighting.ClockTime = 0 end)
        end
        AddLog("Da set MoonTextureId (" .. id .. ") cho " .. applied .. " Sky object.")
        SetStatus("Moon Texture da ap dung (" .. applied .. " sky). Bam Restore de tra lai.")
        return applied > 0
    end

    function V.FullMoonNight()
        V.SaveMoonOnce()
        pcall(function() S.Lighting.ClockTime = 0 end)
        pcall(function() S.Lighting.Brightness = 3 end)
        SetStatus("Da chinh sang ban dem (ClockTime = 0). Bam Restore Moon de tra lai.")
    end

    function V.RestoreMoon()
        if not moonSaved then return end
        if origMoon.skies then
            for sk, tex in pairs(origMoon.skies) do
                pcall(function() sk.MoonTextureId = tex end)
            end
        end
        if origClock then pcall(function() S.Lighting.ClockTime = origClock end) end
        if origMoon.brightness then pcall(function() S.Lighting.Brightness = origMoon.brightness end) end
        moonSaved = false
        origMoon = {}
        SetStatus("Da khoi phuc Sky / ClockTime goc.")
    end

    local lastFruitNotify = {}
    function V.FruitNotifyTick()
        if not Config.FruitNotify then return end
        if not Util.FindDroppedFruits then return end
        local list = Util.FindDroppedFruits()
        local rareHit = nil
        for _, f in ipairs(list) do
            local nm = tostring(f.name or "")
            local isRare = false
            for _, r in ipairs(Items.RareFruits) do
                if nm == r or nm:find(r, 1, true) then isRare = true break end
            end
            if isRare and f.model and not lastFruitNotify[f.model] then
                lastFruitNotify[f.model] = true
                rareHit = nm
            end
        end
        if rareHit then
            AddLog("FRUIT HIEM XUAT HIEN: " .. rareHit)
            SetStatus("★ FRUIT HIEM: " .. rareHit .. " dang roi tren map! (bat FruitESP de thay vi tri)")
        end
    end

    return V
end)()

-- ===== FILE: 08_ui.lua =====
-- ============================================================================
-- UI ENGINE (100% Instance, khong loadstring UI ngoai)
-- RightShift an/hien + nut tron mo nhanh (ho tro mobile), keo tha cua so, Search,
-- 9 tab, Stop All luon thay o thanh tieu de, Log & Status truc quan.
-- ============================================================================

local UITheme = {
    Bg = Color3.fromRGB(11, 19, 34),
    Panel = Color3.fromRGB(16, 27, 47),
    Panel2 = Color3.fromRGB(23, 39, 65),
    Stroke = Color3.fromRGB(38, 86, 136),
    Text = Color3.fromRGB(234, 247, 255),
    Sub = Color3.fromRGB(126, 186, 226),
    Accent = Color3.fromRGB(14, 162, 232),
    Cyan = Color3.fromRGB(0, 229, 255),
    Blue = Color3.fromRGB(45, 118, 255),
    TabIdle = Color3.fromRGB(19, 33, 56),
    TabHover = Color3.fromRGB(28, 56, 94),
    HoverPanel = Color3.fromRGB(31, 54, 90),
    PillOff = Color3.fromRGB(33, 50, 78),
    Green = Color3.fromRGB(34, 198, 148),
    Red = Color3.fromRGB(226, 74, 94),
    DarkRed = Color3.fromRGB(162, 38, 62),
    Orange = Color3.fromRGB(240, 152, 46),
}

UI = {
    TabNames = {
        "Auto Farm", "Boss & Mastery", "Fruits & Items",
        "Stats & Race", "Raid & Sea", "Player & Move",
        "ESP & Visual", "Shop & Misc", "Cài đặt & Log",
    },
    Pages = {},
    TabBtns = {},
    AllCtrls = {},
    CtrlByFrame = setmetatable({}, { __mode = "k" }),
    ActiveTab = "Auto Farm",
    SearchText = "",
    Minimized = false,
    SavedSpotNames = {},
}

local function UIMake(className, props, parent)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then
                local ok, err = pcall(function() inst[k] = v end)
                if not ok then
                    -- Chi ghi nhan loi nghiem trong neu khong phai thuoc tinh theme phu.
                    local _ = err
                end
            end
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function UIConn(signal, fn)
    if not signal then return nil end
    local ok, conn = pcall(function() return signal:Connect(fn) end)
    if ok and conn then return TrackConn(conn) end
    return SafeBind(signal, fn)
end

local function UIFindOrAddCorner(parent, radius)
    local c = UIMake("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
    return c
end

local function UIAddStroke(parent)
    return UIMake("UIStroke", { Color = UITheme.Stroke, Thickness = 1, Transparency = 0.25 }, parent)
end

-- Tween an toan: chi cho cac thuoc tinh GuiObject pho bien (khong tween Visible/Size khung chinh).
function UI.Tween(obj, dur, props)
    if not obj or type(props) ~= "table" then return end
    local okProps = {
        BackgroundColor3 = true, TextColor3 = true, BackgroundTransparency = true,
        TextTransparency = true, Position = true, Rotation = true,
    }
    local goals = {}
    local cnt = 0
    for k, v in pairs(props) do
        if okProps[k] then goals[k] = v; cnt = cnt + 1 end
    end
    if cnt == 0 then return end
    local ts = S.Tween
    if ts and TweenInfo and TweenInfo.new then
        local ok = pcall(function()
            local tw = ts:Create(obj, TweenInfo.new(dur or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goals)
            if tw then tw:Play() end
        end)
        if ok then return end
    end
    for k, v in pairs(goals) do obj[k] = v end
end

-- Gradient tuy chon (chi tao khi moi truong co ColorSequence; mock bo qua, 0 pcall error).
function UI.Gradient(parent, c1, c2, rotation)
    if not parent then return nil end
    if not ColorSequence or not ColorSequence.new then return nil end
    local ok, grad = pcall(function()
        local g = Instance.new("UIGradient")
        g.Color = ColorSequence.new(c1, c2)
        g.Rotation = rotation or 90
        g.Parent = parent
        return g
    end)
    if ok then return grad end
    return nil
end

function UI.FullCircle(parent)
    return UIMake("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
end

-- Style tab dong bo cho ca luc chuyen tab, search va hover.
function UI.TabStyle(name)
    local b = UI.TabBtns and UI.TabBtns[name]
    if not b then return end
    local searching = (UI.Pages and UI.Pages["__Search"] and UI.Pages["__Search"].Visible) and true or false
    local act = (not searching) and (name == UI.ActiveTab)
    b.BackgroundColor3 = act and UITheme.Accent or UITheme.TabIdle
    b.TextColor3 = act and Color3.fromRGB(255, 255, 255) or UITheme.Sub
    local bar = b:FindFirstChild("TabGlowBar")
    if bar then bar.Visible = act end
end

function UI.RefreshTabStyles()
    if not UI.TabBtns then return end
    for name in pairs(UI.TabBtns) do UI.TabStyle(name) end
end

-- Hover dung UIConn: trong mock MouseEnter/MouseLeave = nil nen UIConn bo qua ngay (0 pcall loi).
function UI.BindHover(b, onIn, onOut)
    if not b then return end
    UIConn(b.MouseEnter, onIn)
    UIConn(b.MouseLeave, onOut)
end

local function UIRegisterTabButton(name, btn)
    UI.TabBtns[name] = btn
    UIConn(btn.MouseButton1Click, function()
        UI.SetTab(name)
        UI.SearchBox.Text = ""
        UI.SearchText = ""
        UI.ClearSearch()
    end)
end

local function UIRelayout(page)
    if not page then return end
    local list = {}
    for _, ch in ipairs(page:GetChildren()) do
        if UI.CtrlByFrame[ch] then list[#list + 1] = ch end
    end
    table.sort(list, function(a, b)
        return UI.CtrlByFrame[a].order < UI.CtrlByFrame[b].order
    end)
    local y = 8
    for _, h in ipairs(list) do
        local c = UI.CtrlByFrame[h]
        if h.Visible then
            h.Position = UDim2.new(0, 0, 0, y)
            y = y + h.Size.Y.Offset + 7
            local _ = c
        end
    end
    pcall(function() page.CanvasSize = UDim2.new(0, 0, 0, y + 12) end)
end

function UI.RelayoutTab(tabName)
    UIRelayout(UI.Pages[tabName])
end

function UI.RelayoutAll()
    for _, name in ipairs(UI.TabNames) do UIRelayout(UI.Pages[name]) end
    if UI.Pages["__Search"] then UIRelayout(UI.Pages["__Search"]) end
end

function UI.ClearSearch()
    for _, c in ipairs(UI.AllCtrls) do
        if c.holder.Parent ~= c.page then c.holder.Parent = c.page end
        c.holder.Visible = true
    end
    for name, p in pairs(UI.Pages) do
        if p then p.Visible = (name == UI.ActiveTab) end
    end
    UI.RefreshTabStyles()
    UI.RelayoutAll()
end

function UI.DoSearch(text)
    UI.SearchText = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if UI.SearchText == "" then
        UI.ClearSearch()
        return
    end
    UI.SearchTextLower = UI.SearchText
    local sp = UI.Pages["__Search"]
    for _, p in pairs(UI.Pages) do if p then p.Visible = false end end
    if sp then
        sp.Visible = true
        for _, ch in ipairs(sp:GetChildren()) do
            local c = UI.CtrlByFrame[ch]
            if c then ch.Visible = false end
        end
    end
    UI.RefreshTabStyles()
    for _, c in ipairs(UI.AllCtrls) do
        local match = c.searchText:find(UI.SearchText, 1, true) ~= nil
        if match and sp then
            c.holder.Parent = sp
            c.holder.Visible = true
        else
            c.holder.Visible = false
            c.holder.Parent = c.page
        end
    end
    UIRelayout(sp)
end

function UI.SetTab(tabName)
    UI.ActiveTab = tabName
    UI.SearchText = ""
    if UI.SearchBox then pcall(function() UI.SearchBox.Text = "" end) end
    UI.ClearSearch()
end

function UI.ToggleVisible()
    if not UI.Root then return end
    UI.Root.Visible = not UI.Root.Visible
    if UI.Root.Visible then
        UI.Minimized = false
        UI.Root.Size = UI.FullSize or UI.Root.Size
        if UI.Body then UI.Body.Visible = true end
        if UI.StatusBar then UI.StatusBar.Visible = true end
        if UI.InfoBar then UI.InfoBar.Visible = true end
        if UI.PlayOpenFx then UI.PlayOpenFx() end
    end
end

function UI.GetRoot() return UI.Root end

local function UIHolder(tabName, title, height, desc)
    local page = UI.Pages[tabName]
    if not page then error("Tab khong ton tai: " .. tostring(tabName)) end
    local hasDesc = (desc and desc ~= "") and true or false
    local descH = hasDesc and 28 or 0
    local holder = UIMake("Frame", {
        Name = "Ctrl",
        Size = UDim2.new(1, -14, 0, height + descH),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, page)
    local ctrlObj = {
        tab = tabName, title = title or "", searchText = ((title or "") .. " " .. (desc or "") .. " " .. tabName):lower(),
        holder = holder, page = page, order = #UI.AllCtrls + 1, baseH = height + descH,
    }
    UI.AllCtrls[#UI.AllCtrls + 1] = ctrlObj
    UI.CtrlByFrame[holder] = ctrlObj

    if hasDesc then
        UIMake("TextLabel", {
            Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 2, 0, 0),
            BackgroundTransparency = 1, Text = desc, TextSize = 11,
            TextColor3 = UITheme.Sub, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Font = Enum.Font.SourceSans,
        }, holder)
    end
    local inner = UIMake("Frame", {
        Size = UDim2.new(1, 0, 0, height), Position = UDim2.new(0, 0, 0, descH),
        BackgroundTransparency = 1, BorderSizePixel = 0,
    }, holder)
    return holder, inner, ctrlObj, descH
end

local function UIRefPush(key, fn)
    if not key then return end
    HUB.UIRefs[key] = HUB.UIRefs[key] or {}
    HUB.UIRefs[key][#HUB.UIRefs[key] + 1] = fn
end

-- Toggle spec: { tab, title, key OR get/set, desc, height? }
function UI.AddToggle(spec)
    local h, inner, ctrlObj = UIHolder(spec.tab, spec.title, 34, spec.desc)
    ctrlObj.key = spec.key
    ctrlObj.kind = "toggle"
    local val = false
    if spec.get then
        local okG, gv = pcall(spec.get)
        val = (okG and gv) and true or false
    else
        val = spec.key and (Config[spec.key] and true or false) or false
    end
    local btn = UIMake("TextButton", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = UITheme.Panel2,
        Text = "", AutoButtonColor = false, BorderSizePixel = 0,
    }, inner)
    UIFindOrAddCorner(btn, 8)
    local tgStroke = UIAddStroke(btn)
    tgStroke.Transparency = 0.5
    UIMake("TextLabel", {
        Size = UDim2.new(1, -104, 1, 0), Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1, Text = spec.title, TextColor3 = UITheme.Text,
        Font = Enum.Font.SourceSansSemibold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
    }, btn)
    local pill = UIMake("TextLabel", {
        Size = UDim2.new(0, 76, 0, 24), Position = UDim2.new(1, -86, 0.5, -12),
        Text = val and "BẬT" or "TẮT", TextSize = 13, Font = Enum.Font.SourceSansBold,
        TextColor3 = Color3.fromRGB(255, 255, 255), BackgroundColor3 = val and UITheme.Green or UITheme.PillOff,
        BorderSizePixel = 0,
    }, btn)
    UIFindOrAddCorner(pill, 12)

    local function render(v)
        v = v and true or false
        pcall(function()
            pill.Text = v and "BẬT" or "TẮT"
            pill.BackgroundColor3 = v and UITheme.Green or UITheme.PillOff
        end)
    end
    local function current()
        if spec.get then
            local okG, gv = pcall(spec.get)
            return okG and gv or false
        end
        return Config[spec.key]
    end
    UIRefPush(spec.key, render)
    UI.BindHover(btn, function()
        UI.Tween(btn, 0.14, { BackgroundColor3 = UITheme.HoverPanel })
        tgStroke.Color = UITheme.Cyan
        tgStroke.Transparency = 0.2
    end, function()
        UI.Tween(btn, 0.18, { BackgroundColor3 = UITheme.Panel2 })
        tgStroke.Color = UITheme.Stroke
        tgStroke.Transparency = 0.5
    end)
    UIConn(btn.MouseButton1Click, function()
        local nv = not (current() and true or false)
        if spec.set then
            local ok = pcall(spec.set, nv)
            if not ok then nv = false end
            render(nv)
        else
            API.Set(spec.key, nv)
            render(Config[spec.key])
        end
    end)
    render(val)
    ctrlObj.button = btn
    return { holder = h, button = btn, key = spec.key, title = spec.title }
end

-- Slider spec: { tab, title, key, min, max, step?, unit?, desc? }
function UI.AddSlider(spec)
    local h, inner, ctrlObj = UIHolder(spec.tab, spec.title, 52, spec.desc)
    local mn = (Bounds[spec.key] and Bounds[spec.key][1]) or spec.min or 0
    local mx = (Bounds[spec.key] and Bounds[spec.key][2]) or spec.max or 100
    local decimals = spec.decimals or ((mx - mn) <= 5 and 2 or 0)
    local mult = 10 ^ decimals
    local step = spec.step or ((mx - mn) <= 5 and math.max(0.01, (mx - mn) / 20) or math.max(1, math.floor((mx - mn) / 40)))
    local function clampNum(v)
        v = tonumber(v) or tonumber(Config[spec.key]) or mn
        if v < mn then v = mn end
        if v > mx then v = mx end
        v = math.floor(v * mult + 0.5) / mult
        return v
    end
    UIMake("TextLabel", {
        Size = UDim2.new(1, -120, 0, 22), Position = UDim2.new(0, 4, 0, 0),
        BackgroundTransparency = 1, Text = spec.title, TextColor3 = UITheme.Text,
        TextSize = 14, Font = Enum.Font.SourceSansSemibold, TextXAlignment = Enum.TextXAlignment.Left,
    }, inner)
    local valLbl = UIMake("TextLabel", {
        Size = UDim2.new(0, 110, 0, 22), Position = UDim2.new(1, -114, 0, 0),
        BackgroundTransparency = 1, Text = tostring(Config[spec.key]), TextColor3 = UITheme.Cyan,
        TextSize = 14, Font = Enum.Font.SourceSansBold, TextXAlignment = Enum.TextXAlignment.Right,
    }, inner)

    local minus = UIMake("TextButton", {
        Size = UDim2.new(0, 30, 0, 24), Position = UDim2.new(0, 0, 0, 24),
        Text = "-", TextSize = 16, Font = Enum.Font.SourceSansBold,
        BackgroundColor3 = UITheme.Panel2, TextColor3 = UITheme.Text, BorderSizePixel = 0,
    }, inner)
    UIFindOrAddCorner(minus, 6)
    local plus = UIMake("TextButton", {
        Size = UDim2.new(0, 30, 0, 24), Position = UDim2.new(1, -30, 0, 24),
        Text = "+", TextSize = 16, Font = Enum.Font.SourceSansBold,
        BackgroundColor3 = UITheme.Panel2, TextColor3 = UITheme.Text, BorderSizePixel = 0,
    }, inner)
    UIFindOrAddCorner(plus, 6)
    UI.BindHover(minus, function() UI.Tween(minus, 0.12, { BackgroundColor3 = UITheme.HoverPanel }) end,
        function() UI.Tween(minus, 0.15, { BackgroundColor3 = UITheme.Panel2 }) end)
    UI.BindHover(plus, function() UI.Tween(plus, 0.12, { BackgroundColor3 = UITheme.HoverPanel }) end,
        function() UI.Tween(plus, 0.15, { BackgroundColor3 = UITheme.Panel2 }) end)

    local track = UIMake("TextButton", {
        Size = UDim2.new(1, -72, 0, 24), Position = UDim2.new(0, 36, 0, 24),
        BackgroundColor3 = UITheme.Panel, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
    }, inner)
    UIFindOrAddCorner(track, 6)
    local trackBg = UIMake("Frame", {
        Size = UDim2.new(1, -12, 0, 8), Position = UDim2.new(0, 6, 0.5, -4),
        BackgroundColor3 = Color3.fromRGB(13, 25, 44), BorderSizePixel = 0,
    }, track)
    UIFindOrAddCorner(trackBg, 4)
    local fill = UIMake("Frame", {
        Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = UITheme.Cyan, BorderSizePixel = 0,
    }, trackBg)
    UIFindOrAddCorner(fill, 4)
    local knob = UIMake("Frame", {
        Size = UDim2.new(0, 12, 0, 12), Position = UDim2.new(1, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(236, 252, 255),
        BorderSizePixel = 0, ZIndex = 2,
    }, fill)
    UIFindOrAddCorner(knob, 6)

    local function render(v)
        v = clampNum(v)
        local ratio = (mx > mn) and ((v - mn) / (mx - mn)) or 0
        if ratio < 0 then ratio = 0 elseif ratio > 1 then ratio = 1 end
        pcall(function()
            valLbl.Text = tostring(v) .. (spec.unit or "")
            fill.Size = UDim2.new(ratio, 0, 1, 0)
        end)
    end

    local dragging = false
    local function valueFromX(inputX)
        local ok, rx = pcall(function() return track.AbsolutePosition.X end)
        local okW, rw = pcall(function() return track.AbsoluteSize.X end)
        if not ok or not okW or (rw or 0) <= 1 then return Config[spec.key] end
        local r = (inputX - rx) / rw
        if r < 0 then r = 0 elseif r > 1 then r = 1 end
        local raw = mn + r * (mx - mn)
        local snapped = raw
        if step > 0 then snapped = math.floor(raw / step + 0.5) * step end
        return clampNum(snapped)
    end

    local function applyVal(v)
        v = clampNum(v)
        API.Set(spec.key, v)
        render(Config[spec.key])
    end

    UIConn(track.InputBegan, function(input)
        local t = tostring(input.UserInputType)
        if t:find("MouseButton1") or t:find("Touch") then
            dragging = true
            local ok, px = pcall(function() return input.Position.X end)
            if ok and px then applyVal(valueFromX(px)) end
        end
    end)
    if S.UIS and S.UIS.InputChanged then
        UIConn(S.UIS.InputChanged, function(input)
            if not dragging then return end
            local t = tostring(input.UserInputType)
            if t:find("MouseMovement") or t:find("Touch") then
                local ok, px = pcall(function() return input.Position.X end)
                if ok and px then render(valueFromX(px)) end
            end
        end)
    end
    if S.UIS and S.UIS.InputEnded then
        UIConn(S.UIS.InputEnded, function(input)
            local t = tostring(input.UserInputType)
            if dragging and (t:find("MouseButton1") or t:find("Touch")) then
                dragging = false
                local ok, px = pcall(function() return input.Position.X end)
                if ok and px then applyVal(valueFromX(px)) else render(Config[spec.key]) end
            end
        end)
    end

    UIConn(minus.MouseButton1Click, function() applyVal(Config[spec.key] - step) end)
    UIConn(plus.MouseButton1Click, function() applyVal(Config[spec.key] + step) end)
    UIRefPush(spec.key, render)
    render(Config[spec.key])
    ctrlObj.key = spec.key
    ctrlObj.kind = "slider"
    ctrlObj.minus, ctrlObj.plus, ctrlObj.track = minus, plus, track
    return { holder = h, key = spec.key, title = spec.title, minus = minus, plus = plus, track = track }
end

-- Dropdown spec: { tab, title, key OR get/set, items (table or function), desc?, maxShow? }
function UI.AddDropdown(spec)
    local baseH = 34
    local h, inner, ctrlObj, descH = UIHolder(spec.tab, spec.title, baseH, spec.desc)
    ctrlObj.key = spec.key
    ctrlObj.kind = "dropdown"

    local box = UIMake("Frame", {
        Size = UDim2.new(1, 0, 0, baseH), BackgroundTransparency = 1,
    }, inner)
    box.Position = UDim2.new(0, 0, 0, 0)

    local mainBtn = UIMake("TextButton", {
        Size = UDim2.new(1, (spec.noRefresh ~= true) and -38 or 0, 0, baseH), BackgroundColor3 = UITheme.Panel2,
        Text = "", AutoButtonColor = false, BorderSizePixel = 0,
    }, box)
    UIFindOrAddCorner(mainBtn, 8)
    local ddStroke = UIAddStroke(mainBtn)
    ddStroke.Transparency = 0.5
    UI.BindHover(mainBtn, function()
        UI.Tween(mainBtn, 0.14, { BackgroundColor3 = UITheme.HoverPanel })
        ddStroke.Color = UITheme.Cyan
        ddStroke.Transparency = 0.25
    end, function()
        UI.Tween(mainBtn, 0.16, { BackgroundColor3 = UITheme.Panel2 })
        ddStroke.Color = UITheme.Stroke
        ddStroke.Transparency = 0.5
    end)

    local headLbl = UIMake("TextLabel", {
        Size = UDim2.new(1, -28, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Text = spec.title .. ": ...", TextColor3 = UITheme.Text,
        TextSize = 13, Font = Enum.Font.SourceSansSemibold, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, mainBtn)
    UIMake("TextLabel", {
        Size = UDim2.new(0, 22, 1, 0), Position = UDim2.new(1, -24, 0, 0),
        BackgroundTransparency = 1, Text = "▾", TextColor3 = UITheme.Cyan,
        TextSize = 16, Font = Enum.Font.SourceSansBold,
    }, mainBtn)

    local refBtn = nil
    local function getVal()
        if spec.get then
            local okG, gv = pcall(spec.get)
            return okG and gv or nil
        end
        return Config[spec.key]
    end
    local function setVal(v)
        if spec.set then
            local okS = pcall(spec.set, v)
            if not okS then return end
        elseif spec.key then
            API.Set(spec.key, v)
        end
        headLbl.Text = spec.title .. ": " .. tostring(getVal())
    end

    local listFrame = UIMake("ScrollingFrame", {
        Size = UDim2.new(1, -4, 0, 0), Position = UDim2.new(0, 2, 0, baseH + 4),
        BackgroundColor3 = UITheme.Panel, BorderSizePixel = 0,
        ScrollBarThickness = 5, CanvasSize = UDim2.new(0, 0, 0, 0),
        Visible = false, ZIndex = 5,
    }, inner)
    UIFindOrAddCorner(listFrame, 6)
    UIAddStroke(listFrame)

    local function getItems(forceRefresh)
        local raw = spec.items
        if type(spec.items) == "function" then
            local okI, res = pcall(spec.items, forceRefresh)
            if okI then raw = res else raw = nil end
        end
        if type(raw) ~= "table" then return {} end
        local copy = {}
        for i = 1, #raw do copy[i] = raw[i] end
        -- Dam bao gia tri hien tai luon nam trong danh sach.
        local cur = getVal()
        local found = false
        for _, v in ipairs(copy) do if v == cur then found = true break end end
        if not found and cur ~= nil and cur ~= "" then table.insert(copy, 1, cur) end
        if #copy == 0 then copy[1] = "(trong)" end
        return copy
    end

    local openState = false
    local function closeList()
        openState = false
        listFrame.Visible = false
        h.Size = UDim2.new(1, -14, 0, ctrlObj.baseH)
        if h.Parent then UIRelayout(h.Parent) end
    end

    local function openList(forceRefresh)
        local items = getItems(forceRefresh)
        headLbl.Text = spec.title .. ": " .. tostring(getVal())
        local maxShow = spec.maxShow or 5
        local shown = math.min(#items, maxShow)
        for _, ch in ipairs(listFrame:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
        local py = 4
        for _, v in ipairs(items) do
            local itemBtn = UIMake("TextButton", {
                Size = UDim2.new(1, -10, 0, 28), Position = UDim2.new(0, 4, 0, py),
                BackgroundColor3 = (v == getVal()) and UITheme.Accent or UITheme.Panel2,
                Text = tostring(v), TextColor3 = UITheme.Text, TextSize = 13,
                Font = Enum.Font.SourceSansSemibold, BorderSizePixel = 0, ZIndex = 6,
            }, listFrame)
            UIFindOrAddCorner(itemBtn, 5)
            UIConn(itemBtn.MouseButton1Click, function()
                setVal(v)
                closeList()
            end)
            py = py + 31
        end
        pcall(function() listFrame.CanvasSize = UDim2.new(0, 0, 0, py + 2) end)
        local listH = shown * 31 + 6
        listFrame.Size = UDim2.new(1, -4, 0, listH)
        listFrame.Visible = true
        h.Size = UDim2.new(1, -14, 0, ctrlObj.baseH + listH + 8)
        if h.Parent then UIRelayout(h.Parent) end
    end

    UIConn(mainBtn.MouseButton1Click, function()
        openState = not listFrame.Visible
        if openState then openList() else closeList() end
    end)
    if spec.noRefresh ~= true then
        refBtn = UIMake("TextButton", {
            Size = UDim2.new(0, 32, 0, baseH), Position = UDim2.new(1, -34, 0, 0),
            BackgroundColor3 = UITheme.Panel, Text = "↻", TextColor3 = UITheme.Cyan,
            TextSize = 16, Font = Enum.Font.SourceSansBold, BorderSizePixel = 0,
        }, box)
        UIFindOrAddCorner(refBtn, 5)
        UI.BindHover(refBtn, function() UI.Tween(refBtn, 0.12, { BackgroundColor3 = UITheme.HoverPanel }) end,
            function() UI.Tween(refBtn, 0.15, { BackgroundColor3 = UITheme.Panel }) end)
        mainBtn.Size = UDim2.new(1, -38, 0, baseH)
        UIConn(refBtn.MouseButton1Click, function()
            task.spawn(function()
                openList(true)
            end)
        end)
    end

    local function render(v)
        headLbl.Text = spec.title .. ": " .. tostring(v)
    end
    UIRefPush(spec.key, render)
    render(getVal())
    if spec.key then
        HUB.OnChange(spec.key, function()
            -- Dong lai neu dang mo de khong giu vi tri sai.
            closeList()
            pcall(function() headLbl.Text = spec.title .. ": " .. tostring(getVal()) end)
        end)
    end
    ctrlObj.button, ctrlObj.list, ctrlObj.refreshBtn = mainBtn, listFrame, refBtn
    return { holder = h, button = mainBtn, refreshButton = refBtn, itemsFrame = listFrame, key = spec.key, title = spec.title }
end

-- Button spec: { tab, title, desc?, color?, confirm?, fn }
function UI.AddButton(spec)
    local h, inner, ctrlObj = UIHolder(spec.tab, spec.title, 32, spec.desc)
    ctrlObj.kind = "button"
    local col = spec.color or UITheme.Panel2
    local btn = UIMake("TextButton", {
        Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = col,
        Text = spec.title, TextColor3 = UITheme.Text, TextSize = 13,
        Font = Enum.Font.SourceSansBold, BorderSizePixel = 0, AutoButtonColor = false,
    }, inner)
    UIFindOrAddCorner(btn, 8)
    local btnStroke = UIAddStroke(btn)
    btnStroke.Transparency = 0.5
    local armed = false
    UI.BindHover(btn, function()
        btnStroke.Color = UITheme.Cyan
        btnStroke.Transparency = 0.15
        if not armed then UI.Tween(btn, 0.12, { BackgroundColor3 = col }) end
    end, function()
        btnStroke.Color = UITheme.Stroke
        btnStroke.Transparency = 0.5
        if not armed then UI.Tween(btn, 0.15, { BackgroundColor3 = col }) end
    end)
    UIConn(btn.MouseButton1Click, function()
        if spec.confirm and not armed then
            armed = true
            btn.Text = "⚠ Bấm LẦN NỮA để xác nhận: " .. spec.title
            btn.BackgroundColor3 = UITheme.Red
            task.delay(4, function()
                armed = false
                pcall(function()
                    btn.Text = spec.title
                    btn.BackgroundColor3 = col
                end)
            end)
            return
        end
        armed = false
        btn.Text = spec.title
        btn.BackgroundColor3 = col
        local ok, err = pcall(spec.fn)
        if not ok then
            AddLog("Nut '" .. spec.title .. "' loi: " .. tostring(err), true)
            SetStatus(spec.title .. " loi (xem Cai dat & Log)", true)
        end
    end)
    ctrlObj.button = btn
    return { holder = h, button = btn, title = spec.title }
end

-- Input spec: { tab, title, key OR onSubmit, placeholder?, desc?, buttonText?, onButton? }
function UI.AddInput(spec)
    local h, inner, ctrlObj = UIHolder(spec.tab, spec.title, spec.buttonText and 64 or 58, spec.desc)
    ctrlObj.kind = "input"
    ctrlObj.key = spec.key
    UIMake("TextLabel", {
        Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 4, 0, 0),
        BackgroundTransparency = 1, Text = spec.title, TextColor3 = UITheme.Text,
        TextSize = 14, Font = Enum.Font.SourceSansSemibold, TextXAlignment = Enum.TextXAlignment.Left,
    }, inner)
    local hasBtn = spec.buttonText ~= nil
    local tb = UIMake("TextBox", {
        Size = hasBtn and UDim2.new(1, -102, 0, 28) or UDim2.new(1, 0, 0, 28),
        Position = UDim2.new(0, 0, 0, 26),
        BackgroundColor3 = UITheme.Panel2, TextColor3 = UITheme.Text,
        PlaceholderColor3 = UITheme.Sub, PlaceholderText = spec.placeholder or "",
        Text = tostring((spec.key and Config[spec.key]) or spec.default or ""),
        Font = Enum.Font.SourceSans, TextSize = 13, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0,
    }, inner)
    UIFindOrAddCorner(tb, 7)
    local tbStroke = UIAddStroke(tb)
    UIConn(tb.Focused, function()
        tbStroke.Color = UITheme.Cyan
        tbStroke.Transparency = 0.05
    end)
    pcall(function()
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 8)
        pad.Parent = tb
    end)
    local function submit(txt)
        if spec.key then API.Set(spec.key, tostring(txt)) end
        if spec.onSubmit then
            local ok, err = pcall(spec.onSubmit, txt)
            if not ok then AddLog("Input '" .. spec.title .. "' loi: " .. tostring(err), true) end
        end
    end
    UIConn(tb.FocusLost, function()
        tbStroke.Color = UITheme.Stroke
        tbStroke.Transparency = 0.25
        submit(tb.Text)
    end)
    if spec.key then
        UIRefPush(spec.key, function(v) pcall(function() tb.Text = tostring(v) end) end)
    end
    local b = nil
    if hasBtn then
        b = UIMake("TextButton", {
            Size = UDim2.new(0, 96, 0, 28), Position = UDim2.new(1, -96, 0, 26),
            BackgroundColor3 = UITheme.Accent, Text = spec.title and spec.buttonText or spec.buttonText,
            TextColor3 = Color3.fromRGB(255, 255, 255), TextSize = 12,
            Font = Enum.Font.SourceSansBold, BorderSizePixel = 0,
        }, inner)
        local _ = h
        UIFindOrAddCorner(b, 7)
        UI.BindHover(b, function() UI.Tween(b, 0.12, { BackgroundColor3 = Color3.fromRGB(34, 184, 250) }) end,
            function() UI.Tween(b, 0.15, { BackgroundColor3 = UITheme.Accent }) end)
        UIConn(b.MouseButton1Click, function()
            submit(tb.Text)
            if spec.onButton then
                local ok, err = pcall(spec.onButton, tb.Text)
                if not ok then AddLog(spec.title .. " loi: " .. tostring(err), true) end
            end
        end)
    end
    ctrlObj.textbox, ctrlObj.applyBtn = tb, b
    return { holder = h, textbox = tb, button = b, key = spec.key, title = spec.title }
end

function UI.AddSection(tabName, title, desc)
    local page = UI.Pages[tabName]
    local h = UIMake("Frame", {
        Size = UDim2.new(1, -14, 0, desc and 42 or 30), BackgroundTransparency = 1,
    }, page)
    local bar = UIMake("Frame", {
        Size = UDim2.new(0, 4, 0, 24), Position = UDim2.new(0, 0, 0, 3),
        BackgroundColor3 = UITheme.Cyan, BorderSizePixel = 0,
    }, h)
    UIFindOrAddCorner(bar, 2)
    UIMake("TextLabel", {
        Size = UDim2.new(1, -12, 0, 26), Position = UDim2.new(0, 12, 0, 2),
        BackgroundTransparency = 1, Text = title, TextColor3 = UITheme.Cyan,
        TextSize = 15, Font = Enum.Font.SourceSansBold, TextXAlignment = Enum.TextXAlignment.Left,
    }, h)
    if desc and desc ~= "" then
        UIMake("TextLabel", {
            Size = UDim2.new(1, -12, 0, 16), Position = UDim2.new(0, 12, 0, 26),
            BackgroundTransparency = 1, Text = desc, TextColor3 = UITheme.Sub,
            TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        }, h)
    end
    UI.AllCtrls[#UI.AllCtrls + 1] = {
        tab = tabName, title = title, searchText = (title .. " " .. (desc or "") .. " " .. tabName):lower(),
        holder = h, page = page, order = #UI.AllCtrls + 1, isSection = true,
    }
    UI.CtrlByFrame[h] = UI.AllCtrls[#UI.AllCtrls]
end

-- ============================================================================
-- AVATAR LOGO NEON CHU T NHUNG SAN + HIEU UNG MENU SONG DONG
-- - Mac dinh giai ma PNG nhung san (112x112) -> ghi file local -> getcustomasset()
--   (chi khi executor co getcustomasset; kiem type() truoc nen 0 loi pcall).
-- - Moi truong khong ho tro (bao gom mock test) tu dong hien huy hieu chu T neon gon dep.
-- - Doi logo thu cong bat cu luc nao: getgenv().Tech.UI.SetLogo("rbxassetid://ID") hoac SetLogo("default").
-- ============================================================================
UI.LogoFileName = "TechHub_logo_T.png"
UI.LogoB64 = "iVBORw0KGgoAAAANSUhEUgAAAHAAAABwCAMAAADxPgR5AAACWFBMVEX4/f7s9vzp8fjm7vbb8/vZ7fi09P3T5/es5/uz2fmhxep49/575/x52PuExflS8P436v410fx9ufljsvpdnugnsPYlle1xgqE8hd1Nb6wahOsdd+YXY9sYUeUnTowIT+YKSbcEO8wMOZMAL8YCMKsELpUBLZkBKKMCKIsMKnIFI28CJHkBJYABI3oBIXUAInwAH4MBH3EBH2sBHWsDHmIBHWUBHGEAG2sBG2AAFm8BGlwBGFwCGlUBGVQBGFYBGFABF1UBF08AFlIBFk4BFUwAFUwAFE0AEk8FGEUBFkgEFUABFUcAFUkBFEgBFEUCFEAAFEgGEzgBE0YBE0IBEz8AE0cAEkYBEkIBEkAAEkAFEjMBEj4BEjsAEj4AEUIBET4BETwAET0FES8BETsBETgAETsAD1YAD0IAED0BEDoADzoFEDgBEDgBEDcBDzgADzgADjgBEDUBDzYBDzQBDzMADzUEDjQBDjUBDjMBDTMADjQADTQFDywDDSkBDzEBDjEBDjABDi4BDTABDS4BDS0BDSsADjEADTEADS4ACkUACjIADC4ACS4ADC0ACSwBDCoADCoACysACCoCDCgBDCgBCygADCkACygBCicACigACicABigCDCUCCyMBCyUBCyMACyUBCiUACiYACiQCCiEBCiEBCh8ACiIBCSUACSUACSQBCSIACSMBCR8ACSEACR8ACCQACCIACCEACCAACB8ACBwAByEABx8ABx4ABh0ABxsABhsABRwABRkABBcAAh8AABwABBQAAxMAARMAABQAABAAAAgAAABxq4LLAAAjCklEQVR42pWbi1vS+bb/afaM073MS6amoKiYSEpCiApyUWNEMlHEwS0UpuBBUJSD4v0KxRBSEt7ygjmGoXnPajJnsubfOmt9sbK9f/s8v7Mwe555nvHle10/6/v9RPr7X+3zwcfD/fd/vHm9u+KfcHtcg30dZkOtSimrEvML8rlc9s3cXEYW2vXsbCYzJ4fDLRAIxKUyuVJTb7Ra7XanxzMZ2N19/cfB4cHhv/540r/zPiFvb3c3+MKLuDazQaOUScUCPu9mbhYtjUpJjI+PA4uPp1CS09KysrKZOWyAimVKlUbbDEinyzM5tb77BokHn/534OfDQ0LfbnAFef1tRr1KXiYVFXJyaVRKfHRUePhFtAuEXbwYHhUbT6HSshjMHK5QCjI1BrOtc3DI4wtsEMTDg8//G/DzQYi3HQR3Dg/2gbrqMrEg73oaJQ5Y4eFR0THxZHISGpkcHxMdjtzw6PjktCwmi1MgksiVWqOls9MJXl3fff3uDxDwH4Gf//50cPgnEb+NF17XQG+7QSsvlQhz0yixQIuKIydl5zWUPHjwQFEC1gCWy6AlxccgNSo+mXadyS0QSWVKvdHaaXd5wKuv37zf/z6Ox4EHBwcfP+7vIy+AvFaDUiYpzKLGR4HjyOkNDx401twOmVwmk0gkAj6/oLAwLzcrKT7ywpkL0RSQyeYJpHKVwdoFuTOJcXz/8fDTfwIeYr68f7O7EZgYGegza+WAA3FRsUmsB01NtZWq2vp6g6G52VCv1Wo0KiVgSyGZ8vN5ebkp8RFnzkQlpl0HpKhUrjGa+9CtkKvvv8vVY8BDzE/QtxUMTLoGOoxqufA6OTYqmpz+oMVUW99strS1h6wVzGAwaVUqlRygkMEF+Xk3s8gxZ85EXE27zoL0kam0Zrvdg24liJ//FfgZ0pPw5x7om3T1t2rkVSxqXHQ0md3UUt/c3tfX73AMDaD19/e2d7S3tZqaDQbDXbUShZYV8fO5nNykmLNnIik0BgtEVmqNVgcGEjUefiWSvlTDwadPH9GfWxvBgGfQrJaX0BKjY8m8Fkt9a9/A8PCIyzUCNgw2BMz+3l6o0GaTSa/RaJTKahnkMiJTYs6cjaNmMbl8iVJjtNpdk4ENIO6DnOPAT4eHnz5+/HP/HfhzfQp4KjmLHBtNzmuxNPcODI+4x8fHnz51w1/uEQI7NNTf39fX0Wq2GCGeWhXKLJUCkp1LjgiLoNCusQuk1TqjDYmYOfsfDz9+/gr8fPjx08e//twn6n3K4zRrFNcTY+OvtXS1jg4jzLvgJWwcbWTEHWI6oOu1t5mNBq1GpaqslJeWokpWFvnsybi0bDZPXK0x2hwuyFXU+PET4dYjheBPKMA3rzeRZ9EoaPGxSY321n73U5/f71/0L8zOLswuBha8EwtAdRM24nI6B/v6rBZzqwFFyuXyUqmIDyJTIsMiqddZPLFM3dI1CETw6v6fHz8i8Ughwdvb2lzxe51WjSI1Lv7aw7Ze9/i8P7DyMhjcCMK3l8EXwZXFFwG/H7V6vR6PC5GdnVZzc329FiJ5mygTHpeVG3/2HCWLiRpNHQ6iHt/v7xNEAgj+/Wv//bvXGysTbpdVW0WNIxc/6h0en10Mrm8E17Y2dzc3NoIbG0ANrq+vvHjh93knJic9aC67vcNqbm3W67Aw5RVlYlEBNyeXev5sPBCl1Xor1OPUVyIBBIHI295c93uHrPoSchy1xT44Pr84t7kEtK3dta2ttaXNtc3NteDLjeDKykrghd8fmPL5fAB0QCitVqMR0lVVCWUJnV7Iy2FlRYbFZ4FXlXrrqMvnD269+QOIh58B+PkjkaB7W1iA7fdLKIm0h/3D3oUXweDS6hbY9iv4s721tbm5+XJzYw1kriy8CAT8vilQ6QK/9vfZLCaTQa/BOOJsERRAhcSExWXlFFZBGJ0e34sgavx4eAjAj0QA30HC+N12UxXlasaj/qezcxC5TYLzavs1/PXq1eoaaATqGrj3xYuVlRdTUxOEW532wU4rIAEYkigWi/j5OSGisOK+ucPpmVjZ3HuHqUr6GxwLPMiY9cD4oLmOmnjt8cDkShB+9NbW6+1X22ivELe0tITITYwk+vXFwtSk14sinQP9fXYgalWVtyUSMZgI3ZobcwaIInm9FTLVH9wFIgAxQ/f337/d21z3DpmbUhOvBQbmgxtrW69B197OKwK3tgSf5aWlZVQXfLm8uLgYXIR68Xm9PhA5NDQ4aO+yWAy1lTIYXiIBNnQuB4nxuVyp0myHgezfeI0SSTA80KHbW+v+sY4WemLG5IBvLri09mp7b28bP6+2QRhhS0uLUCBgi4tQlP55v28c88Y9MgBNwN5hswFQkBBzJUcgJIYl6xoQybn5Mr01NB2h4xySvpTgxoq338ZJpAWGZlcwdts7ezuELxG0vLwGubK8PLe4HFycn58Hcf5Zn28cgGNj7mFs6NB0QKGKB8M4vTg9BiwyCTWepbL4SmOXcyw0HPdJH1HgH3ubwSlXp4JC9QwTvL29vZ2dvT2IHKTKMtra8iICwWZn5/3zs/Ne6K7jT31j0OVghPSNIu/2bW74hfBriqQzaAkNUJAx51K5Uo2l0+WDuQFEEs7cd5CiAd9gF5ViH/O+3ISs3Nt7+3Zve3t1aRVSZW5pbm5ueW52DljwNT47D0xscPCFvFArtxjudrW08JMSkgpKki6cPXv2TFJDfn5+bkRkFjp1cAzmxi4CIUPfvdlcmRh2MihlvvHFJQxeSN7q0vOl58+ezeJn9tnMLNgMtvL5oyYOXXzY4cAR2dvb3mqQJCQk5Lc0NgqqkogzXZKQLyjg0c7F5wqUps5hjOLuHyQUuPc66PcMllMY6+7g5ipGD4DIe4Y2g/YErKfnCfEXkoZDnoTR2NvX29s72tZab8oJvxieI5fIShuPgCUCqZjfkHA2tVCisTldXj+cHElESWwFJwftadRJ99wmZMvOzlvUt7T0bKabsHvf7Ff8c8zuHFntL7+oriGwWiaXNaZHoaWXS0tLpQUNMRG5kDedg+7JFQTClN8OBtwuFkXpm13bRnUQvx3UN9PzAWz6O3v06DFhv6E9DFnLw5aWpsaHhfHxZCEMDImEL8zLy2vA479cJuXnRsQ3iNXmQZcPjqok9OjminfIQs0IuIPbe2/fvd15u4O858+6PyRc/v+xK98soVyieFDyoIQvlkhK5ZV4EhCUJJxLEcq0HU6QuEGClNneWHD7sqke9+wWVAPw3h7xDhJI/9lOhOzHbxYWFvbjpRJFEtTglRIJqFNqNGog8htiYnJFSuOgyx1YJ70DgS+8IxYqL+h9uY3ijvNO/BCyf8DXF/vpi/0csjC0kyELi1QoyLB5RDVIbleq4HwFxJpSEf1cUgmUhtPtXyeBR18uuJ+yUibHF0MJ8/YtUQ/dH9L/QfrhSMcPX+w48hvuG/DyAwCGX4xukMCxWauFsQwaQWJkrlhl7Pf4VkiwuGxMuOwphYtfM4YQ2PP61s//yjvS+eP3uJPHLOzKg0YC+KAUBOr1+rt6HayWYkYESDR0QLshvcMx4eOlBLxY8d94u994x8V9kXdEOw47Cd3l5JUHsnSo/6Q6OQHUEjuBXAJRbJBozIMeH+kN5KjbQ+NuL0AHBRom6OrzmWe/ng7xfvie99Nx3nFUyCLylXJdi06nk99Gl9ZqEKhRyYrSI2jFcgN0VBKsSn6vLMUFLe0tYTvIm+n5wjsC/j/k/Rvt3Nlz6brbmkpYruSyW7fklZW4Ems1+rtyASERKmOMtLcb9PqZzD2I4Nu3794h8Pmzng+Xkfd9qhzH/fwd7tyRnU14cAsypfauXNLY1AiFWA2FAZlzVykpSYrIlSohT0lvtha8Hnr12hykKBAJ4MzBZdI/fjhWCd8n5s8/nzp1KoQ7d8wuXIh58AtsdLDO3cI45pUUSWRKjRbOrP+UiTlR5BI5lCLp9eaCr5ruW9zaQyDR1J7tXv63Iv9S5ye+lHjYN28SsAvhF6ILK1X1za2tZpNJm59w+vSV9BI+LP1agx7S5sEV9Gmfi7S7MeFn52wvYA1iymDOdP8fGlrMkUVHRac33TYArq212aSVP8g5/+PJKw18AEIYlTJFUlSuRNXmJG0GJyYZsldLa0dFjznz7OCbfTjABr77gbDpr6388ePpR4+nQ927pUXXwkpMZLRUNre2gcGuUSu/pUgANySUSJQ6reauWi7Ni0oqkTf3kbaCfmOGd3ltlVBIEJ8/n+k5MphNxLfuL0Ppzh38Bh9iVv0Kq3B9fX1lrZSSmGSsbTbDIIZVtRmAEkH6ybCw0xyJ/O59jeafcklJTHyDzNBL2gyslDHGgsG113tEDN9u76z+/hwNDhcwgZ8/xwn8pNsLg+nRo9+O7PFvAzB/h5+OwcHbZbd1URPJuvrW1t7+vnZQaKivlYtLEsJOhp1MUoBPYWUFYEJ0rkTbRgoGglzW3aFXRF8jCn97dfX3JeT9/vsS9FQYizAY19NPH1kogAnT9wYGJCwWi4mWkpgoamuGpbi/v93SZjFoK2FERCIwXQHbvlajrpQV06OuS1WtpJWJALN0STa8vUa07h08GxJHJ8AhGc5QczMz3VCYX3L0J6z6hA/3esdoFErikbGc9b2wiKNCWN6g0ksSsLWevyG5jZUIWSO6GZVUVWkg+X2ebOPvs/KnO2tbxMH+7fbS0qvV3wFGGAF80j19+cS3GgTLnxzoHU2lkFOpaOSMwdb+gYHe3gE4LZrqa2skooxzRC9vkIBAIk35DdHkElk9KeC3Z3uWXs3Kx3awt+28avetLf2+CkeoVYIJQPBo953TPxzjnbx0Z2RgQE2m0CadHs9vTqezHZ9v9Pb2j9osEEBJUXbEGWjlZ9OLS1VaaD6aytLS3FjIGi0AtUz/4sb2otLmGBzsH1Bq5U+XllZDhh5dAo/2TOX//NMxfScvP743MMajUJiutr5RfKLhII7fvbZ2s0ElFxRnIO/sGaxDVKhXyaqZNHIsTAyS3y9jBf1rm68DHfbOzo4+WWUZAI8koj/nIGe61xN+PMY7ffLK9K/9ngwKRTg8AIfGgSHYSvF42g7xU8n40DgJXiSHD2MRmqtapmTTSpIgTVWkqRUxdy9IrC7ECXitbWSZyJjfV0PunA32PIGcOXGMd/58Aii0p1CoNQPEYxSXA+QNwGEY26a0gXzhzFn4RDCEErlKpalV1eg4NKEwKfq6WEWaXC9gu+xOp92xtrmGu/UOLC+rCAxFb/fJrTsz3Y9P/3icdynfNTBQT6Wk2vtDT4tgXxvob2vG8CluxEBnRR69UABjuFalUuo5NJGIlxFFL6okTQa4bNdoR6fdYNje2NreWoVlcPUVxu753LOeJwe3Em497+m5c/o473ykEaq+lEyhT/biQxvkOfraW2srS2UlScQjVOQJ+TKCV3mfSxOX80tSomAIk7x+jvg9zMK9HbMS9nnczzB4c8/w3L07feXKvZWe7kD6F95p5J3HED7NoVBYbnTpMMRwtM9cX3tbUnItNvSw+ExkZiFfplTV1qqUJi6tTF4kpadFw8EGFHLyHW2j9qmN7WbN9vLR5jkHK8WT7oNbp6+sz2AIE47JA0uY/rXXR6dQRMMDw8NEfkL4Km815pHDjx5Px+QWCGSVGtSn59LLa8oVGXQWAFFhDtdhttqVnrVtszq4HEQgBA9q70PCqYSD7h6izxzXdyki3dPb60ilUA19A9hTe9tBnryxISnq4tEDcXJDgZg4YtTU6Hm0MnVVXQZdmE0A3VOs/LfQu73VnrVlsw7W3KXlpVmA9Exf/in9oJvo3NMhIMG7dOlSpBwWJjWVkuJo70Vcq0F1uxGy/uIRL4rWwJfIlf+8r1fX3M8HfRVqBl3KzSVc6vbnMO1aR3B5vMyztlavXluE/XN2pvvJf18+kX5wj1jVIGeO8SIirvz2a+9QAYWSOdwK5HYIXmMJLRZ2p9AT//ibQn7pbZWmiU/n6AroInWVjkEvLyikRSUJS0meqZxr9laVIbjsqxhbXLZoYKcGTcAgQYOemQF4z3T6d7yIhEe/9roYFAq7r7W9FXJTV5IUi4/8AXnxYlQSyqushVM3PZ9Go1fVVQCvQijIpkalINDHvbY1O6O0Lc+NVfiWF7W352ZDvMsf7j2ZmYVO0z2d8B0vIv1Re7uDRiGXwfStVAEu9IoBBYaTOSViWWVtbb3BYGLSGUUVdQpdNl0hKmam0KJoCHQVZEyNzy0pTYvzT6td8/OtlSPd9/7rNOn0HciX2Vl07/RlwJ0mwoe8GPFob3szNZFqqbx9V8dLisXtMyQwLqNEXFoJtOZWs9GoK6i+X4O8RnEVO4WTFEXjI1BC84z7F5aVTWuLYwrX4kzz7V8ewvRL2O2egU6KwIeRp47SJYIAtsBsl5BTuPebGplkAhcixtIapBJwJsx+mPvGFr1eXV2NvPIKdgq3gRyVxYc6dCppXeP+xcU5pXFxflw5NA5JmXDixKk7PU9m5qAiZ5+M3zp96vxXf0ZGJvwGZ0+5uPNhYVJ8dNRXXnRSQ7mkUluPJykYw+YWk66mpg79Wazg0HgFDeToXAQOmmhyHwBn5+TaxXl36cCT7junTpAuT3fjYwsIYc9U+rf4RcJX+sPbtaaHjdfIsV9x+G4jr1giq0Vx7R0dHVarFVYM+GKCPgWXxhPl58bF5fLlpMk+O43rH8cHMMtA9I1UokP/AUBMGTTMma/6IiJjEgQtXbqcpPjYaLSvOIVEVlnf2ga8vs5Oq9XS0tRUnpHHBH1VwCsSZqRGx3MA6O53ZmQERmYX5uZnZ2Xa+Zmee/99OgTsIYje7ukrRwIjY64k5LRMNxK02NivxHhaQ6NMDn2zua23o8/eaQdgi1HTQs+mZQAvD3iiDFpWFJkjriR5Bp3MFM+Ad2FueXZmVnZ/Fg5o/4DV8+f86V+7e/ABUPejyNPnLyEsv2V6WpGeEB8bsuhYxMWSr5U0lspraw3m1vb2vtE+O/KsxqamJtZ1WlFxFY/Gk5Znp7CSolK5UgA6bYJUo2NsfmERHzTJ5Xd+SzgB28uJ0/kfHg3gcbf3TkJC+i3r9PRvsGvGx4Co2C/E6Oi4JHYjLJ8YO3N7ey82His+djca9DpdDbeoCONXXMygsXMhSfNLYR66zDpq/tjI+IIf4zhT/8vDKyRcl344dTm9+Tc81D+cnm6BfQjWiMjIyG84UEhOL25SVda2gjYgwSnfYjZDBZqNeq1KrayrA38W0rjlxdkpXFZudFxufmktArtS6JMD46BvHsI427NLKPzp559+/Pl0aGW5HBkZEcqYSEJfXBzy4pO4uibUBjB8NdQ26HQ4HHY0fAQOa3Cjoq6QlldczkzhcW6mRZFvFsj0pElPh41JtfePeb2++dn52fGenl9O/fB1FfxypoCMiYw84oHFxSfl6Frqj2jE473WfgGXx+VyORwOm80KncmzGTRucTGTxstj0ShRaWyB0ggKB43FZIFjGNIDiwDr/grp25nwW0sL8aJDtLouc319ez/xum0I37r1OrgsfkEBD42L3BCUV1TCSsnLy6OlxUVnccUE0GnQUemudtf4+FN8Evqk595vl0/89J94cWTwpN3WirTh4ZHQqQ2m8Fg+02azWCwmg9EE+aJWVisUVeXlwmJWCg94VFpUfG6+VAVAz6DRlEFuaR0Ycbu9vlkkdj+6cgpWiH/nxZGvSbqco62tOOnxKaYbzlDwbXjABzyNCWOn15uadLo6dR0AizF+oI+eyiCHp7H4Mq2ZNDU5ZNUIKayu9iHXmG/cO78wARqnbyVcJobuqVCLiYyMiYu7ejXlobO9tReVAWyceOGGwOHe8QKmRWvhsjmsLwsV8xojIyMjk05j85CXFR2blSOWG6wAdNl1uiRyV32fY8zn83kXJrzennsju4+xEvD5YAzBAktMgQlPvEwEX3gn8LXXrM8H+vrH+SyLoZXNFReJwEKhxPRhs5h5yMu+Tg0nZ3PLVMZOUmDSM2RUsq5y9a39rrEx8Cq+OwO33ht5TDwfnY4P4a5epfkAN45v1mYXFhZeLATwdRAAB3zIs3A4XSbwKPhTDVNCUV4MJhTmFWamMhlZsVE0VoFMY+wjBaY8Q1algkxuqTT3Dw0Pu9xut+8pFId7hFi0ewVH+q5m+ODUOw6YlYWFlZX14AK+2vONjQwBz2awAU99H8J3V62uUTdi/EpKhMJCYWbqzWw6CGRwRHKNdRCBzg59WUZ8jrLWPOpwuFxjLscYuA1fh7rdA56cIx4DeKDtRWDlxcJicAOB/hfe8ZFBr5RlM3VwuTa1qYjJPKo/BiPz+nU6nUZLAV4mLTYqjcmTKo0AXJ/yuPoMpSXx5BIJ/IYW26hFxLc8HRmHBPKNu/sf00JA5lg78MCRi4sL/sAKvp/xBwI+8Cfwmjs4HNtdU1EGTwSiCqEO8ogI3gD0zZsMenJ4fFaOSKYz9jkR6LE3K8X0WFoel1vI54t4BbJS7wiRg+Mj7R4yAWR52ke8XvTl4sIKBG99PYBvEN1D46Uss7Gdy2lRm6QZVdDQ1HXQQ6vKi8TFAiBzWDcy4YwflZbNlSr11kEXKbgOlWjWSBri4xr4NXqDxYYKnU6XyzMJCdHXdRWBnGHgTU0tzPpX/CAMbWpy0g3xk7BtzTYuG/SJM8qblDWIwwCKBELgsVmgj0a5mJjFElYoDQhc2whAEA3VglxYwSVKTbPZNjpq77K7xjwej9sxKkF9+a52t3diAV85AWlikjCPxzXoLWVbjMAzaUzlmeVNUO6NRSJ0KmjjsG+CR6/TaGlRUWmMPHzn3eGcJH3A96KERHJktlBaqTGY2hEoFttd8BMdOcATu9pH3BNQdQsL/qnJKcDi61i3x+OTsCzmDi4b/cmQauqUdTp2JhR8ZmYmHTMGUiaVmhx3kUJnFZap9eZBzxQAIYoOkMjPjYnJKyiTq00iYZE0j18gG3M6rR7IGamjbwQE4tvtiQmPd1SPFxTuazX/1IvYFkMHj21RN0kzpJpq4LEYCgXhUnRoHvtm9vUsysW4tOw8kUzb3OH0BEgHW4sBj8tuUUl5tAhyQ75IXsCrrtPIuFyN0263eshXlXazY8Q7OTmFr7Y9PgOXj1YA7YTLNRnMPI5JrS9HXh3wMhSKsvLy4hLEcYgAJodHJdNZvDKlAQROrpMOPiwHfB6n3STn3yRHpHDy2by7903mUdP9vg4Ypfokmb1taBh6GUTN53H56jlGfN7lGISzi71DZ+axgVfKkOqApyZ4ZcUhfZCgwKNGX6TQUKDGNAoCN0gfDnZXJlGiGvapmEtZDKZUptYYjFabuaPL3mnusrc7hlz4bhnf9noMXOPoqMvptI9iatkgX5rAn4wqXV1jXRU7s6qsqkwa4rEJXlrchbi0DI6wDGrCjjcIAPhh3j/psdtMMmEOLTIyjcUTVyg1GqPZYrF1ddo6+kYHB50E0eMcM3GN9tFqgVQsEgnA+FxOU01TOepTVrMygSetKjri3chGXuKFaCr9Bq+sTtNsQ4G7pGmQ6A/4XHarWprPSjsXk8XkicrkSo3eZASZts6+Ufugw0mYx8Qz9o3KuKVlpfjuXAxQk1qHPGWdWsTgMBRFxAtu5EFDI3jhyYRDdaYOO14D2SXhE9hFKH6nTV8t4jLIZ5EokFZU16k1+iZTi9ls7ujDeDlGXVpO0+iolGtFX4JZjKamuvuljCJdHVpORmEVSIeCx3TJvk5PoSaGh1NSM9ngUGMXvnfG94efpg8OdjcxUU2aCmHO9asnY7KucQXiKkWjTtfUYrWBYxHndDpUbLXNVsqFfgsBsNlgtjc1tYgZYqj2uupqRUU59DORgJB3AwoeeRcS0yBDi2Euhe5kvX5H+hsk/vEqCDPDalCXFbKy4k/GpNEZTBabw83j8QoK+AIBTlVwFVtps0m5JpOliocjlguHNDY7u0hdje2sokyK7RPcCdmJ4UsleFQakytSqI1fXqy/J/2NxO1dmMN2i75GmsekxYWFiBwur0Ao5BO0Mqm0XKpusYi5eq2piAW/goDPFwoBW1anqK7Gbi0uJnDgTiZUewo1OcRjQIbW4ZgAgcRL57///vzh4N3WCrSbUaNGJsq7lhYXFpnGYHIKRdIyCKWy5u7du7AotLQ0tRRx7msMAqYSvKnX65RqsOoKhaKiClpLsSjUXFghecmJF4CXkglJX602mQdd7tAdFxJxgW5/DyU6rHp1hZCdAcRLybSMG+y8QqGouKi8qkKmaKxT1+iEHF3NfQFTriFQdXXV8ooq8GVZmRjOEoQ6InoEL+5COMHjiirUTdZB4k4N3lQiERfaDneA6HONWvTKskIgxoedTExLoWUyGNkwv1kQUDYbTtQ5NXK1kKmoUSqVdTVKuaJaJqtSYGNBXxKt5QYjk8BRos8Aj5Z5I08AJWjqGPT4/HjDbT8EPDx8//b1esDnsFvu15QJWRlpiefDYqi0jGwmm8vjCQWCIiwwcUVZDS+7VCmrRpPJKkAcViMhLo/IFVCXkobhOxNFQR6XD9OgxWZ3uqdWiJsReJ+GuMH69s3uesDjsJmbaiBVM1Ipl368REmjZ0DuAJEvKMJLK+JybrZYVgYoWTmkkbj4aM7i8GMxQziUF3vhQmxyGo1xgyssk1XqWrqcLryLiQK/Ad8BEfrNqElXJ+WxMlKSY8LCYuD/ooNXWVgjYDw2g48dRgofUZEAjy9Q5RA51s0bX3GYneGJyGNyhZAwcB4fdHmO7poRN4bwGt2f7//4Y28DeqrT3qKrFgORRr16/sfz8cnU1NQUGo1Ov54JEWXw+AUgV4hWGDosEZHLhjMaxC4NcdEXLkRTqKlQWBzoymqdES8MhS637B8BP3/ES1jv326t+2G16TLdrZaCFloaJSbsx0tXk9NS6JnZ2TdYLA7IBAKxIB2xWAQNxRE4SiJ4E+RRU+jZEAsxVCDMHRSIFwb3AfiRAH769Bde4tkLDSqbSV0tLWQzsRdGABJVgsZMRnY2E7CYsGxiAwRWdjZIywJaKpXAgTdjKclU2vVsdl6BuKJa12S0hm7TbqLAP/FOFHFx72OIuAEnPxiNBk21VMhlMmipyVcBeT4OfmfCsdexUAAMRhx1iXNLKmgDX1ISoy8CjpCXCe4UisuUOqPF2ufEpra5hynz1xHwECQice/1xgqei60EkcdhZkKHQuTJiDj4valpSD1uKchCGCEuhEsFeSwujy8ug2Oa0doHDp0gLii//6oQXEoA998h0Y9ebdbIy4sL82Bmp6QlJ0aeDwsDZiIlOTmZ+p3BfwBpccTd5Cj8pVLB98gTiGVyTZO1q69/2Dv5AscE8Pb//OsTcZHuCxCvDm0E/eDVtvpauUwszGMxcWwnU64iM+xcRHRcYmIiJWTES6642CjiKX4UuP0Id5OTVygqg1NDU0uX3elye6derG8C8D3w/jpS+BmBeLsN7+8FIY6DHWZtZYVYVAhHhVAvplyNiTh3EpSePXcuIiKceHqIT+/PnLkQHk3QqCmIY7LzIHwVSqXGaLIRvAngbW+/fQchPAYMBRGJu8EV0OgYNWtVeMW7MA/HTaik0XkREefwLQ+CLuC1b5BMQRqRyFA8kC0CPBRpDWarHU4lcGB/ubEFQBAIHgXgZ+ChwpBE1BiEFW7YYbdB6sjKxJA8MHIy6ESGJBMJ8tUwqAg7KhsWBE8okpbKlHf1JjPUAyToxMLi0tb2ztt3IY9+JmHKfP6aNvtfiR4XNFa9WokqeVwOmwlMeujsfszSUo/KBWqUhY0eOryiGsJnsnTZIT/dsMLPLa0CEHOUACLrC/BPAogXhfEfIoBbLUa9uq5CClt7aJJD7YV2hi9Gpx/BWKEDAiRLtVoH5WDB+D1y44b3cnV1Zyfk0ZBLvwKP8ubdm20gQgtwOHrNRsN9JV4ZFQGSyw6tt8DNADS2HhyXzFBr5/H4InFVdZ1ObzTCgTb0TxL8C3Mv8YU9IRBD+Pl/AJ6p1InrAW9OAAAAAElFTkSuQmCC"
UI.LogoViews = UI.LogoViews or {}

function UI.DecodeBase64(s)
    local alpha = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local map = {}
    for i = 1, #alpha do map[string.sub(alpha, i, i)] = i - 1 end
    s = string.gsub(tostring(s or ""), "%s+", "")
    local out = {}
    local n = #s
    local i = 1
    while i + 3 <= n do
        local c1 = string.sub(s, i, i)
        local c2 = string.sub(s, i + 1, i + 1)
        local c3 = string.sub(s, i + 2, i + 2)
        local c4 = string.sub(s, i + 3, i + 3)
        local v1 = map[c1] or 0
        local v2 = map[c2] or 0
        local v3 = (c3 == "=") and 0 or (map[c3] or 0)
        local v4 = (c4 == "=") and 0 or (map[c4] or 0)
        local acc = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        out[#out + 1] = string.char(math.floor(acc / 65536) % 256)
        if c3 ~= "=" then out[#out + 1] = string.char(math.floor(acc / 256) % 256) end
        if c4 ~= "=" then out[#out + 1] = string.char(acc % 256) end
        i = i + 4
    end
    return table.concat(out)
end

function UI.GetLogoAsset()
    if type(UI.CustomLogoAsset) == "string" and UI.CustomLogoAsset ~= "" then
        return UI.CustomLogoAsset
    end
    if UI.CachedLogoAsset ~= nil then
        if UI.CachedLogoAsset then return UI.CachedLogoAsset end
        return nil
    end
    if type(getcustomasset) ~= "function" then
        UI.CachedLogoAsset = false
        return nil
    end
    local ok, res = pcall(function()
        local fname = UI.LogoFileName or "TechHub_logo_T.png"
        if type(writefile) == "function" then
            writefile(fname, UI.DecodeBase64(UI.LogoB64))
        elseif not (type(isfile) == "function" and isfile(fname)) then
            return nil
        end
        local asset = getcustomasset(fname)
        if type(asset) == "string" and asset ~= "" then return asset end
        return nil
    end)
    if ok and type(res) == "string" and res ~= "" then
        UI.CachedLogoAsset = res
        return res
    end
    UI.CachedLogoAsset = false
    return nil
end

function UI.ApplyLogoAsset(asset)
    local useImg = (type(asset) == "string" and asset ~= "")
    if not UI.LogoViews then return end
    for _, v in ipairs(UI.LogoViews) do
        if v.img then
            if useImg then v.img.Image = asset end
            v.img.Visible = useImg and true or false
        end
        if v.txt then v.txt.Visible = (not useImg) and true or false end
        if v.btn then v.btn.TextTransparency = useImg and 1 or 0 end
    end
end

function UI.SetLogo(src)
    if src == nil or src == "" or src == "default" then
        UI.CustomLogoAsset = nil
        UI.CachedLogoAsset = nil
        UI.ApplyLogoAsset(UI.GetLogoAsset())
        return true
    end
    local s = tostring(src)
    if type(src) == "number" then
        s = string.format("rbxassetid://%d", math.floor(src))
    elseif string.match(s, "^%d+$") then
        s = "rbxassetid://" .. s
    end
    UI.CustomLogoAsset = s
    UI.CachedLogoAsset = nil
    UI.ApplyLogoAsset(s)
    return true
end

-- Vong sáng cyan nhe khi mo lai cua so (chi tac dong FlashOverlay, khong doi Visible/Size logic).
function UI.PlayOpenFx()
    local ov = UI.FlashOverlay
    if not ov then return end
    ov.BackgroundTransparency = 0.92
    UI.Tween(ov, 0.3, { BackgroundTransparency = 1 })
end

-- Loop ambient nhe: tho vien neon, laser quet duoi chan header, nhip cham trang thai.
-- Dang ky qua Util.ToLoop -> tu dung khi HUB.Alive=false / HUB.Destroyed=true (Unload dọn sạch).
function UI.StartAmbience()
    if not Util or not Util.ToLoop then return end
    UI.Clock = 0
    UI.ClockFn = (type(tick) == "function") and tick or os.clock
    UI.ClockBase = UI.ClockFn()
    Util.ToLoop("UI Ambient", 0.12, nil, function()
        local a = UI.Ambient
        if not a then return end
        local now = UI.ClockFn()
        local t = now - (UI.ClockBase or now)
        if t < 0 then t = 0 end
        UI.Clock = t
        local pulse = 0.5 + 0.5 * math.sin(t * 2.4)
        if a.rootStroke then a.rootStroke.Transparency = 0.42 - 0.26 * pulse end
        if a.floatStroke then a.floatStroke.Transparency = 0.36 - 0.26 * pulse end
        if a.statusDot then a.statusDot.BackgroundTransparency = 0.55 * pulse end
        if a.infoDot then a.infoDot.BackgroundTransparency = 0.35 * (1 - pulse) end
        if a.scan then
            local prog = (t % 2.6) / 2.6
            a.scan.Position = UDim2.new(prog * 1.4 - 0.3, 0, 1, -2)
        end
    end)
end

-- ===== FILE: 09_ui_content.lua =====
-- ============================================================================
-- UI NOIDUNG: Cua so chinh, nut mo nhanh, 9 Tab day du chuc nang.
-- ============================================================================

local TabBuilders = {}
local SHORT_TAB = {
    ["Auto Farm"] = "Auto Farm",
    ["Boss & Mastery"] = "Boss & Mas",
    ["Fruits & Items"] = "Fruits",
    ["Stats & Race"] = "Stats & Race",
    ["Raid & Sea"] = "Raid & Sea",
    ["Player & Move"] = "Move & TP",
    ["ESP & Visual"] = "ESP / FPS",
    ["Shop & Misc"] = "Shop & Misc",
    ["Cài đặt & Log"] = "Cài đặt",
}

local function UIStopAll()
    local allOff = {}
    for _, k in ipairs(HUB.FarmKeys) do allOff[k] = true end
    allOff.AutoKillAura = true
    allOff.AutoRandomFruit = true
    allOff.AutoHop = true
    allOff.WalkSpeedOn = true
    allOff.JumpPowerOn = true
    allOff.Fly = true
    allOff.Noclip = true
    for k in pairs(allOff) do
        if Config[k] then API.Set(k, false) else
            for _, fn in ipairs(HUB.UIRefs[k] or {}) do pcall(fn, false) end
        end
    end
    HUB.FarmNoclip = false
    HUB.FlyNoclip = false
    HUB.HoldCF = nil
    HUB.SetSpawnAuto = false
    for _, fn in ipairs(HUB.UIRefs["SetSpawnAuto"] or {}) do pcall(fn, false) end
    if Move.StopTween then pcall(Move.StopTween) end
    if Move.ClearHold then pcall(Move.ClearHold) end
    if Move.RestoreBrought then pcall(Move.RestoreBrought) end
    if Move.RestoreNoclip then pcall(Move.RestoreNoclip) end
    if PlayerMod and PlayerMod.RestoreCharStats then pcall(PlayerMod.RestoreCharStats) end
    if Farm.ResetState then pcall(Farm.ResetState, "None") end
    HUB.TargetLabel = "--"
    SetStatus("STOP ALL: da tat farm, Kill Aura, Fly, Noclip va xoa vi tri giu.")
    AddLog("Stop All duoc nguoi dung bam.")
end
UI.StopAll = UIStopAll

TabBuilders["Auto Farm"] = function(tab)
    local T = "Auto Farm"
    UI.AddSection(tab, "Chọn 1 chế độ farm (tự tắt chế độ khác)",
        "11 chế độ loại trừ nhau để không giật vị trí lẫn nhau. Nut STOP ALL o tren de tat nhanh.")

    UI.AddToggle({ tab = T, title = "Auto Level / Quest (tự chọn mob theo Lv)", key = "AutoLevel",
        desc = "Ưu tiên module Quests của game; tren Lv 2800 (Update 30) tự chuyển farm mob không cần quest." })
    UI.AddToggle({ tab = T, title = "Auto Farm theo Mob đã chọn", key = "AutoMob" })
    UI.AddDropdown({ tab = T, title = "Chọn Mob", key = "SelectedMob", desc = "Danh sách lấy từ EnemySpawns, Module Quests và DB của Sea.",
        items = function() return QuestSys.MobNames(QuestSys.SeaNum(), true) end, maxShow = 6 })
    UI.AddToggle({ tab = T, title = "Nhận Quest cho Mob đã chọn", key = "MobUseQuest",
        desc = "Nếu quest này còn tồn tại và bạn đủ Lv; không dùng AbandonQuest (mặc định)." })
    UI.AddToggle({ tab = T, title = "Không có Mob thì tự Hop Server (AutoMob / Farm Gần)", key = "HopWhenNoMob",
        desc = "Chỉ hop khi đã chờ hết thờI gian bên dưới mà không thấy quái mục tiêu." })
    UI.AddSlider({ tab = T, title = "Chờ không có Mob trước khi Hop (s)", key = "MobHopDelay", min = 5, max = 300 })
    UI.AddToggle({ tab = T, title = "Farm Mob ở Gần (trong bán kính)", key = "FarmNear" })
    UI.AddSlider({ tab = T, title = "Bán kính Farm Gần", key = "NearRange", min = 50, max = 2500 })

    UI.AddToggle({ tab = T, title = "Bật Auto Material (farm nguyên liệu)", key = "AutoMaterial",
        desc = "Farm mob rơi nguyên liệu đã chọn (không nhận quest / không abandon). Nếu nguyên liệu thuộc Sea khác, bật 'Tự qua Sea mới' để tự sang đúng Sea." })
    UI.AddDropdown({ tab = T, title = "Chọn Material (cả 3 Sea)", key = "Material",
        desc = "Gộp danh sách nguyên liệu của Sea 1/2/3; Material khác Sea sẽ gợi ý hoặc tự chuyển Sea nếu bật Tự qua Sea.",
        items = function()
            local out, seen = {}, {}
            for s = 1, 3 do
                for _, m in ipairs(Data.MaterialList[s] or {}) do
                    if not seen[m] then seen[m] = true out[#out + 1] = m end
                end
            end
            table.sort(out)
            return out
        end, maxShow = 6 })
    UI.AddDropdown({ tab = T, title = "Mob farm Material ('Auto' = tự chọn mob)", key = "MaterialMob",
        desc = "'Auto' dùng bảng Material -> Mob theo từng Sea. Đổi Material sẽ tự đặt lại mục này về Auto.",
        items = function()
            local l = { "Auto" }
            for _, n in ipairs(QuestSys.MobNames(QuestSys.SeaNum(), true)) do l[#l + 1] = n end
            return l
        end, maxShow = 6 })
    UI.AddToggle({ tab = T, title = "Bật Auto Chest (farm rương trên map)", key = "AutoChest",
        desc = "Bay tới rương gần nhất còn trên map và chạm / kích hoạt. Độc quyền với 10 chế độ farm kia." })
    UI.AddToggle({ tab = T, title = "Hết Chest thì tự Hop Server", key = "ChestHop" })

    UI.AddSection(tab, "Vị trí đứng & tương tác với Mob", "Above = bay trên đầu quái, dùng nút + / - trên thanh trượt để chỉnh chính xác.")
    UI.AddDropdown({ tab = T, title = "Vị trí đứng quanh mob", key = "FarmPos", items = Choices.FarmPos, noRefresh = true })
    UI.AddSlider({ tab = T, title = "Độ cao / khoảng cách (Height)", key = "Height", min = 8, max = 150 })
    UI.AddToggle({ tab = T, title = "Random vị trí (tránh skill AoE quái)", key = "RandomPos" })
    UI.AddToggle({ tab = T, title = "Bring Mob (gom quái cùng loại, có khôi phục vị trí)", key = "Bring",
        desc = "Chỉ gom quái cùng tên trong phạm vi BringRange, không ép WalkSpeed vĩnh viễn." })
    UI.AddSlider({ tab = T, title = "Phạm vi Bring", key = "BringRange", min = 30, max = 600 })

    UI.AddSection(tab, "Vũ khí & Đánh", "Mặc định dùng tool:Activate() an toàn, không hook __namecall toàn cục.")
    UI.AddDropdown({ tab = T, title = "Loại vũ khí (ToolTip)", key = "Weapon", items = Choices.Weapon, noRefresh = true })
    UI.AddToggle({ tab = T, title = "Dùng đúng Tool chỉ định tên", key = "UseSpecificWeapon" })
    UI.AddDropdown({ tab = T, title = "Tên Tool cụ thể (trong Bag/Char)", key = "SelectedTool",
        items = function() return Combat.ToolNames() end })
    UI.AddSlider({ tab = T, title = "Tốc độ bay (TweenSpeed)", key = "TweenSpeed", min = 60, max = 1000 })
    UI.AddToggle({ tab = T, title = "Dịch chuyển tức thờ (Instant TP khi farm)", key = "InstantTP",
        desc = "Không dùng Tween, dịch chuyển thẳng tới điểm (nhanh nhưng dễ bị quái đánh nếu hạ Height)." })
    UI.AddToggle({ tab = T, title = "Fast M1 Attack (đánh đều bằng tool + chuột trái)", key = "FastAttack" })
    UI.AddSlider({ tab = T, title = "Khoảng cách giữa các nhát đánh (s)", key = "AttackDelay", min = 0.05, max = 1.5, decimals = 2, step = 0.05 })
    UI.AddToggle({ tab = T, title = "Tự xoay Skill Z/X/C/V khi đánh", key = "AutoSkills",
        desc = "Dùng VirtualInputManager (guard pcall) và thả phím sau 0.06s." })
    UI.AddToggle({ tab = T, title = "Skill Z", key = "SkillZ" })
    UI.AddToggle({ tab = T, title = "Skill X", key = "SkillX" })
    UI.AddToggle({ tab = T, title = "Skill C", key = "SkillC" })
    UI.AddToggle({ tab = T, title = "Skill V", key = "SkillV" })
    UI.AddSlider({ tab = T, title = "Cooldown xoay skill (s)", key = "SkillDelay", min = 0.3, max = 15, decimals = 1 })

    UI.AddSection(tab, "An toàn & Haki khi farm")
    UI.AddToggle({ tab = T, title = "Safe Mode (máu thấp bay cao hồi máu)", key = "SafeMode" })
    UI.AddSlider({ tab = T, title = "% máu kích hoạt Safe Mode", key = "SafeHP", min = 10, max = 80 })
    UI.AddSlider({ tab = T, title = "Độ bay lên khi hồi máu Safe Mode (SafeHeight)", key = "SafeHeight", min = 100, max = 2000 })
    UI.AddToggle({ tab = T, title = "Avoid Players (né ngườI chơi lạ gần đó)", key = "AvoidPlayers" })
    UI.AddToggle({ tab = T, title = "Bỏ qua ngườI chơi cùng Team (khi tránh)", key = "AvoidSameTeam" })
    UI.AddSlider({ tab = T, title = "Phạm vi tránh ngườI chơi", key = "AvoidRange", min = 50, max = 3000 })
    UI.AddToggle({ tab = T, title = "Auto Buso Haki (kiểm tra có Buso trước khi bật)", key = "AutoBuso" })
    UI.AddToggle({ tab = T, title = "Tự qua Sea mới khi Lv đủ (700 / 1500)", key = "AutoSeaTravel" })
    UI.AddToggle({ tab = T, title = "Tự đi xuống Submerged khi farm Lv 2600+", key = "AutoSubmergedTravel" })
    UI.AddToggle({ tab = T, title = "Auto Kill Aura (đánh quái gần, không di chuyển)", key = "AutoKillAura",
        desc = "Chế độ phụ độc lập: có thể dùng kèm chủ động giữ vị trí, không xung đột farm mode." })
end

TabBuilders["Boss & Mastery"] = function(tab)
    local T = "Boss & Mastery"
    UI.AddSection(tab, "Auto Boss (BossList 3 Sea, kể cả tên mới Sea 1 Update 30)")
    UI.AddToggle({ tab = T, title = "Bật Auto Boss", key = "AutoBoss" })
    UI.AddDropdown({ tab = T, title = "Chọn Boss (mặc định theo Sea hiện tại)", key = "Boss",
        desc = "Mở dropdown để xem boss thuộc Sea bạn đang đứng. Khi bật AutoBoss ở Sea khác, hub tự chuyển boss đầu danh sách.",
        items = function() return Data.BossList[QuestSys.SeaNum()] or Data.BossList[1] end, maxShow = 6 })
    UI.AddToggle({ tab = T, title = "Thử nhận Quest Boss (chỉ quest có thật)", key = "BossQuest",
        desc = "Chỉ StartQuest nếu module Quests hiện tại thực sự có Task boss đó; không đoán mò ID quest mới." })
    UI.AddToggle({ tab = T, title = "Boss không có thì tự Hop Server", key = "HopBossMissing",
        desc = "Chỉ chuyển server khi thiếu boss và đã qua thờI gian chờ dưới đây." })
    UI.AddSlider({ tab = T, title = "Chờ spawn Boss trước khi Hop (s)", key = "BossHopDelay", min = 5, max = 600 })

    UI.AddSection(tab, "Auto Mastery (Weaken hoặc Direct)")
    UI.AddToggle({ tab = T, title = "Bật Auto Mastery", key = "AutoMastery" })
    UI.AddDropdown({ tab = T, title = "Cách farm Mastery", key = "MasteryMode", items = Choices.MasteryMode,
        noRefresh = true, desc = "Weaken = dùng vũ khí hỗ trợ đánh xuống mốc HP rồi đổi vũ khí cần mastery để kết liễu." })
    UI.AddDropdown({ tab = T, title = "Loại vũ khí cần Mastery (MasteryCat)", key = "MasteryCat", items = Choices.MasteryCat, noRefresh = true })
    UI.AddDropdown({ tab = T, title = "Vũ khí hỗ trợ đánh yếu (SupportCat)", key = "SupportCat", items = Choices.SupportCat, noRefresh = true })
    UI.AddSlider({ tab = T, title = "% Máu quái để đổi vũ khí kết liễu", key = "HealthSwitch", min = 5, max = 90 })
    UI.AddToggle({ tab = T, title = "Dùng skill vũ khí Mastery khi kết liễu", key = "MasterySkills" })
    UI.AddDropdown({ tab = T, title = "Mob farm Mastery", key = "MasteryMob",
        items = function() return QuestSys.MobNames(QuestSys.SeaNum(), true) end, maxShow = 6 })
    UI.AddDropdown({ tab = T, title = "Tool Mastery cụ thể (hoặc Auto)", key = "MasteryTool",
        items = function() local l = { "Auto" } for _, n in ipairs(Combat.ToolNames()) do l[#l + 1] = n end return l end })
    UI.AddSlider({ tab = T, title = "Mục tiêu Mastery (0 = không giới hạn)", key = "MasteryTarget", min = 0, max = 600 })
    UI.AddButton({ tab = T, title = "Đọc Mastery của Tool trong tay -> Log", fn = function()
        local t = Combat.CurrentTool()
        if t then
            local lv = Combat.MasteryLevel(t)
            SetStatus("Tool " .. t.Name .. " (" .. Combat.ToolTipOf(t) .. ") -> Mastery: " .. tostring(lv or "không đọc được"))
            AddLog("Tool " .. t.Name .. " mastery=" .. tostring(lv))
        else
            SetStatus("Bạn chưa cầm Tool nào trong tay.", true)
        end
    end })

    UI.AddSection(tab, "Chuỗi Farm (Sequence Farm)")
    UI.AddToggle({ tab = T, title = "Bật Auto Sequence (farm theo chuỗi mob)", key = "AutoSequence" })
    UI.AddDropdown({ tab = T, title = "Preset chuỗi", key = "SequencePreset",
        items = function()
            local l = {}
            for _, p in ipairs(Data.SequencePresets) do l[#l + 1] = p.label end
            l[#l + 1] = "Custom"
            return l
        end, noRefresh = true, maxShow = 6 })
    UI.AddInput({ tab = T, title = "Chuỗi Custom (cách nhau dấu phẩy)", key = "SequenceCustom",
        placeholder = "Ví dụ: Swan Pirate,Jeremy" })
    UI.AddToggle({ tab = T, title = "Lặp lại chuỗi sau khi xong vòng cuối", key = "SequenceCycle" })
    UI.AddSlider({ tab = T, title = "ThờI gian tối đa mỗi bước (s)", key = "SequenceStepTime", min = 30, max = 3600 })
end

TabBuilders["Fruits & Items"] = function(tab)
    local T = "Fruits & Items"
    UI.AddSection(tab, "Fruit trên sân / nhận tự động")
    UI.AddToggle({ tab = T, title = "Auto Nhặt Fruit rơi trên map (farm mode)", key = "AutoFruitDrop",
        desc = "Bay tới model fruit (Flame-Flame, Kitsune-Kitsune, ...) và bấm ProximityPrompt / chạm." })
    UI.AddToggle({ tab = T, title = "Báo khi có Fruit hiếm xuất hiện", key = "FruitNotify",
        desc = "Kiểm tra Dragon / Kitsune / Yeti / Gas / T-Rex và ghi log + dòng trạng thái." })

    UI.AddSection(tab, "Cất / Lấy Fruit trong Inventory")
    UI.AddToggle({ tab = T, title = "Auto Store Fruit vật lý trong Bag", key = "AutoStoreFruit",
        desc = "Chỉ cất tool fruit vật lý có OriginalName / EatRemote; không đụng tool Mastery đang trang bị." })
    UI.AddButton({ tab = T, title = "Store TẤT CẢ Fruit vật lý trong Bag ngay", color = UITheme.Accent, fn = function()
        Items.StoreAll(true)
    end })
    UI.AddButton({ tab = T, title = "Làm mới danh sách Fruit đã cất (GetFruits)", fn = function()
        local l, ok = Items.RefreshStoredCache()
        if ok then
            AddLog("Inventory fruit: " .. tostring(#l) .. " loại.")
            SetStatus("Lấy thành công " .. tostring(#l) .. " loại fruit từ Inventory -> chọn ở dropdown dưới.")
        else
            SetStatus("GetFruits không trả về danh sách trên bản game hiện tại (remote đổi tên?).", true)
        end
    end })
    UI.AddDropdown({ tab = T, title = "Fruit đã cất (bấm ↻ để tải từ server)", key = "StoredFruitSel",
        items = function(fr) return Items.StoredChoices(fr and true or false) end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Lấy ra Fruit đã chọn vào Bag (TakeFruit)", fn = function()
        Items.TakeStored(Config.StoredFruitSel)
    end })
    UI.AddButton({ tab = T, title = "Bắt buộc làm mới Cache Inventory Fruit", fn = function()
        Items.StoredChoices(true)
        SetStatus("Đã gọi GetFruits làm mới cache.")
    end })

    UI.AddSection(tab, "Ăn Fruit vật lý trong túi")
    UI.AddDropdown({ tab = T, title = "Fruit vật lý trong Bag", key = "BagFruitSel",
        items = function() return Items.BagFruitChoices() end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Ăn Fruit đã chọn ở trên", color = UITheme.Orange, fn = function()
        Items.EatSelectedFromBag(Config.BagFruitSel)
    end })

    UI.AddSection(tab, "Mua Fruit & Random Gacha (Best-effort)")
    UI.AddDropdown({ tab = T, title = "Chọn Fruit muốn mua (X-X)", key = "FruitBuyName",
        items = Items.FruitNames, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Mua Fruit đã chọn (BuyBloxFruit)", fn = function()
        Items.BuySpecificFruit(Config.FruitBuyName)
    end })
    UI.AddInput({ tab = T, title = "Nhập tên Fruit tự do để mua", key = "FruitBuyName",
        placeholder = "Kitsune-Kitsune", buttonText = "Mua", onButton = function(txt)
            Items.BuySpecificFruit(txt)
        end })
    UI.AddToggle({ tab = T, title = "Auto Random Fruit theo chu kỳ (chậm, giữ cooldown)", key = "AutoRandomFruit",
        desc = "Mặc định 7200 giây (2 giờ cooldown random trong game). Chỉ bật nếu bạn muốn tự gọi Gacha định kỳ." })
    UI.AddSlider({ tab = T, title = "Chu kỳ Random Fruit (s)", key = "RandomFruitDelay", min = 10, max = 7300 })
    UI.AddButton({ tab = T, title = "Random Fruit 1 lần ngay (Gacha best-effort)", color = UITheme.Orange, fn = function()
        Items.BuyRandomFruit(true)
    end })
end

TabBuilders["Stats & Race"] = function(tab)
    local T = "Stats & Race"
    UI.AddSection(tab, "Auto cộng chỉ số (CommF_ AddPoint)",
        "Cộng tự động các ô được bật khi bạn còn Points. StatCap giới hạn điểm tối đa mỗi chỉ số.")
    UI.AddToggle({ tab = T, title = "Auto Melee", key = "StatMelee" })
    UI.AddToggle({ tab = T, title = "Auto Defense (HP)", key = "StatDefense" })
    UI.AddToggle({ tab = T, title = "Auto Sword", key = "StatSword" })
    UI.AddToggle({ tab = T, title = "Auto Gun", key = "StatGun" })
    UI.AddToggle({ tab = T, title = "Auto Demon Fruit (Fruit stat)", key = "StatFruit" })
    UI.AddSlider({ tab = T, title = "Trần điểm mỗi chỉ số (StatCap)", key = "StatCap", min = 100, max = 3000 })
    UI.AddSlider({ tab = T, title = "Số điểm mỗi lần gửi (batch)", key = "StatBatch", min = 1, max = 500 })
    UI.AddButton({ tab = T, title = "Hoàn trả điểm (Refund Stats - bấm 2 lần)", color = UITheme.DarkRed,
        confirm = true, desc = "Best-effort: thử CommF_ RefundStats/ResetStats. Một số bản game yêu cầu Robux.",
        fn = function() Shop.RefundStats() end })

    UI.AddSection(tab, "Team / Tộc")
    UI.AddDropdown({ tab = T, title = "Chọn Team muốn vào", key = "TeamChoice", items = Choices.TeamChoice, noRefresh = true })
    UI.AddToggle({ tab = T, title = "Tự vào Team đã chọn (AutoTeam)", key = "AutoTeam",
        desc = "Bấm bật sẽ vào Team đang chọn ngay; sau đó tự vào Team này khi nhân vật chưa thuộc team nào." })
    UI.AddButton({ tab = T, title = "Đổi sang Team đã chọn (SetTeam)", fn = function()
        Shop.SetTeam(Config.TeamChoice)
    end })
    UI.AddButton({ tab = T, title = "Tham gia Marines", fn = function() Shop.SetTeam("Marines") end })
    UI.AddButton({ tab = T, title = "Tham gia Pirates", fn = function() Shop.SetTeam("Pirates") end })
    UI.AddToggle({ tab = T, title = "Tự SetSpawnPoint định kỳ khi đứng yên", key = "SetSpawnAuto",
        desc = "Tạm tắt nếu muốn giữ điểm hồi sinh cũ. Dùng nút dưới để đặt ngay 1 lần.", get = function() return HUB.SetSpawnAuto or false end,
        set = function(v) HUB.SetSpawnAuto = v and true or false SetStatus("Tự SetSpawn: " .. tostring(v)) end })
    UI.AddButton({ tab = T, title = "SetSpawnPoint tại vị trí hiện tại ngay", fn = function()
        local ok = QuestSys.SetSpawnPoint()
        SetStatus("SetSpawnPoint: " .. tostring(ok))
    end })
end

TabBuilders["Raid & Sea"] = function(tab)
    local T = "Raid & Sea"
    UI.AddSection(tab, "Auto Raid (Microchip / Island Enemies)",
        "Một số bản Update đổi remote raid -> các lệnh buy/select/start đều gọi best-effort trong pcall.")
    UI.AddToggle({ tab = T, title = "Bật Auto Raid", key = "AutoRaid" })
    UI.AddDropdown({ tab = T, title = "Chọn Chip / Đền vật", key = "RaidChip",
        items = Data.DungeonTables, noRefresh = true, maxShow = 6 })
    UI.AddInput({ tab = T, title = "Nhập tên Chip tùy ý (nếu không có trong list)", key = "RaidChip",
        placeholder = "Ví dụ: Flame hoặc Human: Buddha", buttonText = "Áp dụng", onSubmit = function(txt)
            SetStatus("RaidChip = " .. txt)
        end })
    UI.AddToggle({ tab = T, title = "Tự mua chip khi chưa có (thiếu chip thì thử RaidsNpc Buy)", key = "AutoBuyChip",
        desc = "Mặc định TẮT để tránh tốn Beli/Fragments ngoài ý muốn. Đảm bảo bạn đủ tài nguyên & điều kiện level." })
    UI.AddToggle({ tab = T, title = "Tự gọi Awaken theo chu kỳ (mỗi 20s, best-effort)", key = "AutoAwaken",
        desc = "Gọi CommF_ Awakener/Awaken trong pcall mỗi 20 giây (mặc định TẮT vì có thể tốn Fragments)." })
    UI.AddSlider({ tab = T, title = "Dừng Raid khi đạt số Fragments này (0=tắt)", key = "RaidStopFrag", min = 0, max = 1000000 })
    UI.AddButton({ tab = T, title = "Chọn Chip thủ công ngay (Select Chip)", fn = function()
        Farm.st.lastChipTry = 0
        Farm.SelectOrBuyChip(true)
        SetStatus("Đã gửi Select Chip: " .. tostring(Config.RaidChip))
    end })
    UI.AddButton({ tab = T, title = "Bắt đầu Raid thủ công (Start)", color = UITheme.Accent, fn = function()
        Shop.StartRaidButton()
    end })
    UI.AddButton({ tab = T, title = "Awaken thủ công (Awakener / Awaken - best-effort)", fn = function()
        Items.AwakenOnce(true)
    end })
    UI.AddButton({ tab = T, title = "Tới Mysterious Scientist mua Basic Chip", fn = function()
        Shop.BuyBasicChipAtNpc()
    end })
    UI.AddButton({ tab = T, title = "Mua Law Microchip (BlackbeardReward 2)", fn = function()
        Shop.LawChip()
    end })

    UI.AddSection(tab, "Sea Events (SeaBeast, Leviathan, Shark...)")
    UI.AddToggle({ tab = T, title = "Bật Auto Sea Event", key = "AutoSeaEvent" })
    UI.AddDropdown({ tab = T, title = "Loại Sea Event", key = "SeaEventType", items = Data.SeaEventTypes, noRefresh = true })
    UI.AddSlider({ tab = T, title = "Độ cao lơ lửng trên Sea Beast (s)", key = "SeaHeight", min = 20, max = 500 })
    UI.AddToggle({ tab = T, title = "Tự Hop server khi không tìm thấy Sea Event", key = "HopSeaEvent" })
    UI.AddSlider({ tab = T, title = "ThờI gian chờ trước khi Hop Sea (s)", key = "SeaEventHopDelay", min = 15, max = 900 })

    UI.AddSection(tab, "Di chuyển qua lại giữa 3 Sea & Submerged")
    UI.AddButton({ tab = T, title = "Đi tới Sea 1 (TravelMain)", fn = function() Move.TravelToSea(1) end })
    UI.AddButton({ tab = T, title = "Đi tới Sea 2 (TravelDressrosa)", fn = function() Move.TravelToSea(2) end })
    UI.AddButton({ tab = T, title = "Đi tới Sea 3 (TravelZou)", fn = function() Move.TravelToSea(3) end })
    UI.AddButton({ tab = T, title = "Đi xuống Submerged Island (SubmarineWorkerSpeak)", color = UITheme.Accent,
        desc = "Đường dẫn RS.Modules.Net.RF/SubmarineWorkerSpeak -> TravelToSubmergedIsland (guard pcall, cooldown 15s).",
        fn = function() task.spawn(function() Move.GoSubmerged() end) end })
end

TabBuilders["Player & Move"] = function(tab)
    local T = "Player & Move"
    UI.AddSection(tab, "Điều khiển nhân vật")
    UI.AddSlider({ tab = T, title = "Tốc độ chạy (WalkSpeed)", key = "WalkSpeed", min = 16, max = 300 })
    UI.AddToggle({ tab = T, title = "Bật chỉnh WalkSpeed", key = "WalkSpeedOn" })
    UI.AddSlider({ tab = T, title = "Độ cao nhảy (JumpPower)", key = "JumpPower", min = 40, max = 400 })
    UI.AddToggle({ tab = T, title = "Bật chỉnh JumpPower", key = "JumpPowerOn" })
    UI.AddToggle({ tab = T, title = "Infinite Jump (nhảy không giới hạn)", key = "InfJump" })
    UI.AddToggle({ tab = T, title = "Infinite Energy (best-effort)", key = "InfiniteEnergy" })
    UI.AddToggle({ tab = T, title = "Noclip liên tục (xuyên tường khi di chuyển tay)", key = "Noclip",
        desc = "Noclip của farm chỉ bật khi đang bay tới quái và tự tắt khi dừng. Mục này là bật tay liên tục." })
    UI.AddToggle({ tab = T, title = "Fly (bay bằng W/A/S/D/Space, giữ độ cao khi không bấm)", key = "Fly",
        desc = "Chỉ hoạt động khi đang KHÔNG bật chế độ farm (tránh tranh vị trí). Tắt khi bấm Stop All." })
    UI.AddSlider({ tab = T, title = "Tốc độ Fly", key = "FlySpeed", min = 20, max = 350 })

    UI.AddSection(tab, "Dịch chuyển tới Đảo / Vị trí đặc biệt / Entrance")
    UI.AddDropdown({ tab = T, title = "Đảo (từ _WorldOrigin.Locations + bảng tọa độ)", key = "IslandSel",
        items = function() return PlayerMod.IslandNames() end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Dịch chuyển tới Đảo đã chọn", color = UITheme.Accent, fn = function()
        local p = PlayerMod.IslandPos(Config.IslandSel)
        if p then Move.ManualTeleport(p + Vector3.new(0, 8, 0))
        else SetStatus("Không tìm thấy tọa độ đảo này trong map hiện tại.", true) end
    end })
    UI.AddDropdown({ tab = T, title = "Vị trí đặc biệt (Mansion, Castle, Temple, Tiki...)", key = "SpecialSel",
        items = function() return PlayerMod.SpecialChoices() end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Dịch chuyển tới Vị trí đặc biệt", fn = function()
        local s = PlayerMod.SpecialSpot(Config.SpecialSel)
        if s then
            local p = s.pos or (s.cf and s.cf.Position)
            Move.ManualTeleport(p + Vector3.new(0, 6, 0))
        end
    end })
    UI.AddDropdown({ tab = T, title = "Entrance (cổng đi vùng đặc biệt theo Sea)", key = "EntSel",
        get = function() return HUB.EntSelName or "(chọn số cổng)" end,
        set = function(v) HUB.EntSelName = v end, noRefresh = true,
        items = function()
            local l = {}
            for i, v in ipairs(Data.Entrances[QuestSys.SeaNum()] or {}) do
                l[#l + 1] = "Cổng " .. i .. " (" .. math.floor(v.X) .. ", " .. math.floor(v.Y) .. ", " .. math.floor(v.Z) .. ")"
            end
            if #l == 0 then l[1] = "(không có)" end
            return l
        end })
    UI.AddButton({ tab = T, title = "Bay tới vị trí Entrance (đã chọn)", fn = function()
        local list = Data.Entrances[QuestSys.SeaNum()] or {}
        local idx = tonumber(tostring(HUB.EntSelName or ""):match("Cổng (%d+)")) or 1
        local p = list[idx]
        if p then Move.ManualTeleport(p) else SetStatus("Chọn một cổng trong dropdown trước.", true) end
    end })
    UI.AddButton({ tab = T, title = "Gọi requestEntrance (Remote cổng vùng đặc biệt)", fn = function()
        local list = Data.Entrances[QuestSys.SeaNum()] or {}
        local idx = tonumber(tostring(HUB.EntSelName or ""):match("Cổng (%d+)")) or 1
        local p = list[idx]
        if p then
            local ok = Move.RequestEntrance(p)
            SetStatus("requestEntrance cổng " .. idx .. ": " .. tostring(ok))
        end
    end })

    UI.AddSection(tab, "Dịch chuyển tới NPC / Player khác")
    UI.AddDropdown({ tab = T, title = "Chọn NPC (NPCs / GuideModule)", key = "NpcSel",
        items = function() return PlayerMod.NpcChoices() end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Dịch chuyển tới NPC đã chọn", fn = function()
        local p = QuestSys.FindNpcPos(Config.NpcSel)
        if p then Move.ManualTeleport(p + Vector3.new(0, 4, 6))
        else SetStatus("Không thấy NPC '" .. tostring(Config.NpcSel) .. "' trong server này.", true) end
    end })
    UI.AddDropdown({ tab = T, title = "Chọn Player", key = "PlayerSel",
        items = function() return PlayerMod.PlayerChoices() end, maxShow = 6 })
    UI.AddButton({ tab = T, title = "Dịch chuyển tới Player đã chọn", fn = function()
        local p = PlayerMod.PlayerPos(Config.PlayerSel)
        if p then Move.ManualTeleport(p + Vector3.new(0, 5, 4))
        else SetStatus("Player không ở trong server hoặc đã hồi sinh.", true) end
    end })

    UI.AddSection(tab, "Tọa độ XYZ & Địa điểm đã lưu")
    UI.AddInput({ tab = T, title = "Tọa độ tùy ý (x, y, z)", key = "CustomXYZ",
        placeholder = "Ví dụ: 1059, 20, 1550", buttonText = "Bay tới", onButton = function(txt)
            local v = PlayerMod.ParseXYZ(txt)
            if v then Move.ManualTeleport(v) else SetStatus("Sai định dạng XYZ (cần 3 số cách nhau dấu phẩy).", true) end
        end })
    UI.AddButton({ tab = T, title = "Lưu vị trí đang đứng vào danh sách phiên", fn = function()
        local _, r = Util.CharAlive()
        if r then
            local spot = { name = "Điểm " .. tostring(#HUB.SavedSpots + 1), pos = r.Position }
            HUB.SavedSpots[#HUB.SavedSpots + 1] = spot
            UI.SelectedSavedSpot = spot
            SetStatus("Đã lưu '" .. spot.name .. "' tại " .. tostring(math.floor(r.Position.X)) .. "," .. tostring(math.floor(r.Position.Y)) .. "," .. tostring(math.floor(r.Position.Z)))
        end
    end })
    UI.AddDropdown({ tab = T, title = "Chọn điểm đã lưu (phiên)", key = "SavedSpotDummy",
        items = function()
            local l = {}
            for _, s in ipairs(HUB.SavedSpots) do l[#l + 1] = s.name end
            return #l > 0 and l or { "(chưa lưu điểm nào)" }
        end, get = function() return (UI.SelectedSavedSpot and UI.SelectedSavedSpot.name) or "(chưa chọn)" end,
        set = function(v)
            for _, s in ipairs(HUB.SavedSpots) do if s.name == v then UI.SelectedSavedSpot = s end end
        end })
    UI.AddButton({ tab = T, title = "Bay tới điểm đã lưu đang chọn", fn = function()
        if UI.SelectedSavedSpot and UI.SelectedSavedSpot.pos then Move.ManualTeleport(UI.SelectedSavedSpot.pos)
        else SetStatus("Hãy bấm 'Lưu vị trí đang đứng' trước.", true) end
    end })

    UI.AddSection(tab, "Haki & Khác")
    UI.AddButton({ tab = T, title = "Bật Buso Haki 1 lần", fn = function()
        local ok = Combat.BusoOnce()
        SetStatus("Buso Haki: " .. tostring(ok))
    end })
    UI.AddButton({ tab = T, title = "Bật Observation (Ken Haki - best-effort)", fn = function()
        local ok = Combat.ObservationOnce()
        SetStatus("Ken Haki: " .. tostring(ok))
    end })
    UI.AddButton({ tab = T, title = "Hop sang Server mới ngay (chọn server ít ngườI)", color = UITheme.Orange, fn = function()
        Items.ServerHop("Manual button", true)
    end })
    UI.AddToggle({ tab = T, title = "Tự Hop định kỳ (mỗi N phút)", key = "AutoHop" })
    UI.AddSlider({ tab = T, title = "ThờI gian giữa các lần AutoHop (phút)", key = "AutoHopMinutes", min = 1, max = 120 })
    UI.AddSlider({ tab = T, title = "Giới hạn số ngườI tối đa của server muốn vào", key = "HopMaxPlayers", min = 1, max = 100 })
end

TabBuilders["ESP & Visual"] = function(tab)
    local T = "ESP & Visual"
    UI.AddSection(tab, "ESP (đuổi theo Billboard, AlwaysOnTop qua tường, tự dọn sạch)")
    UI.AddToggle({ tab = T, title = "ESP Mob (tên + % HP + khoảng cách)", key = "MobESP" })
    UI.AddToggle({ tab = T, title = "ESP Player (tên + khoảng cách)", key = "PlayerESP" })
    UI.AddToggle({ tab = T, title = "ESP Chest (rương)", key = "ChestESP" })
    UI.AddToggle({ tab = T, title = "ESP Fruit trên mặt đất", key = "FruitESP" })
    UI.AddSlider({ tab = T, title = "Tầm hiển thị ESP (studs)", key = "ESPRange", min = 100, max = 10000 })
    UI.AddButton({ tab = T, title = "Tắt ngay mọi ESP & dọn nhãn", fn = function()
        API.Set("MobESP", false)
        API.Set("PlayerESP", false)
        API.Set("ChestESP", false)
        API.Set("FruitESP", false)
        Vis.RefreshESP()
    end })

    UI.AddSection(tab, "FPS / Đồ họa nhẹ máy")
    UI.AddToggle({ tab = T, title = "FullBright (sáng rõ ban đêm & hang động)", key = "FullBright" })
    UI.AddToggle({ tab = T, title = "Low CPU / FPS Mode (tắt bóng đổ, cỏ Terrain, quality thấp)", key = "LowCpu",
        desc = "Khi tắt sẽ trả lại cài đặt ánh sáng chính xác như trước khi bật." })
    UI.AddToggle({ tab = T, title = "Anti-AFK (chống bị kick khi idle 20 phút)", key = "AntiAFK" })

    UI.AddSection(tab, "Moon Texture (theo Sky của từng Sea)")
    UI.AddInput({ tab = T, title = "Nhập ID ảnh Texture mặt trăng (chỉ số hoặc rbxassetid://)", key = "MoonTex",
        placeholder = "Ví dụ: 123456789", buttonText = "Áp dụng", onButton = function(txt)
            API.Set("MoonTex", txt)
            Vis.ApplyMoonTex(txt)
        end })
    UI.AddButton({ tab = T, title = "Chỉnh ClockTime = 0 (trờI đêm trăng tròn)", fn = function() Vis.FullMoonNight() end })
    UI.AddButton({ tab = T, title = "Khôi phục MoonTexture & Sky gốc", fn = function() Vis.RestoreMoon() end })
end

TabBuilders["Shop & Misc"] = function(tab)
    local T = "Shop & Misc"
    UI.AddSection(tab, "Shop & Vật phẩm (best-effort, trong pcall)",
        "Lưu ý: các remote mua hàng/quest phụ thuộc vào bản Update game hiện tại.")
    UI.AddButton({ tab = T, title = "Mua Buso Haki tại Shop (BuyHaki)", fn = function() Shop.BuyBuso() end })
    UI.AddButton({ tab = T, title = "Bật Buso Haki (không mua mới)", fn = function() Combat.BusoOnce() end })
    UI.AddButton({ tab = T, title = "Bật Ken / Observation Haki", fn = function() Combat.ObservationOnce() end })
    UI.AddButton({ tab = T, title = "Abandon Quest hiện tại (bấm 2 lần, chủ động)", color = UITheme.DarkRed,
        confirm = true, fn = function()
            local ok = QuestSys.Abandon(true)
            SetStatus("AbandonQuest thủ công: " .. tostring(ok))
        end })
    UI.AddToggle({ tab = T, title = "Cho phép script tự bỏ Quest lạ khi AutoLevel chuyển mob", key = "AutoAbandonOther",
        desc = "Mặc định TẮT. Hub mặc định chỉ gọi StartQuest (game tự thay quest cũ), không bỏ quest tay của bạn." })
    UI.AddButton({ tab = T, title = "SetLastSpawnPoint (mốc hồi sinh gần nhất)", fn = function()
        local ok = QuestSys.SetLastSpawnPoint()
        SetStatus("SetLastSpawnPoint: " .. tostring(ok))
    end })
    UI.AddButton({ tab = T, title = "Làm mới danh sách Mob (đọc lại EnemySpawns & Quests)", fn = function()
        QuestSys.RowsForSea(QuestSys.SeaNum(), true)
        SetStatus("Đã làm mới cache Quests / Mob của Sea " .. QuestSys.SeaNum())
    end })
end

TabBuilders["Cài đặt & Log"] = function(tab)
    local T = "Cài đặt & Log"
    UI.AddSection(tab, "Phím tắt & Cấu hình")
    UI.AddDropdown({ tab = T, title = "Phím ẩn/hiện Menu", key = "UIKeyName",
        items = { "RightShift", "RightControl", "LeftAlt", "RightAlt", "F1", "K", "H" }, noRefresh = true })
    UI.AddToggle({ tab = T, title = "In log thông thường ra F9 Console (PrintLogs)", key = "PrintLogs" })
    UI.AddToggle({ tab = T, title = "Tự lưu config sau khi đổi cài đặt (3s)", key = "AutoSave" })
    UI.AddButton({ tab = T, title = "Lưu Config ngay bây giờ", color = UITheme.Accent, fn = function() UI.SaveConfig(true) end })
    UI.AddButton({ tab = T, title = "Nạp Config đã lưu", fn = function() UI.LoadConfig(true) end })
    UI.AddButton({ tab = T, title = "Khôi phục mặc định cài đặt (không bật farm)", confirm = true, fn = function() UI.ResetConfig() end })

    UI.AddSection(tab, "Nhật ký hoạt động (gần nhất)")
    local p = UI.Pages[T]
    local box = UIMake("Frame", {
        Size = UDim2.new(1, -14, 0, 210), BackgroundColor3 = Color3.fromRGB(8, 15, 28), BorderSizePixel = 0,
    }, p)
    UIFindOrAddCorner(box, 8)
    local logStroke = UIAddStroke(box)
    logStroke.Color = UITheme.Stroke
    logStroke.Transparency = 0.35
    local lbl = UIMake("TextLabel", {
        Size = UDim2.new(1, -14, 1, -10), Position = UDim2.new(0, 7, 0, 5),
        BackgroundTransparency = 1, Text = "(chưa có log)", TextColor3 = UITheme.Text,
        TextSize = 11, Font = Enum.Font.Code, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, box)
    UI.LogViewLabel = lbl
    UI.AllCtrls[#UI.AllCtrls + 1] = {
        tab = T, title = "Log box", searchText = "log nhat ky", holder = box, page = p, order = #UI.AllCtrls + 1,
    }
    UI.CtrlByFrame[box] = UI.AllCtrls[#UI.AllCtrls]

    UI.AddButton({ tab = T, title = "Copy log vào Clipboard (nếu executor hỗ trợ)", fn = function()
        local txt = table.concat(HUB.Logs, "\n")
        local ok = pcall(function()
            if type(setclipboard) == "function" then setclipboard(txt) return end
            error("no setclipboard")
        end)
        SetStatus(ok and "Đã copy log vào clipboard!" or "Executor không hỗ trợ setclipboard.", not ok)
    end })
    UI.AddButton({ tab = T, title = "Xóa log", fn = function() HUB.Logs = {} SetStatus("Đã xóa log.") end })

    UI.AddSection(tab, "Dọn sạch Script")
    UI.AddButton({ tab = T, title = "Unload Script (gỡ sạch UI, ESP, loop, hook)", color = UITheme.DarkRed, confirm = true,
        desc = "Phím End cũng dùng để unload ngay lập tức.", fn = function() API.Destroy() end })
end

function UI.SaveConfig(manual)
    local data = {}
    local skip = {}
    for _, k in ipairs(HUB.FarmKeys) do skip[k] = true end
    skip.AutoKillAura, skip.AutoRandomFruit, skip.WalkSpeedOn, skip.JumpPowerOn = true, true, true, true
    skip.Fly, skip.InfJump, skip.Noclip, skip.InfiniteEnergy, skip.AutoHop = true, true, true, true, true

    for k, v in pairs(Defaults) do
        if not skip[k] and Config[k] ~= nil then
            local t = type(v)
            if type(Config[k]) == t then data[k] = Config[k] end
        end
    end
    data._SavedSpots = {}
    for _, s in ipairs(HUB.SavedSpots) do
        if type(s.pos) == "userdata" or typeof(s.pos) == "Vector3" then
            local ok, x, y, z = pcall(function() return s.pos.X, s.pos.Y, s.pos.Z end)
            if ok then data._SavedSpots[#data._SavedSpots + 1] = { name = s.name, x = x, y = y, z = z } end
        end
    end

    local EnvG = (type(getgenv) == "function" and getgenv()) or _G
    EnvG.TechSavedConfig = data
    local wroteFile = false
    pcall(function()
        if type(writefile) == "function" and S.Http then
            local json = S.Http:JSONEncode(data)
            writefile("tech_config.json", json)
            wroteFile = true
        end
    end)
    HUB.DirtyConfig = false
    if manual or wroteFile then
        SetStatus(wroteFile and "Đã lưu config vào tech_config.json (và bộ nhớ phiên)." or "Đã lưu config tạm vào bộ nhớ phiên (executor thiếu writefile).")
        if manual then AddLog("SaveConfig ok (file=" .. tostring(wroteFile) .. ")") end
    end
    return true
end

function UI.LoadConfig(manual)
    local data = nil
    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and S.Http then
            local okF, yes = pcall(isfile, "tech_config.json")
            if okF and yes then
                local json = readfile("tech_config.json")
                local okJ, t = pcall(function() return S.Http:JSONDecode(json) end)
                if okJ and type(t) == "table" then data = t end
            end
        end
    end)
    if not data then
        local EnvG = (type(getgenv) == "function" and getgenv()) or _G
        if type(EnvG.TechSavedConfig) == "table" then data = EnvG.TechSavedConfig end
    end
    if not data then
        if manual then SetStatus("Chưa có config nào được lưu để nạp.", true) end
        return false
    end

    for _, k in ipairs(HUB.FarmKeys) do
        if Config[k] then API.Set(k, false) end
    end
    if Config.AutoKillAura then API.Set("AutoKillAura", false) end
    local clean = {}
    for k, v in pairs(data) do clean[k] = v end
    for _, k in ipairs(HUB.FarmKeys) do clean[k] = nil end
    clean.AutoKillAura, clean.AutoRandomFruit = nil, nil
    clean.WalkSpeedOn, clean.JumpPowerOn, clean.Fly, clean.Noclip = nil, nil, nil, nil
    clean.InfJump, clean.InfiniteEnergy, clean.AutoHop, clean.AutoTeam = nil, nil, nil, nil
    for k, v in pairs(clean) do
        if k ~= "_SavedSpots" and k ~= "MaterialMob" and Defaults[k] ~= nil and type(v) == type(Defaults[k]) then
            API.Set(k, v)
        end
    end
    if type(clean.MaterialMob) == type(Defaults.MaterialMob) then
        API.Set("MaterialMob", clean.MaterialMob)
    end
    if type(data._SavedSpots) == "table" then
        HUB.SavedSpots = {}
        for _, s in ipairs(data._SavedSpots) do
            if type(s) == "table" and tonumber(s.x) and tonumber(s.y) and tonumber(s.z) then
                local ok, p = pcall(function() return Vector3.new(tonumber(s.x), tonumber(s.y), tonumber(s.z)) end)
                if ok and p then HUB.SavedSpots[#HUB.SavedSpots + 1] = { name = tostring(s.name or "Spot"), pos = p } end
            end
        end
    end
    HUB.DirtyConfig = false
    SetStatus("Đã nạp config thành công (farm mặc định giữ TẮT để an toàn).")
    AddLog("LoadConfig thanh cong.")
    return true
end

function UI.ResetConfig()
    for k, v in pairs(Defaults) do
        if HUB.FarmModeByKey[k] then
            if Config[k] then API.Set(k, false) end
        elseif Defaults[k] ~= nil and type(v) == type(Defaults[k]) then
            API.Set(k, v)
        end
    end
    if Vis.ApplyLighting then Vis.ApplyLighting() end
    HUB.DirtyConfig = false
    SetStatus("Đã khôi phục mặc định (tất cả farm đang TẮT).")
end

function UI.BuildWindow()
    -- Parent CoreGui pcall, fallback PlayerGui.
    local parentGui = nil
    pcall(function()
        if S.CoreGui then
            local sg = Instance.new("ScreenGui")
            sg.Name = "TechHubGui"
            pcall(function() sg.ResetOnSpawn = false end)
            pcall(function() sg.IgnoreGuiInset = true end)
            sg.Parent = S.CoreGui
            parentGui = sg
        end
    end)
    if not parentGui then
        local sg = UIMake("ScreenGui", { Name = "TechHubGui", ResetOnSpawn = false }, nil)
        pcall(function() sg.IgnoreGuiInset = true end)
        local pg = plr:FindFirstChild("PlayerGui") or plr.PlayerGui
        sg.Parent = pg
        parentGui = sg
    end
    UI.ScreenGui = parentGui

    local HEADER_H = 46
    UI.HEADER_H = HEADER_H
    UI.LogoViews = {}
    local root = UIMake("Frame", {
        Name = "TechWindow", AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.new(0, 600, 0, 480), Position = UDim2.new(0.5, 0, 0.5, 0),
        BackgroundColor3 = UITheme.Bg, BorderSizePixel = 0, Active = true,
        ClipsDescendants = true,
    }, parentGui)
    UIFindOrAddCorner(root, 12)
    local rootStroke = UIAddStroke(root)
    rootStroke.Color = UITheme.Cyan
    rootStroke.Thickness = 1.5
    rootStroke.Transparency = 0.3
    UI.Gradient(root, Color3.fromRGB(16, 29, 52), Color3.fromRGB(8, 14, 26), 90)
    UI.Root = root
    UI.RootStroke = rootStroke
    UI.FullSize = root.Size

    -- Header bar neon 2 dong tieu de + avatar logo tron (keo di chuyen cua so).
    local header = UIMake("Frame", {
        Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundColor3 = Color3.fromRGB(15, 27, 46),
        BorderSizePixel = 0, ClipsDescendants = true,
    }, root)
    UI.Gradient(header, Color3.fromRGB(18, 38, 66), Color3.fromRGB(12, 22, 38), 0)

    local logoBox = UIMake("Frame", {
        Name = "HeaderLogoBox", Size = UDim2.new(0, 34, 0, 34), Position = UDim2.new(0, 9, 0.5, -17),
        BackgroundColor3 = Color3.fromRGB(14, 34, 60), BorderSizePixel = 0,
    }, header)
    UI.FullCircle(logoBox)
    local lgStroke = UIAddStroke(logoBox)
    lgStroke.Color = UITheme.Cyan
    lgStroke.Thickness = 1.5
    lgStroke.Transparency = 0.15
    UI.Gradient(logoBox, Color3.fromRGB(26, 76, 126), Color3.fromRGB(10, 26, 48), 45)

    local logoImg = UIMake("ImageLabel", {
        Name = "LogoImg", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1, ImageTransparency = 0, ScaleType = Enum.ScaleType.Fit,
        Visible = false, Active = false, BorderSizePixel = 0, ZIndex = 2,
    }, logoBox)
    UI.FullCircle(logoImg)
    local logoTxt = UIMake("TextLabel", {
        Name = "LogoFallbackT", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1, Text = "T", TextColor3 = Color3.fromRGB(196, 248, 255),
        TextSize = 24, Font = Enum.Font.GothamBold, BorderSizePixel = 0, ZIndex = 2,
    }, logoBox)
    UI.HeaderLogoBox = logoBox
    UI.HeaderLogoImg = logoImg
    UI.HeaderLogoText = logoTxt
    table.insert(UI.LogoViews, { img = logoImg, txt = logoTxt })

    UIMake("TextLabel", {
        Size = UDim2.new(0, 270, 0, 21), Position = UDim2.new(0, 52, 0, 5),
        BackgroundTransparency = 1, Text = "TECH  <font color='rgb(0,229,255)'>HUB</font>",
        RichText = true, TextColor3 = Color3.fromRGB(236, 250, 255), TextSize = 17, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    UIMake("TextLabel", {
        Size = UDim2.new(0, 260, 0, 13), Position = UDim2.new(0, 53, 0, 27),
        BackgroundTransparency = 1, Text = "NEON EDITION  •  BLOX FRUITS",
        TextColor3 = UITheme.Sub, TextSize = 10, Font = Enum.Font.SourceSansBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)

    UIMake("Frame", {
        Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2),
        BackgroundColor3 = UITheme.Accent, BackgroundTransparency = 0.45, BorderSizePixel = 0,
    }, header)
    local scanPulse = UIMake("Frame", {
        Name = "HeaderScan", Size = UDim2.new(0.24, 0, 0, 2), Position = UDim2.new(-0.3, 0, 1, -2),
        BackgroundColor3 = Color3.fromRGB(206, 252, 255), BackgroundTransparency = 0,
        BorderSizePixel = 0, ZIndex = 3,
    }, header)

    local function headBtn(txt, xOff, w, col, cb, hoverCol)
        local b = UIMake("TextButton", {
            Size = UDim2.new(0, w, 0, 26), Position = UDim2.new(1, xOff, 0.5, -13),
            BackgroundColor3 = col, Text = txt, TextColor3 = Color3.fromRGB(255, 255, 255),
            TextSize = 12, Font = Enum.Font.SourceSansBold, BorderSizePixel = 0, AutoButtonColor = false,
        }, header)
        UIFindOrAddCorner(b, 7)
        local hStroke = UIAddStroke(b)
        hStroke.Transparency = 0.55
        UI.BindHover(b, function()
            UI.Tween(b, 0.12, { BackgroundColor3 = hoverCol or col })
            hStroke.Color = UITheme.Cyan
            hStroke.Transparency = 0.2
        end, function()
            UI.Tween(b, 0.15, { BackgroundColor3 = col })
            hStroke.Color = UITheme.Stroke
            hStroke.Transparency = 0.55
        end)
        UIConn(b.MouseButton1Click, function() pcall(cb) end)
        return b
    end
    headBtn("X", -38, 28, Color3.fromRGB(124, 34, 52), function()
        root.Visible = false
        SetStatus("Đã ẩn cửa sổ (bấm nút T tròn ở cạnh màn hình hoặc phím " .. tostring(Config.UIKeyName) .. " để mở lại).")
    end, Color3.fromRGB(205, 54, 82))
    headBtn("—", -74, 30, UITheme.Panel2, function()
        UI.Minimized = not UI.Minimized
        if UI.Minimized then
            UI.Body.Size = UDim2.new(1, -16, 0, 0)
            UI.Body.Visible = false
            UI.StatusBar.Visible = false
            UI.InfoBar.Visible = false
            root.Size = UDim2.new(0, 600, 0, HEADER_H)
        else
            UI.Body.Visible = true
            UI.StatusBar.Visible = true
            UI.InfoBar.Visible = true
            root.Size = UI.FullSize
            UI.Body.Size = UI.BodyFullSize or UDim2.new(1, -16, 1, -208)
        end
    end, UITheme.HoverPanel)
    headBtn("STOP ALL", -180, 100, UITheme.DarkRed, UIStopAll, Color3.fromRGB(212, 52, 80))

    -- Kéo thả cửa sổ bằng chuột hoặc chạm tay.
    local dragging, dragStartPos, inputStart = false, nil, nil
    UIConn(header.InputBegan, function(input)
        local t = tostring(input.UserInputType)
        if t:find("MouseButton1") or t:find("Touch") then
            dragging = true
            dragStartPos = root.Position
            inputStart = input.Position
        end
    end)
    if S.UIS and S.UIS.InputChanged then
        UIConn(S.UIS.InputChanged, function(input)
            if not dragging or not inputStart then return end
            local t = tostring(input.UserInputType)
            if t:find("MouseMovement") or t:find("Touch") then
                local ok, dx, dy = pcall(function() return input.Position.X - inputStart.X, input.Position.Y - inputStart.Y end)
                if ok and dx and dy and dragStartPos then
                    root.Position = UDim2.new(dragStartPos.X.Scale, dragStartPos.X.Offset + dx, dragStartPos.Y.Scale, dragStartPos.Y.Offset + dy)
                end
            end
        end)
    end
    if S.UIS and S.UIS.InputEnded then
        UIConn(S.UIS.InputEnded, function(input)
            local t = tostring(input.UserInputType)
            if t:find("MouseButton1") or t:find("Touch") then dragging = false end
        end)
    end

    -- Thanh thông tin Lv / Beli / Fragments (co cham trang thai neon tho nhip).
    UI.InfoBar = UIMake("TextLabel", {
        Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 0, 50),
        BackgroundTransparency = 1, Text = "Lv ... | Beli ... | Fragments ... | Sea ...",
        TextColor3 = UITheme.Sub, TextSize = 12, Font = Enum.Font.SourceSansSemibold,
        TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0,
    }, root)
    UIMake("UIPadding", { PaddingLeft = UDim.new(0, 16) }, UI.InfoBar)
    local ibDot = UIMake("Frame", {
        Name = "InfoDot", Size = UDim2.new(0, 7, 0, 7), Position = UDim2.new(0, 3, 0.5, -3.5),
        BackgroundColor3 = UITheme.Cyan, BorderSizePixel = 0,
    }, UI.InfoBar)
    UI.FullCircle(ibDot)

    -- Thanh tim kiem chuc nang (vien phat sang cyan khi dang go).
    local sBox = UIMake("TextBox", {
        Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 0, 74),
        BackgroundColor3 = UITheme.Panel, TextColor3 = UITheme.Text,
        PlaceholderColor3 = UITheme.Sub, PlaceholderText = "🔍 Tìm chức năng... (vd: Boss, Mastery, Moon, Raid, Island)",
        Text = "", Font = Enum.Font.SourceSans, TextSize = 13, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0,
    }, root)
    UIFindOrAddCorner(sBox, 8)
    local sbStroke = UIAddStroke(sBox)
    sbStroke.Transparency = 0.35
    UIMake("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8) }, sBox)
    UIConn(sBox.Focused, function()
        sbStroke.Color = UITheme.Cyan
        sbStroke.Transparency = 0.05
    end)
    UI.SearchBox = sBox
    UIConn(sBox:GetPropertyChangedSignal("Text"), function()
        local txt = sBox.Text or ""
        UI.SearchText = txt
        if txt:gsub("%s+", "") == "" then UI.ClearSearch() else UI.DoSearch(txt) end
    end)
    UIConn(sBox.FocusLost, function()
        sbStroke.Color = UITheme.Stroke
        sbStroke.Transparency = 0.35
        local txt = sBox.Text or ""
        if txt:gsub("%s+", "") == "" then UI.ClearSearch() else UI.DoSearch(txt) end
    end)

    -- Lưới 5 cot x 2 hang cho 9 tab (khong can cuon ngang tren mobile).
    local tabGrid = UIMake("Frame", {
        Size = UDim2.new(1, -16, 0, 52), Position = UDim2.new(0, 8, 0, 106),
        BackgroundTransparency = 1,
    }, root)
    for i, name in ipairs(UI.TabNames) do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        local b = UIMake("TextButton", {
            Size = UDim2.new(0.2, -5, 0, 24),
            Position = UDim2.new(col * 0.2, 2, 0, row * 27),
            BackgroundColor3 = (i == 1) and UITheme.Accent or UITheme.TabIdle,
            Text = SHORT_TAB[name] or name, TextSize = 12,
            TextColor3 = (i == 1) and Color3.fromRGB(255, 255, 255) or UITheme.Sub,
            Font = Enum.Font.SourceSansBold, BorderSizePixel = 0, AutoButtonColor = false,
        }, tabGrid)
        UIFindOrAddCorner(b, 6)
        local glowBar = UIMake("Frame", {
            Name = "TabGlowBar", Size = UDim2.new(0.55, 0, 0, 2), Position = UDim2.new(0.225, 0, 1, -3),
            BackgroundColor3 = Color3.fromRGB(226, 253, 255), BorderSizePixel = 0,
            Visible = (i == 1),
        }, b)
        UIFindOrAddCorner(glowBar, 1)
        UIRegisterTabButton(name, b)
        UI.BindHover(b, function()
            local searching = (UI.Pages and UI.Pages["__Search"] and UI.Pages["__Search"].Visible) and true or false
            if name == UI.ActiveTab and not searching then return end
            UI.Tween(b, 0.12, { BackgroundColor3 = UITheme.TabHover })
            b.TextColor3 = UITheme.Text
        end, function()
            UI.TabStyle(name)
        end)
    end

    -- Body chứa các Page ScrollingFrame.
    UI.Body = UIMake("Frame", {
        Size = UDim2.new(1, -16, 1, -208), Position = UDim2.new(0, 8, 0, 162),
        BackgroundTransparency = 1, ClipsDescendants = true,
    }, root)
    UI.BodyFullSize = UI.Body.Size
    local allPageNames = {}
    for _, n in ipairs(UI.TabNames) do allPageNames[#allPageNames + 1] = n end
    allPageNames[#allPageNames + 1] = "__Search"
    for _, name in ipairs(allPageNames) do
        local pg = UIMake("ScrollingFrame", {
            Name = "Page_" .. name, Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 4, ScrollBarImageColor3 = UITheme.Cyan,
            CanvasSize = UDim2.new(0, 0, 0, 0), Visible = (name == "Auto Farm"),
        }, UI.Body)
        UI.Pages[name] = pg
    end

    -- Status bar luon hien thi o day cua so.
    UI.StatusBar = UIMake("TextLabel", {
        Size = UDim2.new(1, -20, 0, 42), Position = UDim2.new(0, 10, 1, -46),
        BackgroundColor3 = UITheme.Panel, TextColor3 = UITheme.Text,
        Text = "Trạng thái: Sẵn sàng", TextSize = 12, Font = Enum.Font.SourceSansSemibold,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0,
    }, root)
    UIFindOrAddCorner(UI.StatusBar, 8)
    local stBarStroke = UIAddStroke(UI.StatusBar)
    stBarStroke.Transparency = 0.35
    do
        local pad = UIMake("UIPadding", {
            PaddingLeft = UDim.new(0, 28), PaddingRight = UDim.new(0, 8),
        }, UI.StatusBar)
        local _ = pad
    end
    local stDot = UIMake("Frame", {
        Name = "StatusDot", Size = UDim2.new(0, 8, 0, 8), Position = UDim2.new(0, 11, 0.5, -4),
        BackgroundColor3 = UITheme.Cyan, BorderSizePixel = 0,
    }, UI.StatusBar)
    UI.FullCircle(stDot)

    -- Lop sang cyan mong tao hieu ung mo cua so muot (khong chiem click, khong anh huong logic Visible).
    UI.FlashOverlay = UIMake("Frame", {
        Name = "OpenFlash", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = UITheme.Cyan, BackgroundTransparency = 1,
        BorderSizePixel = 0, Active = false, ZIndex = 20,
    }, root)

    -- Nut tron noi mo lai menu: avatar logo cua nguoi dung (fallback chu T neon dep neu thieu getcustomasset).
    local fb = UIMake("TextButton", {
        Name = "TechFloatBtn", Size = UDim2.new(0, 56, 0, 56), Position = UDim2.new(0, 12, 0.45, 0),
        BackgroundColor3 = Color3.fromRGB(14, 34, 60), Text = "T", TextColor3 = Color3.fromRGB(205, 248, 255),
        TextSize = 26, Font = Enum.Font.GothamBold, BorderSizePixel = 0, Active = true, AutoButtonColor = false,
    }, parentGui)
    UI.FullCircle(fb)
    local fbStroke = UIAddStroke(fb)
    fbStroke.Color = UITheme.Cyan
    fbStroke.Thickness = 2
    fbStroke.Transparency = 0.22
    UI.Gradient(fb, Color3.fromRGB(26, 74, 120), Color3.fromRGB(11, 28, 50), 90)
    local fbLogo = UIMake("ImageLabel", {
        Name = "LogoImg", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1, ImageTransparency = 0, ScaleType = Enum.ScaleType.Fit,
        Visible = false, Active = false, BorderSizePixel = 0, ZIndex = fb.ZIndex + 1,
    }, fb)
    UI.FullCircle(fbLogo)
    UI.FloatBtn = fb
    UI.FloatLogoImg = fbLogo
    UI.FloatStroke = fbStroke
    table.insert(UI.LogoViews, { img = fbLogo, btn = fb })
    UI.ApplyLogoAsset(UI.GetLogoAsset())
    UI.BindHover(fb, function()
        UI.Tween(fb, 0.14, { BackgroundColor3 = Color3.fromRGB(26, 68, 112) })
    end, function()
        UI.Tween(fb, 0.18, { BackgroundColor3 = Color3.fromRGB(14, 34, 60) })
    end)

    -- Keo nut noi hoac bam de mo cua so (phan biet bam ngan / keo).
    local fbDown, fbMoved, fbStartP, fbOrigP = false, false, nil, nil
    UIConn(fb.InputBegan, function(input)
        local t = tostring(input.UserInputType)
        if t:find("MouseButton1") or t:find("Touch") then
            fbDown, fbMoved, fbStartP, fbOrigP = true, false, input.Position, fb.Position
        end
    end)
    UIConn(fb.MouseButton1Click, function()
        if not fbMoved then UI.ToggleVisible() end
    end)
    if S.UIS and S.UIS.InputChanged then
        UIConn(S.UIS.InputChanged, function(input)
            if not fbDown or not fbStartP then return end
            local t = tostring(input.UserInputType)
            if t:find("MouseMovement") or t:find("Touch") then
                local dx = input.Position.X - fbStartP.X
                local dy = input.Position.Y - fbStartP.Y
                if math.abs(dx) + math.abs(dy) > 6 then fbMoved = true end
                fb.Position = UDim2.new(fbOrigP.X.Scale, fbOrigP.X.Offset + dx, fbOrigP.Y.Scale, fbOrigP.Y.Offset + dy)
            end
        end)
    end
    if S.UIS and S.UIS.InputEnded then
        UIConn(S.UIS.InputEnded, function(input)
            local t = tostring(input.UserInputType)
            if t:find("MouseButton1") or t:find("Touch") then
                task.delay(0.05, function() fbDown = false end)
            end
        end)
    end

    -- Hotkey InputBegan.
    if S.UIS and S.UIS.InputBegan then
        UIConn(S.UIS.InputBegan, function(input, gameProcessed)
            if HUB.Destroyed then return end
            local ok, kn = pcall(function() return input.KeyCode.Name end)
            if not ok or not kn then kn = tostring(input.KeyCode) end
            local gp = false
            if gameProcessed ~= nil then gp = gameProcessed and true or false end
            if kn == Config.UIKeyName and not gp then
                UI.ToggleVisible()
            elseif kn == "End" and not gp then
                API.Destroy()
            end
        end)
    end

    -- Hook hien thi Boss / Material theo Sea hien tai khi bam bat.
    HUB.OnChange("AutoBoss", function(v)
        if v then
            local sea = QuestSys.SeaNum()
            local list = Data.BossList[sea] or {}
            local okB = false
            for _, b in ipairs(list) do if b == Config.Boss then okB = true break end end
            if not okB and list[1] then API.Set("Boss", list[1]) end
        end
    end)

    UI.Ambient = {
        rootStroke = rootStroke, floatStroke = fbStroke,
        statusDot = stDot, infoDot = ibDot, scan = scanPulse,
    }
    if UI.StartAmbience then UI.StartAmbience() end
end

function UI.BuildAllContent()
    for _, tabName in ipairs(UI.TabNames) do
        local b = TabBuilders[tabName]
        if b then b(tabName) end
    end
    UI.ClearSearch()
    UI.SetTab("Auto Farm")
end

function UI.RefreshFastStatus()
    local lv = Util.Level()
    local beli = Util.DataNumber({ "Beli" })
    local frag = Util.DataNumber({ "Fragments" })
    local sea = QuestSys.SeaNum()
    local mode = GetCurrentFarmMode()
    if UI.InfoBar then
        UI.InfoBar.Text = string.format("Lv %d   |   Beli %s   |   Fragments %s   |   Sea %d   |   Mode: %s",
            lv, tostring(beli), tostring(frag), sea, tostring(mode))
    end
    if UI.StatusBar then
        UI.StatusBar.Text = "Trạng thái: " .. tostring(HUB.Status or "Sẵn sàng")
        UI.StatusBar.TextColor3 = HUB.StatusErr and Color3.fromRGB(255, 150, 150) or UITheme.Text
    end
    if UI.LogViewLabel and (UI.ActiveTab == "Cài đặt & Log" or true) then
        local n = #HUB.Logs
        local st = math.max(1, n - 18)
        local slice = {}
        for i = st, n do slice[#slice + 1] = tostring(HUB.Logs[i]) end
        UI.LogViewLabel.Text = (#slice > 0) and table.concat(slice, "\n") or "(chưa có log - thao tác trên hub để xem nhật ký tại đây)"
    end
end

-- ===== FILE: 10_boot.lua =====
-- ============================================================================
-- BOOT: Config init, Load saved, cac vong lap giam sat, Cleanup/Destroy, API.
-- ============================================================================

function Items.AwakenOnce(manual)
    local ok, res = Util.InvokeCommF({ "Awakener", "Awaken" })
    local good = (ok and res ~= false)
    if manual or good then
        SetStatus("Awaken (best-effort): " .. tostring(res ~= nil and res or good), (not good) and manual)
        if manual then AddLog("Awaken manual -> ok=" .. tostring(good) .. " res=" .. tostring(res)) end
    end
    return good
end

local function SafeFireCommF(args)
    local ok, res = pcall(function()
        local rem = S.RS and S.RS:FindFirstChild("Remotes")
        local cf = rem and rem:FindFirstChild("CommF_")
        if not cf then return false end
        return cf:InvokeServer(Util.Unpack(args))
    end)
    return ok and true or false, res
end
HUB.InvokeCommFSafe = SafeFireCommF

local function DestroyTech()
    if HUB.Destroyed then return true end
    HUB.Destroyed = true
    HUB.Alive = false

    for _, k in ipairs(HUB.FarmKeys) do Config[k] = false end
    Config.AutoKillAura, Config.AutoRandomFruit = false, false
    Config.WalkSpeedOn, Config.JumpPowerOn, Config.Fly, Config.Noclip = false, false, false, false
    Config.InfJump, Config.InfiniteEnergy, Config.AutoHop = false, false, false
    HUB.FarmNoclip, HUB.FlyNoclip, HUB.HoldCF = false, false, nil
    HUB.SetSpawnAuto = false

    pcall(function() Move.StopTween() end)
    pcall(function() if Move.ClearHold then Move.ClearHold() end end)
    pcall(function() Move.RestoreBrought() end)
    pcall(function() Move.RestoreNoclip() end)
    pcall(function() PlayerMod.RestoreCharStats() end)
    pcall(function() Vis.Cleanup() end)

    for _, c in ipairs(HUB.Conns) do
        pcall(function() if c and c.Disconnect then c:Disconnect() end end)
        pcall(function() if c and c.disconnect then c:disconnect() end end)
    end
    HUB.Conns = {}

    for _, th in ipairs(HUB.Threads) do
        pcall(function()
            if th and type(task) == "table" and type(task.cancel) == "function" then
                task.cancel(th)
            end
        end)
    end
    HUB.Threads = {}

    pcall(function()
        if UI.ScreenGui then UI.ScreenGui:Destroy() end
    end)

    for k in pairs(HUB.UIRefs) do HUB.UIRefs[k] = nil end
    for k in pairs(HUB.ChangeHooks) do HUB.ChangeHooks[k] = nil end
    HUB.CurrentTarget = nil
    HUB.TargetLabel = "--"

    local envG = (type(getgenv) == "function" and getgenv()) or _G
    if rawget(envG, "Tech") == API then rawset(envG, "Tech", nil) end
    HUB.Alive = false
    print("[Tech] Da go sach UI, ESP, Connections va cac loop.")
    return true
end

HUB.Destroy = DestroyTech
HUB.Unload = DestroyTech
API.Destroy = DestroyTech
API.Unload = DestroyTech
API.StopAll = UIStopAll
API.Farm = Farm
API.Move = Move
API.Combat = Combat
API.Quests = QuestSys
API.Items = Items
API.Vis = Vis
API.PlayerMod = PlayerMod
API.UI = UI
API.Config = Config
API.Data = Data

local function BootInit()
    -- 1) Gan Defaults (giu nguyen bang Config de tham chieu luon dung).
    for k, v in pairs(Defaults) do
        if Config[k] == nil then Config[k] = v end
    end
    HUB.BootClock = os.clock()

    -- 2) Load module game (pcall) de Quest/Mob theo dung Update game.
    QuestSys.LoadModules(false)

    -- 3) Xay UI 100% Instance va dien noi dung.
    UI.BuildWindow()
    UI.BuildAllContent()

    -- 4) Noclip chay tren Stepped nhung chi thuc thi khi co flag Noclip (tu tat khi het can).
    if S.Run and S.Run.Stepped then
        SafeBind(S.Run.Stepped, function()
            if HUB.Alive and not HUB.Destroyed then
                pcall(Move.StepNoclip)
                if Move.HoldStep then pcall(Move.HoldStep) end
            end
        end)
    end

    PlayerMod.Init()

    -- 5) Cac vong lap nen, deu chay qua Util.ToLoop co pcall + auto ghi log loi.
    Util.ToLoop("FarmCore", 0.15, nil, function()
        Farm.Dispatch()
    end)

    Util.ToLoop("CombatAux", 0.25, nil, function()
        Combat.AutoBusoTick()
        Farm.KillAuraTick()
    end)

    Util.ToLoop("StatsLoop", 0.3, function()
        return Config.StatMelee or Config.StatDefense or Config.StatSword or Config.StatGun or Config.StatFruit
    end, function()
        PlayerMod.StatsTick()
    end)

    Util.ToLoop("PhysLoop", 0.35, function()
        return Config.WalkSpeedOn or Config.JumpPowerOn or Config.InfiniteEnergy or (PlayerMod.NeedsPhysRestore and PlayerMod.NeedsPhysRestore())
    end, function()
        PlayerMod.PhysTick()
    end)

    Util.ToLoop("FlyLoop", 0.05, nil, function()
        PlayerMod.FlyTick()
    end)

    Util.ToLoop("AutoSetSpawnLoop", 20, function() return HUB.SetSpawnAuto end, function()
        if GetCurrentFarmMode() ~= "None" then return end
        local alive, root = Util.CharAlive()
        if not alive or not root then return end
        local okV, vel = pcall(function() return root.AssemblyLinearVelocity.Magnitude end)
        if okV and vel and vel > 5 then return end
        QuestSys.SetSpawnPoint()
    end)

    Util.ToLoop("AutoTeamLoop", 12, function() return Config.AutoTeam end, function()
        if Shop and Shop.AutoTeamTick then pcall(Shop.AutoTeamTick, false) end
    end)

    Util.ToLoop("StoreFruitLoop", 4, function() return Config.AutoStoreFruit end, function()
        Items.StoreAll(false)
    end)

    local lastGacha = os.clock()
    HUB.OnChange("AutoRandomFruit", function(v) if v then lastGacha = os.clock() end end)
    Util.ToLoop("RandomFruitLoop", 5, function() return Config.AutoRandomFruit end, function()
        local t = os.clock()
        if (t - lastGacha) >= (Config.RandomFruitDelay or 7200) then
            lastGacha = t
            Items.BuyRandomFruit(false)
        end
    end)

    Util.ToLoop("AwakenLoop", 20, function() return Config.AutoAwaken end, function()
        Items.AwakenOnce(false)
    end)

    local lastHopT = os.clock()
    HUB.OnChange("AutoHop", function(v) if v then lastHopT = os.clock() end end)
    Util.ToLoop("AutoHopLoop", 30, function() return Config.AutoHop end, function()
        if (os.clock() - lastHopT) >= ((Config.AutoHopMinutes or 15) * 60) then
            lastHopT = os.clock()
            Items.ServerHop("AutoHop dinh ky", false)
        end
    end)

    Util.ToLoop("ESPLoop", 0.45, nil, function()
        Vis.RefreshESP()
    end)

    Util.ToLoop("LightingLoop", 5, nil, function()
        Vis.ApplyLighting()
    end)
    HUB.OnChange("FullBright", function() Vis.ApplyLighting() end)
    HUB.OnChange("LowCpu", function() Vis.ApplyLighting() end)

    Util.ToLoop("FruitNotifyLoop", 15, function() return Config.FruitNotify end, function()
        Vis.FruitNotifyTick()
    end)

    Util.ToLoop("StatusLogLoop", 1, nil, function()
        UI.RefreshFastStatus()
        if Config.AutoSave and HUB.DirtyConfig and (os.clock() - HUB.LastConfigChange) > 3 then
            UI.SaveConfig(false)
        end
    end)

    -- 6) AntiAFK (guard Idled & VirtualUser).
    pcall(function()
        if plr.Idled then
            SafeBind(plr.Idled, function()
                if Config.AntiAFK and HUB.Alive and not HUB.Destroyed then
                    pcall(function()
                        if S.VU then
                            S.VU:CaptureController()
                            local pos = Vector2.new(0, 0)
                            if type(S.VU.ClickButton2) == "function" then
                                S.VU:ClickButton2(pos)
                            else
                                S.VU:Button2Down(pos)
                                S.VU:Button2Up(pos)
                            end
                        end
                    end)
                end
            end)
        end
    end)

    -- 7) Hoi sinh -> xoa muc tieu cu, reset tween (farm tiep sau khi co Character moi).
    pcall(function()
        SafeBind(plr.CharacterAdded, function()
            Farm.st.target = nil
            Farm.st.sawAlive = false
            HUB.FarmNoclip = false
            if Move.StopTween then pcall(Move.StopTween) end
            task.delay(2.5, function()
                if HUB.Alive then Farm.st.target = nil end
            end)
        end)
    end)

    -- 8) Nap config da luu neu co (farm toggle bi loai khoi file luu nen khong tu bat farm).
    local loaded = false
    pcall(function() loaded = UI.LoadConfig(false) end)

    SetStatus("Tech v1.0.0 san sang! Phim " .. tostring(Config.UIKeyName) .. " hoac nut T tron de an/hien menu.")
    AddLog("Tech Hub khoi dong xong (Sea " .. QuestSys.SeaNum() .. ", Lv " .. Util.Level() .. ", configLoaded=" .. tostring(loaded) .. ").")
    API.Ready = true

    local envG = (type(getgenv) == "function" and getgenv()) or _G
    rawset(envG, "Tech", API)
end

local okBoot, errBoot = pcall(BootInit)
if not okBoot then
    AddLog("LOI KHOI DONG BOOT: " .. tostring(errBoot), true)
    if type(warn) == "function" then warn("[Tech] Boot loi: " .. tostring(errBoot)) end
end

