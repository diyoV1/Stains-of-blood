--!strict
-- CamoFx (client, D-105): animates mastery camos on every gun tagged CamoPaint.FX_TAG (your viewmodel and the guns other
-- players hold). Local only, nothing is sent to the server.
--   shine  (Silver, Gold): a bright band sweeps along the gun (reflectance + a lighter colour), every 2.4 s.
--   galaxy (Ultra):        the colours drift through deep blue, violet and pink along the gun; the ForceField parts
--                          shimmer bright, the glass parts stay dark like space.
--   hell   (Devil):        the lava parts throb like a heartbeat, the light pulses, and three red atoms orbit the gun on
--                          tilted rings, each leaving a glowing red trail.
-- Guns farther than FAR studs from the camera, or not in the world (a holstered viewmodel), are skipped.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CamoPaint = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoPaint"))
local SatanKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SatanKit")) -- D-140
local CamoTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoTextures")) -- D-108

local CamoFx = {}
local started = false

local FAR = 150 -- studs
local COLOR_STEP = 1 / 30 -- s between colour updates (atoms move every frame)
local ATOMS = 3

type PartInfo = { part: BasePart, u: number, color: Color3, reflectance: number, second: boolean }
type Atom = { ball: Part, plane: CFrame, speed: number, phase: number }
type State = {
	model: Model,
	fx: string,
	parts: { PartInfo },
	size: number,
	light: PointLight?,
	atoms: { Atom },
	textures: { Texture }, -- D-108 camo images (scrolled / tinted)
	scroll: number,
	highlight: Highlight?,
	piece: Model?, -- 2026-12-06 elemental camos: the floating 3D piece beside the gun
	pieceLight: PointLight?,
	glow: { BasePart }, -- D-140 Satan's Blood: the neon bits that pulse
}

local states: { [Model]: State } = {}
local atomFolder: Folder? = nil

local function folder(): Folder
	local f = atomFolder
	if f and f.Parent then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "SoB_CamoAtoms"
	-- in Workspace, not the camera: the menu replaces the camera, which would delete the atoms and pieces with it
	nf.Parent = Workspace
	atomFolder = nf
	return nf
end

-- 2026-12-06 GOAT camo palette: gold, violet, crimson, white-gold
local GOAT_COLORS = {
	Color3.fromRGB(255, 190, 40),
	Color3.fromRGB(150, 70, 255),
	Color3.fromRGB(230, 20, 40),
	Color3.fromRGB(255, 245, 200),
}
local function goatColor(x: number): Color3
	local n = #GOAT_COLORS
	local f = (x % 1) * n
	local i = math.floor(f)
	return GOAT_COLORS[i + 1]:Lerp(GOAT_COLORS[(i + 1) % n + 1], f - i)
end

local function makeAtom(s: number, i: number, parent: Instance?): Atom
	local ball = Instance.new("Part")
	ball.Name = "Atom"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 24, 12)
	local d = math.max(0.08 * s, 0.14)
	ball.Size = Vector3.new(d, d, d)
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, d * 0.9, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -d * 0.9, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.55
	trail.MinLength = 0
	trail.Brightness = 4
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 50, 20), Color3.fromRGB(140, 0, 0))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = ball
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 30, 10)
	glow.Range = math.max(3 * d * 4, 3)
	glow.Brightness = 2
	glow.Shadows = false
	glow.Parent = ball
	ball.Parent = parent or folder()
	-- each atom on its own ring, tilted 60 degrees further round the gun's long axis (Z of the bounding box)
	local plane = CFrame.Angles(0, 0, math.rad(60 * (i - 1))) * CFrame.Angles(math.rad(70), 0, 0)
	return { ball = ball, plane = plane, speed = 2.2 + 0.5 * i, phase = i * 2.1 }
end

-- 2026-12-06 elemental camos ------------------------------------------------------------------------------------------
local ELEMENT_COLOR: { [string]: Color3 } = {
	void = Color3.fromRGB(120, 60, 255),
	fire = Color3.fromRGB(255, 120, 30),
	water = Color3.fromRGB(90, 180, 255),
	light = Color3.fromRGB(255, 240, 200),
	storm = Color3.fromRGB(160, 180, 255),
}
local PIECE_SHARE = 0.3 -- piece size as a share of the gun length

local function plainPart(model: Model, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

-- The black hole: a black core, a glowing accretion ring (two, tilted) and dark matter falling into it.
local function makeVoid(d: number): Model
	local m = Instance.new("Model")
	m.Name = "VoidPiece"
	local core =
		plainPart(m, Enum.PartType.Ball, Vector3.one * d * 0.55, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	core.Name = "Core"
	local rim =
		plainPart(m, Enum.PartType.Ball, Vector3.one * d * 0.68, Color3.fromRGB(150, 80, 255), Enum.Material.Neon)
	rim.Name = "PhotonRing" -- a violet glow around the black core
	rim.Transparency = 0.72
	local ring = plainPart(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(d * 0.03, d * 1.05, d * 1.05),
		Color3.fromRGB(150, 80, 255),
		Enum.Material.Neon
	)
	ring.Name = "Ring"
	ring.Transparency = 0
	ring.CFrame = core.CFrame * CFrame.Angles(0, 0, math.rad(62))
	local halo = plainPart(
		m,
		Enum.PartType.Cylinder,
		Vector3.new(d * 0.02, d * 1.35, d * 1.35),
		Color3.fromRGB(70, 30, 170),
		Enum.Material.Neon
	)
	halo.Name = "Halo"
	halo.Transparency = 0.45
	halo.CFrame = core.CFrame * CFrame.Angles(0, 0, math.rad(62))
	local shell =
		plainPart(m, Enum.PartType.Ball, Vector3.one * d * 2.2, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	shell.Name = "Pull"
	shell.Transparency = 1
	local pull = Instance.new("ParticleEmitter") -- specks born on a wide sphere, falling inward
	pull.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pull.Shape = Enum.ParticleEmitterShape.Sphere
	pull.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	pull.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	pull.Rate = 30
	pull.Lifetime = NumberRange.new(0.7, 1)
	pull.Speed = NumberRange.new(d * 1.1, d * 1.4)
	pull.LightEmission = 0.4
	pull.Size = NumberSequence.new(d * 0.06, 0)
	pull.Color = ColorSequence.new(Color3.fromRGB(140, 90, 255), Color3.fromRGB(20, 6, 40))
	pull.Parent = shell
	m.PrimaryPart = core
	return m
end

-- A copy of the Sketchfab piece (loaded by the server into ReplicatedStorage.CamoElementModels), scaled to `d`.
local function makeModelPiece(fx: string, d: number): Model?
	local models = ReplicatedStorage:FindFirstChild("CamoElementModels")
	local src = models and models:FindFirstChild(fx)
	if src == nil or not src:IsA("Model") or #src:GetChildren() == 0 then
		return nil
	end
	local m = src:Clone()
	local _, ext = m:GetBoundingBox()
	local big = math.max(ext.X, ext.Y, ext.Z, 0.01)
	pcall(function()
		m:ScaleTo(m:GetScale() * d / big)
	end)
	-- the Sketchfab textures do not come through the import, so each piece is coloured here
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") then
			if fx == "water" then
				part.Material = Enum.Material.Neon -- glass picked up the scene colour (red), so it glows instead
				part.Color = Color3.fromRGB(70, 170, 255)
				part.Transparency = 0.1
			else
				part.Material = Enum.Material.Neon -- fire, light and storm glow
				part.Color = ELEMENT_COLOR[fx]
			end
		end
	end
	return m
end

local function makePiece(fx: string, s: number, parent: Instance?): (Model?, PointLight?)
	if ELEMENT_COLOR[fx] == nil then
		return nil, nil
	end
	local d = math.max(PIECE_SHARE * s * (if fx == "void" then 1.15 elseif fx == "storm" then 1.8 else 1), 0.35)
	local m = if fx == "void" then makeVoid(d) else makeModelPiece(fx, d)
	if m == nil then
		return nil, nil
	end
	local anchor = m:FindFirstChildWhichIsA("BasePart", true)
	local l: PointLight? = nil
	if anchor then
		local nl = Instance.new("PointLight")
		nl.Color = ELEMENT_COLOR[fx]
		nl.Range = d * 6
		nl.Brightness = 2
		nl.Shadows = false
		nl.Parent = anchor
		l = nl
	end
	m.Parent = parent or folder()
	return m, l
end

-- The animation state of a painted gun. atomParent: where the Devil atoms go (nil = the camera folder).
local function makeState(model: Model, fx: string, atomParent: Instance?): State
	local cf, size = model:GetBoundingBox()
	-- the gun's long axis = the biggest side of its box
	local axis = cf.LookVector
	local length = size.Z
	if size.X > length and size.X >= size.Y then
		axis, length = cf.RightVector, size.X
	elseif size.Y > length then
		axis, length = cf.UpVector, size.Y
	end
	length = math.max(length, 0.1)
	local parts: { PartInfo } = {}
	for i, p in CamoPaint.parts(model) do
		-- the painted colour is kept on the part, so a gun that leaves and comes back (holstered viewmodel) does not
		-- start from a half-animated colour
		local base = p:GetAttribute("CamoBaseColor")
		local refl = p:GetAttribute("CamoBaseRefl")
		if typeof(base) ~= "Color3" or type(refl) ~= "number" then
			base, refl = p.Color, p.Reflectance
			p:SetAttribute("CamoBaseColor", base)
			p:SetAttribute("CamoBaseRefl", refl)
		end
		local u = (p.Position - cf.Position):Dot(axis) / length + 0.5
		p:SetAttribute("CamoU", u)
		table.insert(parts, {
			part = p,
			u = u,
			color = base :: Color3,
			reflectance = refl :: number,
			second = i % 2 == 0,
		})
	end
	local light: PointLight? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("PointLight") and d.Name == "CamoFx" then
			light = d
		end
	end
	local s = math.max(size.X, size.Y, size.Z, 0.5)
	-- your own gun sits a stud from your eyes: the full particle show would white out a quarter of the screen
	local cam = workspace.CurrentCamera
	if cam and model:IsDescendantOf(cam) then
		for _, d in model:GetDescendants() do
			if d:IsA("ParticleEmitter") and d.Name == "CamoFx" then
				d.Rate *= 0.3
				d.Brightness *= 0.5
			end
		end
	end
	local own = cam ~= nil and model:IsDescendantOf(cam)
	local atoms: { Atom } = {}
	if fx == "hell" or fx == "goat" or fx == "satan" then
		for i = 1, ATOMS do
			local atom = makeAtom(s, i, atomParent)
			if fx == "goat" then
				atom.ball.Color = GOAT_COLORS[(i - 1) % #GOAT_COLORS + 1]
			end
			if fx == "satan" then -- drops of blood, dragging a dark wet streak (no white glow)
				atom.ball.Size *= 0.6
				atom.ball.Color = Color3.fromRGB(150, 0, 4)
				local streak = atom.ball:FindFirstChildOfClass("Trail")
				if streak then
					streak.LightEmission = 0.1
					streak.Brightness = 1.2
					streak.Lifetime = 0.4
					streak.Color = ColorSequence.new(Color3.fromRGB(190, 0, 6), Color3.fromRGB(40, 0, 0))
				end
			end
			if own then -- in your own hands: small, and no trail (it would streak across the screen as you turn)
				atom.ball.Size *= 0.4
				local trail = atom.ball:FindFirstChildOfClass("Trail")
				if trail then
					trail:Destroy()
				end
			end
			table.insert(atoms, atom)
		end
	end
	local glow: { BasePart } = {}
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name == SatanKit.GLOW then
			table.insert(glow, d)
		end
	end
	local textures: { Texture } = {}
	local highlight: Highlight? = nil
	for _, dd in model:GetDescendants() do
		if dd:IsA("Texture") and dd.Name == "CamoTex" then
			table.insert(textures, dd)
		elseif dd:IsA("Highlight") and dd.Name == "CamoFx" then
			highlight = dd
		end
	end
	local index = model:GetAttribute("CamoIndex")
	local scroll = if type(index) == "number" then CamoTextures.SCROLL[index] or 0 else 0
	local piece, pieceLight = makePiece(fx, s, atomParent)
	return {
		model = model,
		fx = fx,
		parts = parts,
		size = s,
		light = light,
		atoms = atoms,
		textures = textures,
		scroll = scroll,
		highlight = highlight,
		piece = piece,
		pieceLight = pieceLight,
		glow = glow,
	}
end

local function add(inst: Instance)
	-- CamoPreview models (menu CAMOS 3D view) are animated by CamoFx.preview, not here
	if not inst:IsA("Model") or states[inst] or inst:GetAttribute("CamoPreview") == true then
		return
	end
	local fx = inst:GetAttribute("CamoFx")
	if type(fx) ~= "string" then
		return
	end
	states[inst :: Model] = makeState(inst :: Model, fx, nil)
end

local function remove(inst: Instance)
	local st = states[inst :: any]
	if st == nil then
		return
	end
	states[inst :: any] = nil
	for _, a in st.atoms do
		a.ball:Destroy()
	end
	if st.piece then
		st.piece:Destroy()
	end
end

-- The elemental piece hovers beside the gun (its right side, a little up: never across the sights), bobs and spins;
-- the void ring turns, the storm light flickers, the fire light breathes.
local function pieceStep(st: State, t: number)
	local m = st.piece
	if m == nil then
		return
	end
	local cf = st.model:GetBoundingBox()
	local s = st.size
	-- beside the gun on the viewer's right, a little up (never across the sights or along the barrel)
	local camera = Workspace.CurrentCamera
	local side = if camera then camera.CFrame.RightVector else cf.RightVector
	local at = cf.Position + side * 0.32 * s + Vector3.yAxis * (0.18 * s + math.sin(t * 1.6) * 0.03 * s)
	local spin = if st.fx == "void" then CFrame.Angles(0, t * 1.5, 0) else CFrame.Angles(0, t * 0.9, math.sin(t) * 0.2)
	m:PivotTo(CFrame.new(at) * spin)
	local l = st.pieceLight
	if l then
		if st.fx == "storm" then
			l.Brightness = if math.random() < 0.12 then 2 else 0.4
		elseif st.fx == "fire" then
			l.Brightness = 0.6 + math.sin(t * 7) * 0.2 + math.sin(t * 13) * 0.12
		end
	end
end

local function setPieceVisible(st: State, on: boolean)
	local m = st.piece
	if m == nil then
		return
	end
	local want = if on then st.model.Parent ~= nil else false
	if m:GetAttribute("Shown") == want then
		return
	end
	m:SetAttribute("Shown", want)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local base = d:GetAttribute("BaseT")
			if type(base) ~= "number" then
				base = d.Transparency
				d:SetAttribute("BaseT", base)
			end
			d.LocalTransparencyModifier = if want then 0 else 1
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d.Enabled = want
		end
	end
end

-- D-108: camo images. shine: the image brightens as the band passes; galaxy / hell: the image drifts (flowing space,
-- flowing lava veins) and is tinted with the pulse; the Highlight outline breathes with it.
local function textureStep(st: State, t: number)
	if #st.textures == 0 then
		return
	end
	local beat = t % 1.1
	local pulse = math.max(0, 1 - math.abs(beat - 0.1) / 0.1) + 0.6 * math.max(0, 1 - math.abs(beat - 0.35) / 0.1)
	local off = t * st.scroll
	for _, tex in st.textures do
		if st.scroll ~= 0 then
			tex.OffsetStudsU = off
			tex.OffsetStudsV = off * 0.6
		end
		if st.fx == "satan" then -- blood running down the gun, never up
			tex.OffsetStudsU = 0
			tex.OffsetStudsV = -off * 2
			local v = 0.75 + 0.25 * pulse
			tex.Color3 = Color3.new(1, v, v)
		elseif st.fx == "hell" then
			local v = 0.7 + 0.3 * pulse
			tex.Color3 = Color3.new(math.min(1, v + 0.1), v * 0.85, v * 0.85)
		elseif st.fx == "galaxy" then
			local v = 0.85 + 0.15 * math.sin(t * 2)
			tex.Color3 = Color3.new(v, v, 1)
		elseif st.fx == "goat" then
			tex.Color3 = Color3.new(1, 1, 1):Lerp(goatColor(t * 0.2), 0.5 + 0.3 * pulse)
		elseif st.fx == "shine" then
			local band = (t % 2.4) / 1.6 * 1.4 - 0.2
			local part = tex.Parent
			local u = if part and part:IsA("BasePart") then part:GetAttribute("CamoU") else nil
			local bump = if type(u) == "number" then math.max(0, 1 - math.abs(u - band) / 0.14) else 0
			local v = 0.8 + 0.2 * bump
			tex.Color3 = Color3.new(v, v, v)
		end
	end
	local h = st.highlight
	if h then
		h.OutlineTransparency = if st.fx == "hell"
				or st.fx == "satan"
				or st.fx == "goat"
			then 0.35 - 0.35 * pulse
			else 0.15 + 0.15 * math.sin(t * 2)
		h.FillTransparency = if st.fx == "satan"
			then 0.97 - 0.07 * pulse
			elseif st.fx == "hell" or st.fx == "goat" then 0.9 - 0.15 * pulse
			else 0.88
		if st.fx == "goat" then
			h.OutlineColor = goatColor(t * 0.25)
		end
	end
end

local function colorStep(st: State, t: number)
	textureStep(st, t)
	if st.fx == "shine" then
		local band = (t % 2.4) / 1.6 * 1.4 - 0.2 -- runs -0.2..1.2, then rests
		for _, info in st.parts do
			local bump = math.max(0, 1 - math.abs(info.u - band) / 0.14)
			info.part.Reflectance = math.min(1, info.reflectance + 0.45 * bump)
			info.part.Color = info.color:Lerp(Color3.new(1, 1, 1), 0.55 * bump)
		end
	elseif st.fx == "galaxy" then
		for _, info in st.parts do
			local wave = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 0.15 + info.u * 0.8))
			local hue = 0.62 + 0.28 * wave -- deep blue -> violet -> pink
			local value = if info.second then 0.75 + 0.25 * wave else 0.18 + 0.12 * wave
			info.part.Color = Color3.fromHSV(hue % 1, 0.85, value)
		end
	elseif st.fx == "goat" then
		-- colours roll along the gun through gold, violet and crimson, with the hell heartbeat in the light
		local beat = t % 1.1
		local pulse = math.max(0, 1 - math.abs(beat - 0.1) / 0.1) + 0.6 * math.max(0, 1 - math.abs(beat - 0.35) / 0.1)
		for _, info in st.parts do
			local c = goatColor(t * 0.22 + info.u * 0.9)
			info.part.Color = if info.second then c else c:Lerp(Color3.new(1, 1, 1), 0.15 * pulse)
			info.part.Reflectance = math.min(1, info.reflectance + 0.3 * pulse)
		end
		local l = st.light
		if l then
			l.Brightness = 0.5 + 0.6 * pulse
			l.Color = goatColor(t * 0.25)
		end
	elseif st.fx == "void" then
		-- violet veins pulse slowly along the black gun, like light bending round the hole
		for _, info in st.parts do
			local wave = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 0.35 - info.u))
			info.part.Color = if info.second
				then Color3.fromRGB(40, 10, 90):Lerp(Color3.fromRGB(150, 80, 255), wave)
				else Color3.fromRGB(4, 2, 10):Lerp(Color3.fromRGB(30, 12, 60), wave * 0.5)
		end
	elseif st.fx == "fire" then
		for _, info in st.parts do
			local f = 0.5 + 0.25 * math.sin(t * 9 + info.u * 13) + 0.25 * math.sin(t * 5.3 + info.u * 7)
			info.part.Color = if info.second
				then Color3.fromRGB(40, 12, 6):Lerp(Color3.fromRGB(120, 30, 8), f)
				else Color3.fromRGB(255, 70, 10):Lerp(Color3.fromRGB(255, 210, 80), f)
		end
	elseif st.fx == "water" then
		for _, info in st.parts do
			local wave = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 0.5 + info.u * 1.2))
			info.part.Color = Color3.fromHSV(
				0.55 + 0.04 * wave,
				0.75 - 0.5 * wave * (if info.second then 1 else 0.3),
				0.6 + 0.4 * wave
			)
		end
	elseif st.fx == "light" then
		local band = (t % 2) / 1.3 * 1.4 - 0.2
		for _, info in st.parts do
			local bump = math.max(0, 1 - math.abs(info.u - band) / 0.18)
			info.part.Color = info.color:Lerp(Color3.new(1, 1, 1), 0.7 * bump)
			info.part.Reflectance = math.min(1, info.reflectance + 0.4 * bump)
		end
	elseif st.fx == "storm" then
		local flash = math.random() < 0.08
		local at = math.random()
		for _, info in st.parts do
			local hit = flash and math.abs(info.u - at) < 0.25
			info.part.Color = if hit
				then Color3.fromRGB(235, 240, 255)
				elseif info.second then Color3.fromRGB(110, 130, 230)
				else info.color
		end
	elseif st.fx == "satan" then
		-- one slow, heavy heartbeat: the eyes flare from ember to white-hot, the light swells, the gun runs red
		local beat = t % 1.4
		local pulse = math.max(0, 1 - math.abs(beat - 0.12) / 0.12)
			+ 0.7 * math.max(0, 1 - math.abs(beat - 0.42) / 0.14)
		for _, p in st.glow do
			p.Color = Color3.fromRGB(170, 6, 0):Lerp(Color3.fromRGB(255, 190, 60), pulse)
		end
		for _, info in st.parts do
			info.part.Color = info.color:Lerp(Color3.fromRGB(190, 0, 0), 0.5 * pulse)
		end
		local l = st.light
		if l then
			l.Brightness = 0.6 + 0.9 * pulse
		end
	elseif st.fx == "hell" then
		-- heartbeat: two quick throbs a second and a rest
		local beat = t % 1.1
		local pulse = math.max(0, 1 - math.abs(beat - 0.1) / 0.1) + 0.6 * math.max(0, 1 - math.abs(beat - 0.35) / 0.1)
		for _, info in st.parts do
			if not info.second then
				info.part.Color = info.color:Lerp(Color3.fromRGB(200, 10, 0), 0.6 * pulse)
			end
		end
		local l = st.light
		if l then
			l.Brightness = 0.4 + 0.5 * pulse
		end
	end
end

local function atomStep(st: State, t: number)
	if #st.atoms == 0 then
		return
	end
	local cf = st.model:GetBoundingBox()
	local a, b = 0.55 * st.size, 0.2 * st.size -- ellipse radii: along the gun / around it
	local cam = workspace.CurrentCamera
	if cam and st.model:IsDescendantOf(cam) then
		a, b = math.min(a, 0.5), math.min(b, 0.14)
	end
	for _, atom in st.atoms do
		local ang = t * atom.speed + atom.phase
		local localPos = atom.plane * Vector3.new(math.sin(ang) * b, 0, math.cos(ang) * a)
		atom.ball.CFrame = CFrame.new(cf:PointToWorldSpace(localPos))
	end
end

local function neonBall(parent: Instance, d: number, color: Color3): Part
	local b = Instance.new("Part")
	b.Shape = Enum.PartType.Ball
	b.Material = Enum.Material.Neon
	b.Color = color
	b.Size = Vector3.new(d, d, d)
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Parent = parent
	return b
end

export type Preview = { step: (t: number) -> (), destroy: () -> () }

-- D-105 menu preview: animates a painted model inside a ViewportFrame's WorldModel (`parent`). Viewports draw no
-- particles, trails or lights, so the preview fakes them with small neon balls: the Devil atoms get a tail of fading
-- after-images (their glowing traces), Ultra gets twinkling stars, Devil rising embers, Silver / Gold a few glints.
-- Call step(os.clock()) every frame after moving the model; destroy() removes the extra balls.
function CamoFx.preview(model: Model, parent: Instance): Preview
	local fx = model:GetAttribute("CamoFx")
	local extras: { Part } = {}
	if type(fx) ~= "string" then
		return {
			step = function(_t: number) end,
			destroy = function() end,
		}
	end
	local st = makeState(model, fx, parent)
	local s = st.size
	local rng = Random.new(7)
	-- after-images per atom
	local GHOSTS = 10
	local ghosts: { { Part } } = {}
	local history: { { Vector3 } } = {}
	for i, atom in st.atoms do
		ghosts[i], history[i] = {}, {}
		local d = atom.ball.Size.X
		for k = 1, GHOSTS do
			local ghostColor = if fx == "goat" then atom.ball.Color else Color3.fromRGB(255, 40 - k * 3, 10)
			local g = neonBall(parent, d * (1 - k / (GHOSTS + 2)), ghostColor)
			g.Transparency = 0.25 + 0.7 * k / GHOSTS
			table.insert(ghosts[i], g)
			table.insert(extras, g)
		end
	end
	-- stars / embers / glints: { ball, local offset, phase, speed }
	type Spark = { ball: Part, at: Vector3, phase: number, speed: number }
	local sparks: { Spark } = {}
	local count = if fx == "galaxy"
		then 22
		elseif fx == "hell" or fx == "satan" then 16
		elseif fx == "goat" then 34
		else 6
	local _, size = model:GetBoundingBox()
	for _ = 1, count do
		local color = if fx == "galaxy"
			then Color3.fromHSV(0.6 + rng:NextNumber() * 0.3, 0.3, 1)
			elseif fx == "hell" or fx == "satan" then Color3.fromRGB(255, rng:NextInteger(20, 90), 10)
			elseif fx == "goat" then GOAT_COLORS[rng:NextInteger(1, #GOAT_COLORS)]
			else Color3.new(1, 1, 1)
		local b = neonBall(parent, s * (if fx == "galaxy" then 0.012 else 0.016), color)
		local at = Vector3.new(
			(rng:NextNumber() - 0.5) * (size.X + 0.25 * s),
			(rng:NextNumber() - 0.5) * (size.Y + 0.25 * s),
			(rng:NextNumber() - 0.5) * (size.Z + 0.1 * s)
		)
		table.insert(sparks, { ball = b, at = at, phase = rng:NextNumber() * 10, speed = 0.6 + rng:NextNumber() })
		table.insert(extras, b)
	end
	return {
		step = function(t: number)
			colorStep(st, t)
			atomStep(st, t)
			pieceStep(st, t)
			for i, atom in st.atoms do
				local h = history[i]
				table.insert(h, 1, atom.ball.Position)
				if #h > GHOSTS * 2 then
					table.remove(h)
				end
				for k, g in ghosts[i] do
					local p = h[k * 2]
					g.Transparency = if p then 0.25 + 0.7 * k / GHOSTS else 1
					if p then
						g.Position = p
					end
				end
			end
			local cf = model:GetBoundingBox()
			for _, sp in sparks do
				local u = (t * sp.speed + sp.phase) % 1
				local at = sp.at
				if fx == "hell" or fx == "satan" then
					at += Vector3.new(0, u * 0.5 * s, 0) -- embers rise and fade
					sp.ball.Transparency = u
				elseif fx == "galaxy" or fx == "goat" then
					sp.ball.Transparency = 0.15 + 0.85 * (0.5 + 0.5 * math.sin((t * sp.speed + sp.phase) * 5))
				else
					sp.ball.Transparency = if u < 0.12 then 0.1 + u * 7 else 1 -- a quick glint now and then
				end
				sp.ball.Position = cf:PointToWorldSpace(at)
			end
		end,
		destroy = function()
			for _, a in st.atoms do
				a.ball:Destroy()
			end
			if st.piece then
				st.piece:Destroy()
			end
			for _, e in extras do
				e:Destroy()
			end
		end,
	}
end

function CamoFx.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(CamoPaint.FX_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(CamoPaint.FX_TAG):Connect(remove)
	for _, inst in CollectionService:GetTagged(CamoPaint.FX_TAG) do
		add(inst)
	end
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local t = os.clock()
		acc += dt
		local doColor = acc >= COLOR_STEP
		if doColor then
			acc = 0
		end
		local eye = camera.CFrame.Position
		for model, st in states do
			if model.Parent == nil then
				-- a holstered viewmodel (unparented) keeps its state; a destroyed gun is cleaned by `remove`
				for _, atom in st.atoms do
					atom.ball.Transparency = 1
				end
				setPieceVisible(st, false)
				continue
			end
			local near = (model:GetPivot().Position - eye).Magnitude <= FAR
			for _, atom in st.atoms do
				atom.ball.Transparency = if near then 0 else 1
			end
			setPieceVisible(st, near)
			if near then
				atomStep(st, t)
				pieceStep(st, t)
				if doColor then
					colorStep(st, t)
				end
			end
		end
	end)
end

return CamoFx
