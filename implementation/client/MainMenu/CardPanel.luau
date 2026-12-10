--!strict
-- CardPanel (2026-12-04): shared slide-in panel with a title, a subtitle, a grid of cards and a BACK button. Used by the
-- LOADOUT (hexball pack) and PLAY (mode select) screens. Same look as SettingsPanel / CreditsPanel; gamepad B closes.

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local CardPanel = {}

export type Card = {
	title: string,
	body: string,
	color: Color3,
	disabled: boolean?,
	tag: string?, -- small corner text, e.g. "SOON"
}
export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setSubtitle: (text: string) -> (),
	setSelected: (index: number, selected: boolean) -> (),
	destroy: () -> (),
}

local FONT_TITLE = Font.fromEnum(Enum.Font.Creepster)
local FONT_BODY = Font.fromEnum(Enum.Font.Gotham)
local FONT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local SHOWN = UDim2.fromScale(0.5, 0.5)

function CardPanel.new(
	parent: GuiObject,
	deps: ButtonFx.Deps,
	title: string,
	cards: { Card },
	columns: number,
	onCard: (index: number) -> (),
	onBack: () -> (),
	fromLeft: boolean?
): Panel
	local hidden = if fromLeft then UDim2.fromScale(-0.7, 0.5) else UDim2.fromScale(1.7, 0.5)
	local panel = Instance.new("Frame")
	panel.Name = title:gsub("%W", "") .. "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.7, 0.9)
	panel.Position = hidden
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

	local titleLabel = Instance.new("TextLabel")
	titleLabel.BackgroundTransparency = 1
	titleLabel.Position = UDim2.fromScale(0.04, 0.03)
	titleLabel.Size = UDim2.fromScale(0.92, 0.09)
	titleLabel.FontFace = FONT_TITLE
	titleLabel.Text = title
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = MenuConfig.COLOR_EMBER
	titleLabel.ZIndex = 21
	titleLabel.Parent = panel
	local subtitle = Instance.new("TextLabel")
	subtitle.BackgroundTransparency = 1
	subtitle.Position = UDim2.fromScale(0.04, 0.12)
	subtitle.Size = UDim2.fromScale(0.92, 0.05)
	subtitle.FontFace = FONT_BODY
	subtitle.Text = ""
	subtitle.TextScaled = true
	subtitle.TextColor3 = MenuConfig.COLOR_ASH
	subtitle.ZIndex = 21
	subtitle.Parent = panel

	local grid = Instance.new("Frame")
	grid.Name = "Cards"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromScale(0.04, 0.19)
	grid.Size = UDim2.fromScale(0.92, 0.66)
	grid.ZIndex = 21
	grid.Parent = panel
	local rows = math.ceil(#cards / columns)
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromScale(0.02, 0.03)
	layout.CellSize = UDim2.fromScale(1 / columns - 0.02, 1 / rows - 0.03)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid

	local strokes: { UIStroke } = {}
	local buttons: { TextButton } = {}
	for i, card in cards do
		local b = Instance.new("TextButton")
		b.Name = "Card" .. i
		b.LayoutOrder = i
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = MenuConfig.COLOR_CHAR
		b.BackgroundTransparency = if card.disabled then 0.5 else 0.05
		b.ZIndex = 22
		b.Parent = grid
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = b
		local s = Instance.new("UIStroke")
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Color = card.color
		s.Thickness = 2
		s.Transparency = 0.6
		s.Parent = b
		strokes[i] = s
		-- D-136: lit from above in the card's own colour
		local lit = Instance.new("UIGradient")
		lit.Rotation = 90
		lit.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1):Lerp(card.color, 0.2)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 140, 140)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 84, 84)),
		})
		lit.Parent = b
		local base = MenuConfig.COLOR_CHAR:Lerp(card.color, if card.disabled then 0 else 0.22)
		b.BackgroundColor3 = base
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.fromScale(0.05, 0.22)
		dot.Size = UDim2.fromScale(0.16, 0.16)
		dot.BackgroundColor3 = card.color
		dot.BackgroundTransparency = if card.disabled then 0.6 else 0
		dot.ZIndex = 23
		dot.Parent = b
		local dc = Instance.new("UICorner")
		dc.CornerRadius = UDim.new(1, 0)
		dc.Parent = dot
		local ar = Instance.new("UIAspectRatioConstraint")
		ar.AspectRatio = 1
		ar.Parent = dot
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromScale(0.25, 0.08)
		name.Size = UDim2.fromScale(0.7, 0.28)
		name.FontFace = FONT_BOLD
		name.Text = string.upper(card.title)
		name.TextScaled = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = if card.disabled then Color3.fromRGB(90, 84, 80) else MenuConfig.COLOR_FLASH
		name.ZIndex = 23
		name.Parent = b
		local nl = Instance.new("UITextSizeConstraint")
		nl.MaxTextSize = 34 -- every card's title the same size
		nl.Parent = name
		local body = Instance.new("TextLabel")
		body.BackgroundTransparency = 1
		body.Position = UDim2.fromScale(0.06, 0.44)
		body.Size = UDim2.fromScale(0.88, if card.tag then 0.34 else 0.48)
		body.FontFace = FONT_BODY
		body.Text = card.body
		body.TextScaled = true
		body.TextWrapped = true
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.TextColor3 = Color3.fromRGB(205, 192, 182)
		body.ZIndex = 23
		body.Parent = b
		local bl = Instance.new("UITextSizeConstraint")
		bl.MaxTextSize = if rows == 1 then 30 else 20
		bl.Parent = body
		if card.tag then
			local tag = Instance.new("TextLabel")
			tag.AnchorPoint = Vector2.new(1, 1) -- D-132: bottom right, clear of the name
			tag.Position = UDim2.fromScale(0.97, 0.96)
			tag.Size = UDim2.fromScale(0.42, 0.15)
			tag.BackgroundColor3 = MenuConfig.COLOR_BLOOD
			tag.FontFace = FONT_BOLD
			tag.Text = card.tag
			tag.TextScaled = true
			tag.TextColor3 = MenuConfig.COLOR_FLASH
			tag.ZIndex = 24
			tag.Parent = b
			local tc = Instance.new("UICorner")
			tc.CornerRadius = UDim.new(0, 6)
			tc.Parent = tag
		end
		if not card.disabled then
			b.MouseEnter:Connect(function()
				deps.play("hover")
				b.BackgroundColor3 = MenuConfig.COLOR_CHAR:Lerp(card.color, 0.42)
				s.Thickness = 4
			end)
			b.MouseLeave:Connect(function()
				b.BackgroundColor3 = base
				s.Thickness = 2
			end)
			b.Activated:Connect(function()
				deps.play("click")
				onCard(i)
			end)
		else
			b.Selectable = false
		end
		buttons[i] = b
	end

	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.3, 0.08), 1, deps)
	back.AnchorPoint = Vector2.new(0.5, 1)
	back.Position = UDim2.fromScale(0.5, 0.97)

	local conns: { RBXScriptConnection } = {}
	local open = false
	local slide: Tween? = nil
	local function slideTo(target: UDim2, style: Enum.EasingDirection): Tween
		if slide then
			slide:Cancel()
		end
		local t = TweenService:Create(panel, TweenInfo.new(MenuConfig.PANEL_SLIDE_TIME, Enum.EasingStyle.Back, style), {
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
		panel.Visible = true
		slideTo(SHOWN, Enum.EasingDirection.Out)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = buttons[1] or back
		end
	end
	function api.close()
		if not open then
			return
		end
		open = false
		local t = slideTo(hidden, Enum.EasingDirection.In)
		t.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not open then
				panel.Visible = false
			end
		end)
	end
	function api.setSubtitle(text: string)
		subtitle.Text = text
	end
	function api.setSelected(index: number, selected: boolean)
		local s = strokes[index]
		if s then
			s.Thickness = if selected then 4 else 2
			s.Transparency = if selected then 0 else 0.6
		end
		local b = buttons[index]
		if b then
			b.BackgroundColor3 = if selected then Color3.fromRGB(44, 22, 20) else MenuConfig.COLOR_CHAR
		end
	end
	table.insert(conns, back.Activated:Connect(onBack))
	table.insert(
		conns,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if open and input.KeyCode == Enum.KeyCode.ButtonB then
				onBack()
			end
		end)
	)
	function api.destroy()
		for _, c in conns do
			c:Disconnect()
		end
		if slide then
			slide:Cancel()
		end
		panel:Destroy()
	end
	return api
end

return CardPanel
