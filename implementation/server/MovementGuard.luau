--!strict
-- MovementGuard (server): sanity check on client-driven movement (architecture/movement.md section 6, D-014).
-- Movement is client-authoritative (zero input lag), so this module samples every character's position at
-- Config.GUARD_SAMPLE_HZ and, when a check fails, pulls the character back to its last trusted position. It NEVER kicks,
-- damages or bans (spec section 12). The checks themselves are pure and unit-tested: MovementMath.guardStep.
--
-- Teleport whitelist: any server system that moves players (respawn placement, map teleporters) must call
--   MovementGuard.grantTeleport(player, cframe)
-- immediately BEFORE it pivots the character (same frame, no yield in between). The guard then skips one window and
-- adopts the new position as trusted.
--
-- UNVERIFIED (spec step M-3): that a server-side PivotTo on a character the client owns the physics of sticks. If the client
-- overwrites it, the fallback is to take network ownership of the root part briefly during the pull back.
-- Not detected in v1: noclip through thin walls (spec section 6).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("MovementConfig"))
local MovementMath = require(Shared:WaitForChild("MovementMath"))

local mm = MovementMath.new(Config)

local GROUND_RAY_LENGTH = 100 -- studs; far enough to measure the fly height (GUARD_FLY_HEIGHT x 8)

type Track = {
	character: Model?,
	guard: MovementMath.GuardState,
	trusted: CFrame?,
	minClearance: number?, -- smallest root-to-ground distance seen on this character = standing height of the rig
	lastTime: number,
	skipNext: boolean,
	excuseUntil: number, -- D-040: server-caused knockback; positions are adopted until this os.clock()
	pullbacks: number,
}

local MovementGuard = {}

local initialised = false
local started = false
local tracks: { [Player]: Track } = {}
local accumulator = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function trackOf(player: Player): Track
	local t = tracks[player]
	if t == nil then
		t = {
			character = nil,
			guard = mm.newGuardState(),
			trusted = nil,
			minClearance = nil,
			lastTime = os.clock(),
			skipNext = false,
			excuseUntil = 0,
			pullbacks = 0,
		}
		tracks[player] = t
	end
	return t :: Track
end

local function speedMult(player: Player): number
	local v = player:GetAttribute("MoveSpeedMult")
	local perk = player:GetAttribute("PerkSpeedMult") -- gap step 9: Long Stride
	local m = if type(v) == "number" and v == v and v > 0 then v else 1
	if type(perk) == "number" and perk == perk and perk > 0 then
		m *= perk
	end
	return m
end

local function reseed(t: Track, position: Vector3)
	t.guard = {
		hasLast = true,
		x = position.X,
		y = position.Y,
		z = position.Z,
		groundY = position.Y,
		bucket = 0,
		flyTimer = 0,
	}
end

local function pullBack(player: Player, t: Track, check: string, magnitude: number, root: BasePart, ping: number)
	t.pullbacks += 1
	warn(
		string.format(
			"[MovementGuard] %s check=%s magnitude=%.1f ping=%dms pullbacks=%d",
			player.Name,
			check,
			magnitude,
			math.floor(ping * 1000),
			t.pullbacks
		)
	)
	local trusted = t.trusted
	if trusted == nil then
		return
	end
	local character = t.character
	if character then
		character:PivotTo(trusted)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	reseed(t, trusted.Position)
end

local function sample(player: Player)
	local t = trackOf(player)
	local now = os.clock()
	local dt = now - t.lastTime
	t.lastTime = now

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") or humanoid.Health <= 0 then
		t.character = nil
		t.guard = mm.newGuardState()
		t.trusted = nil
		t.minClearance = nil
		return
	end
	if t.character ~= character then -- new life: start fresh
		t.character = character
		t.guard = mm.newGuardState()
		t.trusted = nil
		t.minClearance = nil
	end

	local position = root.Position
	if t.skipNext or os.clock() < t.excuseUntil then
		t.skipNext = false -- teleport window / excused knockback (D-040): adopt the new position
		reseed(t, position)
		t.trusted = root.CFrame
		return
	end

	rayParams.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(position, Vector3.new(0, -GROUND_RAY_LENGTH, 0), rayParams)
	local height = math.huge
	if hit then
		local clearance = position.Y - hit.Position.Y
		t.minClearance = math.min(t.minClearance or clearance, clearance)
		height = clearance - (t.minClearance :: number)
	end
	local grounded = height <= Config.GUARD_GROUNDED_HEIGHT

	local ping = player:GetNetworkPing()
	local nextState, violation = mm.guardStep(
		t.guard,
		{ x = position.X, y = position.Y, z = position.Z, height = height, grounded = grounded },
		dt,
		ping,
		speedMult(player)
	)
	t.guard = nextState
	if violation then
		pullBack(player, t, violation.check, violation.magnitude, root, ping)
		return
	end
	if grounded then
		t.trusted = root.CFrame -- last sample that passed every check while grounded
	end
end

-- Call immediately before moving a player's character on the server (see the header).
function MovementGuard.grantTeleport(player: Player, cframe: CFrame)
	local t = trackOf(player)
	t.skipNext = true
	t.trusted = cframe
end

-- D-040: a server system is about to throw this player (boss slam knockback): trust every position for `seconds`.
function MovementGuard.excuse(player: Player, seconds: number)
	local t = trackOf(player)
	t.excuseUntil = math.max(t.excuseUntil, os.clock() + math.clamp(seconds, 0, 3))
end

-- Number of pull backs applied to a player so far (QA / tests).
function MovementGuard.getPullbackCount(player: Player): number
	local t = tracks[player]
	return if t then t.pullbacks else 0
end

function MovementGuard.init()
	if initialised then
		return
	end
	initialised = true
end

function MovementGuard.start()
	assert(initialised, "[MovementGuard] start() called before init()")
	if started then
		return
	end
	started = true
	local interval = 1 / Config.GUARD_SAMPLE_HZ
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < interval then
			return
		end
		accumulator = 0 -- one sample per player per interval; dt in sample() is the real elapsed time
		for _, player in Players:GetPlayers() do
			sample(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		tracks[player] = nil
	end)
end

return MovementGuard
