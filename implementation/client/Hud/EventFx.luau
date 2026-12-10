--!strict
-- EventFx (client, D-134): shows the running event (ReplicatedStorage LiveEventName / LiveEvent, LiveService): a line at
-- the top of the main menu, and falling snow outdoors during the winter event. Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("LiveConfig"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))

local EventFx = {}
local started = false

local SNOW_RATE = 140
local ROOF = 60 -- studs: anything this close above the camera counts as a roof

local function eventNow(): any
	local id = ReplicatedStorage:GetAttribute(C.EVENT_ATTRIBUTE)
	for _, e in C.EVENTS do
		if e.id == id then
			return e
		end
	end
	return if id == C.WEEKEND.id then C.WEEKEND else nil
end

local function banner()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Event"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 102
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.6, 0.02)
	l.Size = UDim2.fromScale(0.42, 0.04)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(255, 190, 110)
	l.TextStrokeTransparency = 0.4
	l.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local function refresh()
		local name = ReplicatedStorage:GetAttribute(C.EVENT_NAME_ATTRIBUTE)
		local shown = type(name) == "string" and name ~= "" and player:GetAttribute("MenuOpen") == true
		gui.Enabled = shown
		local e = eventNow()
		if shown then
			l.Text = if e and e.name == name then name .. "  -  " .. e.line else name :: string
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal(C.EVENT_NAME_ATTRIBUTE):Connect(refresh)
	player:GetAttributeChangedSignal("MenuOpen"):Connect(refresh)
	refresh()
end

local function snow()
	local part = Instance.new("Part")
	part.Name = "SoB_Snow"
	part.Size = Vector3.new(70, 1, 70)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local p = Instance.new("ParticleEmitter")
	p.Texture = "rbxasset://textures/particles/smoke_main.dds"
	p.Color = ColorSequence.new(Color3.fromRGB(235, 240, 255))
	p.LightEmission = 0.3
	p.Size = NumberSequence.new(0.12, 0.2)
	p.Transparency = NumberSequence.new(0.25)
	p.Lifetime = NumberRange.new(5, 7)
	p.Speed = NumberRange.new(5, 8)
	p.SpreadAngle = Vector2.new(12, 12)
	p.EmissionDirection = Enum.NormalId.Bottom
	p.Rate = 0
	p.Parent = part
	part.Parent = Workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 24, 0))
		if os.clock() < nextCheck then
			return
		end
		nextCheck = os.clock() + 0.4
		local e = eventNow()
		local on = e ~= nil and e.snow == true
		if on then
			local character = Players.LocalPlayer.Character
			params.FilterDescendantsInstances = if character then { character, cam } else { cam }
			on = Workspace:Raycast(cam.CFrame.Position, Vector3.new(0, ROOF, 0), params) == nil
		end
		p.Rate = if on then SNOW_RATE * FxSettings.density() else 0
	end)
end

function EventFx.start()
	if started then
		return
	end
	started = true
	banner()
	snow()
end

return EventFx
