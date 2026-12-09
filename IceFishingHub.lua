--[[
    Ice Fishing Simulator - Rayfield hub
    Target: the place supplied as Ice_Fishing_Simulator__1796698087.rbxlx

    STATUS: written + Lua syntax-checked only. NOT run against the live game.
    The supplied place file has every script Source stripped, so remote
    argument shapes could not be read. Anything that depends on them is
    learned at runtime (Macros tab) instead of guessed.

    Executor requirements (feature-detected, degraded with a notice):
      loadstring, game:HttpGet, hookmetamethod, getnamecallmethod, checkcaller,
      newcclosure, fireproximityprompt, firetouchinterest, gethui (optional)
]]

------------------------------------------------------------------------
-- CONFIG: every game-specific name lives here (taken from the .rbxlx tree)
------------------------------------------------------------------------
local CONFIG = {
    RayfieldUrl    = "https://sirius.menu/rayfield",
    RemotesFolder  = "Remotes",                         -- ReplicatedStorage.Remotes
    -- incoming RemoteEvents used as a "bite / minigame started" signal
    FishingEvents  = { "Fishing", "FishGame12" },
    RodRemoteName  = "CommunicationRemote",             -- RemoteEvent inside the rod
    -- remotes in Remotes that are noise for macro recording
    SpyIgnore = {
        Chat = true, CameraManager = true, Settings = true, DayNight = true,
        Boombox = true, Notifications = true, GuiManager = true,
        FishNotifications = true, CurrencyAnimation = true, Color = true,
        UpdateEquippedTool = true, DisableMovement = true,
        DisableScreenControls = true, SetInventoryPage = true,
    },
    RodNamePatterns = { "rod", "pole", "fishing" },     -- Tool name match (lowercase)
    SellPartName   = "SellPart",                        -- Workspace.FishMarket.SellPart
    MarketPath     = { "FishMarket" },
    TalkPath       = { "FishMarket", "Billy", "DialogueAnchor", "Talk" }, -- ProximityPrompt
    HolesFolder    = "IceHoles",                        -- Workspace.IceHoles.<n>.<PlayerName>
    Places = {                                          -- teleport list (Workspace paths)
        { "Fish Market",      { "FishMarket" } },
        { "Shop",             { "Shop" } },
        { "Lookout Trail",    { "LookoutTrail" } },
        { "Cave Obby",        { "CaveObby" } },
        { "Mountain Coaster", { "MountainCoaster" } },
    },
    MinReplayDelay = 0.15,   -- game ships a RateLimiter module; never replay faster than this
}

------------------------------------------------------------------------
-- Services / state
------------------------------------------------------------------------
local Players       = game:GetService("Players")
local RS            = game:GetService("ReplicatedStorage")
local RunService    = game:GetService("RunService")
local UIS           = game:GetService("UserInputService")
local VIM           = game:GetService("VirtualInputManager")
local VirtualUser   = game:GetService("VirtualUser")
local PPS           = game:GetService("ProximityPromptService")
local CoreGui       = game:GetService("CoreGui")
local LP            = Players.LocalPlayer
local unpack        = table.unpack or unpack

local alive = true
local conns = {}
local function track(c) conns[#conns + 1] = c; return c end

local S = {                       -- runtime settings (UI writes here)
    Mode = "Input (cast/reel)", BiteTimeout = 12, ReelSeconds = 6,
    HoldTime = 0.25, ReleaseTime = 0.1, Cooldown = 1.5, MouseSim = true,
    AutoSell = false, SellEvery = 120,
    WalkSpeed = 24, Jump = 60, KeepTiming = false, MinDelay = CONFIG.MinReplayDelay,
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

local function getHRP()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function anchorCFrame(inst)
    if not inst then return nil end
    if inst:IsA("Model") then return inst:GetPivot() end
    if inst:IsA("BasePart") then return inst.CFrame end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("BasePart") then return d.CFrame end
    end
    return nil
end

local function fmt(v)
    local t = typeof(v)
    if t == "Instance" then return "<" .. v:GetFullName() .. ">" end
    if t == "string" then return string.format("%q", v) end
    return tostring(v)
end

local notify -- assigned after Rayfield loads

------------------------------------------------------------------------
-- Load Rayfield + validate target
------------------------------------------------------------------------
local okLoad, Rayfield = pcall(function()
    return loadstring(game:HttpGet(CONFIG.RayfieldUrl))()
end)
if not okLoad or type(Rayfield) ~= "table" then
    warn("[IceFishingHub] Rayfield failed to load: " .. tostring(Rayfield))
    return
end
notify = function(title, content, dur)
    Rayfield:Notify({ Title = title, Content = content, Duration = dur or 5 })
end

local remotesFolder = RS:FindFirstChild(CONFIG.RemotesFolder)
if not remotesFolder then
    notify("Wrong game or game updated",
        "ReplicatedStorage." .. CONFIG.RemotesFolder .. " not found. Update CONFIG before use.", 10)
    return
end

local caps = {
    hook   = hookmetamethod and getnamecallmethod and checkcaller and newcclosure,
    prompt = fireproximityprompt,
    touch  = firetouchinterest,
}

------------------------------------------------------------------------
-- Remote watching: incoming (bite signal) + outgoing (macro recorder)
------------------------------------------------------------------------
local watched = {}            -- [RemoteInstance] = true (outgoing capture set)
local lastFishEvent = 0       -- os.clock() of last incoming fishing event
local logIncoming = false
local recording = nil         -- nil | "Catch" | "Sell"
local Macros = { Catch = {}, Sell = {} }

local function watchRemote(r)
    if not (r:IsA("RemoteEvent") or r:IsA("RemoteFunction")) then return end
    if CONFIG.SpyIgnore[r.Name] then return end
    watched[r] = true
end

for _, r in ipairs(remotesFolder:GetChildren()) do watchRemote(r) end
track(remotesFolder.ChildAdded:Connect(watchRemote))

local function listenIncoming(r)
    if r:IsA("RemoteEvent") then
        track(r.OnClientEvent:Connect(function(...)
            lastFishEvent = os.clock()
            if logIncoming then
                local a = table.pack(...)
                local parts = {}
                for i = 1, a.n do parts[i] = fmt(a[i]) end
                print("[IFH <-] " .. r.Name .. "(" .. table.concat(parts, ", ") .. ")")
            end
        end))
    end
end

for _, n in ipairs(CONFIG.FishingEvents) do
    local r = remotesFolder:FindFirstChild(n)
    if r then listenIncoming(r) else notify("Missing remote", n .. " not found in Remotes", 6) end
end

local function hookRodRemotes(root)
    for _, d in ipairs(root:GetDescendants()) do
        if d.Name == CONFIG.RodRemoteName and d:IsA("RemoteEvent") and not watched[d] then
            watched[d] = true
            listenIncoming(d)
        end
    end
end
local function bindCharacter(char)
    hookRodRemotes(char)
    track(char.DescendantAdded:Connect(function(d)
        if d.Name == CONFIG.RodRemoteName and d:IsA("RemoteEvent") then
            watched[d] = true
            listenIncoming(d)
        end
    end))
end
if LP.Character then bindCharacter(LP.Character) end
track(LP.CharacterAdded:Connect(bindCharacter))

if caps.hook then
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local m = getnamecallmethod()
        if alive and recording and (m == "FireServer" or m == "InvokeServer")
            and watched[self] and not checkcaller() then
            local steps = Macros[recording]
            steps[#steps + 1] = { remote = self, kind = m, t = os.clock(), args = table.pack(...) }
        end
        return old(self, ...)
    end))
else
    notify("Recorder unavailable", "Executor lacks hookmetamethod/getnamecallmethod/checkcaller.", 8)
end

------------------------------------------------------------------------
-- Macro playback
------------------------------------------------------------------------
local function playMacro(slot, stopFn)
    local steps = Macros[slot]
    if #steps == 0 then return false end
    for i, st in ipairs(steps) do
        if not alive or (stopFn and stopFn()) then return true end
        if i > 1 then
            local gap = S.KeepTiming and (st.t - steps[i - 1].t) or 0
            task.wait(math.max(gap, S.MinDelay))
        end
        if st.remote and st.remote.Parent then
            local a = st.args
            pcall(function()
                if st.kind == "InvokeServer" then
                    st.remote:InvokeServer(unpack(a, 1, a.n))
                else
                    st.remote:FireServer(unpack(a, 1, a.n))
                end
            end)
        end
    end
    return true
end

------------------------------------------------------------------------
-- Input-driven fishing (no remote args needed)
------------------------------------------------------------------------
local function mousePos()
    local v = workspace.CurrentCamera.ViewportSize
    return v.X / 2, v.Y / 2
end
local function mouse(down)
    local x, y = mousePos()
    VIM:SendMouseButtonEvent(x, y, 0, down, game, 0)
end

local function findRod()
    local override = S.RodName and S.RodName ~= "" and S.RodName:lower() or nil
    for _, holder in ipairs({ LP.Character, LP.Backpack }) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then
                    local n = t.Name:lower()
                    if override then
                        if n == override then return t end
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
    local rod = findRod()
    if not rod then return nil end
    if rod.Parent ~= LP.Character then
        local h = getHum()
        if h then h:EquipTool(rod) task.wait(0.4) end
    end
    return rod.Parent == LP.Character and rod or nil
end

local function fishCycle(stopFn)
    local rod = ensureRod()
    if not rod then
        task.wait(1)
        return false, "no rod found (set Rod tool name in Farm tab)"
    end
    local t0 = os.clock()
    pcall(function() rod:Activate() end)
    if S.MouseSim then mouse(true) task.wait(0.05) mouse(false) end
    -- wait for a bite signal; if none ever arrives, fall through to reel anyway
    while os.clock() - t0 < S.BiteTimeout and lastFishEvent < t0 do
        if not alive or stopFn() then return true end
        task.wait(0.1)
    end
    local t1 = os.clock()
    while os.clock() - t1 < S.ReelSeconds do
        if not alive or stopFn() then break end
        pcall(function() rod:Activate() end)
        if S.MouseSim then mouse(true) end
        task.wait(S.HoldTime)
        if S.MouseSim then mouse(false) end
        task.wait(S.ReleaseTime)
    end
    if S.MouseSim then mouse(false) end
    task.wait(S.Cooldown)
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
    if talk and caps.prompt then fireproximityprompt(talk) end
    task.wait(1.5)
    hrp.CFrame = back
    return true
end

local function doSell(stopFn)
    if #Macros.Sell > 0 then return playMacro("Sell", stopFn) end
    return sellByTeleport()
end

------------------------------------------------------------------------
-- Auto farm loop
------------------------------------------------------------------------
local farmToken = 0
local farmToggle
local function startFarm()
    farmToken = farmToken + 1
    local tok = farmToken
    local function stopped() return farmToken ~= tok end
    task.spawn(function()
        local lastSell = os.clock()
        while alive and not stopped() do
            local ok, err = pcall(function()
                if S.Mode == "Macro replay (Catch slot)" then
                    if not playMacro("Catch", stopped) then
                        notify("Auto farm", "Catch macro slot is empty. Record one first.", 6)
                        farmToken = farmToken + 1
                        if farmToggle then farmToggle:Set(false) end
                        return
                    end
                    task.wait(S.Cooldown)
                else
                    local _, why = fishCycle(stopped)
                    if why then notify("Auto fish", why, 4) end
                end
                if S.AutoSell and os.clock() - lastSell >= S.SellEvery then
                    local _, why = doSell(stopped)
                    if why then notify("Auto sell", tostring(why), 4) end
                    lastSell = os.clock()
                end
            end)
            if not ok then warn("[IceFishingHub] farm error: " .. tostring(err)) task.wait(1) end
            task.wait(0.05)
        end
    end)
end
local function stopFarm() farmToken = farmToken + 1 end

------------------------------------------------------------------------
-- Player utilities
------------------------------------------------------------------------
local feat = { speed = false, jump = false, ijump = false, noclip = false, esp = false, instant = false }
local origSpeed, origJump
local clipped = {}
local espHL = {}

track(RunService.Heartbeat:Connect(function()
    local h = getHum()
    if h then
        if feat.speed then h.WalkSpeed = S.WalkSpeed end
        if feat.jump then h.UseJumpPower = true h.JumpPower = S.Jump end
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

track(LP.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end))

if caps.prompt then
    track(PPS.PromptButtonHoldBegan:Connect(function(p)
        if feat.instant then fireproximityprompt(p) end
    end))
end

local function espParent()
    return (gethui and gethui()) or CoreGui
end
local function espAttach(plr)
    if plr == LP or espHL[plr] then return end
    local function apply(char)
        if espHL[plr] then espHL[plr]:Destroy() end
        local hl = Instance.new("Highlight")
        hl.FillTransparency = 0.6
        hl.OutlineColor = Color3.new(1, 1, 1)
        hl.Adornee = char
        hl.Parent = espParent()
        espHL[plr] = hl
    end
    if plr.Character then apply(plr.Character) end
    track(plr.CharacterAdded:Connect(function(c) if feat.esp then apply(c) end end))
end
local function espSet(on)
    feat.esp = on
    if on then
        for _, p in ipairs(Players:GetPlayers()) do espAttach(p) end
    else
        for p, hl in pairs(espHL) do hl:Destroy() espHL[p] = nil end
    end
end
track(Players.PlayerAdded:Connect(function(p) if feat.esp then espAttach(p) end end))
track(Players.PlayerRemoving:Connect(function(p)
    if espHL[p] then espHL[p]:Destroy() espHL[p] = nil end
end))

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
-- UI
------------------------------------------------------------------------
local Window = Rayfield:CreateWindow({
    Name = "Ice Fishing Hub",
    LoadingTitle = "Ice Fishing Simulator",
    LoadingSubtitle = "Rayfield",
    ConfigurationSaving = { Enabled = true, FolderName = "IceFishingHub", FileName = "settings" },
    KeySystem = false,
})

-- Farm ---------------------------------------------------------------
local Farm = Window:CreateTab("Farm", "fish")
Farm:CreateSection("Auto farm")
farmToggle = Farm:CreateToggle({
    Name = "Auto farm", CurrentValue = false,
    Callback = function(v) if v then startFarm() else stopFarm() end end,
})
Farm:CreateDropdown({
    Name = "Mode", Options = { "Input (cast/reel)", "Macro replay (Catch slot)" },
    CurrentOption = { S.Mode }, MultipleOptions = false, Flag = "Mode",
    Callback = function(o) S.Mode = o[1] or o end,
})
Farm:CreateInput({
    Name = "Rod tool name (blank = auto-detect)", PlaceholderText = "e.g. exact Tool name",
    RemoveTextAfterFocusLost = false,
    Callback = function(t) S.RodName = t end,
})
Farm:CreateSection("Auto sell")
Farm:CreateToggle({
    Name = "Auto sell", CurrentValue = false,
    Callback = function(v) S.AutoSell = v end,
})
Farm:CreateSlider({
    Name = "Sell every", Range = { 20, 600 }, Increment = 10, Suffix = "s",
    CurrentValue = S.SellEvery, Flag = "SellEvery", Callback = function(v) S.SellEvery = v end,
})
Farm:CreateButton({
    Name = "Sell now",
    Callback = function()
        task.spawn(function()
            local _, why = doSell(function() return false end)
            if why then notify("Sell", tostring(why), 4) end
        end)
    end,
})
Farm:CreateSection("Input mode timing")
Farm:CreateToggle({
    Name = "Simulate mouse click (cast/reel)", CurrentValue = true, Flag = "MouseSim",
    Callback = function(v) S.MouseSim = v end,
})
Farm:CreateSlider({
    Name = "Bite timeout", Range = { 3, 40 }, Increment = 1, Suffix = "s",
    CurrentValue = S.BiteTimeout, Flag = "BiteTimeout", Callback = function(v) S.BiteTimeout = v end,
})
Farm:CreateSlider({
    Name = "Reel duration", Range = { 1, 30 }, Increment = 1, Suffix = "s",
    CurrentValue = S.ReelSeconds, Flag = "ReelSeconds", Callback = function(v) S.ReelSeconds = v end,
})
Farm:CreateSlider({
    Name = "Hold time", Range = { 5, 100 }, Increment = 5, Suffix = "x0.01s",
    CurrentValue = S.HoldTime * 100, Flag = "HoldTime", Callback = function(v) S.HoldTime = v / 100 end,
})
Farm:CreateSlider({
    Name = "Release time", Range = { 5, 100 }, Increment = 5, Suffix = "x0.01s",
    CurrentValue = S.ReleaseTime * 100, Flag = "ReleaseTime", Callback = function(v) S.ReleaseTime = v / 100 end,
})
Farm:CreateSlider({
    Name = "Cooldown between casts", Range = { 0, 10 }, Increment = 0.5, Suffix = "s",
    CurrentValue = S.Cooldown, Flag = "Cooldown", Callback = function(v) S.Cooldown = v end,
})

-- Macros -------------------------------------------------------------
local Mac = Window:CreateTab("Macros", "circle-dot")
Mac:CreateParagraph({
    Title = "How to use",
    Content = "Pick a slot, turn Record on, perform that action once by hand in game "
        .. "(one full catch, or one sell), turn Record off. Replay / Auto farm then re-fires "
        .. "the exact remote calls captured. Calls carrying one-time tokens or Instances "
        .. "that expire may be rejected by the server.",
})
local slot = "Catch"
local macStatus = Mac:CreateLabel("Catch: 0 steps | Sell: 0 steps")
local function refreshStatus()
    macStatus:Set(("Catch: %d steps | Sell: %d steps"):format(#Macros.Catch, #Macros.Sell))
end
Mac:CreateDropdown({
    Name = "Slot", Options = { "Catch", "Sell" }, CurrentOption = { "Catch" },
    MultipleOptions = false, Callback = function(o) slot = o[1] or o end,
})
Mac:CreateToggle({
    Name = "Record", CurrentValue = false,
    Callback = function(v)
        if v then
            if not caps.hook then notify("Recorder", "Executor lacks the hooks required.", 6) return end
            Macros[slot] = {}
            recording = slot
            notify("Recording " .. slot, "Do the action in game now.", 4)
        else
            recording = nil
            refreshStatus()
            notify("Recording stopped", slot .. ": " .. #Macros[slot] .. " calls captured", 4)
        end
    end,
})
Mac:CreateButton({
    Name = "Replay slot once",
    Callback = function()
        task.spawn(function()
            if not playMacro(slot) then notify("Macro", slot .. " slot is empty", 4) end
        end)
    end,
})
Mac:CreateButton({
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
Mac:CreateToggle({
    Name = "Keep recorded timing", CurrentValue = false,
    Callback = function(v) S.KeepTiming = v end,
})
Mac:CreateSlider({
    Name = "Min delay between steps", Range = { 15, 200 }, Increment = 5, Suffix = "x0.01s",
    CurrentValue = CONFIG.MinReplayDelay * 100, Flag = "MinDelay",
    Callback = function(v) S.MinDelay = math.max(v / 100, CONFIG.MinReplayDelay) end,
})
Mac:CreateToggle({
    Name = "Log incoming fishing events to console", CurrentValue = false,
    Callback = function(v) logIncoming = v end,
})
Mac:CreateButton({ Name = "Clear both slots", Callback = function()
    Macros.Catch, Macros.Sell = {}, {}
    refreshStatus()
end })

-- Player -------------------------------------------------------------
local Ply = Window:CreateTab("Player", "user")
Ply:CreateToggle({
    Name = "Walk speed", CurrentValue = false,
    Callback = function(v)
        local h = getHum()
        if v and h then origSpeed = origSpeed or h.WalkSpeed end
        feat.speed = v
        if not v and h and origSpeed then h.WalkSpeed = origSpeed end
    end,
})
Ply:CreateSlider({
    Name = "Speed value", Range = { 16, 120 }, Increment = 1, CurrentValue = S.WalkSpeed,
    Flag = "WalkSpeed", Callback = function(v) S.WalkSpeed = v end,
})
Ply:CreateToggle({
    Name = "Jump power", CurrentValue = false,
    Callback = function(v)
        local h = getHum()
        if v and h then origJump = origJump or h.JumpPower end
        feat.jump = v
        if not v and h and origJump then h.JumpPower = origJump end
    end,
})
Ply:CreateSlider({
    Name = "Jump value", Range = { 50, 250 }, Increment = 5, CurrentValue = S.Jump,
    Flag = "Jump", Callback = function(v) S.Jump = v end,
})
Ply:CreateToggle({ Name = "Infinite jump", CurrentValue = false, Callback = function(v) feat.ijump = v end })
Ply:CreateToggle({
    Name = "Noclip", CurrentValue = false,
    Callback = function(v)
        feat.noclip = v
        if not v then
            for p in pairs(clipped) do if p.Parent then p.CanCollide = true end clipped[p] = nil end
        end
    end,
})
Ply:CreateToggle({
    Name = "Instant proximity prompts", CurrentValue = false,
    Callback = function(v)
        if v and not caps.prompt then notify("Prompts", "fireproximityprompt unavailable", 5) end
        feat.instant = v
    end,
})
Ply:CreateToggle({ Name = "Player ESP (highlight)", CurrentValue = false, Callback = espSet })

-- Teleport -----------------------------------------------------------
local Tp = Window:CreateTab("Teleport", "map-pin")
Tp:CreateButton({
    Name = "My ice hole",
    Callback = function()
        local h = myHole()
        if h then teleportTo(anchorCFrame(h), "ice hole") else notify("Teleport", "No hole claimed for you", 4) end
    end,
})
for _, p in ipairs(CONFIG.Places) do
    Tp:CreateButton({
        Name = p[1],
        Callback = function()
            local inst = walkPath(workspace, p[2])
            if inst then teleportTo(anchorCFrame(inst), p[1]) else notify("Teleport", p[1] .. " not found", 4) end
        end,
    })
end

-- Stats --------------------------------------------------------------
local Info = Window:CreateTab("Stats", "bar-chart")
local statsPara = Info:CreateParagraph({ Title = "Session", Content = "loading..." })
local ls = LP:FindFirstChild("leaderstats") or LP:WaitForChild("leaderstats", 10)
local function stat(n)
    local v = ls and ls:FindFirstChild(n)
    return v and v.Value or 0
end
local base = { Coins = stat("Coins"), Gems = stat("Gems"), t = os.clock() }
task.spawn(function()
    while alive do
        local mins = math.max((os.clock() - base.t) / 60, 1 / 60)
        local gc = stat("Coins") - base.Coins
        statsPara:Set({
            Title = "Session",
            Content = ("Coins: %s (%+d, ~%d/h)\nGems: %s (%+d)\nLuck %%: %s\nElapsed: %.1f min")
                :format(tostring(stat("Coins")), gc, math.floor(gc / mins * 60),
                    tostring(stat("Gems")), stat("Gems") - base.Gems,
                    tostring(stat("Luck %")), mins),
        })
        task.wait(1)
    end
end)

-- Settings -----------------------------------------------------------
local Set = Window:CreateTab("Settings", "settings")
Set:CreateButton({
    Name = "Unload hub",
    Callback = function()
        alive = false
        recording = nil
        stopFarm()
        espSet(false)
        local h = getHum()
        if h then
            if origSpeed then h.WalkSpeed = origSpeed end
            if origJump then h.JumpPower = origJump end
        end
        for p in pairs(clipped) do if p.Parent then p.CanCollide = true end end
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        Rayfield:Destroy()
    end,
})
Set:CreateLabel("Unload leaves the namecall hook installed as a pass-through.")

Rayfield:LoadConfiguration()
notify("Ice Fishing Hub", "Loaded. Record Catch/Sell macros in the Macros tab if Input mode does not fit.", 6)
