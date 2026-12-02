--!strict
-- HazardService (server): radiation / fire areas from `Hazard` markers (D-027 answer 5; built D-029).
-- Every 0.1 s each Alive player's root position is tested against every hazard box. HazardLogic decides entry grace,
-- tick cadence and radiation linger; damage = fraction x MaxHealth, never below MIN_HEALTH_FRACTION (cannot down).
-- Player attribute "Hazard" = "radiation" | "fire" | nil while active (client screen tint, LastStandHud).
-- Zombies are not affected (HazardConfig.AFFECTS_ZOMBIES = false).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HazardConfig = require(Shared:WaitForChild("HazardConfig"))
local HazardLogic = require(Shared:WaitForChild("HazardLogic"))
local MapMarkers = require(script.Parent:WaitForChild("MapMarkers"))

local SCAN = 0.1 -- s — [ROBLOX]

type Area = { part: BasePart, kind: string }

local HazardService = {}
local initialised = false
local started = false
local areas: { Area } = {}
local states: { [Player]: HazardLogic.PlayerHazard } = {}
local running = false

local function inside(part: BasePart, pos: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function kindAt(pos: Vector3): string?
	local found: string? = nil
	for _, a in areas do
		if inside(a.part, pos) then
			if a.kind == "fire" then
				return "fire" -- the stronger one wins
			end
			found = a.kind
		end
	end
	return found
end

local function scan(now: number)
	for _, player in Players:GetPlayers() do
		local life = player:GetAttribute("LifeState")
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local s = states[player]
		if s == nil then
			s = HazardLogic.new()
			states[player] = s
		end
		local standing = (life == nil or life == "Alive") and humanoid ~= nil and humanoid.Health > 0
		local where = if standing and root and root:IsA("BasePart") then kindAt(root.Position) else nil
		local fraction, active = HazardLogic.step(s, where, now, HazardConfig)
		if not standing then
			active = nil
		end
		if player:GetAttribute("Hazard") ~= active then
			player:SetAttribute("Hazard", active)
		end
		if standing and fraction > 0 and humanoid then
			local h = humanoid :: Humanoid
			local dmg = HazardLogic.clampDamage(h.Health, h.MaxHealth, fraction, HazardConfig.MIN_HEALTH_FRACTION)
			if dmg > 0 then
				h:TakeDamage(dmg)
			end
		end
	end
end

function HazardService.init()
	if initialised then
		return
	end
	initialised = true
	for _, h in MapMarkers.getHazards() do
		local part = h.ref :: Instance?
		if part and part:IsA("BasePart") then
			table.insert(areas, { part = part, kind = h.kind })
		end
	end
end

function HazardService.start()
	assert(initialised, "[HazardService] start() called before init()")
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		states[player] = nil
	end)
	print(string.format("[HazardService] %d hazard area(s)", #areas))
	if #areas == 0 then
		return
	end
	running = true
	task.spawn(function()
		while running do
			scan(os.clock())
			task.wait(SCAN)
		end
	end)
end

function HazardService.stop()
	running = false
	started = false
end

return HazardService
