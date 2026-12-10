--!strict
-- NameTags (client, D-132): teammates' name, worn emblem and worn title (LOCKER: Cos_emblem / Cos_title) over their
-- heads, in place of Roblox's plain name. Seen up close only, never through walls; the local player has none.
-- Zombie modes only (in PvP a tag would give a hiding player away). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))

local NameTags = {}

local MAX_DISTANCE = 60
local KINDS = { "title", "emblem" }
local started = false

local function worn(player: Player, kind: string): any
	return C.logic.get(player:GetAttribute(C.ATTRIBUTE_PREFIX .. kind))
end

-- The player's worn title, or nil.
function NameTags.titleOf(player: Player): string?
	local item = worn(player, "title")
	return if item then string.upper(item.name) else nil
end

local function line(parent: Instance, y: number, height: number, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0, y)
	l.Size = UDim2.fromScale(1, height)
	l.Font = font
	l.TextScaled = true
	l.TextStrokeTransparency = 0.4
	l.Parent = parent
	return l
end

local function fill(player: Player, name: TextLabel, title: TextLabel)
	local emblem = worn(player, "emblem")
	local glyph = if emblem and emblem.glyph then emblem.glyph .. " " else ""
	name.Text = glyph .. player.DisplayName
	name.TextColor3 = Color3.fromRGB(240, 230, 220)
	title.Text = NameTags.titleOf(player) or ""
	local item = worn(player, "title")
	local rgb = if item then C.RARITY_COLOR[item.rarity] else nil
	title.TextColor3 = if rgb then Color3.fromRGB(rgb[1], rgb[2], rgb[3]) else name.TextColor3
end

local function watch(player: Player)
	local function tag(character: Model)
		local head = character:WaitForChild("Head", 10)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if head == nil or humanoid == nil or not humanoid:IsA("Humanoid") then
			return
		end
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local gui = Instance.new("BillboardGui")
		gui.Name = "SoB_NameTag"
		gui.Adornee = head :: BasePart
		gui.Size = UDim2.fromScale(5, 1.1)
		gui.StudsOffset = Vector3.new(0, 1.9, 0)
		gui.MaxDistance = MAX_DISTANCE
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		local name = line(gui, 0, 0.58, Enum.Font.GothamBold)
		local title = line(gui, 0.6, 0.4, Enum.Font.GothamMedium)
		fill(player, name, title)
		gui.Parent = character
	end
	player.CharacterAdded:Connect(tag)
	if player.Character then
		task.spawn(tag, player.Character)
	end
	for _, kind in KINDS do
		player:GetAttributeChangedSignal(C.ATTRIBUTE_PREFIX .. kind):Connect(function()
			local gui = player.Character and player.Character:FindFirstChild("SoB_NameTag")
			local labels = if gui then gui:GetChildren() else {}
			if #labels == 2 then
				fill(player, labels[1] :: TextLabel, labels[2] :: TextLabel)
			end
		end)
	end
end

function NameTags.start()
	if started then
		return
	end
	started = true
	local me = Players.LocalPlayer
	for _, p in Players:GetPlayers() do
		if p ~= me then
			task.spawn(watch, p)
		end
	end
	Players.PlayerAdded:Connect(watch)
end

return NameTags
