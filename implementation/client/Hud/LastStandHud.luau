--!strict
-- LastStandHud (client, D-024): presentation for the local player's LifeState (server written).
--   Downed: dark red screen, "YOU ARE DOWN" + bleed-out seconds, camera lowered (Humanoid.CameraOffset), and the
--           Revive prompt on our own body is hidden locally (only teammates can use it; the server checks anyway).
--   Dead:   "YOU DIED - BACK NEXT ROUND".
--   Hazard: light green (radiation) / orange (fire) wash from the server-written "Hazard" attribute (D-029).
-- Nothing here affects gameplay.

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
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.RenderStepped:Connect(function()
		local life = player:GetAttribute("LifeState")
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
		elseif life == "Dead" then
			tint.BackgroundTransparency = 0.45
			label.Text = "YOU DIED - BACK NEXT ROUND"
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
		end
		if life == "Downed" or life == "Dead" then
			tint.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
		end
	end)
end

return LastStandHud
