--!strict
-- TeamHud (client, gap step 19, 2026-12-05): co-op presentation.
--   * Team scoreboard: hold the scoreboard key (default Tab; gamepad: HOLD Select — a quick tap opens the inventory) to see every player's points, kills,
--     headshots, downs and revives (Player attributes Points / Stat_<name>, EconomyService + StatsService), best first,
--     plus the round. Replaces Roblox's own player list, which Tab also opens.
--   * Teammate outlines: every other player's character gets a Highlight (outline only, seen through walls) — red-orange
--     while downed — so the team never loses each other (BO3 shows teammates through walls [STOCK]).
--   * TeamHud.invite(): opens Roblox's invite-friends prompt (SocialService:PromptGameInvite) when the platform allows.
-- Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")

local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
local InventoryHud = require(script.Parent:WaitForChild("InventoryHud"))
local BannerView = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("BannerView")) -- D-109

local NameTags = require(script.Parent:WaitForChild("NameTags"))

local SELECT_HOLD = 0.3 -- s: gamepad Select held this long = scoreboard; a shorter tap opens the inventory pack

local TeamHud = {}
local started = false

local COLUMNS = { "Points", "Stat_Kills", "Stat_Headshots", "Stat_Downs", "Stat_Revives" }
local HEADERS = { "POINTS", "KILLS", "HEADSHOTS", "DOWNS", "REVIVES" }
local OUTLINE = Color3.fromRGB(235, 220, 200)
local OUTLINE_DOWN = Color3.fromRGB(255, 90, 40)

-- Opens the Roblox invite prompt; false when this player cannot invite (or the call failed).
function TeamHud.invite(): boolean
	local player = Players.LocalPlayer
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not ok or not can then
		return false
	end
	return (pcall(function()
		SocialService:PromptGameInvite(player)
	end))
end

local function num(p: Player, attr: string): number
	local v = p:GetAttribute(attr)
	return if type(v) == "number" then v else 0
end

local function cell(parent: Instance, text: string, x: number, w: number, bold: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(x, 0)
	l.Size = UDim2.fromScale(w, 1)
	l.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		if bold then Enum.FontWeight.Bold else Enum.FontWeight.Medium
	)
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(235, 225, 215)
	l.TextXAlignment = if x == 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	l.Text = text
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 22
	limit.Parent = l
	return l
end

local function buildBoard(gui: ScreenGui): (Frame, Frame, TextLabel)
	local board = Instance.new("Frame")
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, 0.42)
	board.Size = UDim2.fromScale(0.5, 0.36)
	board.BackgroundColor3 = Color3.fromRGB(14, 8, 8)
	board.BackgroundTransparency = 0.15
	board.BorderSizePixel = 0
	board.Visible = false
	board.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(120, 20, 15)
	stroke.Thickness = 2
	stroke.Parent = board
	local title = cell(board, "", 0, 1, true)
	title.Position = UDim2.fromScale(0.03, 0.02)
	title.Size = UDim2.fromScale(0.94, 0.11)
	title.TextColor3 = Color3.fromRGB(220, 60, 40)
	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromScale(0.03, 0.15)
	header.Size = UDim2.fromScale(0.94, 0.08)
	header.Parent = board
	cell(header, "PLAYER", 0, 0.3, true).TextColor3 = Color3.fromRGB(170, 150, 140)
	for i, h in HEADERS do
		cell(header, h, 0.3 + (i - 1) * 0.14, 0.14, true).TextColor3 = Color3.fromRGB(170, 150, 140)
	end
	local rows = Instance.new("Frame")
	rows.BackgroundTransparency = 1
	rows.Position = UDim2.fromScale(0.03, 0.25)
	rows.Size = UDim2.fromScale(0.94, 0.72)
	rows.Parent = board
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0.02, 0)
	list.Parent = rows
	return board, rows, title
end

local function fillBoard(rows: Frame, title: TextLabel)
	for _, c in rows:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		return num(a, "Points") > num(b, "Points")
	end)
	local me = Players.LocalPlayer
	for i, p in players do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.fromScale(1, 0.2)
		row.BackgroundColor3 = if p == me then Color3.fromRGB(70, 20, 16) else Color3.fromRGB(30, 18, 16)
		row.BackgroundTransparency = 0.3
		row.BorderSizePixel = 0
		row.Parent = rows
		-- D-109: the player's banner carries their name (DOWNED shown under it)
		local downed = p:GetAttribute("LifeState") == "Downed"
		local banner = BannerView.make(row, BannerView.idOf(p), {
			title = p.DisplayName,
			sub = if downed then "DOWNED" else NameTags.titleOf(p), -- D-132: their worn title
			tag = false,
			zIndex = row.ZIndex,
		})
		banner.Position = UDim2.fromScale(0.005, 0.08)
		banner.Size = UDim2.fromScale(0.29, 0.84)
		for c, attr in COLUMNS do
			cell(row, tostring(math.floor(num(p, attr))), 0.3 + (c - 1) * 0.14, 0.14, false)
		end
	end
	local state = ReplicatedStorage:FindFirstChild("GameState")
	local round = state and state:GetAttribute("Round")
	title.Text = if type(round) == "number" and round > 0 then string.format("ROUND %d", round) else "TEAM"
end

local function outline(p: Player)
	local function apply(character: Model)
		local h = character:FindFirstChild("SoB_TeamOutline")
		if h == nil then
			local hl = Instance.new("Highlight")
			hl.Name = "SoB_TeamOutline"
			hl.FillTransparency = 1
			hl.OutlineTransparency = 0.35
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Adornee = character
			hl.Parent = character
			h = hl
		end
		local hl = h :: Highlight
		hl.OutlineColor = if p:GetAttribute("LifeState") == "Downed" then OUTLINE_DOWN else OUTLINE
	end
	p.CharacterAdded:Connect(apply)
	if p.Character then
		apply(p.Character)
	end
	p:GetAttributeChangedSignal("LifeState"):Connect(function()
		if p.Character then
			apply(p.Character)
		end
	end)
end

function TeamHud.start()
	if started then
		return
	end
	started = true
	local me = Players.LocalPlayer
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Team"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Parent = me:WaitForChild("PlayerGui")
	local board, rows, title = buildBoard(gui)
	local open = false
	local pressId = 0
	local selectDown = false
	local pressAt = 0
	local function refresh()
		if open then
			fillBoard(rows, title)
		end
	end
	KeyBind.bind(
		"SoB_Scoreboard",
		"scoreboard",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if me:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			local pad = _i.KeyCode == Enum.KeyCode.ButtonSelect
			if state == Enum.UserInputState.Begin then
				pressId += 1
				local my = pressId
				local function show()
					open = true
					fillBoard(rows, title)
					board.Visible = true
				end
				if pad then
					task.delay(SELECT_HOLD, function()
						if my == pressId and selectDown then
							show()
						end
					end)
					selectDown = true
					pressAt = os.clock()
				else
					show()
				end
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				if pad then
					selectDown = false
					if not open and os.clock() - pressAt < SELECT_HOLD and state == Enum.UserInputState.End then
						local toggle = InventoryHud.togglePack
						if toggle then
							toggle() -- a quick tap on Select: the inventory pack
						end
					end
				end
				open = false
				board.Visible = false
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ Enum.KeyCode.ButtonSelect }
	)
	task.spawn(function()
		while true do
			task.wait(0.5)
			refresh()
		end
	end)
	for _, p in Players:GetPlayers() do
		if p ~= me then
			outline(p)
		end
	end
	Players.PlayerAdded:Connect(outline)
end

return TeamHud
