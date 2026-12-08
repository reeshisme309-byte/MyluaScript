--[[
  ╔══════════════════════════════════════════════════════════╗
  ║    LOCKED IN FISHING — Fish Highlight v3  (Mobile)      ║
  ║    Executor paste  ·  zero-lag  ·  touch-first          ║
  ╚══════════════════════════════════════════════════════════╝

  WHAT'S DIFFERENT FOR MOBILE:
  • Fat tap targets (rows 40 px, buttons 36 px)
  • Touch drag on title bar  — works with finger
  • Small toggle button (🎣) always in top-right corner
    so the panel never covers the mobile joystick
  • No keyboard shortcuts (no keyboard on mobile)
  • Bigger fonts throughout
  • Thicker scrollbar for finger scrolling

  NAMING PATTERNS HANDLED (all spawn variants):
    Fish_MahiMahi        → MahiMahi
    Tarpon_Rig_Original  → Tarpon
    Juvenile Tarpon      → JuvenileTarpon   (spaces stripped)
    Black Grouper        → BlackGrouper     (spaces stripped)
    Mahi-Mahi            → MahiMahi         (hyphens stripped)
    Snook / Mullet       → exact match
]]

-- ── services ──────────────────────────────────────────────────────────────────
local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LP   = Players.LocalPlayer
local PGui = LP.PlayerGui   -- direct — no WaitForChild hang in executor

-- destroy previous injection
local prev = PGui:FindFirstChild("FishHL3")
if prev then prev:Destroy() end

-- ── CONFIG ────────────────────────────────────────────────────────────────────
local CFG = {
    outlineColor   = Color3.fromRGB(0,   220, 255),
    fillColor      = Color3.fromRGB(30,  170, 255),
    fillTrans      = 0.80,
    teleportOffset = Vector3.new(0, 6, 0),
    scanChunk      = 150,   -- items yielded per frame during init scan
}

-- ── FISH REGISTRY ─────────────────────────────────────────────────────────────
local CATEGORIES = {
    { name = "🦈  Sharks",         color = Color3.fromRGB(255, 90,  90)  },
    { name = "⚡  Billfish",        color = Color3.fromRGB(255, 180, 40)  },
    { name = "🌊  Pelagic",         color = Color3.fromRGB(0,   200, 255) },
    { name = "🐠  Reef / Inshore",  color = Color3.fromRGB(80,  255, 160) },
    { name = "🐟  Grouper & Snap",  color = Color3.fromRGB(200, 130, 255) },
    { name = "🌿  Freshwater",      color = Color3.fromRGB(120, 220, 80)  },
}

local FISH = {
    { key="BonnetheadShark",   label="Bonnethead Shark",   cat=1 },
    { key="BullShark",         label="Bull Shark",         cat=1 },
    { key="LemonShark",        label="Lemon Shark",        cat=1 },
    { key="NurseShark",        label="Nurse Shark",        cat=1 },
    { key="BlueMarlin",        label="Blue Marlin",        cat=2 },
    { key="Sailfish",          label="Sailfish",           cat=2 },
    { key="WhiteMarlin",       label="White Marlin",       cat=2 },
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
    { key="BlackGrouper",      label="Black Grouper",      cat=5 },
    { key="GoliathGrouper",    label="Goliath Grouper",    cat=5 },
    { key="HardheadCatfish",   label="Hardhead Catfish",   cat=5 },
    { key="LaneSnapper",       label="Lane Snapper",       cat=5 },
    { key="MangroveSnapper",   label="Mangrove Snapper",   cat=5 },
    { key="PeacockBass",       label="Peacock Bass",       cat=5 },
    { key="RedGrouper",        label="Red Grouper",        cat=5 },
    { key="Arapaima",          label="Arapaima",           cat=6 },
    { key="Bluegill",          label="Bluegill",           cat=6 },
    { key="ClownKnifefish",    label="Clown Knifefish",    cat=6 },
    { key="FloridaGar",        label="Florida Gar",        cat=6 },
    { key="LargemouthBass",    label="Largemouth Bass",    cat=6 },
    { key="SilverArowana",     label="Silver Arowana",     cat=6 },
    { key="Snakehead",         label="Snakehead",          cat=6 },
}

-- ── STATE ─────────────────────────────────────────────────────────────────────
local selected     = {}
local fishCache    = {}   -- Model -> key
local activeHL     = {}   -- Model -> Highlight
local liveCounts   = {}   -- key   -> int
local countLabels  = {}   -- key   -> TextLabel
local rowRefs      = {}   -- key   -> { row, refresh }
local catCollapsed = {}   -- catIndex -> bool
local totalViz     = 0
local totalLbl     = nil
local statusLbl    = nil

for _, f in ipairs(FISH) do
    selected[f.key]   = false
    liveCounts[f.key] = 0
end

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

-- ── HIGHLIGHT HELPERS ─────────────────────────────────────────────────────────
local function addHL(model)
    if activeHL[model] then return end
    local ok, hl = pcall(function()
        local h = Instance.new("Highlight")
        h.OutlineColor        = CFG.outlineColor
        h.FillColor           = CFG.fillColor
        h.FillTransparency    = CFG.fillTrans
        h.OutlineTransparency = 0
        h.DepthMode           = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent              = model
        return h
    end)
    if ok then activeHL[model] = hl end
end

local function removeHL(model)
    local hl = activeHL[model]
    if hl then pcall(function() hl:Destroy() end); activeHL[model] = nil end
end

local function refreshCountUI(key)
    local lbl = countLabels[key]
    if not lbl then return end
    local n = liveCounts[key] or 0
    lbl.Text       = n > 0 and ("×"..n) or ""
    lbl.TextColor3 = n > 0
        and Color3.fromRGB(80, 255, 160)
        or  Color3.fromRGB(90, 95, 115)
end

local function refreshTotalUI()
    if not totalLbl then return end
    totalViz = 0
    for _, v in pairs(liveCounts) do totalViz += v end
    totalLbl.Text = totalViz > 0 and (" ["..totalViz.." lit]") or ""
end

-- ── APPLY HIGHLIGHTS ─────────────────────────────────────────────────────────
local function applyHighlights()
    for model, key in pairs(fishCache) do
        if selected[key] then addHL(model) else removeHL(model) end
    end
    for key in pairs(liveCounts) do liveCounts[key] = 0 end
    for model, key in pairs(fishCache) do
        if activeHL[model] then
            liveCounts[key] = (liveCounts[key] or 0) + 1
        end
    end
    for key in pairs(liveCounts) do refreshCountUI(key) end
    refreshTotalUI()
end

-- ── EVENT-DRIVEN CACHE ───────────────────────────────────────────────────────
game.Workspace.DescendantAdded:Connect(function(desc)
    if not desc:IsA("Model") then return end
    local key = getMatchingKey(desc.Name)
    if not key then return end
    task.defer(function()
        if not desc:IsDescendantOf(game.Workspace) then return end
        fishCache[desc] = key
        if selected[key] then
            addHL(desc)
            liveCounts[key] = (liveCounts[key] or 0) + 1
            refreshCountUI(key)
            refreshTotalUI()
        end
    end)
end)

game.Workspace.DescendantRemoving:Connect(function(desc)
    local key = fishCache[desc]
    if not key then return end
    fishCache[desc] = nil
    if activeHL[desc] then
        removeHL(desc)
        liveCounts[key] = math.max(0, (liveCounts[key] or 1) - 1)
        refreshCountUI(key)
        refreshTotalUI()
    end
end)

-- ── INITIAL SCAN — chunked, never hitches ─────────────────────────────────────
local function doInitialScan()
    if statusLbl then
        statusLbl.Text      = "⟳  Scanning workspace…"
        statusLbl.TextColor3 = Color3.fromRGB(180, 180, 255)
    end
    local list  = game.Workspace:GetDescendants()
    local found = 0
    for i, desc in ipairs(list) do
        if desc:IsA("Model") then
            local key = getMatchingKey(desc.Name)
            if key then fishCache[desc] = key; found += 1 end
        end
        if i % CFG.scanChunk == 0 then task.wait() end
    end
    if statusLbl then
        statusLbl.Text = found > 0
            and ("✓  "..found.." fish found")
            or  "No fish spawned yet"
        statusLbl.TextColor3 = found > 0
            and Color3.fromRGB(80, 255, 160)
            or  Color3.fromRGB(220, 180, 60)
        task.delay(3, function()
            if statusLbl then statusLbl.Text = "" end
        end)
    end
    applyHighlights()
end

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
    if not char then return "No character", false end
    local hrp  = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return "No HumanoidRootPart", false end
    local anyOn = false
    for _, v in pairs(selected) do if v then anyOn = true; break end end
    if not anyOn then return "Select a fish first", false end

    local myPos = hrp.Position
    local best, bestDist, bestKey = nil, math.huge, nil
    for model, key in pairs(fishCache) do
        if selected[key] then
            local pos = getModelPos(model)
            if pos then
                local d = (pos - myPos).Magnitude
                if d < bestDist then bestDist, best, bestKey = d, pos, key end
            end
        end
    end

    if best then
        hrp.CFrame = CFrame.new(best + CFG.teleportOffset)
        local lbl = bestKey
        for _, f in ipairs(FISH) do
            if f.key == bestKey then lbl = f.label; break end
        end
        return ("✓ "..lbl.."  ·  "..math.floor(bestDist).."  studs"), true
    end
    return "No live fish found", false
end

-- ═══════════════════════════════════════════════════════════════════════════════
-- ── UI  (mobile-first sizing throughout) ─────────────────────────────────────
-- ═══════════════════════════════════════════════════════════════════════════════

local C = {
    bg   = Color3.fromRGB(12, 15, 22),    bg2  = Color3.fromRGB(20, 25, 38),
    bg3  = Color3.fromRGB(28, 34, 52),    acc  = Color3.fromRGB(0, 210, 255),
    acc2 = Color3.fromRGB(0, 140, 200),   on   = Color3.fromRGB(0, 210, 110),
    off  = Color3.fromRGB(45, 50, 68),    txt  = Color3.fromRGB(215, 225, 255),
    txts = Color3.fromRGB(100, 110, 140), red  = Color3.fromRGB(220, 55, 55),
    tele = Color3.fromRGB(90, 45, 180),   tel2 = Color3.fromRGB(120, 60, 220),
    w    = Color3.new(1, 1, 1),
}

-- helper shortcuts
local function mk(cls, parent, props)
    local i = Instance.new(cls)
    if cls == "Frame" or cls == "TextButton" or cls == "ScrollingFrame" then
        i.BorderSizePixel = 0
    end
    if cls == "TextButton" then i.AutoButtonColor = false end
    if cls == "TextLabel"  then i.BackgroundTransparency = 1; i.BorderSizePixel = 0 end
    for k, v in pairs(props or {}) do i[k] = v end
    if parent then i.Parent = parent end
    return i
end
local function corner(p, r)
    local c = Instance.new("UICorner", p); c.CornerRadius = UDim.new(0, r or 8); return c
end
local function stroke(p, col, t, tr)
    local s = Instance.new("UIStroke", p)
    s.Color = col; s.Thickness = t or 1; s.Transparency = tr or 0
end
local function pad(p, t, b, l, r)
    local u = Instance.new("UIPadding", p)
    u.PaddingTop    = UDim.new(0, t or 0)
    u.PaddingBottom = UDim.new(0, b or 0)
    u.PaddingLeft   = UDim.new(0, l or 0)
    u.PaddingRight  = UDim.new(0, r or 0)
end

-- ── Sizing constants (all mobile-sized) ──────────────────────────────────────
local PW        = 260    -- panel width
local PH        = 460    -- panel full height
local ROW_H     = 40     -- fish row height  (fat-finger)
local CAT_H     = 36     -- category header height
local BTN_H     = 36     -- toolbar button height
local TBAR_H    = 44     -- title bar height
local FONT_ROW  = 13     -- fish name font size
local FONT_CNT  = 11     -- count badge font size
local FONT_CAT  = 12     -- category label font size
local FONT_BTN  = 12     -- button font size
local SWATCH_SZ = 24     -- toggle swatch side length
local SCROLL_TH = 6      -- scrollbar thickness

-- ── ScreenGui ────────────────────────────────────────────────────────────────
local SG = mk("ScreenGui", PGui, {
    Name = "FishHL3", ResetOnSpawn = false,
    IgnoreGuiInset = true, DisplayOrder = 200,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

-- ── Persistent toggle button (top-right, always visible) ─────────────────────
-- Stays out of the joystick zone. Tap to open / close the panel.
local ToggleBtn = mk("TextButton", SG, {
    Text = "🎣",
    Size = UDim2.new(0, 48, 0, 48),
    Position = UDim2.new(1, -58, 0, 10),
    BackgroundColor3 = C.bg2,
    TextSize = 24,
    ZIndex = 300,
})
corner(ToggleBtn, 12)
stroke(ToggleBtn, C.acc, 1.5, 0.3)

-- ── Panel ─────────────────────────────────────────────────────────────────────
-- Sits below the toggle button on the right side, away from the joystick.
local Panel = mk("Frame", SG, {
    Size     = UDim2.new(0, PW, 0, PH),
    Position = UDim2.new(1, -(PW + 10), 0, 66),
    BackgroundColor3 = C.bg,
    ClipsDescendants = true,
    Visible  = false,   -- starts hidden; tap 🎣 to show
    ZIndex   = 200,
})
corner(Panel, 12)
stroke(Panel, C.acc, 1.5, 0.35)
-- gradient
local grad = Instance.new("UIGradient", Panel)
grad.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 24, 38)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 13, 20)),
})
grad.Rotation = 135

-- ── Title bar ────────────────────────────────────────────────────────────────
local TBar = mk("Frame", Panel, {
    Size = UDim2.new(1, 0, 0, TBAR_H),
    BackgroundColor3 = C.bg2, ZIndex = 3,
})
corner(TBar, 12)
mk("Frame", TBar, {
    Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = C.bg2, ZIndex = 3,
})
-- glow line
mk("Frame", Panel, {
    Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, TBAR_H),
    BackgroundColor3 = C.acc, BackgroundTransparency = 0.55, ZIndex = 3,
})

mk("TextLabel", TBar, {
    Text = "🎣", Size = UDim2.new(0, 28, 1, 0), Position = UDim2.new(0, 10, 0, 0),
    TextSize = 18, ZIndex = 4,
})
mk("TextLabel", TBar, {
    Text = "Fish Highlight",
    Size = UDim2.new(1, -100, 1, 0), Position = UDim2.new(0, 42, 0, 0),
    TextColor3 = C.acc, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4,
})
totalLbl = mk("TextLabel", TBar, {
    Text = "",
    Size = UDim2.new(0, 54, 0, 16), Position = UDim2.new(1, -98, 0.5, -8),
    TextColor3 = C.on, Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4,
})
-- Close button (X) in title bar
local closeBtn = mk("TextButton", TBar, {
    Text = "✕",
    Size = UDim2.new(0, 34, 0, 28), Position = UDim2.new(1, -38, 0.5, -14),
    BackgroundColor3 = C.red, TextColor3 = C.w,
    Font = Enum.Font.GothamBold, TextSize = 14, ZIndex = 5,
})
corner(closeBtn, 7)

-- ── Content ───────────────────────────────────────────────────────────────────
local Content = mk("Frame", Panel, {
    Size = UDim2.new(1, 0, 1, -TBAR_H),
    Position = UDim2.new(0, 0, 0, TBAR_H),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
})

-- ── Toolbar 1: search + All + None ───────────────────────────────────────────
local TB1 = mk("Frame", Content, {
    Size = UDim2.new(1, -14, 0, BTN_H),
    Position = UDim2.new(0, 7, 0, 7),
    BackgroundTransparency = 1,
})

local searchBox = mk("TextBox", TB1, {
    PlaceholderText = "🔍 search fish…",
    Text = "",
    Size = UDim2.new(1, -86, 1, 0),
    BackgroundColor3 = C.bg3,
    TextColor3 = C.txt, PlaceholderColor3 = C.txts,
    Font = Enum.Font.Gotham, TextSize = 12,
    ClearTextOnFocus = false, ZIndex = 2,
})
corner(searchBox, 8); pad(searchBox, 0, 0, 10, 0)
stroke(searchBox, C.acc, 1, 0.75)

local allBtn = mk("TextButton", TB1, {
    Text = "All",
    Size = UDim2.new(0, 36, 1, 0), Position = UDim2.new(1, -78, 0, 0),
    BackgroundColor3 = C.on, TextColor3 = C.w,
    Font = Enum.Font.GothamBold, TextSize = FONT_BTN, ZIndex = 2,
})
corner(allBtn, 7)

local noneBtn = mk("TextButton", TB1, {
    Text = "✕",
    Size = UDim2.new(0, 36, 1, 0), Position = UDim2.new(1, -38, 0, 0),
    BackgroundColor3 = C.red, TextColor3 = C.w,
    Font = Enum.Font.GothamBold, TextSize = FONT_BTN, ZIndex = 2,
})
corner(noneBtn, 7)

-- ── Toolbar 2: Teleport ───────────────────────────────────────────────────────
local TB2 = mk("Frame", Content, {
    Size = UDim2.new(1, -14, 0, BTN_H),
    Position = UDim2.new(0, 7, 0, 7 + BTN_H + 6),
    BackgroundTransparency = 1,
})

local teleBtn = mk("TextButton", TB2, {
    Text = "⟶  Teleport to Nearest",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = C.tele, TextColor3 = C.w,
    Font = Enum.Font.GothamBold, TextSize = FONT_BTN, ZIndex = 2,
})
corner(teleBtn, 8)
stroke(teleBtn, C.tel2, 1, 0.5)

-- ── Status line ───────────────────────────────────────────────────────────────
local statusY = 7 + BTN_H + 6 + BTN_H + 4
statusLbl = mk("TextLabel", Content, {
    Text = "⟳  Scanning…",
    Size = UDim2.new(1, -14, 0, 14),
    Position = UDim2.new(0, 7, 0, statusY),
    TextColor3 = Color3.fromRGB(180, 180, 255),
    Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
})

-- ── Scroll list ───────────────────────────────────────────────────────────────
local scrollY = statusY + 16 + 4
local Scroll = mk("ScrollingFrame", Content, {
    Size     = UDim2.new(1, -6, 1, -scrollY),
    Position = UDim2.new(0, 3, 0, scrollY),
    BackgroundTransparency = 1,
    ScrollBarThickness     = SCROLL_TH,
    ScrollBarImageColor3   = C.acc,
    AutomaticCanvasSize    = Enum.AutomaticSize.Y,
    CanvasSize             = UDim2.new(0, 0, 0, 0),
    ScrollingEnabled       = true,
    ElasticBehavior        = Enum.ElasticBehavior.WhenScrollable,
})
local listLayout = Instance.new("UIListLayout", Scroll)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding   = UDim.new(0, 3)
pad(Scroll, 4, 6, 3, 3)

-- ── Build category headers + fish rows ───────────────────────────────────────
local byCategory = {}
for i in ipairs(CATEGORIES) do byCategory[i] = {} end
for _, f in ipairs(FISH) do table.insert(byCategory[f.cat], f) end

local layoutOrder = 0

local function makeRow(f, catColor)
    layoutOrder += 1
    local key, lbl_ = f.key, f.label

    local Row = mk("Frame", Scroll, {
        Name = "R_"..key,
        Size = UDim2.new(1, -4, 0, ROW_H),
        BackgroundColor3 = C.bg2,
        LayoutOrder = layoutOrder,
    })
    corner(Row, 7)

    -- toggle swatch (big enough for thumb)
    local swatch = mk("TextButton", Row, {
        Size     = UDim2.new(0, SWATCH_SZ, 0, SWATCH_SZ),
        Position = UDim2.new(0, 8, 0.5, -SWATCH_SZ/2),
        BackgroundColor3 = C.off,
        Text = "", ZIndex = 2,
    })
    corner(swatch, 6)

    mk("TextLabel", swatch, {
        Name = "chk", Text = "✓",
        Size = UDim2.new(1, 0, 1, 0),
        TextColor3 = C.w, Font = Enum.Font.GothamBold,
        TextSize = 12, Visible = false, ZIndex = 3,
    })

    mk("TextLabel", Row, {
        Text = lbl_,
        Size = UDim2.new(1, -(SWATCH_SZ + 20 + 36), 1, 0),
        Position = UDim2.new(0, SWATCH_SZ + 16, 0, 0),
        TextColor3 = C.txts, Font = Enum.Font.Gotham, TextSize = FONT_ROW,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
    })

    local cntLbl = mk("TextLabel", Row, {
        Text = "",
        Size = UDim2.new(0, 32, 1, 0),
        Position = UDim2.new(1, -34, 0, 0),
        TextColor3 = C.on, Font = Enum.Font.GothamBold,
        TextSize = FONT_CNT, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2,
    })
    countLabels[key] = cntLbl

    local function refresh()
        local on = selected[key]
        swatch.BackgroundColor3 = on and catColor or C.off
        local chk = swatch:FindFirstChild("chk")
        if chk then chk.Visible = on end
        local nameLbl = Row:FindFirstChildOfClass("TextLabel")
        -- walk children properly
        for _, c in ipairs(Row:GetChildren()) do
            if c:IsA("TextLabel") and c ~= cntLbl then
                c.TextColor3 = on and C.txt or C.txts
            end
        end
        Row.BackgroundColor3 = on and C.bg3 or C.bg2
    end
    refresh()

    local function toggle()
        selected[key] = not selected[key]
        refresh()
        applyHighlights()
    end

    -- both swatch and full row are tappable
    swatch.MouseButton1Click:Connect(toggle)
    Row.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1
        or inp.UserInputType == Enum.UserInputType.Touch then
            toggle()
        end
    end)

    rowRefs[key] = { row = Row, refresh = refresh }
end

local function makeCatHeader(ci, catData)
    layoutOrder += 1
    local hdr = mk("TextButton", Scroll, {
        Name  = "Cat_"..ci,
        Size  = UDim2.new(1, -4, 0, CAT_H),
        BackgroundColor3 = C.bg3,
        TextColor3 = catData.color,
        Text  = "▾  "..catData.name,
        Font  = Enum.Font.GothamBold, TextSize = FONT_CAT,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = layoutOrder, ZIndex = 2,
    })
    corner(hdr, 7); pad(hdr, 0, 0, 10, 0)
    stroke(hdr, catData.color, 1, 0.7)

    -- category All button
    local cAll = mk("TextButton", hdr, {
        Text = "All",
        Size = UDim2.new(0, 34, 0, 24), Position = UDim2.new(1, -74, 0.5, -12),
        BackgroundColor3 = catData.color, TextColor3 = C.bg,
        Font = Enum.Font.GothamBold, TextSize = 11, ZIndex = 3,
    })
    corner(cAll, 6)
    local cNone = mk("TextButton", hdr, {
        Text = "✕",
        Size = UDim2.new(0, 34, 0, 24), Position = UDim2.new(1, -36, 0.5, -12),
        BackgroundColor3 = C.off, TextColor3 = C.txt,
        Font = Enum.Font.GothamBold, TextSize = 11, ZIndex = 3,
    })
    corner(cNone, 6)

    cAll.MouseButton1Click:Connect(function()
        for _, f in ipairs(byCategory[ci]) do
            selected[f.key] = true
            if rowRefs[f.key] then rowRefs[f.key].refresh() end
        end; applyHighlights()
    end)
    cNone.MouseButton1Click:Connect(function()
        for _, f in ipairs(byCategory[ci]) do
            selected[f.key] = false
            if rowRefs[f.key] then rowRefs[f.key].refresh() end
        end; applyHighlights()
    end)

    catCollapsed[ci] = false
    hdr.MouseButton1Click:Connect(function()
        catCollapsed[ci] = not catCollapsed[ci]
        hdr.Text = (catCollapsed[ci] and "▸  " or "▾  ")..catData.name
        for _, f in ipairs(byCategory[ci]) do
            local r = rowRefs[f.key]
            if r then r.row.Visible = not catCollapsed[ci] end
        end
    end)
end

for ci, catData in ipairs(CATEGORIES) do
    if #byCategory[ci] > 0 then
        makeCatHeader(ci, catData)
        for _, f in ipairs(byCategory[ci]) do makeRow(f, catData.color) end
    end
end

-- ── Status flash ──────────────────────────────────────────────────────────────
local flashTask
local function flash(msg, ok)
    if not statusLbl then return end
    statusLbl.Text       = msg
    statusLbl.TextColor3 = ok and C.on or C.red
    if flashTask then task.cancel(flashTask) end
    flashTask = task.delay(3.5, function()
        if statusLbl then statusLbl.Text = "" end
    end)
end

-- ── Teleport button ───────────────────────────────────────────────────────────
teleBtn.MouseButton1Click:Connect(function()
    TweenService:Create(teleBtn, TweenInfo.new(0.07),
        {BackgroundColor3 = C.tel2}):Play()
    task.delay(0.18, function()
        TweenService:Create(teleBtn, TweenInfo.new(0.2),
            {BackgroundColor3 = C.tele}):Play()
    end)
    flash(teleportNearest())
end)

-- ── All / None ────────────────────────────────────────────────────────────────
local function setAll(v)
    for _, f in ipairs(FISH) do
        selected[f.key] = v
        if rowRefs[f.key] then rowRefs[f.key].refresh() end
    end
    applyHighlights()
end
allBtn.MouseButton1Click:Connect(function() setAll(true) end)
noneBtn.MouseButton1Click:Connect(function() setAll(false) end)

-- ── Search ────────────────────────────────────────────────────────────────────
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local q = searchBox.Text:lower()
    for _, f in ipairs(FISH) do
        local r = rowRefs[f.key]
        if r then
            r.row.Visible = not catCollapsed[f.cat]
                and (q == "" or f.label:lower():find(q, 1, true) ~= nil)
        end
    end
end)

-- ── Panel open / close ───────────────────────────────────────────────────────
local panelOpen = false
local TI = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function openPanel()
    panelOpen      = true
    Panel.Visible  = true
    Panel.Size     = UDim2.new(0, PW, 0, 0)
    TweenService:Create(Panel, TI, {Size = UDim2.new(0, PW, 0, PH)}):Play()
    TweenService:Create(ToggleBtn, TI, {BackgroundColor3 = C.acc2}):Play()
end
local function closePanel()
    panelOpen = false
    TweenService:Create(Panel, TI, {Size = UDim2.new(0, PW, 0, 0)}):Play()
    TweenService:Create(ToggleBtn, TI, {BackgroundColor3 = C.bg2}):Play()
    task.delay(0.19, function()
        if not panelOpen then Panel.Visible = false end
    end)
end

ToggleBtn.MouseButton1Click:Connect(function()
    if panelOpen then closePanel() else openPanel() end
end)
closeBtn.MouseButton1Click:Connect(closePanel)

-- ── Touch drag ────────────────────────────────────────────────────────────────
-- Handles both mouse (desktop executor) and finger (mobile).
local dragging, dStart, pStart = false, nil, nil

local function onDragStart(inp)
    dragging = true
    dStart   = Vector2.new(inp.Position.X, inp.Position.Y)
    pStart   = Panel.Position
end
local function onDragMove(inp)
    if not dragging then return end
    local d = Vector2.new(inp.Position.X, inp.Position.Y) - dStart
    Panel.Position = UDim2.new(
        pStart.X.Scale, pStart.X.Offset + d.X,
        pStart.Y.Scale, pStart.Y.Offset + d.Y
    )
end
local function onDragEnd(inp)
    dragging = false
end

TBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        onDragStart(inp)
    end
end)
UserInputService.InputChanged:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseMovement
    or inp.UserInputType == Enum.UserInputType.Touch then
        onDragMove(inp)
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
    or inp.UserInputType == Enum.UserInputType.Touch then
        onDragEnd(inp)
    end
end)

-- ── Fire initial scan ─────────────────────────────────────────────────────────
task.spawn(doInitialScan)

print("[FishHL v3  mobile] ✓  Tap 🎣 to open panel")
