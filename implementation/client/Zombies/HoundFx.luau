--!strict
-- HoundFx (client, gap step 7, 2026-12-05): presentation for Hound Night (HoundService).
--   * Legs: every hound (zombie model with attribute Hound) swings its four Motor6D legs (Leg1..Leg4 in Hitbox_Torso)
--     in a trot whose speed follows how fast it moves. Local Motor6D.Transform: not replicated, costs nothing on the server.
--   * Night: while GameState.SpecialRound == "hounds", a "HOUND NIGHT" title fades in, the fog closes in and turns red
--     (Atmosphere if the map has one, else Lighting fog); everything goes back when the night ends.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Hound = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HoundConfig"))

local HoundFx = {}

local STRIDE = 0.55 -- rad of leg swing at full trot
local CADENCE = 1.9 -- swings per stud travelled (scaled by speed)
local NIGHT_FOG = Color3.fromRGB(90, 14, 10)

local started = false

function HoundFx.start()
	if started then
		return
	end
	started = true

	------------------------------------------------------------------ legs
	local phase: { [Model]: number } = {}
	RunService.RenderStepped:Connect(function(dt: number)
		local folder = Workspace:FindFirstChild("Zombies")
		if folder == nil then
			return
		end
		for _, model in folder:GetChildren() do
			if not model:IsA("Model") or model:GetAttribute("Hound") ~= true then
				continue
			end
			local body = model:FindFirstChild("HoundBody")
			local torso = body and body:FindFirstChild("Hitbox_Torso")
			local root = model:FindFirstChild("HumanoidRootPart")
			if torso == nil or root == nil or not root:IsA("BasePart") then
				continue
			end
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local p = (phase[model] or 0) + speed * dt * CADENCE * 0.5
			phase[model] = p
			local amount = math.clamp(speed / 10, 0, 1) * STRIDE
			for i = 1, 4 do
				local m = torso:FindFirstChild("Leg" .. i)
				if m and m:IsA("Motor6D") then
					-- trot: diagonal pairs move together (1 + 4, 2 + 3)
					local offset = if i == 1 or i == 4 then 0 else math.pi
					m.Transform = CFrame.Angles(math.sin(p + offset) * amount, 0, 0)
				end
			end
		end
		for model in phase do
			if model.Parent == nil then
				phase[model] = nil
			end
		end
	end)

	------------------------------------------------------------------ night look
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_HoundNight"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.3)
	title.Size = UDim2.fromScale(0.6, 0.1)
	title.BackgroundTransparency = 1
	title.FontFace = Font.fromEnum(Enum.Font.Creepster)
	title.Text = Hound.config.BANNER
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 80, 30)
	title.TextStrokeColor3 = Color3.fromRGB(30, 0, 0)
	title.TextStrokeTransparency = 0.2
	title.TextTransparency = 1
	title.Parent = gui

	local saved: { [string]: any }? = nil
	local function setNight(on: boolean)
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		local info = TweenInfo.new(3, Enum.EasingStyle.Sine)
		if on and saved == nil then
			saved = {
				fogColor = Lighting.FogColor,
				fogEnd = Lighting.FogEnd,
				atmoColor = atmosphere and atmosphere.Color,
				atmoDensity = atmosphere and atmosphere.Density,
			}
			if atmosphere then
				TweenService:Create(atmosphere, info, {
					Color = NIGHT_FOG,
					Density = math.min(0.75, atmosphere.Density + 0.25),
				}):Play()
			else
				TweenService:Create(Lighting, info, {
					FogColor = NIGHT_FOG,
					FogEnd = math.min(Lighting.FogEnd, 180),
				}):Play()
			end
			title.TextTransparency = 0
			title.TextStrokeTransparency = 0.2
			task.delay(3.5, function()
				TweenService:Create(title, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end)
		elseif not on and saved then
			local s = saved :: { [string]: any }
			saved = nil
			if atmosphere and s.atmoColor then
				TweenService:Create(atmosphere, info, { Color = s.atmoColor, Density = s.atmoDensity }):Play()
			end
			TweenService:Create(Lighting, info, { FogColor = s.fogColor, FogEnd = s.fogEnd }):Play()
		end
	end

	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("GameState", 60)
		if state == nil then
			return
		end
		local function refresh()
			setNight(state:GetAttribute("SpecialRound") == "hounds")
		end
		state:GetAttributeChangedSignal("SpecialRound"):Connect(refresh)
		refresh()
	end)
end

return HoundFx
