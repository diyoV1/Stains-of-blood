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
	nf.Parent = Workspace.CurrentCamera or Workspace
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
	local atoms: { Atom } = {}
	if fx == "hell" or fx == "goat" then
		for i = 1, ATOMS do
			local atom = makeAtom(s, i, atomParent)
			if fx == "goat" then
				atom.ball.Color = GOAT_COLORS[(i - 1) % #GOAT_COLORS + 1]
			end
			table.insert(atoms, atom)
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
		if st.fx == "hell" then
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
		h.OutlineTransparency = if st.fx == "hell" or st.fx == "goat"
			then 0.35 - 0.35 * pulse
			else 0.15 + 0.15 * math.sin(t * 2)
		h.FillTransparency = if st.fx == "hell" or st.fx == "goat" then 0.9 - 0.15 * pulse else 0.88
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
			l.Brightness = 2 + 2 * pulse
			l.Color = goatColor(t * 0.25)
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
			l.Brightness = 1.2 + 1.6 * pulse
		end
	end
end

local function atomStep(st: State, t: number)
	if #st.atoms == 0 then
		return
	end
	local cf = st.model:GetBoundingBox()
	local a, b = 0.55 * st.size, 0.2 * st.size -- ellipse radii: along the gun / around it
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
	local count = if fx == "galaxy" then 22 elseif fx == "hell" then 16 elseif fx == "goat" then 34 else 6
	local _, size = model:GetBoundingBox()
	for _ = 1, count do
		local color = if fx == "galaxy"
			then Color3.fromHSV(0.6 + rng:NextNumber() * 0.3, 0.3, 1)
			elseif fx == "hell" then Color3.fromRGB(255, rng:NextInteger(20, 90), 10)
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
				if fx == "hell" then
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
				continue
			end
			local near = (model:GetPivot().Position - eye).Magnitude <= FAR
			for _, atom in st.atoms do
				atom.ball.Transparency = if near then 0 else 1
			end
			if near then
				atomStep(st, t)
				if doColor then
					colorStep(st, t)
				end
			end
		end
	end)
end

return CamoFx
