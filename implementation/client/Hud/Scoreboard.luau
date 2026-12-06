--!strict
-- Scoreboard (client, D-101): the end-of-game team table used by the game-over card and the victory card.
-- One row per player, sorted by kills: NAME, LVL, KILLS, HEADSHOTS, REVIVES, DOWNS, EARNED, XP (this game). The top
-- killer is marked MVP; your own row is highlighted. Reads replicated Player attributes only (Stat_<name> from
-- StatsService, Rank and GameXP from ProfileService). Presentation only; original layout.

local Players = game:GetService("Players")

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local BannerView = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("BannerView")) -- D-109

local Scoreboard = {}

export type Board = { frame: Frame, refresh: () -> () }

local COLUMNS: { { key: string, title: string, x: number, w: number } } = {
	{ key = "name", title = "PLAYER", x = 0.0, w = 0.3 },
	{ key = "Rank", title = "LVL", x = 0.3, w = 0.08 },
	{ key = "Kills", title = "KILLS", x = 0.38, w = 0.09 },
	{ key = "Headshots", title = "HEADSHOTS", x = 0.47, w = 0.12 },
	{ key = "Revives", title = "REVIVES", x = 0.59, w = 0.1 },
	{ key = "Downs", title = "DOWNS", x = 0.69, w = 0.09 },
	{ key = "Earned", title = "EARNED", x = 0.78, w = 0.11 },
	{ key = "GameXP", title = "XP", x = 0.89, w = 0.11 },
}
local MAX_ROWS = 8

local function cell(parent: Instance, text: string, x: number, w: number, color: Color3, bold: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.Position = UDim2.fromScale(x, 0)
	l.Size = UDim2.fromScale(w, 1)
	l.BackgroundTransparency = 1
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.6
	l.TextXAlignment = if x == 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	l.Text = text
	l.Parent = parent
	return l
end

local function number(player: Player, key: string): number
	local v = player:GetAttribute(if key == "Rank" or key == "GameXP" then key else "Stat_" .. key)
	return if type(v) == "number" then math.floor(v) else 0
end

function Scoreboard.create(parent: Instance, position: UDim2, size: UDim2): Board
	local frame = Instance.new("Frame")
	frame.Name = "Scoreboard"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = Color3.fromRGB(10, 6, 6)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.02, 0)
	pad.PaddingRight = UDim.new(0.02, 0)
	pad.Parent = frame
	local rowH = 1 / (MAX_ROWS + 1)
	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.fromScale(1, rowH)
	header.Parent = frame
	for _, c in COLUMNS do
		cell(header, c.title, c.x, c.w, HudConfig.COLOR_GOLD, true)
	end
	local rows: { Frame } = {}

	local function refresh()
		for _, r in rows do
			r:Destroy()
		end
		table.clear(rows)
		local list = Players:GetPlayers()
		table.sort(list, function(a, b)
			local ka, kb = number(a, "Kills"), number(b, "Kills")
			if ka ~= kb then
				return ka > kb
			end
			return a.Name < b.Name
		end)
		for i, p in list do
			if i > MAX_ROWS then
				break
			end
			local row = Instance.new("Frame")
			row.Position = UDim2.fromScale(0, rowH * i)
			row.Size = UDim2.fromScale(1, rowH)
			row.BackgroundColor3 = HudConfig.COLOR_BLOOD
			row.BackgroundTransparency = if p == Players.LocalPlayer then 0.6 else 1
			row.BorderSizePixel = 0
			row.Parent = frame
			table.insert(rows, row)
			for _, c in COLUMNS do
				if c.key == "name" then
					-- D-109: the player's banner behind their name
					local b = BannerView.make(row, BannerView.idOf(p), {
						title = (if i == 1 and number(p, "Kills") > 0 then "MVP  " else "") .. p.DisplayName,
						tag = false,
						zIndex = row.ZIndex,
					})
					b.Position = UDim2.fromScale(c.x, 0.06)
					b.Size = UDim2.fromScale(c.w - 0.01, 0.88)
					continue
				end
				local text = if c.key == "name"
					then (if i == 1 and number(p, "Kills") > 0 then "MVP  " else "") .. p.DisplayName
					else tostring(number(p, c.key))
				cell(
					row,
					text,
					c.x,
					c.w,
					if i == 1 then HudConfig.COLOR_GOLD else HudConfig.COLOR_BONE,
					c.key == "name"
				)
			end
		end
	end
	refresh()
	return { frame = frame, refresh = refresh }
end

return Scoreboard
