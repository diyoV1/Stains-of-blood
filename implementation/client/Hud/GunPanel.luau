--!strict
-- GunPanel (bottom-right): a simple original gun silhouette (Frames only, no image assets), the weapon name and
-- the ammo as "mag / reserve". Reads Player attributes WeaponName, AmmoMag, AmmoReserve (WeaponService comes later);
-- missing -> "—". At or below 25% of the magazine the mag number turns red, pulses and a LOW / EMPTY tag appears
-- (so the warning is not colour-only). Magazine capacity: attribute AmmoMagMax if present, otherwise the highest
-- mag value seen for the current weapon name.
-- On touch devices the panel is smaller and sits at the very bottom so the movement buttons fit above it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local GunPanel = {}

export type Instance_ = {
	destroy: () -> (),
}

local player = Players.LocalPlayer
local DARK = Color3.fromRGB(24, 18, 16)

local function number(name: string): number?
	local v = player:GetAttribute(name)
	if type(v) == "number" and v == v and v >= 0 and v < 1e9 then
		return math.floor(v)
	end
	return nil
end

local function buildSilhouette(parent: Instance)
	local box = HudUi.frame({
		name = "Silhouette",
		parent = parent,
		size = UDim2.fromScale(0.46, 0.62),
		position = UDim2.fromScale(0.03, 0.3),
		transparency = 1,
		zindex = 4,
	})
	local function part(name: string, size: UDim2, position: UDim2, rotation: number?)
		local f = HudUi.frame({
			name = name,
			parent = box,
			size = size,
			position = position,
			color = DARK,
			rotation = rotation,
			zindex = 5,
		})
		HudUi.stroke(f, HudConfig.COLOR_ASH, 1, 0.2)
		HudUi.corner(f, 0.12)
		return f
	end
	part("Barrel", UDim2.fromScale(0.42, 0.1), UDim2.fromScale(0.58, 0.2))
	part("Body", UDim2.fromScale(0.5, 0.24), UDim2.fromScale(0.16, 0.14))
	part("Stock", UDim2.fromScale(0.22, 0.18), UDim2.fromScale(0, 0.2))
	part("Grip", UDim2.fromScale(0.1, 0.34), UDim2.fromScale(0.24, 0.36), 14)
	part("Mag", UDim2.fromScale(0.1, 0.4), UDim2.fromScale(0.42, 0.36), -8)
	part("Sight", UDim2.fromScale(0.08, 0.07), UDim2.fromScale(0.5, 0.07))
end

function GunPanel.new(root: Frame, ctx: HudUi.Ctx): Instance_
	local k = if ctx.touch then HudConfig.TOUCH_SCALE else 1
	local holder = HudUi.panel({
		name = "GunPanel",
		parent = root,
		size = UDim2.fromScale(0.23 * k, 0.15 * k),
		position = UDim2.fromScale(1 - HudConfig.MARGIN, 1 - HudConfig.MARGIN * 1.8),
		anchor = Vector2.new(1, 1),
		transparency = 0.3,
		zindex = 2,
	})
	buildSilhouette(holder)

	local nameLabel = HudUi.label({
		name = "WeaponName",
		parent = holder,
		text = HudConfig.MISSING_TEXT,
		size = UDim2.fromScale(0.46, 0.26),
		position = UDim2.fromScale(0.5, 0.06),
		color = HudConfig.COLOR_ASH,
		zindex = 4,
		minSize = 9,
		maxSize = 22,
		stroke = 1,
		alignX = Enum.TextXAlignment.Left,
	})
	local magLabel = HudUi.label({
		name = "AmmoMag",
		parent = holder,
		text = HudConfig.MISSING_TEXT,
		size = UDim2.fromScale(0.26, 0.5),
		position = UDim2.fromScale(0.5, 0.34),
		zindex = 4,
		minSize = 14,
		maxSize = 52,
		stroke = 2,
		alignX = Enum.TextXAlignment.Right,
	})
	local magScale = Instance.new("UIScale")
	magScale.Parent = magLabel
	local reserveLabel = HudUi.label({
		name = "AmmoReserve",
		parent = holder,
		text = "/ " .. HudConfig.MISSING_TEXT,
		size = UDim2.fromScale(0.22, 0.32),
		position = UDim2.fromScale(0.77, 0.44),
		color = HudConfig.COLOR_ASH,
		zindex = 4,
		minSize = 10,
		maxSize = 30,
		stroke = 1,
		alignX = Enum.TextXAlignment.Left,
	})
	local lowTag = HudUi.label({
		name = "LowTag",
		parent = holder,
		text = "LOW",
		size = UDim2.fromScale(0.3, 0.2),
		position = UDim2.fromScale(0.5, 0.78),
		color = HudConfig.COLOR_BLOOD_BRIGHT,
		font = HudUi.FONT_DISPLAY,
		zindex = 4,
		minSize = 9,
		maxSize = 22,
		stroke = 1,
		alignX = Enum.TextXAlignment.Left,
	})
	lowTag.Visible = false

	local pulse = TweenService:Create(
		magScale,
		TweenInfo.new(HudConfig.LOW_AMMO_PULSE_TIME, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Scale = 1.18 }
	)
	local pulsing = false
	local function setLow(low: boolean)
		if low == pulsing then
			return
		end
		pulsing = low
		if low then
			pulse:Play()
		else
			pulse:Cancel()
			magScale.Scale = 1
		end
	end

	local magSeen: { [string]: number } = {}

	local function refresh()
		local weapon = player:GetAttribute(HudConfig.WEAPON_NAME_ATTRIBUTE)
		local mag = number(HudConfig.AMMO_MAG_ATTRIBUTE)
		local reserve = number(HudConfig.AMMO_RESERVE_ATTRIBUTE)
		local weaponKey = if type(weapon) == "string" then weapon else ""

		nameLabel.Text = if type(weapon) == "string" and weapon ~= "" then weapon else HudConfig.MISSING_TEXT
		-- run item 5: original maker under the gun's name ("HARROW SMG | ASHGROVE ARMS")
		local id = player:GetAttribute("WeaponId")
		local def = if type(id) == "string" then WeaponConfig.get(id) else nil
		local maker = def and (WeaponConfig.MAKERS :: any)[def.MAKER]
		if maker and nameLabel.Text ~= HudConfig.MISSING_TEXT then
			nameLabel.Text = string.upper(nameLabel.Text) .. "  |  " .. string.upper(maker.name)
		end
		magLabel.Text = if mag then tostring(mag) else HudConfig.MISSING_TEXT
		reserveLabel.Text = "/ " .. (if reserve then tostring(reserve) else HudConfig.MISSING_TEXT)

		local magMax = number(HudConfig.AMMO_MAG_MAX_ATTRIBUTE)
		if mag then
			magSeen[weaponKey] = math.max(magSeen[weaponKey] or 0, mag)
		end
		if not magMax then
			magMax = magSeen[weaponKey]
		end

		local low = mag ~= nil and HudMath.isLowAmmo(mag, magMax, HudConfig.LOW_AMMO_FRACTION)
		magLabel.TextColor3 = if low then HudConfig.COLOR_BLOOD_BRIGHT else HudConfig.COLOR_BONE
		lowTag.Visible = low
		lowTag.Text = if mag == 0 then "EMPTY" else "LOW"
		setLow(low)
	end

	local conns: { RBXScriptConnection } = {}
	for _, attr in
		{
			HudConfig.WEAPON_NAME_ATTRIBUTE,
			HudConfig.AMMO_MAG_ATTRIBUTE,
			HudConfig.AMMO_RESERVE_ATTRIBUTE,
			HudConfig.AMMO_MAG_MAX_ATTRIBUTE,
		}
	do
		table.insert(conns, player:GetAttributeChangedSignal(attr):Connect(refresh))
	end
	refresh()

	return {
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			pulse:Cancel()
			holder:Destroy()
		end,
	}
end

return GunPanel
