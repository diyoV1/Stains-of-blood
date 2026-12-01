--!strict
-- UiEmbers: small 2D ember sparks made of tweened Frames (ParticleEmitters do not render in ScreenGuis).
-- One per menu. Falling sparks come off the title; bursts come off ignited buttons.
-- Live count is hard-capped; every tween cleans up its Frame.

local TweenService = game:GetService("TweenService")

local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local UiEmbers = {}

export type Embers = {
	step: (dt: number) -> (),
	burst: (centerScale: Vector2, halfWidthScale: number) -> (),
	destroy: () -> (),
}

local EMBER_COLORS = {
	Color3.fromRGB(255, 190, 60),
	Color3.fromRGB(255, 120, 30),
	Color3.fromRGB(230, 60, 20),
}

function UiEmbers.new(container: GuiObject, getDensity: () -> number): Embers
	local rng = Random.new()
	local live = 0
	local accumulator = 0
	local destroyed = false
	local tweens: { [Tween]: boolean } = {}

	local function spawnEmber(from: Vector2, to: Vector2, size: number, life: number)
		local f = Instance.new("Frame")
		f.Name = "Ember"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(size, size) -- thin detail: offset is fine
		f.Position = UDim2.fromScale(from.X, from.Y)
		f.BackgroundColor3 = EMBER_COLORS[rng:NextInteger(1, #EMBER_COLORS)]
		f.BorderSizePixel = 0
		f.ZIndex = 5
		f.Parent = container
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f

		live += 1
		local tween = TweenService:Create(f, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(to.X, to.Y),
			BackgroundTransparency = 1,
		})
		tweens[tween] = true
		tween.Completed:Once(function()
			tweens[tween] = nil
			live -= 1
			f:Destroy()
		end)
		tween:Play()
	end

	local embers = {} :: Embers

	function embers.step(dt: number)
		if destroyed then
			return
		end
		accumulator += dt * MenuConfig.TITLE_EMBER_RATE * getDensity()
		while accumulator >= 1 do
			accumulator -= 1
			if live < MenuConfig.TITLE_EMBER_MAX_LIVE then
				local x = rng:NextNumber(0.22, 0.78)
				local y = rng:NextNumber(0.2, 0.34)
				spawnEmber(
					Vector2.new(x, y),
					Vector2.new(x + rng:NextNumber(-0.04, 0.04), y + rng:NextNumber(0.18, 0.32)),
					rng:NextInteger(2, 4),
					rng:NextNumber(1.6, 3)
				)
			end
		end
	end

	function embers.burst(centerScale: Vector2, halfWidthScale: number)
		if destroyed then
			return
		end
		local count = math.floor(MenuConfig.BUTTON_BURST_COUNT * getDensity() + 0.5)
		for _ = 1, count do
			if live >= MenuConfig.TITLE_EMBER_MAX_LIVE + MenuConfig.BUTTON_BURST_COUNT * 2 then
				break
			end
			local x = centerScale.X + rng:NextNumber(-halfWidthScale, halfWidthScale)
			spawnEmber(
				Vector2.new(x, centerScale.Y),
				Vector2.new(x + rng:NextNumber(-0.03, 0.03), centerScale.Y - rng:NextNumber(0.08, 0.2)),
				rng:NextInteger(2, 4),
				rng:NextNumber(0.5, 1.1)
			)
		end
	end

	function embers.destroy()
		destroyed = true
		for tween in tweens do
			tween:Cancel()
		end
		tweens = {}
		for _, child in container:GetChildren() do
			if child.Name == "Ember" then
				child:Destroy()
			end
		end
		live = 0
	end

	return embers
end

return UiEmbers
