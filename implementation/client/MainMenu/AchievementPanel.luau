--!strict
-- AchievementPanel (client, D-140): the ACHIEVEMENTS menu: every achievement (ProfileConfig.BADGES) with a progress bar,
-- the earned ones lit. Reads the saved numbers the server mirrors (Player attributes Life_*). Presentation only.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Profile = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProfileConfig"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local C, L = Profile.config, Profile.logic
local GOLD = Color3.fromRGB(255, 196, 80)
local DIM = Color3.fromRGB(120, 108, 100)
local COLUMNS = 3
local SHOWN, HIDDEN = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 1.6)

local AchievementPanel = {}

export type Panel = { open: () -> (), close: () -> (), isOpen: () -> boolean, destroy: () -> () }

local function text(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size, l.Position = size, pos
	l.Font = font
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color
	l.ZIndex = 23
	l.Text = ""
	l.Parent = parent
	return l
end

local function round(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

function AchievementPanel.new(parent: Instance, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local player = Players.LocalPlayer
	local panel = Instance.new("Frame")
	panel.Name = "AchievementPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.84, 0.9)
	panel.Position = HIDDEN
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	panel.BackgroundTransparency = 0.01
	panel.Visible = false
	panel.Active = true
	panel.ZIndex = 20
	panel.Parent = parent
	round(panel, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 3
	stroke.Parent = panel

	local title = text(
		panel,
		UDim2.fromScale(0.5, 0.08),
		UDim2.fromScale(0.04, 0.03),
		Enum.Font.Creepster,
		MenuConfig.COLOR_EMBER
	)
	title.Text = "ACHIEVEMENTS"
	local total = text(panel, UDim2.fromScale(0.36, 0.05), UDim2.fromScale(0.6, 0.045), Enum.Font.GothamBold, GOLD)
	total.TextXAlignment = Enum.TextXAlignment.Right

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromScale(0.03, 0.13)
	list.Size = UDim2.fromScale(0.94, 0.73)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	list.ZIndex = 21
	list.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.CellSize = UDim2.new(1 / COLUMNS, -14, 0, 88)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list

	local function get(field: string): number
		local v = player:GetAttribute(C.ATTRIBUTE_PREFIX .. field)
		return if type(v) == "number" then v else 0
	end

	local refreshers: { () -> boolean } = {}
	for i, b in C.BADGES do
		local card = Instance.new("Frame")
		card.Name = b.key
		card.BackgroundColor3 = Color3.fromRGB(26, 18, 18)
		card.BorderSizePixel = 0
		card.ZIndex = 22
		card.Parent = list
		round(card, 8)
		local edge = Instance.new("UIStroke")
		edge.Parent = card
		local star = text(card, UDim2.fromScale(0.15, 0.6), UDim2.fromScale(0.02, 0.12), Enum.Font.GothamBlack, GOLD)
		star.Text = "★"
		star.TextXAlignment = Enum.TextXAlignment.Center
		local name = text(card, UDim2.fromScale(0.78, 0.28), UDim2.fromScale(0.19, 0.1), Enum.Font.GothamBold, GOLD)
		name.Text = b.name
		local body = text(
			card,
			UDim2.fromScale(0.78, 0.22),
			UDim2.fromScale(0.19, 0.41),
			Enum.Font.Gotham,
			Color3.fromRGB(205, 192, 182)
		)
		body.Text = string.format("%s  (+%d XP)", b.text, b.xp)
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Color3.fromRGB(50, 38, 36)
		track.BorderSizePixel = 0
		track.Position = UDim2.fromScale(0.19, 0.76)
		track.Size = UDim2.fromScale(0.55, 0.1)
		track.ZIndex = 23
		track.Parent = card
		round(track, 4)
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = GOLD
		fill.ZIndex = 24
		fill.Parent = track
		round(fill, 4)
		local count = text(card, UDim2.fromScale(0.21, 0.18), UDim2.fromScale(0.76, 0.72), Enum.Font.GothamMedium, DIM)
		count.TextXAlignment = Enum.TextXAlignment.Right
		refreshers[i] = function(): boolean
			local have = math.min(L.stat(get, b.stat), b.atLeast)
			local done = have >= b.atLeast
			fill.Size = UDim2.fromScale(have / b.atLeast, 1)
			count.Text = if done then "DONE" else string.format("%d / %d", have, b.atLeast)
			count.TextColor3 = if done then GOLD else DIM
			name.TextColor3 = if done then GOLD else Color3.fromRGB(190, 178, 168)
			star.TextColor3 = if done then GOLD else Color3.fromRGB(62, 52, 48)
			edge.Color = if done then Color3.fromRGB(150, 104, 30) else Color3.fromRGB(54, 40, 38)
			card.LayoutOrder = (if done then 0 else 1000) + i
			return done
		end
	end
	local function refresh()
		local n = 0
		for _, f in refreshers do
			if f() then
				n += 1
			end
		end
		total.Text = string.format("%d / %d", n, #C.BADGES)
	end

	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.24, 0.08), 1, deps)
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 0.97)
	back.Activated:Connect(onBack)

	local open = false
	local api = {} :: Panel
	function api.isOpen(): boolean
		return open
	end
	function api.open()
		if open then
			return
		end
		open = true
		refresh()
		panel.Visible = true
		TweenService
			:Create(panel, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = SHOWN })
			:Play()
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = back
		end
	end
	function api.close()
		if not open then
			return
		end
		open = false
		local t = TweenService:Create(panel, TweenInfo.new(0.25), { Position = HIDDEN })
		t.Completed:Once(function()
			if not open then
				panel.Visible = false
			end
		end)
		t:Play()
	end
	local conn = UserInputService.InputBegan:Connect(function(input: InputObject)
		if open and input.KeyCode == Enum.KeyCode.ButtonB then
			onBack()
		end
	end)
	function api.destroy()
		conn:Disconnect()
		panel:Destroy()
	end
	return api
end

return AchievementPanel
