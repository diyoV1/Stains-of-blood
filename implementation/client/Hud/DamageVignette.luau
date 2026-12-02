--!strict
-- DamageVignette: red blood tint at the screen edges that flashes when health drops. Strength comes from
-- HudMath.damageIntensity (bigger hit -> stronger and longer), then fades out. Lives in the full-bleed overlay gui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))
local FxSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxSettings"))

-- Run item 8: a light screen-edge blood splatter when a zombie hits the player (a few irregular dark-red blobs near the
-- edges, faded out). Off with "Blood & effects" = Off; fewer / smaller on Reduced. Pooled frames, no textures.
local SPLAT_POOL = 8
local SPLAT_FADE = 1.6
local random = Random.new()
local DamageVignette = {}

export type Instance_ = {
	hit: (damage: number, maxHealth: number) -> (),
	destroy: () -> (),
}

function DamageVignette.new(overlay: Frame): Instance_
	local edges: { Frame } = {}
	-- gradient rotation: 0 = left to right, 90 = top to bottom (dark/opaque end first)
	local function edge(name: string, size: UDim2, position: UDim2, anchor: Vector2, rotation: number)
		local f = HudUi.frame({
			name = name,
			parent = overlay,
			size = size,
			position = position,
			anchor = anchor,
			color = Color3.fromRGB(150, 6, 6),
			transparency = 1,
			zindex = 20,
		})
		local g = Instance.new("UIGradient")
		g.Rotation = rotation
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = f
		table.insert(edges, f)
	end
	edge("Left", UDim2.fromScale(0.28, 1), UDim2.fromScale(0, 0), Vector2.zero, 0)
	edge("Right", UDim2.fromScale(0.28, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180)
	edge("Top", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 0), Vector2.zero, 90)
	edge("Bottom", UDim2.fromScale(1, 0.34), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270)

	local tweens: { Tween } = {}
	local splats: { Frame } = {}
	for i = 1, SPLAT_POOL do
		local f = HudUi.frame({
			name = "Splat" .. i,
			parent = overlay,
			size = UDim2.fromScale(0.08, 0.08),
			position = UDim2.fromScale(0, 0),
			anchor = Vector2.new(0.5, 0.5),
			color = Color3.fromRGB(110, 6, 6),
			transparency = 1,
			zindex = 21,
		})
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1.4
		ratio.Parent = f
		table.insert(splats, f)
	end
	local nextSplat = 1
	local function splatter(intensity: number)
		local blood = FxSettings.blood()
		if blood == "Off" then
			return
		end
		local count = math.clamp(math.round((if blood == "Full" then 4 else 2) * (0.5 + intensity)), 1, SPLAT_POOL)
		for _ = 1, count do
			local f = splats[nextSplat]
			nextSplat = nextSplat % SPLAT_POOL + 1
			-- somewhere along an edge band (never the centre of the screen)
			local side = random:NextInteger(1, 4)
			local along = random:NextNumber(0.1, 0.9)
			local depth = random:NextNumber(0.02, 0.12)
			local x = if side == 1 then depth elseif side == 2 then 1 - depth else along
			local y = if side == 3 then depth elseif side == 4 then 1 - depth else along
			f.Position = UDim2.fromScale(x, y)
			local size = random:NextNumber(0.05, 0.12) * (if blood == "Full" then 1.2 else 0.8)
			f.Size = UDim2.fromScale(size, size)
			f.Rotation = random:NextNumber(0, 360)
			f.BackgroundTransparency = 0.25
			local t = TweenService:Create(
				f,
				TweenInfo.new(SPLAT_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ BackgroundTransparency = 1 }
			)
			-- (not added to `tweens`: a new hit must not freeze an old blob half-faded)
			t:Play()
		end
	end

	local function hit(damage: number, maxHealth: number)
		local intensity = HudMath.damageIntensity(
			damage,
			maxHealth,
			HudConfig.VIGNETTE_MIN_INTENSITY,
			HudConfig.VIGNETTE_FULL_AT_FRACTION
		)
		if intensity <= 0 then
			return
		end
		for _, t in tweens do
			t:Cancel()
		end
		table.clear(tweens)
		local startTransparency = 1 - HudConfig.VIGNETTE_MAX_OPACITY * intensity
		local info = TweenInfo.new(
			HudConfig.VIGNETTE_FADE_TIME * (0.5 + 0.5 * intensity),
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		)
		splatter(intensity)
		for _, f in edges do
			f.BackgroundTransparency = startTransparency
			local t = TweenService:Create(f, info, { BackgroundTransparency = 1 })
			table.insert(tweens, t)
			t:Play()
		end
	end

	return {
		hit = hit,
		destroy = function()
			for _, t in tweens do
				t:Cancel()
			end
			for _, f in edges do
				f:Destroy()
			end
		end,
	}
end

return DamageVignette
