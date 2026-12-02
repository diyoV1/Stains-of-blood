--!strict
-- CharacterService (server, run item 3): spawns players with the survivor body (CharacterConfig).
--   * init(): if ServerStorage.SoBCharacters.<SURVIVOR_MODEL> exists and StarterPlayer has no StarterCharacter, copies it
--     there as "StarterCharacter" (the engine then uses it for LoadCharacter). Warns if it does not look like an R15 rig.
--   * load(player): the one place characters are created (PlayerStateService calls it): imported model -> LoadCharacter;
--     no model -> LoadCharacterWithHumanoidDescription(placeholder); MODE "avatar" -> LoadCharacter.
-- Presentation only; gameplay (health, hitboxes for zombie targeting = HumanoidRootPart) is unchanged.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CharacterConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CharacterConfig"))

local R15_PARTS = { "Head", "UpperTorso", "LowerTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftHand" }

local CharacterService = {}
local initialised = false
local hasImported = false
local description: HumanoidDescription? = nil

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function buildPlaceholder(): HumanoidDescription
	local p = CharacterConfig.PLACEHOLDER
	local d = Instance.new("HumanoidDescription")
	d.HeightScale = p.HEIGHT
	d.WidthScale = p.WIDTH
	d.DepthScale = p.DEPTH
	d.HeadScale = p.HEAD
	d.BodyTypeScale = p.BODY_TYPE
	d.ProportionScale = p.PROPORTION
	d.HeadColor = rgb(p.SKIN)
	d.LeftArmColor = rgb(p.JACKET)
	d.RightArmColor = rgb(p.JACKET)
	d.TorsoColor = rgb(p.JACKET)
	d.LeftLegColor = rgb(p.TROUSERS)
	d.RightLegColor = rgb(p.TROUSERS)
	d.Shirt = p.SHIRT_TEMPLATE
	d.Pants = p.PANTS_TEMPLATE
	return d
end

function CharacterService.init()
	if initialised then
		return
	end
	initialised = true
	if StarterPlayer:FindFirstChild("StarterCharacter") then
		hasImported = true
		return
	end
	local folder = ServerStorage:FindFirstChild(CharacterConfig.ASSET_FOLDER)
	local source = folder and folder:FindFirstChild(CharacterConfig.SURVIVOR_MODEL)
	if source and source:IsA("Model") and CharacterConfig.MODE == "survivor" then
		if source:FindFirstChildOfClass("Humanoid") == nil or source:FindFirstChild("HumanoidRootPart") == nil then
			warn(
				"[CharacterService] "
					.. source:GetFullName()
					.. " has no Humanoid/HumanoidRootPart; using the placeholder"
			)
		else
			for _, name in R15_PARTS do
				if source:FindFirstChild(name) == nil then
					warn(
						"[CharacterService] imported character is missing R15 part "
							.. name
							.. " (see content/character-import.md)"
					)
				end
			end
			local copy = source:Clone()
			copy.Name = "StarterCharacter"
			copy.Parent = StarterPlayer
			hasImported = true
		end
	end
	if not hasImported and CharacterConfig.MODE == "survivor" then
		description = buildPlaceholder()
	end
	print(
		"[CharacterService] body: "
			.. (if hasImported then "imported model" elseif description then "placeholder" else "avatar")
	)
end

function CharacterService.start() end

-- Spawns (or respawns) the player's character. Yields like LoadCharacter.
function CharacterService.load(player: Player)
	if player.Parent ~= Players then
		return
	end
	local d = description
	if d and not hasImported then
		local ok, err = pcall(function()
			player:LoadCharacterWithHumanoidDescription(d:Clone())
		end)
		if ok then
			return
		end
		warn("[CharacterService] placeholder body failed, using the avatar: " .. tostring(err))
	end
	player:LoadCharacter()
end

return CharacterService
