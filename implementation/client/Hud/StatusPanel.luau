--!strict
-- StatusPanel (bottom-left): health bar with a smooth drain and a white "recent damage" trail, and the Blood points
-- below it. Health is read from the local Humanoid for now (PlayerStateService will replace the source later);
-- points come from the Player attribute "Points" (missing -> 0). onDamage(amount, maxHealth) is reported when
-- health drops so the damage vignette can react. Client presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local StatusPanel = {}

export type Instance_ = {
	step: (dt: number) -> (),
	destroy: () -> (),
}

local player = Players.LocalPlayer

function StatusPanel.new(root: Frame, ctx: HudUi.Ctx, onDamage: (amount: number, maxHealth: number) -> ()): Instance_
	local k = if ctx.touch then HudConfig.TOUCH_SCALE else 1
	local holder = HudUi.frame({
		name = "StatusPanel",
		parent = root,
		size = UDim2.fromScale(0.24 * k, 0.15 * k),
		position = UDim2.fromScale(HudConfig.MARGIN, 1 - HudConfig.MARGIN * 1.8),
		anchor = Vector2.new(0, 1),
		transparency = 1,
		zindex = 2,
	})

	-- health bar
	local bar = HudUi.panel({
		name = "HealthBar",
		parent = holder,
		size = UDim2.fromScale(1, 0.34),
		position = UDim2.fromScale(0, 0.02),
		transparency = 0.2,
		zindex = 3,
	})
	bar.ClipsDescendants = true
	local trail = HudUi.frame({
		name = "Trail",
		parent = bar,
		size = UDim2.fromScale(1, 1),
		color = Color3.fromRGB(245, 240, 235),
		zindex = 4,
	})
	local fill = HudUi.frame({
		name = "Fill",
		parent = bar,
		size = UDim2.fromScale(1, 1),
		color = HudConfig.COLOR_BLOOD,
		zindex = 5,
	})
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = 90
	fillGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 40)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 8, 8)),
	})
	fillGradient.Parent = fill
	local healthText = HudUi.label({
		name = "HealthText",
		parent = bar,
		text = "",
		size = UDim2.fromScale(0.3, 0.8),
		position = UDim2.fromScale(0.03, 0.1),
		zindex = 6,
		minSize = 10,
		maxSize = 26,
		stroke = 2,
		alignX = Enum.TextXAlignment.Left,
	})

	-- points
	local pointsRow = HudUi.frame({
		name = "Points",
		parent = holder,
		size = UDim2.fromScale(1, 0.5),
		position = UDim2.fromScale(0, 0.44),
		transparency = 1,
		zindex = 3,
	})
	-- small drop-shaped marker so "Blood" does not rely on colour alone
	local drop = HudUi.frame({
		name = "Drop",
		parent = pointsRow,
		size = UDim2.fromScale(0.09, 0.4),
		position = UDim2.fromScale(0.04, 0.5),
		anchor = Vector2.new(0, 0.5),
		color = HudConfig.COLOR_BLOOD_BRIGHT,
		zindex = 4,
		rotation = 45,
	})
	HudUi.corner(drop, 0.5)
	local dropAspect = Instance.new("UIAspectRatioConstraint")
	dropAspect.AspectRatio = 1
	dropAspect.DominantAxis = Enum.DominantAxis.Height
	dropAspect.Parent = drop
	local pointsLabel = HudUi.label({
		name = "PointsLabel",
		parent = pointsRow,
		text = "0",
		size = UDim2.fromScale(0.75, 1),
		position = UDim2.fromScale(0.2, 0),
		color = HudConfig.COLOR_GOLD,
		zindex = 4,
		minSize = 14,
		maxSize = 44,
		stroke = 2,
		alignX = Enum.TextXAlignment.Left,
	})
	local pointsScale = Instance.new("UIScale")
	pointsScale.Parent = pointsLabel

	local function readPoints(): number
		local v = player:GetAttribute(HudConfig.POINTS_ATTRIBUTE)
		if type(v) == "number" and v == v then
			return v
		end
		return 0
	end

	local lastPoints = readPoints()
	pointsLabel.Text = HudMath.formatPoints(lastPoints)
	local bump: Tween? = nil
	local pointsConn = player:GetAttributeChangedSignal(HudConfig.POINTS_ATTRIBUTE):Connect(function()
		local p = readPoints()
		pointsLabel.Text = HudMath.formatPoints(p)
		if p ~= lastPoints then
			if bump then
				bump:Cancel()
			end
			pointsScale.Scale = if p > lastPoints then 1.18 else 0.9
			local t = TweenService:Create(
				pointsScale,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			)
			bump = t
			t:Play()
		end
		lastPoints = p
	end)

	-- health state
	local state = HudMath.newTrail(1)
	local lastHealth: number? = nil
	local lastHumanoid: Humanoid? = nil
	local shownFill, shownTrail = -1, -1
	local shownText = ""

	local function currentHumanoid(): Humanoid?
		local character = player.Character
		return character and character:FindFirstChildOfClass("Humanoid")
	end

	local function step(dt: number)
		local humanoid = currentHumanoid()
		local health, maxHealth = 0, 100
		if humanoid then
			health, maxHealth = humanoid.Health, humanoid.MaxHealth
			if humanoid ~= lastHumanoid then
				lastHumanoid = humanoid
				lastHealth = health
				state = HudMath.newTrail(HudMath.healthFraction(health, maxHealth))
			elseif lastHealth and health < lastHealth then
				onDamage(lastHealth - health, maxHealth)
			end
			lastHealth = health
		else
			lastHumanoid = nil
			lastHealth = nil
		end

		state = HudMath.stepTrail(state, HudMath.healthFraction(health, maxHealth), dt, HudConfig.HEALTH_TRAIL)
		if state.fill ~= shownFill then
			shownFill = state.fill
			fill.Size = UDim2.fromScale(state.fill, 1)
		end
		if state.trail ~= shownTrail then
			shownTrail = state.trail
			trail.Size = UDim2.fromScale(state.trail, 1)
		end
		local text = tostring(math.ceil(math.max(health, 0)))
		if text ~= shownText then
			shownText = text
			healthText.Text = text
		end
	end

	return {
		step = step,
		destroy = function()
			pointsConn:Disconnect()
			if bump then
				bump:Cancel()
			end
			holder:Destroy()
		end,
	}
end

return StatusPanel
