--!strict
-- CreditsPanel (next-steps #17): slide-in panel listing CreditsConfig (CC BY credits) in a scrolling list, with BACK.
-- Same look and open / close behaviour as SettingsPanel. Gamepad: B closes, the list scrolls with the right stick.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CreditsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CreditsConfig"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local CreditsPanel = {}

export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	destroy: () -> (),
}

local FONT_TITLE = Font.fromEnum(Enum.Font.Creepster)
local FONT_BODY = Font.fromEnum(Enum.Font.Gotham)
local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(-0.7, 0.5) -- slides in from the left (settings come from the right)

local function label(parent: Instance, text: string, font: Font, color: Color3, size: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.FontFace = font
	l.Text = text
	l.TextSize = size
	l.TextWrapped = true
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.LayoutOrder = order
	l.ZIndex = 22
	l.Parent = parent
	return l
end

function CreditsPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local panel = Instance.new("Frame")
	panel.Name = "CreditsPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.62, 0.9)
	panel.Position = HIDDEN
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	panel.BackgroundTransparency = 0.01
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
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
	title.Position = UDim2.fromScale(0.04, 0.03)
	title.Size = UDim2.fromScale(0.92, 0.08)
	title.FontFace = FONT_TITLE
	title.Text = "CREDITS"
	title.TextScaled = true
	title.TextColor3 = MenuConfig.COLOR_EMBER
	title.ZIndex = 21
	title.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromScale(0.05, 0.13)
	scroll.Size = UDim2.fromScale(0.9, 0.7)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	scroll.ZIndex = 21
	scroll.Selectable = true -- gamepad can focus and scroll it
	scroll.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	label(scroll, CreditsConfig.GAME, FONT_TITLE, MenuConfig.COLOR_EMBER, 30, nextOrder())
	label(scroll, CreditsConfig.INTRO, FONT_BODY, MenuConfig.COLOR_ASH, 16, nextOrder())
	for _, section in CreditsConfig.SECTIONS do
		label(scroll, section.heading, FONT_TITLE, MenuConfig.COLOR_EMBER, 24, nextOrder())
		for _, line in section.lines do
			label(scroll, CreditsConfig.format(line), FONT_BODY, MenuConfig.COLOR_ASH, 15, nextOrder())
		end
	end

	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.36, 0.08), 1, deps)
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 0.96)

	local connections: { RBXScriptConnection } = {}
	local open = false
	local slide: Tween? = nil
	local function slideTo(target: UDim2, style: Enum.EasingDirection): Tween
		if slide then
			slide:Cancel()
		end
		local t = TweenService:Create(
			panel,
			TweenInfo.new(MenuConfig.PANEL_SLIDE_TIME, Enum.EasingStyle.Back, style),
			{ Position = target }
		)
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
		panel.Visible = true
		scroll.CanvasPosition = Vector2.zero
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
		local t = slideTo(HIDDEN, Enum.EasingDirection.In)
		t.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not open then
				panel.Visible = false
			end
		end)
	end
	table.insert(connections, back.Activated:Connect(onBack))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if open and input.KeyCode == Enum.KeyCode.ButtonB then
				onBack()
			end
		end)
	)
	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		if slide then
			slide:Cancel()
		end
		panel:Destroy()
	end
	return api
end

return CreditsPanel
