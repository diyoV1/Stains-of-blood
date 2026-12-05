--!strict
-- FlashlightController (client, 2026-12-04): V (gamepad DPadUp) toggles a flashlight held in the off (left) hand.
-- First person: a local torch (body + lit lens + sleeve) sits low-left in view and its SpotLight shines where you look,
-- with a little lag and bob so it feels hand-held. The server copy on your character (FlashlightService) is hidden for
-- you and seen by everyone else. Turns off by itself in menus and when you go down.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FlashlightController = {}

local started = false
local OFFSET = CFrame.new(-1.45, -0.78, -1.9) -- low left of the view, clear of the gun's support hand
local LAG = 14 -- higher = snappier follow

function FlashlightController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local on = false
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("FlashlightRemotes", 60)
		local r = folder and folder:WaitForChild("Toggle", 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)

	-- local first-person torch
	local model = Instance.new("Model")
	model.Name = "LocalFlashlight"
	local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material, at: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p:SetAttribute("Offset", at)
		p.Parent = model
		return p
	end
	local body =
		piece("Body", Vector3.new(0.22, 0.22, 0.9), Color3.fromRGB(28, 28, 30), Enum.Material.Metal, CFrame.new())
	local head = piece(
		"Head",
		Vector3.new(0.32, 0.32, 0.22),
		Color3.fromRGB(45, 45, 48),
		Enum.Material.Metal,
		CFrame.new(0, 0, -0.52)
	)
	local lens = piece(
		"Lens",
		Vector3.new(0.26, 0.26, 0.04),
		Color3.fromRGB(255, 246, 220),
		Enum.Material.Neon,
		CFrame.new(0, 0, -0.64)
	)
	local hand = piece(
		"Hand",
		Vector3.new(0.34, 0.3, 0.42),
		Color3.fromRGB(64, 56, 46),
		Enum.Material.Fabric,
		CFrame.new(0, -0.05, 0.12)
	)
	local sleeve = piece(
		"Sleeve",
		Vector3.new(0.4, 0.4, 1.2),
		Color3.fromRGB(46, 50, 40),
		Enum.Material.Fabric,
		CFrame.new(0.05, -0.12, 0.85)
	)
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 48
	beam.Range = 50
	beam.Brightness = 3.2
	beam.Color = Color3.fromRGB(255, 244, 220)
	beam.Shadows = true
	beam.Parent = lens
	local glow = Instance.new("PointLight")
	glow.Range = 3
	glow.Brightness = 0.6
	glow.Color = Color3.fromRGB(255, 240, 210)
	glow.Parent = lens
	local parts = { body, head, lens, hand, sleeve }
	model.Parent = nil

	local current: CFrame? = nil
	local bobT = 0

	local function hideServerTorch()
		local character = player.Character
		local torch = character and character:FindFirstChild("Torch")
		if torch and torch:IsA("BasePart") then
			torch.LocalTransparencyModifier = 1
			local b = torch:FindFirstChild("Beam")
			if b and b:IsA("SpotLight") then
				b.Enabled = false -- local only: our own beam comes from the view torch
			end
		end
	end

	local function setOn(v: boolean)
		if v == on then
			return
		end
		on = v
		model.Parent = if on then Workspace.CurrentCamera else nil
		current = nil
		if remote then
			remote:FireServer(on)
		end
	end

	RunService:BindToRenderStep("SoB_Flashlight", Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		if not on then
			return
		end
		local downed = player:GetAttribute("LifeState") ~= nil and player:GetAttribute("LifeState") ~= "Alive"
		if player:GetAttribute("MenuOpen") == true or downed then
			setOn(false)
			return
		end
		hideServerTorch()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local speed = if root and root:IsA("BasePart")
			then Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
			else 0
		bobT += dt * (2 + speed * 0.45)
		local bob = math.min(speed / 16, 1.4)
		local sway = CFrame.new(math.sin(bobT) * 0.03 * bob, math.abs(math.cos(bobT)) * 0.035 * bob, 0)
		local target = cam.CFrame * OFFSET * sway * CFrame.Angles(math.rad(1.5), math.rad(4), 0)
		local a = 1 - math.exp(-LAG * dt)
		current = if current then (current :: CFrame):Lerp(target, a) else target
		for _, p in parts do
			local off = p:GetAttribute("Offset")
			p.CFrame = (current :: CFrame) * (if typeof(off) == "CFrame" then off else CFrame.new())
		end
	end)

	ContextActionService:BindAction(
		"SoB_Flashlight",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			setOn(not on)
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.KeyCode.V,
		Enum.KeyCode.DPadUp
	)
	-- a new character (PLAY, respawn) gets a fresh server torch: keep the light on and tell the server again
	player.CharacterAdded:Connect(function(character: Model)
		current = nil
		if on then
			character:WaitForChild("Left Arm", 10)
			if on and remote then
				remote:FireServer(true)
			end
		end
	end)
end

return FlashlightController
