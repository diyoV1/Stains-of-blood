--!strict
-- ButtonFx: builds a menu button and its three looks.
--   idle     = dark charred face, ash text, faint red edge
--   ignited  = mouse hover OR gamepad selection: orange glow, ember burst, slight grow, whoosh
--   pressed  = bright flash, shrink back, thud
-- Touch taps raise MouseEnter/MouseButton1Down too, so phones get the same feedback.

local TweenService = game:GetService("TweenService")

local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local ButtonFx = {}

export type Deps = {
	play: (name: string) -> (),
	burst: (centerScale: Vector2, halfWidthScale: number) -> (),
	container: GuiObject, -- full-screen frame the embers live in (used to convert positions)
}

local FONT = Font.fromEnum(Enum.Font.Creepster) -- built-in face, original horror look

local function selectionImage(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_FLASH
	stroke.Thickness = 3
	stroke.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f
	return f
end

function ButtonFx.create(parent: Instance, text: string, size: UDim2, layoutOrder: number, deps: Deps): TextButton
	local button = Instance.new("TextButton")
	button.Name = text .. "Button"
	button.Size = size
	button.LayoutOrder = layoutOrder
	button.AutoButtonColor = false
	button.Selectable = true
	button.SelectionImageObject = selectionImage()
	button.BackgroundColor3 = MenuConfig.COLOR_CHAR
	button.BackgroundTransparency = 0.15
	button.BorderSizePixel = 0
	button.FontFace = FONT
	button.Text = text
	button.TextScaled = true
	button.TextColor3 = MenuConfig.COLOR_ASH
	button.TextStrokeColor3 = MenuConfig.COLOR_EMBER
	button.TextStrokeTransparency = 1
	button.ZIndex = 10
	button.Parent = parent

	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = 14
	limit.MaxTextSize = 56
	limit.Parent = button
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local active: { [Instance]: Tween } = {}
	local function tween(obj: Instance, time: number, props: { [string]: any })
		local old = active[obj]
		if old then
			old:Cancel()
		end
		local t = TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
		active[obj] = t
		t:Play()
	end

	local ignited = false
	local pressed = false

	local function look()
		if pressed then
			return
		end
		if ignited then
			tween(button, 0.15, {
				BackgroundColor3 = if button:GetAttribute("Primary") == true
					then Color3.fromRGB(178, 24, 10)
					else Color3.fromRGB(70, 26, 12),
				TextColor3 = MenuConfig.COLOR_FLASH,
				TextStrokeTransparency = 0.55,
			})
			tween(stroke, 0.15, { Color = MenuConfig.COLOR_EMBER, Thickness = 4 })
			tween(scale, 0.15, { Scale = 1.07 })
		else
			-- D-116: a "Primary" button (PLAY) rests blood red with white text
			local primary = button:GetAttribute("Primary") == true
			tween(button, 0.25, {
				BackgroundColor3 = if primary then Color3.fromRGB(128, 14, 8) else MenuConfig.COLOR_CHAR,
				TextColor3 = if primary then Color3.new(1, 1, 1) else MenuConfig.COLOR_ASH,
				TextStrokeTransparency = 1,
			})
			tween(stroke, 0.25, { Color = MenuConfig.COLOR_BLOOD, Thickness = 2 })
			tween(scale, 0.25, { Scale = 1 })
		end
	end

	local function burst()
		local c = deps.container
		if c.AbsoluteSize.X <= 0 or c.AbsoluteSize.Y <= 0 then
			return
		end
		local center = button.AbsolutePosition + button.AbsoluteSize * 0.5 - c.AbsolutePosition
		local top = (center.Y - button.AbsoluteSize.Y * 0.5) / c.AbsoluteSize.Y
		deps.burst(Vector2.new(center.X / c.AbsoluteSize.X, top), (button.AbsoluteSize.X * 0.4) / c.AbsoluteSize.X)
	end

	local function setIgnited(on: boolean)
		if on == ignited then
			return
		end
		ignited = on
		if on then
			deps.play("whoosh")
			burst()
		end
		look()
	end

	button.MouseEnter:Connect(function()
		setIgnited(true)
	end)
	button.MouseLeave:Connect(function()
		setIgnited(false)
	end)
	button.SelectionGained:Connect(function()
		setIgnited(true)
	end)
	button.SelectionLost:Connect(function()
		setIgnited(false)
	end)

	button:GetAttributeChangedSignal("Primary"):Connect(look)

	button.MouseButton1Down:Connect(function()
		pressed = true
		deps.play("thud")
		tween(button, 0.05, { BackgroundColor3 = MenuConfig.COLOR_EMBER, TextColor3 = Color3.new(1, 1, 1) })
		tween(scale, 0.08, { Scale = 0.94 })
	end)
	local function release()
		if not pressed then
			return
		end
		pressed = false
		look()
	end
	button.MouseButton1Up:Connect(release)
	button.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Gamepad1
		then
			release()
		end
	end)
	-- gamepad A press activates without MouseButton1Down: give it the same thud and flash
	button.Activated:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			deps.play("thud")
			tween(scale, 0.06, { Scale = 0.94 })
			task.delay(0.1, look)
		end
	end)

	return button
end

return ButtonFx
