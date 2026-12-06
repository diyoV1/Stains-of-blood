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
				d.addXp(p, c.xp)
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
	end
	return false -- ending: stays
end

local function beginChapter()
	local c = chapter
	if c == nil then
		return
	end
	token += 1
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
					nextStep()
				end
			end
		end
	end)
end

return StoryService
