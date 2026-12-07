--!strict
-- ExtractionService (server, D-124): the rescue / extraction ending (rules in ExtractionConfig).
--   * The Rescue Radio (our own part shapes) stands beside the first player spawn. Its prompt (hold F) works when the
--     folder ReplicatedStorage.Extraction State is "Ready" and a round is running or between rounds; it costs Blood.
--   * Inbound: CALL_TIME s, then Boarding for BOARD_TIME s at the landing zone: the opened zone (ZoneService) farthest
--     from the radio, on its floor. A smoke flare, a beam and a ring mark it; a part tagged for the tracker phone points
--     there ("Landing zone", mission "Extraction").
--   * When the rescue leaves: every player alive inside LZ_RADIUS gets Extracted = true and the bonus XP; with at least
--     one aboard the game ends (RoundService.endByExtraction). Nobody aboard -> "Cooldown" until the next round.
-- A game over or a new game cancels a call. Zombie maps only (Main.server).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ex = require(Shared:WaitForChild("ExtractionConfig"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))
local ZoneService = require(script.Parent:WaitForChild("ZoneService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local InteractionService = require(script.Parent:WaitForChild("InteractionService"))
local RoundService = require(script.Parent:WaitForChild("RoundService"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

local C, L = Ex.config, Ex.logic

local ExtractionService = {}

local folder: Folder
local radio: BasePart? = nil
local prompt: ProximityPrompt? = nil
local lzModel: Model? = nil
local callToken = 0
local cooldownRound: number? = nil
local started = false

local function setState(name: string, endsAt: number?)
	folder:SetAttribute("State", name)
	folder:SetAttribute("EndsAt", endsAt or 0)
	if prompt then
		prompt.Enabled = name == "Ready"
		prompt.ObjectText = if name == "Ready"
			then string.format("Rescue Radio  %d %s", C.CALL_COST, EconomyConfig.CURRENCY_NAME)
			else "Rescue Radio"
	end
end

local function notifyAll(text: string)
	local stamp = tostring(os.clock())
	for _, p in Players:GetPlayers() do
		p:SetAttribute("NoticeToast", text .. "|" .. stamp)
	end
end

local function floorBelow(at: Vector3, depth: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		table.insert(ignore, zombies)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at, Vector3.new(0, -depth, 0), params)
	return if hit then hit.Position else at - Vector3.new(0, depth / 2, 0)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Parent = parent
	return p
end

-- the opened zone farthest from the radio, as a floor point (nil without zones)
local function landingPoint(from: Vector3): Vector3?
	local active: { [string]: boolean } = {}
	for _, id in ZoneService.getActiveZones() do
		active[id] = true
	end
	local best: Vector3? = nil
	local bestD = -1
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if active[z.zoneId] and typeof(ref) == "Instance" and ref:IsA("BasePart") then
			local d = (ref.Position - from).Magnitude
			if d > bestD then
				best, bestD = ref.Position, d
			end
		end
	end
	if best == nil then
		return nil
	end
	return floorBelow(best + Vector3.new(0, 4, 0), 80)
end

local function clearLz()
	if lzModel then
		lzModel:Destroy()
		lzModel = nil
	end
end

local function buildLz(at: Vector3, boarding: boolean)
	clearLz()
	local m = Instance.new("Model")
	m.Name = "SoB_LandingZone"
	local flare = Color3.fromRGB(255, 70, 40)
	local ring = part(
		m,
		"Ring",
		Vector3.new(0.2, C.LZ_RADIUS * 2, C.LZ_RADIUS * 2),
		CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		if boarding then Color3.fromRGB(120, 255, 140) else flare,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.75
	local beam = part(
		m,
		"Beam",
		Vector3.new(120, 1.2, 1.2),
		CFrame.new(at + Vector3.new(0, 60, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		if boarding then Color3.fromRGB(120, 255, 140) else flare,
		Enum.Material.Neon
	)
	beam.Shape = Enum.PartType.Cylinder
	beam.Transparency = 0.55
	local can =
		part(m, "Flare", Vector3.new(0.5, 0.8, 0.5), CFrame.new(at + Vector3.new(0, 0.4, 0)), flare, Enum.Material.Neon)
	local smoke = Instance.new("Smoke")
	smoke.Color = flare
	smoke.Opacity = 0.35
	smoke.RiseVelocity = 8
	smoke.Size = 3
	smoke.Parent = can
	local light = Instance.new("PointLight")
	light.Color = flare
	light.Range = 24
	light.Brightness = 2
	light.Parent = can
	-- the tracker phone points here
	local marker =
		part(m, "Objective", Vector3.one, CFrame.new(at + Vector3.new(0, 2, 0)), flare, Enum.Material.SmoothPlastic)
	marker.Transparency = 1
	marker:SetAttribute(PhoneConfig.LABEL_ATTR, if boarding then "BOARD NOW" else "Landing zone")
	marker:SetAttribute(PhoneConfig.PRIORITY_ATTR, 0)
	marker:SetAttribute(PhoneConfig.MISSION_ATTR, "Extraction")
	CollectionService:AddTag(marker, PhoneConfig.TAG)
	m.Parent = Workspace
	lzModel = m
end

local function cancel(reason: string?)
	callToken += 1
	clearLz()
	folder:SetAttribute("Point", nil)
	folder:SetAttribute("CallerName", nil)
	setState(L.idleState(RoundService.getRound(), cooldownRound))
	if reason then
		notifyAll(reason)
	end
end

local function isAlive(p: Player): boolean
	local life = p:GetAttribute("LifeState")
	local character = p.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	return (life == nil or life == "Alive") and hum ~= nil and hum.Health > 0
end

local function call(caller: Player)
	local r = radio
	if r == nil then
		return
	end
	local at = landingPoint(r.Position)
	if at == nil then
		return
	end
	callToken += 1
	local token = callToken
	local now = Workspace:GetServerTimeNow()
	folder:SetAttribute("Point", at)
	folder:SetAttribute("CallerName", caller.DisplayName)
	setState("Inbound", now + C.CALL_TIME)
	buildLz(at, false)
	notifyAll(string.format("%s called the rescue. It lands in %s.", caller.DisplayName, L.clock(C.CALL_TIME)))
	task.delay(C.CALL_TIME, function()
		if callToken ~= token then
			return
		end
		setState("Boarding", Workspace:GetServerTimeNow() + C.BOARD_TIME)
		buildLz(at, true)
		notifyAll(string.format("The rescue is down. Get in the circle: it leaves in %d s!", C.BOARD_TIME))
		task.delay(C.BOARD_TIME, function()
			if callToken ~= token then
				return
			end
			local aboard: { Player } = {}
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if isAlive(p) and root and root:IsA("BasePart") then
					local d = root.Position - at
					if L.inside(d.X, d.Y, d.Z) then
						table.insert(aboard, p)
					end
				end
			end
			if #aboard == 0 then
				cooldownRound = RoundService.getRound()
				cancel("The rescue left without anyone. The radio works again next round.")
				return
			end
			local round = RoundService.getRound()
			local xp = L.xpFor(round)
			for _, p in Players:GetPlayers() do
				local ok = table.find(aboard, p) ~= nil
				p:SetAttribute("Extracted", ok)
				if ok then
					ProfileService.addXp(p, xp)
				end
			end
			callToken += 1
			clearLz()
			setState("Locked")
			RoundService.endByExtraction()
		end)
	end)
end

local function buildRadio()
	if not MapMarkers.hasMap() then
		return
	end
	local spawns = MapMarkers.getPlayerSpawns()
	local first = spawns[1]
	local ref = first and first.ref
	if typeof(ref) ~= "Instance" or not ref:IsA("BasePart") then
		return
	end
	local base = floorBelow(ref.Position + ref.CFrame.RightVector * 5 + Vector3.new(0, 3, 0), 20)
	local m = Instance.new("Model")
	m.Name = "SoB_RescueRadio"
	local cf = CFrame.new(base) * CFrame.Angles(0, select(2, ref.CFrame:ToEulerAnglesYXZ()), 0)
	local crate = part(
		m,
		"Crate",
		Vector3.new(2.2, 1.6, 1.4),
		cf * CFrame.new(0, 0.8, 0),
		Color3.fromRGB(58, 64, 46),
		Enum.Material.Metal
	)
	part(
		m,
		"Face",
		Vector3.new(1.8, 1, 0.1),
		cf * CFrame.new(0, 0.9, -0.72),
		Color3.fromRGB(24, 24, 22),
		Enum.Material.Metal
	)
	part(
		m,
		"Dial",
		Vector3.new(0.3, 0.3, 0.12),
		cf * CFrame.new(-0.5, 1, -0.78),
		Color3.fromRGB(255, 160, 60),
		Enum.Material.Neon
	)
	part(
		m,
		"Antenna",
		Vector3.new(0.08, 3, 0.08),
		cf * CFrame.new(0.8, 3, 0.4),
		Color3.fromRGB(40, 40, 40),
		Enum.Material.Metal
	)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = "Call rescue"
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.HoldDuration = 1
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = EconomyConfig.PROMPT_DISTANCE
	pp.Parent = crate
	pp.Triggered:Connect(function(player: Player)
		local stateFolder = ReplicatedStorage:FindFirstChild("GameState")
		local roundState = stateFolder and stateFolder:GetAttribute("RoundState")
		if not L.canCall(folder:GetAttribute("State") :: string, roundState :: string) or not isAlive(player) then
			return
		end
		if not InteractionService.canBuy(player, crate, EconomyConfig.PROMPT_DISTANCE + 3) then
			return
		end
		if EconomyService.trySpend(player, C.CALL_COST, "extraction") then
			call(player)
		end
	end)
	m.Parent = Workspace
	radio = crate
	prompt = pp
end

function ExtractionService.init()
	local f = Instance.new("Folder")
	f.Name = C.FOLDER
	f.Parent = ReplicatedStorage
	folder = f
	setState("Locked")
end

function ExtractionService.start()
	if started then
		return
	end
	started = true
	buildRadio()
	setState("Locked")
	RoundService.RoundStarted.connect(function(round: number)
		local s = folder:GetAttribute("State")
		if s == "Inbound" or s == "Boarding" then
			return
		end
		local before = s
		setState(L.idleState(round, cooldownRound))
		if before == "Locked" and folder:GetAttribute("State") == "Ready" then
			notifyAll(string.format("The Rescue Radio at the start works now (%d Blood).", C.CALL_COST))
		end
	end)
	RoundService.GameOver.connect(function()
		cancel(nil)
	end)
	RoundService.GameStarted.connect(function()
		cooldownRound = nil
		for _, p in Players:GetPlayers() do
			p:SetAttribute("Extracted", nil)
		end
		cancel(nil)
		setState("Locked")
	end)
end

return ExtractionService
