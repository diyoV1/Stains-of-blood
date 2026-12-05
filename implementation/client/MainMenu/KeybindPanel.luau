--!strict
-- KeybindPanel (2026-12-05): SETTINGS > KEY BINDS. One row per rebindable action (KeybindConfig.ACTIONS): name on the
-- left, the key on the right. Click the key, then press a new key (Escape cancels). A key already used by another
-- action is swapped onto it (KeybindConfig.assign). RESET puts every key back. Saved with the other settings
-- (MenuState -> SettingsSync). Gamepad buttons are fixed and not shown.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local KeybindConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KeybindConfig"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))

local KeybindPanel = {}

export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	destroy: () -> (),
}

local FONT_TITLE = Font.fromEnum(Enum.Font.Creepster)
local FONT_BODY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
local FONT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(-0.6, 0.5)

function KeybindPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local panel = Instance.new("Frame")
	panel.Name = "KeybindPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.9)
	panel.Position = HIDDEN
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 30
	panel.Active = true
	panel.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 3
	stroke.Parent = panel

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.05, 0.025)
	title.Size = UDim2.fromScale(0.9, 0.075)
	title.FontFace = FONT_TITLE
	title.Text = "KEY BINDS"
	title.TextScaled = true
	title.TextColor3 = MenuConfig.COLOR_EMBER
	title.ZIndex = 31
	title.Parent = panel
	local hint = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.Position = UDim2.fromScale(0.05, 0.1)
	hint.Size = UDim2.fromScale(0.9, 0.035)
	hint.FontFace = FONT_BODY
	hint.Text = "Click a key, then press the new one. Esc cancels. Move (WASD), jump, fire, aim and F stay fixed."
	hint.TextScaled = true
	hint.TextColor3 = MenuConfig.COLOR_ASH
	hint.ZIndex = 31
	hint.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromScale(0.05, 0.16)
	list.Size = UDim2.fromScale(0.9, 0.68)
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ZIndex = 31
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local connections: { RBXScriptConnection } = {}
	local keyButtons: { [string]: TextButton } = {}
	local waitingFor: string? = nil

	local function refresh()
		local keys = MenuState.get().keys
		for id, b in keyButtons do
			if waitingFor == id then
				b.Text = "PRESS A KEY..."
				b.TextColor3 = MenuConfig.COLOR_EMBER
			else
				b.Text = KeybindConfig.keyLabel(keys[id] or "?")
				b.TextColor3 = MenuConfig.COLOR_FLASH
			end
		end
	end

	for i, action in KeybindConfig.ACTIONS do
		local row = Instance.new("Frame")
		row.Name = action.id
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -10, 0, 38)
		row.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(26, 18, 18) else Color3.fromRGB(20, 14, 14)
		row.BorderSizePixel = 0
		row.ZIndex = 32
		row.Parent = list
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 6)
		rc.Parent = row
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromScale(0.04, 0.15)
		name.Size = UDim2.fromScale(0.6, 0.7)
		name.FontFace = FONT_BODY
		name.Text = action.label
		name.TextScaled = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = MenuConfig.COLOR_ASH
		name.ZIndex = 33
		name.Parent = row
		local b = Instance.new("TextButton")
		b.Name = "Key"
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.fromScale(0.97, 0.5)
		b.Size = UDim2.fromScale(0.3, 0.78)
		b.BackgroundColor3 = MenuConfig.COLOR_CHAR
		b.AutoButtonColor = false
		b.FontFace = FONT_BOLD
		b.TextScaled = true
		b.ZIndex = 33
		b.Parent = row
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 6)
		bc.Parent = b
		local bs = Instance.new("UIStroke")
		bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bs.Color = MenuConfig.COLOR_BLOOD
		bs.Thickness = 1.5
		bs.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.15, 0)
		pad.PaddingBottom = UDim.new(0.15, 0)
		pad.Parent = b
		keyButtons[action.id] = b
		table.insert(
			connections,
			b.Activated:Connect(function()
				deps.play("click")
				waitingFor = if waitingFor == action.id then nil else action.id
				refresh()
			end)
		)
	end

	local reset = ButtonFx.create(panel, "RESET", UDim2.fromScale(0.3, 0.07), 1, deps)
	reset.AnchorPoint = Vector2.new(0, 1)
	reset.Position = UDim2.fromScale(0.15, 0.97)
	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.3, 0.07), 2, deps)
	back.AnchorPoint = Vector2.new(1, 1)
	back.Position = UDim2.fromScale(0.85, 0.97)

	local open = false
	local function close()
		waitingFor = nil
		onBack()
	end
	table.insert(
		connections,
		reset.Activated:Connect(function()
			waitingFor = nil
			MenuState.resetKeys()
		end)
	)
	table.insert(connections, back.Activated:Connect(close))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if not open then
				return
			end
			if input.KeyCode == Enum.KeyCode.ButtonB then
				close()
				return
			end
			if waitingFor == nil or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			local id = waitingFor :: string
			waitingFor = nil
			if input.KeyCode ~= Enum.KeyCode.Escape then
				if not MenuState.setKey(id, input.KeyCode.Name) then
					hint.Text = string.format("%s can't be used. Pick another key.", input.KeyCode.Name)
				end
			end
			refresh()
		end)
	)
	MenuState.changed.connect(function()
		if open then
			refresh()
		end
	end)

	local slide: Tween? = nil
	local function slideTo(target: UDim2, dir: Enum.EasingDirection): Tween
		if slide then
			slide:Cancel()
		end
		local t = TweenService:Create(panel, TweenInfo.new(MenuConfig.PANEL_SLIDE_TIME, Enum.EasingStyle.Back, dir), {
			Position = target,
		})
		slide = t
		t:Play()
		return t
	end

	local api = {} :: Panel
	function api.isOpen()
		return open
	end
	function api.open()
		if open then
			return
		end
		open = true
		waitingFor = nil
		refresh()
		panel.Visible = true
		slideTo(SHOWN, Enum.EasingDirection.Out)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = back
		end
	end
	function api.close()
		if not open then
			return
		end
		open = false
		waitingFor = nil
		local t = slideTo(HIDDEN, Enum.EasingDirection.In)
		t.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not open then
				panel.Visible = false
			end
		end)
	end
	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		if slide then
			slide:Cancel()
		end
		panel:Destroy()
	end
	return api
end

return KeybindPanel
