--!strict
-- GrenadeController (client, 2026-12-04; animated 2026-12-05, owner: "throwing a grenade must have an animation: you
-- open the bomb, and if you hold it, it marks where it will land, then you throw it"):
--   * PRESS the grenade key (SETTINGS > KEY BINDS, default T; gamepad R1): the gun goes down, the grenade (real model:
--     "M67 Fragmentation Grenade" by Vextin, CC BY 4.0) comes up and you pull the pin (the ring flies off).
--   * HOLD: the grenade is pulled back, a dotted arc shows its flight and a red ring marks where it lands (the inner
--     dot = the impact, the faint ring = the blast radius).
--   * RELEASE: the arm swings and the grenade leaves the hand; the gun comes back. A quick tap does all of it.
-- Sends intent only (eye position + look direction) at the release; GrenadeService checks everything and throws the
-- real grenade with the same launch numbers (GrenadeConfig.logic.launch), so the marker shows where it really lands
-- (first impact; it may roll a little after). Menus, death or running out cancel without throwing.
-- Gap step 8 (2026-12-05): the same thrower, a second time, for the Wailing Doll lure (LureConfig: key Z, gamepad
-- D-pad left, attribute "Lures", sent with kind "lure"); no pin, the doll in hand. Only one throwable at a time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Grenade = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))
local C = Grenade.config
local L = Grenade.logic
local Lure = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LureConfig"))
local LureModel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LureModel"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
local ViewmodelHide = require(script.Parent:WaitForChild("ViewmodelHide"))

local GrenadeController = {}

type Piece = { part: BasePart, offset: CFrame }

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function pose(p: Vector3, r: Vector3): CFrame
	return CFrame.new(p) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
end

local function lerpPose(ap: Vector3, ar: Vector3, bp: Vector3, br: Vector3, u: number): CFrame
	local k = smooth(u)
	return pose(ap:Lerp(bp, k), ar:Lerp(br, k))
end

-- camera-space poses of the grenade
local LOW_P, LOW_R = Vector3.new(0.7, -1.3, -0.9), Vector3.new(-30, 20, 10)
local UP_P, UP_R = Vector3.new(0.32, -0.42, -1.05), Vector3.new(10, 15, 0) -- in front, pin up: pulling
local BACK_P, BACK_R = Vector3.new(0.62, -0.28, -0.7), Vector3.new(-25, 25, 15) -- cocked back over the shoulder
local OUT_P, OUT_R = Vector3.new(0.05, -0.05, -2.2), Vector3.new(30, 0, 0) -- leaving the hand

local function plainPart(size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- First-person throwable: `source` (a fresh copy, consumed) scaled to `length` on its longest side, centred on its
-- box; a stand-in ball when there is no source.
local function buildView(source: Model?, length: number): (Model, { Piece })
	local model = Instance.new("Model")
	model.Name = "ViewGrenade"
	local pieces: { Piece } = {}
	if source then
		local copy = source
		for _, d in copy:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		local extent = copy:GetExtentsSize()
		local longest = math.max(extent.X, extent.Y, extent.Z)
		if longest > 0 then
			copy:ScaleTo(copy:GetScale() * length / longest)
		end
		local cf, size = copy:GetBoundingBox()
		-- the model's long axis is "up" (pin on top): put the box centre at the origin
		local up = if size.Y >= size.X and size.Y >= size.Z
			then cf.UpVector
			elseif size.X >= size.Z then cf.RightVector
			else cf.LookVector
		local centre = CFrame.lookAt(
			cf.Position,
			cf.Position + (if math.abs(up.Y) > 0.9 then cf.LookVector else Vector3.yAxis),
			up
		)
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
				table.insert(pieces, { part = d, offset = centre:ToObjectSpace(d.CFrame) })
				d.Parent = model
			end
		end
		copy:Destroy()
	end
	if #pieces == 0 then
		local ball = plainPart(Vector3.new(0.3, 0.36, 0.3), Color3.fromRGB(60, 70, 45))
		ball.Shape = Enum.PartType.Ball
		ball.Parent = model
		table.insert(pieces, { part = ball, offset = CFrame.new() })
	end
	return model, pieces
end

local function buildGrenade(): (Model, { Piece })
	local folder = ReplicatedStorage:FindFirstChild("SoBWeapons")
	local source = folder and folder:FindFirstChild(C.MODEL_ID)
	return buildView(if source and source:IsA("Model") then source:Clone() else nil, C.VIEW_LENGTH)
end

local function buildDoll(): (Model, { Piece })
	return buildView(LureModel.build(Lure.config.VIEW_HEIGHT), Lure.config.VIEW_HEIGHT)
end

type Spec = {
	name: string, -- ContextAction / RenderStep / ViewmodelHide name
	action: string, -- KeybindConfig action id
	gamepad: Enum.KeyCode,
	attribute: string, -- Player attribute holding the count
	kind: string?, -- 3rd remote argument (nil = frag)
	build: () -> (Model, { Piece }),
	waitModelId: string?, -- rebuild the view once this SoBWeapons model has downloaded
	pin: boolean,
	blastRadius: number,
}

local holding: string? = nil -- name of the thrower that is out (only one at a time)
local started = false

local function makeThrower(spec: Spec)
	local player = Players.LocalPlayer
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 60)
		local r = folder and folder:WaitForChild(C.THROW_REMOTE, 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		else
			warn("[GrenadeController] no throw remote")
		end
	end)

	-------------------------------------------------------------------- visuals (local only, under the camera)
	local view: Model? = nil
	local pieces: { Piece } = {}
	task.spawn(function()
		-- rebuild once the real model has downloaded
		local folder = ReplicatedStorage:WaitForChild("SoBWeapons", 120)
		if spec.waitModelId == nil then
			return
		end
		if folder and folder:WaitForChild(spec.waitModelId, 120) and view then
			view:Destroy()
			view = nil
		end
	end)
	local ring = plainPart(Vector3.new(0.025, 0.13, 0.13), Color3.fromRGB(175, 175, 180))
	ring.Shape = Enum.PartType.Cylinder
	ring.Name = "PinRing"

	local arcFolder = Instance.new("Folder")
	arcFolder.Name = "GrenadeArc"
	local dots: { Part } = {}
	for i = 1, C.ARC_DOTS do
		local d = plainPart(Vector3.one * 0.14, Color3.fromRGB(255, 150, 60), Enum.Material.Neon)
		d.Shape = Enum.PartType.Ball
		d.Transparency = 0.15 + 0.6 * (i / C.ARC_DOTS)
		d.Parent = arcFolder
		table.insert(dots, d)
	end
	local impact = plainPart(Vector3.new(0.08, 2.2, 2.2), Color3.fromRGB(255, 50, 30), Enum.Material.Neon)
	impact.Shape = Enum.PartType.Cylinder
	impact.Transparency = 0.25
	impact.Parent = arcFolder
	local blast = plainPart(
		Vector3.new(0.05, spec.blastRadius * 2, spec.blastRadius * 2),
		Color3.fromRGB(255, 60, 30),
		Enum.Material.Neon
	)
	blast.Shape = Enum.PartType.Cylinder
	blast.Transparency = 0.88
	blast.Parent = arcFolder

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.CollisionGroup = "ZombieCorpses" -- the thrown grenade's group: hits the world only
	rayParams.IgnoreWater = true

	-- Draws the predicted flight; hides it when `show` is false.
	local function drawArc(show: boolean, cam: Camera)
		if not show then
			arcFolder.Parent = nil
			return
		end
		arcFolder.Parent = cam
		local ignore: { Instance } = { cam }
		if player.Character then
			table.insert(ignore, player.Character)
		end
		local grenades = Workspace:FindFirstChild("Grenades")
		if grenades then
			table.insert(ignore, grenades)
		end
		rayParams.FilterDescendantsInstances = ignore
		local start, vel = L.launch(cam.CFrame.Position, cam.CFrame.LookVector)
		local g = Workspace.Gravity
		local prev = start
		local hit: RaycastResult? = nil
		local used = 0
		local t = 0
		while t < C.ARC_MAX_TIME and hit == nil do
			t += C.ARC_STEP
			local nextP = L.arcPoint(start, vel, g, t)
			hit = Workspace:Raycast(prev, nextP - prev, rayParams)
			prev = if hit then hit.Position else nextP
			used += 1
			-- one dot every few steps
			local idx = math.ceil(used / 2)
			if used % 2 == 0 and idx <= #dots then
				dots[idx].CFrame = CFrame.new(prev)
				dots[idx].Parent = arcFolder
			end
		end
		for i = math.floor(used / 2) + 1, #dots do
			dots[i].Parent = nil
		end
		if hit then
			local n = hit.Normal
			-- cylinder axis is X: point it along the surface normal
			local side = if math.abs(n.X) < 0.9 then n:Cross(Vector3.xAxis).Unit else n:Cross(Vector3.zAxis).Unit
			local at = CFrame.fromMatrix(hit.Position + n * 0.05, n, side)
			impact.CFrame = at
			blast.CFrame = at
			impact.Parent = arcFolder
			blast.Parent = arcFolder
		else
			impact.Parent = nil
			blast.Parent = nil
		end
	end

	-------------------------------------------------------------------- state
	local phase: "idle" | "pull" | "hold" | "throw" = "idle"
	local phaseStart = 0
	local releaseQueued = false
	local sent = false
	-- gap step 24 (2026-12-05): cooking (frag only). The fuse runs from the moment the pin is out; the time held is
	-- sent with the throw; held for the whole fuse it goes off in the hand. A small countdown shows under the crosshair.
	local cooks = spec.kind == nil
	local cookStart: number? = nil
	local cookGui = Instance.new("ScreenGui")
	cookGui.Name = spec.name .. "_Cook"
	cookGui.ResetOnSpawn = false
	cookGui.IgnoreGuiInset = true
	cookGui.DisplayOrder = 6
	local cookLabel = Instance.new("TextLabel")
	cookLabel.AnchorPoint = Vector2.new(0.5, 0)
	cookLabel.Position = UDim2.fromScale(0.5, 0.56)
	cookLabel.Size = UDim2.fromScale(0.1, 0.03)
	cookLabel.BackgroundTransparency = 1
	cookLabel.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	cookLabel.TextScaled = true
	cookLabel.TextStrokeTransparency = 0.3
	cookLabel.Visible = false
	cookLabel.Parent = cookGui
	if cooks then
		cookGui.Parent = player:WaitForChild("PlayerGui")
	end
	local function cooked(): number
		return if cookStart then os.clock() - (cookStart :: number) else 0
	end

	local function alive(): boolean
		local life = player:GetAttribute("LifeState")
		local turned = player:GetAttribute("Turned")
		if turned == "husk" or turned == "boss" then -- D-139
			return false
		end
		return (life == nil or life == "Alive") and player:GetAttribute("MenuOpen") ~= true
	end

	local function setPhase(p: "idle" | "pull" | "hold" | "throw")
		phase = p
		phaseStart = os.clock()
		if p == "hold" and cookStart == nil then
			cookStart = os.clock()
		elseif p == "idle" or p == "pull" then
			cookStart = nil
		end
		if p == "idle" then
			if holding == spec.name then
				holding = nil
			end
		else
			holding = spec.name
		end
	end

	local function cancel()
		setPhase("idle")
		releaseQueued = false
		cookLabel.Visible = false
	end

	RunService:BindToRenderStep(spec.name, Enum.RenderPriority.Camera.Value + 4, function()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		if phase ~= "idle" and not alive() then
			cancel()
		end
		if phase == "idle" then
			if view and view.Parent then
				view.Parent = nil
			end
			ring.Parent = nil
			drawArc(false, cam)
			ViewmodelHide.set(spec.name, false)
			return
		end
		if view == nil or view.Parent == nil then
			local m, p = spec.build()
			view, pieces = m, p
		end
		local v = view :: Model
		v.Parent = cam
		ViewmodelHide.set(spec.name, true)
		local t = os.clock() - phaseStart
		local local_: CFrame
		local ringOffset: CFrame? = CFrame.new(0, C.VIEW_LENGTH * 0.52, 0.06) * CFrame.Angles(0, math.rad(90), 0)
		if phase == "pull" then
			local u = t / C.PIN_TIME
			local_ = lerpPose(LOW_P, LOW_R, UP_P, UP_R, u / 0.55)
			if u > 0.6 then
				-- the pin is yanked off to the left and drops away
				local k = (u - 0.6) / 0.4
				ringOffset = CFrame.new(-0.5 * k, C.VIEW_LENGTH * 0.52 + 0.15 * k - 0.6 * k * k, 0.06)
					* CFrame.Angles(k * 3, math.rad(90), k * 2)
			end
			if u >= 1 then
				setPhase("hold")
				if releaseQueued then
					setPhase("throw")
					sent = false
				end
			end
		elseif phase == "hold" then
			if cooks and cooked() >= C.FUSE then
				-- held too long: it goes off in the hand
				if remote then
					remote:FireServer(cam.CFrame.Position, cam.CFrame.LookVector, spec.kind, C.FUSE)
				end
				cookLabel.Visible = false
				cancel()
				return
			end
			local u = math.min(1, t / 0.18)
			local_ = lerpPose(UP_P, UP_R, BACK_P, BACK_R, u) * CFrame.new(0, math.sin(os.clock() * 3) * 0.01, 0)
			ringOffset = nil
		else -- throw
			local u = t / C.THROW_TIME
			local_ = lerpPose(BACK_P, BACK_R, OUT_P, OUT_R, u / (C.RELEASE_AT / C.THROW_TIME))
			ringOffset = nil
			if not sent and t >= C.RELEASE_AT then
				sent = true
				if remote then
					remote:FireServer(
						cam.CFrame.Position,
						cam.CFrame.LookVector,
						spec.kind,
						if cooks then cooked() else nil
					)
				end
			end
			if t >= C.RELEASE_AT then
				v.Parent = nil
			end
			if u >= 1 then
				cancel()
				return
			end
		end
		local world = cam.CFrame * local_
		for _, piece in pieces do
			piece.part.CFrame = world * piece.offset
		end
		if ringOffset and spec.pin then
			ring.CFrame = world * ringOffset
			ring.Parent = cam
		else
			ring.Parent = nil
		end
		drawArc(phase == "hold", cam)
		local left = C.FUSE - cooked()
		cookLabel.Visible = cooks and phase == "hold" and cookStart ~= nil
		cookLabel.Text = string.format("%.1f", math.max(0, left))
		cookLabel.TextColor3 = if left < 0.7 then Color3.fromRGB(255, 70, 40) else Color3.fromRGB(255, 220, 160)
	end)

	KeyBind.bind(
		spec.name,
		spec.action,
		function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				local count = player:GetAttribute(spec.attribute)
				local busy = holding ~= nil and holding ~= spec.name
				if busy or phase ~= "idle" or type(count) ~= "number" or count < 1 or not alive() then
					return Enum.ContextActionResult.Sink
				end
				releaseQueued = false
				setPhase("pull")
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				if phase == "pull" then
					releaseQueued = true
				elseif phase == "hold" then
					setPhase("throw")
					sent = false
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ spec.gamepad }
	)
end

function GrenadeController.start()
	if started then
		return
	end
	started = true
	makeThrower({
		name = "SoB_Grenade",
		action = "grenade",
		gamepad = (Enum.KeyCode :: any)[C.GAMEPAD_KEY],
		attribute = C.ATTRIBUTE,
		kind = nil,
		build = buildGrenade,
		waitModelId = C.MODEL_ID,
		pin = true,
		blastRadius = C.RADIUS,
	})
	makeThrower({
		name = "SoB_Lure",
		action = Lure.config.KEY_ACTION,
		gamepad = (Enum.KeyCode :: any)[Lure.config.GAMEPAD_KEY],
		attribute = Lure.config.ATTRIBUTE,
		kind = Lure.config.KIND,
		build = buildDoll,
		waitModelId = nil,
		pin = false,
		blastRadius = Lure.config.BLAST_RADIUS,
	})
end

return GrenadeController
