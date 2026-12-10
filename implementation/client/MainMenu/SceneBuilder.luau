--!strict
-- SceneBuilder: the local 3D backdrop behind the main menu (never replicated, created only on this client).
-- Builds a ruined yard with three burning barrels at MenuConfig.SCENE_ORIGIN, fog, flickering lights, embers,
-- and drives a slow scripted camera drift. destroy() removes everything and restores Lighting and the camera.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local SceneBuilder = {}

export type Scene = {
	update: (dt: number, t: number) -> (),
	setDensity: (density: number) -> (),
	setCameraOverride: (cf: CFrame?) -> (),
	destroy: () -> (),
}

local SAVED_LIGHTING = {
	"Ambient",
	"OutdoorAmbient",
	"Brightness",
	"ClockTime",
	"FogColor",
	"FogStart",
	"FogEnd",
	"ExposureCompensation",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

type Barrel = { light: PointLight, fire: Fire, embers: ParticleEmitter, smoke: ParticleEmitter, seed: number }

local function makeBarrel(parent: Instance, origin: Vector3, offset: Vector3, seed: number): Barrel
	local pos = origin + offset
	local body = part(
		parent,
		"Barrel",
		Vector3.new(4.6, 3.4, 3.4),
		CFrame.new(pos + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), -- cylinder axis X -> upright
		Color3.fromRGB(92, 48, 32),
		Enum.Material.CorrodedMetal
	)
	body.Shape = Enum.PartType.Cylinder
	body.CastShadow = true

	-- invisible upright emitter part sitting in the barrel mouth
	local mouth = part(
		parent,
		"BarrelFire",
		Vector3.new(2.6, 0.2, 2.6),
		CFrame.new(pos + Vector3.new(0, 4.5, 0)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic
	)
	mouth.Transparency = 1

	local fire = Instance.new("Fire")
	fire.Size = MenuConfig.FIRE_SIZE
	fire.Heat = 9
	fire.Color = Color3.fromRGB(255, 130, 30)
	fire.SecondaryColor = Color3.fromRGB(180, 30, 10)
	fire.Parent = mouth

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 45)
	light.Range = MenuConfig.LIGHT_RANGE
	light.Brightness = MenuConfig.LIGHT_BASE_BRIGHTNESS
	light.Shadows = false
	light.Parent = mouth

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = MenuConfig.TEX_SPARKS
	embers.Rate = MenuConfig.BARREL_EMBER_RATE
	embers.Lifetime = NumberRange.new(2, 4)
	embers.Speed = NumberRange.new(4, 9)
	embers.SpreadAngle = Vector2.new(28, 28)
	embers.Acceleration = Vector3.new(0, 2, 0)
	embers.Drag = 0.6
	embers.LightEmission = 1
	embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(220, 50, 15))
	embers.Parent = mouth

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = MenuConfig.TEX_SMOKE
	smoke.Rate = MenuConfig.BARREL_SMOKE_RATE
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Speed = NumberRange.new(3, 6)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.LightEmission = 0
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 8) })
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.3, 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(Color3.fromRGB(40, 36, 34))
	smoke.Parent = mouth

	return { light = light, fire = fire, embers = embers, smoke = smoke, seed = seed }
end

function SceneBuilder.build(): Scene
	local origin = MenuConfig.SCENE_ORIGIN
	local camera = Workspace.CurrentCamera :: Camera

	-- save what we change so destroy() can put it back
	local savedLighting: { [string]: any } = {}
	for _, prop in SAVED_LIGHTING do
		savedLighting[prop] = (Lighting :: any)[prop]
	end
	local savedCamera = { type = camera.CameraType, fov = camera.FieldOfView, cframe = camera.CFrame }
	local hiddenAtmospheres: { { inst: Atmosphere, parent: Instance } } = {}
	for _, child in Lighting:GetChildren() do
		if child:IsA("Atmosphere") then
			table.insert(hiddenAtmospheres, { inst = child, parent = Lighting })
			child.Parent = nil
		end
	end

	Lighting.Ambient = Color3.fromRGB(26, 18, 18)
	Lighting.OutdoorAmbient = Color3.fromRGB(30, 20, 20)
	Lighting.Brightness = 0.5
	Lighting.ClockTime = 0
	Lighting.FogColor = Color3.fromRGB(22, 10, 8)
	Lighting.FogStart = 25
	Lighting.FogEnd = 150
	Lighting.ExposureCompensation = 0.2

	-- The server lights the map while the menu is still open (that is when it is picked). Those values arrive here and
	-- would be thrown away by destroy(): keep them for later and put the menu's own look back.
	local menuLook: { [string]: any } = {}
	for _, prop in SAVED_LIGHTING do
		menuLook[prop] = (Lighting :: any)[prop]
	end
	local watching: { RBXScriptConnection } = {}
	for _, prop in SAVED_LIGHTING do
		table.insert(
			watching,
			Lighting:GetPropertyChangedSignal(prop):Connect(function()
				local now = (Lighting :: any)[prop]
				if now ~= menuLook[prop] then
					savedLighting[prop] = now;
					(Lighting :: any)[prop] = menuLook[prop]
				end
			end)
		)
	end

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "MenuAtmosphere"
	atmosphere.Density = 0.42
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(70, 34, 26)
	atmosphere.Decay = Color3.fromRGB(40, 18, 14)
	atmosphere.Glare = 0
	atmosphere.Haze = 2.2
	atmosphere.Parent = Lighting

	local folder = Instance.new("Folder")
	folder.Name = "MainMenuScene"
	folder.Parent = Workspace

	-- ground and ruined walls
	part(
		folder,
		"Ground",
		Vector3.new(220, 1, 220),
		CFrame.new(origin + Vector3.new(0, -0.5, 0)),
		Color3.fromRGB(34, 28, 26),
		Enum.Material.Slate
	)
	part(
		folder,
		"BackWall",
		Vector3.new(90, 22, 2),
		CFrame.new(origin + Vector3.new(0, 11, -26)),
		Color3.fromRGB(48, 40, 38),
		Enum.Material.Brick
	)
	part(
		folder,
		"LeftWall",
		Vector3.new(2, 14, 40),
		CFrame.new(origin + Vector3.new(-30, 7, -8)) * CFrame.Angles(0, 0, math.rad(2)),
		Color3.fromRGB(44, 36, 34),
		Enum.Material.Brick
	)
	part(
		folder,
		"RightWall",
		Vector3.new(2, 18, 36),
		CFrame.new(origin + Vector3.new(30, 9, -10)),
		Color3.fromRGB(44, 36, 34),
		Enum.Material.Brick
	)
	local rng = Random.new(7)
	for i = 1, 6 do
		part(
			folder,
			"Crate" .. i,
			Vector3.new(rng:NextNumber(2.5, 4.5), rng:NextNumber(2, 4), rng:NextNumber(2.5, 4.5)),
			CFrame.new(origin + Vector3.new(rng:NextNumber(-22, 22), 1.5, rng:NextNumber(-20, -6)))
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			Color3.fromRGB(58, 42, 30),
			Enum.Material.WoodPlanks
		)
	end

	local barrels = {
		makeBarrel(folder, origin, Vector3.new(-11, 0, -4), 0),
		makeBarrel(folder, origin, Vector3.new(4, 0, -9), 10),
		makeBarrel(folder, origin, Vector3.new(14, 0, -2), 20),
	}

	-- rising embers over the whole yard
	local airPart = part(
		folder,
		"AirEmbers",
		Vector3.new(60, 1, 40),
		CFrame.new(origin + Vector3.new(0, 0.6, -6)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic
	)
	airPart.Transparency = 1
	local air = Instance.new("ParticleEmitter")
	air.Name = "AirEmbers"
	air.Texture = MenuConfig.TEX_SPARKS
	air.Rate = MenuConfig.AIR_EMBER_RATE
	air.Lifetime = NumberRange.new(5, 9)
	air.Speed = NumberRange.new(1.5, 4)
	air.SpreadAngle = Vector2.new(40, 40)
	air.LightEmission = 1
	air.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.05) })
	air.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	air.Color = ColorSequence.new(Color3.fromRGB(255, 160, 50), Color3.fromRGB(200, 40, 15))
	air.Shape = Enum.ParticleEmitterShape.Box
	air.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	air.Parent = airPart

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = MenuConfig.CAMERA_FOV

	-- Run item 5: radiation accent — a cracked, leaking cask in the back left with a pulsing cyan-green glow and slow
	-- rising motes, so the menu shows both of the game's colours (fire red/orange + radiation cyan-green).
	local caskCf = CFrame.new(origin + Vector3.new(-9, 1.6, -10))
	local cask = part(
		folder,
		"RadCask",
		Vector3.new(3.2, 2.4, 2.4),
		caskCf * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(12), 0, 0),
		Color3.fromRGB(70, 74, 58),
		Enum.Material.CorrodedMetal
	)
	cask.Shape = Enum.PartType.Cylinder
	local ooze = part(
		folder,
		"RadOoze",
		Vector3.new(0.2, 4.5, 3.2),
		CFrame.new(origin + Vector3.new(-7.6, 0.08, -9.2)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(70, 235, 175),
		Enum.Material.Neon
	)
	ooze.Shape = Enum.PartType.Cylinder
	ooze.Transparency = 0.25
	local radLight = Instance.new("PointLight")
	radLight.Color = Color3.fromRGB(70, 235, 175)
	radLight.Range = 14
	radLight.Brightness = 1.6
	radLight.Shadows = false
	radLight.Parent = ooze
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "RadMotes"
	motes.Color = ColorSequence.new(Color3.fromRGB(110, 255, 200))
	motes.LightEmission = 1
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	motes.Lifetime = NumberRange.new(2.5, 4)
	motes.Speed = NumberRange.new(0.6, 1.4)
	motes.SpreadAngle = Vector2.new(25, 25)
	motes.Rate = 6
	motes.Acceleration = Vector3.new(0, 0.4, 0)
	motes.EmissionDirection = Enum.NormalId.Right
	motes.Parent = ooze

	local density = 1
	local scene = {} :: Scene
	local destroyed = false
	local override: CFrame? = nil -- D-108: another view (CAMOS gunsmith) holds the camera

	function scene.setCameraOverride(cf: CFrame?)
		override = cf
		if cf then
			camera.CFrame = cf
		end
	end

	function scene.setDensity(value: number)
		density = math.clamp(value, 0, 1)
		for _, b in barrels do
			b.embers.Rate = MenuConfig.BARREL_EMBER_RATE * density
			b.smoke.Rate = MenuConfig.BARREL_SMOKE_RATE * density
			b.fire.Size = MenuConfig.FIRE_SIZE * (0.6 + 0.4 * density)
		end
		air.Rate = MenuConfig.AIR_EMBER_RATE * density
		motes.Rate = 6 * density
	end

	function scene.update(_dt: number, t: number)
		if destroyed then
			return
		end
		for _, b in barrels do
			local n = math.noise(t * 5 + b.seed, b.seed * 0.37) -- -0.5..0.5-ish
			b.light.Brightness = math.max(0.4, MenuConfig.LIGHT_BASE_BRIGHTNESS + n * 2 * MenuConfig.LIGHT_FLICKER)
		end
		radLight.Brightness = 1.2 + 0.6 * (0.5 + 0.5 * math.sin(t * 1.7))
		if override then
			camera.CFrame = override
			-- lights are computed around the Focus: keep it on the viewed stage, not on the far menu scene
			camera.Focus = override * CFrame.new(0, 0, -10)
			return
		end
		local s = t * MenuConfig.CAMERA_DRIFT_SPEED
		local pos = origin
			+ Vector3.new(math.sin(s * 0.12) * 2.5, 5.5 + math.sin(s * 0.09) * 0.6, 26 + math.cos(s * 0.1) * 1.5) -- D-119: calmer, the lineup stays framed
		local look = origin + Vector3.new(math.sin(s * 0.08) * 2.5, 5.5, -4)
		camera.CFrame = CFrame.lookAt(pos, look)
		camera.Focus = CFrame.new(look)
	end

	function scene.destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, c in watching do
			c:Disconnect()
		end
		folder:Destroy()
		atmosphere:Destroy()
		for _, entry in hiddenAtmospheres do
			-- (the map's own lighting may have destroyed it meanwhile)
			pcall(function()
				entry.inst.Parent = entry.parent
			end)
		end
		for prop, value in savedLighting do
			(Lighting :: any)[prop] = value
		end
		camera.FieldOfView = savedCamera.fov
		-- CameraType is restored by the controller (needs the character); fall back to the saved value
		camera.CameraType = savedCamera.type
		camera.CFrame = savedCamera.cframe
	end

	scene.setDensity(1)
	return scene
end

return SceneBuilder
