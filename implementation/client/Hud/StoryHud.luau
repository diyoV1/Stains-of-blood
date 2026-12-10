--!strict
-- StoryHud (client, D-107): STORY mode presentation. Listens to ReplicatedStorage.Story.Event (server -> client):
--   ("text", contact, text)   a phone message bubble slides in on the right with a buzz shake (also kept in the
--                             phone's MESSAGES page, PhoneController); up to 3 bubbles, each fades after BUBBLE_TIME s
--   ("step", index, title)    "NEW OBJECTIVE" banner
--   ("bell", position)        a red flash + "THE BELL RINGS"
--   ("sigil", position)       "A SIGIL IS FED"
--   ("ending", n, name, epilogue, hook)  the epilogue screen: lines fade in one by one, CHAPTER n COMPLETE, then the
--                             last text (the hook); CONTINUE closes it (the victory vote is underneath).
-- Does nothing outside STORY mode (no Story folder events). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local NoticeToast = require(script.Parent:WaitForChild("NoticeToast"))

local StoryHud = {}
local started = false

local BUBBLE_TIME = 8
local MAX_BUBBLES = 3
local RED = Color3.fromRGB(230, 50, 40)
local TEXT = Color3.fromRGB(240, 225, 210)

local function label(parent: Instance, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = font
	l.TextScaled = true
	l.TextWrapped = true
	l.TextColor3 = color
	l.Text = ""
	l.Parent = parent
	return l
end

function StoryHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local folder = ReplicatedStorage:WaitForChild("Story", 30)
	local event = folder and folder:WaitForChild("Event", 10)
	if event == nil or not event:IsA("RemoteEvent") then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Story"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")

	------------------------------------------------------------------------------------------------ bubbles
	local stack = Instance.new("Frame")
	stack.Name = "Messages"
	stack.BackgroundTransparency = 1
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Position = UDim2.fromScale(0.985, 0.41)
	stack.Size = UDim2.fromScale(0.27, 0.3)
	stack.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = stack
	local order = 0
	local bubbles: { Frame } = {}

	local function bubble(contact: string, text: string)
		order += 1
		local b = Instance.new("Frame")
		b.Name = "Bubble"
		b.LayoutOrder = -order -- newest on top
		b.Size = UDim2.fromScale(1, 0)
		b.AutomaticSize = Enum.AutomaticSize.Y
		b.BackgroundColor3 = Color3.fromRGB(20, 10, 12)
		b.BackgroundTransparency = 0.12
		b.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 10)
		c.Parent = b
		local st = Instance.new("UIStroke")
		st.Color = RED
		st.Thickness = 1.5
		st.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.Parent = b
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = b
		local who = Instance.new("TextLabel")
		who.BackgroundTransparency = 1
		who.Size = UDim2.new(1, 0, 0, 16)
		who.Font = Enum.Font.GothamBlack
		who.TextSize = 14
		who.TextXAlignment = Enum.TextXAlignment.Left
		who.TextColor3 = RED
		who.Text = "✉ " .. contact
		who.LayoutOrder = 1
		who.Parent = b
		local body = Instance.new("TextLabel")
		body.BackgroundTransparency = 1
		body.Size = UDim2.fromScale(1, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.Font = Enum.Font.Gotham
		body.TextSize = 16
		body.TextWrapped = true
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextColor3 = TEXT
		body.Text = text
		body.LayoutOrder = 2
		body.Parent = b
		b.Parent = stack
		table.insert(bubbles, b)
		while #bubbles > MAX_BUBBLES do
			table.remove(bubbles, 1):Destroy()
		end
		-- buzz: a short shake
		task.spawn(function()
			for i = 1, 6 do
				pad.PaddingLeft = UDim.new(0, if i % 2 == 0 then 6 else 14)
				task.wait(0.03)
			end
			pad.PaddingLeft = UDim.new(0, 10)
		end)
		task.delay(BUBBLE_TIME, function()
			if b.Parent then
				local fade = TweenInfo.new(0.8)
				TweenService:Create(b, fade, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(st, fade, { Transparency = 1 }):Play()
				TweenService:Create(who, fade, { TextTransparency = 1 }):Play()
				TweenService:Create(body, fade, { TextTransparency = 1 }):Play()
				task.wait(0.9)
				local i = table.find(bubbles, b)
				if i then
					table.remove(bubbles, i)
				end
				b:Destroy()
			end
		end)
	end

	------------------------------------------------------------------------------------------------ flash
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(160, 0, 0)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui

	------------------------------------------------------------------------------------------------ ending
	local function ending(n: number, name: string, epilogue: { string }, hook: string)
		local screen = Instance.new("Frame")
		screen.Name = "Ending"
		screen.Size = UDim2.fromScale(1, 1)
		screen.BackgroundColor3 = Color3.new(0, 0, 0)
		screen.BackgroundTransparency = 1
		screen.ZIndex = 50
		screen.Active = true
		screen.Parent = gui
		TweenService:Create(screen, TweenInfo.new(2), { BackgroundTransparency = 0.05 }):Play()
		local lines: { TextLabel } = {}
		for i, line in epilogue do
			local l = label(
				screen,
				UDim2.fromScale(0.6, 0.06),
				UDim2.fromScale(0.2, 0.18 + i * 0.08),
				Enum.Font.Merriweather,
				TEXT
			)
			l.Text = line
			l.TextTransparency = 1
			l.ZIndex = 51
			table.insert(lines, l)
		end
		local title = label(screen, UDim2.fromScale(0.7, 0.1), UDim2.fromScale(0.15, 0.06), Enum.Font.Creepster, RED)
		title.Text = string.format("CHAPTER %d COMPLETE", n)
		title.TextTransparency = 1
		title.ZIndex = 51
		local sub = label(
			screen,
			UDim2.fromScale(0.5, 0.04),
			UDim2.fromScale(0.25, 0.16),
			Enum.Font.GothamBold,
			Color3.fromRGB(200, 170, 150)
		)
		sub.Text = string.upper(name)
		sub.TextTransparency = 1
		sub.ZIndex = 51
		local hookLine = label(
			screen,
			UDim2.fromScale(0.6, 0.05),
			UDim2.fromScale(0.2, 0.2 + (#epilogue + 1) * 0.08),
			Enum.Font.GothamBlack,
			RED
		)
		hookLine.Text = "✉ UNKNOWN NUMBER:  " .. hook
		hookLine.TextTransparency = 1
		hookLine.ZIndex = 51
		local close = Instance.new("TextButton")
		close.AnchorPoint = Vector2.new(0.5, 1)
		close.Position = UDim2.fromScale(0.5, 0.92)
		close.Size = UDim2.fromScale(0.18, 0.07)
		close.BackgroundColor3 = Color3.fromRGB(110, 14, 14)
		close.TextColor3 = TEXT
		close.Font = Enum.Font.GothamBlack
		close.TextScaled = true
		close.Text = "CONTINUE"
		close.Visible = false
		close.ZIndex = 52
		close.Parent = screen
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0, 8)
		cc.Parent = close
		close.Activated:Connect(function()
			screen:Destroy()
		end)
		task.spawn(function()
			task.wait(1.5)
			TweenService:Create(title, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
			TweenService:Create(sub, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
			task.wait(1.5)
			for _, l in lines do
				TweenService:Create(l, TweenInfo.new(1.5), { TextTransparency = 0 }):Play()
				task.wait(2.8)
			end
			task.wait(1)
			TweenService:Create(hookLine, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
			task.wait(1.5)
			close.Visible = true
			if game:GetService("UserInputService").GamepadEnabled then
				game:GetService("GuiService").SelectedObject = close
			end
		end)
	end

	------------------------------------------------------------------------------------------------ events
	event.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
		if kind == "text" and type(a) == "string" and type(b) == "string" then
			bubble(a, b)
		elseif kind == "step" and type(b) == "string" and type(a) == "number" and a > 1 then
			NoticeToast.show("NEW OBJECTIVE: " .. string.upper(b), Color3.fromRGB(255, 140, 110))
		elseif kind == "bell" then
			flash.BackgroundTransparency = 0.4
			TweenService:Create(flash, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
			NoticeToast.show("THE BELL RINGS", RED)
		elseif kind == "sigil" then
			NoticeToast.show("A SIGIL IS FED", RED)
		elseif kind == "ending" and type(a) == "number" and type(b) == "string" and type(c) == "table" then
			local lines = {}
			for _, l in c do
				if type(l) == "string" then
					table.insert(lines, l)
				end
			end
			ending(a, b, lines, if type(d) == "string" then d else "")
		end
	end)
end

return StoryHud
