--!strict
-- SkullHuntFx (client, D-097): the Watching Skulls' feedback (ReplicatedStorage.SkullHuntFx).
--   "whisper" text, position  a red flash burst where the skull broke + a quiet italic line at the bottom of the screen
--   "reward"  text            the reward line, bigger, and a red screen pulse
-- Presentation only; nothing here tells a player where the skulls are.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SkullHuntFx = {}
local started = false

local function burst(at: Vector3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(at)
	p.Parent = Workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 40, 30), Color3.fromRGB(80, 0, 0))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.6, 0)
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(4, 10)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = p
	e:Emit(30)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 30, 20)
	light.Range = 14
	light.Brightness = 4
	light.Parent = p
	TweenService:Create(light, TweenInfo.new(1), { Brightness = 0 }):Play()
	task.delay(1.5, function()
		p:Destroy()
	end)
end

function SkullHuntFx.start()
	if started then
		return
	end
	started = true
	local remote = ReplicatedStorage:WaitForChild("SkullHuntFx", 30)
	if remote == nil or not remote:IsA("RemoteEvent") then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Secret"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 0.8)
	line.Size = UDim2.fromScale(0.6, 0.032)
	line.BackgroundTransparency = 1
	line.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium, Enum.FontStyle.Italic)
	line.TextScaled = true
	line.TextColor3 = Color3.fromRGB(220, 60, 50)
	line.TextStrokeTransparency = 0.3
	line.TextTransparency = 1
	line.TextStrokeTransparency = 1
	line.Parent = gui
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(110, 0, 0)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local token = 0
	local function say(text: string, big: boolean)
		if text == "" then
			return
		end
		token += 1
		local my = token
		line.Text = text
		line.Size = UDim2.fromScale(if big then 0.75 else 0.6, if big then 0.045 else 0.032)
		line.TextTransparency, line.TextStrokeTransparency = 0, 0.3
		task.delay(if big then 6 else 4, function()
			if my == token then
				TweenService:Create(line, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
	remote.OnClientEvent:Connect(function(kind: any, text: any, at: any)
		if kind == "whisper" and type(text) == "string" then
			if typeof(at) == "Vector3" then
				burst(at)
			end
			say(text, false)
		elseif kind == "reward" and type(text) == "string" then
			say(text, true)
			flash.BackgroundTransparency = 0.4
			TweenService:Create(flash, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

return SkullHuntFx
