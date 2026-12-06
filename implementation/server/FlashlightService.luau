--!strict
-- FlashlightService (owner request 2026-12-04; 2026-12-05 no "third hand"): remote FlashlightRemotes.Toggle (C->S,
-- on: boolean), rate-limited. The server keeps a small light welded to the chest (a strap-on tactical light) with a
-- SpotLight, so every player sees the beam; the owner's client hides it and draws its own under-barrel light in first
-- person (FlashlightController). Character attribute "Flashlight" = on/off. The beam follows the body yaw, not the
-- head pitch. [ROBLOX] HYPOTHESIS.

-- D-112 (owner 2026-12-06): flashlight tiers. Remote FlashlightRemotes.Upgrade (C->S, no args): buys the next tier
-- (FlashlightConfig) with points; rate-limited; Player attribute FlashTier; the chest beam and an aura light follow the
-- tier. A new game (RoundService.GameStarted) puts everyone back to tier 0.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlashlightConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FlashlightConfig"))

local FlashlightService = {}

local REMOTES_FOLDER = "FlashlightRemotes"
local lastToggle: { [Player]: number } = {}
local lastUpgrade: { [Player]: number } = {}

-- The chest beam + aura for the player's tier (server copy, seen by everyone else).
local function applyTier(player: Player)
	local character = player.Character
	local torch = character and character:FindFirstChild("Torch")
	if torch == nil then
		return
	end
	local t = FlashlightConfig.tier(player:GetAttribute(FlashlightConfig.ATTRIBUTE))
	local beam = torch:FindFirstChild("Beam")
	if beam and beam:IsA("SpotLight") then
		beam.Range = t.range
		beam.Brightness = t.brightness
		beam.Angle = t.angle
	end
	local aura = torch:FindFirstChild("Aura") :: PointLight?
	if aura == nil and t.aura > 0 then
		local a = Instance.new("PointLight")
		a.Name = "Aura"
		a.Color = Color3.fromRGB(255, 236, 205)
		a.Shadows = false
		a.Parent = torch
		aura = a
	end
	if aura then
		aura.Range = t.aura
		aura.Brightness = t.auraBrightness
		aura.Enabled = t.aura > 0 and character:GetAttribute("Flashlight") == true
	end
end

local function torchOf(character: Model): BasePart?
	local existing = character:FindFirstChild("Torch")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
	if torso == nil or not torso:IsA("BasePart") then
		return nil
	end
	local torch = Instance.new("Part")
	torch.Name = "Torch"
	torch.Size = Vector3.new(0.3, 0.3, 0.45)
	torch.Color = Color3.fromRGB(30, 30, 32)
	torch.Material = Enum.Material.Metal
	torch.CanCollide = false
	torch.CanQuery = false
	torch.CanTouch = false
	torch.Massless = true
	-- strapped to the left chest, pointing forward
	torch.CFrame = torso.CFrame * CFrame.new(-torso.Size.X * 0.25, torso.Size.Y * 0.28, -torso.Size.Z / 2 - 0.2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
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
	applyTier(player)
end

local function onUpgrade(player: Player)
	local now = os.clock()
	if now - (lastUpgrade[player] or -math.huge) < 0.5 then
		return
	end
	lastUpgrade[player] = now
	local current = player:GetAttribute(FlashlightConfig.ATTRIBUTE)
	local n = if type(current) == "number" then current else 0
	local nextTier = FlashlightConfig.next(n)
	if nextTier == nil then
		return
	end
	local ok, Economy = pcall(require, script.Parent:WaitForChild("EconomyService"))
	if not ok or not Economy.trySpend(player, nextTier.cost, "flashlight") then
		player:SetAttribute(
			"NoticeToast",
			string.format("Need %d points for the %s", nextTier.cost, nextTier.name) .. "|" .. now
		)
		return
	end
	player:SetAttribute(FlashlightConfig.ATTRIBUTE, n + 1)
	player:SetAttribute("NoticeToast", "Flashlight upgraded: " .. nextTier.name .. "|" .. now)
	applyTier(player)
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
	local upgrade = Instance.new("RemoteEvent")
	upgrade.Name = FlashlightConfig.REMOTE
	upgrade.Parent = folder
	upgrade.OnServerEvent:Connect(onUpgrade)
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
		lastUpgrade[p] = nil
	end)
	for _, p in Players:GetPlayers() do
		p:SetAttribute(FlashlightConfig.ATTRIBUTE, 0)
	end
	Players.PlayerAdded:Connect(function(p: Player)
		p:SetAttribute(FlashlightConfig.ATTRIBUTE, 0)
	end)
	-- a new game: everyone back to tier 0 (no RoundService on a PvP map: tiers then just stay)
	local rs = script.Parent:FindFirstChild("RoundService")
	if rs then
		local ok, RoundService = pcall(require, rs)
		if ok and RoundService.GameStarted then
			RoundService.GameStarted.connect(function()
				for _, p in Players:GetPlayers() do
					p:SetAttribute(FlashlightConfig.ATTRIBUTE, 0)
					applyTier(p)
				end
			end)
		end
	end
end

return FlashlightService
