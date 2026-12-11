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
-- A new game (RoundService.GameStarted, e.g. after a wipe) resumes at the last checkpoint step (D-130), else step 1:
-- the round is set back to the checkpoint's, doors and power come back, and everyone gets some Blood.
-- D-140 save points: each checkpoint is also kept in everybody's profile (Save<n>), so the chapter resumes there next
-- time; teammates who are out come back, and friends who join late get Blood to catch up.
-- D-130: spoken lines ("say"), act cards ("act"), world beats ("beat"), choices (remote Choice), stalkers, escapes.
-- Security: client input is ProximityPrompts (server-checked: alive, in reach) and the choice vote (1 or 2, only while
-- a choice is open).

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
	-- D-130
	zoneEnabled: ((zoneId: string) -> boolean)?,
	damagePlayer: ((Player, number) -> ())?,
	despawn: ((id: number) -> boolean)?,
	isAlive: ((id: number) -> boolean)?,
	setPaused: ((boolean) -> ())?,
	setNextRound: ((number) -> ())?,
	openDoors: (() -> ())?,
	powerOn: (() -> ())?,
	turned: any?, -- D-139 TurnedService
	getAlive: (() -> { any })?,
	-- D-140
	respawnDead: (() -> ())?,
	saveStory: ((player: Player, chapter: number, value: number) -> ())?,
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
-- D-139 memory step
local memories: { { pad: BasePart, done: boolean } } = {}
type Terminal = { pad: BasePart, at: number? }
local terminals: { Terminal } = {}
local holdPoint: Vector3? = nil
local holdLeft = 0
local carry: { item: BasePart?, by: Player?, goal: Vector3?, delivered: boolean } = { delivered = false }
local hunt: { id: number?, dead: boolean, tries: number } = { dead = false, tries = 0 }
-- D-130
local choices: { [string]: number } = {}
local votes: { [Player]: number } = {}
local choiceOpen = false
local choiceAt, choiceUntil = 0, 0
local pausedSpawns = false
local stalk: { id: number?, untilT: number, tries: number } = { untilT = 0, tries = 0 }
local escape: { at: Vector3?, untilT: number, nextQuake: number } = { untilT = 0, nextQuake = 0 }
local checkpoint = 1 -- step index a wipe resumes at
local checkpointRound = 1
local nextBeat = 1
local midDone = false
local introSeen = false
local waitingForDeps = false
local caughtUp: { [number]: boolean } = {}
local CHOICE_DELAY = 6 -- s of talk before the vote opens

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
	table.clear(memories)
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
type Spoken = { text: string, who: string? } -- who = a spoken line; nil = a phone text
local textQueue: { Spoken } = {}
local nextTextAt = 0

local function speak(lines: { StoryConfig.Talk }?)
	for _, l in lines or {} do
		table.insert(textQueue, { text = l.text, who = l.who })
	end
end

local function sendTexts(step: StoryConfig.Step)
	-- spoken lines of the step before are old news now
	for i = #textQueue, 1, -1 do
		if textQueue[i].who then
			table.remove(textQueue, i)
		end
	end
	for _, text in step.texts do
		table.insert(textQueue, { text = text })
	end
	speak(step.talk)
end

local function pumpTexts()
	local c = chapter
	local step = stepNow()
	if c == nil or #textQueue == 0 or os.clock() < nextTextAt or (step and step.kind == "cutscene") then
		return
	end
	local item = table.remove(textQueue, 1) :: Spoken
	if item.who then
		local t = L.lineTime(item.text)
		event:FireAllClients("say", item.who, item.text, t)
		nextTextAt = os.clock() + t + 0.2
	else
		event:FireAllClients("text", c.contact, item.text)
		nextTextAt = os.clock() + TEXT_GAP
	end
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

-- the phone follows this zombie
local function markElite(h: any, label: string)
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
		trackable(mark, label)
	end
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
	if step.lone then -- D-139: nothing special about it. That is the point.
		d.applyVariant(h.id, "elite", step.health or 1, 1, Color3.fromRGB(150, 150, 140), {
			EliteName = step.name or "ONE",
			SpeedMult = 0.55,
			DamageMult = 0.5,
		})
		hunt.id = h.id
		markElite(h, step.name or "One")
		return
	end
	local mult = L.huntHealth(step.health or 12, #Players:GetPlayers())
	d.applyVariant(h.id, "elite", mult, 1.5, Color3.fromRGB(255, 170, 40), {
		EliteName = step.name or "ELITE",
		SpeedMult = 1.05,
		DamageMult = 1.8,
	})
	hunt.id = h.id
	markElite(h, step.name or "Elite")
	event:FireAllClients("text", (chapter :: StoryConfig.Chapter).contact, (step.name or "It") .. " is here.")
end

------------------------------------------------------------------------------------------------ D-130 missions

local function inGame(p: Player): boolean
	return p:GetAttribute("InGame") ~= false
end

local function pauseSpawns(on: boolean)
	local d = deps :: Deps
	if d.setPaused and (on or pausedSpawns) then
		pausedSpawns = on
		d.setPaused(on) -- every time: a cutscene switches it back on by itself
	end
end

local function toastAll(text: string)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("NoticeToast", string.format("%s|%s", text, os.clock()))
	end
end

-- choice: everyone votes; spawning holds its breath meanwhile
local function startChoice(step: StoryConfig.Step)
	local ch = step.choice
	if ch == nil then
		return
	end
	table.clear(votes)
	choiceOpen = false
	choiceAt = os.clock() + CHOICE_DELAY
	choiceUntil = choiceAt + (step.time or 20)
	pauseSpawns(true)
end

local function tickChoice(step: StoryConfig.Step): boolean
	local ch = step.choice
	if ch == nil then
		return true
	end
	local now = os.clock()
	if now < choiceAt then
		setGoal()
		return false
	end
	if not choiceOpen then
		choiceOpen = true
		event:FireAllClients("choice", ch.prompt, ch.options[1], ch.options[2], choiceUntil - now)
	end
	local list: { number } = {}
	for p, v in votes do
		if p.Parent == Players then
			table.insert(list, v)
		end
	end
	local players = #Players:GetPlayers()
	setGoal(#list, players)
	if now < choiceUntil and #list < players then
		return false
	end
	choiceOpen = false
	local won = L.voteWinner(list, math.random(1, 2))
	choices[ch.id] = won
	event:FireAllClients("chosen", ch.options[won])
	local blood = ch.rewards and ch.rewards[won] or 0
	local d = deps :: Deps
	if blood > 0 and d.award then
		for _, p in Players:GetPlayers() do
			d.award(p, blood, "story")
		end
		toastAll(string.format("+%d BLOOD", blood))
	end
	pauseSpawns(step.quiet == true)
	return true
end

-- stalk: something that cannot be killed hunts the squad for `time` s
local function tickStalk(step: StoryConfig.Step, round: number): boolean
	local d = deps :: Deps
	if d.applyVariant == nil then
		return true
	end
	local now = os.clock()
	if stalk.untilT > 0 and now >= stalk.untilT then
		if stalk.id and d.despawn then
			d.despawn(stalk.id)
		end
		stalk.id = nil
		return true
	end
	local lost = stalk.id == nil or (d.isAlive ~= nil and not d.isAlive(stalk.id :: number))
	if lost then
		stalk.tries += 1
		if stalk.tries > 200 then
			return true
		end
		local h = d.spawnSpecial(round)
		if h then
			d.applyVariant(h.id, "elite", StoryConfig.STALK_HEALTH, 1.35, Color3.fromRGB(150, 10, 10), {
				EliteName = step.name or "IT",
				SpeedMult = 1.1,
				DamageMult = 1.4,
			})
			stalk.id = h.id
			if stalk.untilT == 0 then
				stalk.untilT = now + (step.time or 45)
				event:FireAllClients("beat", "roar")
			end
			markElite(h, step.name or "It")
		end
	end
	if stalk.untilT > 0 then
		folder:SetAttribute("Goal", string.format("%s: %d s", step.title, math.ceil(stalk.untilT - now)))
	end
	return false
end

-- escape: run for a far open zone before the place comes down
local function startEscape(step: StoryConfig.Step)
	local d = deps :: Deps
	local middle, n = Vector3.zero, 0
	for _, p in Players:GetPlayers() do
		local root = aliveRoot(p)
		if root and inGame(p) then
			middle += root.Position
			n += 1
		end
	end
	escape = { untilT = 0, nextQuake = 0 }
	if n == 0 then
		return
	end
	middle /= n
	local best, at = -1, nil :: Vector3?
	for _, z in MapMarkers.getZones() do
		local ref = z.ref
		if
			typeof(ref) == "Instance"
			and ref:IsA("BasePart")
			and (z.isStartZone or d.zoneEnabled == nil or d.zoneEnabled(z.zoneId))
		then
			local v = floorBelow(ref.Position + Vector3.new(0, ref.Size.Y / 2 - 1, 0))
			local dist = (v - middle).Magnitude
			if dist > best then
				best, at = dist, v
			end
		end
	end
	if at == nil then
		warn("[StoryService] no open zone to run to: escape step skipped")
		return
	end
	escape.at = at
	escape.untilT = os.clock() + L.escapeTime(step.time or 35, best)
	local r = StoryConfig.ESCAPE_RADIUS
	local ring = part(
		"EscapeZone",
		Vector3.new(0.3, r * 2, r * 2),
		Color3.fromRGB(90, 255, 130),
		Enum.Material.Neon,
		CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.7
	local beacon = part(
		"EscapeBeacon",
		Vector3.new(2, 60, 2),
		Color3.fromRGB(90, 255, 130),
		Enum.Material.Neon,
		CFrame.new(at + Vector3.new(0, 30, 0))
	)
	beacon.Transparency = 0.5
	trackable(ring, "GET OUT")
end

local function tickEscape(step: StoryConfig.Step, round: number): boolean
	local at = escape.at
	if at == nil then
		return true
	end
	local d = deps :: Deps
	local now = os.clock()
	local left = escape.untilT - now
	if now >= escape.nextQuake then
		escape.nextQuake = now + 4.5
		event:FireAllClients("beat", "quake")
	end
	if d.aliveCount() < StoryConfig.TERMINAL_CAP and math.random() < 1.2 * TICK then
		d.spawnSpecial(round)
	end
	local out: { Player } = {}
	local inside = 0
	for _, p in Players:GetPlayers() do
		local root = aliveRoot(p)
		if root and inGame(p) then
			local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z).Magnitude
			if flat <= StoryConfig.ESCAPE_RADIUS and math.abs(root.Position.Y - at.Y) < 14 then
				inside += 1
			else
				table.insert(out, p)
			end
		end
	end
	folder:SetAttribute("Goal", string.format("%s: %d s", step.title, math.max(0, math.ceil(left))))
	if inside > 0 and #out == 0 then
		return true
	end
	if left > 0 then
		return false
	end
	-- too late: it comes down on whoever is still inside (tried a few times, a fresh hit protects for a moment)
	local hit = d.damagePlayer
	if hit then
		for _, p in out do
			task.spawn(function()
				for _ = 1, 3 do
					if aliveRoot(p) then
						hit(p, 10000)
					end
					task.wait(1)
				end
			end)
		end
	end
	if inside > 0 then
		return true
	end
	escape.untilT = now + 30 -- nobody made it: the wipe resumes at the checkpoint (or they get one more try)
	return false
end

-- D-139 memory: quiet things to find. Each is a small object with a prompt; using it says its lines.
local LOOKS: { [string]: { size: Vector3, color: Color3, material: Enum.Material, light: Color3? } } = {
	candle = {
		size = Vector3.new(0.5, 1.4, 0.5),
		color = Color3.fromRGB(236, 226, 200),
		material = Enum.Material.SmoothPlastic,
	},
	can = {
		size = Vector3.new(0.9, 1.1, 0.9),
		color = Color3.fromRGB(230, 140, 50),
		material = Enum.Material.Metal,
		light = Color3.fromRGB(255, 190, 110),
	},
	radio = {
		size = Vector3.new(1.8, 1.1, 0.7),
		color = Color3.fromRGB(90, 60, 40),
		material = Enum.Material.Wood,
		light = Color3.fromRGB(255, 210, 120),
	},
	map = {
		size = Vector3.new(2.2, 0.1, 1.6),
		color = Color3.fromRGB(220, 205, 165),
		material = Enum.Material.Fabric,
		light = Color3.fromRGB(150, 210, 255),
	},
	letter = {
		size = Vector3.new(1.2, 0.1, 0.8),
		color = Color3.fromRGB(240, 235, 220),
		material = Enum.Material.SmoothPlastic,
		light = Color3.fromRGB(255, 240, 210),
	},
}

local function startMemory(step: StoryConfig.Step)
	local list = step.spots or {}
	-- the closest zones to where the players start: this is a walk, not a hunt
	local places = zoneSpots(99, true)
	local from = startPoint() or Vector3.zero
	table.sort(places, function(a, b)
		return (a - from).Magnitude < (b - from).Magnitude
	end)
	while #places > #list do
		table.remove(places)
	end
	for i, spot in list do
		local base = places[(i - 1) % math.max(1, #places) + 1]
		if base == nil then
			break
		end
		-- several in one zone stand side by side
		local at = base + Vector3.new(math.floor((i - 1) / math.max(1, #places)) * 4, 0, 0)
		local look = LOOKS[spot.look] or LOOKS.letter
		local stand = part(
			"MemoryStand",
			Vector3.new(2.6, 1.6, 2),
			Color3.fromRGB(70, 52, 38),
			Enum.Material.WoodPlanks,
			CFrame.new(at + Vector3.new(0, 0.8, 0))
		)
		local pad = part(
			"Memory_" .. i,
			look.size,
			look.color,
			look.material,
			CFrame.new(stand.Position + Vector3.new(0, 0.8 + look.size.Y / 2, 0))
		)
		local glow = Instance.new("PointLight")
		glow.Range = 14
		glow.Brightness = if look.light then 1.4 else 0
		glow.Color = look.light or Color3.fromRGB(255, 190, 110)
		glow.Parent = pad
		trackable(pad, spot.label)
		local entry = { pad = pad, done = false }
		table.insert(memories, entry)
		local pp = prompt(pad, spot.action, spot.label, 1)
		pp.Triggered:Connect(function(player: Player)
			if entry.done or not near(player, pad.Position, 4) then
				return
			end
			entry.done = true
			pp.Enabled = false
			pad:SetAttribute(PhoneConfig.ACTIVE_ATTR, false)
			if spot.look == "candle" then
				local flame = part(
					"Flame",
					Vector3.new(0.3, 0.5, 0.3),
					Color3.fromRGB(255, 190, 90),
					Enum.Material.Neon,
					CFrame.new(pad.Position + Vector3.new(0, look.size.Y / 2 + 0.3, 0))
				)
				flame.Shape = Enum.PartType.Ball
				glow.Brightness = 2.4
			else
				pad.Transparency = 1
				glow.Enabled = false
			end
			speak(spot.say)
		end)
	end
end

local function tickMemory(): boolean
	local n = 0
	for _, m in memories do
		if m.done then
			n += 1
		end
	end
	setGoal(n, #memories)
	-- the last line is heard before the story moves on
	return n >= #memories and #textQueue == 0 and os.clock() > nextTextAt + 0.5
end

-- D-139: the sky of a step (`light` = "dusk" | "dawn"; nil = the map's own). Set once, put back after.
local Lighting = game:GetService("Lighting")
local LIGHTS: { [string]: { [string]: any } } = {
	dusk = {
		ClockTime = 17.6,
		Brightness = 2,
		Ambient = Color3.fromRGB(120, 92, 84),
		OutdoorAmbient = Color3.fromRGB(150, 112, 96),
	},
	dawn = {
		ClockTime = 6.4,
		Brightness = 2.4,
		Ambient = Color3.fromRGB(140, 120, 116),
		OutdoorAmbient = Color3.fromRGB(170, 140, 126),
	},
}
local ownLight: { [string]: any }? = nil
local function setLight(name: string?)
	local want = if name then LIGHTS[name] else nil
	if ownLight == nil then
		if want == nil then
			return
		end
		local own: { [string]: any } = {}
		for k in LIGHTS.dusk do
			own[k] = (Lighting :: any)[k]
		end
		ownLight = own
	end
	for k, v in want or (ownLight :: any) do
		(Lighting :: any)[k] = v
	end
end

-- D-139: no zombies in this step: whatever is alive goes
local function hush()
	local d = deps :: Deps
	if d.getAlive and d.despawn then
		for _, h in d.getAlive() do
			-- not the people of a turned fight, and not the one being hunted
			if h.id ~= hunt.id and h.model:GetAttribute("Human") ~= true then
				d.despawn(h.id)
			end
		end
	end
end

-- Is the step about half way through (its `mid` lines are said then)?
local function halfWay(step: StoryConfig.Step, round: number): boolean
	local elapsed = os.clock() - stepStart
	local k = step.kind
	if k == "terminals" then
		for _, t in terminals do
			if t.at then
				return true
			end
		end
		return false
	elseif k == "hold" then
		return holdLeft < (step.time or 60) / 2
	elseif k == "bell" then
		return bellPhase == "hold" and bellUntil - os.clock() < (step.time or 60) / 2
	elseif k == "sigils" then
		for _, s in sigils do
			if s.count >= (step.kills or 12) then
				return true
			end
		end
		return false
	elseif k == "carry" then
		return carry.by ~= nil
	elseif k == "round" then
		return round >= (step.round or 1) - 1
	elseif k == "items" then
		local gs = gameState()
		local n = gs and gs:GetAttribute("QuestCells")
		return type(n) == "number" and n >= 1
	elseif k == "stalk" then
		return stalk.untilT > 0 and stalk.untilT - os.clock() < (step.time or 45) / 2
	elseif k == "hunt" then
		return hunt.id ~= nil and elapsed > 20
	end
	return elapsed > 6
end

local function tickDrama(step: StoryConfig.Step, round: number)
	if step.kind == "cutscene" then
		return
	end
	local beats = step.beats
	local b = beats and beats[nextBeat]
	if b and os.clock() - stepStart >= b.at then
		nextBeat += 1
		if b.beat == "swarm" then
			local d = deps :: Deps
			event:FireAllClients("beat", "roar")
			for _ = 1, b.n or 4 do
				if d.aliveCount() < StoryConfig.BELL_CAP then
					d.spawnSpecial(round)
				end
			end
		else
			event:FireAllClients("beat", b.beat, b.text, b.rig)
		end
	end
	if not midDone and step.mid and halfWay(step, round) then
		midDone = true
		speak(step.mid)
	end
end

local function onNpcDied(id: number)
	if hunt.id ~= nil and id == hunt.id then
		hunt.dead = true
	end
end

------------------------------------------------------------------------------------------------ steps

-- D-140: everybody keeps this checkpoint, unless their own save is already further on.
local function saveEveryone(step: number, round: number)
	local c = chapter :: StoryConfig.Chapter
	local save = (deps :: Deps).saveStory
	if save == nil then
		return
	end
	for _, p in Players:GetPlayers() do
		local had = L.unpackSave(c, p:GetAttribute("Life_Save" .. c.number))
		if had == nil or had <= step then
			save(p, c.number, L.packSave(c, step, round, choices))
		end
	end
	toastAll("PROGRESS SAVED")
end

-- D-140: the save this squad starts from: the host's (whoever picked the chapter), else the furthest one here.
local function loadSave(c: StoryConfig.Chapter)
	local hostId = ReplicatedStorage:GetAttribute(StoryConfig.HOST_ATTRIBUTE)
	local host = if type(hostId) == "number" then Players:GetPlayerByUserId(hostId) else nil
	local name = "Life_Save" .. c.number
	if ReplicatedStorage:GetAttribute(StoryConfig.FRESH_ATTRIBUTE) == true then
		local save = (deps :: Deps).saveStory
		if host and save then
			save(host, c.number, 0)
		end
		return
	end
	local best: number? = nil
	for _, p in if host then { host } else Players:GetPlayers() do
		local step, round, made = L.unpackSave(c, p:GetAttribute(name))
		if step and (best == nil or step > best) then
			best = step
			checkpoint, checkpointRound = step, round
			choices = made
		end
	end
end

local function finishChapter()
	local c = chapter :: StoryConfig.Chapter
	local d = deps :: Deps
	local lines, hook = L.epilogue(c, choices)
	event:FireAllClients("ending", c.number, c.name, lines, hook)
	checkpoint = 1 -- the next game is a fresh chapter
	introSeen = false
	local key = "Story" .. c.number
	for _, p in Players:GetPlayers() do
		if d.saveStory then
			d.saveStory(p, c.number, 0) -- D-140: done: the next visit starts from the beginning
		end
		if #Players:GetPlayers() > 1 and not paid[p.UserId] then
			d.addStat(p, "StoryCoop", 1) -- D-140
		end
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
	while c.steps[i] and not L.plays(c.steps[i], choices) do
		i += 1 -- the squad's choices skip this one
	end
	stepIndex = i
	stepStart = os.clock()
	bellPhase = ""
	local step = c.steps[i]
	if step == nil then
		pauseSpawns(false)
		return
	end
	pauseSpawns(step.quiet == true)
	local turned = (deps :: Deps).turned
	if turned then -- D-139
		turned.stop()
		turned.set(nil)
		turned.set(step.turned)
	end
	hunt.id = nil -- the hunted one of an earlier step is nobody now
	ReplicatedStorage:SetAttribute("StoryQuiet", step.quiet == true)
	-- a cutscene puts the sky back when it ends, so the next step waits for that
	if step.kind == "cutscene" then
		setLight(step.light)
	else
		task.delay(2, function()
			if folder:GetAttribute("Step") == i then
				setLight(step.light)
			end
		end)
	end
	if step.quiet then
		hush()
		local open = (deps :: Deps).openDoors
		if open then
			open()
		end
	end
	folder:SetAttribute("Step", i)
	folder:SetAttribute("StepId", step.id)
	folder:SetAttribute("Title", step.title)
	setGoal()
	nextBeat = 1
	midDone = false
	folder:SetAttribute("Music", step.music)
	if step.checkpoint then
		local gsNow = gameState()
		checkpoint = i
		checkpointRound = math.max(1, (gsNow and gsNow:GetAttribute("Round") :: number?) or checkpointRound)
		saveEveryone(i, checkpointRound)
		local back = (deps :: Deps).respawnDead
		if back then
			back() -- nobody sits out the next part
		end
	end
	if step.act then
		local top, name = string.match(step.act, "^(.-)|(.*)$")
		event:FireAllClients("act", top or "", name or step.act)
	end
	if step.kind ~= "cutscene" and step.kind ~= "choice" then
		event:FireAllClients("step", i, step.title)
	end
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
	elseif step.kind == "choice" then
		startChoice(step)
	elseif step.kind == "memory" then
		startMemory(step)
	elseif step.kind == "turned" then
		local t = (deps :: Deps).turned
		if t then
			t.begin(step.fight, function()
				return zoneSpots(12, true)
			end, function(who: string, text: string)
				speak({ { who = who, text = text } })
			end)
		end
	elseif step.kind == "stalk" then
		stalk = { untilT = 0, tries = 0 }
	elseif step.kind == "escape" then
		startEscape(step)
	end
end

-- True when the current step is complete (or cannot run on this map).
local function stepDone(step: StoryConfig.Step): boolean
	if step.quiet then -- D-139: whatever else wants to spawn, not in this step
		pauseSpawns(true)
		hush()
	end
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
	elseif step.kind == "choice" then
		return tickChoice(step)
	elseif step.kind == "memory" then
		return tickMemory()
	elseif step.kind == "turned" then
		local t = (deps :: Deps).turned
		return t == nil or t.tick()
	elseif step.kind == "stalk" then
		return tickStalk(step, math.max(round, 1))
	elseif step.kind == "escape" then
		return tickEscape(step, math.max(round, 1))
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
	if d and d.turned then
		d.turned.stop()
		d.turned.set(nil)
	end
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
	local fromSave = false
	if not introSeen and checkpoint <= 1 and d then
		loadSave(c)
		fromSave = checkpoint > 1
		introSeen = fromSave
	end
	local resume = checkpoint
	if resume <= 1 or d == nil then
		table.clear(choices)
		-- after a wipe you do not sit through the opening film again
		enterStep(if introSeen and c.steps[1].kind == "cutscene" then 2 else 1)
		introSeen = true
		return
	end
	-- D-130: back to the checkpoint. The round number comes back now; doors, power and Blood once the round runs (every
	-- other service has reset itself by then).
	local my = token
	clearWorld()
	pauseSpawns(false)
	stepIndex = 0
	folder:SetAttribute("StepId", "resume")
	folder:SetAttribute("Goal", "Get back up")
	folder:SetAttribute("Music", "dread")
	if d.setNextRound then
		d.setNextRound(checkpointRound)
	end
	task.spawn(function()
		local gs = gameState()
		while token == my and (gs == nil or gs:GetAttribute("RoundState") ~= "Active") do
			task.wait(0.25)
			gs = gameState()
		end
		task.wait(1)
		if token ~= my then
			return
		end
		if d.openDoors then
			d.openDoors()
		end
		if d.powerOn then
			for k = 1, resume do
				if c.steps[k].kind == "power" then
					d.powerOn()
					break
				end
			end
		end
		local award = d.award
		if award then
			for _, p in Players:GetPlayers() do
				award(p, L.resumeBlood(checkpointRound), "story")
			end
		end
		toastAll(if fromSave then "WHERE YOU LEFT OFF" else "BACK AT THE CHECKPOINT")
		enterStep(resume)
	end)
end

------------------------------------------------------------------------------------------------ lifecycle

function StoryService.setDeps(d: Deps)
	deps = d
	if waitingForDeps then
		StoryService.start()
	end
end

function StoryService.init()
	chapter = L.chapter(ReplicatedStorage:GetAttribute(StoryConfig.ATTRIBUTE))
	local f = Instance.new("Folder")
	f.Name = StoryConfig.FOLDER
	local e = Instance.new("RemoteEvent")
	e.Name = "Event"
	e.Parent = f
	local vote = Instance.new("RemoteEvent")
	vote.Name = StoryConfig.CHOICE_REMOTE
	vote.Parent = f
	vote.OnServerEvent:Connect(function(player: Player, option: any)
		if choiceOpen and (option == 1 or option == 2) then
			votes[player] = option
		end
	end)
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
		waitingForDeps = true -- Main starts the services first and wires their deps after: setDeps starts us
		return
	end
	waitingForDeps = false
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
		-- D-140: a friend who comes in late gets Blood for a gun (once each)
		local award = (deps :: Deps).award
		if step and stepIndex > 2 and award and not caughtUp[p.UserId] then
			caughtUp[p.UserId] = true
			local giveUp = os.clock() + 120
			while p.Parent and (p:GetAttribute("InGame") ~= true or aliveRoot(p) == nil) and os.clock() < giveUp do
				task.wait(1)
			end
			task.wait(2)
			if p.Parent then
				local gs = gameState()
				award(p, L.resumeBlood((gs and gs:GetAttribute("Round") :: number?) or 1), "story")
			end
		end
	end)
	-- Studio only: ServerStorage.StoryDevSkip:Fire() finishes the current step (playtests)
	if game:GetService("RunService"):IsStudio() then
		local skip = Instance.new("BindableEvent")
		skip.Name = "StoryDevSkip"
		skip.Event:Connect(function()
			local step = stepNow()
			if step then
				payReward(step)
				nextStep()
			end
		end)
		skip.Parent = game:GetService("ServerStorage")
	end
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
				local gs = gameState()
				tickDrama(step, math.max(1, (gs and gs:GetAttribute("Round") :: number?) or 1))
				local ok, done = pcall(stepDone, step)
				if not ok then
					warn("[StoryService] step check failed: " .. tostring(done))
				elseif done and my == token then
					payReward(step)
					nextStep()
					if step.kind == "choice" and step.choice then
						-- what they say about it goes before the next step's own lines
						local reply = step.choice.replies[choices[step.choice.id] or 1]
						table.insert(textQueue, 1, { text = reply.text, who = reply.who })
					end
				end
			end
		end
	end)
end

return StoryService
