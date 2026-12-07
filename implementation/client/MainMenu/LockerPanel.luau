--!strict
-- LockerPanel (client, D-118): the LOCKER menu. Tabs AURAS · BLADES · TITLES · KILL FX · EMBLEMS; a grid of items
-- (rarity frame + label, ✔ worn, 🔒 progress, sigil or R$ price); the picked item's name, rarity, text, unlock and
-- progress bar; EQUIP / BUY (Blood Sigils) / BUY R$ (Roblox pass prompt). Reads only replicated Player attributes
-- (Cos_<kind>, Cos_Owned, Cos_Facts, Sigils) and sends intents (CosmeticsRemotes); the server decides everything.
-- v1 has no 3D preview (particles do not draw inside a ViewportFrame): equip an aura and see it on you in the lobby.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))

local L = C.logic
local LockerPanel = {}

export type Panel = { open: () -> (), close: () -> (), isOpen: () -> boolean, destroy: () -> () }

local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(1.7, 0.5)
local TAB_NAMES = { aura = "AURAS", blade = "BLADES", title = "TITLES", killfx = "KILL FX", emblem = "EMBLEMS" }

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function text(
	parent: Instance,
	value: string,
	pos: UDim2,
	size: UDim2,
	color: Color3?,
	font: Enum.Font?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = value
	l.TextScaled = true
	l.TextWrapped = true
	l.Font = font or Enum.Font.GothamBold
	l.TextColor3 = color or Color3.fromRGB(235, 225, 210)
	l.ZIndex = 22
	l.Parent = parent
	return l
end

local function decode(v: any): any
	if type(v) ~= "string" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v)
	return if ok and type(t) == "table" then t else {}
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

function LockerPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local me = Players.LocalPlayer
	local panel = Instance.new("Frame")
	panel.Name = "LockerPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.92)
	panel.Position = HIDDEN
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	panel.BackgroundTransparency = 0.04
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
	panel.Active = true
	panel.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 2
	stroke.Parent = panel

	text(
		panel,
		"LOCKER",
		UDim2.fromScale(0.02, 0.02),
		UDim2.fromScale(0.25, 0.08),
		MenuConfig.COLOR_EMBER,
		Enum.Font.Creepster
	).TextXAlignment =
		Enum.TextXAlignment.Left
	local sigilLabel =
		text(panel, "", UDim2.fromScale(0.55, 0.03), UDim2.fromScale(0.3, 0.05), Color3.fromRGB(230, 60, 60))
	sigilLabel.TextXAlignment = Enum.TextXAlignment.Right

	local kind = "aura"
	local selected: string? = nil
	local tabs: { [string]: TextButton } = {}
	local tiles: { [string]: { frame: TextButton, stroke: UIStroke, state: TextLabel } } = {}

	local grid = Instance.new("ScrollingFrame")
	grid.Position = UDim2.fromScale(0.02, 0.2)
	grid.Size = UDim2.fromScale(0.56, 0.76)
	grid.BackgroundTransparency = 1
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.ScrollBarThickness = 5
	grid.ZIndex = 21
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromScale(0.235, 0.26)
	layout.CellPadding = UDim2.fromScale(0.015, 0.02)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	-- detail column
	local detail = Instance.new("Frame")
	detail.Position = UDim2.fromScale(0.61, 0.2)
	detail.Size = UDim2.fromScale(0.37, 0.62)
	detail.BackgroundColor3 = Color3.fromRGB(24, 14, 12)
	detail.ZIndex = 21
	detail.Parent = panel
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0, 10)
	dc.Parent = detail
	local swatch = Instance.new("Frame")
	swatch.Position = UDim2.fromScale(0.05, 0.04)
	swatch.Size = UDim2.fromScale(0.9, 0.3)
	swatch.BackgroundColor3 = Color3.new(1, 1, 1)
	swatch.ZIndex = 22
	swatch.Parent = detail
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 8)
	sc.Parent = swatch
	local swGrad = Instance.new("UIGradient")
	swGrad.Rotation = 90
	swGrad.Parent = swatch
	local glyph = text(
		swatch,
		"",
		UDim2.fromScale(0.3, 0.1),
		UDim2.fromScale(0.4, 0.8),
		Color3.new(1, 1, 1),
		Enum.Font.GothamBlack
	)
	local nameL = text(detail, "", UDim2.fromScale(0.05, 0.37), UDim2.fromScale(0.9, 0.1), nil, Enum.Font.GothamBlack)
	local rarityL = text(detail, "", UDim2.fromScale(0.05, 0.47), UDim2.fromScale(0.9, 0.06))
	local blurbL = text(
		detail,
		"",
		UDim2.fromScale(0.05, 0.55),
		UDim2.fromScale(0.9, 0.16),
		Color3.fromRGB(180, 170, 165),
		Enum.Font.Gotham
	)
	local unlockL = text(
		detail,
		"",
		UDim2.fromScale(0.05, 0.73),
		UDim2.fromScale(0.9, 0.07),
		Color3.fromRGB(200, 190, 180),
		Enum.Font.Gotham
	)
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(0.05, 0.83)
	bar.Size = UDim2.fromScale(0.9, 0.04)
	bar.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
	bar.ZIndex = 22
	bar.Parent = detail
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = MenuConfig.COLOR_EMBER
	fill.BorderSizePixel = 0
	fill.ZIndex = 23
	fill.Parent = bar

	local action = ButtonFx.create(panel, "EQUIP", UDim2.fromScale(0.17, 0.08), 1, deps)
	action:SetAttribute("Primary", true)
	action.AnchorPoint = Vector2.new(0, 0)
	action.Position = UDim2.fromScale(0.61, 0.85)
	action.ZIndex = 24
	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.17, 0.08), 2, deps)
	back.AnchorPoint = Vector2.new(0, 0)
	back.Position = UDim2.fromScale(0.81, 0.85)
	back.ZIndex = 24
	local actionKind = "none" -- "equip" | "buy" | "pass" | "none"

	local function owned(): { [string]: boolean }
		local set = {}
		for _, id in decode(me:GetAttribute("Cos_Owned")) do
			set[id] = true
		end
		return set
	end

	local function renderDetail()
		local item = L.get(selected)
		if item == nil then
			return
		end
		local own = owned()[item.id] == true
		local worn = me:GetAttribute(C.ATTRIBUTE_PREFIX .. item.kind) == item.id
		local cols = item.colors or { C.RARITY_COLOR[item.rarity], { 20, 14, 12 }, C.RARITY_COLOR[item.rarity] }
		swGrad.Color = ColorSequence.new(rgb(cols[1]), rgb(cols[2]))
		glyph.Text = item.glyph or (if item.kind == "title" then "" else "")
		if item.kind == "title" then
			glyph.Text = string.upper(item.name)
			glyph.Size = UDim2.fromScale(0.9, 0.5)
			glyph.Position = UDim2.fromScale(0.05, 0.25)
		else
			glyph.Size = UDim2.fromScale(0.4, 0.8)
			glyph.Position = UDim2.fromScale(0.3, 0.1)
		end
		nameL.Text = string.upper(item.name) .. (if worn then "  (WORN)" else "")
		rarityL.Text = item.rarity
		rarityL.TextColor3 = rgb(C.RARITY_COLOR[item.rarity])
		blurbL.Text = item.blurb
		local facts = decode(me:GetAttribute("Cos_Facts"))
		bar.Visible = false
		if own then
			unlockL.Text = "OWNED"
			actionKind = if worn then "none" else "equip"
			action.Text = if worn then "WORN" else "EQUIP"
		elseif item.need then
			local have, need = L.progress(item, facts)
			unlockL.Text = string.format("%s  (%s / %s)", item.hint or "", fmt(have), fmt(need))
			bar.Visible = true
			fill.Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1)
			actionKind, action.Text = "none", "LOCKED"
		elseif item.sigils then
			unlockL.Text = string.format("%s Blood Sigils", fmt(item.sigils))
			actionKind, action.Text = "buy", "BUY"
		elseif item.pass then
			local ready = (C.PASS_IDS[item.pass] or 0) > 0
			unlockL.Text = string.format("%d R$ · cosmetic only", item.robux or 0)
			actionKind, action.Text = if ready then "pass" else "none", if ready then "BUY R$" else "SOON"
		end
	end

	local function renderTiles()
		local own = owned()
		local worn = me:GetAttribute(C.ATTRIBUTE_PREFIX .. kind)
		for id, t in tiles do
			local item = L.get(id) :: any
			t.stroke.Color = if id == worn
				then MenuConfig.COLOR_EMBER
				elseif id == selected then MenuConfig.COLOR_FLASH
				else rgb(C.RARITY_COLOR[item.rarity])
			t.stroke.Thickness = if id == worn or id == selected then 3 else 1.5
			t.state.Text = if id == worn
				then "✔"
				elseif own[id] then ""
				elseif item.sigils then fmt(item.sigils) .. " ◆"
				elseif item.robux then tostring(item.robux) .. " R$"
				else "🔒"
		end
		sigilLabel.Text = "BLOOD SIGILS: " .. fmt((me:GetAttribute(C.SIGIL_ATTRIBUTE) :: number?) or 0)
		renderDetail()
	end

	local function buildTiles()
		for _, t in tiles do
			t.frame:Destroy()
		end
		tiles = {}
		for order, item in L.ofKind(kind) do
			local b = Instance.new("TextButton")
			b.LayoutOrder = order
			b.Text = ""
			b.AutoButtonColor = true
			b.BackgroundColor3 = Color3.fromRGB(26, 16, 14)
			b.ZIndex = 22
			b.Parent = grid
			local bc = Instance.new("UICorner")
			bc.CornerRadius = UDim.new(0, 8)
			bc.Parent = b
			local st = Instance.new("UIStroke")
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = b
			local band = Instance.new("Frame")
			band.Size = UDim2.fromScale(1, 0.45)
			band.BackgroundColor3 = Color3.new(1, 1, 1)
			band.ZIndex = 23
			band.Parent = b
			local g = Instance.new("UIGradient")
			local cols = item.colors or { C.RARITY_COLOR[item.rarity], { 20, 14, 12 } }
			g.Color = ColorSequence.new(rgb(cols[1]), rgb(cols[2]))
			g.Rotation = 90
			g.Parent = band
			if item.glyph then
				text(band, item.glyph, UDim2.fromScale(0.3, 0.05), UDim2.fromScale(0.4, 0.9), Color3.new(1, 1, 1)).ZIndex =
					24
			end
			text(b, item.name, UDim2.fromScale(0.05, 0.5), UDim2.fromScale(0.9, 0.22)).ZIndex = 24
			local rar = text(
				b,
				item.rarity,
				UDim2.fromScale(0.05, 0.73),
				UDim2.fromScale(0.55, 0.15),
				rgb(C.RARITY_COLOR[item.rarity]),
				Enum.Font.Gotham
			)
			rar.ZIndex = 24
			rar.TextXAlignment = Enum.TextXAlignment.Left
			local state = text(b, "", UDim2.fromScale(0.55, 0.73), UDim2.fromScale(0.4, 0.15), MenuConfig.COLOR_FLASH)
			state.ZIndex = 24
			state.TextXAlignment = Enum.TextXAlignment.Right
			b.Activated:Connect(function()
				selected = item.id
				deps.play("thud")
				renderTiles()
			end)
			tiles[item.id] = { frame = b, stroke = st, state = state }
		end
		selected = me:GetAttribute(C.ATTRIBUTE_PREFIX .. kind) :: string? or (L.ofKind(kind)[1] or {} :: any).id
		renderTiles()
	end

	for i, k in C.KINDS do
		local t = ButtonFx.create(panel, TAB_NAMES[k], UDim2.fromScale(0.13, 0.065), 10 + i, deps)
		t.AnchorPoint = Vector2.new(0, 0)
		t.Position = UDim2.fromScale(0.02 + (i - 1) * 0.14, 0.11)
		t.ZIndex = 24
		t.Activated:Connect(function()
			kind = k
			for kk, tb in tabs do
				tb.BackgroundColor3 = if kk == kind then MenuConfig.COLOR_BLOOD else Color3.fromRGB(28, 22, 22)
			end
			buildTiles()
		end)
		tabs[k] = t
	end

	local function remote(name: string): RemoteEvent?
		local f = ReplicatedStorage:FindFirstChild(C.REMOTES_FOLDER)
		local r = f and f:FindFirstChild(name)
		return if r and r:IsA("RemoteEvent") then r else nil
	end
	action.Activated:Connect(function()
		local item = L.get(selected)
		if item == nil then
			return
		end
		local r = if actionKind == "equip"
			then remote("Equip")
			elseif actionKind == "buy" then remote("Buy")
			elseif actionKind == "pass" then remote("BuyPass")
			else nil
		if r == nil then
			return
		end
		if actionKind == "equip" then
			r:FireServer(item.kind, item.id)
		else
			r:FireServer(item.id)
		end
	end)
	back.Activated:Connect(onBack)

	local conns: { RBXScriptConnection } = {}
	for _, attr in
		{
			"Cos_Owned",
			"Cos_Facts",
			C.SIGIL_ATTRIBUTE,
			"Cos_aura",
			"Cos_blade",
			"Cos_title",
			"Cos_killfx",
			"Cos_emblem",
		}
	do
		table.insert(
			conns,
			me:GetAttributeChangedSignal(attr):Connect(function()
				if panel.Visible then
					renderTiles()
				end
			end)
		)
	end

	local isOpen = false
	local api: Panel =
		{
			open = function()
				if isOpen then
					return
				end
				isOpen = true
				panel.Visible = true
				if next(tiles) == nil then
					tabs.aura.BackgroundColor3 = MenuConfig.COLOR_BLOOD
					buildTiles()
				else
					renderTiles()
				end
				TweenService:Create(
					panel,
					TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Position = SHOWN }
				):Play()
			end,
			close = function()
				if not isOpen then
					return
				end
				isOpen = false
				GuiService.SelectedObject = nil
				local t = TweenService:Create(
					panel,
					TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = HIDDEN }
				)
				t:Play()
				t.Completed:Once(function()
					if not isOpen then
						panel.Visible = false
					end
				end)
			end,
			isOpen = function()
				return isOpen
			end,
			destroy = function()
				for _, c in conns do
					c:Disconnect()
				end
				panel:Destroy()
			end,
		}
	return api
end

return LockerPanel
