--!strict
-- BloodFx (client, run item 8): blood presentation, all local and all governed by FxSettings ("Blood & effects" Off /
-- Reduced / Full + graphics density + hard caps). Content rating: target label Moderate (see FxSettings header) —
--   spray      particles at the exact hit point, thrown along the bullet direction; bigger on headshots
--   splat      small dark-red disc where the spray lands (wall / floor behind the zombie, short ray along the shot), capped
--              and faded after SPLAT_LIFETIME
--   pool       slowly growing pool under a corpse — ONLY when FxSettings.bloodPools() (heavy blood allowed AND Full);
--              off for the Moderate label
-- No textures (in-house primitives, D-016 art rule); no dismemberment anywhere.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FxSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxSettings"))

local BloodFx = {}

local SPRAY_POOL = 6
local SPRAY_BODY = 9
local SPRAY_HEAD = 20
local SPLAT_REACH = 9 -- studs along the shot to look for a wall / floor
local SPLAT_LIFETIME = 18
local SPLAT_FADE = 4
local POOL_GROW = 2.5
local POOL_SIZE = 3.2
local BLOOD = Color3.fromRGB(96, 8, 8)
local BLOOD_DARK = Color3.fromRGB(58, 4, 4)

type Splat = { part: Part, born: number, base: number }

local folder: Folder? = nil
local sprayParts: { Part } = {}
local sprayNext = 1
local splats: { Splat } = {}
local pools: { { part: Part, born: number, target: number } } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local random = Random.new()

local function fxPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	return p
end

function BloodFx.start(parent: Folder)
	if folder then
		return
	end
	folder = parent
	for i = 1, SPRAY_POOL do
		local p = fxPart("BloodSpray" .. i)
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Rate = 0
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(22, 22)
		e.Speed = NumberRange.new(8, 18)
		e.Drag = 2
		e.Acceleration = Vector3.new(0, -35, 0)
		e.Lifetime = NumberRange.new(0.25, 0.55)
		e.LightEmission = 0
		e.Color = ColorSequence.new(BLOOD, BLOOD_DARK)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.05) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 0.9) })
		e.Parent = p
		p.Parent = parent
		table.insert(sprayParts, p)
	end
end

local function ignoreList(): { Instance }
	local list: { Instance } = {}
	for _, name in { "Zombies", "LocalZombieFx", "WeaponFxLocal" } do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(list, camera)
	end
	for _, p in game:GetService("Players"):GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

local function addSplat(pos: Vector3, normal: Vector3, size: number)
	local cap = FxSettings.bloodDecalCap()
	if cap <= 0 or folder == nil then
		return
	end
	while #splats >= cap do
		local old = table.remove(splats, 1) :: Splat
		old.part:Destroy()
	end
	local p = fxPart("BloodSplat")
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.SmoothPlastic
	p.Color = BLOOD_DARK:Lerp(BLOOD, random:NextNumber())
	local base = 0.12 + random:NextNumber() * 0.15
	p.Transparency = base
	p.Size = Vector3.new(0.03, size, size * (0.7 + random:NextNumber() * 0.5))
	-- cylinder axis = X: point X along the surface normal
	p.CFrame = CFrame.lookAt(pos + normal * 0.02, pos + normal * 1.02)
		* CFrame.Angles(0, math.rad(90), 0)
		* CFrame.Angles(random:NextNumber() * math.pi, 0, 0)
	p.Parent = folder
	table.insert(splats, { part = p, born = os.clock(), base = base })
end

-- One hit: spray at `pos` along `dir` (unit), splat on what is behind / below.
function BloodFx.hit(pos: Vector3, dir: Vector3, head: boolean)
	if folder == nil or FxSettings.blood() == "Off" then
		return
	end
	local count = FxSettings.particles(if head then SPRAY_HEAD else SPRAY_BODY, true)
	if count > 0 and #sprayParts > 0 then
		local p = sprayParts[sprayNext]
		sprayNext = sprayNext % #sprayParts + 1
		local d = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zAxis
		p.CFrame = CFrame.lookAt(pos, pos + d)
		local e = p:FindFirstChildOfClass("ParticleEmitter")
		if e then
			e.SpreadAngle = if head then Vector2.new(35, 35) else Vector2.new(22, 22)
			e:Emit(count)
		end
	end
	-- splat behind the zombie along the shot, else on the floor under the hit
	rayParams.FilterDescendantsInstances = ignoreList()
	local scale = if FxSettings.blood() == "Full" then 1 else 0.6
	local behind = Workspace:Raycast(pos, dir.Unit * SPLAT_REACH, rayParams)
	if behind then
		addSplat(behind.Position, behind.Normal, (0.7 + random:NextNumber() * 0.8) * scale * (if head then 1.3 else 1))
	else
		local floor = Workspace:Raycast(pos, Vector3.new(0, -8, 0), rayParams)
		if floor then
			addSplat(floor.Position, floor.Normal, (0.6 + random:NextNumber() * 0.6) * scale)
		end
	end
end

-- Corpse pool (heavy blood only; see header).
function BloodFx.corpse(pos: Vector3)
	if folder == nil or not FxSettings.bloodPools() then
		return
	end
	rayParams.FilterDescendantsInstances = ignoreList()
	local floor = Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), rayParams)
	if floor == nil then
		return
	end
	local p = fxPart("BloodPool")
	p.Shape = Enum.PartType.Cylinder
	p.Color = BLOOD_DARK
	p.Transparency = 0.1
	p.Size = Vector3.new(0.03, 0.2, 0.2)
	p.CFrame = CFrame.lookAt(floor.Position + floor.Normal * 0.025, floor.Position + floor.Normal)
		* CFrame.Angles(0, math.rad(90), 0)
	p.Parent = folder
	table.insert(pools, { part = p, born = os.clock(), target = POOL_SIZE * (0.8 + random:NextNumber() * 0.4) })
end

function BloodFx.step(now: number)
	for i = #splats, 1, -1 do
		local s = splats[i]
		local age = now - s.born
		if age > SPLAT_LIFETIME then
			local a = (age - SPLAT_LIFETIME) / SPLAT_FADE
			if a >= 1 then
				s.part:Destroy()
				table.remove(splats, i)
			else
				s.part.Transparency = s.base + (1 - s.base) * a
			end
		end
	end
	for i = #pools, 1, -1 do
		local pl = pools[i]
		local age = now - pl.born
		local grow = math.clamp(age / POOL_GROW, 0, 1)
		local d = 0.2 + (pl.target - 0.2) * grow
		pl.part.Size = Vector3.new(0.03, d, d)
		if age > SPLAT_LIFETIME then
			local a = (age - SPLAT_LIFETIME) / SPLAT_FADE
			if a >= 1 then
				pl.part:Destroy()
				table.remove(pools, i)
			else
				pl.part.Transparency = 0.1 + 0.9 * a
			end
		end
	end
end

return BloodFx
