--!strict
-- StoryService (server, D-107, architecture/story-mode.md): runs a STORY chapter (StoryConfig) when ReplicatedStorage
-- attribute StoryChapter is set (MapSelect, menu PLAY > STORY). Does nothing otherwise.
-- Each step starts with the contact's texts (to every client: Story.Event ("text", contact, text)), shows its goal
-- (Story attributes Step, StepId, Title, Goal) and ends when its condition holds (checked every TICK s):
--   intro wait · round reached · power on (GameState PowerOn) · quest items found / altar charged (GameState
--   QuestStage) · wonder weapon claimed (QuestService.Claimed) · bell rung + horde survived · sigils fed · rite won
--   (RoundService.Victory) · ending (epilogue to clients, story XP + profile flag once per player).
-- A step whose map feature is missing (no quest on the map, no power switch) is skipped with a warning.
-- Story targets the phone tracks (PhoneConfig tag, priority StoryConfig.OBJECTIVE_PRIORITY) live in Workspace.Story.
-- A new game (RoundService.GameStarted, e.g. after a wipe) restarts the chapter from step 1.
-- Security: no client input besides ProximityPrompts (server-checked: alive, in reach).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryConfig = require(Shared:WaitForChild("StoryConfig"))
local PhoneConfig = require(Shared:WaitForChild("PhoneConfig"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local L = StoryConfig.logic

local StoryService = {}

local TICK = 0.5
local TEXT_GAP = 2.8 -- s between two texts of one step
local REACH = 12

type Deps = {
	roundSignals: any, -- RoundService (GameStarted, RoundStarted, Victory, getRound)
	questClaimed: any, -- QuestService.Claimed
	startHarvest: () -> boolean,
	spawnSpecial: (round: number) -> any,
	aliveCount: () -> number,
	zombieDamaged: any, -- DamageService.ZombieDamaged
	addStat: (Player, string, number) -> (),
	addXp: (Player, number) -> (),
	-- D-128
	playCutscene: ((ids: { string }, onDone: () -> ()) -> boolean)?,
	cancelCutscene: (() -> ())?,
	applyVariant: ((
		id: number,
		variant: string,
		healthMult: number,
		scale: number,
		color: Color3,
		attrs: any
	) -> boolean)?,
	npcDied: any?, -- NPCService.Died
	award: ((Player, number, string?) -> any)?,
}

local deps: Deps? = nil
local chapter: StoryConfig.Chapter? = nil
local folder: Folder
local event: RemoteEvent
local world: Folder? = nil
local stepIndex = 0
local token = 0
local stepStart = 0
local claimed = false
local victory = false
local paid: { [number]: boolean } = {}

-- bell step
local bellPhase = "" -- "ring" | "hold" | "done"
local bellUntil = 0
-- sigil step
local sigils: { { pad: BasePart, at: Vector3, count: number } } = {}
-- D-128 steps
local cutsceneDone = false
type Terminal = { pad: BasePart, at: number? }
local terminals: { Terminal } = {}
local holdPoint: Vector3? = nil
local holdLeft = 0
local carry: { item: BasePart?, by: Player?, goal: Vector3?, delivered: boolean } = { delivered = false }
local hunt: { id: number?, dead: boolean, tries: number } = { dead = false, tries = 0 }

------------------------------------------------------------------------------------------------ helpers

local function gameState(): Instance?
	return ReplicatedStorage:FindFirstChild("GameState")
end

local function stepNow(): StoryConfig.Step?
	local c = chapter
	return if c then c.steps[stepIndex] else nil
end

local function setGoal(have: number?, need: number?)
	local step = stepNow()
	if step then
		folder:SetAttribute("Goal", L.goalText(step, have, need))
	end
end

local function clearWorld()
	local w = world
	if w then
		w:ClearAllChildren()
	end
	table.clear(sigils)
	table.clear(terminals)
	holdPoint = nil
	if carry.by then
		carry.by:SetAttribute("StoryCarryMult", nil)
	end
	carry = { delivered = false }
end

local function worldFolder(): Folder
	local w = world
	if w and w.Parent then
		return w
	end
	local f = Instance.new("Folder")
	f.Name = "Story"
	f.Parent = Workspace
	world = f
	return f
end

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.CFrame = at
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = worldFolder()
	return p
end

local function trackable(p: BasePart, label: string)
	p:SetAttribute(PhoneConfig.LABEL_ATTR, label)
	p:SetAttribute(PhoneConfig.PRIORITY_ATTR, StoryConfig.OBJECTIVE_PRIORITY)
	p:SetAttribute(PhoneConfig.ACTIVE_ATTR, true)
	p:SetAttribute(PhoneConfig.MISSION_ATTR, "Story")
	CollectionService:AddTag(p, PhoneConfig.TAG)
end

local function floorBelow(from: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	local w = world
	if w then
		table.insert(exclude, w)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(from, Vector3.new(0, -80, 0), params)
	return if hit then hit.Position else from - Vector3.new(0, 3, 0)
end

local function aliveRoot(player: Player): BasePart?
	if player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive" then
		return nil
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Texts go out one by one, TEXT_GAP s apart, in order (a step that ends quickly does not mix its texts with the next).
local textQueue: { string } = {}
local nextTextAt = 0

local function sendTexts(step: StoryConfig.Step)
	for _, text in step.texts do
		table.insert(textQueue, text)
	end
end

local function pumpTexts()
	local c = chapter
	if c == nil or #textQueue == 0 or os.clock() < nextTextAt then
		return
	end
	event:FireAllClients("text", c.contact, table.remove(textQueue, 1))
	nextTextAt = os.clock() + TEXT_GAP
end

------------------------------------------------------------------------------------------------ bell

local function findBell(): Vector3?
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		return nil
	end
	-- the bell rope's lowest point, else under the bell, else the bell engine
	local rope, body, engine
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			if string.find(d.Name, "^Bell_Rope") then
				rope = d
			elseif string.find(d.Name, "^Bell_Body") then
				body = d
			elseif d.Name == "BellEngine" then
				engine = d
			end
		end
	end
	if rope then
		return floorBelow(rope.Position - Vector3.new(0, rope.Size.Y / 2 - 1, 0))
	elseif body then
		return floorBelow(body.Position - Vector3.new(0, body.Size.Y, 0))
	elseif engine then
		return floorBelow(engine.Position + engine.CFrame.LookVector * (engine.Size.Z / 2 + 4) + Vector3.new(0, 4, 0))
	end
	return nil
end

local function startBell()
	local at = findBell()
	if at == nil then
		warn("[StoryService] no bell on this map: bell step skipped")
		bellPhase = "done"
		return
	end
	bellPhase = "ring"
	local pad = part(
		"BellRope",
		Vector3.new(0.6, 6, 0.6),
		Color3.fromRGB(120, 20, 16),
		Enum.Material.Fabric,
		CFrame.new(at + Vector3.new(0, 3, 0))
	)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 40, 30)
	glow.Range = 10
	glow.Brightness = 1.5
	glow.Parent = pad
	trackable(pad, "The Hollow Bell")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ring the bell"
	prompt.ObjectText = "The Hollow Bell"
	prompt.HoldDuration = StoryConfig.BELL_HOLD
	prompt.MaxActivationDistance = REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
	prompt.Triggered:Connect(function(player: Player)
		local root = aliveRoot(player)
		if bellPhase ~= "ring" or root == nil or (root.Position - pad.Position).Magnitude > REACH + 4 then
			return
		end
		local step = stepNow()
		bellPhase = "hold"
		bellUntil = os.clock() + ((step and step.time) or 60)
		prompt.Enabled = false
		pad:SetAttribute(PhoneConfig.LABEL_ATTR, "Hold the tower")
		event:FireAllClients("bell", pad.Position)
		event:FireAllClients("text", (chapter :: StoryConfig.Chapter).contact, "There. Hear it? Now HOLD.")
	end)
end

local function tickBell(round: number)
	if bellPhase == "ring" then
		setGoal()
		return false
	elseif bellPhase == "hold" then
		local left = math.max(0, bellUntil - os.clock())
		local step = stepNow() :: StoryConfig.Step
		folder:SetAttribute("Goal", string.format("Hold the tower: %d s", math.ceil(left)))
		-- the horde: extra zombies at `rate` a second while under the cap
		local d = deps :: Deps
		local rate = step.rate or 1
		if d.aliveCount() < StoryConfig.BELL_CAP and math.random() < rate * TICK then
			d.spawnSpecial(round)
		end
		if left <= 0 then
			bellPhase = "done"
			return true
		end
		return false
	end
	return bellPhase == "done"
end

------------------------------------------------------------------------------------------------ sigils

local function sigilSpots(c: StoryConfig.Chapter, count: number): { Vector3 }
	local spots: { Vector3 } = {}
	local map = Workspace:FindFirstChild("Map")
	if map then
		for _, prefix in c.sigilGroups do
			local sum, n = Vector3.zero, 0
			for _, d in map:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix + 1) == prefix .. "_" then
					sum += d.Position
					n += 1
				end
			end
			if n > 0 then
				table.insert(spots, floorBelow(sum / n + Vector3.new(0, 4, 0)))
			end
		end
	end
	if #spots < count then
		-- fallback: the centres of far-apart zones (not the start zone)
		local centres: { Vector3 } = {}
		for _, z in MapMarkers.getZones() do
			local ref = z.ref
			if not z.isStartZone and typeof(ref) == "Instance" and ref:IsA("BasePart") then
				table.insert(centres, floorBelow(ref.Position + Vector3.new(0, ref.Size.Y / 2 - 1, 0)))
			end
		end
		local pts = {}
		for _, v in centres do
			table.insert(pts, { v.X, v.Z })
		end
		for _, i in L.spread(pts, count - #spots) do
			table.insert(spots, centres[i])
		end
	end
	while #spots > count do
		table.remove(spots)
	end
	return spots
end

local function startSigils()
	local c = chapter :: StoryConfig.Chapter
	local step = stepNow() :: StoryConfig.Step
	for i, at in sigilSpots(c, step.count or 3) do
		local pad = part(
			"BloodSigil_" .. i,
			Vector3.new(0.3, 12, 12),
			Color3.fromRGB(90, 0, 0),
			Enum.Material.Neon,
			CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		)
		pad.Shape = Enum.PartType.Cylinder
		pad.Transparency = 0.55
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 30, 20)
		light.Range = 14
		light.Brightness = 0.6
		light.Parent = pad
		trackable(pad, "Blood sigil")
		table.insert(sigils, { pad = pad, at = at, count = 0 })
	end
	if #sigils == 0 then
		warn("[StoryService] no sigil spots: sigil step skipped")
	end
end

local function feedFx(from: Vector3, to: Vector3)
	local orb = part(
		"Blood",
		Vector3.new(0.6, 0.6, 0.6),
		Color3.fromRGB(255, 20, 10),
		Enum.Material.Neon,
		CFrame.new(from + Vector3.new(0, 2, 0))
	)
	orb.Shape = Enum.PartType.Ball
	local tw = TweenService:Create(orb, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = to + Vector3.new(0, 0.5, 0),
		Size = Vector3.new(0.2, 0.2, 0.2),
	})
	tw.Completed:Once(function()
		orb:Destroy()
	end)
	tw:Play()
end

local function onZombieDamaged(info: any)
	local step = stepNow()
	if step == nil or step.kind ~= "sigils" or not info.killed or typeof(info.position) ~= "Vector3" then
		return
	end
	local need = step.kills or 12
	local dists, counts = {}, {}
	for i, s in sigils do
		dists[i] = (info.position - s.at).Magnitude
		counts[i] = s.count
	end
	local i = L.sigilFor(dists, counts, need, step.radius or 22)
	if i == 0 then
		return
	end
	local s = sigils[i]
	s.count += 1
	feedFx(info.position, s.at)
	local share = s.count / need
	s.pad.Transparency = 0.55 - 0.45 * share
	s.pad.Color = Color3.fromRGB(90 + 165 * share, 0, 0)
	local light = s.pad:FindFirstChildOfClass("PointLight")
	if light then
		light.Brightness = 0.6 + 3 * share
	end
	if s.count >= need then
		s.pad:SetAttribute(PhoneConfig.ACTIVE_ATTR, false)
		event:FireAllClients("sigil", s.at)
	end
end

------------------------------------------------------------------------------------------------ D-128 missions

-- `count` floor points in far-apart zones (not the start zone when there are enough), spread out.
local function zoneSpots(count: number, startToo: boolean?): { Vector3 }
	local centres: { Vector3 } = {}
	local starts: { Vector3 } = {}
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			local v = floorBelow(ref.Position + Vector3.new(0, ref.Size.Y / 2 - 1, 0))
			table.insert(if z.isStartZone then starts else centres, v)
		end
	end
	if #centres < count or startToo then
		for _, v in starts do
			table.insert(centres, v)
		end
	end
	local pts = {}
	for _, v in centres do
		table.insert(pts, { v.X, v.Z })
	end
	local out = {}
	for _, i in L.spread(pts, count) do
		table.insert(out, centres[i])
	end
	return out
end

local function startPoint(): Vector3?
	for _, s in MapMarkers.getPlayerSpawns() do
		local ref = s.ref
		if typeof(ref) == "Instance" and ref:IsA("BasePart") then
			return ref.Position
		end
	end
	return nil
end

local function payReward(step: StoryConfig.Step)
	local d = deps :: Deps
	local amount = step.reward
	if amount == nil or amount <= 0 or d.award == nil then
		return
	end
	for _, p in Players:GetPlayers() do
		d.award(p, amount, "story")
		p:SetAttribute("NoticeToast", string.format("MISSION COMPLETE  +%d BLOOD|%s", amount, os.clock()))
	end
end

local function prompt(parent: BasePart, action: string, object: string, hold: number): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold
	pp.MaxActivationDistance = REACH
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.F
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Parent = parent
	return pp
end

local function near(player: Player, at: Vector3, slack: number): boolean
	local root = aliveRoot(player)
	return root ~= nil and (root.Position - at).Magnitude <= REACH + slack
end

-- terminals: switches in far zones, all thrown within `time` s of the first
local function startTerminals(step: StoryConfig.Step)
	for i, at in zoneSpots(step.count or 3) do
		local pad = part(
			"Terminal_" .. i,
			Vector3.new(2, 4, 1.2),
			Color3.fromRGB(60, 64, 60),
			Enum.Material.Metal,
			CFrame.new(at + Vector3.new(0, 2, 0))
		)
		local lamp = part(
			"TerminalLamp_" .. i,
			Vector3.new(1.2, 0.5, 0.2),
			Color3.fromRGB(255, 60, 40),
			Enum.Material.Neon,
			pad.CFrame * CFrame.new(0, 1.2, -0.65)
		)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 60, 40)
		l.Range = 10
		l.Parent = lamp
		trackable(pad, "Switch " .. i)
		local t: Terminal = { pad = pad, at = nil }
		table.insert(terminals, t)
		local pp = prompt(pad, "Throw", "Switch " .. i, step.hold or 2)
		pp.Triggered:Connect(function(player: Player)
			if t.at ~= nil or not near(player, pad.Position, 4) then
				return
			end
			t.at = os.clock()
			lamp.Color = Color3.fromRGB(80, 255, 90)
			l.Color = lamp.Color
			pp.Enabled = false
			pad:SetAttribute(PhoneConfig.ACTIVE_ATTR, false)
			event:FireAllClients(
				"text",
				(chapter :: StoryConfig.Chapter).contact,
				string.format("Switch %d is on. Go!", i)
			)
		end)
	end
	if #terminals == 0 then
		warn("[StoryService] no zones: terminal step skipped")
	end
end

local function tickTerminals(step: StoryConfig.Step): boolean
	if #terminals == 0 then
		return true
	end
	local times: { number? } = {}
	local first, on = math.huge, 0
	for i, t in terminals do
		times[i] = t.at
		if t.at then
			on += 1
			first = math.min(first, t.at)
		end
	end
	local window = step.time or 90
	if L.terminalsDone(times, #terminals, window) then
		return true
	end
	if on > 0 and os.clock() - first > window then
		-- too slow: everything trips back
		for _, t in terminals do
			t.at = nil
			local lamp = t.pad.Parent and t.pad.Parent:FindFirstChild("TerminalLamp_" .. table.find(terminals, t))
			if lamp and lamp:IsA("BasePart") then
				lamp.Color = Color3.fromRGB(255, 60, 40)
				local l = lamp:FindFirstChildOfClass("PointLight")
				if l then
					l.Color = lamp.Color
				end
			end
			local pp = t.pad:FindFirstChildOfClass("ProximityPrompt")
			if pp then
				pp.Enabled = true
			end
			t.pad:SetAttribute(PhoneConfig.ACTIVE_ATTR, true)
		end
		event:FireAllClients("text", (chapter :: StoryConfig.Chapter).contact, "Too slow. They tripped. Again, faster.")
		setGoal(0, #terminals)
		return false
	end
	if on > 0 then
		folder:SetAttribute(
			"Goal",
			string.format("%s (%d/%d, %d s)", step.title, on, #terminals, math.ceil(window - (os.clock() - first)))
		)
	else
		setGoal(0, #terminals)
	end
	return false
end

-- hold: stay in the circle; the clock runs only while a living player is inside
local function startHold(step: StoryConfig.Step)
	local spots = zoneSpots(1)
	local at = spots[1]
	if at == nil then
		warn("[StoryService] no zones: hold step skipped")
		return
	end
	holdPoint = at
	holdLeft = step.time or 60
	local r = step.radius or 16
	local ring = part(
		"HoldZone",
		Vector3.new(0.3, r * 2, r * 2),
		Color3.fromRGB(255, 200, 60),
		Enum.Material.Neon,
		CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.75
	local beacon = part(
		"HoldBeacon",
		Vector3.new(1, 30, 1),
		Color3.fromRGB(255, 200, 60),
		Enum.Material.Neon,
		CFrame.new(at + Vector3.new(0, 15, 0))
	)
	beacon.Transparency = 0.6
	trackable(ring, "Hold here")
end

local function tickHold(step: StoryConfig.Step, round: number): boolean
	local at = holdPoint
	if at == nil then
		return true
	end
	local r = step.radius or 16
	local inside = 0
	for _, p in Players:GetPlayers() do
		local root = aliveRoot(p)
		if
			root
			and Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z).Magnitude <= r
			and math.abs(root.Position.Y - at.Y) < 12
		then
			inside += 1
		end
	end
	if inside > 0 then
		holdLeft -= TICK
	end
	local d = deps :: Deps
	if d.aliveCount() < StoryConfig.TERMINAL_CAP and math.random() < 0.9 * TICK then
		d.spawnSpecial(round)
	end
	folder:SetAttribute(
		"Goal",
		string.format(
			"%s: %d s%s",
			step.title,
			math.max(0, math.ceil(holdLeft)),
			if inside == 0 then " (nobody inside!)" else ""
		)
	)
	return holdLeft <= 0
end

-- carry: pick the object up in a far zone, bring it to the goal
local function carryGoal(step: StoryConfig.Step): Vector3?
	if step.to == "bell" then
		local b = findBell()
		if b then
			return b
		end
	end
	if step.to == "power" or step.to == "bell" then
		for _, slot in MapMarkers.getInteractSlots() do
			local ref = slot.ref
			if slot.kind == "power" and typeof(ref) == "Instance" and ref:IsA("BasePart") then
				return floorBelow(ref.Position + ref.CFrame.LookVector * 4 + Vector3.new(0, 3, 0))
			end
		end
	end
	local s = startPoint()
	return if s then floorBelow(s + Vector3.new(0, 3, 0)) else nil
end

local function setCarrier(p: Player?)
	local old = carry.by
	if old and old ~= p then
		old:SetAttribute("StoryCarryMult", nil)
	end
	carry.by = p
	if p then
		p:SetAttribute("StoryCarryMult", StoryConfig.CARRY_SPEED)
	end
end

local function dropAt(at: Vector3)
	local item = carry.item
	if item == nil then
		return
	end
	setCarrier(nil)
	item.CFrame = CFrame.new(floorBelow(at + Vector3.new(0, 2, 0)) + Vector3.new(0, 0.8, 0))
	item:SetAttribute(PhoneConfig.LABEL_ATTR, "Pick it up")
	local pp = item:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.Enabled = true
	end
end

local function startCarry(step: StoryConfig.Step)
	local goal = carryGoal(step)
	local start = startPoint()
	local from: Vector3? = nil
	-- the zone farthest from the goal
	local best = -1
	for _, at in zoneSpots(6, true) do
		local d = if goal then (at - goal).Magnitude else (if start then (at - start).Magnitude else 0)
		if d > best then
			best, from = d, at
		end
	end
	if goal == nil or from == nil then
		warn("[StoryService] no carry spots: carry step skipped")
		carry.delivered = true
		return
	end
	carry.goal = goal
	local item = part(
		"CarryItem",
		Vector3.new(1.6, 1.6, 1.6),
		Color3.fromRGB(150, 200, 255),
		Enum.Material.Neon,
		CFrame.new(from + Vector3.new(0, 0.8, 0))
	)
	if step.to == "bell" then
		item.Color = Color3.fromRGB(70, 66, 62)
		item.Material = Enum.Material.Metal
		item.Shape = Enum.PartType.Ball
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(150, 200, 255)
	light.Range = 12
	light.Parent = item
	carry.item = item
	trackable(item, "Pick it up")
	local drop = part(
		"CarryGoal",
		Vector3.new(0.3, 10, 10),
		Color3.fromRGB(150, 200, 255),
		Enum.Material.Neon,
		CFrame.new(goal + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	)
	drop.Shape = Enum.PartType.Cylinder
	drop.Transparency = 0.7
	local pp = prompt(item, "Pick up", step.title, 0.5)
	pp.Triggered:Connect(function(player: Player)
		if carry.by ~= nil or carry.delivered or not near(player, item.Position, 4) then
			return
		end
		setCarrier(player)
		pp.Enabled = false
		item:SetAttribute(PhoneConfig.LABEL_ATTR, "Deliver it")
		item.CFrame = CFrame.new(goal + Vector3.new(0, 1, 0))
		item.Transparency = 1
		light.Enabled = false
		-- the phone points at the drop now; the carrier wears a glow
		trackable(drop, "Deliver here")
		local root = aliveRoot(player)
		if root then
			local glow = Instance.new("PointLight")
			glow.Name = "SoB_Carry"
			glow.Color = Color3.fromRGB(150, 200, 255)
			glow.Range = 10
			glow.Brightness = 2
			glow.Parent = root
		end
		event:FireAllClients(
			"text",
			(chapter :: StoryConfig.Chapter).contact,
			player.DisplayName .. " has it. Cover them!"
		)
	end)
end

local function clearCarryGlow(p: Player?)
	local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local g = root and root:FindFirstChild("SoB_Carry")
	if g then
		g:Destroy()
	end
end

local function tickCarry(): boolean
	if carry.delivered then
		return true
	end
	local p = carry.by
	local item = carry.item
	if p == nil or item == nil then
		return false
	end
	local root = aliveRoot(p)
	if root == nil or p.Parent == nil then
		-- downed / left: it falls where they were
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		clearCarryGlow(p)
		item.Transparency = 0
		local l = item:FindFirstChildOfClass("PointLight")
		if l then
			l.Enabled = true
		end
		dropAt(if r and r:IsA("BasePart") then r.Position else item.Position)
		event:FireAllClients("text", (chapter :: StoryConfig.Chapter).contact, "It's on the ground! Somebody grab it!")
		return false
	end
	local goal = carry.goal :: Vector3
	if (root.Position - goal).Magnitude <= 8 then
		clearCarryGlow(p)
		setCarrier(nil)
		carry.delivered = true
		return true
	end
	return false
end

-- hunt: a named elite on the next spawn
local function tryHunt(step: StoryConfig.Step, round: number)
	local d = deps :: Deps
	if hunt.id ~= nil or hunt.dead or d.applyVariant == nil then
		return
	end
	hunt.tries += 1
	local h = d.spawnSpecial(round)
	if h == nil then
		return
	end
	local mult = L.huntHealth(step.health or 12, #Players:GetPlayers())
	d.applyVariant(h.id, "elite", mult, 1.5, Color3.fromRGB(255, 170, 40), {
		EliteName = step.name or "ELITE",
		SpeedMult = 1.05,
		DamageMult = 1.8,
	})
	hunt.id = h.id
	local root = h.root
	if typeof(root) == "Instance" and root:IsA("BasePart") then
		local mark = Instance.new("Part")
		mark.Name = "EliteMark"
		mark.Size = Vector3.new(1, 1, 1)
		mark.Transparency = 1
		mark.Anchored = false
		mark.CanCollide = false
		mark.CanQuery = false
		mark.CanTouch = false
		mark.Massless = true
		mark.CFrame = root.CFrame
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = mark
		w.Parent = mark
		mark.Parent = h.model
		trackable(mark, step.name or "Elite")
	end
	event:FireAllClients("text", (chapter :: StoryConfig.Chapter).contact, (step.name or "It") .. " is here.")
end

local function onNpcDied(id: number)
	if hunt.id ~= nil and id == hunt.id then
		hunt.dead = true
	end
end

------------------------------------------------------------------------------------------------ steps

local function finishChapter()
	local c = chapter :: StoryConfig.Chapter
	local d = deps :: Deps
	event:FireAllClients("ending", c.number, c.name, c.epilogue, c.hook)
	local key = "Story" .. c.number
	for _, p in Players:GetPlayers() do
		if not paid[p.UserId] then
			paid[p.UserId] = true
			local done = p:GetAttribute("Life_" .. key)
			if type(done) ~= "number" or done < 1 then
				d.addStat(p, key, 1)
				d.addXp(p, L.squadXp(c.xp, #Players:GetPlayers()))
			end
		end
	end
	folder:SetAttribute("Done", true)
end

local enterStep: (number) -> ()

local function nextStep()
	enterStep(stepIndex + 1)
end

enterStep = function(i: number)
	local c = chapter :: StoryConfig.Chapter
	clearWorld()
	stepIndex = i
	stepStart = os.clock()
	bellPhase = ""
	local step = c.steps[i]
	if step == nil then
		return
	end
	folder:SetAttribute("Step", i)
	folder:SetAttribute("StepId", step.id)
	folder:SetAttribute("Title", step.title)
	setGoal()
	event:FireAllClients("step", i, step.title)
	sendTexts(step)
	if step.kind == "power" then
		for _, slot in MapMarkers.getInteractSlots() do
			local ref = slot.ref
			if slot.kind == "power" and typeof(ref) == "Instance" and ref:IsA("BasePart") then
				local mark = part(
					"PowerMark",
					Vector3.new(1, 1, 1),
					Color3.new(1, 1, 1),
					Enum.Material.SmoothPlastic,
					ref.CFrame
				)
				mark.Transparency = 1
				trackable(mark, "Bell engine lever")
				break
			end
		end
	elseif step.kind == "bell" then
		startBell()
	elseif step.kind == "sigils" then
		startSigils()
		setGoal(0, #sigils)
	elseif step.kind == "rite" then
		local d = deps :: Deps
		local gs = gameState()
		local round = (gs and gs:GetAttribute("Round") :: number?) or 1
		-- the souls gather now; the Abbot comes with the next round
		ReplicatedStorage:SetAttribute(StoryConfig.FINAL_ATTRIBUTE, round + 1)
		if not d.startHarvest() then
			warn("[StoryService] the rite was already under way")
		end
	elseif step.kind == "ending" then
		finishChapter()
	elseif step.kind == "cutscene" then
		cutsceneDone = false
		local d = deps :: Deps
		local my = token
		local ok = d.playCutscene ~= nil
			and d.playCutscene(step.scenes or {}, function()
				if my == token then
					cutsceneDone = true
				end
			end)
		if not ok then
			cutsceneDone = true
		end
	elseif step.kind == "terminals" then
		startTerminals(step)
	elseif step.kind == "hold" then
		startHold(step)
	elseif step.kind == "carry" then
		startCarry(step)
	elseif step.kind == "hunt" then
		hunt = { dead = false, tries = 0 }
	end
end

-- True when the current step is complete (or cannot run on this map).
local function stepDone(step: StoryConfig.Step): boolean
	local gs = gameState()
	local round = (gs and gs:GetAttribute("Round") :: number?) or 0
	local stage = gs and gs:GetAttribute("QuestStage")
	if step.kind == "intro" then
		return os.clock() - stepStart >= (step.wait or 5)
	elseif step.kind == "round" then
		setGoal(round, step.round)
		return round >= (step.round or 1)
	elseif step.kind == "power" then
		local hasPower = false
		for _, s in MapMarkers.getInteractSlots() do
			if s.kind == "power" then
				hasPower = true
			end
		end
		if not hasPower then
			warn("[StoryService] no power switch on this map: power step skipped")
			return true
		end
		return gs ~= nil and gs:GetAttribute("PowerOn") == true
	elseif step.kind == "items" then
		if stage == "off" or stage == nil then
			return true -- no quest on this map
		end
		local cells = gs and gs:GetAttribute("QuestCells")
		setGoal(if type(cells) == "number" then cells else 0, 3)
		return stage ~= "cells"
	elseif step.kind == "charge" then
		return stage == "done" or stage == "off" or stage == nil
	elseif step.kind == "claim" then
		return claimed or stage == "off" or stage == nil
	elseif step.kind == "bell" then
		return tickBell(round)
	elseif step.kind == "sigils" then
		local need = step.kills or 12
		local counts = {}
		for i, s in sigils do
			counts[i] = s.count
		end
		local fed = L.sigilsDone(counts, need)
		setGoal(fed, #sigils)
		return fed >= #sigils
	elseif step.kind == "rite" then
		return victory
	elseif step.kind == "cutscene" then
		return cutsceneDone
	elseif step.kind == "terminals" then
		return tickTerminals(step)
	elseif step.kind == "hold" then
		return tickHold(step, math.max(round, 1))
	elseif step.kind == "carry" then
		if carry.by == nil and not carry.delivered then
			setGoal()
		else
			folder:SetAttribute("Goal", step.title .. " (deliver it)")
		end
		return tickCarry()
	elseif step.kind == "hunt" then
		if (deps :: Deps).applyVariant == nil then
			return true
		end
		tryHunt(step, math.max(round, 1))
		if hunt.id ~= nil and not hunt.dead and (deps :: Deps).aliveCount() == 0 then
			hunt.id = nil -- it despawned (round reset): bring it back
		end
		setGoal()
		return hunt.dead or hunt.tries > 200
	end
	return false -- ending: stays
end

local function beginChapter()
	local c = chapter
	if c == nil then
		return
	end
	token += 1
	local d = deps
	if d and d.cancelCutscene then
		d.cancelCutscene()
	end
	table.clear(textQueue)
	nextTextAt = os.clock() + 3 -- the first texts wait for the HUD to come up
	claimed = false
	victory = false
	ReplicatedStorage:SetAttribute(StoryConfig.FINAL_ATTRIBUTE, nil)
	folder:SetAttribute("Done", false)
	folder:SetAttribute("Chapter", c.number)
	folder:SetAttribute("Name", c.name)
	folder:SetAttribute("Contact", c.contact)
	enterStep(1)
end

------------------------------------------------------------------------------------------------ lifecycle

function StoryService.setDeps(d: Deps)
	deps = d
end

function StoryService.init()
	chapter = L.chapter(ReplicatedStorage:GetAttribute(StoryConfig.ATTRIBUTE))
	local f = Instance.new("Folder")
	f.Name = StoryConfig.FOLDER
	local e = Instance.new("RemoteEvent")
	e.Name = "Event"
	e.Parent = f
	f.Parent = ReplicatedStorage
	folder = f
	event = e
end

function StoryService.start()
	local c = chapter
	local d = deps
	if c == nil then
		return
	end
	if d == nil then
		warn("[StoryService] no deps: story off")
		return
	end
	print(string.format("[StoryService] STORY chapter %d: %s", c.number, c.name))
	d.roundSignals.GameStarted.connect(beginChapter)
	d.roundSignals.Victory.connect(function()
		victory = true
	end)
	d.questClaimed.connect(function()
		claimed = true
	end)
	d.zombieDamaged.connect(onZombieDamaged)
	if d.npcDied then
		d.npcDied.connect(onNpcDied)
	end
	-- players who join late get the story so far on their phone
	Players.PlayerAdded:Connect(function(p: Player)
		local step = stepNow()
		if step and c then
			task.delay(3, function()
				if p.Parent then
					event:FireClient(p, "text", c.contact, "You're late. " .. step.title .. ".")
				end
			end)
		end
	end)
	-- the chapter begins with the first game (RoundService.GameStarted, after the first player presses PLAY)
	task.spawn(function()
		while true do
			task.wait(0.2)
			pumpTexts()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local step = stepNow()
			if step and step.kind ~= "ending" then
				local my = token
				local ok, done = pcall(stepDone, step)
				if not ok then
					warn("[StoryService] step check failed: " .. tostring(done))
				elseif done and my == token then
					payReward(step)
					nextStep()
				end
			end
		end
	end)
end

return StoryService
