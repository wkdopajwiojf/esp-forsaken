--// CLEAN OLD
if _G.DXD_ALL_ESP and _G.DXD_ALL_ESP.Destroy then
    _G.DXD_ALL_ESP:Destroy()
end

_G.DXD_ALL_ESP = {}
local Manager = _G.DXD_ALL_ESP

Manager.PlayerESP = {}
Manager.GenESP = {}
Manager.Connections = {}
Manager.Running = true

--========================
-- DESTROY
--========================
function Manager:Destroy()
    self.Running = false

    for _, tbl in pairs({self.PlayerESP, self.GenESP}) do
        for _, obj in pairs(tbl) do
            pcall(function()
                for _, v in pairs(obj) do
                    if typeof(v) == "userdata" and v.Remove then
                        v:Remove()
                    end
                end
            end)
        end
    end

    for _, c in pairs(self.Connections) do
        pcall(function() c:Disconnect() end)
    end

    table.clear(self.PlayerESP)
    table.clear(self.GenESP)
    table.clear(self.Connections)
end

--========================
-- SERVICES
--========================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

--========================
-- CREATE PLAYER ESP
--========================
local function createPlayer(model)
    if Manager.PlayerESP[model] then return end

    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Filled = false

    local text = Drawing.new("Text")
    text.Size = 13
    text.Center = true
    text.Outline = true

    local dist = Drawing.new("Text")
    dist.Size = 13
    dist.Center = true
    dist.Outline = true

    local hpBar = Drawing.new("Square")
    hpBar.Filled = true
    hpBar.Thickness = 0

    local hpOutline = Drawing.new("Square")
    hpOutline.Filled = false
    hpOutline.Thickness = 1

    Manager.PlayerESP[model] = {
        Box = box,
        Text = text,
        Distance = dist,
        HealthBar = hpBar,
        HealthOutline = hpOutline
    }
end

--========================
-- CREATE GENERATOR ESP
--========================
local function createGen(gen)
    if Manager.GenESP[gen] then return end
    if not gen:FindFirstChild("Main") then return end

    local part = gen.Main

    local box = Drawing.new("Square")
    box.Thickness = 2
    box.Color = Color3.fromRGB(0,255,0)
    box.Filled = false

    local text = Drawing.new("Text")
    text.Size = 13
    text.Center = true
    text.Outline = true
    text.Text = "Generator"
    text.Color = Color3.fromRGB(0,255,0)

    Manager.GenESP[gen] = {
        Part = part,
        Box = box,
        Text = text
    }
end

--========================
-- INIT
--========================
local PlayerFolder = workspace:WaitForChild("Players")
local Killers = PlayerFolder:WaitForChild("Killers")
local Survivors = PlayerFolder:WaitForChild("Survivors")
local Spectating = PlayerFolder:WaitForChild("Spectating")

local map = workspace:WaitForChild("Map"):WaitForChild("Ingame"):WaitForChild("Map")

-- โหลด player ที่มีอยู่
for _, folder in pairs({Killers, Survivors, Spectating}) do
    for _, v in pairs(folder:GetChildren()) do
        if v:IsA("Model") then
            createPlayer(v)
        end
    end
end

-- โหลด generator
for _, v in pairs(map:GetChildren()) do
    createGen(v)
end

--========================
-- HOOK PLAYER
--========================
local function hookPlayerFolder(folder)

    table.insert(Manager.Connections,
        folder.ChildAdded:Connect(function(v)
            task.defer(function()
                if v:IsA("Model") then
                    createPlayer(v)
                end
            end)
        end)
    )

    table.insert(Manager.Connections,
        folder.ChildRemoved:Connect(function(v)
            task.defer(function()
                local esp = Manager.PlayerESP[v]
                if esp then
                    pcall(function()
                        if esp.Box then esp.Box:Remove() end
                        if esp.Text then esp.Text:Remove() end
                        if esp.Distance then esp.Distance:Remove() end
                        if esp.HealthBar then esp.HealthBar:Remove() end
                        if esp.HealthOutline then esp.HealthOutline:Remove() end
                    end)
                    Manager.PlayerESP[v] = nil
                end
            end)
        end)
    )

end

hookPlayerFolder(Killers)
hookPlayerFolder(Survivors)
hookPlayerFolder(Spectating)

--========================
-- HOOK GENERATOR
--========================
table.insert(Manager.Connections,
    map.ChildAdded:Connect(function(gen)
        task.defer(function()
            createGen(gen)
        end)
    end)
)

table.insert(Manager.Connections,
    map.ChildRemoved:Connect(function(gen)
        local esp = Manager.GenESP[gen]
        if esp then
            pcall(function()
                if esp.Box then esp.Box:Remove() end
                if esp.Text then esp.Text:Remove() end
            end)
            Manager.GenESP[gen] = nil
        end
    end)
)

--========================
-- AUTO REFRESH GENERATOR
--========================
local function getMap()
    local MapFolder = workspace:FindFirstChild("Map")
    if not MapFolder then return end

    local Ingame = MapFolder:FindFirstChild("Ingame")
    if not Ingame then return end

    return Ingame:FindFirstChild("Map")
end

local currentMap = nil

local function refreshGenerators(newMap)
    -- ลบของเก่า
    for gen, esp in pairs(Manager.GenESP) do
        pcall(function()
            if esp.Box then esp.Box:Remove() end
            if esp.Text then esp.Text:Remove() end
        end)
    end
    table.clear(Manager.GenESP)

    -- สร้างใหม่
    for _, gen in pairs(newMap:GetChildren()) do
        createGen(gen)
    end
end

--  INIT ครั้งแรก (สำคัญมาก)
task.spawn(function()
    local map = getMap()
    if map then
        currentMap = map
        refreshGenerators(map)
    end
end)

--========================
-- ตรวจ map เปลี่ยน
--========================
table.insert(Manager.Connections,
    RunService.Heartbeat:Connect(function()
        local map = getMap()
        if not map then return end

        if map ~= currentMap then
            currentMap = map
            refreshGenerators(map)
        end
    end)
)

--========================
--  SCAN GENERATOR กันหลุด
--========================
table.insert(Manager.Connections,
    RunService.Heartbeat:Connect(function()
        if not currentMap then return end

        for _, gen in pairs(currentMap:GetChildren()) do
            if not Manager.GenESP[gen] then
                createGen(gen)
            end
        end
    end)
)

--========================
-- LOOP
--========================
table.insert(Manager.Connections,
RunService.RenderStepped:Connect(function()
    if not Manager.Running then return end

    local camPos = Camera.CFrame.Position
    local myChar = LocalPlayer.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")

    local function hideESP(esp)
        if esp.Box then esp.Box.Visible = false end
        if esp.Text then esp.Text.Visible = false end
        if esp.Distance then esp.Distance.Visible = false end
        if esp.HealthBar then esp.HealthBar.Visible = false end
        if esp.HealthOutline then esp.HealthOutline.Visible = false end
    end

    -- PLAYER
    for model, esp in pairs(Manager.PlayerESP) do

        if typeof(model) ~= "Instance" or not model:IsDescendantOf(workspace) then
            hideESP(esp)
            continue
        end

        if model == myChar then
            hideESP(esp)
            continue
        end

        local hrp = model:FindFirstChild("HumanoidRootPart")
        local hum = model:FindFirstChildOfClass("Humanoid")

        if not (hrp and hum) then
            hideESP(esp)
            continue
        end

        if myHRP and (hrp.Position - myHRP.Position).Magnitude < 1 then
            hideESP(esp)
            continue
        end

        local pos, onScreen = Camera:WorldToViewportPoint(hrp.Position)

        if not onScreen then
            hideESP(esp)
            continue
        end

        local dist = (camPos - hrp.Position).Magnitude
        local scale = math.clamp(1/(dist/50),0.5,3)

        local w = 35 * scale
        local h = 50 * scale

        esp.Box.Size = Vector2.new(w,h)
        esp.Box.Position = Vector2.new(pos.X-w/2,pos.Y-h/2)
        esp.Box.Visible = true

        local plr = Players:GetPlayerFromCharacter(model)
        if plr then
            if plr.DisplayName == plr.Name then
                esp.Text.Text = plr.Name
            else
                esp.Text.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
            end
        else
            esp.Text.Text = model.Name
        end

        esp.Text.Position = Vector2.new(pos.X,pos.Y-h/2-14)
        esp.Text.Visible = true

        esp.Distance.Text = tostring(math.floor(dist))
        esp.Distance.Position = Vector2.new(pos.X,pos.Y+h/2+2)
        esp.Distance.Visible = true

        local ratio = math.clamp(hum.Health/hum.MaxHealth,0,1)
        local barHeight = h * ratio
        local x = pos.X - w/2 - 6
        local y = pos.Y - h/2

        esp.HealthOutline.Size = Vector2.new(3,h)
        esp.HealthOutline.Position = Vector2.new(x,y)
        esp.HealthOutline.Visible = true
        esp.HealthOutline.Color = Color3.new(0,0,0)

        esp.HealthBar.Size = Vector2.new(3,barHeight)
        esp.HealthBar.Position = Vector2.new(x,y+(h-barHeight))
        esp.HealthBar.Visible = true
        esp.HealthBar.Color = Color3.fromRGB(255*(1-ratio),255*ratio,0)

        local team = model.Parent and model.Parent.Name
        local color = (team == "Killers") and Color3.fromRGB(255,50,50)
            or (team == "Spectating") and Color3.fromRGB(255,255,255)
            or Color3.fromRGB(0,170,255)

        esp.Box.Color = color
        esp.Text.Color = color
        esp.Distance.Color = color
    end

    -- GENERATOR
    for gen, esp in pairs(Manager.GenESP) do
        local part = esp.Part

        if not part or not part:IsDescendantOf(workspace) then
            if esp.Box then esp.Box.Visible = false end
            if esp.Text then esp.Text.Visible = false end
            continue
        end

        local pos, onScreen = Camera:WorldToViewportPoint(part.Position)

        if not onScreen then
            esp.Box.Visible = false
            esp.Text.Visible = false
            continue
        end

        local dist = (camPos - part.Position).Magnitude
        local scale = math.clamp(1/(dist/60),0.6,2)

        local w = 30 * scale
        local h = 30 * scale

        esp.Box.Size = Vector2.new(w,h)
        esp.Box.Position = Vector2.new(pos.X-w/2,pos.Y-h/2)
        esp.Box.Visible = true

        esp.Text.Position = Vector2.new(pos.X,pos.Y-h/2-14)
        esp.Text.Text = "Generator"
        esp.Text.Visible = true
    end
end))
