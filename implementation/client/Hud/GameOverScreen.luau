--!strict
-- GameOverScreen (client, run item 5): full-screen end card when GameState.RoundState == "GameOver" (RoundService, D-022).
--   Ash-black backdrop with a blood-red burn gradient sweeping up from the bottom, title (one per map), rounds
--   survived (GameOverRound), the player's Blood at the end, and the countdown to the next game (RoundStateEnd).
--   D-050 / D-101: plus the team scoreboard for this game (Scoreboard: kills, headshots, revives, downs, earned, XP).
--   Fades out when the state changes. Presentation only; original design (no copied layouts or fonts).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local Scoreboard = require(script.Parent:WaitForChild("Scoreboard")) -- D-101

local player = Players.LocalPlayer
-- D-134: one line per map
local TITLES: { [any]: string } = {
	Hollowmere = "THE BELL TOLLS FOR YOU",
	Zone7 = "THE ZONE TAKES YOU",
	Ashfall = "THE FIRE TAKES YOU",
}
local GameOverScreen = {}
local started = false

local function text(parent: Instance, value: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos
	l.Size = size
	l.BackgroundTransparency = 1
	l.Text = value
	l.TextScaled = true
	l.Font = font
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.4
	l.Parent = parent
	return l
end

function GameOverScreen.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameOverScreen"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.Enabled = false

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(8, 5, 5)
	back.BackgroundTransparency = 1
	back.BorderSizePixel = 0
	back.Parent = gui
	local burn = Instance.new("Frame")
	burn.Name = "Burn"
	burn.AnchorPoint = Vector2.new(0, 1)
	burn.Position = UDim2.fromScale(0, 1)
	burn.Size = UDim2.fromScale(1, 0)
	burn.BackgroundColor3 = Color3.new(1, 1, 1)
	burn.BorderSizePixel = 0
	burn.Parent = back
	local grad = Instance.new("UIGradient")
	grad.Rotation = -90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, HudConfig.COLOR_BLOOD),
		ColorSequenceKeypoint.new(0.35, HudConfig.COLOR_FIRE),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 8, 6)),
	})
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = burn

	local title = text(
		back,
		"THE DEAD TAKE YOU",
		UDim2.fromScale(0.5, 0.36),
		UDim2.fromScale(0.7, 0.12),
		HudConfig.COLOR_BLOOD_BRIGHT,
		Enum.Font.GothamBlack
	)
	local titleGrad = Instance.new("UIGradient")
	titleGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, HudConfig.COLOR_BLOOD),
		ColorSequenceKeypoint.new(0.5, HudConfig.COLOR_FIRE),
		ColorSequenceKeypoint.new(1, HudConfig.COLOR_BLOOD),
	})
	titleGrad.Parent = title
	local rounds = text(
		back,
		"",
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(0.5, 0.06),
		HudConfig.COLOR_BONE,
		Enum.Font.GothamBold
	)
	local blood =
		text(back, "", UDim2.fromScale(0.5, 0.57), UDim2.fromScale(0.4, 0.04), HudConfig.COLOR_GOLD, Enum.Font.Gotham)
	-- D-101: the team scoreboard replaces the one-line stats
	local board = Scoreboard.create(back, UDim2.fromScale(0.5, 0.61), UDim2.fromScale(0.66, 0.24))
	local next =
		text(back, "", UDim2.fromScale(0.5, 0.9), UDim2.fromScale(0.4, 0.035), HudConfig.COLOR_ASH, Enum.Font.Gotham)
	-- D-117: BACK TO LOBBY (only when the experience is published: ReturnService sets LobbyReturn)
	local backBtn = Instance.new("TextButton")
	backBtn.Name = "BackToLobby"
	backBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	backBtn.Position = UDim2.fromScale(0.5, 0.95)
	backBtn.Size = UDim2.fromScale(0.2, 0.05)
	backBtn.BackgroundColor3 = Color3.fromRGB(40, 10, 8)
	backBtn.BackgroundTransparency = 0.2
	backBtn.Text = "BACK TO LOBBY"
	backBtn.TextScaled = true
	backBtn.Font = Enum.Font.GothamBlack
	backBtn.TextColor3 = HudConfig.COLOR_BONE
	backBtn.Visible = false
	backBtn.Parent = back
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = backBtn
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = HudConfig.COLOR_FIRE
	stroke.Thickness = 2
	stroke.Parent = backBtn
	backBtn.Activated:Connect(function()
		local f = ReplicatedStorage:FindFirstChild("LobbyRemotes")
		local r = f and f:FindFirstChild("BackToLobby")
		if r and r:IsA("RemoteEvent") then
			r:FireServer()
			backBtn.Text = "RETURNING..."
			backBtn.Active = false
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	local stateFolder = ReplicatedStorage:WaitForChild("GameState", 60)
	if stateFolder == nil then
		return
	end
	local folder = stateFolder :: Instance
	local showing = false
	local shownAt = 0

	local function setShown(on: boolean)
		if on == showing then
			return
		end
		showing = on
		local info = TweenInfo.new(if on then 1.2 else 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		if on then
			gui.Enabled = true
			shownAt = os.clock()
			back.BackgroundTransparency = 1
			burn.Size = UDim2.fromScale(1, 0)
			local reached = folder:GetAttribute("GameOverRound")
			local n = if type(reached) == "number" then reached else 0
			rounds.Text = string.format("YOU SURVIVED %d ROUND%s", n, if n == 1 then "" else "S")
			-- D-124: the rescue ended the game
			if folder:GetAttribute("Extracted") == true then
				local mine = player:GetAttribute("Extracted") == true
				title.Text = if mine then "EXTRACTED" else "LEFT BEHIND"
				rounds.Text = if mine
					then string.format("YOU ESCAPED AFTER %d ROUND%s", n, if n == 1 then "" else "S")
					else string.format("THE RESCUE LEFT WITHOUT YOU ON ROUND %d", n)
			else
				title.Text = TITLES[ReplicatedStorage:GetAttribute("CurrentMap")] or "THE DEAD TAKE YOU"
			end
			local pts = player:GetAttribute("Points")
			blood.Text = if type(pts) == "number" then string.format("%d BLOOD LEFT IN YOUR VEINS", pts) else ""
			board.refresh()
			backBtn.Visible = ReplicatedStorage:GetAttribute("LobbyReturn") == true
			TweenService:Create(back, info, { BackgroundTransparency = 0.15 }):Play()
			TweenService:Create(burn, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { Size = UDim2.fromScale(1, 0.55) })
				:Play()
		else
			local t = TweenService:Create(back, info, { BackgroundTransparency = 1 })
			t:Play()
			t.Completed:Once(function()
				if not showing then
					gui.Enabled = false
				end
			end)
		end
	end

	local function refresh()
		setShown(folder:GetAttribute("RoundState") == "GameOver")
	end
	folder:GetAttributeChangedSignal("RoundState"):Connect(refresh)
	refresh()

	RunService.RenderStepped:Connect(function()
		if not showing then
			return
		end
		local t = os.clock() - shownAt
		titleGrad.Offset = Vector2.new(math.sin(t * 0.8) * 0.4, 0)
		title.TextTransparency = math.clamp(1 - t / 1.0, 0, 1)
		local endsAt = folder:GetAttribute("RoundStateEnd")
		local left = if type(endsAt) == "number" and endsAt > 0
			then math.max(0, endsAt - Workspace:GetServerTimeNow())
			else 0
		next.Text = if left > 0 then string.format("A NEW NIGHT BEGINS IN %d", math.ceil(left)) else ""
	end)
end

return GameOverScreen
