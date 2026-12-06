--!strict
-- SpitterFx (client, D-095): draws the Spitter's acid glob flying from the zombie to where it will land
-- (ReplicatedStorage.VariantFx "spit" from, to, flight), with a landing ring shown for the whole flight so players can
-- step out. The splash damage and the puddle are the server's (VariantService). Presentation only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ZombieVariantConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ZombieVariantConfig"))

local SpitterFx = {}
local started = false
local ACID = Color3.fromRGB(150, 230, 60)

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function glob(from: Vector3, to: Vector3, flight: number)
	local ball = Instance.new("Part")
	ball.Name = "AcidGlob"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 1.1
	ball.Material = Enum.Material.Neon
	ball.Color = ACID
	plain(ball)
	ball.CFrame = CFrame.new(from)
	local trail = Instance.new("ParticleEmitter")
	trail.Color = ColorSequence.new(ACID)
	trail.Size = NumberSequence.new(0.5, 0)
	trail.Lifetime = NumberRange.new(0.3)
	trail.Rate = 60
	trail.Speed = NumberRange.new(0)
	trail.Parent = ball
	ball.Parent = Workspace
	local ring = Instance.new("Part")
	ring.Name = "AcidWarn"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.06, ZombieVariantConfig.SPLASH_RADIUS * 2, ZombieVariantConfig.SPLASH_RADIUS * 2)
	ring.CFrame = CFrame.new(to + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Material = Enum.Material.Neon
	ring.Color = ACID
	ring.Transparency = 0.7
	plain(ring)
	ring.Parent = Workspace
	local peak = math.clamp((to - from).Magnitude * 0.35, 3, 14)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / flight, 0, 1)
		ball.CFrame = CFrame.new(from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * peak, 0))
		ring.Transparency = 0.7 - 0.4 * k
		if k >= 1 then
			conn:Disconnect()
			trail.Enabled = false
			ball.Transparency = 1
			local splash = Instance.new("ParticleEmitter")
			splash.Color = ColorSequence.new(ACID)
			splash.Size = NumberSequence.new(0.5, 0.1)
			splash.Lifetime = NumberRange.new(0.4, 0.7)
			splash.Speed = NumberRange.new(10, 18)
			splash.SpreadAngle = Vector2.new(70, 70)
			splash.Acceleration = Vector3.new(0, -40, 0)
			splash.Parent = ball
			splash:Emit(24)
			ring:Destroy()
			task.delay(0.8, function()
				ball:Destroy()
			end)
		end
	end)
end

function SpitterFx.start()
	if started then
		return
	end
	started = true
	local remote = ReplicatedStorage:WaitForChild("VariantFx", 30)
	if remote == nil or not remote:IsA("RemoteEvent") then
		return
	end
	remote.OnClientEvent:Connect(function(kind: any, from: any, to: any, flight: any)
		if
			kind == "spit"
			and typeof(from) == "Vector3"
			and typeof(to) == "Vector3"
			and type(flight) == "number"
			and (to - from).Magnitude < 200
		then
			glob(from, to, math.clamp(flight, 0.1, 5))
		end
	end)
end

return SpitterFx
