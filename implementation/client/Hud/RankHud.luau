--!strict
-- RankHud (client, D-098): the player's rank under the minimap ("LVL 7  GRAVE WALKER" + a thin XP bar), read from the
-- server-owned attributes Rank / RankTitle / RankXp / RankXpNeed (ProfileService), and a centre banner on a level-up
-- (ReplicatedStorage.RankUp: level, title). Hidden while the menu is open. Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RankHud = {}
local started = false

local GOLD = Color3.fromRGB(236, 190, 90)

function RankHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Rank"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local line = Instance.new("TextLabel")
	line.Name = "RankLine"
	line.Position = UDim2.fromScale(0.012, 0.268)
	line.Size = UDim2.fromScale(0.13, 0.026)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = GOLD
	line.TextStrokeTransparency = 0.4
	line.Parent = gui
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(0.012, 0.297)
	bar.Size = UDim2.fromScale(0.11, 0.006)
	bar.BackgroundColor3 = Color3.fromRGB(30, 24, 22)
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = GOLD
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.36)
	banner.Size = UDim2.fromScale(0.6, 0.06)
	banner.BackgroundTransparency = 1
	banner.Font = Enum.Font.GothamBlack
	banner.TextScaled = true
	banner.TextColor3 = GOLD
	banner.TextStrokeTransparency = 0.2
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
	banner.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local function refresh()
		local level = player:GetAttribute("Rank")
		local title = player:GetAttribute("RankTitle")
		local into = tonumber(player:GetAttribute("RankXp")) or 0
		local need = tonumber(player:GetAttribute("RankXpNeed")) or 0
		local visible = type(level) == "number" and player:GetAttribute("MenuOpen") ~= true
		line.Visible, bar.Visible = visible, visible
		if type(level) == "number" then
			line.Text = string.format("LVL %d  %s", level, string.upper(tostring(title or "")))
			fill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0, 1) else 1, 1)
		end
	end
	for _, a in { "Rank", "RankTitle", "RankXp", "RankXpNeed", "MenuOpen" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
	refresh()

	local token = 0
	local function show(text: string, color: Color3?)
		token += 1
		local my = token
		banner.Text = text
		banner.TextColor3 = color or GOLD
		banner.TextTransparency, banner.TextStrokeTransparency = 0, 0.2
		task.delay(3.5, function()
			if my == token then
				TweenService:Create(banner, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
	task.spawn(function()
		-- D-100: a new camo
		local camo = ReplicatedStorage:WaitForChild("CamoUnlocked", 30)
		if camo and camo:IsA("RemoteEvent") then
			-- D-105: mastery camos get their own colour and wording
			local MASTERY_COLOR: { [string]: Color3 } = {
				Silver = Color3.fromRGB(225, 232, 240),
				Gold = Color3.fromRGB(255, 200, 60),
				Ultra = Color3.fromRGB(170, 120, 255),
				Devil = Color3.fromRGB(255, 40, 30),
			}
			camo.OnClientEvent:Connect(function(weapon: any, name: any)
				if type(weapon) == "string" and type(name) == "string" then
					local c = MASTERY_COLOR[name]
					if c then
						show(string.format("%s MASTERY  -  %s", string.upper(name), string.upper(weapon)), c)
					else
						show(string.format("CAMO UNLOCKED  -  %s  (%s)", string.upper(name), weapon))
					end
				end
			end)
		end
	end)
	local remote = ReplicatedStorage:WaitForChild("RankUp", 30)
	if remote and remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(function(level: any, title: any)
			if type(level) ~= "number" or type(title) ~= "string" then
				return
			end
			show(string.format("RANK UP  -  LVL %d  %s", level, string.upper(title)))
		end)
	end
end

return RankHud
