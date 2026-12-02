--!strict
-- VitalsHud (client, run item 5): stamina bar + Adrenaline Shot pips, bottom centre above the crosshair line of sight.
--   Stamina: thin ember bar that hides itself when full for STAMINA_HIDE_AFTER s, turns ash-red when nearly empty.
--   Adrenaline: one syringe pip per carried shot (cyan-green radiation accent = filled, dark = used), a cooldown fill
--   while recharging, and a glow while the boost is active. Reads AdrenalineCount / AdrenalineMax / AdrenalinePhase /
--   AdrenalineReadyAt (server-written, D-021) and MovementController.getStamina (client prediction). Presentation only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))

local player = Players.LocalPlayer
local VitalsHud = {}
local started = false

local STAMINA_HIDE_AFTER = 1.2 -- s at full stamina before the bar fades
local LOW_STAMINA = 0.25

local function frame(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	transparency: number
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

function VitalsHud.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "VitalsHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 3
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- stamina
	local stamBack =
		frame(gui, "Stamina", UDim2.fromScale(0.16, 0.007), UDim2.fromScale(0.42, 0.9), HudConfig.COLOR_PANEL, 0.35)
	corner(stamBack, 1)
	local stamFill = frame(stamBack, "Fill", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), HudConfig.COLOR_EMBER, 0)
	corner(stamFill, 1)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(HudConfig.COLOR_FIRE, HudConfig.COLOR_GOLD)
	grad.Parent = stamFill

	-- adrenaline pips
	local pipRow = Instance.new("Frame")
	pipRow.Name = "Adrenaline"
	pipRow.BackgroundTransparency = 1
	pipRow.AnchorPoint = Vector2.new(0.5, 0)
	pipRow.Position = UDim2.fromScale(0.5, 0.913)
	pipRow.Size = UDim2.fromScale(0.16, 0.026)
	pipRow.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = pipRow
	local pips: { { body: Frame, fill: Frame, stroke: UIStroke } } = {}
	local function ensurePips(n: number)
		while #pips < n do
			local body = Instance.new("Frame")
			body.Size = UDim2.fromScale(0.16, 1)
			body.BackgroundColor3 = HudConfig.COLOR_PANEL
			body.BackgroundTransparency = 0.2
			body.BorderSizePixel = 0
			body.Parent = pipRow
			corner(body, 0.3)
			local stroke = Instance.new("UIStroke")
			stroke.Color = HudConfig.COLOR_RAD_DIM
			stroke.Thickness = 1.5
			stroke.Parent = body
			local fill = frame(body, "Fill", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), HudConfig.COLOR_RAD, 0)
			corner(fill, 0.3)
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Text = "+"
			label.TextScaled = true
			label.Font = Enum.Font.GothamBlack
			label.TextColor3 = HudConfig.COLOR_PANEL
			label.ZIndex = 3
			label.Parent = body
			table.insert(pips, { body = body, fill = fill, stroke = stroke })
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local MovementController: any = nil
	task.spawn(function()
		local ok, mod = pcall(function()
			return require(script.Parent.Parent:WaitForChild("Movement"):WaitForChild("MovementController")) :: any
		end)
		if ok then
			MovementController = mod
		end
	end)

	local fullSince = 0
	RunService.RenderStepped:Connect(function()
		local hidden = player:GetAttribute("MenuOpen") == true or player:GetAttribute("LifeState") == "Dead"
		gui.Enabled = not hidden
		if hidden then
			return
		end
		local now = os.clock()
		-- stamina
		local value, max = 1, 1
		if MovementController and MovementController.getStamina then
			local ok, v, m = pcall(MovementController.getStamina)
			if ok and type(v) == "number" and type(m) == "number" and m > 0 then
				value, max = v, m
			end
		end
		local frac = math.clamp(value / max, 0, 1)
		stamFill.Size = UDim2.fromScale(frac, 1)
		stamFill.BackgroundColor3 = if frac < LOW_STAMINA then HudConfig.COLOR_BLOOD_BRIGHT else HudConfig.COLOR_EMBER
		grad.Enabled = frac >= LOW_STAMINA
		if frac >= 0.999 then
			if fullSince == 0 then
				fullSince = now
			end
		else
			fullSince = 0
		end
		local fade = if fullSince > 0 then math.clamp((now - fullSince - STAMINA_HIDE_AFTER) / 0.4, 0, 1) else 0
		stamBack.BackgroundTransparency = 0.35 + 0.65 * fade
		stamFill.BackgroundTransparency = fade

		-- adrenaline
		local count = player:GetAttribute("AdrenalineCount")
		local maxShots = player:GetAttribute("AdrenalineMax")
		if type(count) ~= "number" or type(maxShots) ~= "number" then
			pipRow.Visible = false
			return
		end
		pipRow.Visible = true
		ensurePips(maxShots)
		local readyAt = player:GetAttribute("AdrenalineReadyAt")
		local wait = if type(readyAt) == "number" then readyAt - Workspace:GetServerTimeNow() else 0
		local phase = player:GetAttribute("AdrenalinePhase")
		local pulse = 0.5 + 0.5 * math.sin(now * 8)
		for i, pip in pips do
			pip.body.Visible = i <= maxShots
			local filled = i <= count
			pip.fill.Visible = filled
			pip.fill.BackgroundColor3 = HudConfig.COLOR_RAD
			pip.fill.BackgroundTransparency = if filled and wait > 0 then 0.55 else 0
			pip.stroke.Color = if phase == "Boost"
				then HudConfig.COLOR_RAD:Lerp(Color3.new(1, 1, 1), pulse * 0.6)
				else HudConfig.COLOR_RAD_DIM
			pip.stroke.Thickness = if phase == "Boost" then 2.5 else 1.5
		end
	end)
end

return VitalsHud
