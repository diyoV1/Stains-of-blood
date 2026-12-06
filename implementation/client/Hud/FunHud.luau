--!strict
-- FunHud (client): presentation for D-043 power-ups, D-046 the side quest and D-047 combos. Nothing here decides game
-- state; it only reads server-written GameState attributes and server remotes.
--   * power-up timers (bottom centre): one badge per running timed power-up, from GameState PowerupEnd_<id>
--   * banner (upper centre): power-up grabbed (PowerupRemotes.Grabbed) and quest events (QuestRemotes.QuestEvent)
--   * combo popups (right of the crosshair): EconomyRemotes.ComboFx (label, bonus)
--   * quest line (top right, under the round): GameState QuestStage / QuestCells / QuestCharge
-- Hidden while the LocalPlayer attribute MenuOpen is true.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ComboConfig = require(Shared:WaitForChild("ComboConfig"))
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local PowerupConfig = require(Shared:WaitForChild("PowerupConfig"))
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))

local player = Players.LocalPlayer
local FunHud = {}
local started = false

local BONE = Color3.fromRGB(232, 222, 205)
local OUTLINE = Color3.fromRGB(8, 3, 3)
local QUEST_BLUE = Color3.fromRGB(120, 190, 255)

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, anchor: Vector2): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.Size = size
	t.Position = pos
	t.AnchorPoint = anchor
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = BONE
	t.TextStrokeColor3 = OUTLINE
	t.TextStrokeTransparency = 0.2
	t.Text = ""
	t.Parent = parent
	return t
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

function FunHud.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "FunHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	-- Power-up timers -------------------------------------------------------------------------------------
	local timerRow = Instance.new("Frame")
	timerRow.AnchorPoint = Vector2.new(0.5, 1)
	timerRow.Position = UDim2.fromScale(0.5, 0.9)
	timerRow.Size = UDim2.fromScale(0.4, 0.06)
	timerRow.BackgroundTransparency = 1
	timerRow.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = timerRow
	local badges: { [string]: TextLabel } = {}
	for order, id in PowerupConfig.ORDER do
		local def = PowerupConfig.POWERUPS[id]
		if def.timed then
			local b = label(timerRow, id, UDim2.fromScale(1, 1), UDim2.new(), Vector2.zero)
			b.LayoutOrder = order
			b.SizeConstraint = Enum.SizeConstraint.RelativeYY
			b.Size = UDim2.fromScale(2.2, 1)
			b.BackgroundTransparency = 0.25
			b.BackgroundColor3 = Color3.fromRGB(14, 8, 8)
			b.TextColor3 = rgb(def.color)
			b.Visible = false
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.2, 0)
			corner.Parent = b
			local stroke = Instance.new("UIStroke")
			stroke.Color = rgb(def.color)
			stroke.Thickness = 2
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = b
			badges[id] = b
		end
	end

	-- Banner ----------------------------------------------------------------------------------------------
	local banner = label(root, "Banner", UDim2.fromScale(0.6, 0.07), UDim2.fromScale(0.5, 0.2), Vector2.new(0.5, 0.5))
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
	local bannerToken = 0
	local function showBanner(text: string, color: Color3)
		bannerToken += 1
		local token = bannerToken
		banner.Text = text
		banner.TextColor3 = color
		banner.TextTransparency = 0
		banner.TextStrokeTransparency = 0.2
		banner.Size = UDim2.fromScale(0.7, 0.085)
		TweenService:Create(banner, TweenInfo.new(0.25), { Size = UDim2.fromScale(0.6, 0.07) }):Play()
		task.delay(2.4, function()
			if token == bannerToken then
				TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end

	-- Combo popups ----------------------------------------------------------------------------------------
	local comboSlot = 0
	local function showCombo(text: string, bonus: number)
		comboSlot = (comboSlot % 4) + 1
		local y = 0.42 + comboSlot * 0.035
		local t = label(root, "Combo", UDim2.fromScale(0.22, 0.032), UDim2.fromScale(0.56, y), Vector2.new(0, 0.5))
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = if bonus > 0 then Color3.fromRGB(255, 196, 70) else Color3.fromRGB(235, 60, 40)
		t.Text = if bonus > 0 then string.format("%s  +%d", text, bonus) else text
		TweenService:Create(t, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(0.56, y - 0.05),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
		task.delay(1.5, function()
			t:Destroy()
		end)
	end

	-- Quest line ------------------------------------------------------------------------------------------
	local quest = label(root, "Quest", UDim2.fromScale(0.26, 0.028), UDim2.fromScale(0.985, 0.285), Vector2.new(1, 0))
	quest.TextXAlignment = Enum.TextXAlignment.Right
	quest.TextColor3 = QUEST_BLUE

	-- D-096: this map's quest names
	local function mapTheme(): QuestConfig.Theme
		local id = ReplicatedStorage:GetAttribute("CurrentMap")
		if id == nil then
			local map = workspace:FindFirstChild("Map")
			id = map and map:GetAttribute("MapId")
		end
		return QuestConfig.themeFor(id)
	end
	local function qtWeapon(): string
		local def = WeaponConfig.get(mapTheme().weapon) :: any
		return if def then def.displayName else mapTheme().weapon
	end
	local function questText(gs: Instance): string
		local qt = mapTheme()
		local stage = gs:GetAttribute(QuestConfig.STAGE_ATTRIBUTE)
		local cells = gs:GetAttribute(QuestConfig.CELLS_ATTRIBUTE)
		local total = gs:GetAttribute("QuestCellTotal")
		local charge = gs:GetAttribute(QuestConfig.CHARGE_ATTRIBUTE)
		if stage == "cells" then
			return string.format("%s: %s %d/%d", qt.quest, qt.items, tonumber(cells) or 0, tonumber(total) or 0)
		elseif stage == "charge" then
			return string.format("%s: %s %s", qt.quest, string.lower(qt.charge), qt.altar)
		elseif stage == "charging" then
			return string.format("%s: waking %d%%", qt.quest, math.floor((tonumber(charge) or 0) * 100))
		elseif stage == "done" then
			return string.format("%s: claim the %s", qt.quest, qtWeapon())
		end
		return ""
	end

	-- Remotes ---------------------------------------------------------------------------------------------
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild(PowerupConfig.REMOTES_FOLDER, 30)
		local grabbed = remotes and remotes:WaitForChild("Grabbed", 30)
		if grabbed and grabbed:IsA("RemoteEvent") then
			grabbed.OnClientEvent:Connect(function(id: any, who: any)
				local def = if type(id) == "string" then PowerupConfig.POWERUPS[id] else nil
				if def then
					local by = if type(who) == "string" and who ~= player.Name then "  (" .. who .. ")" else ""
					showBanner(string.upper(def.displayName) .. "!" .. by, rgb(def.color))
				end
			end)
		end
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild(EconomyConfig.REMOTES_FOLDER, 30)
		local combo = remotes and remotes:WaitForChild(ComboConfig.REMOTE_NAME, 30)
		if combo and combo:IsA("RemoteEvent") then
			combo.OnClientEvent:Connect(function(text: any, bonus: any)
				if type(text) == "string" and type(bonus) == "number" then
					showCombo(string.sub(text, 1, 32), bonus)
				end
			end)
		end
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("QuestRemotes", 30)
		local ev = remotes and remotes:WaitForChild("QuestEvent", 30)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(_kind: any, text: any)
				if type(text) == "string" then
					showBanner(string.sub(text, 1, 80), QUEST_BLUE)
				end
			end)
		end
	end)

	-- Per-frame: timers, quest line, visibility -----------------------------------------------------------
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		root.Visible = player:GetAttribute("MenuOpen") ~= true
		local gs = ReplicatedStorage:FindFirstChild("GameState")
		if gs == nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		for id, b in badges do
			local e = gs:GetAttribute(PowerupConfig.END_ATTRIBUTE_PREFIX .. id)
			local left = if type(e) == "number" then e - now else 0
			b.Visible = left > 0
			if left > 0 then
				local def = PowerupConfig.POWERUPS[id]
				b.Text = string.format("%s %d", def.short, math.ceil(left))
				-- blink in the last 5 seconds
				b.TextTransparency = if left < 5 and math.floor(left * 4) % 2 == 0 then 0.6 else 0
			end
		end
		quest.Text = questText(gs)
	end)
end

return FunHud
