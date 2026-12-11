--!strict
-- LobbyScreens (D-117, lobby place only): the PLAY flow the owner chose (wireframe approved 2026-12-07).
--   PLAY         mode tabs (Zombies / Story / Versus) + CREATE SERVER · JOIN A SERVER · QUICK PLAY · BACK
--   YOUR SERVER  leader picks mode / map / difficulty-or-rules (◀ ▶), player cards (★ leader, READY, INVITE on empty
--                slots, KICK for the leader), FILL WITH RANDOMS (leader), READY, START / CANCEL (leader), LEAVE,
--                WALK IN LOBBY (closes the menu so you can walk around the 3D hub; P reopens this screen)
--   JOIN A SERVER  open servers of the chosen mode: host · map · option · players · JOIN; REFRESH; BACK
-- Presentation only: it reads ReplicatedStorage.Parties.<PartyId> attributes and sends intents (LobbyRemotes); the
-- server (PartyService / OpenServersService) decides everything. Dark fire-and-blood look, original layout.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local DifficultyConfig = require(Shared:WaitForChild("DifficultyConfig"))
local DeathmatchConfig = require(Shared:WaitForChild("DeathmatchConfig"))
local StoryConfig = require(Shared:WaitForChild("StoryConfig"))

local player = Players.LocalPlayer
local LobbyScreens = {}

local BLOOD = Color3.fromRGB(150, 20, 18)
local FIRE = Color3.fromRGB(235, 95, 25)
local BONE = Color3.fromRGB(235, 225, 210)
local ASH = Color3.fromRGB(150, 140, 135)
local PANEL = Color3.fromRGB(14, 10, 10)
local TITLE_FONT = Enum.Font.Creepster
local BODY_FONT = Enum.Font.GothamBold

type Choice = { id: string, name: string }

local gui: ScreenGui? = nil
local screens: { [string]: Frame } = {}
local current = "play"
local tabMode = LobbyConfig.DEFAULT_MODE
local onWalk: (() -> ())? = nil
local renderYourServer: () -> () = function() end

---------------------------------------------------------------- remotes
local function remote(name: string): Instance?
	local f = ReplicatedStorage:FindFirstChild(LobbyConfig.REMOTES_FOLDER)
	return f and f:FindFirstChild(name)
end

local function act(action: string, a: any?, b: any?, c: any?)
	local r = remote("Action")
	if r and r:IsA("RemoteEvent") then
		r:FireServer(action, a, b, c)
	end
end

---------------------------------------------------------------- choices per mode
-- D-139: STORY lists chapters (`open` = only the ones this player has unlocked)
local function mapsFor(mode: string, open: boolean?): { Choice }
	local out: { Choice } = {}
	if mode == "Story" then
		local done = StoryConfig.logic.doneFor(Players.LocalPlayer)
		for n, c in StoryConfig.CHAPTERS do
			if not open or StoryConfig.logic.unlocked(n, done) then
				local name = string.format("%d. %s", n, c.name)
				-- D-140: with a saved game there are two ways in
				if StoryConfig.logic.unpackSave(c, Players.LocalPlayer:GetAttribute("Life_Save" .. n)) then
					table.insert(out, { id = StoryConfig.logic.mapKey(n), name = name .. " (continue)" })
					table.insert(out, { id = StoryConfig.logic.mapKey(n, true), name = name .. " (start over)" })
				else
					table.insert(out, { id = StoryConfig.logic.mapKey(n), name = name })
				end
			end
		end
		return out
	end
	for _, m in LobbyConfig.MAPS do
		local fits = if mode == "Versus" then m.mapMode == "Deathmatch" else m.mapMode ~= "Deathmatch"
		if fits then
			table.insert(out, { id = m.id, name = m.name })
		end
	end
	return out
end

local function optsFor(mode: string): { Choice }
	local out: { Choice } = {}
	if mode == "Versus" then
		for _, r in DeathmatchConfig.RULES do
			table.insert(out, { id = r.id, name = r.name })
		end
	else
		for _, p in DifficultyConfig.PRESETS do
			table.insert(out, { id = p.id, name = p.name })
		end
	end
	return out
end

local function nameOf(list: { Choice }, id: any): string
	for _, c in list do
		if c.id == id then
			return c.name
		end
	end
	return "—"
end

local function cycle(list: { Choice }, id: any, step: number): string?
	if #list == 0 then
		return nil
	end
	local i = 0
	for k, c in list do
		if c.id == id then
			i = k
		end
	end
	return list[((i - 1 + step) % #list) + 1].id
end

---------------------------------------------------------------- widgets
local function label(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	color: Color3?,
	font: Enum.Font?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.TextScaled = true
	l.Font = font or BODY_FONT
	l.TextColor3 = color or BONE
	l.TextStrokeTransparency = 0.5
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, pos: UDim2, size: UDim2, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Position = pos
	b.Size = size
	b.BackgroundColor3 = Color3.fromRGB(36, 12, 10)
	b.AutoButtonColor = true
	b.Text = text
	b.TextScaled = true
	b.Font = BODY_FONT
	b.TextColor3 = BONE
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = BLOOD
	stroke.Thickness = 2
	stroke.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.15, 0)
	pad.PaddingBottom = UDim.new(0.15, 0)
	pad.Parent = b
	b.MouseEnter:Connect(function()
		stroke.Color = FIRE
	end)
	b.MouseLeave:Connect(function()
		stroke.Color = BLOOD
	end)
	b.Activated:Connect(onClick)
	return b
end

local function panel(name: string, title: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.72, 0.82)
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 0.04
	f.Visible = false
	f.Active = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = BLOOD
	stroke.Thickness = 2
	stroke.Parent = f
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.6
	ratio.Parent = f
	label(f, title, UDim2.fromScale(0.04, 0.03), UDim2.fromScale(0.6, 0.1), FIRE, TITLE_FONT).TextXAlignment =
		Enum.TextXAlignment.Left
	f.Parent = gui
	screens[name] = f
	return f
end

local function show(name: string)
	current = name
	for n, f in screens do
		f.Visible = n == name
	end
	if name == "server" then
		renderYourServer()
	end
end

local function myParty(): Instance?
	local id = player:GetAttribute("PartyId")
	local parties = ReplicatedStorage:FindFirstChild(LobbyConfig.PARTIES_FOLDER)
	return if type(id) == "string" and parties then parties:FindFirstChild(id) else nil
end

local function decode(v: any): { number }
	if type(v) ~= "string" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v)
	return if ok and type(t) == "table" then t else {}
end

---------------------------------------------------------------- toast
local toast: TextLabel? = nil
local function showNotice(text: string)
	local t = toast
	if t == nil then
		return
	end
	t.Text = text
	t.Visible = true
	local stamp = os.clock()
	t:SetAttribute("At", stamp)
	task.delay(3, function()
		if t:GetAttribute("At") == stamp then
			t.Visible = false
		end
	end)
end

---------------------------------------------------------------- PLAY screen
local function buildPlay()
	local f = panel("play", "PLAY")
	local tabs: { [string]: TextButton } = {}
	local function paintTabs()
		for m, b in tabs do
			b.BackgroundColor3 = if m == tabMode then Color3.fromRGB(110, 20, 16) else Color3.fromRGB(36, 12, 10)
		end
	end
	for i, m in LobbyConfig.MODES do
		tabs[m] = button(
			f,
			string.upper(m),
			UDim2.fromScale(0.28 + (i - 1) * 0.15, 0.04),
			UDim2.fromScale(0.13, 0.07),
			function()
				tabMode = m
				paintTabs()
			end
		)
	end
	paintTabs()
	local function card(x: number, title: string, body: string, onClick: () -> ())
		local b = button(f, "", UDim2.fromScale(x, 0.2), UDim2.fromScale(0.42, 0.5), onClick)
		label(b, title, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.22), FIRE, TITLE_FONT)
		label(b, body, UDim2.fromScale(0.08, 0.4), UDim2.fromScale(0.84, 0.4), ASH, Enum.Font.Gotham).TextWrapped = true
	end
	card(
		0.05,
		"CREATE SERVER",
		"Your own private game. Only you and invited friends can join, unless you turn on FILL.",
		function()
			act("create", tabMode)
			show("server")
		end
	)
	card(0.53, "JOIN A SERVER", "Pick an open server and play with whoever is in it.", function()
		show("list")
		LobbyScreens.refreshList()
	end)
	button(f, "QUICK PLAY", UDim2.fromScale(0.3, 0.75), UDim2.fromScale(0.4, 0.09), function()
		local r = remote("Quick")
		if r and r:IsA("RemoteEvent") then
			r:FireServer(tabMode)
		end
		show("server")
	end)
	label(
		f,
		"joins the fullest open server",
		UDim2.fromScale(0.3, 0.845),
		UDim2.fromScale(0.4, 0.04),
		ASH,
		Enum.Font.Gotham
	)
	button(f, "← BACK", UDim2.fromScale(0.8, 0.88), UDim2.fromScale(0.16, 0.08), function()
		LobbyScreens.close()
	end)
end

---------------------------------------------------------------- YOUR SERVER screen
local function buildServer()
	local f = panel("server", "YOUR SERVER")
	local rowY = { 0.16, 0.25, 0.34 }
	local names = { "MODE", "MAP", "OPTION" }
	local values: { TextLabel } = {}
	local arrows: { TextButton } = {}
	for i = 1, 3 do
		label(f, names[i], UDim2.fromScale(0.05, rowY[i]), UDim2.fromScale(0.14, 0.07), ASH).TextXAlignment =
			Enum.TextXAlignment.Left
		values[i] = label(f, "", UDim2.fromScale(0.27, rowY[i]), UDim2.fromScale(0.28, 0.07))
		for _, step in { -1, 1 } do
			local x = if step < 0 then 0.2 else 0.56
			local b = button(
				f,
				if step < 0 then "◀" else "▶",
				UDim2.fromScale(x, rowY[i]),
				UDim2.fromScale(0.06, 0.07),
				function()
					local p = myParty()
					if p == nil then
						return
					end
					local mode = p:GetAttribute("Mode") :: string
					local map, opt = p:GetAttribute("Map"), p:GetAttribute("Opt")
					if i == 1 then
						local idx = table.find(LobbyConfig.MODES, mode) or 1
						local newMode = LobbyConfig.MODES[((idx - 1 + step) % #LobbyConfig.MODES) + 1]
						local first = mapsFor(newMode)[1]
						act("pick", newMode, first and first.id, nil)
					elseif i == 2 then
						act("pick", mode, cycle(mapsFor(mode, true), map, step), opt)
					else
						act("pick", mode, map or (mapsFor(mode)[1] or {}).id, cycle(optsFor(mode), opt, step))
					end
				end
			)
			table.insert(arrows, b)
		end
	end
	local countLabel = label(f, "", UDim2.fromScale(0.66, 0.16), UDim2.fromScale(0.3, 0.07), BONE)
	local fillBtn = button(f, "", UDim2.fromScale(0.66, 0.25), UDim2.fromScale(0.3, 0.07), function()
		local p = myParty()
		if p then
			act("fill", not (p:GetAttribute("Fill") == true))
		end
	end)
	local fillHint = label(f, "", UDim2.fromScale(0.66, 0.33), UDim2.fromScale(0.3, 0.05), ASH, Enum.Font.Gotham)
	fillHint.TextWrapped = true

	local cardsFrame = Instance.new("ScrollingFrame")
	cardsFrame.Position = UDim2.fromScale(0.05, 0.45)
	cardsFrame.Size = UDim2.fromScale(0.9, 0.27)
	cardsFrame.BackgroundTransparency = 1
	cardsFrame.ScrollingDirection = Enum.ScrollingDirection.X
	cardsFrame.AutomaticCanvasSize = Enum.AutomaticSize.X
	cardsFrame.CanvasSize = UDim2.new()
	cardsFrame.ScrollBarThickness = 4
	cardsFrame.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0.01, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = cardsFrame

	local readyBtn = button(f, "READY", UDim2.fromScale(0.05, 0.78), UDim2.fromScale(0.2, 0.09), function()
		local p = myParty()
		if p then
			local mine = table.find(decode(p:GetAttribute("Ready")), player.UserId) ~= nil
			act("ready", not mine)
		end
	end)
	local startBtn = button(f, "▶ START", UDim2.fromScale(0.28, 0.78), UDim2.fromScale(0.2, 0.09), function()
		local p = myParty()
		if p and p:GetAttribute("StartsAt") then
			act("cancel")
		else
			act("start")
		end
	end)
	local walkBtn = button(f, "WALK IN LOBBY", UDim2.fromScale(0.51, 0.78), UDim2.fromScale(0.22, 0.09), function()
		local walk = onWalk
		LobbyScreens.close()
		if walk then
			onWalk = nil
			walk()
		end
	end)
	button(f, "LEAVE", UDim2.fromScale(0.76, 0.78), UDim2.fromScale(0.19, 0.09), function()
		act("leave")
		show("play")
	end)
	local countdown = label(f, "", UDim2.fromScale(0.3, 0.9), UDim2.fromScale(0.4, 0.06), FIRE, TITLE_FONT)

	local function card(order: number, uid: number?, isLeader: boolean, isReady: boolean, canKick: boolean)
		local c = Instance.new("Frame")
		c.LayoutOrder = order
		c.Size = UDim2.fromScale(0.235, 1)
		c.BackgroundColor3 = Color3.fromRGB(26, 14, 12)
		c.Parent = cardsFrame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = c
		local stroke = Instance.new("UIStroke")
		stroke.Color = if isReady then FIRE else Color3.fromRGB(60, 30, 28)
		stroke.Thickness = 2
		stroke.Parent = c
		if uid == nil then
			label(c, "empty", UDim2.fromScale(0.05, 0.12), UDim2.fromScale(0.9, 0.25), ASH, Enum.Font.Gotham)
			button(c, "INVITE", UDim2.fromScale(0.15, 0.55), UDim2.fromScale(0.7, 0.3), function()
				LobbyScreens.invite()
			end)
			return
		end
		local p = Players:GetPlayerByUserId(uid)
		local name = if p then p.DisplayName else tostring(uid)
		label(c, (if isLeader then "★ " else "") .. name, UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.28))
		label(
			c,
			if isLeader then "LEADER" elseif isReady then "READY ✔" else "not ready",
			UDim2.fromScale(0.05, 0.42),
			UDim2.fromScale(0.9, 0.2),
			if isReady or isLeader then FIRE else ASH,
			Enum.Font.Gotham
		)
		if canKick then
			button(c, "KICK", UDim2.fromScale(0.3, 0.7), UDim2.fromScale(0.4, 0.22), function()
				act("kick", uid)
			end)
		end
	end

	renderYourServer = function()
		local p = myParty()
		for _, ch in cardsFrame:GetChildren() do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		if p == nil then
			if current == "server" then
				values[1].Text = "joining..."
				values[2].Text, values[3].Text = "", ""
			end
			return
		end
		local party = p :: Instance
		local mode = party:GetAttribute("Mode") :: string
		local leader = party:GetAttribute("Leader")
		local isLeader = leader == player.UserId
		local members = decode(party:GetAttribute("Members"))
		local ready = decode(party:GetAttribute("Ready"))
		local max = party:GetAttribute("Max") :: number? or 4
		values[1].Text = string.upper(tostring(mode))
		values[2].Text = nameOf(mapsFor(mode), party:GetAttribute("Map"))
		values[3].Text = nameOf(optsFor(mode), party:GetAttribute("Opt"))
		for _, a in arrows do
			a.Visible = isLeader
		end
		countLabel.Text = string.format("PLAYERS %d / %d", #members, max)
		local fill = party:GetAttribute("Fill") == true
		fillBtn.Text = "FILL WITH RANDOMS: " .. (if fill then "ON" else "OFF")
		fillBtn.Active = isLeader
		fillBtn.AutoButtonColor = isLeader
		fillHint.Text = if fill then "Strangers can join the empty slots." else "Friends only (invite them)."
		for i = 1, max do
			local uid = members[i]
			card(
				i,
				uid,
				uid ~= nil and uid == leader,
				uid ~= nil and table.find(ready, uid) ~= nil,
				isLeader and uid ~= nil and uid ~= player.UserId
			)
		end
		readyBtn.Visible = not isLeader
		readyBtn.Text = if table.find(ready, player.UserId) then "UNREADY" else "READY"
		startBtn.Visible = isLeader
		startBtn.Text = if party:GetAttribute("StartsAt") then "CANCEL" else "▶ START"
		walkBtn.Visible = onWalk ~= nil
		countdown.Text = ""
	end

	-- countdown text, every frame while visible
	RunService.Heartbeat:Connect(function()
		if current ~= "server" or not f.Visible then
			return
		end
		local p = myParty()
		local at = p and p:GetAttribute("StartsAt")
		countdown.Text = if type(at) == "number"
			then string.format("STARTING IN %d", math.max(0, math.ceil(at - Workspace:GetServerTimeNow())))
			else ""
	end)
end

---------------------------------------------------------------- JOIN A SERVER screen
local listRows: ScrollingFrame? = nil
local listStatus: TextLabel? = nil
local function buildList()
	local f = panel("list", "OPEN SERVERS")
	local header = { "HOST", "MAP", "OPTION", "PLAYERS" }
	for i, h in header do
		label(f, h, UDim2.fromScale(0.05 + (i - 1) * 0.2, 0.15), UDim2.fromScale(0.18, 0.05), ASH).TextXAlignment =
			Enum.TextXAlignment.Left
	end
	local rows = Instance.new("ScrollingFrame")
	rows.Position = UDim2.fromScale(0.04, 0.22)
	rows.Size = UDim2.fromScale(0.92, 0.6)
	rows.BackgroundTransparency = 1
	rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rows.CanvasSize = UDim2.new()
	rows.ScrollBarThickness = 4
	rows.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = rows
	listRows = rows
	listStatus = label(f, "", UDim2.fromScale(0.05, 0.5), UDim2.fromScale(0.9, 0.06), ASH, Enum.Font.Gotham)
	button(f, "↻ REFRESH", UDim2.fromScale(0.52, 0.88), UDim2.fromScale(0.2, 0.08), function()
		LobbyScreens.refreshList()
	end)
	button(f, "← BACK", UDim2.fromScale(0.76, 0.88), UDim2.fromScale(0.2, 0.08), function()
		show("play")
	end)
	label(f, "", UDim2.fromScale(0.05, 0.88), UDim2.fromScale(0.4, 0.08), FIRE).Name = "ModeLabel"
end

function LobbyScreens.refreshList()
	local rows, status = listRows, listStatus
	if rows == nil or status == nil then
		return
	end
	local modeLabel = screens.list:FindFirstChild("ModeLabel") :: TextLabel?
	if modeLabel then
		modeLabel.Text = string.upper(tabMode)
	end
	for _, ch in rows:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	status.Visible = true
	status.Text = "Searching..."
	local r = remote("List")
	if r == nil or not r:IsA("RemoteFunction") then
		status.Text = "The server list is not available."
		return
	end
	local mode = tabMode
	task.spawn(function()
		local ok, list = pcall(function()
			-- D-135: my online friends who are in a match (the server checks them)
			local ids = {}
			pcall(function()
				for _, f in player:GetFriendsOnlineAsync(200) :: any do
					if f.PlaceId == LobbyConfig.MATCH_PLACE_ID and LobbyConfig.MATCH_PLACE_ID > 0 then
						table.insert(ids, f.VisitorId)
					end
				end
			end)
			return (r :: RemoteFunction):InvokeServer(mode, ids)
		end)
		if not ok or type(list) ~= "table" then
			status.Text = "Wait a moment before refreshing again."
			return
		end
		if #list == 0 then
			status.Text = "No open servers. Try QUICK PLAY or CREATE SERVER."
			return
		end
		status.Visible = false
		for i, e in list do
			local row = Instance.new("Frame")
			row.LayoutOrder = i
			row.Size = UDim2.new(1, -8, 0, 44)
			row.BackgroundColor3 = Color3.fromRGB(26, 14, 12)
			row.Parent = rows
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 6)
			corner.Parent = row
			local cols = {
				tostring(e.host),
				nameOf(mapsFor(mode), e.map),
				nameOf(optsFor(mode), e.opt),
				string.format("%d / %d", tonumber(e.count) or 0, tonumber(e.max) or 0),
			}
			for c, text in cols do
				local l = label(row, text, UDim2.fromScale(0.01 + (c - 1) * 0.217, 0.15), UDim2.fromScale(0.2, 0.7))
				l.TextXAlignment = Enum.TextXAlignment.Left
			end
			button(row, "JOIN", UDim2.fromScale(0.86, 0.12), UDim2.fromScale(0.13, 0.76), function()
				local j = remote("JoinOpen")
				if j and j:IsA("RemoteEvent") then
					j:FireServer(e.id)
				end
				show("server")
			end)
		end
	end)
end

---------------------------------------------------------------- public
-- Roblox's invite prompt with the party id as LaunchData: a friend who accepts joins this party (PartyService).
function LobbyScreens.invite()
	task.spawn(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if not ok or not can then
			showNotice("Invites are not available here.")
			return
		end
		local options = Instance.new("ExperienceInviteOptions")
		local id = player:GetAttribute("PartyId")
		if type(id) == "string" then
			options.LaunchData = id
		end
		options.PromptMessage = "Join my server in Stains of Blood"
		pcall(SocialService.PromptGameInvite, SocialService, player, options)
	end)
end

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "LobbyScreens"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 120 -- above the main menu (its transition is 110)
	g.Enabled = false
	gui = g
	buildPlay()
	buildServer()
	buildList()
	local t = label(g, "", UDim2.fromScale(0.3, 0.03), UDim2.fromScale(0.4, 0.05), BONE)
	t.BackgroundTransparency = 0.2
	t.BackgroundColor3 = Color3.fromRGB(40, 10, 8)
	t.Visible = false
	t.ZIndex = 5
	toast = t
	-- Frees the mouse from the first-person camera while these screens are open (a visible Modal button unlocks the
	-- cursor; it stops when the ScreenGui is disabled). Same trick as OwnerPanel / PhoneController.
	local modal = Instance.new("TextButton")
	modal.Name = "CursorUnlock"
	modal.Size = UDim2.fromOffset(0, 0)
	modal.BackgroundTransparency = 1
	modal.Text = ""
	modal.Modal = true
	modal.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")

	-- re-render when my party or any party attribute changes
	local partyConn: RBXScriptConnection? = nil
	local function watch()
		if partyConn then
			partyConn:Disconnect()
			partyConn = nil
		end
		local p = myParty()
		if p then
			partyConn = p.AttributeChanged:Connect(function()
				renderYourServer()
			end)
		end
		renderYourServer()
	end
	player:GetAttributeChangedSignal("PartyId"):Connect(function()
		if player:GetAttribute("PartyId") == nil and current == "server" then
			show("play")
		end
		watch()
	end)
	local parties = ReplicatedStorage:WaitForChild(LobbyConfig.PARTIES_FOLDER, 10)
	if parties then
		parties.ChildAdded:Connect(watch)
	end
	Players.PlayerAdded:Connect(renderYourServer)
	Players.PlayerRemoving:Connect(function()
		task.defer(renderYourServer)
	end)
	watch()
	task.spawn(function()
		local r = ReplicatedStorage:WaitForChild(LobbyConfig.REMOTES_FOLDER, 10)
		local n = r and r:WaitForChild("Notice", 10)
		if n and n:IsA("RemoteEvent") then
			n.OnClientEvent:Connect(function(text: any)
				if type(text) == "string" then
					showNotice(text)
				end
			end)
		end
	end)
end

-- Opens the flow: YOUR SERVER when already in a party, else PLAY. `walk` (optional) = what WALK IN LOBBY does
-- (from the main menu: close the menu into the 3D hub).
function LobbyScreens.open(walk: (() -> ())?)
	if gui == nil then
		build()
	end
	onWalk = walk
	local g = gui :: ScreenGui
	g.Enabled = true
	show(if myParty() then "server" else "play")
	GuiService.SelectedObject = nil
end

function LobbyScreens.close()
	if gui then
		(gui :: ScreenGui).Enabled = false
	end
end

function LobbyScreens.isOpen(): boolean
	return gui ~= nil and (gui :: ScreenGui).Enabled
end

return LobbyScreens
