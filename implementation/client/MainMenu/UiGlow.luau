--!strict
-- UiGlow (client, D-116 UI overhaul): a soft round glow made of stacked see-through circles (Roblox has no radial
-- gradient and we use no image asset). The rings get smaller toward the centre, so the middle is brightest and the edge
-- fades out. Presentation only. Optional slow "breathing" so fire glows feel alive.

local TweenService = game:GetService("TweenService")

local UiGlow = {}

local RINGS = 16

-- Adds a glow to `parent`. position / size are Scale UDim2 values (AnchorPoint 0.5, 0.5); `strength` 0..1 is the
-- centre brightness. Returns the holder frame (destroy it to remove the glow).
function UiGlow.add(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	color: Color3,
	strength: number,
	zindex: number,
	breathe: boolean?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Glow"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = position
	holder.Size = size
	holder.BackgroundTransparency = 1
	holder.ZIndex = zindex
	holder.Active = false
	holder.Parent = parent
	-- each ring adds a little; the centre stacks all of them
	local per = 1 - (1 - math.clamp(strength, 0, 1)) ^ (1 / RINGS)
	for i = 1, RINGS do
		local s = 1 - (i - 1) / RINGS
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(s, s)
		ring.BackgroundColor3 = color
		ring.BackgroundTransparency = 1 - per
		ring.BorderSizePixel = 0
		ring.ZIndex = zindex
		ring.Parent = holder
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		-- soften the flat sides of the oval so no hard ring edges show
		local soft = Instance.new("UIGradient")
		soft.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0),
			NumberSequenceKeypoint.new(0.7, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		soft.Parent = ring
	end
	if breathe then
		local scale = Instance.new("UIScale")
		scale.Parent = holder
		TweenService:Create(
			scale,
			TweenInfo.new(2.2 + math.random() * 1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Scale = 1.08 }
		):Play()
	end
	return holder
end

return UiGlow
