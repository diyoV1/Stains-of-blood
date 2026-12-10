--!strict
-- DeathmatchHud (client, D-090): only in the PvP free-for-all (ReplicatedStorage.GameMode == "Deathmatch").
--   top centre: "FIRST TO 20" · time left · leader; below it your kills / deaths
--   top right: kill feed (last DeathmatchConfig.KILLFEED_KEEP kills, fade after 6 s)
--   centre: "RESPAWNING" while dead; the winner card between matches.
-- Display only: the server (DeathmatchService) owns every number.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DeathmatchConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeathmatchConfig"))
local WeaponConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponConfig"))
local BannerView = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("BannerView")) -- D-109

local function gunName(id: string): string
	local def = WeaponConfig.get(id) :: any
	return string.upper(if def and def.displayName then def.displayName else id)
end

local DeathmatchHud = {}
local started = false

local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local BLOOD = Color3.fromRGB(200, 36, 30)
local BONE = Color3.fromRGB(236, 222, 206)

local function label(parent: Instance, pos: UDim2, size: UDim2, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Position = pos
	t.Size = size
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.35
	t.Text = ""
	t.Parent = parent
	return t
end

function DeathmatchHud.start()
	if started then
		return
	end
	started = true
	if ReplicatedStorage:GetAttribute("GameMode") ~= DeathmatchConfig.MODE then
		return
	end
	local folder = ReplicatedStorage:WaitForChild("Deathmatch", 30)
	if folder == nil then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Deathmatch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	local top = label(gui, UDim2.fromScale(0.5, 0.02), UDim2.fromScale(0.5, 0.04), BONE)
	local mine = label(gui, UDim2.fromScale(0.5, 0.065), UDim2.fromScale(0.3, 0.03), BLOOD)
	local centre = label(gui, UDim2.fromScale(0.5, 0.3), UDim2.fromScale(0.7, 0.09), BLOOD)
	local sub = label(gui, UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.6, 0.04), BONE)

	local feedFrame = Instance.new("Frame")
	feedFrame.AnchorPoint = Vector2.new(1, 0)
	feedFrame.Position = UDim2.fromScale(0.985, 0.3)
	feedFrame.Size = UDim2.fromScale(0.3, 0.2)
	feedFrame.BackgroundTransparency = 1
	feedFrame.Parent = gui
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0.02, 0)
	list.Parent = feedFrame
	gui.Parent = player:WaitForChild("PlayerGui")

	-- D-109: the "killed by" / "you killed" card shows the other player's banner (bottom centre, 3 s)
	local cardToken = 0
	local function showCard(other: string, line: string)
		local who = Players:FindFirstChild(other) :: Player?
		cardToken += 1
		local token = cardToken
		local old = gui:FindFirstChild("KillCard")
		if old then
			old:Destroy()
		end
		local holder = Instance.new("Frame")
		holder.Name = "KillCard"
		holder.AnchorPoint = Vector2.new(0.5, 1)
		holder.Position = UDim2.fromScale(0.5, 0.86)
		holder.Size = UDim2.fromScale(0.3, 0.1)
		holder.BackgroundTransparency = 1
		holder.Parent = gui
		local b = BannerView.make(holder, BannerView.idOf(who), {
			title = if who then who.DisplayName else other,
			sub = line,
			zIndex = 3,
		})
		b.Size = UDim2.fromScale(1, 1)
		task.delay(3, function()
			if token == cardToken and holder.Parent then
				holder:Destroy()
			end
		end)
	end

	local order = 0
	local remote = folder:WaitForChild("KillFeed", 10)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(function(killer: any, victim: any, weaponId: any, head: any)
			if type(victim) ~= "string" then
				return
			end
			order -= 1
			local k = if type(killer) == "string" and killer ~= "" and killer ~= victim then killer else nil
			local involved = k == player.Name or victim == player.Name
			if k and victim == player.Name then
				showCard(k, if head == true then "KILLED YOU  -  HEADSHOT" else "KILLED YOU")
			elseif k == player.Name then
				showCard(victim, if head == true then "YOU KILLED  -  HEADSHOT" else "YOU KILLED")
			end
			-- 2026-12-07 kill-feed icon box: killer  [GUN ✛]  victim (the box shows the weapon and a headshot mark)
			local nameColor = if involved then Color3.fromRGB(255, 214, 120) else BONE
			local line = Instance.new("Frame")
			line.LayoutOrder = order
			line.Size = UDim2.fromScale(1, 0.17)
			line.BackgroundColor3 = Color3.fromRGB(14, 8, 8)
			line.BackgroundTransparency = 0.4
			line.BorderSizePixel = 0
			local row = Instance.new("UIListLayout")
			row.FillDirection = Enum.FillDirection.Horizontal
			row.HorizontalAlignment = Enum.HorizontalAlignment.Right
			row.VerticalAlignment = Enum.VerticalAlignment.Center
			row.SortOrder = Enum.SortOrder.LayoutOrder
			row.Padding = UDim.new(0.015, 0)
			row.Parent = line
			local function piece(text: string, color: Color3, order_: number, box: boolean): TextLabel
				local t = Instance.new("TextLabel")
				t.LayoutOrder = order_
				t.AutomaticSize = Enum.AutomaticSize.X
				t.Size = UDim2.fromScale(0, if box then 0.8 else 0.9)
				t.BackgroundTransparency = if box then 0.1 else 1
				t.BackgroundColor3 = if head == true then Color3.fromRGB(120, 18, 14) else Color3.fromRGB(46, 36, 32)
				t.BorderSizePixel = 0
				t.FontFace = FONT
				t.TextScaled = false
				t.TextSize = if box then 13 else 16
				t.TextColor3 = color
				t.Text = text
				t.Parent = line
				if box then
					local pad = Instance.new("UIPadding")
					pad.PaddingLeft = UDim.new(0, 6)
					pad.PaddingRight = UDim.new(0, 6)
					pad.Parent = t
					local c = Instance.new("UICorner")
					c.CornerRadius = UDim.new(0, 4)
					c.Parent = t
					local st = Instance.new("UIStroke")
					st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					st.Color = if head == true then Color3.fromRGB(255, 80, 60) else Color3.fromRGB(110, 90, 80)
					st.Parent = t
				end
				return t
			end
			if k then
				piece(k, nameColor, 1, false)
				local gun = if type(weaponId) == "string" and weaponId ~= "" then gunName(weaponId) else "?"
				piece(gun .. (if head == true then "  ✛" else ""), BONE, 2, true)
				piece(victim .. " ", nameColor, 3, false)
			else
				piece(victim .. "  fell ", nameColor, 1, false)
			end
			line.Parent = feedFrame
			local lines = {}
			for _, c in feedFrame:GetChildren() do
				if c:IsA("Frame") then
					table.insert(lines, c)
				end
			end
			table.sort(lines, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			for i = DeathmatchConfig.KILLFEED_KEEP + 1, #lines do
				lines[i]:Destroy()
			end
			task.delay(6, function()
				if line.Parent then
					line:Destroy()
				end
			end)
		end)
	end

	local function num(name: string): number
		local v = player:GetAttribute(name)
		return if type(v) == "number" then v else 0
	end

	-- D-135: team outlines; mates show through walls, enemies only their colour when in sight
	if folder:GetAttribute("Rules") == "team" then
		task.spawn(function()
			while true do
				local mine2 = player:GetAttribute(DeathmatchConfig.TEAM_ATTRIBUTE)
				for _, p in Players:GetPlayers() do
					local c = p.Character
					local t = p:GetAttribute(DeathmatchConfig.TEAM_ATTRIBUTE)
					local rgb = if type(t) == "number" then DeathmatchConfig.TEAM_COLORS[t] else nil
					if p ~= player and c and rgb then
						local old = c:FindFirstChild("SoB_Side")
						local hl: Highlight
						if old and old:IsA("Highlight") then
							hl = old
						else
							hl = Instance.new("Highlight")
							hl.Name = "SoB_Side"
							hl.FillTransparency = 1
							hl.OutlineTransparency = 0.2
							hl.Parent = c
						end
						hl.OutlineColor = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
						hl.DepthMode = if t == mine2
							then Enum.HighlightDepthMode.AlwaysOnTop
							else Enum.HighlightDepthMode.Occluded
					end
				end
				task.wait(0.5)
			end
		end)
	end

	RunService.RenderStepped:Connect(function()
		gui.Enabled = player:GetAttribute("MenuOpen") ~= true
		local stateName = folder:GetAttribute("State")
		local endsAt = folder:GetAttribute("EndsAt")
		local left = if type(endsAt) == "number" then math.max(0, endsAt - Workspace:GetServerTimeNow()) else 0
		local leader = folder:GetAttribute("Leader")
		local leadText = ""
		if type(leader) == "string" and leader ~= "" then
			local lp = Players:FindFirstChild(leader)
			local lk = if lp then lp:GetAttribute("DMKills") else nil
			leadText = string.format("   ·   LEADER %s (%s)", leader, tostring(lk or "?"))
		end
		local limit = folder:GetAttribute("KillLimit")
		local gunGame = folder:GetAttribute("Rules") == "gungame" -- D-103
		top.Text = string.format(
			if gunGame then "GUN GAME  ·  %d GUNS   ·   %d:%02d%s" else "FIRST TO %d   ·   %d:%02d%s",
			if type(limit) == "number" then limit else DeathmatchConfig.KILL_LIMIT,
			math.floor(left / 60),
			math.floor(left % 60),
			leadText
		)
		local teams = folder:GetAttribute("Rules") == "team" -- D-135
		if teams then
			local function score(i: number): number
				return (folder:GetAttribute("Team" .. i) :: number?) or 0
			end
			top.RichText = true
			local function side(i: number): string
				local c = DeathmatchConfig.TEAM_COLORS[i]
				return string.format(
					'<font color="rgb(%d,%d,%d)">%s %d</font>',
					c[1],
					c[2],
					c[3],
					DeathmatchConfig.TEAM_NAMES[i],
					score(i)
				)
			end
			top.Text =
				string.format("%s   %d:%02d   %s", side(1), math.floor(left / 60), math.floor(left % 60), side(2))
		end
		if gunGame then
			local k = num("DMKills")
			local ladder = DeathmatchConfig.GUN_GAME
			local nextGun = if k + 1 < #ladder
				then "   ·   NEXT " .. gunName(DeathmatchConfig.logic.gunFor(k + 1))
				else "   ·   LAST GUN"
			mine.Text = string.format(
				"GUN %d/%d  %s%s",
				math.min(k + 1, #ladder),
				#ladder,
				gunName(DeathmatchConfig.logic.gunFor(k)),
				nextGun
			)
		else
			mine.Text = string.format("YOU  %d KILLS  ·  %d DEATHS", num("DMKills"), num("DMDeaths"))
		end
		if stateName == "Results" then
			local w = folder:GetAttribute("Winner")
			local wonTeam = folder:GetAttribute("WinnerTeam")
			if teams then
				local name = if type(wonTeam) == "number" then DeathmatchConfig.TEAM_NAMES[wonTeam] else nil
				centre.Text = if name == nil
					then "A DRAW"
					elseif num(DeathmatchConfig.TEAM_ATTRIBUTE) == wonTeam then "YOUR SIDE WINS"
					else name .. " WINS"
			elseif type(w) == "string" and w ~= "" then
				centre.Text = if w == player.Name then "YOU WIN" else string.upper(w) .. " WINS"
			else
				centre.Text = "NOBODY WINS"
			end
			sub.Text = "NEXT MATCH SOON"
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil or humanoid.Health <= 0 then
			centre.Text = "YOU DIED"
			sub.Text = "RESPAWNING..."
		else
			centre.Text = ""
			sub.Text = ""
		end
	end)
end

return DeathmatchHud
