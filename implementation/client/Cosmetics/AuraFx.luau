--!strict
-- AuraFx (D-118, client): every player's kill aura (Player attribute Cos_aura, CosmeticsService), built locally on
-- their character's root from CosmeticsConfig colours with Roblox's built-in particle textures. Three stages:
--   1 idle     faint wisps + sparks at the feet, a dim light
--   2 streak   5+ quick kills (attributes Streak / StreakAt from ComboService): taller, faster, a glowing ground ring
--   3 pressure 10+ streak: a shock ring rolls out once, dust kicks up, a low rumble; the wearer's camera shakes a bit
-- Density follows the graphics setting (FxSettings) and is halved in PvP so an aura never hides a player.
-- AuraFx.attach(model, itemId, stage) puts an aura on any model (the LOCKER preview). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("CosmeticsConfig"))
local ComboConfig = require(Shared:WaitForChild("ComboConfig"))
local FxSettings = require(Shared:WaitForChild("FxSettings"))
local AuraExtras = require(script.Parent:WaitForChild("AuraExtras"))

local AuraFx = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local RUMBLE = "rbxasset://sounds/collide.wav" -- built-in placeholder until our own sound is uploaded

-- theme -> main particle texture
local TEXTURE: { [string]: string } = {
	fire = FIRE,
	blood = FIRE,
	void = SMOKE,
	ash = SMOKE,
	sovereign = SMOKE,
	storm = SPARKLE,
	spirit = SPARKLE,
	-- D-120 codex themes
	bone = SPARKLE,
	steel = SMOKE,
	rot = SMOKE,
	light = SPARKLE,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

export type Handle = { setStage: (number) -> (), destroy: () -> () }

local function pvpScale(): number
	return if ReplicatedStorage:GetAttribute("GameMode") == "Deathmatch" then 0.5 else 1
end

-- Builds an aura on `root` (a BasePart at the character's middle). Returns a handle, or nil for an unknown item.
local function build(root: BasePart, itemId: string, shakeCamera: boolean): Handle?
	local item = C.logic.get(itemId)
	if item == nil or item.kind ~= "aura" or item.colors == nil then
		return nil
	end
	local cols = item.colors :: { { number } }
	local main, second, glow = rgb(cols[1]), rgb(cols[2]), rgb(cols[3])
	local tex = TEXTURE[item.theme or ""] or SMOKE
	local legendary = item.rarity == "LEGENDARY" or item.rarity == "MYTHIC" or item.rarity == "INFERNAL"
	local strong = legendary or item.rarity == "EPIC"

	local folder = Instance.new("Folder")
	folder.Name = "SoB_Aura"
	local feet = Instance.new("Attachment")
	feet.Name = "AuraFeet"
	feet.Position = Vector3.new(0, -2.6, 0)
	feet.Parent = root

	local wisp = Instance.new("ParticleEmitter")
	wisp.Texture = tex
	wisp.Color = ColorSequence.new(main, second)
	wisp.LightEmission = if item.theme == "void" or item.theme == "sovereign" then 0.2 else 0.8
	wisp.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.2) })
	wisp.Lifetime = NumberRange.new(0.8, 1.4)
	wisp.Speed = NumberRange.new(2, 4)
	wisp.SpreadAngle = Vector2.new(25, 25)
	wisp.Rotation = NumberRange.new(0, 360)
	wisp.RotSpeed = NumberRange.new(-60, 60)
	wisp.EmissionDirection = Enum.NormalId.Top
	wisp.Shape = Enum.ParticleEmitterShape.Disc
	wisp.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	wisp.Parent = feet
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = SPARKLE
	spark.Color = ColorSequence.new(glow)
	spark.LightEmission = 1
	spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	spark.Lifetime = NumberRange.new(0.6, 1.2)
	spark.Speed = NumberRange.new(3, 7)
	spark.SpreadAngle = Vector2.new(40, 40)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.Parent = feet
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 8
	light.Shadows = false
	light.Parent = root
	-- ground ring (stage 2+), a flat neon cylinder that follows the root
	local ring = Instance.new("Part")
	ring.Name = "AuraRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = glow
	ring.Transparency = 1
	ring.Anchored = false
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Massless = true
	ring.CastShadow = false
	ring.Size = Vector3.new(0.1, 6, 6)
	ring.CFrame = root.CFrame * CFrame.new(0, -2.9, 0) * CFrame.Angles(0, 0, math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ring
	weld.Parent = ring
	ring.Parent = folder
	folder.Parent = root

	-- D-120: EPIC and up also burn up the whole body (a tall column hugging the torso), so the aura reads at a glance
	local column: ParticleEmitter? = nil
	if strong then
		local c = Instance.new("ParticleEmitter")
		c.Texture = tex
		c.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, glow),
			ColorSequenceKeypoint.new(0.5, main),
			ColorSequenceKeypoint.new(1, second),
		})
		c.LightEmission = if item.theme == "void" or item.theme == "rot" or item.theme == "sovereign" then 0.3 else 0.9
		c.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(0.3, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		c.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0.3) })
		c.Lifetime = NumberRange.new(0.5, 0.9)
		c.Speed = NumberRange.new(4, 7)
		c.SpreadAngle = Vector2.new(8, 8)
		c.Rotation = NumberRange.new(0, 360)
		c.RotSpeed = NumberRange.new(-120, 120)
		c.EmissionDirection = Enum.NormalId.Top
		c.Shape = Enum.ParticleEmitterShape.Cylinder
		c.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		c.Parent = feet
		column = c
	end
	local extras = AuraExtras.build(root, item, FxSettings.density() * pvpScale())

	local stage = 0
	local function apply(s: number)
		local d = FxSettings.density() * pvpScale()
		local mult = if legendary then 1.4 else 1
		if s >= 2 then
			wisp.Rate = 40 * d * mult
			wisp.Speed = NumberRange.new(5, 9)
			spark.Rate = 25 * d * mult
			light.Brightness = 2.5
			ring.Transparency = 0.55
			if column then
				column.Rate = 45 * d * mult
			end
		else
			wisp.Rate = 14 * d * mult
			wisp.Speed = NumberRange.new(2, 4)
			spark.Rate = 6 * d * mult
			light.Brightness = 0.8
			ring.Transparency = 1
			if column then
				column.Rate = 14 * d * mult
			end
		end
	end

	-- stage 3: one pressure burst (shock ring, dust, rumble, camera shake for the wearer)
	local function burst()
		local d = FxSettings.density() * pvpScale()
		local shock = ring:Clone()
		shock.Anchored = true
		shock:ClearAllChildren()
		shock.Transparency = 0.2
		shock.CFrame = root.CFrame * CFrame.new(0, -2.9, 0) * CFrame.Angles(0, 0, math.rad(90))
		shock.Size = Vector3.new(0.2, 4, 4)
		shock.Parent = Workspace
		local t = TweenService:Create(
			shock,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.2, 34, 34), Transparency = 1 }
		)
		t:Play()
		t.Completed:Once(function()
			shock:Destroy()
		end)
		local dust = Instance.new("ParticleEmitter")
		dust.Texture = SMOKE
		dust.Color = ColorSequence.new(Color3.fromRGB(90, 80, 75), second)
		dust.Transparency = NumberSequence.new(0.5, 1)
		dust.Size = NumberSequence.new(1.5, 4)
		dust.Lifetime = NumberRange.new(0.8, 1.3)
		dust.Speed = NumberRange.new(14, 22)
		dust.SpreadAngle = Vector2.new(5, 180)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.Enabled = false
		dust.Parent = feet
		dust:Emit(math.floor(40 * d))
		wisp:Emit(math.floor(30 * d))
		task.delay(1.5, function()
			dust:Destroy()
		end)
		local s = Instance.new("Sound")
		s.SoundId = RUMBLE
		s.Volume = 0.6
		s.PlaybackSpeed = 0.35
		s.RollOffMaxDistance = 80
		s.Parent = root
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		if shakeCamera and FxSettings.motion() >= 1 then
			local cam = Workspace.CurrentCamera
			local start = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local k = 1 - (os.clock() - start) / 0.35
				if k <= 0 or cam == nil then
					conn:Disconnect()
					return
				end
				cam.CFrame = cam.CFrame
					* CFrame.Angles(
						math.rad((math.random() - 0.5) * 0.8 * k),
						math.rad((math.random() - 0.5) * 0.8 * k),
						0
					)
			end)
		end
	end

	local handle: Handle = {
		setStage = function(s: number)
			if s == stage then
				return
			end
			local before = stage
			stage = s
			apply(s)
			if extras then
				extras.apply(s)
			end
			if s >= 3 and before < 3 then
				burst()
			end
		end,
		destroy = function()
			folder:Destroy()
			feet:Destroy()
			light:Destroy()
			if extras then
				extras.destroy()
			end
		end,
	}
	handle.setStage(1)
	return handle
end

-- For the LOCKER preview: an aura on any model with a HumanoidRootPart (or PrimaryPart).
function AuraFx.attach(model: Model, itemId: string, stage: number?): Handle?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local h = build(root, itemId, false)
	if h and stage then
		h.setStage(stage)
	end
	return h
end

local started = false
function AuraFx.start()
	if started then
		return
	end
	started = true
	local local_ = Players.LocalPlayer
	local handles: { [Player]: { h: Handle?, id: string?, char: Model? } } = {}

	local function refresh(p: Player)
		local slot = handles[p] or {}
		handles[p] = slot
		local id = p:GetAttribute(C.ATTRIBUTE_PREFIX .. "aura")
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if slot.h and (slot.id ~= id or slot.char ~= char or root == nil) then
			(slot.h :: Handle).destroy()
			slot.h = nil
		end
		if slot.h == nil and type(id) == "string" and root and root:IsA("BasePart") then
			slot.h = build(root, id, p == local_)
			slot.id, slot.char = id, char
		end
	end
	local function watch(p: Player)
		p:GetAttributeChangedSignal(C.ATTRIBUTE_PREFIX .. "aura"):Connect(function()
			refresh(p)
		end)
		p.CharacterAdded:Connect(function(char: Model)
			char:WaitForChild("HumanoidRootPart", 5)
			refresh(p)
		end)
		refresh(p)
	end
	for _, p in Players:GetPlayers() do
		task.spawn(watch, p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p: Player)
		local slot = handles[p]
		if slot and slot.h then
			(slot.h :: Handle).destroy()
		end
		handles[p] = nil
	end)
	-- stages from the replicated streak (4 times a second)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = Workspace:GetServerTimeNow()
			for p, slot in handles do
				if slot.h then
					local streak = p:GetAttribute("Streak")
					local at = p:GetAttribute("StreakAt")
					local live = type(at) == "number" and now - at <= ComboConfig.STREAK_WINDOW + 1
					local n = if live and type(streak) == "number" then streak else 0
					local h = slot.h :: Handle
					h.setStage(if n >= 10 then 3 elseif n >= 5 then 2 else 1)
				end
			end
		end
	end)
end

return AuraFx
