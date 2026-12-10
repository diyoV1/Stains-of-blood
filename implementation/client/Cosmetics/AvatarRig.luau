--!strict
-- AvatarRig (D-119, client): a posed 3D copy of a player for the HOME lineup and the LOCKER preview.
--   AvatarRig.build(player, cf) -> Rig?   the player's avatar (CreateHumanoidModelFromUserIdAsync, else a copy of
--                                        their character), scripts removed, root anchored at `cf`, idle animation
--   rig.setGun(gunId?, camo?, kit?)      holds a gun model (camo painted, attachment parts on); nil = empty hands
--   rig.setAura(itemId?, stage?)         an aura from AuraFx on the rig (preview stages 1..3)
--   rig.setPlaque(info)                  the banner plaque above the head: name, title, emblem, rank, ready line
--   rig.destroy()
-- Client-only presentation; nothing here is replicated. Built in Workspace (particles do not draw in ViewportFrames).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits"))
local CamoPaint = require(Shared:WaitForChild("CamoPaint"))
local Banner = require(Shared:WaitForChild("BannerConfig"))
local C = require(Shared:WaitForChild("CosmeticsConfig"))
local AuraFx = require(script.Parent:WaitForChild("AuraFx"))
local BladeSkin = require(script.Parent:WaitForChild("BladeSkin"))

local AvatarRig = {}

local IDLE_R15 = "rbxassetid://507766388" -- Roblox's default R15 idle (standard Animate asset)

export type PlaqueInfo = {
	name: string,
	title: string?,
	emblem: string?,
	rank: number?,
	prestige: number?, -- D-134
	banner: number?,
	ready: string?, -- "READY ✔" / "not ready" / nil
	leader: boolean?,
}

export type Rig = {
	model: Model,
	setGun: (gunId: string?, camo: number?, kit: { string }?, bladeSkin: string?) -> (),
	setAura: (itemId: string?, stage: number?) -> (),
	setPlaque: (info: PlaqueInfo?) -> (),
	destroy: () -> (),
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function strip(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ForceField") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
end

local function copyOf(player: Player): Model?
	-- D-120: always an R15 body (from the player's own avatar description) so the idle animation and the two-handed
	-- gun pose work; the old R6 copies stood stiff and looked goofy
	local ok, m = pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not (ok and typeof(m) == "Instance") then
		ok, m = pcall(function()
			return Players:CreateHumanoidModelFromUserIdAsync(player.UserId)
		end)
	end
	if ok and typeof(m) == "Instance" and (m :: Instance):IsA("Model") then
		return m :: Model
	end
	local char = player.Character
	if char then
		local was = char.Archivable
		char.Archivable = true
		local c = char:Clone()
		char.Archivable = was
		return c
	end
	return nil
end

function AvatarRig.build(player: Player, cf: CFrame, parent: Instance): Rig?
	local model = copyOf(player)
	if model == nil then
		return nil
	end
	local m = model :: Model
	m.Name = "Rig_" .. player.Name
	strip(m)
	local hum = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum == nil or root == nil then
		m:Destroy()
		return nil
	end
	local humanoid = hum :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	local rootPart = root :: BasePart
	rootPart.Anchored = true
	m:PivotTo(cf)
	m.Parent = parent
	-- idle (R15 only; R6 just stands)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = humanoid
		local anim = Instance.new("Animation")
		anim.AnimationId = IDLE_R15
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			track:Play(0)
		end
	end

	local gun: Model? = nil
	local aura: AuraFx.Handle? = nil
	local plaque: BillboardGui? = nil

	local rig: Rig
	rig = {
		model = m,
		setGun = function(gunId: string?, camo: number?, kit: { string }?, bladeSkin: string?)
			if gun then
				(gun :: Model):Destroy()
				gun = nil
			end
			if gunId == nil then
				for _, old in humanoid:GetChildren() do
					if old:IsA("IKControl") then
						old:Destroy()
					end
				end
				return
			end
			local hand = m:FindFirstChild("RightHand") or m:FindFirstChild("Right Arm")
			if hand == nil or not hand:IsA("BasePart") then
				return
			end
			local ok, built = pcall(WeaponModels.build, gunId)
			if not ok or typeof(built) ~= "Instance" then
				return
			end
			local g = built :: Model
			if camo and camo > 0 then
				pcall(CamoPaint.apply, g, camo)
			end
			if kit and #kit > 0 then
				pcall(WeaponKits.addVisuals, g, kit)
			end
			if bladeSkin and BladeSkin.isKatana(gunId) then
				BladeSkin.apply(g, bladeSkin)
			end
			for _, d in g:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
				elseif d:IsA("LuaSourceContainer") then
					d:Destroy()
				end
			end
			-- D-120: R15 = a two-handed low-ready hold. The gun is welded in front of the chest, barrel down and across
			-- the body; IKControls pull each hand onto the gun's GripR / GripL points (the idle animation keeps playing).
			-- R6 fallback: the old one-hand hold.
			local torso = m:FindFirstChild("UpperTorso")
			local h = hand :: BasePart
			local anchorPart: BasePart = h
			if torso and torso:IsA("BasePart") and BladeSkin.isKatana(gunId) then
				-- 2026-12-07: a sword held like a gun points at the camera and its thin blade shows as a line. Raise it
				-- up and out to the right, flat side to the front (the katana's blade runs along -Z, its flat face
				-- along X), and put the hilt (GripR) in the right hand's reach.
				anchorPart = torso
				local tc = torso.CFrame
				local tip = (tc.UpVector * 0.85 + tc.RightVector * 0.5).Unit
				local zAxis = -tip
				local xAxis = tc.LookVector
				local yAxis = zAxis:Cross(xAxis)
				g:PivotTo(CFrame.fromMatrix(tc.Position, xAxis, yAxis, zAxis))
				local grip = g.PrimaryPart and g.PrimaryPart:FindFirstChild("GripR")
				local at = if grip and grip:IsA("Attachment") then grip.WorldPosition else g:GetPivot().Position
				local hold = (tc * CFrame.new(1.15, -0.35, -0.45)).Position
				g:PivotTo(g:GetPivot() + (hold - at))
			elseif torso and torso:IsA("BasePart") then
				anchorPart = torso
				local _, size = g:GetBoundingBox()
				local reach = math.clamp(size.Z * 0.35, 0.6, 1.3)
				g:PivotTo(
					torso.CFrame
						* CFrame.new(0.35, -0.55, -0.75 - reach * 0.4)
						* CFrame.Angles(math.rad(-28), math.rad(32), math.rad(-8))
				)
			else
				local _, size = g:GetBoundingBox()
				g:PivotTo(h.CFrame * CFrame.new(0, -0.2, -size.Z * 0.3) * CFrame.Angles(math.rad(-75), 0, 0))
			end
			for _, d in g:GetDescendants() do
				if d:IsA("BasePart") then
					local w = Instance.new("WeldConstraint")
					w.Part0 = anchorPart
					w.Part1 = d
					w.Parent = d
				end
			end
			for _, old in humanoid:GetChildren() do
				if old:IsA("IKControl") then
					old:Destroy()
				end
			end
			local handle = g.PrimaryPart or g:FindFirstChild("Handle")
			if anchorPart ~= h and handle then
				for _, side in { "R", "L" } do
					local grip = handle:FindFirstChild("Grip" .. side)
					local handPart = m:FindFirstChild(if side == "R" then "RightHand" else "LeftHand")
					local upper = m:FindFirstChild(if side == "R" then "RightUpperArm" else "LeftUpperArm")
					if grip and grip:IsA("Attachment") and handPart and upper then
						local ik = Instance.new("IKControl")
						ik.Name = "Hold" .. side
						ik.Type = Enum.IKControlType.Position
						ik.ChainRoot = upper :: Instance
						ik.EndEffector = handPart :: Instance
						ik.Target = grip
						ik.Weight = 1
						ik.Parent = humanoid
					end
				end
			end
			g.Parent = m
			gun = g
		end,
		setAura = function(itemId: string?, stage: number?)
			if aura then
				(aura :: AuraFx.Handle).destroy()
				aura = nil
			end
			if itemId then
				aura = AuraFx.attach(m, itemId, stage)
			end
		end,
		setPlaque = function(info: PlaqueInfo?)
			if plaque then
				(plaque :: BillboardGui):Destroy()
				plaque = nil
			end
			if info == nil then
				return
			end
			local head = m:FindFirstChild("Head")
			local b = Instance.new("BillboardGui")
			b.Name = "Plaque"
			b.Adornee = if head and head:IsA("BasePart") then head else rootPart
			b.Size = UDim2.fromScale(5.5, 2.2)
			b.StudsOffset = Vector3.new(0, 2.6, 0)
			b.AlwaysOnTop = false -- on top would draw in the 2D layer, under the menu ScreenGuis
			b.LightInfluence = 0
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 0.72)
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			frame.Parent = b
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.12, 0)
			corner.Parent = frame
			local banner = Banner.logic.get(info.banner or Banner.config.DEFAULT)
				or Banner.logic.get(Banner.config.DEFAULT)
			local grad = Instance.new("UIGradient")
			if banner then
				local stops = {}
				for i, c in banner.colors do
					table.insert(stops, ColorSequenceKeypoint.new((i - 1) / math.max(#banner.colors - 1, 1), rgb(c)))
				end
				grad.Color = ColorSequence.new(stops)
				grad.Rotation = banner.rotation
				local stroke = Instance.new("UIStroke")
				stroke.Color = rgb(banner.rim)
				stroke.Thickness = 2
				stroke.Parent = frame
			end
			grad.Parent = frame
			local function line(text: string, y: number, h: number, color: Color3, font: Enum.Font)
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.Position = UDim2.fromScale(0.04, y)
				l.Size = UDim2.fromScale(0.92, h)
				l.Text = text
				l.TextScaled = true
				l.Font = font
				l.TextColor3 = color
				l.TextStrokeTransparency = 0.3
				l.Parent = frame
			end
			local name = (if info.leader then "★ " else "")
				.. info.name
				.. (if info.emblem then "  " .. info.emblem else "")
			line(name, 0.06, 0.42, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
			local sub = (info.title or "")
				.. (
					if info.rank
						then "  ·  " .. (if info.prestige and info.prestige > 0
							then "★" .. info.prestige .. " "
							else "") .. "RANK " .. info.rank
						else ""
				)
			line(sub, 0.52, 0.36, Color3.fromRGB(235, 220, 200), Enum.Font.GothamBold)
			if info.ready then
				local r = Instance.new("TextLabel")
				r.BackgroundTransparency = 1
				r.Position = UDim2.fromScale(0.1, 0.76)
				r.Size = UDim2.fromScale(0.8, 0.24)
				r.Text = info.ready
				r.TextScaled = true
				r.Font = Enum.Font.GothamBold
				r.TextColor3 = if string.find(info.ready, "READY") == 1
					then Color3.fromRGB(255, 140, 50)
					else Color3.fromRGB(170, 160, 155)
				r.TextStrokeTransparency = 0.3
				r.Parent = b
			end
			b.Parent = m
			plaque = b
		end,
		destroy = function()
			if aura then
				(aura :: AuraFx.Handle).destroy()
			end
			m:Destroy()
		end,
	}
	return rig
end

-- D-120: the camo index and attachment ids `player` wears on `gunId` (replicated attributes).
function AvatarRig.gunLook(player: Player, gunId: string): (number, { string })
	local camo = 0
	local raw = player:GetAttribute("Camos")
	if type(raw) == "string" then
		local ok, map = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		if ok and type(map) == "table" and type(map[gunId]) == "number" then
			camo = map[gunId]
		end
	end
	return camo, WeaponKits.kitOf(player, gunId)
end

-- The look a player wears, read from their replicated attributes (D-118 / D-119).
function AvatarRig.dressFromPlayer(rig: Rig, player: Player, ready: string?, leader: boolean?)
	local function attr(k: string): any
		return player:GetAttribute(k)
	end
	local title = C.logic.get(attr(C.ATTRIBUTE_PREFIX .. "title"))
	local emblem = C.logic.get(attr(C.ATTRIBUTE_PREFIX .. "emblem"))
	rig.setAura(attr(C.ATTRIBUTE_PREFIX .. "aura"), 1)
	local gunId = attr(C.MAIN_GUN_ATTRIBUTE)
	if type(gunId) == "string" then
		local camo = 0
		local raw = attr("Camos")
		if type(raw) == "string" then
			local ok, map = pcall(function()
				return game:GetService("HttpService"):JSONDecode(raw)
			end)
			if ok and type(map) == "table" and type(map[gunId]) == "number" then
				camo = map[gunId]
			end
		end
		rig.setGun(gunId, camo, WeaponKits.kitOf(player, gunId), attr(C.ATTRIBUTE_PREFIX .. "blade"))
	end
	local rank = attr("Rank")
	rig.setPlaque({
		name = player.DisplayName,
		title = if title then title.name else nil,
		emblem = if emblem then emblem.glyph else nil,
		rank = if type(rank) == "number" then rank else nil,
		prestige = attr("Life_Prestige"),
		banner = attr(Banner.config.ATTRIBUTE),
		ready = ready,
		leader = leader,
	})
end

return AvatarRig
