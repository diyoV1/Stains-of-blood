--!strict
-- RoundBanner (top-right): the round number, big, in a burning style (hot UIGradient). When the number changes it
-- burns out, swaps and burns in with a small screen shake (reported through onChanged).
-- Source: ReplicatedStorage.GameState attribute "Round" (architecture/networking.md). Missing -> "—".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local RoundBanner = {}

export type Instance_ = {
	step: (dt: number) -> (),
	destroy: () -> (),
}

local POLL_INTERVAL = 0.2

local function readRound(): string
	local state = ReplicatedStorage:FindFirstChild(HudConfig.GAME_STATE_NAME)
	local value = state and state:GetAttribute(HudConfig.ROUND_ATTRIBUTE)
	if type(value) == "number" and value == value and value >= 0 and value < 1e9 then
		return tostring(math.floor(value))
	end
	return HudConfig.MISSING_TEXT
end

function RoundBanner.new(root: Frame, ctx: HudUi.Ctx, onChanged: () -> ()): Instance_
	local holder = HudUi.frame({
		name = "RoundBanner",
		parent = root,
		size = UDim2.fromScale(0.14, 0.24),
		-- D-116: round top-left (the minimap moved to the top-right)
		position = UDim2.fromScale(HudConfig.MARGIN, HudConfig.MARGIN * 1.8),
		anchor = Vector2.new(0, 0),
		transparency = 1,
		zindex = 2,
	})
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.75
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = holder

	HudUi.label({
		name = "Caption",
		parent = holder,
		text = "ROUND",
		size = UDim2.fromScale(1, 0.2),
		position = UDim2.fromScale(0, 0),
		color = HudConfig.COLOR_ASH,
		font = HudUi.FONT_DISPLAY,
		zindex = 3,
		minSize = 10,
		maxSize = 28,
		stroke = 2,
		alignX = Enum.TextXAlignment.Right,
	})

	local function numberLabel(name: string, zindex: number): TextLabel
		local l = HudUi.label({
			name = name,
			parent = holder,
			text = HudConfig.MISSING_TEXT,
			size = UDim2.fromScale(1, 0.8),
			position = UDim2.fromScale(0, 0.2),
			font = HudUi.FONT_DISPLAY,
			zindex = zindex,
			minSize = 24,
			maxSize = 160,
			alignX = Enum.TextXAlignment.Right,
		})
		local scale = Instance.new("UIScale")
		scale.Parent = l
		return l
	end

	-- glow copy behind the number (soft ember halo)
	local glow = numberLabel("Glow", 4)
	glow.TextColor3 = Color3.fromRGB(200, 35, 10)
	glow.TextTransparency = 0.45
	local glowStroke = HudUi.stroke(glow, HudConfig.COLOR_EMBER, 8, 0.7)

	local number = numberLabel("Number", 5)
	number.TextColor3 = Color3.new(1, 1, 1)
	local numberStroke = HudUi.stroke(number, Color3.fromRGB(25, 4, 2), 3, 0)
	local hot = Instance.new("UIGradient")
	hot.Rotation = 90 -- top to bottom: pale-hot core on top, dark red at the base
	hot.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 235, 160)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 110, 25)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(190, 30, 12)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 6, 6)),
	})
	hot.Offset = Vector2.new(0, 0)
	hot.Parent = number

	local numberScale = number:FindFirstChildOfClass("UIScale") :: UIScale
	local glowScale = glow:FindFirstChildOfClass("UIScale") :: UIScale

	local loops: { Tween } = {}
	if ctx.density() > 0 then
		table.insert(
			loops,
			TweenService:Create(
				hot,
				TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Offset = Vector2.new(0, 0.12) }
			)
		)
		table.insert(
			loops,
			TweenService:Create(
				glowStroke,
				TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Transparency = 0.92 }
			)
		)
		for _, t in loops do
			t:Play()
		end
	end

	local shown = HudConfig.MISSING_TEXT
	local pending: string = shown
	local token = 0 -- invalidates callbacks of an interrupted transition
	local running: { Tween } = {}
	local pollTimer = 0
	local alive = true

	local function cancelRunning()
		for _, t in running do
			t:Cancel()
		end
		table.clear(running)
	end

	local function play(target: Instance, info: TweenInfo, props: { [string]: any }): Tween
		local t = TweenService:Create(target, info, props)
		table.insert(running, t)
		t:Play()
		return t
	end

	local function setBoth(text: string)
		number.Text = text
		glow.Text = text
	end

	local function burnIn(text: string, myToken: number)
		setBoth(text)
		shown = text
		numberScale.Scale = 1.5
		glowScale.Scale = 1.5
		local info = TweenInfo.new(HudConfig.ROUND_BURN_IN, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		play(number, info, { TextTransparency = 0 })
		play(numberScale, info, { Scale = 1 })
		play(glowScale, info, { Scale = 1 })
		play(glow, info, { TextTransparency = 0.45 })
		play(numberStroke, info, { Transparency = 0 })
		if myToken == token then
			onChanged()
		end
	end

	local function transitionTo(text: string)
		cancelRunning()
		token += 1
		local myToken = token
		pending = text
		local info = TweenInfo.new(HudConfig.ROUND_BURN_OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		play(number, info, { TextTransparency = 1 })
		play(glow, info, { TextTransparency = 1 })
		play(numberStroke, info, { Transparency = 1 })
		local fade = play(numberScale, info, { Scale = 0.7 })
		play(glowScale, info, { Scale = 0.7 })
		fade.Completed:Once(function(state: Enum.PlaybackState)
			if alive and myToken == token and state == Enum.PlaybackState.Completed then
				burnIn(pending, myToken)
			end
		end)
	end

	local function poll()
		local text = readRound()
		if text ~= pending then
			transitionTo(text)
		end
	end

	-- first value appears without waiting for the poll
	do
		local first = readRound()
		if first ~= shown then
			setBoth(first)
			shown = first
			pending = first
		end
	end

	return {
		step = function(dt: number)
			pollTimer += dt
			if pollTimer >= POLL_INTERVAL then
				pollTimer = 0
				poll()
			end
		end,
		destroy = function()
			alive = false
			cancelRunning()
			for _, t in loops do
				t:Cancel()
			end
			holder:Destroy()
		end,
	}
end

return RoundBanner
