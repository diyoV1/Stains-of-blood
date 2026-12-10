--!strict
-- SettingsPanel: slide-in panel with Volume (slider plus +/- buttons for gamepad), Effects quality (Low/High), Sprint mode (Hold/Toggle/Auto),
-- UI size (Small/Normal/Large), Peek (Hold/Toggle) and Back. Values live in MenuState; SettingsSync saves them (D-049).

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local MenuSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MenuSettings"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))
local KeybindPanel = require(script.Parent:WaitForChild("KeybindPanel"))

local SettingsPanel = {}

export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	destroy: () -> (),
}

local FONT = Font.fromEnum(Enum.Font.Creepster)
local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(1.7, 0.5)

local function textLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	align: Enum.TextXAlignment
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.FontFace = FONT
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = MenuConfig.COLOR_ASH
	l.TextXAlignment = align
	l.ZIndex = 21
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 12
	limit.MaxTextSize = 44
	limit.Parent = l
	return l
end

local function row(parent: Instance, order: number, height: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Row" .. order
	f.BackgroundTransparency = 1
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, height)
	f.ZIndex = 21
	f.Parent = parent
	return f
end

local CANVAS = 1.55 -- D-132: the option list scrolls (its canvas is this many times the window)
local ROW_HEIGHT = 0.085 / CANVAS

function SettingsPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local panel = Instance.new("Frame")
	panel.Name = "SettingsPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.56, 0.9)
	panel.Position = HIDDEN
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
	panel.Active = true -- sinks mouse/touch so the menu buttons under it cannot be hovered
	panel.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 3
	stroke.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.04, 0)
	pad.PaddingBottom = UDim.new(0.04, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0.008, 0)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local connections: { RBXScriptConnection } = {}
	local function track(c: RBXScriptConnection)
		table.insert(connections, c)
	end

	-- title
	local titleRow = row(panel, 1, 0.08)
	local title =
		textLabel(titleRow, "SETTINGS", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.TextXAlignment.Center)
	title.TextColor3 = MenuConfig.COLOR_EMBER

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Options"
	scroll.LayoutOrder = 2
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.fromScale(1, 0.8)
	scroll.CanvasSize = UDim2.fromScale(0, CANVAS)
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = MenuConfig.COLOR_EMBER
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.ZIndex = 21
	scroll.Parent = panel
	local rowList = Instance.new("UIListLayout")
	rowList.Padding = UDim.new(0.01 / CANVAS, 0)
	rowList.SortOrder = Enum.SortOrder.LayoutOrder
	rowList.Parent = scroll

	-- volume
	local volRow = row(scroll, 2, 0.1 / CANVAS)
	local volLabel = textLabel(volRow, "", UDim2.fromScale(0.3, 0.6), UDim2.fromScale(0, 0.2), Enum.TextXAlignment.Left)
	local minus = ButtonFx.create(volRow, "-", UDim2.fromScale(0.1, 0.9), 1, deps)
	minus.AnchorPoint = Vector2.new(0, 0.5)
	minus.Position = UDim2.fromScale(0.32, 0.5)
	local plus = ButtonFx.create(volRow, "+", UDim2.fromScale(0.1, 0.9), 2, deps)
	plus.AnchorPoint = Vector2.new(1, 0.5)
	plus.Position = UDim2.fromScale(1, 0.5)
	local hit = Instance.new("Frame") -- generous touch area around the thin bar
	hit.Name = "SliderHit"
	hit.BackgroundTransparency = 1
	hit.AnchorPoint = Vector2.new(0, 0.5)
	hit.Position = UDim2.fromScale(0.45, 0.5)
	hit.Size = UDim2.fromScale(0.4, 0.8)
	hit.Active = true
	hit.ZIndex = 21
	hit.Parent = volRow
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.fromScale(0, 0.5)
	bar.Size = UDim2.fromScale(1, 0.14)
	bar.BackgroundColor3 = Color3.fromRGB(50, 36, 34)
	bar.BorderSizePixel = 0
	bar.ZIndex = 22
	bar.Parent = hit
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.8, 1)
	fill.BackgroundColor3 = MenuConfig.COLOR_EMBER
	fill.BorderSizePixel = 0
	fill.ZIndex = 23
	fill.Parent = bar
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromScale(0.05, 2.4)
	knob.Position = UDim2.fromScale(0.8, 0.5)
	knob.BackgroundColor3 = MenuConfig.COLOR_FLASH
	knob.BorderSizePixel = 0
	knob.ZIndex = 24
	knob.Parent = bar

	-- option rows
	local effectButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local sizeButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local sprintButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local sensButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local fovButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local bloodButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local hitStopButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local peekButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	local assistButtons: { [string]: { button: TextButton, mark: Frame } } = {}
	-- D-132: { store, the setting it shows }
	local extra: { { store: { [string]: { button: TextButton, mark: Frame } }, key: string } } = {}
	local function extraStore(key: string): { [string]: { button: TextButton, mark: Frame } }
		local store = {}
		table.insert(extra, { store = store, key = key })
		return store
	end

	local function optionRow(
		order: number,
		labelText: string,
		options: { string },
		store: { [string]: { button: TextButton, mark: Frame } },
		onPick: (string) -> ()
	)
		local r = row(scroll, order, ROW_HEIGHT)
		textLabel(r, labelText, UDim2.fromScale(0.3, 0.6), UDim2.fromScale(0, 0.2), Enum.TextXAlignment.Left)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromScale(0.32, 0)
		holder.Size = UDim2.fromScale(0.68, 1)
		holder.ZIndex = 21
		holder.Parent = r
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0.02, 0)
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = holder
		for i, name in options do
			local b =
				ButtonFx.create(holder, name, UDim2.fromScale((0.97 - 0.02 * (#options - 1)) / #options, 0.9), i, deps)
			local mark = Instance.new("Frame") -- shape cue for the chosen option (not colour alone)
			mark.AnchorPoint = Vector2.new(0.5, 1)
			mark.Position = UDim2.fromScale(0.5, 0.97)
			mark.Size = UDim2.fromScale(0.7, 0.07)
			mark.BackgroundColor3 = MenuConfig.COLOR_EMBER
			mark.BorderSizePixel = 0
			mark.ZIndex = 12
			mark.Visible = false
			mark.Parent = b
			store[name] = { button = b, mark = mark }
			track(b.Activated:Connect(function()
				onPick(name)
			end))
		end
	end
	-- run item 5: graphics quality, look sensitivity, field of view; run item 8: Blood & effects, kill hit-stop
	optionRow(3, "GRAPHICS", MenuSettings.EFFECTS_OPTIONS :: { string }, effectButtons, MenuState.setEffects)
	optionRow(4, "BLOOD & FX", MenuSettings.BLOOD_OPTIONS :: { string }, bloodButtons, MenuState.setBlood)
	optionRow(5, "SENSITIVITY", MenuSettings.SENSITIVITY_OPTIONS, sensButtons, MenuState.setSensitivity)
	optionRow(6, "FIELD OF VIEW", MenuSettings.FOV_OPTIONS, fovButtons, MenuState.setFov)
	optionRow(7, "SPRINT", MenuSettings.SPRINT_MODE_OPTIONS :: { string }, sprintButtons, MenuState.setSprintMode)
	optionRow(8, "PEEK Q / E", MenuSettings.PEEK_MODE_OPTIONS :: { string }, peekButtons, MenuState.setPeekMode)
	optionRow(9, "KILL HIT-STOP", MenuSettings.ON_OFF_OPTIONS :: { string }, hitStopButtons, MenuState.setHitStop)
	optionRow(10, "AIM ASSIST", MenuSettings.ON_OFF_OPTIONS :: { string }, assistButtons, MenuState.setAimAssist)
	optionRow(11, "UI SIZE", MenuSettings.UI_SIZE_OPTIONS :: { string }, sizeButtons, MenuState.setUiSize)

	-- D-132: comfort and accessibility
	local onOff = MenuSettings.ON_OFF_OPTIONS :: { string }
	local sizes = MenuSettings.UI_SIZE_OPTIONS :: { string }
	optionRow(12, "REDUCE MOTION", onOff, extraStore("reduceMotion"), MenuState.setReduceMotion)
	optionRow(13, "CROSSHAIR", MenuSettings.CROSSHAIR_OPTIONS, extraStore("crosshair"), MenuState.setCrosshair)
	optionRow(14, "COLOUR BLIND", onOff, extraStore("colorBlind"), MenuState.setColorBlind)
	optionRow(15, "STORY TEXT", sizes, extraStore("subtitleSize"), MenuState.setSubtitleSize)
	optionRow(16, "TOUCH BUTTONS", sizes, extraStore("touchSize"), MenuState.setTouchSize)

	-- back
	local backRow = row(panel, 12, 0.075)
	local back = ButtonFx.create(backRow, "BACK", UDim2.fromScale(0.42, 0.9), 1, deps)
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.Position = UDim2.fromScale(0.74, 0.5)
	-- 2026-12-05: KEY BINDS opens its own panel; its BACK returns here
	local bindsButton = ButtonFx.create(backRow, "KEY BINDS", UDim2.fromScale(0.42, 0.9), 2, deps)
	bindsButton.AnchorPoint = Vector2.new(0.5, 0.5)
	bindsButton.Position = UDim2.fromScale(0.26, 0.5)

	local function refresh()
		local s = MenuState.get()
		volLabel.Text = string.format("VOLUME %d%%", math.round(s.volume * 100))
		fill.Size = UDim2.fromScale(s.volume, 1)
		knob.Position = UDim2.fromScale(s.volume, 0.5)
		for name, e in effectButtons do
			e.mark.Visible = name == s.effects
		end
		for name, e in sizeButtons do
			e.mark.Visible = name == s.uiSize
		end
		for name, e in sprintButtons do
			e.mark.Visible = name == s.sprintMode
		end
		for name, e in sensButtons do
			e.mark.Visible = name == MenuSettings.numberLabel(s.sensitivity)
		end
		for name, e in fovButtons do
			e.mark.Visible = name == MenuSettings.numberLabel(s.fov)
		end
		for name, e in bloodButtons do
			e.mark.Visible = name == s.blood
		end
		for name, e in hitStopButtons do
			e.mark.Visible = name == s.hitStop
		end
		for name, e in peekButtons do
			e.mark.Visible = name == s.peekMode
		end
		for name, e in assistButtons do
			e.mark.Visible = name == s.aimAssist
		end
		for _, x in extra do
			for name, e in x.store do
				e.mark.Visible = name == (s :: any)[x.key]
			end
		end
	end
	local changedConn = MenuState.changed.connect(refresh)
	refresh()

	-- volume input
	local dragging = false
	local function setFromX(x: number)
		local w = hit.AbsoluteSize.X
		if w > 0 then
			MenuState.setVolume(MenuSettings.volumeFromFraction((x - hit.AbsolutePosition.X) / w))
		end
	end
	track(hit.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			setFromX(input.Position.X)
		end
	end))
	track(UserInputService.InputChanged:Connect(function(input: InputObject)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			setFromX(input.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end))
	track(minus.Activated:Connect(function()
		MenuState.setVolume(MenuSettings.stepVolume(MenuState.get().volume, -1))
	end))
	track(plus.Activated:Connect(function()
		MenuState.setVolume(MenuSettings.stepVolume(MenuState.get().volume, 1))
	end))

	local open = false
	local slide: Tween? = nil
	local function slideTo(target: UDim2, style: Enum.EasingDirection)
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
		dragging = false
		local t = slideTo(HIDDEN, Enum.EasingDirection.In)
		t.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not open then
				panel.Visible = false
			end
		end)
	end

	track(back.Activated:Connect(onBack))
	local binds: KeybindPanel.Panel
	binds = KeybindPanel.new(parent, deps, function()
		binds.close()
		task.defer(api.open) -- deferred: the same gamepad B press must not also close SETTINGS
	end)
	track(bindsButton.Activated:Connect(function()
		if not open then
			return
		end
		api.close()
		binds.open()
	end))
	track(UserInputService.InputBegan:Connect(function(input: InputObject)
		if open and input.KeyCode == Enum.KeyCode.ButtonB then
			onBack()
		end
	end))

	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		connections = {}
		changedConn.disconnect()
		binds.destroy()
		if slide then
			slide:Cancel()
		end
		panel:Destroy()
	end

	return api
end

return SettingsPanel
