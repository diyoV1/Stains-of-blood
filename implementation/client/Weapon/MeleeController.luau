--!strict
-- MeleeController (client, owner request 2026-12-05): the quick knife. Press the melee key (SETTINGS > KEY BINDS,
-- default H; gamepad R3): the gun dips out of view, the knife (real model: "Combat Knife" by San.Dro, CC BY,
-- ReplicatedStorage.SoBWeapons.slash_knife) comes up from the lower right, slashes right-to-left across the view, and
-- goes back down out of sight. The cut is sent to the server at HIT_AT (MeleeService decides the damage).
-- Keyframed in code (position + rotation channels, eased), like the gun animations (WeaponAnim).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MeleeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeleeConfig"))
local ViewmodelHide = require(script.Parent:WaitForChild("ViewmodelHide"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local MeleeController = {}

-- Gap step 23 (2026-12-05): lunge. The nearest live zombie within LUNGE_RANGE and LUNGE_ARC_DEG of where you look
-- pulls you in: your own character slides toward it during the wind-up and stops LUNGE_STOP studs short.
type Lunge = { from: Vector3, delta: Vector3, root: BasePart }
local lunge: Lunge? = nil

local function lungeTarget(root: BasePart, look: Vector3): Vector3?
	local folder = Workspace:FindFirstChild("Zombies")
	if folder == nil then
		return nil
	end
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 1e-3 then
		return nil
	end
	flatLook = flatLook.Unit
	local cosArc = math.cos(math.rad(MeleeConfig.LUNGE_ARC_DEG))
	local best: Vector3? = nil
	local bestDist = MeleeConfig.LUNGE_RANGE
	for _, z in folder:GetChildren() do
		if z:IsA("Model") and z:GetAttribute("Dead") ~= true then
			local zr = z:FindFirstChild("HumanoidRootPart")
			if zr and zr:IsA("BasePart") then
				local to = zr.Position - root.Position
				local flat = Vector3.new(to.X, 0, to.Z)
				local d = flat.Magnitude
				if
					d > MeleeConfig.LUNGE_STOP
					and d <= bestDist
					and math.abs(to.Y) < 4
					and flat.Unit:Dot(flatLook) >= cosArc
				then
					best = zr.Position
					bestDist = d
				end
			end
		end
	end
	return best
end

-- Keyframes: time (fraction of ANIM_TIME) -> camera-space pose of the knife grip.
-- p = position (studs, camera space), r = rotation (deg: pitch x, yaw y, roll z). Blade points along -Z.
type Key = { t: number, p: Vector3, r: Vector3 }
local KEYS: { Key } = {
	{ t = 0.0, p = Vector3.new(0.95, -1.35, -0.9), r = Vector3.new(-40, 30, -60) }, -- hidden, low right
	{ t = 0.16, p = Vector3.new(0.6, -0.4, -1.15), r = Vector3.new(10, 45, -75) }, -- raised, blade cocked right
	{ t = 0.3, p = Vector3.new(-0.05, -0.32, -1.55), r = Vector3.new(4, -5, -95) }, -- the cut, across the centre
	{ t = 0.44, p = Vector3.new(-0.6, -0.55, -1.2), r = Vector3.new(-12, -50, -110) }, -- follow-through, left
	{ t = 0.7, p = Vector3.new(-0.2, -1.1, -1.0), r = Vector3.new(-30, -20, -80) }, -- dropping away
	{ t = 1.0, p = Vector3.new(0.4, -1.6, -0.9), r = Vector3.new(-50, 10, -60) }, -- gone
}

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

local function poseAt(f: number): CFrame
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if f <= b.t then
			local u = smooth(math.clamp((f - a.t) / (b.t - a.t), 0, 1))
			local p = a.p:Lerp(b.p, u)
			local r = a.r:Lerp(b.r, u)
			return CFrame.new(p) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		end
	end
	local k = KEYS[#KEYS]
	return CFrame.new(k.p) * CFrame.Angles(math.rad(k.r.X), math.rad(k.r.Y), math.rad(k.r.Z))
end

-- Gun dip while the knife is out: 0 -> 1 -> 0 (fraction of the animation).
local function dipAt(f: number): number
	if f < 0.12 then
		return smooth(f / 0.12)
	elseif f > 0.75 then
		return smooth(1 - (f - 0.75) / 0.25)
	end
	return 1
end

type Piece = { part: BasePart, offset: CFrame }

-- Builds the first-person knife: the imported model (scaled, blade along -Z, grip at the origin) or a simple stand-in.
local function buildKnife(): (Model, { Piece })
	local model = Instance.new("Model")
	model.Name = "ViewKnife"
	local pieces: { Piece } = {}
	local folder = ReplicatedStorage:FindFirstChild("SoBWeapons")
	local source = folder and folder:FindFirstChild(MeleeConfig.MODEL_ID)
	local keep = source and source:FindFirstChild(MeleeConfig.KNIFE_KEEP, true)
	if keep and keep:IsA("BasePart") then
		-- knife v2: one textured mesh, blade along its -Z, handle at +Z
		local part = keep:Clone()
		for _, d in part:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		local s = MeleeConfig.KNIFE_LENGTH / math.max(part.Size.X, part.Size.Y, part.Size.Z)
		part.Size *= s
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = CFrame.new()
		local grip = CFrame.new(0, 0, part.Size.Z * MeleeConfig.KNIFE_GRIP)
		table.insert(pieces, { part = part, offset = grip:Inverse() })
		part.Parent = model
	elseif source and source:IsA("Model") then
		local copy = source:Clone()
		for _, d in copy:GetDescendants() do
			if d:IsA("SurfaceAppearance") or d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		local extent = copy:GetExtentsSize()
		local longest = math.max(extent.X, extent.Y, extent.Z)
		if longest > 0 then
			copy:ScaleTo(copy:GetScale() * MeleeConfig.KNIFE_LENGTH / longest)
		end
		-- grip = handle centre; forward = handle -> blade
		local handle: BasePart? = nil
		local blade: BasePart? = nil
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				local n = string.lower(d.Name)
				if string.find(n, "handle") then
					handle = d
				elseif string.find(n, "blade") then
					blade = d
				end
			end
		end
		local center = copy:GetPivot().Position
		local gripPos = if handle then handle.Position else center
		local tip = if blade then blade.Position else center + Vector3.new(0, 0, -1)
		local fwd = tip - gripPos
		if fwd.Magnitude < 1e-3 then
			fwd = Vector3.new(0, 0, -1)
		end
		local grip = CFrame.lookAt(gripPos, gripPos + fwd.Unit)
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				local n = string.lower(d.Name)
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				if string.find(n, "blade") or string.find(n, "metal") then
					d.Color = Color3.fromRGB(150, 152, 158)
					d.Material = Enum.Material.Metal
				else
					d.Color = Color3.fromRGB(34, 32, 30)
				end
				table.insert(pieces, { part = d, offset = grip:ToObjectSpace(d.CFrame) })
				d.Parent = model
			end
		end
		copy:Destroy()
	end
	if #pieces == 0 then
		-- stand-in: handle + blade
		local function part(size: Vector3, color: Color3, at: CFrame)
			local p = Instance.new("Part")
			p.Size = size
			p.Color = color
			p.Material = Enum.Material.Metal
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = model
			table.insert(pieces, { part = p, offset = at })
		end
		part(Vector3.new(0.09, 0.12, 0.38), Color3.fromRGB(34, 32, 30), CFrame.new(0, 0, 0.1))
		part(Vector3.new(0.03, 0.12, 0.6), Color3.fromRGB(160, 162, 168), CFrame.new(0, 0.01, -0.38))
	end
	return model, pieces
end

local started = false

function MeleeController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(MeleeConfig.REMOTES_FOLDER, 60)
		local r = folder and folder:WaitForChild(MeleeConfig.STAB_REMOTE, 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)

	local knife: Model? = nil
	local pieces: { Piece } = {}
	local swingStart = -math.huge
	local sent = true
	local lunged = false
	local lastPress = -math.huge

	-- 2026-12-05: the Butcher's Hook (KnifeUpgrade) looks different — a blood-dark, rust-red blade with a red glow edge
	local function dress(m: Model)
		if player:GetAttribute(MeleeConfig.UPGRADE_ATTRIBUTE) ~= true then
			return
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = d.Color:Lerp(Color3.fromRGB(110, 14, 10), 0.65)
				if d:IsA("MeshPart") then
					d.TextureID = ""
				end
			end
		end
		local glow = Instance.new("Highlight")
		glow.FillColor = Color3.fromRGB(160, 20, 10)
		glow.FillTransparency = 0.8
		glow.OutlineColor = Color3.fromRGB(255, 60, 30)
		glow.OutlineTransparency = 0.25
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Parent = m
	end
	local function ensureKnife()
		if knife == nil or knife.Parent == nil then
			if knife then
				knife:Destroy() -- rebuilt each swing so a fresh upgrade shows at once
			end
			local m, p = buildKnife()
			dress(m)
			knife, pieces = m, p
		end
	end
	-- rebuild once the real model arrives (the stand-in may have been built first)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("SoBWeapons", 120)
		if folder and folder:WaitForChild(MeleeConfig.MODEL_ID, 120) and knife then
			knife:Destroy()
			knife = nil
		end
	end)

	RunService:BindToRenderStep("SoB_Melee", Enum.RenderPriority.Camera.Value + 4, function()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		local t = os.clock() - swingStart
		local f = t / MeleeConfig.ANIM_TIME
		if f > 1 then
			if knife and knife.Parent then
				knife.Parent = nil
				ViewmodelHide.set("knife", false)
			end
			return
		end
		ensureKnife()
		local k = knife :: Model
		if k.Parent ~= cam then
			k.Parent = cam
		end
		local pose = cam.CFrame * poseAt(f)
		for _, piece in pieces do
			piece.part.CFrame = pose * piece.offset
		end
		ViewmodelHide.set("knife", dipAt(f) > 0.5)
		local l = lunge
		if l and l.root.Parent then
			local a = math.clamp(t / MeleeConfig.LUNGE_TIME, 0, 1)
			local pos = l.from + l.delta * a
			l.root.CFrame = CFrame.new(pos) * l.root.CFrame.Rotation
			if a >= 1 then
				lunge = nil
			end
		end
		if not sent and t >= MeleeConfig.HIT_AT then
			sent = true
			if remote then
				remote:FireServer(cam.CFrame.Position, cam.CFrame.LookVector, lunged)
			end
		end
	end)

	KeyBind.bind(
		"SoB_Melee",
		"melee",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			local turned = player:GetAttribute("Turned")
			if turned == "husk" or turned == "boss" then -- D-139: TurnedController has the claws
				return Enum.ContextActionResult.Pass
			end
			local life = player:GetAttribute("LifeState")
			if life ~= nil and life ~= "Alive" then
				return Enum.ContextActionResult.Sink
			end
			local now = os.clock()
			if now - lastPress < MeleeConfig.COOLDOWN then
				return Enum.ContextActionResult.Sink
			end
			lastPress = now
			swingStart = now
			sent = false
			lunged = false
			lunge = nil
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local cam = Workspace.CurrentCamera
			if root and root:IsA("BasePart") and cam then
				local target = lungeTarget(root, cam.CFrame.LookVector)
				if target then
					local to = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
					local travel = math.min(MeleeConfig.LUNGE_TRAVEL, to.Magnitude - MeleeConfig.LUNGE_STOP)
					-- never through a wall: stop 1.5 studs before anything solid on the way (zombies ignored)
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					local ignore: { Instance } = { character :: Model }
					local zombies = Workspace:FindFirstChild("Zombies")
					if zombies then
						table.insert(ignore, zombies)
					end
					params.FilterDescendantsInstances = ignore
					if travel > 0 then
						local hit = Workspace:Raycast(root.Position, to.Unit * (travel + 1.5), params)
						if hit then
							travel = math.min(travel, hit.Distance - 1.5)
						end
					end
					if travel > 0.5 then
						lunge = { from = root.Position, delta = to.Unit * travel, root = root }
						lunged = true
					end
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		true,
		{ (Enum.KeyCode :: any)[MeleeConfig.GAMEPAD_KEY] },
		Enum.ContextActionPriority.High.Value,
		function()
			game:GetService("ContextActionService"):SetTitle("SoB_Melee", "Knife")
		end
	)
end

return MeleeController
