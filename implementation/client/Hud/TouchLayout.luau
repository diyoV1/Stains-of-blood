--!strict
-- TouchLayout (client, gap step 25, 2026-12-05): our own on-screen touch buttons for every action.
-- Why: Roblox shows at most 7 ContextActionService touch buttons — checked in the Studio Device Simulator (Samsung
-- Galaxy A06, 705 x 338 view): exactly 7 of our 16 appeared, so FIRE, AIM, RELOAD, JUMP, SPRINT... were missing, and
-- those 7 were 35 px with cut-off titles, scattered over the view. So on touch devices this module:
--   * hides Roblox's ContextActionGui and draws its own round buttons on a grid that scales with the screen height
--     (UNIT x height, never under MIN_PX = 44, the usual smallest tap target);
--   * runs each press through the action's own handler (KeyBind.call; ContextActionService:CallFunction is not
--     allowed in games) — Begin on touch down, End on release — so hold actions (fire, aim, grenade cooking,
--     scoreboard) work like keys;
--   * right-hand cluster (5 columns x 2 rows, between the objective line and the item cards over the gun panel):
--     combat; FIRE is bigger, nearest the corner. Left block (3 x 3, under the minimap, above the health bar): doll,
--     stim, Wrath, bag, team, hexball, light and the two peek arrows (CameraFeelController's SoB_PeekTouch buttons);
--   * hidden while a menu is open or while downed (except nothing is needed then).
-- An action that is not bound right now (e.g. no map) is simply skipped. Presentation + intent only.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local MenuSettings = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MenuSettings"))

local TouchLayout = {}
local started = false

local UNIT = 0.13 -- button size as a share of the screen height
local MIN_PX = 44
local MAX_PX = 72 -- tablets: 13 % of the height (106 px on an iPad) reached the crosshair
local GAP = 1.1 -- cell = size x GAP

type Slot = { action: string, title: string, col: number, row: number, big: boolean?, left: boolean? }

-- right cluster: col 1 = nearest the right edge, row 1 = top; left block: col 1 = nearest the left edge
local SLOTS: { Slot } = {
	-- right: between the objective line (top right) and the item cards above the gun panel there is room for two rows
	{ action = "SoB_Sprint", title = "Sprint", col = 1, row = 1 },
	{ action = "SoB_Jump", title = "Jump", col = 2, row = 1 },
	{ action = "SoB_Reload", title = "Reload", col = 3, row = 1 },
	{ action = "SoB_SlotNext", title = "Swap", col = 4, row = 1 },
	{ action = "SoB_Grenade", title = "Frag", col = 5, row = 1 },
	{ action = "SoB_Fire", title = "FIRE", col = 1, row = 2, big = true },
	{ action = "SoB_Aim", title = "Aim", col = 2, row = 2 },
	{ action = "SoB_Crouch", title = "Crouch", col = 3, row = 2 },
	{ action = "SoB_Melee", title = "Knife", col = 4, row = 2 },
	{ action = "SoB_Mine", title = "Mine", col = 5, row = 2 }, -- D-091 (shown only while bound)
	-- left block, 3 x 3 (row 3, columns 1-2 = the peek arrows)
	{ action = "SoB_Lure", title = "Doll", col = 1, row = 1, left = true },
	{ action = "SoB_Adrenaline", title = "Stim", col = 2, row = 1, left = true },
	{ action = "SoB_Wrath", title = "Wrath", col = 3, row = 1, left = true },
	{ action = "SoB_Inventory", title = "Bag", col = 1, row = 2, left = true },
	{ action = "SoB_Scoreboard", title = "Team", col = 2, row = 2, left = true },
	{ action = "SoB_Hexball", title = "Hex", col = 3, row = 2, left = true },
	{ action = "SoB_Flashlight", title = "Light", col = 3, row = 3, left = true },
	{ action = "SoB_Phone", title = "Phone", col = 4, row = 1, left = true }, -- D-104
	{ action = "SoB_Ping", title = "Ping", col = 4, row = 2, left = true }, -- 2026-12-07 ping to mark
}
local ROWS = { 0.45, 0.59 } -- right rows' centres (share of height): clear of the objective line and the item cards
local LEFT_TOP = 0.32 -- left block first row centre (share of height): under the minimap, above the health bar

local function boundActions(): { [string]: boolean }
	local out = {}
	for name in ContextActionService:GetAllBoundActionInfo() do
		out[name] = true
	end
	return out
end

local function centre(slot: { col: number, row: number, left: boolean? }, vp: Vector2, cell: number): Vector2
	if slot.left then
		return Vector2.new(cell * (slot.col - 0.3), vp.Y * LEFT_TOP + (slot.row - 1) * cell)
	end
	return Vector2.new(vp.X - cell * (slot.col - 0.35), vp.Y * ROWS[slot.row])
end

function TouchLayout.start()
	if started or not UserInputService.TouchEnabled then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Touch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 8
	gui.Parent = player:WaitForChild("PlayerGui")

	local buttons: { [string]: TextButton } = {}
	for _, slot in SLOTS do
		local b = Instance.new("TextButton")
		b.Name = slot.action
		b.Text = slot.title
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.BackgroundColor3 = if slot.big then Color3.fromRGB(110, 20, 14) else Color3.fromRGB(20, 12, 12)
		b.BackgroundTransparency = 0.35
		b.TextColor3 = Color3.fromRGB(240, 225, 215)
		b.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
		b.TextScaled = true
		b.AutoButtonColor = false
		b.Visible = false
		b.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = b
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.16, 0)
		pad.PaddingRight = UDim.new(0.16, 0)
		pad.PaddingTop = UDim.new(0.3, 0)
		pad.PaddingBottom = UDim.new(0.3, 0)
		pad.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(160, 40, 30)
		stroke.Transparency = 0.4
		stroke.Parent = b
		local down: InputObject? = nil
		b.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.Touch or down then
				return
			end
			down = input
			b.BackgroundTransparency = 0.05
			local ok, err = pcall(KeyBind.call, slot.action, Enum.UserInputState.Begin, input)
			if not ok then
				warn("[TouchLayout] " .. slot.action .. ": " .. tostring(err))
			end
		end)
		b.InputEnded:Connect(function(input: InputObject)
			if input ~= down then
				return
			end
			down = nil
			b.BackgroundTransparency = 0.35
			local ok, err = pcall(KeyBind.call, slot.action, Enum.UserInputState.End, input)
			if not ok then
				warn("[TouchLayout] " .. slot.action .. ": " .. tostring(err))
			end
		end)
		buttons[slot.action] = b
	end

	local function layout()
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		local vp = cam.ViewportSize
		-- D-132 TOUCH BUTTONS setting; never under MIN_PX
		local scale = MenuSettings.uiScale(MenuState.get().touchSize)
		local size = math.max(MIN_PX, math.clamp(vp.Y * UNIT, MIN_PX, MAX_PX) * scale)
		local cell = size * GAP
		local bound = boundActions()
		for _, slot in SLOTS do
			local b = buttons[slot.action]
			local s = if slot.big then size * 1.15 else size
			local c = centre(slot, vp, cell)
			b.Size = UDim2.fromOffset(s, s)
			b.Position = UDim2.fromOffset(c.X, c.Y)
			b.Visible = bound[slot.action] == true
		end
		-- the peek arrows (CameraFeelController) go in the left block's third row
		local peek = player.PlayerGui:FindFirstChild("SoB_PeekTouch")
		if peek then
			for side, col in { PeekLeft = 1, PeekRight = 2 } do
				local p = peek:FindFirstChild(side)
				if p and p:IsA("GuiObject") then
					local c = centre({ col = col, row = 3, left = true }, vp, cell)
					p.Size = UDim2.fromOffset(size, size)
					p.Position = UDim2.fromOffset(c.X, c.Y)
				end
			end
		end
	end

	task.spawn(function()
		while true do
			local menu = player:GetAttribute("MenuOpen") == true
			gui.Enabled = not menu
			local cas = player.PlayerGui:FindFirstChild("ContextActionGui")
			if cas and cas:IsA("ScreenGui") then
				cas.Enabled = false -- ours replace Roblox's (max 7) action buttons
			end
			pcall(layout)
			task.wait(0.5)
		end
	end)
end

return TouchLayout
