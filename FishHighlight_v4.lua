--[[
  ╔══════════════════════════════════════════════════════════╗
  ║    LOCKED IN FISHING — Fish Highlight v4  (Rayfield)    ║
  ║    Executor paste  ·  zero-lag  ·  mobile-ready         ║
  ╚══════════════════════════════════════════════════════════╝

  NEW IN v4
  ─────────
  • No range limit by default — highlights fish across the entire map
  • Range limiter toggle + slider (50–5000 studs) you can flip on/off
  • Held-fish filter — fish inside a player's HeldFishVisuals / character
    are automatically skipped so they don't get highlighted
  • Billboard labels — floating name + distance tag above each fish
  • Player ESP — highlight every player's character on the map
  • Auto-teleport — keeps warping to the nearest selected fish on a timer
  • Spawn alert — Rayfield notification fires when a selected species spawns
  • Outline-only mode — strip the fill for a clean edge highlight
  • Select / Deselect per category quick buttons

  FISH NAMING HANDLED
  ───────────────────
    Fish_MahiMahi        → MahiMahi
    Tarpon_Rig_Original  → Tarpon
    Juvenile Tarpon      → JuvenileTarpon   (spaces stripped)
    Black Grouper        → BlackGrouper
    Mahi-Mahi            → MahiMahi         (hyphens stripped)
    Snook / Mullet       → exact
]]

-- ── load Rayfield ─────────────────────────────────────────────────────────────
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- ── services ──────────────────────────────────────────────────────────────────
local Players        = game:GetService("Players")
local RunService     = game:GetService("RunService")

local LP = Players.LocalPlayer

-- ── CONFIG ────────────────────────────────────────────────────────────────────
local CFG = {
    outlineColor    = Color3.fromRGB(0,   220, 255),
    fillColor       = Color3.fromRGB(30,  170, 255),
    fillTrans       = 0.80,
    outlineOnly     = false,   -- true = no fill
    teleportOffset  = Vector3.new(0, 6, 0),
    scanChunk       = 150,

    -- Range limit (optional)
    rangeEnabled    = false,
    rangeMax        = 500,     -- studs

    -- Held fish filter
    filterHeld      = true,

    -- Billboard labels
    billboardEnabled = true,

    -- Player ESP
    playerESP        = false,
    playerColor      = Color3.fromRGB(255, 80, 80),

    -- Auto-teleport
    autoTeleport     = false,
    autoTeleportSec  = 3,     -- seconds between warps

    -- Spawn alert
    spawnAlert       = true,
}

-- ── FISH REGISTRY ─────────────────────────────────────────────────────────────
local CATEGORIES = {
    { name = "Sharks",          icon = "fish-symbol" },
    { name = "Billfish",        icon = "sailboat"    },
    { name = "Pelagic",         icon = "waves"       },
    { name = "Reef & Inshore",  icon = "anchor"      },
    { name = "Grouper & Snap",  icon = "layers"      },
    { name = "Freshwater",      icon = "leaf"        },
}

local FISH = {
    -- Sharks
    { key="BonnetheadShark",   label="Bonnethead Shark",   cat=1 },
    { key="BullShark",         label="Bull Shark",         cat=1 },
    { key="LemonShark",        label="Lemon Shark",        cat=1 },
    { key="NurseShark",        label="Nurse Shark",        cat=1 },
    -- Billfish
    { key="BlueMarlin",        label="Blue Marlin",        cat=2 },
    { key="Sailfish",          label="Sailfish",           cat=2 },
    { key="WhiteMarlin",       label="White Marlin",       cat=2 },
    -- Pelagic
    { key="Amberjack",         label="Amberjack",          cat=3 },
    { key="Barracuda",         label="Barracuda",          cat=3 },
    { key="BlackfinTuna",      label="Blackfin Tuna",      cat=3 },
    { key="Bonito",            label="Bonito",             cat=3 },
    { key="CeroMackerel",      label="Cero Mackerel",      cat=3 },
    { key="Cobia",             label="Cobia",              cat=3 },
    { key="CrevalleJack",      label="Crevalle Jack",      cat=3 },
    { key="GreatBarracuda",    label="Great Barracuda",    cat=3 },
    { key="Kingfish",          label="Kingfish",           cat=3 },
    { key="MahiMahi",          label="Mahi Mahi",          cat=3 },
    { key="OceanSunfish",      label="Ocean Sunfish",      cat=3 },
    { key="Permit",            label="Permit",             cat=3 },
    { key="Pompano",           label="Pompano",            cat=3 },
    { key="Sawfish",           label="Sawfish",            cat=3 },
    { key="SkipjackTuna",      label="Skipjack Tuna",      cat=3 },
    { key="SpanishMackerel",   label="Spanish Mackerel",   cat=3 },
    { key="Wahoo",             label="Wahoo",              cat=3 },
    { key="YellowfinTuna",     label="Yellowfin Tuna",     cat=3 },
    -- Reef & Inshore
    { key="BlueCrab",          label="Blue Crab",          cat=4 },
    { key="Bonefish",          label="Bonefish",           cat=4 },
    { key="Grunt",             label="Grunt",              cat=4 },
    { key="Hogfish",           label="Hogfish",            cat=4 },
    { key="JuvenileTarpon",    label="Juvenile Tarpon",    cat=4 },
    { key="Ladyfish",          label="Ladyfish",           cat=4 },
    { key="Mojarra",           label="Mojarra",            cat=4 },
    { key="MorayEel",          label="Moray Eel",          cat=4 },
    { key="Mullet",            label="Mullet",             cat=4 },
    { key="Needlefish",        label="Needlefish",         cat=4 },
    { key="Parrotfish",        label="Parrotfish",         cat=4 },
    { key="Redfish",           label="Redfish",            cat=4 },
    { key="SergeantMajor",     label="Sergeant Major",     cat=4 },
    { key="Sheepshead",        label="Sheepshead",         cat=4 },
    { key="Snook",             label="Snook",              cat=4 },
    { key="SouthernStingray",  label="Southern Stingray",  cat=4 },
    { key="SpottedSeatrout",   label="Spotted Seatrout",   cat=4 },
    { key="Tarpon",            label="Tarpon",             cat=4 },
    { key="Tilapia",           label="Tilapia",            cat=4 },
    { key="Tripletail",        label="Tripletail",         cat=4 },
    { key="YellowtailSnapper", label="Yellowtail Snapper", cat=4 },
    -- Grouper & Snapper
    { key="BlackGrouper",      label="Black Grouper",      cat=5 },
    { key="GoliathGrouper",    label="Goliath Grouper",    cat=5 },
    { key="HardheadCatfish",   label="Hardhead Catfish",   cat=5 },
    { key="LaneSnapper",       label="Lane Snapper",       cat=5 },
    { key="MangroveSnapper",   label="Mangrove Snapper",   cat=5 },
    { key="PeacockBass",       label="Peacock Bass",       cat=5 },
    { key="RedGrouper",        label="Red Grouper",        cat=5 },
    -- Freshwater
    { key="Arapaima",          label="Arapaima",           cat=6 },
    { key="Bluegill",          label="Bluegill",           cat=6 },
    { key="ClownKnifefish",    label="Clown Knifefish",    cat=6 },
    { key="FloridaGar",        label="Florida Gar",        cat=6 },
    { key="LargemouthBass",    label="Largemouth Bass",    cat=6 },
    { key="SilverArowana",     label="Silver Arowana",     cat=6 },
    { key="Snakehead",         label="Snakehead",          cat=6 },
}

-- ── STATE ─────────────────────────────────────────────────────────────────────
local selected      = {}   -- key    -> bool
local fishCache     = {}   -- Model  -> key
local activeHL      = {}   -- Model  -> Highlight
local activeBB      = {}   -- Model  -> BillboardGui
local playerHL      = {}   -- Player -> Highlight on their character
local toggleRefs    = {}   -- key    -> Rayfield toggle ref
local statusLabel   = nil
local autoTeleConn  = nil  -- running task for auto-teleport

for _, f in ipairs(FISH) do selected[f.key] = false end

-- ── NAME MATCHING ─────────────────────────────────────────────────────────────
local function normalise(s) return (s:gsub("[-% ]+", "")) end

local function getMatchingKey(raw)
    if selected[raw] ~= nil then return raw end

    local afterFish = raw:match("^Fish_(.+)$")
    if afterFish then
        if selected[afterFish] ~= nil then return afterFish end
        local n = normalise(afterFish)
        if selected[n] ~= nil then return n end
    end

    local beforeRig = raw:match("^(.-)_Rig_")
    if beforeRig and selected[beforeRig] ~= nil then return beforeRig end

    local norm = normalise(raw)
    if selected[norm] ~= nil then return norm end

    local afterFishNorm = norm:match("^Fish(.+)$")
    if afterFishNorm and selected[afterFishNorm] ~= nil then return afterFishNorm end

    local leading = raw:match("^([A-Za-z]+)")
    if leading and leading ~= raw and selected[leading] ~= nil then return leading end

    return nil
end

-- ── HELD FISH DETECTION ───────────────────────────────────────────────────────
-- Fish are "held" when their model is reparented inside a player character's
-- HeldFishVisuals folder, or inside any character Model in workspace.
local function isHeldByPlayer(model)
    if not CFG.filterHeld then return false end
    local p = model.Parent
    while p and p ~= game.Workspace do
        if p.Name == "HeldFishVisuals" then return true end
        -- if the ancestor is a character (has a Humanoid), it's held
        if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
            return true
        end
        p = p.Parent
    end
    return false
end

-- ── RANGE CHECK ───────────────────────────────────────────────────────────────
local function getCharPos()
    local char = LP.Character
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    return hrp and hrp.Position or nil
end

local function inRange(model)
    if not CFG.rangeEnabled then return true end
    local myPos = getCharPos()
    if not myPos then return true end
    local ok, cf = pcall(function() return model:GetPivot() end)
    local pos = (ok and cf) and cf.Position or nil
    if not pos then
        for _, v in ipairs(model:GetDescendants()) do
            if v:IsA("BasePart") then pos = v.Position; break end
        end
    end
    if not pos then return false end
    return (pos - myPos).Magnitude <= CFG.rangeMax
end

-- ── FILTER PASS ───────────────────────────────────────────────────────────────
local function shouldHighlight(model, key)
    return selected[key]
        and not isHeldByPlayer(model)
        and inRange(model)
end

-- ── BILLBOARD HELPERS ─────────────────────────────────────────────────────────
local function getLabelPos(model)
    local ok, cf = pcall(function() return model:GetPivot() end)
    return (ok and cf) and cf.Position or nil
end

local function getFishLabel(key)
    for _, f in ipairs(FISH) do
        if f.key == key then return f.label end
    end
    return key
end

local function getDistStr(model)
    local myPos = getCharPos()
    if not myPos then return "" end
    local ok, cf = pcall(function() return model:GetPivot() end)
    local pos = (ok and cf) and cf.Position or nil
    if not pos then return "" end
    local d = math.floor((pos - myPos).Magnitude)
    return "  "..d.." studs"
end

local function makeBillboard(model, key)
    if not CFG.billboardEnabled then return end
    if activeBB[model] then return end

    -- find an attachment point
    local part = nil
    local ok, pp = pcall(function() return model.PrimaryPart end)
    if ok and pp then part = pp end
    if not part then
        for _, v in ipairs(model:GetDescendants()) do
            if v:IsA("BasePart") then part = v; break end
        end
    end
    if not part then return end

    local bb = Instance.new("BillboardGui")
    bb.Name              = "FishESP_BB"
    bb.Size              = UDim2.new(0, 120, 0, 36)
    bb.StudsOffset       = Vector3.new(0, 3.5, 0)
    bb.AlwaysOnTop       = true
    bb.LightInfluence    = 0
    bb.ResetOnSpawn      = false
    bb.Parent            = part

    local lbl = Instance.new("TextLabel", bb)
    lbl.Size              = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3        = CFG.outlineColor
    lbl.Font              = Enum.Font.GothamBold
    lbl.TextSize          = 13
    lbl.Text              = getFishLabel(key)..getDistStr(model)
    lbl.TextStrokeTransparency = 0
    lbl.TextStrokeColor3  = Color3.new(0, 0, 0)

    activeBB[model] = bb
end

local function removeBillboard(model)
    local bb = activeBB[model]
    if bb then pcall(function() bb:Destroy() end); activeBB[model] = nil end
end

local function updateBillboardColors()
    for model, bb in pairs(activeBB) do
        local lbl = bb:FindFirstChildOfClass("TextLabel")
        if lbl then lbl.TextColor3 = CFG.outlineColor end
    end
end

-- update distances on all billboards every 2 seconds
task.spawn(function()
    while true do
        task.wait(2)
        for model, bb in pairs(activeBB) do
            local key = fishCache[model]
            if key then
                local lbl = bb:FindFirstChildOfClass("TextLabel")
                if lbl then
                    lbl.Text = getFishLabel(key)..getDistStr(model)
                end
            end
        end
    end
end)

-- ── HIGHLIGHT HELPERS ─────────────────────────────────────────────────────────
local function addHL(model, key)
    if not activeHL[model] then
        local ok, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.OutlineColor        = CFG.outlineColor
            h.FillColor           = CFG.fillColor
            h.FillTransparency    = CFG.outlineOnly and 1 or CFG.fillTrans
            h.OutlineTransparency = 0
            h.DepthMode           = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent              = model
            return h
        end)
        if ok then activeHL[model] = hl end
    end
    makeBillboard(model, key)
end

local function removeHL(model)
    local hl = activeHL[model]
    if hl then pcall(function() hl:Destroy() end); activeHL[model] = nil end
    removeBillboard(model)
end

local function totalLit()
    local n = 0
    for _ in pairs(activeHL) do n += 1 end
    return n
end

local function refreshStatusLabel()
    if not statusLabel then return end
    local n = totalLit()
    statusLabel:Set(n > 0 and (n .. " fish currently highlighted") or "No fish selected")
end

-- ── APPLY HIGHLIGHTS ─────────────────────────────────────────────────────────
local function applyHighlights()
    for model, key in pairs(fishCache) do
        if shouldHighlight(model, key) then
            addHL(model, key)
        else
            removeHL(model)
        end
    end
    refreshStatusLabel()
end

-- ── PLAYER ESP ───────────────────────────────────────────────────────────────
local function applyPlayerESP()
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP then
            local char = pl.Character
            if char then
                if CFG.playerESP then
                    if not playerHL[pl] then
                        local ok, hl = pcall(function()
                            local h = Instance.new("Highlight")
                            h.OutlineColor        = CFG.playerColor
                            h.FillColor           = CFG.playerColor
                            h.FillTransparency    = 0.75
                            h.OutlineTransparency = 0
                            h.DepthMode           = Enum.HighlightDepthMode.AlwaysOnTop
                            h.Parent              = char
                            return h
                        end)
                        if ok then playerHL[pl] = hl end
                    end
                else
                    if playerHL[pl] then
                        pcall(function() playerHL[pl]:Destroy() end)
                        playerHL[pl] = nil
                    end
                end
            end
        end
    end
end

-- update player ESP when characters spawn/despawn
Players.PlayerAdded:Connect(function(pl)
    pl.CharacterAdded:Connect(function()
        task.defer(applyPlayerESP)
    end)
end)
Players.PlayerRemoving:Connect(function(pl)
    if playerHL[pl] then
        pcall(function() playerHL[pl]:Destroy() end)
        playerHL[pl] = nil
    end
end)
for _, pl in ipairs(Players:GetPlayers()) do
    pl.CharacterAdded:Connect(function() task.defer(applyPlayerESP) end)
end

-- ── EVENT-DRIVEN FISH CACHE ───────────────────────────────────────────────────
game.Workspace.DescendantAdded:Connect(function(desc)
    if not desc:IsA("Model") then return end
    local key = getMatchingKey(desc.Name)
    if not key then return end
    task.defer(function()
        if not desc:IsDescendantOf(game.Workspace) then return end
        fishCache[desc] = key
        if shouldHighlight(desc, key) then
            addHL(desc, key)
            refreshStatusLabel()
            if CFG.spawnAlert and selected[key] then
                Rayfield:Notify({
                    Title   = getFishLabel(key) .. " spawned!",
                    Content = "A " .. getFishLabel(key) .. " just appeared nearby.",
                    Duration = 3,
                    Image   = "fish",
                })
            end
        end
    end)
end)

game.Workspace.DescendantRemoving:Connect(function(desc)
    local key = fishCache[desc]
    if not key then return end
    fishCache[desc] = nil
    if activeHL[desc] then
        removeHL(desc)
        refreshStatusLabel()
    end
end)

-- ── INITIAL SCAN — chunked ────────────────────────────────────────────────────
local function doInitialScan()
    local list  = game.Workspace:GetDescendants()
    local found = 0
    for i, desc in ipairs(list) do
        if desc:IsA("Model") then
            local key = getMatchingKey(desc.Name)
            if key then fishCache[desc] = key; found += 1 end
        end
        if i % CFG.scanChunk == 0 then task.wait() end
    end
    applyHighlights()
    Rayfield:Notify({
        Title    = "Scan complete",
        Content  = found .. " fish models indexed across the entire map.",
        Duration = 4,
        Image    = "fish",
    })
end

-- ── RANGE REFRESH LOOP — re-checks highlights when range is active ────────────
task.spawn(function()
    while true do
        task.wait(1)
        if CFG.rangeEnabled then applyHighlights() end
    end
end)

-- ── MODEL POSITION ────────────────────────────────────────────────────────────
local function getModelPos(model)
    local ok, cf = pcall(function() return model:GetPivot() end)
    if ok and cf then return cf.Position end
    for _, v in ipairs(model:GetDescendants()) do
        if v:IsA("BasePart") then return v.Position end
    end
    return nil
end

-- ── TELEPORT ─────────────────────────────────────────────────────────────────
local function teleportNearest(silent)
    local char = LP.Character
    if not char then
        if not silent then Rayfield:Notify({Title="Error", Content="No character.", Duration=3, Image="alert-circle"}) end
        return false
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local anyOn = false
    for _, v in pairs(selected) do if v then anyOn = true; break end end
    if not anyOn then
        if not silent then Rayfield:Notify({Title="No fish selected", Content="Toggle a fish type first.", Duration=3, Image="info"}) end
        return false
    end

    local myPos  = hrp.Position
    local best, bestDist, bestKey = nil, math.huge, nil

    for model, key in pairs(fishCache) do
        if shouldHighlight(model, key) then
            local pos = getModelPos(model)
            if pos then
                local d = (pos - myPos).Magnitude
                if d < bestDist then bestDist, best, bestKey = d, pos, key end
            end
        end
    end

    if best then
        hrp.CFrame = CFrame.new(best + CFG.teleportOffset)
        if not silent then
            Rayfield:Notify({
                Title   = "Teleported!",
                Content = getFishLabel(bestKey) .. "  ·  " .. math.floor(bestDist) .. " studs",
                Duration = 3,
                Image   = "navigation",
            })
        end
        return true
    else
        if not silent then
            Rayfield:Notify({Title="No fish found", Content="None in range / none spawned.", Duration=3, Image="fish-off"})
        end
        return false
    end
end

-- ── AUTO-TELEPORT ─────────────────────────────────────────────────────────────
local function startAutoTele()
    if autoTeleConn then return end
    autoTeleConn = task.spawn(function()
        while CFG.autoTeleport do
            task.wait(CFG.autoTeleportSec)
            if CFG.autoTeleport then teleportNearest(true) end
        end
        autoTeleConn = nil
    end)
end

local function stopAutoTele()
    CFG.autoTeleport = false
    autoTeleConn = nil
end

-- ═══════════════════════════════════════════════════════════════════════════════
-- ── WINDOW & TABS ─────────────────────────────────────────────────────────────
-- ═══════════════════════════════════════════════════════════════════════════════

local Window = Rayfield:CreateWindow({
    Name              = "Fish Highlight",
    Icon              = "fish",
    LoadingTitle      = "Fish Highlight",
    LoadingSubtitle   = "Locked in Fishing  ·  v4",
    ShowText          = "🎣 Fish Highlight",
    Theme             = "Ocean",
    ConfigurationSaving = {
        Enabled    = true,
        FolderName = "FishHighlight",
        FileName   = "FishConfig_v4",
    },
    Discord  = { Enabled = false, Invite = "", RememberJoins = true },
    KeySystem = false,
})

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 1 — HIGHLIGHTS (all fish as toggles)
-- ─────────────────────────────────────────────────────────────────────────────
local TabHL = Window:CreateTab("Highlights", "fish")

local byCategory = {}
for i in ipairs(CATEGORIES) do byCategory[i] = {} end
for _, f in ipairs(FISH) do table.insert(byCategory[f.cat], f) end

for ci, catData in ipairs(CATEGORIES) do
    local fishInCat = byCategory[ci]
    if #fishInCat > 0 then
        TabHL:CreateSection(catData.name)
        for _, f in ipairs(fishInCat) do
            local t = TabHL:CreateToggle({
                Name         = f.label,
                CurrentValue = false,
                Flag         = "hl_" .. f.key,
                Callback     = function(val)
                    selected[f.key] = val
                    applyHighlights()
                end,
            })
            toggleRefs[f.key] = t
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 2 — TELEPORT
-- ─────────────────────────────────────────────────────────────────────────────
local TabTele = Window:CreateTab("Teleport", "navigation")

TabTele:CreateSection("Manual Teleport")

TabTele:CreateButton({
    Name     = "⟶  Teleport to Nearest Fish",
    Callback = function() teleportNearest(false) end,
})

statusLabel = TabTele:CreateLabel("Select fish in Highlights to begin")

TabTele:CreateSection("Auto-Teleport")

TabTele:CreateToggle({
    Name         = "Auto-Teleport",
    CurrentValue = false,
    Flag         = "autoTele",
    Callback     = function(val)
        CFG.autoTeleport = val
        if val then startAutoTele()
        else stopAutoTele() end
    end,
})

TabTele:CreateSlider({
    Name         = "Interval (seconds)",
    Range        = {1, 15},
    Increment    = 1,
    Suffix       = "s",
    CurrentValue = CFG.autoTeleportSec,
    Flag         = "autoTeleInterval",
    Callback     = function(val)
        CFG.autoTeleportSec = val
    end,
})

TabTele:CreateSection("Quick Select")

TabTele:CreateButton({
    Name     = "Select All Fish",
    Callback = function()
        for _, f in ipairs(FISH) do
            selected[f.key] = true
            if toggleRefs[f.key] then toggleRefs[f.key]:Set(true) end
        end
        applyHighlights()
        Rayfield:Notify({Title="All selected", Content="All 60 species lit.", Duration=3, Image="check-circle"})
    end,
})

TabTele:CreateButton({
    Name     = "Deselect All Fish",
    Callback = function()
        for _, f in ipairs(FISH) do
            selected[f.key] = false
            if toggleRefs[f.key] then toggleRefs[f.key]:Set(false) end
        end
        applyHighlights()
        Rayfield:Notify({Title="Cleared", Content="All highlights off.", Duration=3, Image="x-circle"})
    end,
})

-- Per-category quick buttons
TabTele:CreateSection("Select by Category")
for ci, catData in ipairs(CATEGORIES) do
    local fishInCat = byCategory[ci]
    if #fishInCat > 0 then
        TabTele:CreateButton({
            Name     = "Select — " .. catData.name,
            Callback = function()
                for _, f in ipairs(fishInCat) do
                    selected[f.key] = true
                    if toggleRefs[f.key] then toggleRefs[f.key]:Set(true) end
                end
                applyHighlights()
            end,
        })
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 3 — ESP OPTIONS
-- ─────────────────────────────────────────────────────────────────────────────
local TabESP = Window:CreateTab("ESP Options", "eye")

TabESP:CreateSection("Range Limit")

TabESP:CreateToggle({
    Name         = "Enable Range Limit",
    CurrentValue = CFG.rangeEnabled,
    Flag         = "rangeEnabled",
    Callback     = function(val)
        CFG.rangeEnabled = val
        applyHighlights()
    end,
})

TabESP:CreateSlider({
    Name         = "Max Range (studs)",
    Range        = {50, 5000},
    Increment    = 50,
    Suffix       = " studs",
    CurrentValue = CFG.rangeMax,
    Flag         = "rangeMax",
    Callback     = function(val)
        CFG.rangeMax = val
        if CFG.rangeEnabled then applyHighlights() end
    end,
})

TabESP:CreateSection("Filters")

TabESP:CreateToggle({
    Name         = "Hide Held Fish",
    CurrentValue = CFG.filterHeld,
    Flag         = "filterHeld",
    Callback     = function(val)
        CFG.filterHeld = val
        applyHighlights()
    end,
})

TabESP:CreateToggle({
    Name         = "Spawn Alerts",
    CurrentValue = CFG.spawnAlert,
    Flag         = "spawnAlert",
    Callback     = function(val)
        CFG.spawnAlert = val
    end,
})

TabESP:CreateSection("Billboard Labels")

TabESP:CreateToggle({
    Name         = "Show Fish Name & Distance",
    CurrentValue = CFG.billboardEnabled,
    Flag         = "billboardEnabled",
    Callback     = function(val)
        CFG.billboardEnabled = val
        if not val then
            -- remove all billboards
            for model in pairs(activeBB) do removeBillboard(model) end
        else
            -- re-add billboards to all currently highlighted models
            for model, key in pairs(activeHL) do
                makeBillboard(model, key)
            end
        end
    end,
})

TabESP:CreateSection("Player ESP")

TabESP:CreateToggle({
    Name         = "Highlight Other Players",
    CurrentValue = CFG.playerESP,
    Flag         = "playerESP",
    Callback     = function(val)
        CFG.playerESP = val
        applyPlayerESP()
    end,
})

TabESP:CreateColorPicker({
    Name     = "Player Highlight Color",
    Color    = CFG.playerColor,
    Flag     = "playerColor",
    Callback = function(val)
        CFG.playerColor = val
        -- update existing player highlights
        for _, hl in pairs(playerHL) do
            pcall(function()
                hl.OutlineColor = val
                hl.FillColor    = val
            end)
        end
    end,
})

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 4 — SETTINGS
-- ─────────────────────────────────────────────────────────────────────────────
local TabSet = Window:CreateTab("Settings", "settings")

TabSet:CreateSection("Highlight Appearance")

TabSet:CreateColorPicker({
    Name     = "Outline Color",
    Color    = CFG.outlineColor,
    Flag     = "s_outlineColor",
    Callback = function(val)
        CFG.outlineColor = val
        for _, hl in pairs(activeHL) do
            pcall(function() hl.OutlineColor = val end)
        end
        updateBillboardColors()
    end,
})

TabSet:CreateColorPicker({
    Name     = "Fill Color",
    Color    = CFG.fillColor,
    Flag     = "s_fillColor",
    Callback = function(val)
        CFG.fillColor = val
        for _, hl in pairs(activeHL) do
            pcall(function() hl.FillColor = val end)
        end
    end,
})

TabSet:CreateSlider({
    Name         = "Fill Transparency",
    Range        = {0, 100},
    Increment    = 5,
    Suffix       = "%",
    CurrentValue = math.floor(CFG.fillTrans * 100),
    Flag         = "s_fillTrans",
    Callback     = function(val)
        CFG.fillTrans = val / 100
        if not CFG.outlineOnly then
            for _, hl in pairs(activeHL) do
                pcall(function() hl.FillTransparency = CFG.fillTrans end)
            end
        end
    end,
})

TabSet:CreateToggle({
    Name         = "Outline Only (no fill)",
    CurrentValue = CFG.outlineOnly,
    Flag         = "s_outlineOnly",
    Callback     = function(val)
        CFG.outlineOnly = val
        local trans = val and 1 or CFG.fillTrans
        for _, hl in pairs(activeHL) do
            pcall(function() hl.FillTransparency = trans end)
        end
    end,
})

TabSet:CreateSection("Maintenance")

TabSet:CreateButton({
    Name     = "Re-scan Entire Map",
    Callback = function()
        for model in pairs(activeHL) do removeHL(model) end
        fishCache = {}; activeHL = {}; activeBB = {}
        Rayfield:Notify({Title="Re-scanning…", Content="Walking the full map.", Duration=2, Image="refresh-cw"})
        task.spawn(doInitialScan)
    end,
})

TabSet:CreateLabel("Fish Highlight v4  ·  Rayfield  ·  hibuilt by olivia")

-- ── boot ──────────────────────────────────────────────────────────────────────
Rayfield:LoadConfiguration()

task.defer(function()
    -- sync saved toggle values into selected[]
    for _, f in ipairs(FISH) do
        local flag = "hl_" .. f.key
        if Rayfield.Flags and Rayfield.Flags[flag] ~= nil then
            selected[f.key] = Rayfield.Flags[flag]
        end
    end
    task.spawn(doInitialScan)
    applyPlayerESP()
end)
