--!strict
-- MapExtrasFx (client, D-137): launches the local player off a Bone Spring (the server sets SpringAt when they stand
-- on one and has already excused the jump), and glows zombies in a Hunter Sight's view while aiming. Presentation and
-- own-character physics only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MapExtrasConfig"))
local WeaponKits = require(Shared:WaitForChild("WeaponKits"))

local MapExtrasFx = {}
local started = false

local GLOW_RANGE = 130 -- studs
local GLOW_CONE = math.cos(math.rad(9)) -- inside the sight picture
local GLOW_MAX = 6

local function hunterSights(me: Player)
	local glow: { [Model]: Highlight } = {}
	while true do
		task.wait(0.12)
		local want: { [Model]: boolean } = {}
		local id = me:GetAttribute("WeaponId")
		local cam = Workspace.CurrentCamera
		if
			cam
			and me:GetAttribute("Aiming") == true
			and type(id) == "string"
			and table.find(WeaponKits.kitOf(me, id), "hunter_sight")
		then
			local zombies = Workspace:FindFirstChild("Zombies")
			local n = 0
			for _, z in if zombies then zombies:GetChildren() else {} do
				local root = z:IsA("Model") and z:FindFirstChild("HumanoidRootPart")
				if n < GLOW_MAX and root and root:IsA("BasePart") and z:GetAttribute("Dead") ~= true then
					local d = root.Position - cam.CFrame.Position
					if d.Magnitude < GLOW_RANGE and d.Unit:Dot(cam.CFrame.LookVector) > GLOW_CONE then
						want[z :: Model] = true
						n += 1
					end
				end
			end
		end
		for m, h in glow do
			if not want[m] then
				h:Destroy()
				glow[m] = nil
			end
		end
		for m in want do
			if glow[m] == nil then
				local h = Instance.new("Highlight")
				h.Name = "HunterGlow"
				h.FillColor = Color3.fromRGB(255, 40, 30)
				h.FillTransparency = 0.55
				h.OutlineColor = Color3.fromRGB(255, 120, 80)
				h.DepthMode = Enum.HighlightDepthMode.Occluded
				h.Parent = m
				glow[m] = h
			end
		end
	end
end

function MapExtrasFx.start()
	if started then
		return
	end
	started = true
	local me = Players.LocalPlayer
	me:GetAttributeChangedSignal("SpringAt"):Connect(function()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local humanoid = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			local v = root.AssemblyLinearVelocity
			local flat = Vector3.new(v.X, 0, v.Z) * 1.4
			root.AssemblyLinearVelocity = flat + Vector3.new(0, C.SPRING_SPEED_UP, 0)
		end
	end)
	task.spawn(hunterSights, me)
end

return MapExtrasFx
