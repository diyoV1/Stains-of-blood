--!strict
-- BladeSkin (D-120, client): makes the katana wear its blade skin (Cos_blade, CosmeticsConfig kind "blade").
--   BladeSkin.apply(model, itemId)   tints the blade, adds a glow, a slash trail and themed particles. Adds parts only
--                                    for a SHAPE (welded to the blade), else no parts
--                                    (the first-person viewmodel moves its own parts by CFrame), only attachments,
--                                    a Trail, a ParticleEmitter and a PointLight on the existing blade part.
--   BladeSkin.start()                skins every player's third-person katana (ThirdPersonGun sets the gun's
--                                    WeaponId attribute) and re-skins when they change blade.
-- The first-person viewmodel calls apply() itself (client/Weapon/Viewmodel). Looks only; never stats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))

local BladeSkin = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local TEX: { [string]: string } = {
	fire = FIRE,
	blood = FIRE,
	void = SMOKE,
	ash = SMOKE,
	rot = SMOKE,
	sovereign = SMOKE,
	steel = SPARKLE,
	spirit = SPARKLE,
	storm = SPARKLE,
	light = SPARKLE,
	bone = SPARKLE,
}
local STRENGTH = { COMMON = 0, RARE = 1, EPIC = 2, LEGENDARY = 3, MYTHIC = 4, INFERNAL = 5 }

-- D-138: the shape of some blades. wide = how much heavier the blade is; ghosts = two more blades beside it.
local SHAPES: { [string]: { wide: number, ghosts: number } } = {
	blade_grimcleaver = { wide = 2.4, ghosts = 0 },
	blade_devilstithe = { wide = 1.4, ghosts = 0 },
	blade_moloch = { wide = 1.7, ghosts = 0 },
	blade_triad = { wide = 1, ghosts = 2 },
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

function BladeSkin.isKatana(weaponId: any): boolean
	return type(weaponId) == "string" and string.sub(weaponId, 1, #C.KATANA_ID) == C.KATANA_ID
end

-- The blade: a part named "Blade", else the longest part (imported katana models).
local function bladeOf(model: Instance): BasePart?
	local named = model:FindFirstChild("Blade", true)
	if named and named:IsA("BasePart") then
		return named
	end
	local best: BasePart? = nil
	local bestLen = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local len = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			if len > bestLen then
				best, bestLen = d, len
			end
		end
	end
	return best
end

function BladeSkin.apply(model: Instance, itemId: any)
	local item = C.logic.get(itemId)
	if item == nil or item.kind ~= "blade" or item.colors == nil then
		return
	end
	local blade = bladeOf(model)
	if blade == nil then
		return
	end
	local old = blade:FindFirstChild("SoB_BladeSkin")
	if old then
		old:Destroy()
	end
	for _, n in { "SoB_BladeA0", "SoB_BladeA1", "SoB_BladeTrail", "SoB_BladeFx", "SoB_BladeGlow", "SoB_BladeShine" } do
		local o = blade:FindFirstChild(n)
		if o then
			o:Destroy()
		end
	end
	-- D-138 shapes: back to the plain blade first (the skin may have changed), then the new one
	for _, d in model:GetDescendants() do
		if d.Name == "SoB_BladeExtra" then
			d:Destroy()
		end
	end
	local plain = blade:GetAttribute("PlainSize")
	if typeof(plain) == "Vector3" then
		blade.Size = plain
	else
		blade:SetAttribute("PlainSize", blade.Size)
	end
	local shape = SHAPES[itemId]
	if shape then
		-- only the two short sides grow: the blade gets heavier, never longer (looks only, the reach is the same)
		local z = blade.Size
		local long = math.max(z.X, z.Y, z.Z)
		blade.Size = Vector3.new(
			if z.X == long then z.X else z.X * shape.wide,
			if z.Y == long then z.Y else z.Y * shape.wide,
			if z.Z == long then z.Z else z.Z * shape.wide
		)
	end
	local cols = item.colors :: { { number } }
	local main, second, glow = rgb(cols[1]), rgb(cols[2]), rgb(cols[3])
	local power = STRENGTH[item.rarity] or 0
	blade.Color = main
	if blade:IsA("MeshPart") then
		blade.TextureID = "" -- the imported steel texture hid the tint
	end
	-- 2026-12-07: the katana's blade is a thin sheet, so the tint alone barely reads; a Highlight colours it from
	-- every angle and gives it an outline in the skin's glow colour (adds no part, so the viewmodel is unaffected)
	local shine = Instance.new("Highlight")
	shine.Name = "SoB_BladeShine"
	shine.Adornee = blade
	shine.FillColor = main
	shine.FillTransparency = if power >= 3 then 0.15 else 0.35
	shine.OutlineColor = glow
	shine.OutlineTransparency = if power >= 1 then 0 else 0.6
	shine.DepthMode = Enum.HighlightDepthMode.Occluded
	shine.Parent = blade
	if power >= 3 then
		blade.Material = Enum.Material.Neon -- legendary and up: the whole edge glows
	end
	-- the blade's long axis
	local s = blade.Size
	local axis = if s.Z >= s.X and s.Z >= s.Y
		then Vector3.new(0, 0, s.Z / 2)
		elseif s.Y >= s.X then Vector3.new(0, s.Y / 2, 0)
		else Vector3.new(s.X / 2, 0, 0)
	if shape and shape.ghosts > 0 and model:IsA("Model") then
		-- two more blades fan out from the guard (the guard end is the one nearer the middle of the whole sword)
		local mid = blade.CFrame:PointToObjectSpace(model:GetBoundingBox().Position)
		local guard = if mid:Dot(axis) >= 0 then axis else -axis
		local side = if axis.X ~= 0 then Vector3.zAxis else Vector3.xAxis
		for _, sign in { -1, 1 } do
			local g = blade:Clone()
			g:ClearAllChildren()
			g.Name = "SoB_BladeExtra"
			g.Material = Enum.Material.Neon
			g.Color = second
			g.Transparency = 0.35
			local rel = CFrame.new(guard) * CFrame.fromAxisAngle(side, math.rad(9 * sign)) * CFrame.new(-guard)
			g.CFrame = blade.CFrame * rel
			g.Anchored = false
			local w = Instance.new("Weld")
			w.Part0 = blade
			w.Part1 = g
			w.C0 = rel
			w.Parent = g
			g.Parent = blade.Parent
			local edge = shine:Clone()
			edge.Adornee = g
			edge.FillTransparency = 0.5
			edge.Parent = g
		end
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "SoB_BladeA0"
	a0.Position = axis * 0.9
	a0.Parent = blade
	local a1 = Instance.new("Attachment")
	a1.Name = "SoB_BladeA1"
	a1.Position = -axis * 0.9
	a1.Parent = blade
	local trail = Instance.new("Trail")
	trail.Name = "SoB_BladeTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(glow, second)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 0.18 + power * 0.04
	trail.LightEmission = 1
	trail.MinLength = 0.05
	trail.Parent = blade
	if power >= 1 then
		local e = Instance.new("ParticleEmitter")
		e.Name = "SoB_BladeFx"
		e.Texture = TEX[item.theme or ""] or SPARKLE
		e.Color = ColorSequence.new(glow, main)
		e.LightEmission = if item.theme == "void" or item.theme == "rot" then 0.3 else 1
		e.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25 + power * 0.06), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.3, 1)
		e.Lifetime = NumberRange.new(0.3, 0.6)
		e.Speed = NumberRange.new(0.3, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rate = 6 + power * 7
		e.Parent = blade
		local l = Instance.new("PointLight")
		l.Name = "SoB_BladeGlow"
		l.Color = glow
		l.Range = 4 + power
		l.Brightness = 0.6 + power * 0.3
		l.Parent = blade
	end
end

local started = false
function BladeSkin.start()
	if started then
		return
	end
	started = true
	local function hook(player: Player)
		local function scan(character: Model)
			character.ChildAdded:Connect(function(child: Instance)
				task.defer(function()
					if child:IsA("Model") and BladeSkin.isKatana(child:GetAttribute("WeaponId")) then
						BladeSkin.apply(child, player:GetAttribute(C.ATTRIBUTE_PREFIX .. "blade"))
					end
				end)
			end)
		end
		if player.Character then
			scan(player.Character)
		end
		player.CharacterAdded:Connect(scan)
		player:GetAttributeChangedSignal(C.ATTRIBUTE_PREFIX .. "blade"):Connect(function()
			local char = player.Character
			if char == nil then
				return
			end
			for _, child in char:GetChildren() do
				if child:IsA("Model") and BladeSkin.isKatana(child:GetAttribute("WeaponId")) then
					BladeSkin.apply(child, player:GetAttribute(C.ATTRIBUTE_PREFIX .. "blade"))
				end
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
end

return BladeSkin
