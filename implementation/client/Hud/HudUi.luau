--!strict
-- HudUi: tiny instance helpers shared by the HUD modules (client only).

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))

local HudUi = {}

HudUi.FONT_DISPLAY = Font.fromEnum(Enum.Font.Creepster)
HudUi.FONT_NUMBER = Font.fromEnum(Enum.Font.Oswald)

-- Shared context handed to every HUD part by HudController.
export type Ctx = {
	touch: boolean, -- touch-only device: panels are smaller
	density: () -> number, -- effect density 0..1 (Effects setting x graphics quality)
}

export type FrameOptions = {
	name: string,
	parent: Instance,
	size: UDim2?,
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	transparency: number?,
	zindex: number?,
	rotation: number?,
}

function HudUi.frame(o: FrameOptions): Frame
	local f = Instance.new("Frame")
	f.Name = o.name
	f.Size = o.size or UDim2.fromScale(1, 1)
	f.Position = o.position or UDim2.fromScale(0, 0)
	f.AnchorPoint = o.anchor or Vector2.zero
	f.BackgroundColor3 = o.color or HudConfig.COLOR_PANEL
	f.BackgroundTransparency = o.transparency or 0
	f.BorderSizePixel = 0
	f.ZIndex = o.zindex or 1
	f.Rotation = o.rotation or 0
	f.Parent = o.parent
	return f
end

export type LabelOptions = {
	name: string,
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	font: Font?,
	zindex: number?,
	alignX: Enum.TextXAlignment?,
	alignY: Enum.TextYAlignment?,
	minSize: number?,
	maxSize: number?,
	stroke: number?,
}

-- Scaled text with a size constraint and an optional dark outline for readability in fights.
function HudUi.label(o: LabelOptions): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = o.name
	l.Size = o.size
	l.Position = o.position or UDim2.fromScale(0, 0)
	l.AnchorPoint = o.anchor or Vector2.zero
	l.BackgroundTransparency = 1
	l.FontFace = o.font or HudUi.FONT_NUMBER
	l.Text = o.text
	l.TextColor3 = o.color or HudConfig.COLOR_BONE
	l.TextScaled = true
	l.TextXAlignment = o.alignX or Enum.TextXAlignment.Center
	l.TextYAlignment = o.alignY or Enum.TextYAlignment.Center
	l.ZIndex = o.zindex or 1
	l.Parent = o.parent
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = o.minSize or 8
	c.MaxTextSize = o.maxSize or 48
	c.Parent = l
	if o.stroke and o.stroke > 0 then
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(8, 3, 3)
		s.Thickness = o.stroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = l
	end
	return l
end

function HudUi.corner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
	return c
end

function HudUi.stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Panel background: dark translucent box with a thin blood-red border.
function HudUi.panel(o: FrameOptions): Frame
	local f = HudUi.frame(o)
	f.BackgroundTransparency = o.transparency or 0.35
	HudUi.corner(f, 0.08)
	HudUi.stroke(f, HudConfig.COLOR_BLOOD, 1, 0.3)
	return f
end

return HudUi
