--!strict
-- DailyHud (client, D-099): today's challenges, small, on the right under the quest line ("DAILY" + one line each:
-- "Kill 100 zombies  37/100", a tick and green when done), from the server-owned Player attribute "Daily" (JSON,
-- DailyService), and a toast when one is finished (ReplicatedStorage.DailyDone: text, xp). Hidden while the menu is
-- open. Presentation only.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DailyHud = {}
local started = false

local DIM = Color3.fromRGB(214, 200, 188)
local DONE = Color3.fromRGB(120, 210, 120)

local function label(parent: Instance, y: number, h: number): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(1, 0)
	l.Position = UDim2.fromScale(0.985, y)
	l.Size = UDim2.fromScale(0.26, h)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamMedium
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Right
	l.TextColor3 = DIM
	l.TextStrokeTransparency = 0.5
	l.Text = ""
	l.Parent = parent
	return l
end

function DailyHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Daily"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local header = label(gui, 0.318, 0.02)
	header.Font = Enum.Font.GothamBlack
	header.Text = "DAILY"
	header.TextColor3 = Color3.fromRGB(236, 190, 90)
	local lines =
		{ label(gui, 0.34, 0.021), label(gui, 0.363, 0.021), label(gui, 0.386, 0.021), label(gui, 0.413, 0.021) } -- the 4th = this week's
	local toast = Instance.new("TextLabel")
	toast.AnchorPoint = Vector2.new(0.5, 0.5)
	toast.Position = UDim2.fromScale(0.5, 0.68)
	toast.Size = UDim2.fromScale(0.55, 0.036)
	toast.BackgroundTransparency = 1
	toast.Font = Enum.Font.GothamBold
	toast.TextScaled = true
	toast.TextColor3 = DONE
	toast.TextStrokeTransparency = 1
	toast.TextTransparency = 1
	toast.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local function refresh()
		local raw = player:GetAttribute("Daily")
		local ok, rows = pcall(function()
			return HttpService:JSONDecode(raw :: any)
		end)
		local visible = ok and type(rows) == "table" and #rows > 0 and player:GetAttribute("MenuOpen") ~= true
		header.Visible = visible
		-- D-134: this week's challenge under today's
		local okW, week = pcall(function()
			return HttpService:JSONDecode(player:GetAttribute("Weekly") :: any)
		end)
		if visible and okW and type(week) == "table" then
			week.text = "WEEK: " .. tostring(week.text)
			rows[#lines] = week
		end
		for i, l in lines do
			local row = if visible then rows[i] else nil
			l.Visible = row ~= nil
			if type(row) == "table" then
				if row.done then
					l.Text = "✓ " .. tostring(row.text)
					l.TextColor3 = DONE
				else
					l.Text = string.format(
						"%s  %d/%d",
						tostring(row.text),
						tonumber(row.progress) or 0,
						tonumber(row.goal) or 0
					)
					l.TextColor3 = DIM
				end
			end
		end
	end
	player:GetAttributeChangedSignal("Daily"):Connect(refresh)
	player:GetAttributeChangedSignal("Weekly"):Connect(refresh)
	player:GetAttributeChangedSignal("MenuOpen"):Connect(refresh)
	refresh()

	local remote = ReplicatedStorage:WaitForChild("DailyDone", 30)
	if remote and remote:IsA("RemoteEvent") then
		local token = 0
		remote.OnClientEvent:Connect(function(text: any, xp: any)
			if type(text) ~= "string" or type(xp) ~= "number" then
				return
			end
			token += 1
			local my = token
			toast.Text = string.format("DAILY DONE: %s   +%d XP", text, xp)
			toast.TextTransparency, toast.TextStrokeTransparency = 0, 0.3
			task.delay(4, function()
				if my == token then
					TweenService:Create(toast, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 })
						:Play()
				end
			end)
		end)
	end
end

return DailyHud
