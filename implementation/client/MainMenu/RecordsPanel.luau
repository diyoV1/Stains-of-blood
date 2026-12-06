--!strict
-- RecordsPanel (client, gap step 20, 2026-12-05): a small panel on the left of the main menu with this player's saved
-- numbers (Player attributes "Life_<field>", ProfileService) and the highest-round top 10 (ReplicatedStorage attribute
-- "Leaderboard", JSON). Updates live. Presentation only.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profile = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProfileConfig"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local C = Profile.config

local RecordsPanel = {}

local function label(parent: Instance, y: number, h: number, bold: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.06, y)
	l.Size = UDim2.fromScale(0.88, h)
	l.FontFace = Font.new(
		"rbxasset://fonts/families/GothamSSm.json",
		if bold then Enum.FontWeight.Bold else Enum.FontWeight.Medium
	)
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextColor3 = if bold then Color3.fromRGB(220, 60, 40) else MenuConfig.COLOR_ASH
	l.ZIndex = 8
	l.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = if bold then 24 else 18
	limit.Parent = l
	return l
end

function RecordsPanel.new(parent: Instance): Frame
	local player = Players.LocalPlayer
	local frame = Instance.new("Frame")
	frame.Name = "Records"
	-- D-116: player card, bottom-right
	frame.AnchorPoint = Vector2.new(1, 1)
	frame.Position = UDim2.fromScale(0.97, 0.93)
	frame.Size = UDim2.fromScale(0.25, 0.42)
	frame.BackgroundColor3 = Color3.fromRGB(10, 4, 4)
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.ZIndex = 7
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(74, 29, 22)
	edge.Parent = frame
	label(frame, 0.03, 0.06, true).Text = "YOUR RECORD"
	local mine = label(frame, 0.11, 0.22, false)
	label(frame, 0.37, 0.06, true).Text = "LONGEST NIGHTS"
	local top = label(frame, 0.45, 0.52, false)

	local function num(f: string): number
		local v = player:GetAttribute(C.ATTRIBUTE_PREFIX .. f)
		return if type(v) == "number" then v else 0
	end
	local function refresh()
		mine.Text = string.format(
			"Best round  %d\nKills  %d   Headshots  %d\nRevives  %d   Games  %d",
			num("HighestRound"),
			num("Kills"),
			num("Headshots"),
			num("Revives"),
			num("Games")
		)
		local raw = ReplicatedStorage:GetAttribute(C.LEADERBOARD_ATTRIBUTE)
		local ok, rows = pcall(function()
			return if type(raw) == "string" then HttpService:JSONDecode(raw) else nil
		end)
		if ok and type(rows) == "table" and #rows > 0 then
			local lines = {}
			for i, r in rows do
				table.insert(lines, string.format("%d. %s  —  round %s", i, tostring(r.name), tostring(r.round)))
			end
			top.Text = table.concat(lines, "\n")
		else
			top.Text = "No records yet"
		end
	end
	for _, f in C.FIELDS do
		player:GetAttributeChangedSignal(C.ATTRIBUTE_PREFIX .. f):Connect(refresh)
	end
	ReplicatedStorage:GetAttributeChangedSignal(C.LEADERBOARD_ATTRIBUTE):Connect(refresh)
	refresh()
	return frame
end

return RecordsPanel
