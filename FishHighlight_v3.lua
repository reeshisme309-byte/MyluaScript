--[[
  ╔══════════════════════════════════════════════════════════╗
  ║        LOCKED IN FISHING — Fish Highlight v3.0          ║
  ║        Executor-compatible · Drop or loadstring         ║
  ╚══════════════════════════════════════════════════════════╝
  Paste into any executor (Synapse, KRNL, Script-Ware, etc.)
  or place inside a LocalScript in StarterPlayerScripts.

  Fish naming patterns handled:
    Fish_MahiMahi   →  MahiMahi
    Tarpon_Rig_*    →  Tarpon
    Juvenile Tarpon →  JuvenileTarpon  (space-stripped)
    Black Grouper   →  BlackGrouper
    Mullet / Snook  →  exact
    Mahi-Mahi       →  MahiMahi        (hyphen-stripped)
]]

-- ── cleanup previous injection ────────────────────────────────────────────────
local Players        = game:GetService("Players")
local RunService     = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService   = game:GetService("TweenService")

local LP    = Players.LocalPlayer
local PGui  = LP:WaitForChild("PlayerGui")

-- destroy any old instance of this GUI
local oldGui = PGui:FindFirstChild("FishHighlight_v3")
if oldGui then oldGui:Destroy() end

-- ── CONFIG ───────────────────────────────────────────────────────────────────

local CFG = {
    outlineColor    = Color3.fromRGB(0, 220, 255),
    fillColor       = Color3.fromRGB(30, 180, 255),
    fillTrans       = 0.80,
    scanInterval    = 0.6,     -- seconds between full workspace rescans
    teleportOffset  = Vector3.new(0, 6, 0),   -- land above fish
    keybindGui      = Enum.KeyCode.RightBracket,   -- ] toggles panel
    keybindTeleport = Enum.KeyCode.P,              -- P teleports to nearest
}

-- ── FISH REGISTRY ────────────────────────────────────────────────────────────
-- key   = internal camelCase used for matching (after normalising model name)
-- label = display text in the UI
-- cat   = category index (1-6)

local CATEGORIES = {
    { name = "🦈  Sharks",         color = Color3.fromRGB(255, 90,  90)  },
    { name = "⚡  Billfish",        color = Color3.fromRGB(255, 180, 40)  },
    { name = "🌊  Pelagic",         color = Color3.fromRGB(0,   200, 255) },
    { name = "🐠  Reef / Inshore",  color = Color3.fromRGB(80,  255, 160) },
    { name = "🐟  Grouper & Snap",  color = Color3.fromRGB(200, 130, 255) },
    { name = "🌿  Freshwater",      color = Color3.fromRGB(120, 220, 80)  },
}

local FISH = {
    -- Sharks (cat 1)
    { key = "BonnetheadShark", label = "Bonnethead Shark", cat = 1 },
    { key = "BullShark",       label = "Bull Shark",       cat = 1 },
    { key = "LemonShark",      label = "Lemon Shark",      cat = 1 },
    { key = "NurseShark",      label = "Nurse Shark",      cat = 1 },
    -- Billfish (cat 2)
    { key = "BlueMarlin",      label = "Blue Marlin",      cat = 2 },
    { key = "Sailfish",        label = "Sailfish",         cat = 2 },
    { key = "WhiteMarlin",     label = "White Marlin",     cat = 2 },
    -- Pelagic (cat 3)
    { key = "Amberjack",       label = "Amberjack",        cat = 3 },
    { key = "Barracuda",       label = "Barracuda",        cat = 3 },
    { key = "BlackfinTuna",    label = "Blackfin Tuna",    cat = 3 },
    { key = "Bonito",          label = "Bonito",           cat = 3 },
    { key = "CeroMackerel",    label = "Cero Mackerel",    cat = 3 },
    { key = "Cobia",           label = "Cobia",            cat = 3 },
    { key = "CrevalleJack",    label = "Crevalle Jack",    cat = 3 },
    { key = "GreatBarracuda",  label = "Great Barracuda",  cat = 3 },
    { key = "Kingfish",        label = "Kingfish",         cat = 3 },
    { key = "MahiMahi",        label = "Mahi Mahi",        cat = 3 },
    { key = "OceanSunfish",    label = "Ocean Sunfish",    cat = 3 },
    { key = "Permit",          label = "Permit",           cat = 3 },
    { key = "Pompano",         label = "Pompano",          cat = 3 },
    { key = "Sawfish",         label = "Sawfish",          cat = 3 },
    { key = "SkipjackTuna",    label = "Skipjack Tuna",    cat = 3 },
    { key = "SpanishMackerel", label = "Spanish Mackerel", cat = 3 },
    { key = "Wahoo",           label = "Wahoo",            cat = 3 },
    { key = "YellowfinTuna",   label = "Yellowfin Tuna",   cat = 3 },
    -- Reef / Inshore (cat 4)
    { key = "BlueCrab",        label = "Blue Crab",        cat = 4 },
    { key = "Bonefish",        label = "Bonefish",         cat = 4 },
    { key = "Grunt",           label = "Grunt",            cat = 4 },
    { key = "Hogfish",         label = "Hogfish",          cat = 4 },
    { key = "JuvenileTarpon",  label = "Juvenile Tarpon",  cat = 4 },
    { key = "Ladyfish",        label = "Ladyfish",         cat = 4 },
    { key = "Mojarra",         label = "Mojarra",          cat = 4 },
    { key = "MorayEel",        label = "Moray Eel",        cat = 4 },
    { key = "Mullet",          label = "Mullet",           cat = 4 },
    { key = "Needlefish",      label = "Needlefish",       cat = 4 },
    { key = "Parrotfish",      label = "Parrotfish",       cat = 4 },
    { key = "Redfish",         label = "Redfish",          cat = 4 },
    { key = "SergeantMajor",   label = "Sergeant Major",   cat = 4 },
    { key = "Sheepshead",      label = "Sheepshead",       cat = 4 },
    { key = "Snook",           label = "Snook",            cat = 4 },
    { key = "SouthernStingray",label = "Southern Stingray",cat = 4 },
    { key = "SpottedSeatrout", label = "Spotted Seatrout", cat = 4 },
    { key = "Tarpon",          label = "Tarpon",           cat = 4 },
    { key = "Tilapia",         label = "Tilapia",          cat = 4 },
    { key = "Tripletail",      label = "Tripletail",       cat = 4 },
    { key = "YellowtailSnapper",label= "Yellowtail Snapper",cat = 4 },
    -- Grouper & Snapper (cat 5)
    { key = "BlackGrouper",    label = "Black Grouper",    cat = 5 },
    { key = "GoliathGrouper",  label = "Goliath Grouper",  cat = 5 },
    { key = "HardheadCatfish", label = "Hardhead Catfish", cat = 5 },
    { key = "LaneSnapper",     label = "Lane Snapper",     cat = 5 },
    { key = "MangroveSnapper", label = "Mangrove Snapper", cat = 5 },
    { key = "PeacockBass",     label = "Peacock Bass",     cat = 5 },
    { key = "RedGrouper",      label = "Red Grouper",      cat = 5 },
    -- Freshwater (cat 6)
    { key = "Arapaima",        label = "Arapaima",         cat = 6 },
    { key = "Bluegill",        label = "Bluegill",         cat = 6 },
    { key = "ClownKnifefish",  label = "Clown Knifefish",  cat = 6 },
    { key = "FloridaGar",      label = "Florida Gar",      cat = 6 },
    { key = "LargemouthBass",  label = "Largemouth Bass",  cat = 6 },
    { key = "SilverArowana",   label = "Silver Arowana",   cat = 6 },
    { key = "Snakehead",       label = "Snakehead",        cat = 6 },
}

-- ── STATE ─────────────────────────────────────────────────────────────────────
local selected    = {}   -- key -> bool
local highlights  = {}   -- Model -> Highlight
local liveCounts  = {}   -- key -> int
local countLabels = {}   -- key -> TextLabel
local rowRefs     = {}   -- key -> { row, refreshFn }
local catCollapsed = {}  -- catIndex -> bool

for _, f in ipairs(FISH) do
    selected[f.key]   = false
    liveCounts[f.key] = 0
end

-- ── NAME NORMALISE & MATCH ───────────────────────────────────────────────────
-- Handles ALL known in-world name patterns:
--   Fish_MahiMahi        → MahiMahi
--   Tarpon_Rig_Original  → Tarpon
--   Juvenile Tarpon      → JuvenileTarpon
--   Black Grouper        → BlackGrouper
--   Mahi-Mahi            → MahiMahi
--   Snook / Mullet       → exact

local function normalise(s)
    return (s:gsub("[-% ]+", ""))  -- strip hyphens and spaces
end

local function getMatchingKey(rawName)
    -- 1. exact (single-word fish like Snook, Mullet, Needlefish)
    if selected[rawName] ~= nil then return rawName end

    -- 2. Fish_ prefix   →  Fish_MahiMahi
    local afterFish = rawName:match("^Fish_(.+)$")
    if afterFish then
        if selected[afterFish] ~= nil then return afterFish end
        -- also normalise the part after Fish_ (strip spaces just in case)
        local n = normalise(afterFish)
        if selected[n] ~= nil then return n end
    end

    -- 3. _Rig_ suffix   →  Tarpon_Rig_Composited
    local beforeRig = rawName:match("^(.-)_Rig_")
    if beforeRig then
        if selected[beforeRig] ~= nil then return beforeRig end
    end

    -- 4. space / hyphen normalised   →  "Juvenile Tarpon" / "Mahi-Mahi"
    local norm = normalise(rawName)
    if selected[norm] ~= nil then return norm end

    -- 5. Fish + normalised  →  "Fish Mahi Mahi" edge case
    local afterFishNorm = norm:match("^Fish(.+)$")
    if afterFishNorm and selected[afterFishNorm] ~= nil then return afterFishNorm end

    -- 6. strip trailing _word junk  →  "Tarpon_1"
    local leading = rawName:match("^([A-Za-z]+)")
    if leading and leading ~= rawName and selected[leading] ~= nil then
        return leading
    end

    return nil
end

-- ── HIGHLIGHT HELPERS ────────────────────────────────────────────────────────
local function addHL(model)
    if highlights[model] then return end
    local hl = Instance.new("Highlight")
    hl.OutlineColor       = CFG.outlineColor
    hl.FillColor          = CFG.fillColor
    hl.FillTransparency   = CFG.fillTrans
    hl.OutlineTransparency = 0
    hl.DepthMode          = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent             = model
    highlights[model]     = hl
end

local function removeHL(model)
    local hl = highlights[model]
    if hl then hl:Destroy(); highlights[model] = nil end
end

local function updateCountLabel(key)
    local lbl = countLabels[key]
    if not lbl then return end
    local n = liveCounts[key] or 0
    lbl.Text       = n > 0 and ("×"..n) or ""
    lbl.TextColor3 = n > 0 and Color3.fromRGB(80,255,160) or Color3.fromRGB(90,95,115)
end

-- ── WORKSPACE SCAN ───────────────────────────────────────────────────────────
local totalHighlighted = 0
local totalCountLabel  = nil  -- set after UI build

local function scanWorkspace()
    for key in pairs(liveCounts) do liveCounts[key] = 0 end

    local ws = game.Workspace
    for _, desc in ipairs(ws:GetDescendants()) do
        if desc:IsA("Model") then
            local key = getMatchingKey(desc.Name)
            if key then
                if selected[key] then
                    addHL(desc)
                    liveCounts[key] = (liveCounts[key] or 0) + 1
                else
                    removeHL(desc)
                end
            end
        end
    end

    -- purge orphans
    for model, hl in pairs(highlights) do
        if not model:IsDescendantOf(ws) then
            hl:Destroy(); highlights[model] = nil
        end
    end

    -- refresh labels
    totalHighlighted = 0
    for key in pairs(liveCounts) do
        updateCountLabel(key)
        totalHighlighted += (liveCounts[key] or 0)
    end
    if totalCountLabel then
        totalCountLabel.Text = totalHighlighted > 0
            and ("  ["..totalHighlighted.." visible]")
            or  ""
    end
end

-- live hooks
game.Workspace.DescendantAdded:Connect(function(desc)
    if not desc:IsA("Model") then return end
    local key = getMatchingKey(desc.Name)
    if key and selected[key] then
        task.defer(function()
            if desc:IsDescendantOf(game.Workspace) then
                addHL(desc)
                liveCounts[key] = (liveCounts[key] or 0) + 1
                totalHighlighted += 1
                updateCountLabel(key)
                if totalCountLabel then
                    totalCountLabel.Text = "  ["..totalHighlighted.." visible]"
                end
            end
        end)
    end
end)

game.Workspace.DescendantRemoving:Connect(function(desc)
    if not highlights[desc] then return end
    highlights[desc]:Destroy(); highlights[desc] = nil
    local key = getMatchingKey(desc.Name)
    if key and liveCounts[key] then
        liveCounts[key] = math.max(0, liveCounts[key] - 1)
        totalHighlighted = math.max(0, totalHighlighted - 1)
        updateCountLabel(key)
        if totalCountLabel then
            totalCountLabel.Text = totalHighlighted > 0
                and ("  ["..totalHighlighted.." visible]") or ""
        end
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
local function teleportNearest()
    local char = LP.Character
    if not char then return "No character" end
    local hrp  = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return "No HumanoidRootPart" end

    local anyOn = false
    for _, v in pairs(selected) do if v then anyOn = true; break end end
    if not anyOn then return "No fish selected" end

    local myPos = hrp.Position
    local best, bestDist, bestKey = nil, math.huge, nil

    for _, desc in ipairs(game.Workspace:GetDescendants()) do
        if desc:IsA("Model") then
            local key = getMatchingKey(desc.Name)
            if key and selected[key] then
                local pos = getModelPos(desc)
                if pos then
                    local d = (pos - myPos).Magnitude
                    if d < bestDist then
                        bestDist, best, bestKey = d, pos, key
                    end
                end
            end
        end
    end

    if best then
        hrp.CFrame = CFrame.new(best + CFG.teleportOffset)
        -- get the display label
        local lbl = bestKey
        for _, f in ipairs(FISH) do
            if f.key == bestKey then lbl = f.label; break end
        end
        return ("✓ "..lbl.."  ·  "..math.floor(bestDist).."  studs"), true
    end
    return "No live fish found", false
end

-- ═══════════════════════════════════════════════════════════════════════════════
-- ── UI ────────────────────────────────────────────────────────────────────────
-- ═══════════════════════════════════════════════════════════════════════════════

local C = {
    bg       = Color3.fromRGB(12,  15,  22),
    bg2      = Color3.fromRGB(20,  25,  38),
    bg3      = Color3.fromRGB(28,  34,  52),
    acc      = Color3.fromRGB(0,   210, 255),
    acc2     = Color3.fromRGB(0,   140, 200),
    on       = Color3.fromRGB(0,   210, 110),
    off      = Color3.fromRGB(45,  50,  68),
    txt      = Color3.fromRGB(215, 225, 255),
    txts     = Color3.fromRGB(100, 110, 140),
    red      = Color3.fromRGB(220, 55,  55),
    tele     = Color3.fromRGB(90,  45,  180),
    tele2    = Color3.fromRGB(120, 60,  220),
    white    = Color3.new(1,1,1),
}

local function corner(parent, r)
    local c = Instance.new("UICorner", parent)
    c.CornerRadius = UDim.new(0, r or 6)
    return c
end
local function stroke(parent, col, thick, trans)
    local s = Instance.new("UIStroke", parent)
    s.Color = col; s.Thickness = thick or 1; s.Transparency = trans or 0
    return s
end
local function pad(parent, t, b, l, r)
    local p = Instance.new("UIPadding", parent)
    p.PaddingTop = UDim.new(0,t or 0); p.PaddingBottom = UDim.new(0,b or 0)
    p.PaddingLeft = UDim.new(0,l or 0); p.PaddingRight = UDim.new(0,r or 0)
end
local function label(parent, props)
    local lbl = Instance.new("TextLabel", parent)
    lbl.BackgroundTransparency = 1
    lbl.TextScaled = false
    for k,v in pairs(props or {}) do lbl[k] = v end
    return lbl
end
local function btn(parent, props)
    local b = Instance.new("TextButton", parent)
    b.AutoButtonColor = false
    b.BorderSizePixel = 0
    for k,v in pairs(props or {}) do b[k] = v end
    return b
end
local function frame(parent, props)
    local f = Instance.new("Frame", parent)
    f.BorderSizePixel = 0
    for k,v in pairs(props or {}) do f[k] = v end
    return f
end

-- ── ScreenGui ────────────────────────────────────────────────────────────────
local SG = Instance.new("ScreenGui")
SG.Name               = "FishHighlight_v3"
SG.ResetOnSpawn       = false
SG.IgnoreGuiInset     = true
SG.DisplayOrder       = 200
SG.ZIndexBehavior     = Enum.ZIndexBehavior.Sibling
SG.Parent             = PGui

-- ── Main Panel ───────────────────────────────────────────────────────────────
local PANEL_W, PANEL_H = 220, 370

local Panel = frame(SG, {
    Name = "Panel",
    Size = UDim2.new(0, PANEL_W, 0, PANEL_H),
    Position = UDim2.new(0, 18, 0.5, -PANEL_H/2),
    BackgroundColor3 = C.bg,
    ClipsDescendants = true,
})
corner(Panel, 10)
stroke(Panel, C.acc, 1.5, 0.45)

-- subtle gradient on panel
local grad = Instance.new("UIGradient", Panel)
grad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(18,24,38)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10,13,20)),
})
grad.Rotation = 135

-- ── Title Bar ────────────────────────────────────────────────────────────────
local TBar = frame(Panel, {
    Name = "TitleBar",
    Size = UDim2.new(1,0,0,32),
    BackgroundColor3 = C.bg2,
    ZIndex = 3,
})
corner(TBar, 10)
-- patch bottom so corners are square at bottom of bar
local patch = frame(TBar, {
    Size = UDim2.new(1,0,0,10),
    Position = UDim2.new(0,0,1,-10),
    BackgroundColor3 = C.bg2,
    ZIndex = 3,
})

-- glow line under title bar
local glow = frame(Panel, {
    Size = UDim2.new(1,0,0,1),
    Position = UDim2.new(0,0,0,32),
    BackgroundColor3 = C.acc,
    BackgroundTransparency = 0.6,
    ZIndex = 3,
})

local icon = label(TBar, {
    Text = "🎣", Size = UDim2.new(0,24,1,0), Position = UDim2.new(0,7,0,0),
    TextSize = 14, ZIndex = 4,
})
local titleLbl = label(TBar, {
    Text = "Fish Highlight",
    Size = UDim2.new(1,-82,1,0), Position = UDim2.new(0,30,0,0),
    TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
})

-- live-count badge in title
totalCountLabel = label(TBar, {
    Text = "",
    Size = UDim2.new(0,60,0,14), Position = UDim2.new(1,-112,0.5,-7),
    TextColor3 = C.on, Font = Enum.Font.Gotham, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4,
})

local collapseBtn = btn(TBar, {
    Text = "−", Size = UDim2.new(0,22,0,18), Position = UDim2.new(1,-26,0.5,-9),
    BackgroundColor3 = C.acc2, TextColor3 = C.white,
    Font = Enum.Font.GothamBold, TextSize = 14, ZIndex = 5,
})
corner(collapseBtn, 5)

-- ── Content wrapper ───────────────────────────────────────────────────────────
local Content = frame(Panel, {
    Name = "Content",
    Size = UDim2.new(1,0,1,-33),
    Position = UDim2.new(0,0,0,33),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
})

-- ── Toolbar row 1 — search + All + None ──────────────────────────────────────
local TB1 = frame(Content, {
    Size = UDim2.new(1,-12,0,22), Position = UDim2.new(0,6,0,6),
    BackgroundTransparency = 1,
})

local searchBox = Instance.new("TextBox", TB1)
searchBox.PlaceholderText = "🔍 search fish..."
searchBox.Text            = ""
searchBox.Size            = UDim2.new(1,-58,1,0)
searchBox.BackgroundColor3 = C.bg3
searchBox.TextColor3      = C.txt
searchBox.PlaceholderColor3 = C.txts
searchBox.Font            = Enum.Font.Gotham
searchBox.TextSize        = 10
searchBox.BorderSizePixel = 0
searchBox.ClearTextOnFocus = false
searchBox.ZIndex          = 2
corner(searchBox, 6)
pad(searchBox, 0,0,8,0)
stroke(searchBox, C.acc, 1, 0.75)

local allBtn = btn(TB1, {
    Text = "All",
    Size = UDim2.new(0,24,1,0), Position = UDim2.new(1,-54,0,0),
    BackgroundColor3 = C.on, TextColor3 = C.white,
    Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 2,
})
corner(allBtn, 5)

local noneBtn = btn(TB1, {
    Text = "✕",
    Size = UDim2.new(0,24,1,0), Position = UDim2.new(1,-27,0,0),
    BackgroundColor3 = C.red, TextColor3 = C.white,
    Font = Enum.Font.GothamBold, TextSize = 10, ZIndex = 2,
})
corner(noneBtn, 5)

-- ── Toolbar row 2 — Teleport ──────────────────────────────────────────────────
local TB2 = frame(Content, {
    Size = UDim2.new(1,-12,0,22), Position = UDim2.new(0,6,0,32),
    BackgroundTransparency = 1,
})

local teleBtn = btn(TB2, {
    Text = "⟶  Teleport to Nearest  [P]",
    Size = UDim2.new(1,0,1,0),
    BackgroundColor3 = C.tele,
    TextColor3 = C.white, Font = Enum.Font.GothamBold, TextSize = 10,
    ZIndex = 2,
})
corner(teleBtn, 6)
stroke(teleBtn, C.tele2, 1, 0.5)

-- status flash below teleport
local statusLbl = label(Content, {
    Text = "",
    Size = UDim2.new(1,-12,0,10), Position = UDim2.new(0,6,0,57),
    TextColor3 = C.on, Font = Enum.Font.Gotham, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
})

-- ── Scroll list ───────────────────────────────────────────────────────────────
local Scroll = Instance.new("ScrollingFrame", Content)
Scroll.Size               = UDim2.new(1,-4,1,-70)
Scroll.Position           = UDim2.new(0,2,0,69)
Scroll.BackgroundTransparency = 1
Scroll.BorderSizePixel    = 0
Scroll.ScrollBarThickness = 3
Scroll.ScrollBarImageColor3 = C.acc
Scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
Scroll.CanvasSize         = UDim2.new(0,0,0,0)

local listLayout = Instance.new("UIListLayout", Scroll)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding   = UDim.new(0,2)
pad(Scroll, 3,4,3,3)

-- ── Build category headers + fish rows ───────────────────────────────────────
-- Group fish by category
local byCategory = {}
for i in ipairs(CATEGORIES) do byCategory[i] = {} end
for _, f in ipairs(FISH) do table.insert(byCategory[f.cat], f) end

local layoutOrder = 0

local function makeRow(fishEntry, catColor)
    local key   = fishEntry.key
    local label_ = fishEntry.label
    layoutOrder += 1

    local Row = frame(Scroll, {
        Name = "Row_"..key,
        Size = UDim2.new(1,-4,0,22),
        BackgroundColor3 = C.bg2,
        LayoutOrder = layoutOrder,
    })
    corner(Row, 5)

    -- toggle swatch
    local swatch = btn(Row, {
        Size = UDim2.new(0,14,0,14), Position = UDim2.new(0,4,0.5,-7),
        BackgroundColor3 = C.off, Text = "", ZIndex = 2,
    })
    corner(swatch, 4)

    local checkLbl = label(swatch, {
        Text = "✓", Size = UDim2.new(1,0,1,0),
        TextColor3 = C.white, Font = Enum.Font.GothamBold,
        TextSize = 9, Visible = false, ZIndex = 3,
    })

    local nameLbl = label(Row, {
        Text = label_,
        Size = UDim2.new(1,-52,1,0), Position = UDim2.new(0,22,0,0),
        TextColor3 = C.txts, Font = Enum.Font.Gotham, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
    })

    local cntLbl = label(Row, {
        Text = "",
        Size = UDim2.new(0,26,1,0), Position = UDim2.new(1,-28,0,0),
        TextColor3 = C.on, Font = Enum.Font.GothamBold,
        TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2,
    })
    countLabels[key] = cntLbl

    local function refresh()
        local on = selected[key]
        swatch.BackgroundColor3 = on and catColor or C.off
        checkLbl.Visible        = on
        nameLbl.TextColor3      = on and C.txt or C.txts
        Row.BackgroundColor3    = on and C.bg3 or C.bg2
    end
    refresh()

    local function toggle()
        selected[key] = not selected[key]
        refresh()
        scanWorkspace()
    end

    swatch.MouseButton1Click:Connect(toggle)
    Row.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then toggle() end
    end)

    -- hover glow
    Row.MouseEnter:Connect(function()
        if not selected[key] then
            TweenService:Create(Row, TweenInfo.new(0.12), {BackgroundColor3 = C.bg3}):Play()
        end
    end)
    Row.MouseLeave:Connect(function()
        if not selected[key] then
            TweenService:Create(Row, TweenInfo.new(0.12), {BackgroundColor3 = C.bg2}):Play()
        end
    end)

    rowRefs[key] = { row = Row, refresh = refresh }
end

local function makeCatHeader(catIdx, catData)
    layoutOrder += 1

    local hdr = btn(Scroll, {
        Name = "Cat_"..catIdx,
        Size = UDim2.new(1,-4,0,22),
        BackgroundColor3 = C.bg3,
        TextColor3 = catData.color,
        Text = "▾  "..catData.name,
        Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = layoutOrder, ZIndex = 2,
        AutoButtonColor = false,
    })
    corner(hdr, 5)
    pad(hdr, 0,0,6,0)
    stroke(hdr, catData.color, 1, 0.75)

    -- category All / None mini-buttons
    local catAll = btn(hdr, {
        Text = "All", Size = UDim2.new(0,22,0,14), Position = UDim2.new(1,-50,0.5,-7),
        BackgroundColor3 = catData.color, TextColor3 = C.bg,
        Font = Enum.Font.GothamBold, TextSize = 8, ZIndex = 3,
    })
    corner(catAll, 4)
    local catNone = btn(hdr, {
        Text = "✕", Size = UDim2.new(0,22,0,14), Position = UDim2.new(1,-25,0.5,-7),
        BackgroundColor3 = C.off, TextColor3 = C.txt,
        Font = Enum.Font.GothamBold, TextSize = 8, ZIndex = 3,
    })
    corner(catNone, 4)

    catAll.MouseButton1Click:Connect(function()
        for _, f in ipairs(byCategory[catIdx]) do
            selected[f.key] = true
            if rowRefs[f.key] then rowRefs[f.key].refresh() end
        end
        scanWorkspace()
    end)
    catNone.MouseButton1Click:Connect(function()
        for _, f in ipairs(byCategory[catIdx]) do
            selected[f.key] = false
            if rowRefs[f.key] then rowRefs[f.key].refresh() end
        end
        scanWorkspace()
    end)

    -- collapse toggle
    catCollapsed[catIdx] = false
    hdr.MouseButton1Click:Connect(function()
        catCollapsed[catIdx] = not catCollapsed[catIdx]
        local col = catCollapsed[catIdx]
        hdr.Text = (col and "▸  " or "▾  ")..catData.name
        for _, f in ipairs(byCategory[catIdx]) do
            if rowRefs[f.key] then
                rowRefs[f.key].row.Visible = not col
            end
        end
    end)

    return hdr
end

-- build
for ci, catData in ipairs(CATEGORIES) do
    local fishInCat = byCategory[ci]
    if #fishInCat > 0 then
        makeCatHeader(ci, catData)
        for _, f in ipairs(fishInCat) do
            makeRow(f, catData.color)
        end
    end
end

-- ── Status flash helper ───────────────────────────────────────────────────────
local flashConn
local function flash(msg, ok)
    statusLbl.Text       = msg
    statusLbl.TextColor3 = ok and C.on or C.red
    if flashConn then flashConn:Disconnect() end
    flashConn = task.delay(3, function() statusLbl.Text = "" end)
end

-- ── Teleport button ───────────────────────────────────────────────────────────
teleBtn.MouseButton1Click:Connect(function()
    -- pulse animation
    TweenService:Create(teleBtn, TweenInfo.new(0.08), {BackgroundColor3 = C.tele2}):Play()
    task.delay(0.15, function()
        TweenService:Create(teleBtn, TweenInfo.new(0.2), {BackgroundColor3 = C.tele}):Play()
    end)
    local msg, ok = teleportNearest()
    flash(msg, ok)
end)

-- hover on teleport btn
teleBtn.MouseEnter:Connect(function()
    TweenService:Create(teleBtn, TweenInfo.new(0.12), {BackgroundColor3 = C.tele2}):Play()
end)
teleBtn.MouseLeave:Connect(function()
    TweenService:Create(teleBtn, TweenInfo.new(0.12), {BackgroundColor3 = C.tele}):Play()
end)

-- ── All / None ────────────────────────────────────────────────────────────────
local function setAll(val)
    for _, f in ipairs(FISH) do
        selected[f.key] = val
        if rowRefs[f.key] then rowRefs[f.key].refresh() end
    end
    scanWorkspace()
end

allBtn.MouseButton1Click:Connect(function() setAll(true) end)
noneBtn.MouseButton1Click:Connect(function() setAll(false) end)

-- hover tweens for All/None
for _, b in ipairs({allBtn, noneBtn}) do
    local base = b.BackgroundColor3
    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.1), {
            BackgroundColor3 = Color3.new(
                math.min(1, base.R + 0.12),
                math.min(1, base.G + 0.12),
                math.min(1, base.B + 0.12)
            )
        }):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.1), {BackgroundColor3 = base}):Play()
    end)
end

-- ── Search filter ─────────────────────────────────────────────────────────────
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local q = searchBox.Text:lower()
    for _, f in ipairs(FISH) do
        local r = rowRefs[f.key]
        if r then
            local visible = q == "" or f.label:lower():find(q, 1, true) ~= nil
            r.row.Visible = visible and not catCollapsed[f.cat]
        end
    end
end)
-- Esc clears search
UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == Enum.KeyCode.Escape then
        searchBox.Text = ""
    end
end)

-- ── Collapse / Expand ─────────────────────────────────────────────────────────
local panelCollapsed = false
local FULL_H = PANEL_H
local COLL_H = 32

collapseBtn.MouseButton1Click:Connect(function()
    panelCollapsed = not panelCollapsed
    local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    if panelCollapsed then
        TweenService:Create(Panel, info, {Size = UDim2.new(0, PANEL_W, 0, COLL_H)}):Play()
        Content.Visible  = false
        collapseBtn.Text = "+"
    else
        Content.Visible  = true
        TweenService:Create(Panel, info, {Size = UDim2.new(0, PANEL_W, 0, FULL_H)}):Play()
        collapseBtn.Text = "−"
    end
end)

-- ── Drag ─────────────────────────────────────────────────────────────────────
local dragging, dragStart, startPos = false, nil, nil

TBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging  = true
        dragStart = Vector2.new(inp.Position.X, inp.Position.Y)
        startPos  = Panel.Position
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
        local d = Vector2.new(inp.Position.X, inp.Position.Y) - dragStart
        Panel.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y
        )
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

-- ── Keybinds ──────────────────────────────────────────────────────────────────
UserInputService.InputBegan:Connect(function(inp, gpe)
    if gpe then return end
    if inp.KeyCode == CFG.keybindGui then
        Panel.Visible = not Panel.Visible
    elseif inp.KeyCode == CFG.keybindTeleport then
        local msg, ok = teleportNearest()
        flash(msg, ok)
    end
end)

-- ── Scan loop ─────────────────────────────────────────────────────────────────
task.spawn(function()
    while Panel.Parent do
        task.wait(CFG.scanInterval)
        pcall(scanWorkspace)
    end
end)

-- initial scan
task.defer(scanWorkspace)

print("[FishHighlight v3.0] loaded — ] toggles panel, P teleports")
