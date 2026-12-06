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

local function makeAtom(s: number, i: number): Atom
	local ball = Instance.new("Part")
	ball.Name = "Atom"
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 24, 12)
	local d = math.max(0.05 * s, 0.04)
	ball.Size = Vector3.new(d, d, d)
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, d * 0.5, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -d * 0.5, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.35
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 50, 20), Color3.fromRGB(140, 0, 0))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = ball
	ball.Parent = folder()
	-- each atom on its own ring, tilted 60 degrees further round the gun's long axis (Z of the bounding box)
	local plane = CFrame.Angles(0, 0, math.rad(60 * (i - 1))) * CFrame.Angles(math.rad(70), 0, 0)
	return { ball = ball, plane = plane, speed = 2.2 + 0.5 * i, phase = i * 2.1 }
end

local function add(inst: Instance)
	if not inst:IsA("Model") or states[inst] then
		return
	end
	local fx = inst:GetAttribute("CamoFx")
	if type(fx) ~= "string" then
		return
	end
	local model = inst :: Model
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
		table.insert(parts, {
			part = p,
			u = (p.Position - cf.Position):Dot(axis) / length + 0.5,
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
	if fx == "hell" then
		for i = 1, ATOMS do
			table.insert(atoms, makeAtom(s, i))
		end
	end
	states[model] = { model = model, fx = fx, parts = parts, size = s, light = light, atoms = atoms }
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

local function colorStep(st: State, t: number)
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
