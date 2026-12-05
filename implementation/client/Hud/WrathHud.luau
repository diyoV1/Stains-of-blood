--!strict
-- WrathHud (client, gap step 17, 2026-12-05): the Wrath meter (Player attribute "Wrath" 0..100) as a thin bar at the
-- bottom middle of the screen, glowing and pulsing when full, draining while the Grave Howler is out ("WrathEnd").
-- The specialist key (SETTINGS > KEY BINDS, default Y; gamepad D-pad up) asks the server to unleash it
-- (SpecialistRemotes.Use, no arguments). Presentation + intent only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Specialist = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpecialistConfig"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local C = Specialist.config
local L = Specialist.logic

local WrathHud = {}
local started = false

local PURPLE = Color3.fromRGB(170, 50, 255)

function WrathHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 60)
		local r = folder and folder:WaitForChild(C.USE_REMOTE, 30)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Wrath"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Parent = player:WaitForChild("PlayerGui")
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 0.975)
	back.Size = UDim2.fromScale(0.16, 0.012)
	back.BackgroundColor3 = Color3.fromRGB(20, 12, 24)
	back.BackgroundTransparency = 0.2
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = PURPLE
	fill.BorderSizePixel = 0
	fill.Parent = back
	corner:Clone().Parent = fill
	local stroke = Instance.new("UIStroke")
	stroke.Color = PURPLE
	stroke.Thickness = 0
	stroke.Parent = back
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0, -2)
	label.Size = UDim2.fromScale(1, 1.6)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(225, 200, 240)
	label.TextStrokeTransparency = 0.4
	label.Parent = back

	RunService.RenderStepped:Connect(function()
		local menu = player:GetAttribute("MenuOpen") == true
		back.Visible = not menu
		local e = player:GetAttribute(C.WIELD_END_ATTRIBUTE)
		local left = if type(e) == "number" then e - Workspace:GetServerTimeNow() else 0
		local p = player:GetAttribute(C.ATTRIBUTE)
		local value = if left > 0 then L.draining(left) elseif type(p) == "number" then p else 0
		fill.Size = UDim2.fromScale(value / C.MAX, 1)
		local full = left <= 0 and L.ready(value)
		stroke.Thickness = if full then 2 + math.sin(os.clock() * 6) else 0
		label.Text = if left > 0
			then string.format("%s  %ds", string.upper(C.NAME), math.ceil(left))
			elseif full then string.format("%s READY  [%s]", string.upper(C.NAME), KeyBind.label(C.KEY_ACTION))
			else string.upper(C.NAME)
	end)

	KeyBind.bind(
		"SoB_Wrath",
		C.KEY_ACTION,
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin and remote then
				remote:FireServer()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ (Enum.KeyCode :: any)[C.GAMEPAD_KEY] }
	)
end

return WrathHud
