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
		remote.OnClientEvent:Connect(function(killer: any, victim: any, _weaponId: any, head: any)
			if type(victim) ~= "string" then
				return
			end
			order -= 1
			local line = Instance.new("TextLabel")
			line.LayoutOrder = order
			line.Size = UDim2.fromScale(1, 0.17)
			line.BackgroundColor3 = Color3.fromRGB(14, 8, 8)
			line.BackgroundTransparency = 0.4
			line.FontFace = FONT
			line.TextScaled = true
			line.TextXAlignment = Enum.TextXAlignment.Right
			local k = if type(killer) == "string" and killer ~= "" and killer ~= victim then killer else nil
			line.Text = if k
				then string.format("%s  %s  %s ", k, if head == true then "✛ HEADSHOT" else "✕", victim)
				else string.format("%s  fell ", victim)
			local involved = k == player.Name or victim == player.Name
			if k and victim == player.Name then
				showCard(k, if head == true then "KILLED YOU  -  HEADSHOT" else "KILLED YOU")
			elseif k == player.Name then
				showCard(victim, if head == true then "YOU KILLED  -  HEADSHOT" else "YOU KILLED")
			end
			line.TextColor3 = if involved then Color3.fromRGB(255, 214, 120) else BONE
			line.Parent = feedFrame
			local lines = {}
			for _, c in feedFrame:GetChildren() do
				if c:IsA("TextLabel") then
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
			if type(w) == "string" and w ~= "" then
				centre.Text = if w == player.Name then "YOU WIN THE PIT" else string.upper(w) .. " WINS THE PIT"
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
