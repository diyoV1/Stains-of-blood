--!strict
-- FlashlightService (owner request 2026-12-04: "a flashlight you can hold in your second hand if the place is too
-- dark"). Remote FlashlightRemotes.Toggle (C->S, on: boolean), rate-limited. The server keeps a small torch part welded
-- to the character's left arm with a SpotLight, so every player sees the beam; the owner's client hides that one and
-- draws its own torch in first person (FlashlightController). Character attribute "Flashlight" = on/off.
-- The beam follows the arm, which follows the body yaw; the head pitch is not used (R6 arm). [ROBLOX] HYPOTHESIS.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlashlightService = {}

local REMOTES_FOLDER = "FlashlightRemotes"
local lastToggle: { [Player]: number } = {}

local function torchOf(character: Model): BasePart?
	local existing = character:FindFirstChild("Torch")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local arm = character:FindFirstChild("Left Arm") or character:FindFirstChild("LeftHand")
	if arm == nil or not arm:IsA("BasePart") then
		return nil
	end
	local torch = Instance.new("Part")
	torch.Name = "Torch"
	torch.Size = Vector3.new(0.35, 0.35, 1.1)
	torch.Color = Color3.fromRGB(30, 30, 32)
	torch.Material = Enum.Material.Metal
	torch.CanCollide = false
	torch.CanQuery = false
	torch.CanTouch = false
	torch.Massless = true
	-- in the hand, pointing forward
	torch.CFrame = arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, -0.45)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = arm
	weld.Part1 = torch
	weld.Parent = torch
	local light = Instance.new("SpotLight")
	light.Name = "Beam"
	light.Face = Enum.NormalId.Front
	light.Angle = 50
	light.Range = 45
	light.Brightness = 3
	light.Color = Color3.fromRGB(255, 244, 220)
	light.Shadows = true
	light.Enabled = false
	light.Parent = torch
	torch.Parent = character
	return torch
end

local function set(player: Player, on: boolean)
	local character = player.Character
	if character == nil then
		return
	end
	local torch = torchOf(character)
	if torch == nil then
		return
	end
	local beam = torch:FindFirstChild("Beam")
	if beam and beam:IsA("SpotLight") then
		beam.Enabled = on
	end
	torch.Transparency = if on then 0 else 1
	character:SetAttribute("Flashlight", on)
end

function FlashlightService.init()
	local folder = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = REMOTES_FOLDER
		folder.Parent = ReplicatedStorage
	end
	local toggle = Instance.new("RemoteEvent")
	toggle.Name = "Toggle"
	toggle.Parent = folder
	toggle.OnServerEvent:Connect(function(player: Player, on: any)
		if type(on) ~= "boolean" then
			return
		end
		local now = os.clock()
		if now - (lastToggle[player] or -math.huge) < 0.2 then
			return
		end
		lastToggle[player] = now
		set(player, on)
	end)
end

function FlashlightService.start()
	Players.PlayerRemoving:Connect(function(p: Player)
		lastToggle[p] = nil
	end)
end

return FlashlightService
