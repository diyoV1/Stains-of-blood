--!strict
-- CenterFx (screen centre): crosshair, hit marker (an X flash) and floating "+points" popups.
--   showHitMarker(isHeadshot)  X flash; a headshot is red, bigger and gets a diamond outline (shape, not just colour)
--   showPoints(amount, isHeadshot)  "+N" rises and fades; a headshot is bigger, red and carries a diamond mark
-- Both are driven by the future weapon / points steps through HudController; nothing here decides game state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local FxSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxSettings"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local CenterFx = {}

export type Instance_ = {
	showHitMarker: (isHeadshot: boolean) -> (),
	showPoints: (amount: number, isHeadshot: boolean) -> (),
	destroy: () -> (),
}

local OUTLINE = Color3.fromRGB(8, 3, 3)

local function squareBox(parent: Instance, name: string, sizeY: number, zindex: number): Frame
	local f = HudUi.frame({
		name = name,
		parent = parent,
		size = UDim2.fromScale(sizeY, sizeY),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		transparency = 1,
		zindex = zindex,
	})
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = 1
	a.DominantAxis = Enum.DominantAxis.Height
	a.Parent = f
	return f
end

function CenterFx.new(root: Frame, _ctx: HudUi.Ctx): Instance_
	-- crosshair: four ticks with a gap, and a centre dot
	local cross = squareBox(root, "Crosshair", 0.05, 3)
	local function tick(name: string, size: UDim2, position: UDim2)
		local f = HudUi.frame({
			name = name,
			parent = cross,
			size = size,
			position = position,
			anchor = Vector2.new(0.5, 0.5),
			color = HudConfig.COLOR_BONE,
			zindex = 4,
		})
		HudUi.stroke(f, OUTLINE, 1)
	end
	-- D-132: the player's crosshair colour
	local COLORS: { [string]: Color3 } = {
		Green = Color3.fromRGB(90, 255, 110),
		Cyan = Color3.fromRGB(80, 230, 255),
		Yellow = Color3.fromRGB(255, 235, 70),
		Pink = Color3.fromRGB(255, 110, 220),
	}
	local function recolor()
		local color = COLORS[MenuState.get().crosshair] or HudConfig.COLOR_BONE
		for _, f in cross:GetChildren() do
			if f:IsA("Frame") then
				f.BackgroundColor3 = color
			end
		end
	end
	MenuState.changed.connect(recolor)
	task.defer(recolor)
	tick("Up", UDim2.fromScale(0.07, 0.24), UDim2.fromScale(0.5, 0.2))
	tick("Down", UDim2.fromScale(0.07, 0.24), UDim2.fromScale(0.5, 0.8))
	tick("Left", UDim2.fromScale(0.24, 0.07), UDim2.fromScale(0.2, 0.5))
	tick("Right", UDim2.fromScale(0.24, 0.07), UDim2.fromScale(0.8, 0.5))
	tick("Dot", UDim2.fromScale(0.08, 0.08), UDim2.fromScale(0.5, 0.5))

	-- hit marker: two crossing bars (an X), plus a diamond outline for headshots
	local hit = squareBox(root, "HitMarker", 0.06, 6)
	hit.Visible = false
	local hitScale = Instance.new("UIScale")
	hitScale.Parent = hit
	local bars: { Frame } = {}
	for i, rot in { 45, -45 } do
		local bar = HudUi.frame({
			name = "Bar" .. i,
			parent = hit,
			size = UDim2.fromScale(0.78, 0.1),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			color = Color3.new(1, 1, 1),
			rotation = rot,
			zindex = 7,
		})
		HudUi.stroke(bar, OUTLINE, 1)
		bars[i] = bar
	end
	local diamond = HudUi.frame({
		name = "HeadshotDiamond",
		parent = hit,
		size = UDim2.fromScale(0.62, 0.62),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		transparency = 1,
		rotation = 45,
		zindex = 7,
	})
	local diamondStroke = HudUi.stroke(diamond, HudConfig.COLOR_BLOOD_BRIGHT, 3)
	diamond.Visible = false

	local hitTweens: { Tween } = {}
	local hitToken = 0
	local function showHitMarker(isHeadshot: boolean)
		for _, t in hitTweens do
			t:Cancel()
		end
		table.clear(hitTweens)
		hitToken += 1
		local myToken = hitToken
		local headColor = if FxSettings.colorBlind() then Color3.fromRGB(255, 160, 30) else HudConfig.COLOR_BLOOD_BRIGHT
		local color = if isHeadshot then headColor else Color3.new(1, 1, 1)
		diamondStroke.Color = headColor
		for _, bar in bars do
			bar.BackgroundColor3 = color
			bar.BackgroundTransparency = 0
		end
		diamond.Visible = isHeadshot
		diamondStroke.Transparency = 0
		hitScale.Scale = if isHeadshot then 1.45 else 1
		hit.Visible = true
		local info = TweenInfo.new(HudConfig.HITMARKER_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, bar in bars do
			table.insert(hitTweens, TweenService:Create(bar, info, { BackgroundTransparency = 1 }))
		end
		table.insert(hitTweens, TweenService:Create(diamondStroke, info, { Transparency = 1 }))
		table.insert(hitTweens, TweenService:Create(hitScale, info, { Scale = hitScale.Scale * 0.8 }))
		hitTweens[1].Completed:Once(function()
			if myToken == hitToken then
				hit.Visible = false
			end
		end)
		for _, t in hitTweens do
			t:Play()
		end
	end

	-- points popups
	local popupLayer = HudUi.frame({ name = "Popups", parent = root, transparency = 1, zindex = 8 })
	local live: { Frame } = {}
	local rng = Random.new()
	local function showPoints(amount: number, isHeadshot: boolean)
		if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
			return
		end
		while #live >= HudConfig.POPUP_MAX_LIVE do
			local oldest = table.remove(live, 1)
			if oldest then
				oldest:Destroy()
			end
		end
		local k = if isHeadshot then HudConfig.POPUP_HEADSHOT_SCALE else 1
		local startY = 0.5 - 0.06
		local startX = 0.5 + rng:NextNumber(0.03, 0.09)
		local holder = HudUi.frame({
			name = "Popup",
			parent = popupLayer,
			size = UDim2.fromScale(0.12 * k, 0.05 * k),
			position = UDim2.fromScale(startX, startY),
			anchor = Vector2.new(0, 0.5),
			transparency = 1,
			zindex = 9,
		})
		local color = if isHeadshot then HudConfig.COLOR_BLOOD_BRIGHT else HudConfig.COLOR_GOLD
		local text = HudUi.label({
			name = "Text",
			parent = holder,
			text = "+" .. HudMath.formatPoints(amount),
			size = UDim2.fromScale(if isHeadshot then 0.78 else 1, 1),
			position = UDim2.fromScale(if isHeadshot then 0.22 else 0, 0),
			color = color,
			zindex = 10,
			minSize = 12,
			maxSize = if isHeadshot then 48 else 32,
			stroke = 2,
			alignX = Enum.TextXAlignment.Left,
		})
		local stroke = text:FindFirstChildOfClass("UIStroke") :: UIStroke
		local tweens: { Tween } = {}
		local info = TweenInfo.new(HudConfig.POPUP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if isHeadshot then
			local mark = HudUi.frame({
				name = "HeadshotMark",
				parent = holder,
				size = UDim2.fromScale(0.16, 0.5),
				position = UDim2.fromScale(0.02, 0.5),
				anchor = Vector2.new(0, 0.5),
				color = HudConfig.COLOR_BLOOD_BRIGHT,
				rotation = 45,
				zindex = 10,
			})
			HudUi.stroke(mark, OUTLINE, 1)
			local a = Instance.new("UIAspectRatioConstraint")
			a.AspectRatio = 1
			a.DominantAxis = Enum.DominantAxis.Height
			a.Parent = mark
			table.insert(tweens, TweenService:Create(mark, info, { BackgroundTransparency = 1 }))
		end
		table.insert(
			tweens,
			TweenService:Create(holder, info, { Position = UDim2.fromScale(startX, startY - HudConfig.POPUP_RISE) })
		)
		table.insert(tweens, TweenService:Create(text, info, { TextTransparency = 1 }))
		table.insert(tweens, TweenService:Create(stroke, info, { Transparency = 1 }))
		table.insert(live, holder)
		tweens[1].Completed:Once(function()
			local index = table.find(live, holder)
			if index then
				table.remove(live, index)
			end
			holder:Destroy()
		end)
		for _, t in tweens do
			t:Play()
		end
	end

	return {
		showHitMarker = showHitMarker,
		showPoints = showPoints,
		destroy = function()
			for _, t in hitTweens do
				t:Cancel()
			end
			cross:Destroy()
			hit:Destroy()
			popupLayer:Destroy()
		end,
	}
end

return CenterFx
