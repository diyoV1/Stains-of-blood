--!strict
-- ZombieHealthBars (client, owner 2026-12-07: "a bar on the head of the zombie that shows remaining health").
-- Every zombie in Workspace.Zombies gets a small bar above its head: green -> yellow -> red as it drops, with a pale
-- "recent damage" trail that catches up, and the special zombie's name above it (Grave Robber, Spitter...). It reads the
-- server's Health / MaxHealth model attributes (NPCService), so it never decides anything. Hidden past MAX_DISTANCE,
-- and full-health zombies far away show no bar (less clutter). Dead zombies lose the bar at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ZombieVariantConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ZombieVariantConfig"))

local ZombieHealthBars = {}

local MAX_DISTANCE = 90 -- studs
local FULL_HIDE_DISTANCE = 35 -- an unhurt zombie farther than this shows no bar
local TRAIL_SPEED = 0.6 -- share of the bar per second the trail catches up

type Bar = { gui: BillboardGui, fill: Frame, trail: Frame, shown: number, model: Model }

local bars: { [Model]: Bar } = {}
local started = false

local function colorFor(f: number): Color3
	if f > 0.5 then
		return Color3.fromRGB(255, 220, 60):Lerp(Color3.fromRGB(90, 220, 80), (f - 0.5) * 2)
	end
	return Color3.fromRGB(220, 40, 30):Lerp(Color3.fromRGB(255, 220, 60), f * 2)
end

local function fraction(model: Model): number
	local h, m = model:GetAttribute("Health"), model:GetAttribute("MaxHealth")
	if type(h) ~= "number" or type(m) ~= "number" or m <= 0 then
		return 1
	end
	return math.clamp(h / m, 0, 1)
end

local function remove(model: Model)
	local b = bars[model]
	if b then
		b.gui:Destroy()
		bars[model] = nil
	end
end

local function add(model: Model)
	if bars[model] or model:GetAttribute("Dead") == true then
		return
	end
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SoB_HealthBar"
	gui.Adornee = head
	gui.Size = UDim2.fromScale(3.2, 0.55) -- studs: shrinks with distance like the world does
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = if model:GetAttribute("EliteName") then 250 else MAX_DISTANCE
	gui.ResetOnSpawn = false
	local nameL = Instance.new("TextLabel")
	nameL.BackgroundTransparency = 1
	nameL.Size = UDim2.fromScale(1, 0.55)
	nameL.Font = Enum.Font.GothamBlack
	nameL.TextScaled = true
	nameL.TextStrokeTransparency = 0.3
	nameL.Text = ""
	nameL.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0, 0.6)
	back.Size = UDim2.fromScale(1, 0.4)
	back.BackgroundColor3 = Color3.fromRGB(16, 8, 8)
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Thickness = 1
	stroke.Parent = back
	local trail = Instance.new("Frame")
	trail.Size = UDim2.fromScale(1, 1)
	trail.BackgroundColor3 = Color3.fromRGB(255, 240, 220)
	trail.BorderSizePixel = 0
	trail.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = colorFor(1)
	fill.Parent = back
	local variant = model:GetAttribute("Variant")
	local def = if type(variant) == "string" then ZombieVariantConfig.VARIANTS[variant] else nil
	if def then
		nameL.Text = string.upper(def.displayName)
		nameL.TextColor3 = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local f = fraction(model)
	bars[model] = { gui = gui, fill = fill, trail = trail, shown = f, model = model }
end

function ZombieHealthBars.start()
	if started then
		return
	end
	started = true
	local function watch(folder: Instance)
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				task.defer(add, m)
			end
		end
		folder.ChildAdded:Connect(function(m: Instance)
			if m:IsA("Model") then
				-- the head and attributes arrive a moment after the model
				task.delay(0.1, add, m)
			end
		end)
		folder.ChildRemoved:Connect(function(m: Instance)
			if m:IsA("Model") then
				remove(m)
			end
		end)
	end
	task.spawn(function()
		watch(Workspace:WaitForChild("Zombies"))
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		local camPos = if camera then camera.CFrame.Position else Vector3.zero
		for model, b in bars do
			if model.Parent == nil or model:GetAttribute("Dead") == true then
				remove(model)
				continue
			end
			-- a variant set after the bar was made (VariantService decorates right after spawn)
			local nameL = b.gui:FindFirstChildOfClass("TextLabel")
			if nameL and nameL.Text == "" then
				local variant = model:GetAttribute("Variant")
				local def = if type(variant) == "string" then ZombieVariantConfig.VARIANTS[variant] else nil
				local elite = model:GetAttribute("EliteName") -- D-128 story hunt
				if type(elite) == "string" then
					nameL.Text = elite
					nameL.TextColor3 = Color3.fromRGB(255, 170, 40)
					b.gui.Size = UDim2.fromScale(5, 0.8)
				elseif def then
					nameL.Text = string.upper(def.displayName)
					nameL.TextColor3 = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
				end
			end
			local f = fraction(model)
			b.fill.Size = UDim2.fromScale(f, 1)
			b.fill.BackgroundColor3 = colorFor(f)
			if b.shown > f then
				b.shown = math.max(f, b.shown - TRAIL_SPEED * dt)
			else
				b.shown = f
			end
			b.trail.Size = UDim2.fromScale(b.shown, 1)
			local adornee = b.gui.Adornee
			local far = adornee ~= nil
				and adornee:IsA("BasePart")
				and (adornee.Position - camPos).Magnitude > FULL_HIDE_DISTANCE
			b.gui.Enabled = not (far and f >= 0.999 and nameL ~= nil and nameL.Text == "")
		end
	end)
end

return ZombieHealthBars
