--!strict
-- PerkHud (client, D-028): a row of coloured perk badges (bottom left, above the status panel) from the server-written
-- Player attribute "Perks", and the Second Wind revive speed: other players' Revive prompts get
-- HoldDuration = REVIVE_TIME x ReviveTimeMult locally (the prompt hold is timed on the client). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LastStandConfig = require(Shared:WaitForChild("LastStandConfig"))
local PerkConfig = require(Shared:WaitForChild("PerkConfig"))
local PerkLogic = require(Shared:WaitForChild("PerkLogic"))

local player = Players.LocalPlayer
local PerkHud = {}
local started = false

function PerkHud.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "PerkHud"
	gui.ResetOnSpawn = false
	local row = Instance.new("Frame")
	row.AnchorPoint = Vector2.new(0, 1)
	row.Position = UDim2.fromScale(0.02, 0.8)
	row.Size = UDim2.fromScale(0.25, 0.05)
	row.BackgroundTransparency = 1
	row.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	gui.Parent = player:WaitForChild("PlayerGui")

	local function rebuild()
		for _, child in row:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local owned = PerkLogic.decode(player:GetAttribute("Perks"))
		for order, id in PerkConfig.ORDER do
			local def = PerkConfig.PERKS[id]
			if def and table.find(owned, id) then
				local badge = Instance.new("TextLabel")
				badge.LayoutOrder = order
				badge.Size = UDim2.fromScale(1, 1)
				badge.SizeConstraint = Enum.SizeConstraint.RelativeYY
				badge.BackgroundColor3 = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
				badge.BorderSizePixel = 0
				badge.Font = Enum.Font.GothamBlack
				badge.TextScaled = true
				badge.TextColor3 = Color3.fromRGB(20, 16, 14)
				badge.Text = def.short
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.25, 0)
				corner.Parent = badge
				badge.Parent = row
			end
		end
	end
	player:GetAttributeChangedSignal("Perks"):Connect(rebuild)
	rebuild()

	-- Second Wind: shorter revive hold on every other player's prompt (checked a few times a second).
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		row.Visible = player:GetAttribute("MenuOpen") ~= true
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local mult = player:GetAttribute("ReviveTimeMult")
		local hold = LastStandConfig.REVIVE_TIME * (if type(mult) == "number" and mult > 0 then mult else 1)
		for _, other in Players:GetPlayers() do
			local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			local prompt = root and root:FindFirstChild("RevivePrompt")
			if prompt and prompt:IsA("ProximityPrompt") and prompt.HoldDuration ~= hold then
				prompt.HoldDuration = hold
			end
		end
	end)
end

return PerkHud
