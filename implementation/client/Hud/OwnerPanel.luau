--!strict
-- OwnerPanel (client, D-111): the owner's test panel in a match. F8 opens / closes it (only when the server says this
-- player is the owner: Player attribute IsOwner). Every button sends OwnerCommand; the server re-checks the owner.
-- Left: quick commands. Middle: teleport to any mission target the tracker phone knows (live list). Right: any weapon.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OwnerConfig = require(Shared:WaitForChild("OwnerConfig"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local OwnerPanel = {}

local player = Players.LocalPlayer
local BG = Color3.fromRGB(14, 10, 10)
local BLOOD = Color3.fromRGB(150, 20, 16)
local ASH = Color3.fromRGB(225, 210, 200)
local GOLD = Color3.fromRGB(255, 200, 90)

local function send(command: string, arg: any?)
	local r = ReplicatedStorage:FindFirstChild(OwnerConfig.REMOTE)
	if r and r:IsA("RemoteEvent") then
		r:FireServer(command, arg)
	end
end

local function corner(g: GuiObject, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = g
end

local function button(parent: Instance, text: string, color: Color3?, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -6, 0, 30)
	b.BackgroundColor3 = color or Color3.fromRGB(40, 26, 24)
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = ASH
	b.Text = text
	b.AutoButtonColor = true
	corner(b, 6)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	b.Parent = parent
	b.Activated:Connect(onClick)
	return b
end

local function column(parent: Instance, title: string, x: number, w: number): ScrollingFrame
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromScale(x, 0.1)
	head.Size = UDim2.fromScale(w, 0.06)
	head.Font = Enum.Font.GothamBlack
	head.TextScaled = true
	head.TextColor3 = GOLD
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.Text = title
	head.Parent = parent
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromScale(x, 0.17)
	list.Size = UDim2.fromScale(w, 0.8)
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = parent
	return list
end

function OwnerPanel.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_OwnerPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0.62, 0.7)
	frame.BackgroundColor3 = BG
	frame.BackgroundTransparency = 0.08
	frame.Parent = gui
	corner(frame, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = BLOOD
	stroke.Thickness = 2
	stroke.Parent = frame

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.02, 0.015)
	title.Size = UDim2.fromScale(0.96, 0.075)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 70, 50)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "OWNER PANEL   (F8 to close)"
	title.Parent = frame

	-- the mouse is free while the panel is open (first-person locks it otherwise)
	local modal = Instance.new("TextButton")
	modal.Size = UDim2.fromOffset(0, 0)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.Modal = true
	modal.Parent = frame

	-- quick commands
	local quick = column(frame, "COMMANDS", 0.02, 0.27)
	button(quick, "+" .. OwnerConfig.POINTS .. " POINTS", nil, function()
		send("points")
	end)
	button(quick, "OPEN ALL DOORS", nil, function()
		send("doors")
	end)
	button(quick, "POWER ON", nil, function()
		send("power")
	end)
	button(quick, "KILL ALL ZOMBIES", nil, function()
		send("killall")
	end)
	button(quick, "HEAL", nil, function()
		send("heal")
	end)
	button(quick, "SOUL SEAL TRIAL", Color3.fromRGB(40, 22, 60), function()
		send("soulseal")
	end)
	button(quick, "SOUL ALTAR (ALL 5)", Color3.fromRGB(40, 22, 60), function()
		send("soulaltar")
	end)
	local god = button(quick, "GOD MODE: OFF", nil, function()
		send("god")
	end)
	local function refreshGod()
		local on = player:GetAttribute(OwnerConfig.GOD_ATTRIBUTE) == true
		god.Text = if on then "GOD MODE: ON" else "GOD MODE: OFF"
		god.BackgroundColor3 = if on then BLOOD else Color3.fromRGB(40, 26, 24)
	end
	player:GetAttributeChangedSignal(OwnerConfig.GOD_ATTRIBUTE):Connect(refreshGod)
	refreshGod()
	for _, r in { 5, 10, 15, 20, 25, 30, 40, 50 } do
		button(quick, "NEXT ROUND = " .. r, Color3.fromRGB(30, 22, 34), function()
			send("round", r)
		end)
	end

	-- teleport to mission targets
	local go = column(frame, "TELEPORT TO", 0.31, 0.36)
	local function refreshTargets()
		for _, c in go:GetChildren() do
			if c:IsA("TextButton") then
				c:Destroy()
			end
		end
		local list = {}
		for _, inst in CollectionService:GetTagged(PhoneConfig.TAG) do
			if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
				table.insert(list, inst)
			end
		end
		table.sort(list, function(a, b)
			local ma = tostring(a:GetAttribute(PhoneConfig.MISSION_ATTR) or "")
			local mb = tostring(b:GetAttribute(PhoneConfig.MISSION_ATTR) or "")
			if ma ~= mb then
				return ma < mb
			end
			return tostring(a:GetAttribute(PhoneConfig.LABEL_ATTR) or a.Name)
				< tostring(b:GetAttribute(PhoneConfig.LABEL_ATTR) or b.Name)
		end)
		for i, part in list do
			local active = part:GetAttribute(PhoneConfig.ACTIVE_ATTR) ~= false
			local label = string.format(
				"%s: %s",
				tostring(part:GetAttribute(PhoneConfig.MISSION_ATTR) or "?"),
				tostring(part:GetAttribute(PhoneConfig.LABEL_ATTR) or part.Name)
			)
			local b = button(
				go,
				label,
				if active then Color3.fromRGB(60, 30, 20) else Color3.fromRGB(30, 26, 26),
				function()
					send("teleport", part)
				end
			)
			b.LayoutOrder = i
			b.TextColor3 = if active then ASH else Color3.fromRGB(140, 130, 125)
		end
	end

	-- weapons
	local guns = column(frame, "GIVE WEAPON", 0.69, 0.29)
	local ids = {}
	for _, id in WeaponConfig.ids() do
		local def = WeaponConfig.get(id) :: any
		if def and not def.FORGED then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for i, id in ids do
		local def = WeaponConfig.get(id) :: any
		local b = button(guns, def.displayName or id, nil, function()
			send("weapon", id)
		end)
		b.LayoutOrder = i
	end

	local function toggle()
		if not OwnerConfig.isOwner(player) then
			gui.Enabled = false
			return
		end
		gui.Enabled = not gui.Enabled
		if gui.Enabled then
			refreshTargets()
		end
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == OwnerConfig.PANEL_KEY and not processed then
			toggle()
		end
	end)
	-- refresh the target list while open (missions move on)
	task.spawn(function()
		while true do
			task.wait(2)
			if gui.Enabled then
				refreshTargets()
			end
		end
	end)
end

return OwnerPanel
