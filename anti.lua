--[[
    Helix Menu v3 (Luau)

    A license login opens first. License key: ESP-7K3Q-M9XD-4TWB-82LF
    (edit the LICENSE_KEYS table below to add or change keys)

    Visuals tab : highlight, nicknames, distance, health text, health bar,
                  team colors, team check, through-walls, transparency,
                  max distance and text size sliders
    Colors tab  : fill color and outline color presets
    Anti-AFK tab: go to nearest player in range, walk in circle, auto jump
    Misc tab    : click teleport, noclip
    About tab   : credits and a button that copies the Discord link
                  (set DISCORD_LINK near the top of the script)
    The menu can be resized by dragging any of its four corners.
    Settings tab: accent color, menu key rebind, disable all, quit

    Default menu key: RightShift (can be changed in Settings)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

-- =========================================================
-- Settings & theme
-- =========================================================
local Settings = {
    -- toggles
    Highlight = false,
    Names = false,
    UseDisplayName = true,
    Distance = false,
    Health = false,
    HealthBar = false,
    TeamColors = true,
    TeamCheck = false,
    ThroughWalls = true,
    -- sliders
    FillTransparency = 0.5,
    OutlineTransparency = 0,
    MaxDistance = 1000,
    TextSize = 14,
    -- colors
    FillColor = Color3.fromRGB(255, 60, 60),
    OutlineColor = Color3.fromRGB(255, 255, 255),
    -- anti-afk
    AntiAFK = false,
    WalkCircle = true,
    CircleRadius = 10,
    AutoJump = false,
    JumpInterval = 5,
    FollowNearest = false,
    FollowRadius = 80,
    FollowStopDistance = 6,
    -- esp radius extras
    UnlimitedDistance = false,
    DistanceFade = false,
    -- noclip
    Noclip = false,
    NoclipHover = true,
    NoclipSpeed = 40,
    -- click teleport (bind can be a mouse button or a key)
    ClickTP = false,
    TPBind = Enum.UserInputType.MouseButton1,
    -- misc
    MenuKey = Enum.KeyCode.RightShift,
}

local Theme = {
    Bg = Color3.fromRGB(6, 6, 9),
    Title = Color3.fromRGB(10, 11, 16),
    Element = Color3.fromRGB(14, 16, 22),
    ElementHover = Color3.fromRGB(18, 26, 40),
    Stroke = Color3.fromRGB(18, 52, 110),
    Text = Color3.fromRGB(235, 245, 255),
    SubText = Color3.fromRGB(110, 145, 190),
    Off = Color3.fromRGB(28, 34, 48),
    Accent = Color3.fromRGB(0, 170, 255),
    Danger = Color3.fromRGB(200, 50, 70),
}

local Palette = {
    Color3.fromRGB(255, 60, 60),
    Color3.fromRGB(255, 150, 50),
    Color3.fromRGB(255, 220, 60),
    Color3.fromRGB(70, 200, 110),
    Color3.fromRGB(60, 200, 230),
    Color3.fromRGB(0, 170, 255),
    Color3.fromRGB(170, 90, 240),
    Color3.fromRGB(255, 105, 180),
    Color3.fromRGB(255, 255, 255),
}

-- =========================================================
-- Helpers
-- =========================================================
local connections = {} -- global connections, disconnected on quit
local refreshers = {} -- UI refresh callbacks (toggles, sliders, swatches)
local valueListeners = {} -- [settingKey] = {callbacks} so sliders and inputs stay in sync

local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

local function refreshUI()
    for _, f in ipairs(refreshers) do f() end
end

local function new(class, props, children)
    local inst = Instance.new(class)
    local parent = props.Parent
    props.Parent = nil
    for k, v in pairs(props) do inst[k] = v end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    inst.Parent = parent
    return inst
end

-- All corners are rounded 1.5x more than the nominal radius
local function corner(r)
    return new("UICorner", { CornerRadius = UDim.new(0, math.floor(r * 1.5)) })
end

local function stroke(color, thickness)
    return new("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function tween(inst, props, t, style, dir)
    TweenService:Create(
        inst,
        TweenInfo.new(t or 0.15, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
        props
    ):Play()
end

local function getGuiParent()
    local ok, ui = pcall(function()
        return (gethui and gethui()) or game:GetService("CoreGui")
    end)
    if ok and ui then return ui end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local oldGui = getGuiParent():FindFirstChild("ESPMenu")
if oldGui then oldGui:Destroy() end

-- =========================================================
-- License login (opens first; the menu only loads after a valid key)
-- =========================================================
local LICENSE_KEYS = {
    ["HML-7K3Q-M9XD-4TWB-82LF"] = true,
}
local SAVE_FILE = "esp_license.txt" -- remembers the last key (if the executor allows files)

-- Put your Discord invite here (used by the "Copy Discord link" button on the About tab)
local DISCORD_LINK = "https://discord.gg/your-invite"

local function copyToClipboard(text)
    local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
    if not fn then return false end
    return (pcall(fn, text))
end

local function loginScreen()
    local parent = getGuiParent()
    local previous = parent:FindFirstChild("ESPLogin")
    if previous then previous:Destroy() end

    local result = Instance.new("BindableEvent")
    local conns = {}
    local rng = Random.new()
    local GREEN = Color3.fromRGB(70, 220, 110)
    local RED = Theme.Danger
    local W, H = 400, 340
    local gui = new("ScreenGui", {
        Name = "ESPLogin",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Parent = parent,
    })

    -- dimmed backdrop
    local backdrop = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = gui,
    })

    -- window with a softly pulsing accent border
    local frameStroke = stroke(Theme.Accent, 1.5)
    frameStroke.Transparency = 0.35
    local frame = new("Frame", {
        Size = UDim2.fromOffset(W, H),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = Theme.Bg,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = gui,
    }, { corner(12), frameStroke })
    local scale = new("UIScale", { Scale = 0, Parent = frame })

    TweenService:Create(
        frameStroke,
        TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
        { Transparency = 0.75 }
    ):Play()

    -- animated background: rotating glow + drifting particles
    local bg = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 0,
        Parent = frame,
    }, { corner(12) })
    local bgGradient = new("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Bg),
            ColorSequenceKeypoint.new(0.5, Theme.Bg:Lerp(Theme.Accent, 0.18)),
            ColorSequenceKeypoint.new(1, Theme.Bg),
        }),
        Parent = bg,
    })

    local particles = {}
    for i = 1, 24 do
        local size = rng:NextInteger(2, 4)
        particles[i] = {
            dot = new("Frame", {
                Size = UDim2.fromOffset(size, size),
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundColor3 = Theme.Accent,
                BorderSizePixel = 0,
                ZIndex = 0,
                Parent = bg,
            }, { corner(5) }),
            x = rng:NextNumber(),
            y = rng:NextNumber(),
            speed = rng:NextNumber(0.03, 0.1),
            drift = rng:NextNumber(0.01, 0.03),
            phase = rng:NextNumber(0, 6.28),
            base = rng:NextNumber(0.3, 0.7),
        }
    end

    -- logo: animated double helix
    local helix = new("Frame", {
        Size = UDim2.fromOffset(160, 56),
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 22),
        BackgroundTransparency = 1,
        Parent = frame,
    })
    local strands = {}
    local COLUMNS = 15
    for i = 1, COLUMNS do
        local rung = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 0.75,
            BorderSizePixel = 0,
            Parent = helix,
        })
        local a = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Theme.Accent,
            BorderSizePixel = 0,
            Parent = helix,
        }, { corner(5) })
        local b = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.fromRGB(190, 235, 255),
            BorderSizePixel = 0,
            Parent = helix,
        }, { corner(5) })
        strands[i] = { x = (i - 1) / (COLUMNS - 1), rung = rung, a = a, b = b }
    end

    local helixTime, speed = 0, 2
    table.insert(conns, RunService.RenderStepped:Connect(function(dt)
        helixTime += dt * speed
        local now = os.clock()
        bgGradient.Rotation = (now * 20) % 360

        for i, s in ipairs(strands) do
            local phase = helixTime + i * 0.45
            local offset = math.sin(phase) * 20
            local depth = math.cos(phase) -- -1 .. 1
            local size = 6 + depth * 2.5

            s.a.Position = UDim2.new(s.x, 0, 0.5, offset)
            s.a.Size = UDim2.fromOffset(size, size)
            s.a.BackgroundTransparency = 0.45 - depth * 0.4

            s.b.Position = UDim2.new(s.x, 0, 0.5, -offset)
            s.b.Size = UDim2.fromOffset(12 - size, 12 - size)
            s.b.BackgroundTransparency = 0.45 + depth * 0.4

            s.rung.Position = UDim2.new(s.x, 0, 0.5, 0)
            s.rung.Size = UDim2.fromOffset(1, math.abs(offset) * 2)
        end

        for _, p in ipairs(particles) do
            p.y -= p.speed * dt
            if p.y < -0.05 then
                p.y = 1.05
                p.x = rng:NextNumber()
            end
            p.dot.Position = UDim2.fromScale(p.x + math.sin(now * 0.8 + p.phase) * p.drift, p.y)
            local edge = math.min(p.y, 1 - p.y)
            p.dot.BackgroundTransparency = 1 - p.base * math.clamp(edge * 5, 0, 1)
        end
    end))

    -- title
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 30),
        Position = UDim2.fromOffset(0, 88),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        TextSize = 24,
        TextColor3 = Color3.new(1, 1, 1),
        Text = "HELIX MENU",
        Parent = frame,
    })
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        Position = UDim2.fromOffset(0, 118),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = Theme.SubText,
        Text = "License verification",
        Parent = frame,
    })

    -- close button
    local closeBtn = new("TextButton", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, -38, 0, 10),
        BackgroundColor3 = Theme.Element,
        BackgroundTransparency = 0.3,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = Theme.Text,
        Text = "X",
        Parent = frame,
    }, { corner(6) })
    closeBtn.MouseEnter:Connect(function() tween(closeBtn, { BackgroundColor3 = Theme.Danger }) end)
    closeBtn.MouseLeave:Connect(function() tween(closeBtn, { BackgroundColor3 = Theme.Element }) end)

    -- license key input
    new("TextLabel", {
        Size = UDim2.new(1, -56, 0, 14),
        Position = UDim2.fromOffset(28, 148),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "LICENSE KEY",
        Parent = frame,
    })

    local boxStroke = stroke(Theme.Stroke, 1.5)
    local box = new("TextBox", {
        Size = UDim2.new(1, -56, 0, 42),
        Position = UDim2.fromOffset(28, 166),
        BackgroundColor3 = Theme.Element,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 15,
        TextColor3 = Theme.Text,
        PlaceholderText = "HML-XXXX-XXXX-XXXX-XXXX",
        PlaceholderColor3 = Theme.SubText,
        Text = "",
        Parent = frame,
    }, { corner(8), boxStroke })
    box.Focused:Connect(function() tween(boxStroke, { Color = Theme.Accent }) end)

    local status = new("TextLabel", {
        Size = UDim2.new(1, -56, 0, 18),
        Position = UDim2.fromOffset(28, 214),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = Theme.SubText,
        Text = "",
        Parent = frame,
    })

    -- login button (gradient)
    local normalTint = Color3.new(0.94, 0.94, 0.94)
    local loginBtn = new("TextButton", {
        Size = UDim2.new(1, -56, 0, 44),
        Position = UDim2.fromOffset(28, 240),
        BackgroundColor3 = normalTint,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBlack,
        TextSize = 15,
        TextColor3 = Color3.new(0, 0, 0),
        Text = "LOGIN",
        Parent = frame,
    }, { corner(8) })
    local btnGradient = new("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new(
            Theme.Accent:Lerp(Color3.new(1, 1, 1), 0.25),
            Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.25)
        ),
        Parent = loginBtn,
    })
    loginBtn.MouseEnter:Connect(function() tween(loginBtn, { BackgroundColor3 = Color3.new(1, 1, 1) }) end)
    loginBtn.MouseLeave:Connect(function() tween(loginBtn, { BackgroundColor3 = normalTint }) end)
    loginBtn.MouseButton1Down:Connect(function()
        tween(loginBtn, { BackgroundColor3 = Color3.new(0.72, 0.72, 0.72) }, 0.08)
    end)
    loginBtn.MouseButton1Up:Connect(function()
        tween(loginBtn, { BackgroundColor3 = Color3.new(1, 1, 1) }, 0.12)
    end)

    -- footer
    new("TextLabel", {
        Size = UDim2.new(1, -56, 0, 14),
        Position = UDim2.fromOffset(28, 300),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Key format: HML-XXXX-XXXX-XXXX-XXXX",
        Parent = frame,
    })
    new("TextLabel", {
        Size = UDim2.new(1, -56, 0, 14),
        Position = UDim2.fromOffset(28, 300),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "v3.0",
        Parent = frame,
    })

    -- auto-fill the last used key
    pcall(function()
        if isfile and readfile and isfile(SAVE_FILE) then
            box.Text = readfile(SAVE_FILE)
        end
    end)

    -- logic
    local attempts, lockedUntil, busy = 0, 0, false

    local function setStatus(text, color)
        status.Text = text
        status.TextColor3 = color
    end

    local function shake()
        for _, dx in ipairs({ -10, 10, -6, 6, 0 }) do
            tween(frame, { Position = UDim2.new(0.5, dx, 0.5, 0) }, 0.05)
            task.wait(0.05)
        end
    end

    local function finish(ok)
        for _, c in ipairs(conns) do c:Disconnect() end
        table.clear(conns)
        tween(backdrop, { BackgroundTransparency = 1 }, 0.3)
        tween(scale, { Scale = 0 }, 0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        task.wait(0.35)
        gui:Destroy()
        result:Fire(ok)
    end

    local function attempt()
        if busy then return end

        local now = os.clock()
        if now < lockedUntil then
            setStatus(string.format("Too many attempts. Wait %ds.", math.ceil(lockedUntil - now)), RED)
            return
        end

        local key = string.upper((box.Text:gsub("%s+", "")))
        if key == "" then
            setStatus("Please enter a license key.", RED)
            tween(boxStroke, { Color = RED })
            task.spawn(shake)
            return
        end

        busy = true
        loginBtn.Text = "VERIFYING..."
        setStatus("Verifying license...", Theme.SubText)
        speed = 6 -- helix spins faster while verifying
        task.wait(0.9)

        if LICENSE_KEYS[key] then
            pcall(function()
                if writefile then writefile(SAVE_FILE, key) end
            end)
            loginBtn.Text = "WELCOME"
            setStatus("License valid. Welcome!", GREEN)
            tween(boxStroke, { Color = GREEN })
            btnGradient.Color = ColorSequence.new(
                GREEN:Lerp(Color3.new(1, 1, 1), 0.25),
                GREEN:Lerp(Color3.new(0, 0, 0), 0.25)
            )
            speed = 10
            task.wait(0.9)
            finish(true)
        else
            busy = false
            speed = 2
            loginBtn.Text = "LOGIN"
            attempts += 1
            tween(boxStroke, { Color = RED })
            if attempts >= 5 then
                attempts = 0
                lockedUntil = os.clock() + 30
                setStatus("Too many attempts. Locked for 30s.", RED)
            else
                setStatus(string.format("Invalid license key (%d/5).", attempts), RED)
            end
            task.spawn(shake)
        end
    end

    loginBtn.MouseButton1Click:Connect(attempt)
    box.FocusLost:Connect(function(enterPressed)
        if enterPressed then attempt() end
    end)
    closeBtn.MouseButton1Click:Connect(function() finish(false) end)

    tween(scale, { Scale = 1 }, 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    local ok = result.Event:Wait()
    result:Destroy()
    return ok
end

if not loginScreen() then
    return -- login window was closed, the menu is not loaded
end

-- =========================================================
-- ESP logic
-- =========================================================
local tracked = {} -- [Player] = {Highlight, Billboard, NameLabel, InfoLabel, BarBg, BarFill, Conns}

local function colorFor(player)
    if Settings.TeamColors and player.Team then
        return player.TeamColor.Color
    end
    return Settings.FillColor
end

local function removeESP(player)
    local data = tracked[player]
    if not data then return end
    for _, c in ipairs(data.Conns) do c:Disconnect() end
    if data.Highlight then data.Highlight:Destroy() end
    if data.Billboard then data.Billboard:Destroy() end
    tracked[player] = nil
end

local function buildESP(player, character)
    local data = tracked[player]
    if not data then return end
    if data.Highlight then data.Highlight:Destroy() end
    if data.Billboard then data.Billboard:Destroy() end

    local hl = new("Highlight", {
        Name = "ESP_Highlight",
        Adornee = character,
        Enabled = false,
        Parent = character,
    })

    local root = character:WaitForChild("HumanoidRootPart", 5)
    local head = character:FindFirstChild("Head") or root
    if not head then return end

    local bb = new("BillboardGui", {
        Name = "ESP_Info",
        Size = UDim2.fromOffset(220, 60),
        StudsOffset = Vector3.new(0, 3.2, 0),
        AlwaysOnTop = true,
        Enabled = false,
        Adornee = head,
        Parent = character,
    }, {
        new("UIListLayout", {
            Padding = UDim.new(0, 2),
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Bottom,
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local nameLabel = new("TextLabel", {
        LayoutOrder = 1,
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = Settings.TextSize,
        TextStrokeTransparency = 0.3,
        Text = "",
        Parent = bb,
    })

    local infoLabel = new("TextLabel", {
        LayoutOrder = 2,
        Size = UDim2.new(1, 0, 0, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = Settings.TextSize - 2,
        TextColor3 = Color3.fromRGB(230, 230, 230),
        TextStrokeTransparency = 0.4,
        Text = "",
        Parent = bb,
    })

    local barFill
    local barBg = new("Frame", {
        LayoutOrder = 3,
        Size = UDim2.fromOffset(80, 5),
        BackgroundColor3 = Color3.fromRGB(20, 20, 20),
        BorderSizePixel = 0,
        Parent = bb,
    }, { corner(3) })
    barFill = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(70, 220, 110),
        BorderSizePixel = 0,
        Parent = barBg,
    }, { corner(3) })

    data.Highlight, data.Billboard = hl, bb
    data.NameLabel, data.InfoLabel = nameLabel, infoLabel
    data.BarBg, data.BarFill = barBg, barFill
end

local function trackPlayer(player)
    if player == LocalPlayer or tracked[player] then return end
    tracked[player] = { Conns = {} }
    local data = tracked[player]

    if player.Character then
        task.spawn(buildESP, player, player.Character)
    end
    table.insert(data.Conns, player.CharacterAdded:Connect(function(char)
        buildESP(player, char)
    end))
end

for _, p in ipairs(Players:GetPlayers()) do trackPlayer(p) end
connect(Players.PlayerAdded, trackPlayer)
connect(Players.PlayerRemoving, removeESP)

connect(RunService.RenderStepped, function()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position
    local anyText = Settings.Names or Settings.Distance or Settings.Health or Settings.HealthBar

    for player, data in pairs(tracked) do
        local char = player.Character
        local hl, bb = data.Highlight, data.Billboard
        if not (char and hl and hl.Parent and bb and bb.Parent) then continue end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        local dist = root and (root.Position - camPos).Magnitude or math.huge

        local hidden = (not Settings.UnlimitedDistance and dist > Settings.MaxDistance)
            or (hum ~= nil and hum.Health <= 0)
        if Settings.TeamCheck and LocalPlayer.Team and player.Team == LocalPlayer.Team then
            hidden = true
        end

        local color = colorFor(player)

        -- Highlight
        hl.Enabled = Settings.Highlight and not hidden
        hl.DepthMode = Settings.ThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop
            or Enum.HighlightDepthMode.Occluded
        hl.FillColor = color
        hl.OutlineColor = Settings.OutlineColor
        -- optional fade: players get more transparent the closer they are to the radius edge
        local fade = 0
        if Settings.DistanceFade and not Settings.UnlimitedDistance then
            fade = math.clamp(dist / Settings.MaxDistance, 0, 1) ^ 2
        end
        hl.FillTransparency = Settings.FillTransparency + (1 - Settings.FillTransparency) * fade
        hl.OutlineTransparency = Settings.OutlineTransparency
            + (1 - Settings.OutlineTransparency) * fade

        -- Billboard
        bb.Enabled = anyText and not hidden
        if bb.Enabled then
            data.NameLabel.Visible = Settings.Names
            data.NameLabel.Text = Settings.UseDisplayName and player.DisplayName or player.Name
            data.NameLabel.TextColor3 = color
            data.NameLabel.TextSize = Settings.TextSize
            data.InfoLabel.TextSize = math.max(Settings.TextSize - 2, 8)

            local parts = {}
            if Settings.Distance then
                table.insert(parts, string.format("%dm", math.floor(dist)))
            end
            if Settings.Health and hum then
                table.insert(parts, string.format("%d HP", math.floor(hum.Health)))
            end
            data.InfoLabel.Text = table.concat(parts, "  |  ")
            data.InfoLabel.Visible = #parts > 0

            data.BarBg.Visible = Settings.HealthBar and hum ~= nil
            if hum and hum.MaxHealth > 0 then
                local frac = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                data.BarFill.Size = UDim2.fromScale(frac, 1)
                data.BarFill.BackgroundColor3 =
                    Color3.fromRGB(230, 60, 60):Lerp(Color3.fromRGB(70, 220, 110), frac)
            end
        end
    end
end)

-- =========================================================
-- Anti-AFK: walks the character in a circle while enabled
-- =========================================================
local circleAngle = 0
local wasWalking = false
local jumpTimer = 0
local followTimer, followTarget = 0, nil

-- nearest living player within `radius` studs (returns their root part)
local function findNearestPlayer(origin, radius)
    local best, bestDist
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if r and h and h.Health > 0 then
                local d = (r.Position - origin).Magnitude
                if d <= radius and (not bestDist or d < bestDist) then
                    best, bestDist = r, d
                end
            end
        end
    end
    return best
end

-- Also stops Roblox's idle kick while enabled
connect(LocalPlayer.Idled, function()
    if not Settings.AntiAFK then return end
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end)

local function stopWalking()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum:Move(Vector3.zero, false) end
end

RunService:BindToRenderStep("ESPAntiAFK", Enum.RenderPriority.Input.Value + 1, function(dt)
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local alive = hum ~= nil and hum.Health > 0

    -- Movement: go to the nearest player in range, otherwise walk in a circle
    local root = alive and char:FindFirstChild("HumanoidRootPart")
    local moved = false

    if Settings.AntiAFK and alive and root then
        -- refresh the nearest-player target a few times per second
        followTimer += dt
        if followTimer >= 0.15 then
            followTimer = 0
            followTarget = Settings.FollowNearest
                and findNearestPlayer(root.Position, Settings.FollowRadius) or nil
        end
        if not Settings.FollowNearest then followTarget = nil end

        if followTarget and followTarget.Parent then
            local offset = followTarget.Position - root.Position
            local flat = Vector3.new(offset.X, 0, offset.Z)
            if flat.Magnitude > Settings.FollowStopDistance then
                hum:Move(flat.Unit, false)
            else
                hum:Move(Vector3.zero, false) -- close enough, stand next to them
            end
            moved = true
        elseif Settings.WalkCircle then
            -- radius = speed / angular speed
            local omega = math.max(hum.WalkSpeed, 1) / math.max(Settings.CircleRadius, 1)
            circleAngle = (circleAngle + omega * dt) % (math.pi * 2)
            hum:Move(Vector3.new(math.cos(circleAngle), 0, math.sin(circleAngle)), false)
            moved = true
        end
    else
        followTarget = nil
    end

    if moved then
        wasWalking = true
    elseif wasWalking then
        wasWalking = false
        stopWalking()
    end

    -- Auto jump
    if Settings.AntiAFK and Settings.AutoJump and alive then
        jumpTimer += dt
        if jumpTimer >= Settings.JumpInterval then
            jumpTimer = 0
            hum.Jump = true
        end
    else
        jumpTimer = 0
    end
end)

-- =========================================================
-- Click teleport: teleports to where the cursor points
-- =========================================================
local function teleportToMouse()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local cam = workspace.CurrentCamera
    if not (root and cam) then return end

    local mouse = UserInputService:GetMouseLocation()
    local ray = cam:ViewportPointToRay(mouse.X, mouse.Y)

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { char }

    local result = workspace:Raycast(ray.Origin, ray.Direction * 5000, params)
    if not result then return end

    local rotation = root.CFrame - root.CFrame.Position
    root.CFrame = CFrame.new(result.Position + Vector3.new(0, 3, 0)) * rotation
    root.AssemblyLinearVelocity = Vector3.zero
end

-- =========================================================
-- Noclip: walk through walls (optional hover so you don't fall through the floor)
-- =========================================================
local noclipSaved = {} -- parts that were colliding before noclip changed them

local function restoreNoclip()
    for part in pairs(noclipSaved) do
        if part.Parent then part.CanCollide = true end
    end
    table.clear(noclipSaved)
end

connect(RunService.Stepped, function()
    local char = LocalPlayer.Character
    if Settings.Noclip and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                noclipSaved[part] = true
                part.CanCollide = false
            end
        end

        if Settings.NoclipHover then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                local vy = 0
                if not UserInputService:GetFocusedTextBox() then
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                        vy = Settings.NoclipSpeed
                    elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                        vy = -Settings.NoclipSpeed
                    end
                end
                local v = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(v.X, vy, v.Z)
            end
        end
    elseif next(noclipSaved) then
        restoreNoclip()
    end
end)

-- =========================================================
-- GUI
-- =========================================================
local gui = new("ScreenGui", {
    Name = "ESPMenu",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent = getGuiParent(),
})

local WIDTH, HEIGHT, TITLE_H = 540, 380, 42

-- fit the window into small screens
local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
    or Vector2.new(1280, 720)
local startW = math.clamp(viewport.X - 40, 320, WIDTH)
local startH = math.clamp(viewport.Y - 40, 240, HEIGHT)

local main = new("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(startW, startH),
    Position = UDim2.new(0.5, -startW / 2, 0.5, -startH / 2),
    BackgroundColor3 = Theme.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = gui,
}, { corner(12), stroke(Theme.Stroke, 1) })

-- Open / close animation (scale pop)
local mainScale = new("UIScale", { Scale = 0, Parent = main })
local menuOpen = true

local function setMenuVisible(v)
    menuOpen = v
    if v then
        main.Visible = true
        mainScale.Scale = 0
        tween(mainScale, { Scale = 1 }, 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    else
        tween(mainScale, { Scale = 0 }, 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        task.delay(0.2, function()
            if not menuOpen then main.Visible = false end
        end)
    end
end

-- Glowing accent border
local mainStroke = main:FindFirstChildOfClass("UIStroke")
mainStroke.Color = Theme.Accent
mainStroke.Transparency = 0.45
table.insert(refreshers, function() mainStroke.Color = Theme.Accent end)

-- Animated background: slowly rotating blue glow + drifting particles
local bgLayer = new("Frame", {
    Name = "Background",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 0,
    Parent = main,
}, { corner(12) })

local bgGradient = new("UIGradient", { Rotation = 0, Parent = bgLayer })
local function refreshBackground()
    bgGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Bg),
        ColorSequenceKeypoint.new(0.5, Theme.Bg:Lerp(Theme.Accent, 0.16)),
        ColorSequenceKeypoint.new(1, Theme.Bg),
    })
end
table.insert(refreshers, refreshBackground)
refreshBackground()

local rng = Random.new()
local particles = {}
for i = 1, 26 do
    local size = rng:NextInteger(2, 5)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(size, size),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        ZIndex = 0,
        Parent = bgLayer,
    }, { corner(5) })
    particles[i] = {
        dot = dot,
        x = rng:NextNumber(),
        y = rng:NextNumber(),
        speed = rng:NextNumber(0.03, 0.12), -- screens per second
        drift = rng:NextNumber(0.01, 0.04),
        phase = rng:NextNumber(0, 6.28),
        base = rng:NextNumber(0.35, 0.8),
    }
end
table.insert(refreshers, function()
    for _, p in ipairs(particles) do p.dot.BackgroundColor3 = Theme.Accent end
end)

local bgTime = 0
connect(RunService.RenderStepped, function(dt)
    if not main.Visible then return end
    bgTime += dt
    bgGradient.Rotation = (bgTime * 20) % 360

    for _, p in ipairs(particles) do
        p.y -= p.speed * dt
        if p.y < -0.05 then
            p.y = 1.05
            p.x = rng:NextNumber()
        end
        local x = p.x + math.sin(bgTime * 0.8 + p.phase) * p.drift
        p.dot.Position = UDim2.fromScale(x, p.y)

        -- fade in/out near the top and bottom edges
        local edge = math.min(p.y, 1 - p.y)
        p.dot.BackgroundTransparency = 1 - p.base * math.clamp(edge * 5, 0, 1)
    end
end)

-- Toast notifications (slide in from the right, then slide out)
local toastHolder = new("Frame", {
    Size = UDim2.fromOffset(240, 300),
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -16, 1, -16),
    BackgroundTransparency = 1,
    Parent = gui,
}, {
    new("UIListLayout", {
        Padding = UDim.new(0, 6),
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        SortOrder = Enum.SortOrder.LayoutOrder,
    }),
})
local toastCount = 0

local function notify(text, color)
    toastCount += 1
    local wrap = new("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundTransparency = 1,
        LayoutOrder = toastCount,
        Parent = toastHolder,
    })
    local toast = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        Position = UDim2.new(1, 60, 0, 0),
        BackgroundColor3 = Theme.Bg,
        BorderSizePixel = 0,
        Parent = wrap,
    }, { corner(8), stroke(Theme.Stroke, 1) })
    new("Frame", {
        Size = UDim2.new(0, 4, 1, -14),
        Position = UDim2.fromOffset(10, 7),
        BackgroundColor3 = color or Theme.Accent,
        BorderSizePixel = 0,
        Parent = toast,
    }, { corner(2) })
    new("TextLabel", {
        Size = UDim2.new(1, -34, 1, 0),
        Position = UDim2.fromOffset(24, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = toast,
    })

    tween(toast, { Position = UDim2.fromOffset(0, 0) }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    task.delay(2.2, function()
        tween(toast, { Position = UDim2.new(1, 60, 0, 0) }, 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.wait(0.35)
        wrap:Destroy()
    end)
end

-- Title bar
local titleBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, TITLE_H),
    BackgroundColor3 = Theme.Title,
    BorderSizePixel = 0,
    Parent = main,
}, { corner(12) }) -- same radius as the window so the top corners match

-- square off the bottom corners of the rounded title bar
new("Frame", {
    Size = UDim2.new(1, 0, 0, 20),
    Position = UDim2.new(0, 0, 1, -20),
    BackgroundColor3 = Theme.Title,
    BorderSizePixel = 0,
    Parent = titleBar,
})

local accentDot = new("Frame", {
    Size = UDim2.fromOffset(10, 10),
    Position = UDim2.new(0, 14, 0.5, -5),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel = 0,
    Parent = titleBar,
}, { corner(5) })
table.insert(refreshers, function() accentDot.BackgroundColor3 = Theme.Accent end)

-- Pulsing dot
TweenService:Create(
    accentDot,
    TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
    { BackgroundTransparency = 0.7 }
):Play()

-- Animated gradient line under the title bar
local titleLine = new("Frame", {
    Size = UDim2.new(1, 0, 0, 2),
    Position = UDim2.new(0, 0, 1, -2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = titleBar,
})
local lineGradient = new("UIGradient", { Offset = Vector2.new(-1, 0), Parent = titleLine })
local function refreshLine()
    lineGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.new(0, 0, 0)),
        ColorSequenceKeypoint.new(0.5, Theme.Accent),
        ColorSequenceKeypoint.new(1, Color3.new(0, 0, 0)),
    })
end
table.insert(refreshers, refreshLine)
refreshLine()
TweenService:Create(
    lineGradient,
    TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
    { Offset = Vector2.new(1, 0) }
):Play()

new("TextLabel", {
    Size = UDim2.new(1, -120, 1, 0),
    Position = UDim2.fromOffset(32, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextColor3 = Theme.Text,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Helix Menu",
    Parent = titleBar,
})

local function titleButton(text, xOffset, color)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, xOffset, 0.5, -14),
        BackgroundColor3 = Theme.Element,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = Theme.Text,
        Text = text,
        Parent = titleBar,
    }, { corner(6) })
    b.MouseEnter:Connect(function() tween(b, { BackgroundColor3 = color }) end)
    b.MouseLeave:Connect(function() tween(b, { BackgroundColor3 = Theme.Element }) end)
    return b
end

local minimizeBtn = titleButton("–", -70, Theme.ElementHover)
local closeBtn = titleButton("X", -36, Theme.Danger)

-- Body
local body = new("Frame", {
    Size = UDim2.new(1, 0, 1, -TITLE_H),
    Position = UDim2.fromOffset(0, TITLE_H),
    BackgroundTransparency = 1,
    Parent = main,
})

local tabBar = new("Frame", {
    Size = UDim2.new(1, -24, 0, 32),
    Position = UDim2.fromOffset(12, 8),
    BackgroundColor3 = Theme.Element,
    BorderSizePixel = 0,
    Parent = body,
}, { corner(8) })

local pageHolder = new("Frame", {
    Size = UDim2.new(1, -24, 1, -52),
    Position = UDim2.fromOffset(12, 46),
    BackgroundTransparency = 1,
    Parent = body,
})

-- Tabs
-- ---------------------------------------------------------
-- Icons: grey vector-style icons drawn from frames (no emoji font involved).
-- To use your own imported images instead, fill ICON_IMAGES, e.g.
--     ICON_IMAGES.eye = "rbxassetid://123456789"
-- ---------------------------------------------------------
local ICON_GREY = Color3.fromRGB(150, 152, 160)
local ICON_LIGHT = Color3.fromRGB(205, 207, 214)
local ICON_IMAGES = {}

local TAB_ICONS = {
    Visuals = "eye",
    Colors = "palette",
    ["Anti-AFK"] = "clock",
    Misc = "sliders",
    Settings = "gear",
    About = "info",
}
local SECTION_ICONS = {
    ["Players"] = "user",
    ["Info"] = "info",
    ["ESP radius"] = "target",
    ["Tuning"] = "sliders",
    ["Highlight"] = "palette",
    ["Anti-AFK"] = "clock",
    ["Walk in circle"] = "orbit",
    ["Auto jump"] = "arrow",
    ["Click teleport"] = "target",
    ["Noclip"] = "ghost",
    ["Menu"] = "gear",
    ["Actions"] = "power",
    ["Follow nearest player"] = "user",
    ["About"] = "info",
    ["Credits"] = "user",
    ["Links"] = "orbit",
}

local function makeIcon(name, parent, position, size, color)
    color = color or ICON_GREY
    local parts = {} -- { instance, property }
    local thickness = math.max(1, size / 10)

    local holder = new("Frame", {
        Name = "Icon_" .. name,
        Size = UDim2.fromOffset(size, size),
        Position = position,
        BackgroundTransparency = 1,
        Parent = parent,
    })

    local function setColor(c, animate)
        for _, p in ipairs(parts) do
            if animate then
                tween(p[1], { [p[2]] = c }, 0.25)
            else
                p[1][p[2]] = c
            end
        end
    end
    local icon = { holder = holder, setColor = setColor }

    -- imported image override
    if ICON_IMAGES[name] then
        local img = new("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = ICON_IMAGES[name],
            ImageColor3 = color,
            Parent = holder,
        })
        parts[1] = { img, "ImageColor3" }
        return icon
    end

    -- all shapes use a 16x16 grid with center coordinates
    local function rect(cx, cy, w, h, rot, round)
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(cx / 16, cy / 16),
            Size = UDim2.fromScale(w / 16, h / 16),
            Rotation = rot or 0,
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Parent = holder,
        })
        if round then new("UICorner", { CornerRadius = UDim.new(round, 0), Parent = f }) end
        table.insert(parts, { f, "BackgroundColor3" })
    end

    local function ring(cx, cy, w, h, round)
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(cx / 16, cy / 16),
            Size = UDim2.fromScale(w / 16, h / 16),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Parent = holder,
        })
        if round then new("UICorner", { CornerRadius = UDim.new(round, 0), Parent = f }) end
        local s = new("UIStroke", {
            Color = color,
            Thickness = thickness,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = f,
        })
        table.insert(parts, { s, "Color" })
    end

    local shapes = {
        eye = function()
            ring(8, 8, 15, 9, 0.5)
            rect(8, 8, 4, 4, 0, 0.5)
        end,
        palette = function()
            ring(8, 8, 14, 14, 0.5)
            rect(5.5, 6.6, 2.4, 2.4, 0, 0.5)
            rect(9, 5.2, 2.4, 2.4, 0, 0.5)
            rect(10.8, 9, 2.4, 2.4, 0, 0.5)
        end,
        sliders = function()
            rect(8, 3.5, 14, 1.2)
            rect(8, 8, 14, 1.2)
            rect(8, 12.5, 14, 1.2)
            rect(5, 3.5, 3.2, 3.2, 0, 0.5)
            rect(11, 8, 3.2, 3.2, 0, 0.5)
            rect(7, 12.5, 3.2, 3.2, 0, 0.5)
        end,
        gear = function()
            ring(8, 8, 8, 8, 0.5)
            for i = 0, 7 do
                local a = math.rad(i * 45)
                rect(8 + math.cos(a) * 5.6, 8 + math.sin(a) * 5.6, 2.2, 2.8, i * 45 - 90, 0.2)
            end
        end,
        user = function()
            rect(8, 5, 6, 6, 0, 0.5)
            rect(8, 12.5, 11, 5, 0, 0.5)
        end,
        info = function()
            ring(8, 8, 14, 14, 0.5)
            rect(8, 5.2, 1.8, 1.8, 0, 0.5)
            rect(8, 9.6, 1.6, 4.2, 0, 0.4)
        end,
        target = function()
            ring(8, 8, 11, 11, 0.5)
            rect(8, 8, 3, 3, 0, 0.5)
            rect(8, 1.5, 1.4, 3)
            rect(8, 14.5, 1.4, 3)
            rect(1.5, 8, 3, 1.4)
            rect(14.5, 8, 3, 1.4)
        end,
        clock = function()
            ring(8, 8, 14, 14, 0.5)
            rect(8, 5.5, 1.4, 5, 0, 0.4)
            rect(10, 8, 4, 1.4, 0, 0.4)
        end,
        arrow = function()
            rect(8, 9, 1.8, 10, 0, 0.4)
            rect(5.9, 5.6, 1.8, 6, 45, 0.4)
            rect(10.1, 5.6, 1.8, 6, -45, 0.4)
        end,
        ghost = function()
            ring(8, 8, 11, 14, 0.45)
            rect(6, 7, 2, 2.4, 0, 0.5)
            rect(10, 7, 2, 2.4, 0, 0.5)
        end,
        orbit = function()
            ring(8, 8, 12, 12, 0.5)
            rect(8, 2, 3.4, 3.4, 0, 0.5)
        end,
        power = function()
            ring(8, 9, 11, 11, 0.5)
            rect(8, 4, 1.7, 7, 0, 0.4)
        end,
    }
    local draw = shapes[name]
    if draw then draw() end
    return icon
end

local tabIcons, tabPads = {}, {}
local pages, tabButtons, tabIndex = {}, {}, {}
local TAB_COUNT = 6

-- Sliding highlight behind the active tab
local tabPill = new("Frame", {
    Size = UDim2.new(1 / TAB_COUNT, -6, 1, -6),
    Position = UDim2.new(0, 3, 0, 3),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel = 0,
    Parent = tabBar,
}, { corner(6) })
table.insert(refreshers, function() tabPill.BackgroundColor3 = Theme.Accent end)

-- Cascade: rows of a page fade in one after another
local originalProps = {} -- [instance] = {property = original value}

local function cascade(page)
    local order = 0
    for _, row in ipairs(page:GetChildren()) do
        if row:IsA("GuiObject") then
            order += 1
            local delay = math.min(order, 14) * 0.03

            local list = { row }
            for _, d in ipairs(row:GetDescendants()) do table.insert(list, d) end

            for _, inst in ipairs(list) do
                local props = originalProps[inst]
                if not props then
                    props = {}
                    if inst:IsA("GuiObject") then
                        props.BackgroundTransparency = inst.BackgroundTransparency
                    end
                    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                        props.TextTransparency = inst.TextTransparency
                    end
                    if inst:IsA("UIStroke") then
                        props.Transparency = inst.Transparency
                    end
                    originalProps[inst] = props
                end
                for prop, value in pairs(props) do
                    inst[prop] = 1
                    task.delay(delay, function()
                        if inst.Parent then tween(inst, { [prop] = value }, 0.3) end
                    end)
                end
            end
        end
    end
end

local currentTab
local function selectTab(name)
    -- pages slide in from the side the tab is on
    local dir = (currentTab and tabIndex[name] < tabIndex[currentTab]) and -1 or 1
    currentTab = name

    for n, p in pairs(pages) do
        if n == name then
            if not p.Visible then
                p.Position = UDim2.fromOffset(dir * 40, 0)
                p.Visible = true
                tween(p, { Position = UDim2.fromOffset(0, 0) }, 0.4,
                    Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                cascade(p)
            end
        else
            p.Visible = false
        end
    end
    tween(tabPill, {
        Position = UDim2.new((tabIndex[name] - 1) / TAB_COUNT, 3, 0, 3),
    }, 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    for n, b in pairs(tabButtons) do
        local active = (n == name)
        tween(b, { TextColor3 = active and Color3.new(0, 0, 0) or Theme.SubText })
        tabIcons[n].setColor(active and Color3.new(0, 0, 0) or ICON_GREY, true)
    end
end

local function createTab(name, index, total)
    local tabPad = new("UIPadding", { PaddingLeft = UDim.new(0, 24) })
    local btn = new("TextButton", {
        Size = UDim2.new(1 / total, -6, 1, -6),
        Position = UDim2.new((index - 1) / total, 3, 0, 3),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextColor3 = Theme.SubText,
        Text = name,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = tabBar,
    }, { corner(6), tabPad })
    tabPads[name] = tabPad
    tabIndex[name] = index
    -- UIPadding also shifts child objects, so the icon is offset by -padding (24) to sit at x = 6
    tabIcons[name] = makeIcon(TAB_ICONS[name] or "", btn, UDim2.fromOffset(6 - 24, 6), 14, ICON_GREY)

    local page = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Stroke,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = pageHolder,
    }, {
        new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
        new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
    })

    btn.MouseButton1Click:Connect(function() selectTab(name) end)
    pages[name] = page
    tabButtons[name] = btn
    btn.MouseEnter:Connect(function()
        if page.Visible then return end
        tween(btn, { TextColor3 = Theme.Text })
        tabIcons[name].setColor(ICON_LIGHT, true)
    end)
    btn.MouseLeave:Connect(function()
        if page.Visible then return end
        tween(btn, { TextColor3 = Theme.SubText })
        tabIcons[name].setColor(ICON_GREY, true)
    end)
    return page
end

-- Widgets
local function addSection(page, text, iconName)
    iconName = iconName or SECTION_ICONS[text]
    local label = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = string.upper(text),
        Parent = page,
    }, iconName and { new("UIPadding", { PaddingLeft = UDim.new(0, 20) }) } or nil)
    if iconName then
        -- offset by -padding (20) because UIPadding also shifts child objects
        makeIcon(iconName, label, UDim2.fromOffset(-20, 3), 14, ICON_GREY)
    end
end

local function addToggle(page, text, key)
    local row = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Element,
        AutoButtonColor = false,
        Text = "",
        Parent = page,
    }, { corner(8) })

    new("TextLabel", {
        Size = UDim2.new(1, -70, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })

    local track = new("Frame", {
        Size = UDim2.fromOffset(38, 20),
        Position = UDim2.new(1, -50, 0.5, -10),
        BackgroundColor3 = Theme.Off,
        BorderSizePixel = 0,
        Parent = row,
    }, { corner(10) })
    local knob = new("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Parent = track,
    }, { corner(7) })

    local function refresh()
        local on = Settings[key]
        tween(track, { BackgroundColor3 = on and Theme.Accent or Theme.Off })
        tween(knob, { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) })
    end

    row.MouseButton1Click:Connect(function()
        Settings[key] = not Settings[key]
        refresh()
        notify(text .. (Settings[key] and ": ON" or ": OFF"),
            Settings[key] and Theme.Accent or Theme.SubText)
    end)
    local rowStroke = stroke(Theme.Stroke, 1)
    rowStroke.Transparency = 0.6
    rowStroke.Parent = row
    row.MouseEnter:Connect(function()
        tween(row, { BackgroundColor3 = Theme.ElementHover })
        tween(rowStroke, { Color = Theme.Accent, Transparency = 0.2 })
    end)
    row.MouseLeave:Connect(function()
        tween(row, { BackgroundColor3 = Theme.Element })
        tween(rowStroke, { Color = Theme.Stroke, Transparency = 0.6 })
    end)
    row.MouseButton1Down:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(18, 14) }, 0.08)
    end)
    row.MouseButton1Up:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(14, 14) }, 0.12, Enum.EasingStyle.Back)
    end)

    table.insert(refreshers, refresh)
    refresh()
end

local function addSlider(page, text, key, min, max, step, suffix)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(8) })

    new("TextLabel", {
        Size = UDim2.new(1, -90, 0, 24),
        Position = UDim2.fromOffset(12, 4),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })

    local valueLabel = new("TextLabel", {
        Size = UDim2.fromOffset(80, 24),
        Position = UDim2.new(1, -92, 0, 4),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = row,
    })

    local bar = new("TextButton", {
        Size = UDim2.new(1, -24, 0, 6),
        Position = UDim2.new(0, 12, 1, -16),
        BackgroundColor3 = Theme.Off,
        AutoButtonColor = false,
        Text = "",
        Parent = row,
    }, { corner(3) })
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Parent = bar,
    }, { corner(3) })

    local knob = new("Frame", {
        Size = UDim2.fromOffset(12, 12),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = bar,
    }, { corner(6) })
    bar.MouseEnter:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(16, 16) }, 0.15, Enum.EasingStyle.Back)
    end)
    bar.MouseLeave:Connect(function()
        tween(knob, { Size = UDim2.fromOffset(12, 12) }, 0.15)
    end)

    local function refresh()
        local v = Settings[key]
        local frac = math.clamp((v - min) / (max - min), 0, 1)
        knob.Position = UDim2.fromScale(frac, 0.5)
        fill.Size = UDim2.fromScale(frac, 1)
        fill.BackgroundColor3 = Theme.Accent
        local fmt = step < 1 and "%.2f" or "%d"
        valueLabel.Text = string.format(fmt, v) .. (suffix or "")
    end

    local dragging = false
    local function setFromX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local v = min + (max - min) * rel
        v = math.floor(v / step + 0.5) * step
        Settings[key] = math.clamp(v, min, max)
        refresh()
        for _, f in ipairs(valueListeners[key] or {}) do f() end
    end

    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(input.Position.X)
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    table.insert(refreshers, refresh)
    refresh()
end

-- Info row: label on the left, live value on the right
local function addInfo(page, title, getValue)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(8) })

    new("TextLabel", {
        Size = UDim2.new(0.5, -12, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = title,
        Parent = row,
    })
    local value = new("TextLabel", {
        Size = UDim2.new(0.5, -12, 1, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
        Parent = row,
    })
    local function refresh() value.Text = tostring(getValue()) end
    table.insert(refreshers, refresh)
    refresh()
end

-- Credit card: "Made by: <name>" with the name in the accent color
local function addCredit(page, name)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(10) })
    local stripe = stroke(Theme.Stroke, 1)
    stripe.Transparency = 0.4
    stripe.Parent = row

    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 15,
        TextColor3 = Theme.Text,
        RichText = true,
        Text = "",
        Parent = row,
    })
    local function refresh()
        label.Text = string.format(
            'Made by: <font color="#%s"><b>%s</b></font>', Theme.Accent:ToHex(), name)
        stripe.Color = Theme.Accent
    end
    table.insert(refreshers, refresh)
    refresh()
end

-- Read-only box that shows a link (can be selected and copied manually)
local function addLinkBox(page, link)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(8) })
    new("TextBox", {
        Size = UDim2.new(1, -24, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        ClearTextOnFocus = false,
        TextEditable = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = Theme.SubText,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = link,
        Parent = row,
    })
end

-- Number input: type an exact value (clamped to min..max)
local function addInput(page, text, key, min, max, suffix)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(8) })

    new("TextLabel", {
        Size = UDim2.new(1, -130, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })

    local boxStroke = stroke(Theme.Stroke, 1)
    local box = new("TextBox", {
        Size = UDim2.fromOffset(104, 26),
        Position = UDim2.new(1, -116, 0.5, -13),
        BackgroundColor3 = Theme.Bg,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = Theme.Text,
        Text = "",
        Parent = row,
    }, { corner(6), boxStroke })

    local function refresh()
        if not box:IsFocused() then
            box.Text = tostring(math.floor(Settings[key] + 0.5)) .. (suffix or "")
        end
    end

    box.Focused:Connect(function()
        box.Text = tostring(math.floor(Settings[key] + 0.5))
        tween(boxStroke, { Color = Theme.Accent })
    end)
    box.FocusLost:Connect(function()
        local n = tonumber(string.match(box.Text, "%d+%.?%d*"))
        if n then Settings[key] = math.clamp(n, min, max) end
        tween(boxStroke, { Color = Theme.Stroke })
        refreshUI()
    end)

    table.insert(refreshers, refresh)
    valueListeners[key] = valueListeners[key] or {}
    table.insert(valueListeners[key], refresh)
    refresh()
end

local function addSwatches(page, text, getCurrent, onPick)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 62),
        BackgroundColor3 = Theme.Element,
        Parent = page,
    }, { corner(8) })

    new("TextLabel", {
        Size = UDim2.new(1, -24, 0, 24),
        Position = UDim2.fromOffset(12, 4),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })

    local holder = new("Frame", {
        Size = UDim2.new(1, -24, 0, 24),
        Position = UDim2.fromOffset(12, 32),
        BackgroundTransparency = 1,
        Parent = row,
    }, {
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            Padding = UDim.new(0, 8),
        }),
    })

    local swatches = {}
    for _, color in ipairs(Palette) do
        local s = new("TextButton", {
            Size = UDim2.fromOffset(24, 24),
            BackgroundColor3 = color,
            AutoButtonColor = false,
            Text = "",
            Parent = holder,
        }, { corner(12) })
        local st = new("UIStroke", {
            Color = Color3.new(1, 1, 1),
            Thickness = 2,
            Transparency = 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = s,
        })
        s.MouseButton1Click:Connect(function()
            onPick(color)
            refreshUI()
        end)
        table.insert(swatches, { color = color, stroke = st })
    end

    table.insert(refreshers, function()
        local current = getCurrent()
        for _, s in ipairs(swatches) do
            s.stroke.Transparency = (s.color == current) and 0 or 1
        end
    end)
end

local function addButton(page, text, color, onClick)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = color,
        AutoButtonColor = false,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = Color3.new(1, 1, 1),
        Text = text,
        Parent = page,
    }, { corner(8) })
    b.MouseEnter:Connect(function()
        tween(b, { BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.18) })
    end)
    b.MouseLeave:Connect(function()
        tween(b, { BackgroundColor3 = color })
    end)
    b.MouseButton1Down:Connect(function()
        tween(b, { BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.25) }, 0.08)
    end)
    b.MouseButton1Up:Connect(function()
        tween(b, { BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.18) }, 0.12)
    end)
    b.MouseButton1Click:Connect(onClick)
    return b
end

-- =========================================================
-- Pages
-- =========================================================
local visuals = createTab("Visuals", 1, 6)
local colors = createTab("Colors", 2, 6)
local antiafk = createTab("Anti-AFK", 3, 6)
local misc = createTab("Misc", 4, 6)
local settingsPage = createTab("Settings", 5, 6)
local about = createTab("About", 6, 6)

-- About
addSection(about, "About")
addInfo(about, "Name", function() return "Helix Menu" end)
addInfo(about, "Version", function() return "3.0" end)
addInfo(about, "Menu key", function() return Settings.MenuKey.Name end)

addSection(about, "Credits")
addCredit(about, "Mefedromierz")

addSection(about, "Links")
addLinkBox(about, DISCORD_LINK)
local discordBtn
discordBtn = addButton(about, "Copy Discord link", Color3.fromRGB(88, 101, 242), function()
    if copyToClipboard(DISCORD_LINK) then
        discordBtn.Text = "Copied!"
        notify("Discord link copied", Theme.Accent)
        task.delay(1.5, function()
            if discordBtn.Parent then discordBtn.Text = "Copy Discord link" end
        end)
    else
        notify("Clipboard not supported - copy the link above", Theme.Danger)
    end
end)

-- Anti-AFK
addSection(antiafk, "Anti-AFK")
addToggle(antiafk, "Enable Anti-AFK", "AntiAFK")

addSection(antiafk, "Follow nearest player")
addToggle(antiafk, "Go to nearest player in range", "FollowNearest")
addSlider(antiafk, "Search radius", "FollowRadius", 10, 300, 5, " studs")
addSlider(antiafk, "Stop distance", "FollowStopDistance", 2, 20, 1, " studs")

addSection(antiafk, "Walk in circle")
addToggle(antiafk, "Walk in circle (when nobody is near)", "WalkCircle")
addSlider(antiafk, "Circle radius", "CircleRadius", 2, 30, 1, " studs")

addSection(antiafk, "Auto jump")
addToggle(antiafk, "Auto jump", "AutoJump")
addSlider(antiafk, "Jump interval", "JumpInterval", 1, 30, 1, " s")

-- Misc

addSection(misc, "Click teleport")
addToggle(misc, "Click teleport", "ClickTP")

local waitingForTP = false
local tpBtn
tpBtn = addButton(misc, "", Theme.Element, function()
    waitingForTP = true
    tpBtn.Text = "Press a key or mouse button..."
end)
local function refreshTPText()
    if not waitingForTP then
        tpBtn.Text = "Teleport bind: " .. Settings.TPBind.Name .. "  (click to change)"
    end
end
refreshTPText()

addSection(misc, "Noclip")
addToggle(misc, "Noclip (walk through walls)", "Noclip")
addToggle(misc, "Hover (Space = up, Ctrl = down)", "NoclipHover")
addSlider(misc, "Vertical speed", "NoclipSpeed", 10, 150, 5, " studs/s")

-- Visuals
addSection(visuals, "Players")
addToggle(visuals, "Highlight players", "Highlight")
addToggle(visuals, "Show through walls", "ThroughWalls")
addToggle(visuals, "Team colors", "TeamColors")
addToggle(visuals, "Hide teammates (team check)", "TeamCheck")

addSection(visuals, "Info")
addToggle(visuals, "Show nicknames", "Names")
addToggle(visuals, "Use display name (off = username)", "UseDisplayName")
addToggle(visuals, "Show distance", "Distance")
addToggle(visuals, "Show health (text)", "Health")
addToggle(visuals, "Show health bar", "HealthBar")

addSection(visuals, "ESP radius")
addToggle(visuals, "Unlimited distance", "UnlimitedDistance")
addInput(visuals, "Radius (type exact value)", "MaxDistance", 10, 100000, " studs")
addSlider(visuals, "Radius (slider)", "MaxDistance", 10, 5000, 10, " studs")
addToggle(visuals, "Fade out near radius edge", "DistanceFade")

addSection(visuals, "Tuning")
addSlider(visuals, "Fill transparency", "FillTransparency", 0, 1, 0.05)
addSlider(visuals, "Outline transparency", "OutlineTransparency", 0, 1, 0.05)
addSlider(visuals, "Text size", "TextSize", 10, 24, 1, " px")

-- Colors
addSection(colors, "Highlight")
addSwatches(colors, "Fill color (when team colors is off)",
    function() return Settings.FillColor end,
    function(c) Settings.FillColor = c end)
addSwatches(colors, "Outline color",
    function() return Settings.OutlineColor end,
    function(c) Settings.OutlineColor = c end)

-- Settings
addSection(settingsPage, "Menu")
addSwatches(settingsPage, "Accent color",
    function() return Theme.Accent end,
    function(c) Theme.Accent = c end)

local waitingForKey = false
local keyBtn
keyBtn = addButton(settingsPage, "", Theme.Element, function()
    waitingForKey = true
    keyBtn.Text = "Press any key..."
end)
local function refreshKeyText()
    if not waitingForKey then
        keyBtn.Text = "Menu key: " .. Settings.MenuKey.Name .. "  (click to change)"
    end
end
refreshKeyText()

addSection(settingsPage, "Actions")
addButton(settingsPage, "Disable all options", Theme.Off, function()
    Settings.Highlight = false
    Settings.Names = false
    Settings.Distance = false
    Settings.Health = false
    Settings.HealthBar = false
    Settings.TeamCheck = false
    Settings.AntiAFK = false
    Settings.ClickTP = false
    Settings.Noclip = false
    refreshUI()
end)

-- Quit: disables everything, removes all ESP objects, closes the menu
local function quit()
    Settings.Highlight = false
    Settings.Names = false
    Settings.Distance = false
    Settings.Health = false
    Settings.HealthBar = false
    Settings.AntiAFK = false
    Settings.Noclip = false
    restoreNoclip()

    pcall(function() RunService:UnbindFromRenderStep("ESPAntiAFK") end)
    stopWalking()

    for _, c in ipairs(connections) do c:Disconnect() end
    table.clear(connections)
    table.clear(refreshers)

    for player in pairs(tracked) do removeESP(player) end

    -- close animation, then remove the GUI
    tween(mainScale, { Scale = 0 }, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In)
    task.delay(0.3, function() gui:Destroy() end)
end

addButton(settingsPage, "Quit (disable all & close)", Theme.Danger, quit)
closeBtn.MouseButton1Click:Connect(quit)

-- Resizable window: drag any corner or edge (width and height)
local MIN_W, MIN_H, MAX_W, MAX_H = 320, 240, 900, 700
local COMPACT_W = 500 -- below this width the tabs show only their icons
local menuW, menuH = startW, startH
local resizeHandles = {}
local minimized = false

-- Tabs switch to icon-only when the window is narrow
local lastCompact
local function updateTabLayout()
    local compact = menuW < COMPACT_W
    if compact == lastCompact then return end
    lastCompact = compact
    for name, btn in pairs(tabButtons) do
        local holder = tabIcons[name].holder
        if compact then
            btn.Text = ""
            tabPads[name].PaddingLeft = UDim.new(0, 0)
            holder.AnchorPoint = Vector2.new(0.5, 0.5)
            holder.Position = UDim2.fromScale(0.5, 0.5)
        else
            btn.Text = name
            tabPads[name].PaddingLeft = UDim.new(0, 24)
            holder.AnchorPoint = Vector2.new(0, 0)
            holder.Position = UDim2.fromOffset(6 - 24, 6)
        end
    end
end

-- Minimize
minimizeBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    for _, h in ipairs(resizeHandles) do h.Visible = not minimized end
    tween(main, {
        Size = UDim2.fromOffset(menuW, minimized and TITLE_H or menuH),
    }, 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
end)

-- sx / sy: -1 = left / top side moves, 1 = right / bottom side moves, 0 = unchanged
local function makeResizeHandle(sx, sy, size, anchor, position)
    local handle = new("TextButton", {
        Name = "ResizeHandle",
        Size = size,
        AnchorPoint = anchor,
        Position = position,
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 20,
        Parent = main,
    })

    -- corner marker: fully transparent, only lights up while hovered or dragged
    local mark
    if sx ~= 0 and sy ~= 0 then
        local ax = sx == 1 and 1 or 0
        local ay = sy == 1 and 1 or 0
        mark = new("Frame", {
            Size = UDim2.fromOffset(6, 6),
            AnchorPoint = Vector2.new(ax, ay),
            Position = UDim2.new(ax, ax == 0 and 7 or -7, ay, ay == 0 and 0 or -7),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 21,
            Parent = handle,
        }, { corner(2) })
    end
    local function showMark(visible)
        if mark then tween(mark, { BackgroundTransparency = visible and 0.3 or 1 }) end
    end

    local dragging = false
    local startMouse, startW, startH, startPos

    handle.MouseEnter:Connect(function() if not dragging then showMark(true) end end)
    handle.MouseLeave:Connect(function() if not dragging then showMark(false) end end)

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startMouse = input.Position
            startW, startH, startPos = menuW, menuH, main.Position
            showMark(true)
        end
    end)

    connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startMouse
            local w = sx == 0 and startW or math.clamp(startW + d.X * sx, MIN_W, MAX_W)
            local h = sy == 0 and startH or math.clamp(startH + d.Y * sy, MIN_H, MAX_H)
            menuW, menuH = w, h
            main.Size = UDim2.fromOffset(w, h)
            -- left/top sides also move the window so the opposite edge stays put
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + (sx == -1 and (startW - w) or 0),
                startPos.Y.Scale, startPos.Y.Offset + (sy == -1 and (startH - h) or 0)
            )
            updateTabLayout()
        end
    end)

    connect(UserInputService.InputEnded, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            showMark(false)
        end
    end)

    table.insert(resizeHandles, handle)
end

-- corners (top ones are only 6px tall so they never cover the close / minimize buttons)
makeResizeHandle(-1, -1, UDim2.fromOffset(20, 6), Vector2.new(0, 0), UDim2.fromScale(0, 0))
makeResizeHandle(1, -1, UDim2.fromOffset(20, 6), Vector2.new(1, 0), UDim2.fromScale(1, 0))
makeResizeHandle(-1, 1, UDim2.fromOffset(20, 20), Vector2.new(0, 1), UDim2.fromScale(0, 1))
makeResizeHandle(1, 1, UDim2.fromOffset(20, 20), Vector2.new(1, 1), UDim2.fromScale(1, 1))
-- edges (width / height only)
makeResizeHandle(-1, 0, UDim2.new(0, 6, 1, -26), Vector2.new(0, 0), UDim2.fromOffset(0, 6))
makeResizeHandle(1, 0, UDim2.new(0, 6, 1, -26), Vector2.new(1, 0), UDim2.new(1, 0, 0, 6))
makeResizeHandle(0, -1, UDim2.new(1, -40, 0, 5), Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0))
makeResizeHandle(0, 1, UDim2.new(1, -40, 0, 6), Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1))

updateTabLayout()

-- Make the panels slightly see-through so the animated background shows behind them
for _, d in ipairs(main:GetDescendants()) do
    if d:IsA("GuiObject") and d.BackgroundColor3 == Theme.Element and d.BackgroundTransparency == 0 then
        d.BackgroundTransparency = 0.25
    end
end

selectTab("Visuals")
refreshUI()

-- Opening animation
tween(mainScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- =========================================================
-- Dragging + keybinds
-- =========================================================
do
    local dragging, dragStart, startPos
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y
            )
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

connect(UserInputService.InputBegan, function(input, processed)
    if waitingForTP then
        local t = input.UserInputType
        if t == Enum.UserInputType.Keyboard then
            if input.KeyCode ~= Enum.KeyCode.Escape then
                Settings.TPBind = input.KeyCode
            end
            waitingForTP = false
            refreshTPText()
        elseif t == Enum.UserInputType.MouseButton1
            or t == Enum.UserInputType.MouseButton2
            or t == Enum.UserInputType.MouseButton3 then
            Settings.TPBind = t
            waitingForTP = false
            refreshTPText()
        end
        return
    end
    if waitingForKey then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            if input.KeyCode ~= Enum.KeyCode.Escape then
                Settings.MenuKey = input.KeyCode
            end
            waitingForKey = false
            refreshKeyText()
            refreshUI()
        end
        return
    end
    if processed then return end
    if Settings.ClickTP
        and (input.UserInputType == Settings.TPBind or input.KeyCode == Settings.TPBind) then
        teleportToMouse()
        return
    end
    if input.KeyCode == Settings.MenuKey then
        setMenuVisible(not menuOpen)
    end
end)
