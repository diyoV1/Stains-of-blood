--!strict
-- MineController (client, D-091): plants a Grave Charge. Keyboard: SETTINGS > KEY BINDS "Plant Grave Charge" (default
-- 5). Gamepad: HOLD D-pad down (a tap stays the flashlight). Touch: "Mine" button. A MINES card beside the LIGHT card
-- shows how many you carry (only after buying). The server places, arms and fires the mine (MineService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local MineConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MineConfig"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local MineController = {}
MineController.HOLD = 0.35 -- s of D-pad down that counts as a hold (FlashlightController uses the same)
local started = false

function MineController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(MineConfig.REMOTES, 60)
		local r = folder and folder:WaitForChild(MineConfig.PLANT_REMOTE, 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)
	local function count(): number?
		local v = player:GetAttribute(MineConfig.ATTRIBUTE)
		return if type(v) == "number" then v else nil
	end
	local function plant()
		local c = count()
		if remote and c and c > 0 and player:GetAttribute("MenuOpen") ~= true then
			remote:FireServer()
		end
	end
	KeyBind.bind(
		"SoB_Mine",
		"mine",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or count() == nil then
				return Enum.ContextActionResult.Pass
			end
			plant()
			return Enum.ContextActionResult.Sink
		end,
		false,
		{}
	)
	-- gamepad: hold D-pad down
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode ~= Enum.KeyCode.DPadDown or count() == nil then
			return
		end
		task.delay(MineController.HOLD, function()
			if UserInputService:IsGamepadButtonDown(input.UserInputType, Enum.KeyCode.DPadDown) then
				plant()
			end
		end)
	end)

	-- MINES card left of the LIGHT card (not on touch-only devices: they have the Mine button)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_MineCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local card = Instance.new("TextLabel")
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.fromScale(0.78, 0.765)
	card.Size = UDim2.fromScale(0.1, 0.1)
	card.BackgroundColor3 = Color3.fromRGB(18, 10, 10)
	card.BackgroundTransparency = 0.35
	card.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	card.TextScaled = true
	card.TextColor3 = Color3.fromRGB(220, 205, 190)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(120, 30, 26)
	stroke.Parent = card
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.1, 0)
	pad.PaddingRight = UDim.new(0.1, 0)
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = card
	card.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	task.spawn(function()
		while gui.Parent do
			local c = count()
			gui.Enabled = c ~= nil and player:GetAttribute("MenuOpen") ~= true
			if c then
				card.Text = string.format("%s\nMINES %d", (KeyBind.key("mine").Name:gsub("^Five$", "5")), c)
				card.TextTransparency = if c > 0 then 0 else 0.5
			end
			task.wait(0.25)
		end
	end)
end

return MineController
