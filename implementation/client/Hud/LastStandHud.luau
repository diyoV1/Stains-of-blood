--!strict
-- LastStandHud (client, D-024): presentation for the local player's LifeState (server written).
--   Downed: dark red screen, "YOU ARE DOWN" + bleed-out seconds, camera lowered (Humanoid.CameraOffset), and the
--           Revive prompt on our own body is hidden locally (only teammates can use it; the server checks anyway).
--   Dead:   "YOU DIED - BACK NEXT ROUND".
--   Hazard: light green (radiation) / orange (fire) wash from the server-written "Hazard" attribute (D-029).
-- Nothing here affects gameplay.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LastStandConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LastStandConfig"))

local player = Players.LocalPlayer
local LastStandHud = {}
local started = false

function LastStandHud.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "LastStandHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
	tint.BackgroundTransparency = 1
	tint.BorderSizePixel = 0
	tint.Parent = gui
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.62)
	label.Size = UDim2.fromScale(0.6, 0.06)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(235, 60, 50)
	label.TextStrokeTransparency = 0.3
	label.Text = ""
	label.Parent = gui
	-- run item 5: bleed-out bar (ember, drains to the left) + hint line, and a local grey-red colour grade while down
	local barBack = Instance.new("Frame")
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.fromScale(0.5, 0.67)
	barBack.Size = UDim2.fromScale(0.28, 0.012)
	barBack.BackgroundColor3 = Color3.fromRGB(20, 8, 8)
	barBack.BackgroundTransparency = 0.2
	barBack.BorderSizePixel = 0
	barBack.Visible = false
	barBack.Parent = gui
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 96, 24)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	local barGrad = Instance.new("UIGradient")
	barGrad.Color = ColorSequence.new(Color3.fromRGB(176, 18, 18), Color3.fromRGB(255, 150, 40))
	barGrad.Parent = barFill
	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.fromScale(0.5, 0.695)
	hint.Size = UDim2.fromScale(0.5, 0.03)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamBold
	hint.TextScaled = true
	hint.TextColor3 = Color3.fromRGB(232, 222, 205)
	hint.TextStrokeTransparency = 0.4
	hint.Text = ""
	hint.Parent = gui
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "SoB_DownedGrade" -- client-local: Lighting changes made by a LocalScript do not replicate
	grade.Enabled = false
	grade.Saturation = -0.75
	grade.Contrast = 0.15
	grade.TintColor = Color3.fromRGB(255, 200, 195)
	grade.Parent = Lighting
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.RenderStepped:Connect(function()
		local life = player:GetAttribute("LifeState")
		local state = ReplicatedStorage:FindFirstChild("GameState")
		if state and state:GetAttribute("RoundState") == "GameOver" then
			life = "Over" -- D-134: the end card covers everything
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local downed = life == "Downed"
		if root then
			local prompt = root:FindFirstChild("RevivePrompt")
			if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
				prompt.Enabled = false -- local only: we cannot revive ourselves
			end
		end
		if humanoid then
			local target = if downed then Vector3.new(0, -LastStandConfig.DOWNED_CAMERA_DROP, 0) else Vector3.zero
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(target, 0.15)
		end
		if downed then
			local endsAt = player:GetAttribute("BleedoutEnd")
			local left = if type(endsAt) == "number" then math.max(0, endsAt - Workspace:GetServerTimeNow()) else 0
			tint.BackgroundTransparency = 0.55 + 0.1 * math.sin(os.clock() * 4)
			label.Text = string.format("YOU ARE DOWN - %d", math.ceil(left))
			barBack.Visible = true
			barFill.Size = UDim2.fromScale(math.clamp(left / LastStandConfig.BLEEDOUT_TIME, 0, 1), 1)
			hint.Text = if player:GetAttribute("SelfReviving") == true
				then "SECOND WIND - GETTING BACK UP"
				else "HOLD ON - A TEAMMATE CAN REVIVE YOU"
			grade.Enabled = true
		elseif life == "Dead" then
			tint.BackgroundTransparency = 0.45
			label.Text = "YOU DIED - BACK NEXT ROUND"
			barBack.Visible = false
			hint.Text = "SPECTATE YOUR TEAM - THEY CAN STILL WIN THE ROUND"
			grade.Enabled = true
		else
			-- D-029: inside a hazard, a light screen-edge-free wash (cyan-green radiation / orange fire)
			local hazard = player:GetAttribute("Hazard")
			if hazard == "radiation" then
				tint.BackgroundColor3 = Color3.fromRGB(40, 200, 140)
				tint.BackgroundTransparency = 0.85 + 0.04 * math.sin(os.clock() * 6)
			elseif hazard == "fire" then
				tint.BackgroundColor3 = Color3.fromRGB(230, 110, 30)
				tint.BackgroundTransparency = 0.82 + 0.05 * math.sin(os.clock() * 9)
			else
				tint.BackgroundTransparency = 1
			end
			label.Text = ""
			barBack.Visible = false
			hint.Text = ""
			grade.Enabled = false
		end
		if life == "Downed" or life == "Dead" then
			tint.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
		end
	end)
end

return LastStandHud
