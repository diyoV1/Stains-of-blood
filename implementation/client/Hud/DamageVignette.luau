--!strict
-- DamageVignette: red blood tint at the screen edges that flashes when health drops. Strength comes from
-- HudMath.damageIntensity (bigger hit -> stronger and longer), then fades out. Lives in the full-bleed overlay gui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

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
