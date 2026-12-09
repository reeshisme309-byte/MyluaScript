-- Rayfield loadstring: local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
--[[
    Ice Fishing Simulator - Rayfield hub (v2, full rework)
    Target: place from Ice_Fishing_Simulator__1796698087.rbxlx

    STATUS: syntax-checked and run against a mock Roblox/Rayfield environment only.
    NOT observed against the live game. The supplied place file has every script
    Source stripped, so remote argument shapes are learned at runtime (Macros tab).

    Executor features used (each one is detected; missing ones degrade with a notice):
      loadstring, game:HttpGet, hookmetamethod, getnamecallmethod, checkcaller,
      newcclosure, fireproximityprompt, firetouchinterest, getgenv/gethui (optional)
]]

------------------------------------------------------------------------
-- CONFIG: every game-specific name lives here (taken from the .rbxlx tree)
------------------------------------------------------------------------
local CONFIG = {
    RemotesFolder = "Remotes",                       -- ReplicatedStorage.Remotes
    FishingEvents = { "Fishing", "FishGame12" },     -- incoming RemoteEvents = bite/minigame signal
    RodRemoteName = "CommunicationRemote",           -- RemoteEvent inside the rod
    SpyIgnore = {                                    -- noisy remotes excluded from recording
        Chat = true, CameraManager = true, Settings = true, DayNight = true,
        Boombox = true, Notifications = true, GuiManager = true,
        FishNotifications = true, CurrencyAnimation = true, Color = true,
        UpdateEquippedTool = true, DisableMovement = true,
        DisableScreenControls = true, SetInventoryPage = true,
    },
    RodNamePatterns = { "rod", "pole", "fishing" },  -- lowercase Tool-name matches
    SellPartName = "SellPart",                       -- Workspace.FishMarket.SellPart
    MarketPath   = { "FishMarket" },
    TalkPath     = { "FishMarket", "Billy", "DialogueAnchor", "Talk" }, -- ProximityPrompt
    HolesFolder  = "IceHoles",                       -- Workspace.IceHoles.<n>.<PlayerName>
    Places = {
        { "Fish Market",      { "FishMarket" } },
        { "Shop",             { "Shop" } },
        { "Lookout Trail",    { "LookoutTrail" } },
        { "Cave Obby",        { "CaveObby" } },
        { "Mountain Coaster", { "MountainCoaster" } },
    },
    MinReplayDelay = 0.15,   -- game ships a RateLimiter module; never replay faster
    MaxMacroSteps  = 400,
    LogLines       = 12,
}

------------------------------------------------------------------------
-- Single instance: unload any previous run first
------------------------------------------------------------------------
local env = (getgenv and getgenv()) or _G
if env.__IFH_UNLOAD then
    pcall(env.__IFH_UNLOAD)
    env.__IFH_UNLOAD = nil
end

if not game:IsLoaded() then game.Loaded:Wait() end

------------------------------------------------------------------------
-- Services / state
------------------------------------------------------------------------
local function svc(name)
    local ok, s = pcall(function() return game:GetService(name) end)
    if ok then return s end
end
local Players         = svc("Players")
local RS              = svc("ReplicatedStorage")
local RunService      = svc("RunService")
local UIS             = svc("UserInputService")
local VIM             = svc("VirtualInputManager")   -- optional
local VirtualUser     = svc("VirtualUser")           -- optional
local PPS             = svc("ProximityPromptService")
local CoreGui         = svc("CoreGui")
local TeleportService = svc("TeleportService")
local LP              = Players.LocalPlayer
local unpack          = table.unpack or unpack

local alive = true
local conns = {}
local function track(c) if c then conns[#conns + 1] = c end return c end

local S = {
    Mode = "Input (cast/reel)", InputMethod = "Mouse click", RodName = nil,
    BiteTimeout = 12, IgnoreAfterCast = 1, ReelSeconds = 6,
    HoldTime = 0.25, ReleaseTime = 0.1, Cooldown = 1,
    AutoSell = false, SellEvery = 120,
    WalkSpeed = 24, Jump = 60, KeepTiming = false, MinDelay = CONFIG.MinReplayDelay,
}
local feat = { speed = false, jump = false, ijump = false, noclip = false, esp = false, instant = false }

local caps = {
    hook   = (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) and true or false,
    prompt = fireproximityprompt ~= nil,
    touch  = firetouchinterest ~= nil,
}

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function walkPath(root, path)
    local cur = root
    for _, n in ipairs(path) do
        cur = cur and cur:FindFirstChild(n)
        if not cur then return nil end
    end
    return cur
end
local function getHRP() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end

local function anchorCFrame(inst)
    if not inst then return nil end
    if inst:IsA("Model") then return inst:GetPivot() end
    if inst:IsA("BasePart") then return inst.CFrame end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("BasePart") then return d.CFrame end
    end
end

local function fmt(v)
    local t = typeof(v)
    if t == "Instance" then return "<" .. v:GetFullName() .. ">" end
    if t == "string" then return string.format("%q", v) end
    return tostring(v)
end

local function abbr(n)
    n = tonumber(n) or 0
    local a, i = math.abs(n), 1
    local suf = { "", "K", "M", "B", "T", "Qa", "Qi" }
    while a >= 1000 and i < #suf do a = a / 1000 i = i + 1 end
    local sign = n < 0 and "-" or ""
    if i == 1 then return sign .. tostring(math.floor(a)) end
    return sign .. string.format("%.2f%s", a, suf[i])
end

-- interruptible sleep; returns false if aborted
local function sleep(sec, stopFn)
    local t = os.clock()
    while os.clock() - t < sec do
        if not alive or (stopFn and stopFn()) then return false end
        task.wait(math.min(0.1, sec))
    end
    return alive and not (stopFn and stopFn())
end

-- notifications are queued until the Rayfield window exists
local Rayfield, uiReady, noteQueue, lastNote = nil, false, {}, {}
local function notify(title, content, dur)
    if uiReady and Rayfield then
        pcall(function() Rayfield:Notify({ Title = title, Content = content, Duration = dur or 5 }) end)
    else
        noteQueue[#noteQueue + 1] = { title, content, dur }
    end
end
local function notifyOnce(key, title, content, dur, gap)
    local now = os.clock()
    if lastNote[key] and now - lastNote[key] < (gap or 20) then return end
    lastNote[key] = now
    notify(title, content, dur)
end

------------------------------------------------------------------------
-- Rayfield: load, window FIRST, then everything else
------------------------------------------------------------------------
-- Official loadstring (docs.sirius.menu/rayfield/getting-started)
local okLoad, lib = pcall(function()
    return loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
end)
if not okLoad or type(lib) ~= "table" then
    warn("[IceFishingHub] Rayfield failed to load: " .. tostring(lib))
    return
end
Rayfield = lib

local okWin, Window = pcall(function()
    return Rayfield:CreateWindow({
        Name = "Ice Fishing Hub",
        Icon = 0,
        LoadingTitle = "Ice Fishing Simulator",
        LoadingSubtitle = "Rayfield",
        ShowText = "Hub",
        Theme = "Default",
        ToggleUIKeybind = Enum.KeyCode.RightShift,
        DisableRayfieldPrompts = false,
        DisableBuildWarnings = false,
        ConfigurationSaving = { Enabled = true, FolderName = "IceFishingHub", FileName = "settings" },
        Discord = { Enabled = false, Invite = "noinvitelink", RememberJoins = true },
        KeySystem = false,
    })
end)
if not okWin or not Window then
    warn("[IceFishingHub] CreateWindow failed: " .. tostring(Window))
    return
end
uiReady = true

-- a failing element must never take the whole GUI down
local function add(tab, method, ...)
    local args = table.pack(...)
    local ok, res = pcall(function() return tab[method](tab, unpack(args, 1, args.n)) end)
    if not ok then
        warn("[IceFishingHub] " .. tostring(method) .. " failed: " .. tostring(res))
        return nil
    end
    return res
end
local function newTab(name)
    local ok, tab = pcall(function() return Window:CreateTab(name, 0) end) -- 0 = no icon (documented)
    if ok and tab then return tab end
    warn("[IceFishingHub] CreateTab failed for " .. name .. ": " .. tostring(tab))
end
local function pick(o) if type(o) == "table" then return o[1] end return o end

local remotesFolder = RS:WaitForChild(CONFIG.RemotesFolder, 20)
if not remotesFolder then
    local errTab = newTab("Error")
    if errTab then
        add(errTab, "CreateParagraph", { Title = "Wrong game or game updated",
            Content = "ReplicatedStorage." .. CONFIG.RemotesFolder .. " not found after 20s. Update CONFIG at the top of the script." })
    end
    return
end

------------------------------------------------------------------------
-- Remote watching: outgoing capture (macros / live log) + incoming signal
------------------------------------------------------------------------
local watched, listened, bound = {}, {}, {}
local lastFishEvent = 0
local recording, liveLog = nil, false
local Macros = { Catch = {}, Sell = {} }
local macroFull = false
local logRing = {}

local function pushLog(dir, remote, method, args)
    logRing[#logRing + 1] = { dir = dir, remote = remote, method = method, args = args }
    if #logRing > CONFIG.LogLines then table.remove(logRing, 1) end
end
local function logText()
    if #logRing == 0 then return "(nothing captured yet)" end
    local out = {}
    for _, e in ipairs(logRing) do
        local parts = {}
        for i = 1, math.min(e.args.n, 6) do parts[i] = fmt(e.args[i]) end
        local line = e.dir .. e.remote.Name .. ":" .. e.method .. "(" .. table.concat(parts, ", ") .. ")"
        if #line > 110 then line = line:sub(1, 107) .. "..." end
        out[#out + 1] = line
    end
    return table.concat(out, "\n")
end

local function watchRemote(r)
    if not (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then return end
    if CONFIG.SpyIgnore[r.Name] then return end
    watched[r] = true
end
for _, r in ipairs(remotesFolder:GetChildren()) do watchRemote(r) end
track(remotesFolder.ChildAdded:Connect(watchRemote))

local function listenIncoming(r)
    if listened[r] or not r:IsA("RemoteEvent") then return end
    listened[r] = true
    track(r.OnClientEvent:Connect(function(...)
        lastFishEvent = os.clock()
        if liveLog then pushLog("<- ", r, "OnClientEvent", table.pack(...)) end
    end))
end
for _, n in ipairs(CONFIG.FishingEvents) do
    local r = remotesFolder:FindFirstChild(n)
    if r then listenIncoming(r) else notify("Missing remote", n .. " not found in Remotes", 6) end
end

-- rod remotes live inside the Tool (Backpack while unequipped, Character when held)
local function rodRemote(d)
    if d.Name == CONFIG.RodRemoteName and d:IsA("RemoteEvent") then
        watched[d] = true
        listenIncoming(d)
    end
end
local function bindHolder(h)
    if not h or bound[h] then return end
    bound[h] = true
    for _, d in ipairs(h:GetDescendants()) do rodRemote(d) end
    track(h.DescendantAdded:Connect(rodRemote))
end
local function bindPlayerHolders()
    bindHolder(LP.Character)
    bindHolder(LP:FindFirstChildOfClass("Backpack"))
end
bindPlayerHolders()
track(LP.CharacterAdded:Connect(function() task.wait(0.5) bindPlayerHolders() end))
track(LP.ChildAdded:Connect(function(c) if c:IsA("Backpack") then bindHolder(c) end end))

-- capture runs INSIDE the namecall hook: no Instance method calls allowed here
local function capture(remote, method, ...)
    if not alive or not watched[remote] then return end
    local args = table.pack(...)
    if recording then
        local steps = Macros[recording]
        if #steps < CONFIG.MaxMacroSteps then
            steps[#steps + 1] = { remote = remote, kind = method, t = os.clock(), args = args }
        else
            macroFull = true
        end
    end
    if liveLog then pushLog("-> ", remote, method, args) end
end
env.__IFH_CAPTURE = capture

-- the hook is installed once per executor session; later runs just swap env.__IFH_CAPTURE
if caps.hook then
    if not env.__IFH_HOOKED then
        local ok, err = pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local m = getnamecallmethod()
                if m == "FireServer" or m == "InvokeServer" then
                    local cap = env.__IFH_CAPTURE
                    if cap and not checkcaller() then cap(self, m, ...) end
                end
                return old(self, ...)
            end))
        end)
        if ok then env.__IFH_HOOKED = true
        else
            caps.hook = false
            notify("Recorder unavailable", "hookmetamethod failed: " .. tostring(err), 8)
        end
    end
else
    notify("Recorder unavailable", "Executor lacks hookmetamethod/getnamecallmethod/checkcaller.", 8)
end

------------------------------------------------------------------------
-- Macro playback
------------------------------------------------------------------------
local function fireStep(st)
    local a = st.args
    if st.kind == "InvokeServer" then
        local done = false
        task.spawn(function()
            pcall(function() st.remote:InvokeServer(unpack(a, 1, a.n)) end)
            done = true
        end)
        local t = os.clock()
        while not done and os.clock() - t < 5 do task.wait(0.05) end   -- never block forever
    else
        pcall(function() st.remote:FireServer(unpack(a, 1, a.n)) end)
    end
end

-- returns false when the slot is empty
local function playMacro(slot, stopFn)
    local steps = Macros[slot]
    if #steps == 0 then return false end
    for i, st in ipairs(steps) do
        if not alive or (stopFn and stopFn()) then return true end
        if i > 1 then
            local gap = S.KeepTiming and (st.t - steps[i - 1].t) or 0
            if not sleep(math.max(gap, S.MinDelay), stopFn) then return true end
        end
        if st.remote and st.remote.Parent then fireStep(st) end
    end
    return true
end

------------------------------------------------------------------------
-- Input-driven fishing (needs no remote arguments)
------------------------------------------------------------------------
local function mouse(down)
    if not VIM then return end
    local v = workspace.CurrentCamera.ViewportSize
    pcall(function() VIM:SendMouseButtonEvent(v.X / 2, v.Y / 2, 0, down, game, 0) end)
end
local function pressDown(rod)
    if S.InputMethod ~= "Tool:Activate" then mouse(true) end
    if S.InputMethod ~= "Mouse click" then pcall(function() rod:Activate() end) end
end
local function pressUp() if S.InputMethod ~= "Tool:Activate" then mouse(false) end end
local function releaseInput() pcall(function() mouse(false) end) end

local function toolNames()
    local list, seen = { "Auto-detect" }, {}
    for _, holder in ipairs({ LP.Character, LP:FindFirstChildOfClass("Backpack") }) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") and not seen[t.Name] then
                    seen[t.Name] = true
                    list[#list + 1] = t.Name
                end
            end
        end
    end
    return list
end

local function findRod()
    local want = S.RodName and S.RodName ~= "" and S.RodName:lower() or nil
    for _, holder in ipairs({ LP.Character, LP:FindFirstChildOfClass("Backpack") }) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then
                    local n = t.Name:lower()
                    if want then
                        if n == want then return t end
                    else
                        for _, p in ipairs(CONFIG.RodNamePatterns) do
                            if n:find(p, 1, true) then return t end
                        end
                        if t:FindFirstChild(CONFIG.RodRemoteName, true) then return t end
                    end
                end
            end
        end
    end
end

local function ensureRod()
    local hum = getHum()
    if not hum or hum.Health <= 0 then return nil, "character not ready" end
    local rod = findRod()
    if not rod then return nil, "no rod found (pick one in 'Rod tool')" end
    if rod.Parent ~= LP.Character then
        hum:EquipTool(rod)
        task.wait(0.4)
    end
    if rod.Parent ~= LP.Character then return nil, "could not equip rod" end
    return rod
end

local function fishCycle(stopFn)
    local rod, why = ensureRod()
    if not rod then return false, why end
    local t0 = os.clock()
    pressDown(rod) task.wait(0.05) pressUp()                      -- cast
    -- wait for a bite signal after the ignore window; no signal -> reel anyway after timeout
    local armed = t0 + S.IgnoreAfterCast
    while os.clock() - t0 < S.BiteTimeout do
        if not alive or stopFn() then return true end
        if lastFishEvent > armed then break end
        task.wait(0.1)
    end
    local t1 = os.clock()
    while os.clock() - t1 < S.ReelSeconds do                      -- reel pulses
        if not alive or stopFn() then break end
        pressDown(rod)
        task.wait(S.HoldTime)
        pressUp()
        task.wait(S.ReleaseTime)
    end
    releaseInput()
    sleep(S.Cooldown, stopFn)
    return true
end

------------------------------------------------------------------------
-- Selling
------------------------------------------------------------------------
local function sellByTeleport()
    local hrp = getHRP()
    local market = walkPath(workspace, CONFIG.MarketPath)
    local part = market and market:FindFirstChild(CONFIG.SellPartName)
    if not (hrp and part) then return false, "FishMarket/SellPart not found" end
    local back = hrp.CFrame
    hrp.CFrame = part.CFrame + Vector3.new(0, 4, 0)
    task.wait(0.3)
    if caps.touch then
        firetouchinterest(hrp, part, 0) task.wait(0.1) firetouchinterest(hrp, part, 1)
    end
    local talk = walkPath(workspace, CONFIG.TalkPath)
    if talk and caps.prompt then
        local cf = anchorCFrame(talk.Parent)          -- stand next to the prompt so it is in range
        if cf then hrp.CFrame = cf + Vector3.new(0, 3, 0) task.wait(0.3) end
        fireproximityprompt(talk)
    end
    task.wait(1.5)
    hrp.CFrame = back
    return true
end

local function doSell(stopFn)
    if #Macros.Sell > 0 then return playMacro("Sell", stopFn) end
    return sellByTeleport()
end

------------------------------------------------------------------------
-- Auto farm (single source of truth for on/off)
------------------------------------------------------------------------
local farm = { on = false, token = 0, toggle = nil }

local function farmStop()
    farm.token = farm.token + 1
    releaseInput()
end
local function farmStart()
    farm.token = farm.token + 1
    local tok = farm.token
    local function stopped() return farm.token ~= tok end
    task.spawn(function()
        local lastSell = os.clock()
        while alive and not stopped() do
            local ok, err = pcall(function()
                if S.Mode == "Macro replay (Catch slot)" then
                    if not playMacro("Catch", stopped) then
                        notify("Auto farm", "Catch macro slot is empty. Record one first.", 6)
                        farm.on = false
                        farmStop()
                        if farm.toggle then pcall(function() farm.toggle:Set(false) end) end
                        return
                    end
                    sleep(S.Cooldown, stopped)
                else
                    local done, why = fishCycle(stopped)
                    if not done then
                        notifyOnce("farm:" .. tostring(why), "Auto fish", tostring(why), 4)
                        sleep(3, stopped)
                    end
                end
                if S.AutoSell and not stopped() and os.clock() - lastSell >= S.SellEvery then
                    local _, why = doSell(stopped)
                    if why then notifyOnce("sell", "Auto sell", tostring(why), 4) end
                    lastSell = os.clock()
                end
            end)
            if not ok then
                warn("[IceFishingHub] farm error: " .. tostring(err))
                sleep(1, stopped)
            end
            task.wait(0.05)
        end
    end)
end
local function setFarm(v)
    if v == farm.on then return end
    farm.on = v
    if v then farmStart() else farmStop() end
end

------------------------------------------------------------------------
-- Player utilities
------------------------------------------------------------------------
local orig = {}              -- original WalkSpeed / JumpPower / UseJumpPower
local clipped = {}
local espHL, espConn = {}, {}

track(RunService.Heartbeat:Connect(function()
    local h = getHum()
    if not h then return end
    if feat.speed and h.WalkSpeed ~= S.WalkSpeed then h.WalkSpeed = S.WalkSpeed end
    if feat.jump then
        if not h.UseJumpPower then h.UseJumpPower = true end
        if h.JumpPower ~= S.Jump then h.JumpPower = S.Jump end
    end
end))

track(RunService.Stepped:Connect(function()
    if not feat.noclip or not LP.Character then return end
    for _, p in ipairs(LP.Character:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            clipped[p] = true
            p.CanCollide = false
        end
    end
end))

track(UIS.JumpRequest:Connect(function()
    if feat.ijump then
        local h = getHum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end))

if VirtualUser then
    track(LP.Idled:Connect(function()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))
end

if caps.prompt and PPS then
    track(PPS.PromptButtonHoldBegan:Connect(function(p)
        if feat.instant then pcall(fireproximityprompt, p) end
    end))
end

local function restoreClip()
    for p in pairs(clipped) do
        if p.Parent then p.CanCollide = true end
        clipped[p] = nil
    end
end

local function espParent() return (gethui and gethui()) or CoreGui end
local function espClear(plr)
    if espHL[plr] then espHL[plr]:Destroy() espHL[plr] = nil end
    if espConn[plr] then espConn[plr]:Disconnect() espConn[plr] = nil end
end
local function espAttach(plr)
    if plr == LP or espConn[plr] then return end
    local function apply(char)
        if not feat.esp then return end
        if espHL[plr] then espHL[plr]:Destroy() end
        local hl = Instance.new("Highlight")
        hl.FillTransparency = 0.6
        hl.OutlineColor = Color3.new(1, 1, 1)
        hl.Adornee = char
        hl.Parent = espParent()
        espHL[plr] = hl
    end
    if plr.Character then apply(plr.Character) end
    espConn[plr] = plr.CharacterAdded:Connect(apply)
end
local function espSet(on)
    feat.esp = on
    if on then
        for _, p in ipairs(Players:GetPlayers()) do espAttach(p) end
    else
        for p in pairs(espHL) do espClear(p) end
        for p in pairs(espConn) do espClear(p) end
    end
end
track(Players.PlayerAdded:Connect(function(p) if feat.esp then espAttach(p) end end))
track(Players.PlayerRemoving:Connect(espClear))

local function teleportTo(cf, label)
    local hrp = getHRP()
    if not (hrp and cf) then notify("Teleport", (label or "target") .. " unavailable", 4) return end
    hrp.CFrame = cf + Vector3.new(0, 6, 0)
end
local function myHole()
    local holes = workspace:FindFirstChild(CONFIG.HolesFolder)
    if not holes then return nil end
    for _, slot in ipairs(holes:GetChildren()) do
        local mine = slot:FindFirstChild(LP.Name)
        if mine then return mine end
    end
end

------------------------------------------------------------------------
-- UI (elements per docs.sirius.menu/rayfield: windows, interactive, text, keybinds)
------------------------------------------------------------------------
local macStatus, rodDropdown, statsPara, logPara

local function refreshMacStatus()
    if macStatus then
        pcall(function()
            macStatus:Set(("Catch: %d steps | Sell: %d steps"):format(#Macros.Catch, #Macros.Sell))
        end)
    end
end

-- Farm ---------------------------------------------------------------
local Farm = newTab("Farm")
if Farm then
    add(Farm, "CreateSection", "Auto farm")
    farm.toggle = add(Farm, "CreateToggle", {
        Name = "Auto farm", CurrentValue = false,
        Callback = function(v) setFarm(v) end,
    })
    add(Farm, "CreateKeybind", {
        Name = "Auto farm hotkey", CurrentKeybind = "F6", HoldToInteract = false, Flag = "FarmHotkey",
        Callback = function()
            setFarm(not farm.on)
            if farm.toggle then pcall(function() farm.toggle:Set(farm.on) end) end
        end,
    })
    add(Farm, "CreateDropdown", {
        Name = "Farm mode", Options = { "Input (cast/reel)", "Macro replay (Catch slot)" },
        CurrentOption = { "Input (cast/reel)" }, MultipleOptions = false, Flag = "FarmMode",
        Callback = function(o) S.Mode = pick(o) or S.Mode end,
    })
    add(Farm, "CreateDropdown", {
        Name = "Input method", Options = { "Mouse click", "Tool:Activate", "Both" },
        CurrentOption = { "Mouse click" }, MultipleOptions = false, Flag = "InputMethod",
        Callback = function(o) S.InputMethod = pick(o) or S.InputMethod end,
    })
    rodDropdown = add(Farm, "CreateDropdown", {
        Name = "Rod tool", Options = toolNames(), CurrentOption = { "Auto-detect" }, MultipleOptions = false,
        Callback = function(o)
            local v = pick(o)
            S.RodName = (v and v ~= "Auto-detect") and v or nil
        end,
    })
    add(Farm, "CreateButton", {
        Name = "Refresh tool list",
        Callback = function() if rodDropdown then pcall(function() rodDropdown:Refresh(toolNames()) end) end end,
    })

    add(Farm, "CreateDivider")
    add(Farm, "CreateSection", "Auto sell")
    add(Farm, "CreateToggle", {
        Name = "Auto sell", CurrentValue = false,
        Callback = function(v) S.AutoSell = v end,
    })
    add(Farm, "CreateSlider", {
        Name = "Sell every", Range = { 20, 600 }, Increment = 10, Suffix = "s",
        CurrentValue = S.SellEvery, Flag = "SellEvery",
        Callback = function(v) S.SellEvery = v end,
    })
    add(Farm, "CreateButton", {
        Name = "Sell now",
        Callback = function()
            task.spawn(function()
                local _, why = doSell(function() return false end)
                if why then notify("Sell", tostring(why), 4) end
            end)
        end,
    })

    add(Farm, "CreateDivider")
    add(Farm, "CreateSection", "Input mode timing")
    add(Farm, "CreateSlider", {
        Name = "Bite timeout", Range = { 3, 40 }, Increment = 1, Suffix = "s",
        CurrentValue = S.BiteTimeout, Flag = "BiteTimeout",
        Callback = function(v) S.BiteTimeout = v end,
    })
    add(Farm, "CreateSlider", {
        Name = "Ignore events after cast", Range = { 0, 5 }, Increment = 1, Suffix = "s",
        CurrentValue = S.IgnoreAfterCast, Flag = "IgnoreAfterCast",
        Callback = function(v) S.IgnoreAfterCast = v end,
    })
    add(Farm, "CreateSlider", {
        Name = "Reel duration", Range = { 1, 30 }, Increment = 1, Suffix = "s",
        CurrentValue = S.ReelSeconds, Flag = "ReelSeconds",
        Callback = function(v) S.ReelSeconds = v end,
    })
    add(Farm, "CreateSlider", {
        Name = "Hold time", Range = { 50, 1000 }, Increment = 25, Suffix = "ms",
        CurrentValue = math.floor(S.HoldTime * 1000), Flag = "HoldMs",
        Callback = function(v) S.HoldTime = v / 1000 end,
    })
    add(Farm, "CreateSlider", {
        Name = "Release time", Range = { 50, 1000 }, Increment = 25, Suffix = "ms",
        CurrentValue = math.floor(S.ReleaseTime * 1000), Flag = "ReleaseMs",
        Callback = function(v) S.ReleaseTime = v / 1000 end,
    })
    add(Farm, "CreateSlider", {
        Name = "Cooldown between casts", Range = { 0, 10 }, Increment = 1, Suffix = "s",
        CurrentValue = S.Cooldown, Flag = "CooldownS",
        Callback = function(v) S.Cooldown = v end,
    })
end

-- Macros -------------------------------------------------------------
local Mac = newTab("Macros")
local slot = "Catch"
if Mac then
    add(Mac, "CreateParagraph", {
        Title = "How to use",
        Content = "Pick a slot, turn Record on, do that action once by hand in game "
            .. "(one full catch, or one sell), then turn Record off. Replay and Auto farm "
            .. "re-fire the exact remote calls captured. Calls carrying one-time tokens or "
            .. "expired Instances can be rejected by the server.",
    })
    macStatus = add(Mac, "CreateLabel", "Catch: 0 steps | Sell: 0 steps")
    add(Mac, "CreateDropdown", {
        Name = "Slot", Options = { "Catch", "Sell" }, CurrentOption = { "Catch" },
        MultipleOptions = false, Flag = "MacroSlot",
        Callback = function(o) slot = pick(o) or slot end,
    })
    add(Mac, "CreateToggle", {
        Name = "Record", CurrentValue = false,
        Callback = function(v)
            if v then
                if not caps.hook then notify("Recorder", "Executor lacks the hooks required.", 6) return end
                Macros[slot] = {}
                macroFull = false
                recording = slot
                notify("Recording " .. slot, "Do the action in game now.", 4)
            else
                recording = nil
                refreshMacStatus()
                notify("Recording stopped", slot .. ": " .. #Macros[slot] .. " calls captured", 4)
            end
        end,
    })
    add(Mac, "CreateButton", {
        Name = "Replay slot once",
        Callback = function()
            task.spawn(function()
                if not playMacro(slot) then notify("Macro", slot .. " slot is empty", 4) end
            end)
        end,
    })
    add(Mac, "CreateButton", {
        Name = "Print slot to console (F9)",
        Callback = function()
            local steps = Macros[slot]
            print(("[IFH] %s macro, %d steps"):format(slot, #steps))
            for i, st in ipairs(steps) do
                local parts = {}
                for k = 1, st.args.n do parts[k] = fmt(st.args[k]) end
                print(("  %d. %s:%s(%s)"):format(i, st.remote.Name, st.kind, table.concat(parts, ", ")))
            end
        end,
    })
    add(Mac, "CreateToggle", {
        Name = "Keep recorded timing", CurrentValue = false,
        Callback = function(v) S.KeepTiming = v end,
    })
    add(Mac, "CreateSlider", {
        Name = "Min delay between steps", Range = { 150, 2000 }, Increment = 50, Suffix = "ms",
        CurrentValue = math.floor(CONFIG.MinReplayDelay * 1000), Flag = "MinDelayMs",
        Callback = function(v) S.MinDelay = math.max(v / 1000, CONFIG.MinReplayDelay) end,
    })
    add(Mac, "CreateButton", {
        Name = "Clear both slots",
        Callback = function()
            Macros.Catch, Macros.Sell = {}, {}
            refreshMacStatus()
        end,
    })
    add(Mac, "CreateDivider")
    add(Mac, "CreateSection", "Live log (no console needed)")
    add(Mac, "CreateToggle", {
        Name = "Live remote log", CurrentValue = false,
        Callback = function(v) liveLog = v if v then logRing = {} end end,
    })
    logPara = add(Mac, "CreateParagraph", { Title = "Last calls", Content = "(turn the log on, then act in game)" })
end

-- Player -------------------------------------------------------------
local Ply = newTab("Player")
if Ply then
    add(Ply, "CreateSection", "Movement")
    add(Ply, "CreateToggle", {
        Name = "Walk speed", CurrentValue = false,
        Callback = function(v)
            local h = getHum()
            if v and h and orig.speed == nil then orig.speed = h.WalkSpeed end
            feat.speed = v
            if not v and h and orig.speed then h.WalkSpeed = orig.speed end
        end,
    })
    add(Ply, "CreateSlider", {
        Name = "Speed value", Range = { 16, 120 }, Increment = 1, Suffix = "studs/s",
        CurrentValue = S.WalkSpeed, Flag = "WalkSpeed",
        Callback = function(v) S.WalkSpeed = v end,
    })
    add(Ply, "CreateToggle", {
        Name = "Jump power", CurrentValue = false,
        Callback = function(v)
            local h = getHum()
            if v and h and orig.jump == nil then orig.jump, orig.useJP = h.JumpPower, h.UseJumpPower end
            feat.jump = v
            if not v and h and orig.jump then
                h.JumpPower = orig.jump
                h.UseJumpPower = orig.useJP
            end
        end,
    })
    add(Ply, "CreateSlider", {
        Name = "Jump value", Range = { 50, 250 }, Increment = 5,
        CurrentValue = S.Jump, Flag = "JumpPower",
        Callback = function(v) S.Jump = v end,
    })
    add(Ply, "CreateToggle", {
        Name = "Infinite jump", CurrentValue = false,
        Callback = function(v) feat.ijump = v end,
    })
    add(Ply, "CreateToggle", {
        Name = "Noclip", CurrentValue = false,
        Callback = function(v)
            feat.noclip = v
            if not v then restoreClip() end
        end,
    })
    add(Ply, "CreateDivider")
    add(Ply, "CreateSection", "Utility")
    add(Ply, "CreateToggle", {
        Name = "Instant proximity prompts", CurrentValue = false,
        Callback = function(v)
            if v and not caps.prompt then notify("Prompts", "fireproximityprompt unavailable", 5) end
            feat.instant = v
        end,
    })
    add(Ply, "CreateToggle", {
        Name = "Player ESP (highlight)", CurrentValue = false,
        Callback = function(v) espSet(v) end,
    })
end

-- Teleport -----------------------------------------------------------
local Tp = newTab("Teleport")
if Tp then
    add(Tp, "CreateButton", {
        Name = "My ice hole",
        Callback = function()
            local h = myHole()
            if h then teleportTo(anchorCFrame(h), "ice hole")
            else notify("Teleport", "No hole claimed for you", 4) end
        end,
    })
    for _, p in ipairs(CONFIG.Places) do
        add(Tp, "CreateButton", {
            Name = p[1],
            Callback = function()
                local inst = walkPath(workspace, p[2])
                if inst then teleportTo(anchorCFrame(inst), p[1])
                else notify("Teleport", p[1] .. " not found", 4) end
            end,
        })
    end
end

-- Stats --------------------------------------------------------------
local Info = newTab("Stats")
if Info then statsPara = add(Info, "CreateParagraph", { Title = "Session", Content = "loading..." }) end
task.spawn(function()
    local ls = LP:FindFirstChild("leaderstats") or LP:WaitForChild("leaderstats", 15)
    local function stat(n)
        local v = ls and ls:FindFirstChild(n)
        return v and tonumber(v.Value) or 0
    end
    local base = { Coins = stat("Coins"), Gems = stat("Gems"), t = os.clock() }
    while alive do
        if macroFull then
            macroFull = false
            recording = nil
            notify("Recorder", "Step limit (" .. CONFIG.MaxMacroSteps .. ") reached, recording stopped.", 6)
        end
        if statsPara then
            local mins = math.max((os.clock() - base.t) / 60, 1 / 60)
            local gc = stat("Coins") - base.Coins
            pcall(function()
                statsPara:Set({
                    Title = "Session",
                    Content = ("Coins: %s (%s%s, ~%s/h)\nGems: %s (%s%s)\nLuck: %s\nElapsed: %.1f min"):format(
                        abbr(stat("Coins")), gc >= 0 and "+" or "", abbr(gc), abbr(gc / mins * 60),
                        abbr(stat("Gems")), (stat("Gems") - base.Gems) >= 0 and "+" or "", abbr(stat("Gems") - base.Gems),
                        tostring(stat("Luck %")), mins),
                })
            end)
        end
        if logPara and liveLog then
            pcall(function() logPara:Set({ Title = "Last calls", Content = logText() }) end)
        end
        task.wait(1)
    end
end)

-- Settings -----------------------------------------------------------
local function unload()
    if not alive then return end
    alive = false
    recording, liveLog = nil, false
    farm.on = false
    farmStop()
    espSet(false)
    local h = getHum()
    if h then
        if orig.speed then h.WalkSpeed = orig.speed end
        if orig.jump then h.JumpPower = orig.jump h.UseJumpPower = orig.useJP end
    end
    restoreClip()
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    if env.__IFH_CAPTURE == capture then env.__IFH_CAPTURE = nil end
    if env.__IFH_UNLOAD == unload then env.__IFH_UNLOAD = nil end
    pcall(function() Rayfield:Destroy() end)
end
env.__IFH_UNLOAD = unload

local Set = newTab("Settings")
if Set then
    add(Set, "CreateButton", { Name = "Unload hub", Callback = unload })
    add(Set, "CreateButton", {
        Name = "Rejoin server",
        Callback = function()
            if TeleportService then
                pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
            end
        end,
    })
    add(Set, "CreateLabel", "Show/hide the window: RightShift (or the on-screen button).")
    add(Set, "CreateLabel", "Unload leaves the namecall hook as a pass-through.")
end

-- flush notifications queued before the window existed, then restore saved settings
for _, n in ipairs(noteQueue) do notify(n[1], n[2], n[3]) end
noteQueue = {}
pcall(function() Rayfield:LoadConfiguration() end)
notify("Ice Fishing Hub", "Loaded. Use Macros tab if Input mode does not fit the game.", 6)
