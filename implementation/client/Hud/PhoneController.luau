--!strict
-- PhoneController (client, D-104): the tracker phone. KEY BINDS "Phone" (default M) toggles it; gamepad: hold Y (a tap
-- still swaps weapons, WeaponController.setPadHoldY); touch: the "Phone" button (TouchLayout). While out it slides up
-- in the lower right, the gun is lowered (WeaponController.setHolstered(true, "phone")) and its radar tracks the
-- current objective (PhoneConfig.logic.pick over every part tagged PhoneConfig.TAG that is active, plus the blood rite
-- gathering point while the rite is being prepared). Blip inside the radar, arrow on the rim when far, distance,
-- ABOVE / BELOW, a ping ring that speeds up as you get closer, a sweeping radar line. Battery drains while out and
-- recharges while away; empty = the phone drops and stays off until it reaches PhoneConfig.RESTART_AT.
-- Put away by itself in menus and when you go down. Presentation only: it reads replicated tags / attributes.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local C = require(Shared:WaitForChild("PhoneConfig"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
local NoticeToast = require(script.Parent:WaitForChild("NoticeToast"))
local WeaponController = require(script.Parent.Parent:WaitForChild("Weapon"):WaitForChild("WeaponController"))

local L = C.logic

local PhoneController = {}
local started = false

local RED = Color3.fromRGB(220, 40, 36)
local RED_DIM = Color3.fromRGB(110, 22, 20)
local TEXT = Color3.fromRGB(240, 220, 205)
local SCREEN = Color3.fromRGB(14, 6, 7)
local BODY = Color3.fromRGB(24, 24, 27)

local function frame(parent: Instance, name: string, size: UDim2, pos: UDim2, color: Color3, transp: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transp
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = ""
	l.Parent = parent
	return l
end

local function playSound(id: string)
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.5
	s.Parent = SoundService
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

-- Every objective the phone can track right now.
local function objectives(): { C.Objective }
	local list: { C.Objective } = {}
	for _, inst in CollectionService:GetTagged(C.TAG) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) and inst:GetAttribute(C.ACTIVE_ATTR) ~= false then
			local text = inst:GetAttribute(C.LABEL_ATTR)
			local prio = inst:GetAttribute(C.PRIORITY_ATTR)
			local mission = inst:GetAttribute(C.MISSION_ATTR)
			table.insert(list, {
				position = inst.Position,
				label = if type(text) == "string" then text else "Objective",
				priority = if type(prio) == "number" then prio else 5,
				mission = if type(mission) == "string" then mission else nil,
			})
		end
	end
	-- D-092 blood rite: while souls are gathered / the rite starts, the gathering point comes first
	local ritual = ReplicatedStorage:FindFirstChild("Ritual")
	if ritual then
		local stateName = ritual:GetAttribute("State")
		local point = ritual:GetAttribute("Point")
		if (stateName == "Harvest" or stateName == "Rite") and typeof(point) == "Vector3" then
			table.insert(list, { position = point, label = "The Blood Rite", priority = 0, mission = "The Blood Rite" })
		end
	end
	return list
end

function PhoneController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	------------------------------------------------------------------------------------------------ UI
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Phone"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Enabled = false

	local DOWN = UDim2.fromScale(0.83, 1.6)
	local UP = UDim2.fromScale(0.83, 0.97)
	local body = frame(gui, "Phone", UDim2.fromScale(0.22, 0.56), DOWN, BODY, 0)
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Rotation = 4
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.52
	aspect.Parent = body
	corner(body, 0.1)
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(70, 70, 76)
	rim.Thickness = 2
	rim.Parent = body

	local screen = frame(body, "Screen", UDim2.fromScale(0.88, 0.9), UDim2.fromScale(0.06, 0.04), SCREEN, 0)
	corner(screen, 0.08)
	screen.ClipsDescendants = true
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(40, 10, 12), Color3.fromRGB(8, 4, 5))
	grad.Rotation = 90
	grad.Parent = screen

	-- status bar: signal bars, title, battery
	local status = frame(screen, "Status", UDim2.fromScale(1, 0.06), UDim2.fromScale(0, 0.01), SCREEN, 1)
	local bars: { Frame } = {}
	for i = 1, 4 do
		local h = 0.3 + 0.17 * i
		local b =
			frame(status, "Bar" .. i, UDim2.fromScale(0.03, h), UDim2.fromScale(0.05 + 0.045 * i, 0.9 - h), RED, 0)
		table.insert(bars, b)
	end
	local title =
		label(status, "Title", UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.25, 0.1), Enum.Font.GothamBold, TEXT)
	title.Text = "TRACKER"
	local battOutline = frame(status, "Battery", UDim2.fromScale(0.14, 0.6), UDim2.fromScale(0.78, 0.2), SCREEN, 1)
	local battStroke = Instance.new("UIStroke")
	battStroke.Color = TEXT
	battStroke.Thickness = 1
	battStroke.Parent = battOutline
	local battFill = frame(battOutline, "Fill", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), TEXT, 0)

	-- radar
	local radar = frame(screen, "Radar", UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.1), RED_DIM, 0.75)
	local ra = Instance.new("UIAspectRatioConstraint")
	ra.AspectRatio = 1
	ra.Parent = radar
	corner(radar, 0.5)
	radar.ClipsDescendants = false
	local rs = Instance.new("UIStroke")
	rs.Color = RED
	rs.Thickness = 2
	rs.Parent = radar
	for _, k in { 0.33, 0.66 } do
		local ring = frame(radar, "Ring", UDim2.fromScale(k, k), UDim2.fromScale(0.5, 0.5), RED, 1)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		corner(ring, 0.5)
		local st = Instance.new("UIStroke")
		st.Color = RED_DIM
		st.Thickness = 1
		st.Parent = ring
	end
	local h = frame(radar, "CrossH", UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, 0.5), RED_DIM, 0.3)
	local v = frame(radar, "CrossV", UDim2.new(0, 1, 1, 0), UDim2.fromScale(0.5, 0), RED_DIM, 0.3)
	h.ZIndex, v.ZIndex = 1, 1
	-- sweep: a line from the centre, pivoting round it (a centred square holder rotates; the line is its top half)
	local sweepHolder = frame(radar, "Sweep", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), RED, 1)
	sweepHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	local sweep = frame(sweepHolder, "Line", UDim2.new(0, 2, 0.5, 0), UDim2.fromScale(0.5, 0), RED, 0.2)
	sweep.AnchorPoint = Vector2.new(0.5, 0)
	local sg = Instance.new("UIGradient")
	sg.Transparency = NumberSequence.new(0, 1)
	sg.Rotation = 90
	sg.Parent = sweep
	local me = label(radar, "Me", UDim2.fromScale(0.09, 0.09), UDim2.fromScale(0.5, 0.5), Enum.Font.GothamBlack, TEXT)
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.Text = "▲"
	me.ZIndex = 4
	local blip = frame(radar, "Blip", UDim2.fromScale(0.07, 0.07), UDim2.fromScale(0.5, 0.5), RED, 0)
	blip.AnchorPoint = Vector2.new(0.5, 0.5)
	blip.ZIndex = 5
	corner(blip, 0.5)
	local glow = Instance.new("UIStroke")
	glow.Color = Color3.fromRGB(255, 120, 100)
	glow.Thickness = 2
	glow.Parent = blip
	local arrow =
		label(radar, "Arrow", UDim2.fromScale(0.12, 0.12), UDim2.fromScale(0.5, 0.5), Enum.Font.GothamBlack, RED)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Text = "▲"
	arrow.ZIndex = 5
	local pingRing = frame(radar, "Ping", UDim2.fromScale(0.07, 0.07), UDim2.fromScale(0.5, 0.5), RED, 1)
	pingRing.AnchorPoint = Vector2.new(0.5, 0.5)
	pingRing.ZIndex = 4
	corner(pingRing, 0.5)
	local pingStroke = Instance.new("UIStroke")
	pingStroke.Color = RED
	pingStroke.Thickness = 2
	pingStroke.Parent = pingRing

	-- text under the radar
	local what =
		label(screen, "What", UDim2.fromScale(0.9, 0.07), UDim2.fromScale(0.05, 0.62), Enum.Font.GothamBlack, TEXT)
	local far = label(screen, "Far", UDim2.fromScale(0.9, 0.09), UDim2.fromScale(0.05, 0.7), Enum.Font.Oswald, RED)
	local hint = label(
		screen,
		"Hint",
		UDim2.fromScale(0.9, 0.05),
		UDim2.fromScale(0.05, 0.8),
		Enum.Font.GothamBold,
		Color3.fromRGB(255, 190, 120)
	)
	local foot = label(
		screen,
		"Foot",
		UDim2.fromScale(0.9, 0.04),
		UDim2.fromScale(0.05, 0.91),
		Enum.Font.Gotham,
		Color3.fromRGB(150, 120, 115)
	)
	-- D-107 MESSAGES page (STORY mode texts): tap the top bar (or a new text while the phone is out) to switch pages
	local msgs = Instance.new("ScrollingFrame")
	msgs.Name = "Messages"
	msgs.BackgroundTransparency = 1
	msgs.BorderSizePixel = 0
	msgs.Position = UDim2.fromScale(0.04, 0.09)
	msgs.Size = UDim2.fromScale(0.92, 0.86)
	msgs.CanvasSize = UDim2.new()
	msgs.AutomaticCanvasSize = Enum.AutomaticSize.Y
	msgs.ScrollBarThickness = 3
	msgs.ScrollBarImageColor3 = RED
	msgs.Visible = false
	msgs.ZIndex = 6
	msgs.Parent = screen
	local ml = Instance.new("UIListLayout")
	ml.Padding = UDim.new(0, 4)
	ml.SortOrder = Enum.SortOrder.LayoutOrder
	ml.Parent = msgs
	local tab = Instance.new("TextButton")
	tab.Name = "Tab"
	tab.BackgroundTransparency = 1
	tab.Text = ""
	tab.Size = UDim2.fromScale(1, 0.08)
	tab.ZIndex = 7
	tab.Parent = screen
	-- Mission pick page (owner request 2026-12-06: choose which mission to trace before the radar follows it).
	-- Rows are buttons; the first one is Modal so the first-person mouse is freed to click them. Keys 1..6, D-pad
	-- up / down + A on a gamepad, or a tap also pick.
	local pick = frame(screen, "Pick", UDim2.fromScale(0.92, 0.86), UDim2.fromScale(0.04, 0.09), SCREEN, 1)
	pick.Visible = false
	pick.ZIndex = 6
	local pickHead =
		label(pick, "Head", UDim2.fromScale(1, 0.07), UDim2.fromScale(0, 0.01), Enum.Font.GothamBlack, TEXT)
	pickHead.Text = "PICK A MISSION"
	pickHead.ZIndex = 6
	local pickFoot = label(
		pick,
		"Foot",
		UDim2.fromScale(1, 0.05),
		UDim2.fromScale(0, 0.93),
		Enum.Font.Gotham,
		Color3.fromRGB(150, 120, 115)
	)
	pickFoot.Text = "Click / tap  -  keys 1-6  -  D-pad + A"
	pickFoot.ZIndex = 6
	local rows: { TextButton } = {}
	for i = 1, C.MAX_MISSIONS do
		local b = Instance.new("TextButton")
		b.Name = "Row" .. i
		b.Size = UDim2.fromScale(1, 0.12)
		b.Position = UDim2.fromScale(0, 0.1 + (i - 1) * 0.135)
		b.BackgroundColor3 = Color3.fromRGB(50, 14, 16)
		b.BackgroundTransparency = 0.3
		b.BorderSizePixel = 0
		b.AutoButtonColor = true
		b.Font = Enum.Font.GothamBold
		b.TextScaled = true
		b.TextColor3 = TEXT
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.ZIndex = 7
		b.Visible = false
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0.2, 0)
		bc.Parent = b
		local bp = Instance.new("UIPadding")
		bp.PaddingLeft = UDim.new(0.05, 0)
		bp.PaddingTop = UDim.new(0.15, 0)
		bp.PaddingBottom = UDim.new(0.15, 0)
		bp.Parent = b
		local bs = Instance.new("UIStroke")
		bs.Name = "Sel"
		bs.Color = RED
		bs.Thickness = 2
		bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bs.Enabled = false
		bs.Parent = b
		b.Parent = pick
		rows[i] = b
	end
	-- "MISSIONS" button on the radar page: back to the pick page
	local switchBtn = Instance.new("TextButton")
	switchBtn.Name = "Switch"
	switchBtn.Size = UDim2.fromScale(0.9, 0.045)
	switchBtn.Position = UDim2.fromScale(0.05, 0.855)
	switchBtn.BackgroundColor3 = Color3.fromRGB(50, 14, 16)
	switchBtn.BackgroundTransparency = 0.3
	switchBtn.BorderSizePixel = 0
	switchBtn.Font = Enum.Font.GothamBold
	switchBtn.TextScaled = true
	switchBtn.TextColor3 = TEXT
	switchBtn.Text = "MISSIONS  (1-6)"
	switchBtn.ZIndex = 6
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0.3, 0)
	sc.Parent = switchBtn
	switchBtn.Parent = screen

	local radarParts: { GuiObject } = { radar, what, far, hint, foot, switchBtn }
	local page = "radar"
	local unread = 0
	local count = 0
	local function setPage(p: string)
		page = p
		msgs.Visible = p == "msgs"
		pick.Visible = p == "pick"
		rows[1].Modal = p == "pick" and gui.Enabled -- frees the first-person mouse to click a row
		for _, g in radarParts do
			g.Visible = p == "radar"
		end
		if p == "msgs" then
			unread = 0
			msgs.CanvasPosition = Vector2.new(0, math.huge)
		end
		title.Text = if p == "msgs"
			then "MESSAGES"
			elseif p == "pick" then "MISSIONS"
			elseif unread > 0 then string.format("TRACKER ✉%d", unread)
			else "TRACKER"
	end
	tab.Activated:Connect(function()
		setPage(if page == "msgs" then "radar" else "msgs")
	end)

	local chosen: string? = nil -- the mission the radar follows; nil = the most urgent one
	local listed: { string } = {} -- missions on the pick page, in row order
	local highlight = 1
	local function refreshRows()
		for i, b in rows do
			local m = listed[i]
			b.Visible = m ~= nil
			if m then
				b.Text = string.format("%d   %s", i, string.upper(m))
				local sel = b:FindFirstChild("Sel") :: UIStroke?
				if sel then
					sel.Enabled = i == highlight
				end
				b.BackgroundColor3 = if m == chosen then Color3.fromRGB(110, 22, 20) else Color3.fromRGB(50, 14, 16)
			end
		end
		pickHead.Text = if #listed == 0 then "NO MISSION RIGHT NOW" else "PICK A MISSION"
	end
	local function openPick()
		listed = L.missions(objectives())
		while #listed > C.MAX_MISSIONS do
			table.remove(listed)
		end
		highlight = 1
		for i, m in listed do
			if m == chosen then
				highlight = i
			end
		end
		refreshRows()
		setPage("pick")
	end
	local function choose(i: number)
		local m = listed[i]
		if m == nil then
			return
		end
		chosen = m
		NoticeToast.show("TRACKING: " .. string.upper(m), Color3.fromRGB(255, 190, 120))
		setPage("radar")
	end
	for i, b in rows do
		b.Activated:Connect(function()
			choose(i)
		end)
	end
	switchBtn.Activated:Connect(openPick)
	local backTo = 0
	local function addMessage(contact: string, text: string)
		count += 1
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 0.3
		l.BackgroundColor3 = Color3.fromRGB(50, 14, 16)
		l.BorderSizePixel = 0
		l.Size = UDim2.new(1, -6, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Font = Enum.Font.Gotham
		l.TextSize = 13
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = TEXT
		l.RichText = true
		l.Text = string.format('<font color="#e6322a"><b>%s</b></font>\n%s', contact, text)
		l.LayoutOrder = count
		l.ZIndex = 6
		local lc = Instance.new("UICorner")
		lc.CornerRadius = UDim.new(0, 6)
		lc.Parent = l
		local lp = Instance.new("UIPadding")
		lp.PaddingLeft = UDim.new(0, 5)
		lp.PaddingRight = UDim.new(0, 5)
		lp.PaddingTop = UDim.new(0, 3)
		lp.PaddingBottom = UDim.new(0, 3)
		lp.Parent = l
		l.Parent = msgs
		if page ~= "msgs" then
			unread += 1
		end
		setPage(page)
	end
	-- D-125 lore: what you already found on this map (saved, Life_Lore) is in MESSAGES from the start; a new find is
	-- added and announced
	task.spawn(function()
		local LoreMod = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LoreConfig"))
		local LL = LoreMod.logic
		local function loreText(e: any): string
			return string.format("<i>%s</i>", e.text)
		end
		local shown: { [string]: boolean } = {}
		local mask = 0
		for _ = 1, 40 do
			local saved = player:GetAttribute("Life_Lore")
			if type(saved) == "number" then
				mask = saved
				break
			end
			task.wait(0.5)
		end
		local map = ReplicatedStorage:GetAttribute("CurrentMap")
		for _, e in LL.ofMap(map) do
			if LL.has(mask, e.bit) then
				shown[e.id] = true
				addMessage((LoreMod.config.KIND_GLYPH[e.kind] or "✎") .. " " .. e.title, loreText(e))
			end
		end
		unread = 0
		setPage(page)
		local folder = ReplicatedStorage:WaitForChild(LoreMod.config.REMOTES_FOLDER, 30)
		local ev = folder and folder:WaitForChild("Found", 10)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(id: any, isNew: any)
				local e = LL.get(id)
				if e == nil then
					return
				end
				if not shown[e.id] then
					shown[e.id] = true
					addMessage((LoreMod.config.KIND_GLYPH[e.kind] or "✎") .. " " .. e.title, loreText(e))
				end
				local now = player:GetAttribute("Life_Lore")
				local have, total = LL.count(if type(now) == "number" then now else 0, e.map)
				NoticeToast.show(
					string.format(
						"%s  %s  (%d/%d)%s",
						if isNew == true then "LORE FOUND:" else "LORE:",
						e.title,
						have,
						total,
						if isNew == true then string.format("  +%d XP", LoreMod.config.FIRST_XP) else ""
					),
					Color3.fromRGB(255, 214, 150)
				)
				-- read it right away: a card with the whole text (it also stays in MESSAGES)
				local card = script.Parent:FindFirstChild("LoreCard")
				if card and card:IsA("ModuleScript") then
					(require(card) :: any).show(e.kind, e.title, e.text)
				end
			end)
		end
	end)
	task.spawn(function()
		local story = ReplicatedStorage:WaitForChild("Story", 30)
		local ev = story and story:WaitForChild("Event", 10)
		if ev and ev:IsA("RemoteEvent") then
			ev.OnClientEvent:Connect(function(kind: any, contact: any, text: any)
				if kind == "text" and type(contact) == "string" and type(text) == "string" then
					addMessage(contact, text)
					if gui.Enabled then
						-- the phone is out: show the new text for a moment
						setPage("msgs")
						backTo = os.clock() + 5
					end
				end
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if backTo > 0 and os.clock() >= backTo then
				backTo = 0
				if page == "msgs" then
					setPage("radar")
				end
			end
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	------------------------------------------------------------------------------------------------ state
	local out = false -- the player wants it out
	local shown = false -- the phone is up on screen
	local charge = 1
	local dead = false
	local nextPing = 0
	local sweepAngle = 0
	local slide: Tween? = nil

	local function blocked(): boolean
		if player:GetAttribute("MenuOpen") == true then
			return true
		end
		local life = player:GetAttribute("LifeState")
		return life ~= nil and life ~= "Alive"
	end

	local function setShown(on: boolean)
		if on == shown then
			return
		end
		shown = on
		WeaponController.setHolstered(on, "phone")
		if slide then
			slide:Cancel()
		end
		if on then
			gui.Enabled = true
			playSound(C.SOUND_RAISE)
			-- owner 2026-12-06: pick the mission first when there is more than one to choose from
			local missions = L.missions(objectives())
			if chosen and not table.find(missions, chosen) then
				chosen = nil
			end
			if chosen == nil and #missions >= 2 then
				openPick()
			else
				if chosen == nil then
					chosen = missions[1]
				end
				if page == "pick" then
					setPage("radar")
				end
			end
		else
			rows[1].Modal = false
		end
		local t = TweenService:Create(
			body,
			TweenInfo.new(
				C.SLIDE_TIME,
				Enum.EasingStyle.Quad,
				if on then Enum.EasingDirection.Out else Enum.EasingDirection.In
			),
			{ Position = if on then UP else DOWN }
		)
		slide = t
		t:Play()
		if not on then
			t.Completed:Connect(function(state: Enum.PlaybackState)
				if state == Enum.PlaybackState.Completed and not shown then
					gui.Enabled = false
				end
			end)
		end
	end

	local function toggle()
		if blocked() then
			return
		end
		out = not out
		if out and dead then
			out = false
			NoticeToast.show(
				string.format("PHONE BATTERY EMPTY (%d%%)", math.floor(charge * 100)),
				Color3.fromRGB(255, 120, 100)
			)
		end
	end

	local function ping(x: number, y: number)
		pingRing.Position = UDim2.fromScale(0.5 + x * 0.5, 0.5 - y * 0.5)
		pingRing.Size = UDim2.fromScale(0.07, 0.07)
		pingStroke.Transparency = 0
		TweenService:Create(pingRing, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(0.3, 0.3) })
			:Play()
		TweenService:Create(pingStroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		playSound(C.SOUND_PING)
	end

	RunService.RenderStepped:Connect(function(dt: number)
		if blocked() then
			out = false
		end
		local wasDead = dead
		charge, dead = L.battery(charge, out and shown, dead, dt)
		if dead and not wasDead then
			out = false -- it died in the hand
			NoticeToast.show("PHONE BATTERY EMPTY", Color3.fromRGB(255, 120, 100))
		end
		setShown(out and not dead)
		if not gui.Enabled then
			return
		end

		-- battery + signal
		battFill.Size = UDim2.fromScale(math.max(charge, 0.02), 1)
		battFill.BackgroundColor3 = if charge < 0.25 then RED else TEXT
		sweepAngle = (sweepAngle + dt * 180) % 360
		sweepHolder.Rotation = sweepAngle

		local camera = Workspace.CurrentCamera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local all = objectives()
		if chosen and page ~= "pick" then
			local still = false
			for _, o in all do
				if L.missionOf(o) == chosen then
					still = true
					break
				end
			end
			if not still then
				NoticeToast.show(string.upper(chosen) .. ": NOTHING LEFT TO TRACK", Color3.fromRGB(255, 190, 120))
				chosen = nil
			end
		end
		switchBtn.Text = string.format("%s  -  MISSIONS (1-6)", string.upper(chosen or "Auto"))
		local target = if root then L.pick(all, root.Position, chosen) else nil
		if camera == nil or root == nil or target == nil then
			for _, b in bars do
				b.BackgroundTransparency = 0.8
			end
			blip.Visible, arrow.Visible = false, false
			what.Text = "NO SIGNAL"
			far.Text = ""
			hint.Text = ""
			foot.Text = "Nothing to track. Survive."
			return
		end
		local from = root.Position
		local tpos = target.position :: any
		local distance = L.distance(from, tpos)
		local x, y, clamped = L.blip(from, camera.CFrame.LookVector, tpos)
		local strength = 1 - math.clamp(distance / (C.RADAR_RANGE * 2), 0, 1)
		for i, b in bars do
			b.BackgroundTransparency = if strength >= (i - 0.5) / 4 then 0 else 0.8
		end
		blip.Visible = not clamped
		arrow.Visible = clamped
		blip.Position = UDim2.fromScale(0.5 + x * 0.5, 0.5 - y * 0.5)
		if clamped then
			arrow.Position = UDim2.fromScale(0.5 + x * 0.47, 0.5 - y * 0.47)
			arrow.Rotation = math.deg(L.bearing(from, camera.CFrame.LookVector, tpos))
		end
		what.Text = string.upper(target.label)
		far.Text = L.distanceText(distance)
		hint.Text = L.heightHint(tpos.Y - from.Y)
		foot.Text = string.format("Battery %d%%", math.floor(charge * 100 + 0.5))
		local now = os.clock()
		if now >= nextPing then
			nextPing = now + L.pingInterval(distance)
			ping(x, y)
		end
	end)

	------------------------------------------------------------------------------------------------ input
	KeyBind.bind(
		"SoB_Phone",
		C.KEY_ACTION,
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Pass
			end
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			toggle()
			return Enum.ContextActionResult.Sink
		end,
		false,
		{}
	)
	WeaponController.setPadHoldY(toggle, C.GAMEPAD_HOLD)

	-- Mission pick keys, live only while the phone is up (else they pass on to the gun slots / bandage / mine):
	-- radar page: any of 1-6 or D-pad up opens the pick page; pick page: 1-6 choose, D-pad up / down + A.
	local numberKeys = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
	}
	ContextActionService:BindActionAtPriority(
		"SoB_PhonePick",
		function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if not shown or page == "msgs" then
				return Enum.ContextActionResult.Pass
			end
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			local key = input.KeyCode
			local n = table.find(numberKeys, key)
			if page == "radar" then
				if n or key == Enum.KeyCode.DPadUp then
					openPick()
					return Enum.ContextActionResult.Sink
				end
				return Enum.ContextActionResult.Pass -- A = jump as usual
			end
			if n then
				choose(n)
			elseif key == Enum.KeyCode.DPadUp then
				highlight = math.max(1, highlight - 1)
				refreshRows()
			elseif key == Enum.KeyCode.DPadDown then
				highlight = math.min(math.max(#listed, 1), highlight + 1)
				refreshRows()
			elseif key == Enum.KeyCode.ButtonA then
				choose(highlight)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 5,
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
		Enum.KeyCode.DPadUp,
		Enum.KeyCode.DPadDown,
		Enum.KeyCode.ButtonA
	)
end

return PhoneController
