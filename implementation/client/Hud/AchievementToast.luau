--!strict
-- AchievementToast (client, D-140): a card that drops in at the top when an achievement is earned (Player attribute
-- ProfileConfig ACHIEVEMENT_ATTRIBUTE, "<key>|<clock>"). Several at once wait their turn. Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Profile = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProfileConfig"))
local MusicController = require(script.Parent.Parent:WaitForChild("MusicController"))

local AchievementToast = {}

local HOLD = 3.6 -- seconds on screen
local started = false

local function text(parent: Instance, y: number, h: number, color: Color3, heavy: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.2, y)
	l.Size = UDim2.fromScale(0.76, h)
	l.Font = if heavy then Enum.Font.GothamBlack else Enum.Font.GothamMedium
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color
	l.Parent = parent
	return l
end

function AchievementToast.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Achievement"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60 -- over the HUD
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Size = UDim2.fromScale(0.3, 0.1)
	card.Position = UDim2.fromScale(0.5, -0.2)
	card.BackgroundColor3 = Color3.fromRGB(16, 7, 7)
	card.BackgroundTransparency = 0.08
	card.Visible = false
	card.Parent = gui
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(300, 70)
	size.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(230, 170, 60)
	edge.Thickness = 2
	edge.Parent = card
	local medal = Instance.new("TextLabel")
	medal.BackgroundTransparency = 1
	medal.Position = UDim2.fromScale(0.02, 0.1)
	medal.Size = UDim2.fromScale(0.16, 0.8)
	medal.Font = Enum.Font.GothamBlack
	medal.TextScaled = true
	medal.Text = "★"
	medal.TextColor3 = Color3.fromRGB(255, 200, 80)
	medal.Parent = card
	local kicker = text(card, 0.1, 0.18, Color3.fromRGB(230, 170, 60), true)
	kicker.Text = "ACHIEVEMENT"
	local name = text(card, 0.3, 0.32, Color3.fromRGB(250, 240, 230), true)
	local body = text(card, 0.66, 0.22, Color3.fromRGB(200, 188, 178), false)

	local queue: { Profile.Badge } = {}
	local showing = false
	local function nextOne()
		local b = table.remove(queue, 1)
		if b == nil then
			showing = false
			card.Visible = false
			return
		end
		showing = true
		name.Text = string.upper(b.name)
		body.Text = string.format("%s   +%d XP", b.text, b.xp)
		card.Visible = true
		card.Position = UDim2.fromScale(0.5, -0.2)
		TweenService:Create(
			card,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(0.5, 0.16) }
		):Play()
		MusicController.sfx("bell", 0.5, 1.4)
		task.delay(HOLD, function()
			local out = TweenService:Create(card, TweenInfo.new(0.3), { Position = UDim2.fromScale(0.5, -0.2) })
			out:Play()
			out.Completed:Once(nextOne)
		end)
	end
	player:GetAttributeChangedSignal(Profile.config.ACHIEVEMENT_ATTRIBUTE):Connect(function()
		local raw = player:GetAttribute(Profile.config.ACHIEVEMENT_ATTRIBUTE)
		local key = if type(raw) == "string" then string.split(raw, "|")[1] else nil
		for _, b in Profile.config.BADGES do
			if b.key == key then
				table.insert(queue, b)
			end
		end
		if not showing and #queue > 0 then
			nextOne()
		end
	end)
end

return AchievementToast
