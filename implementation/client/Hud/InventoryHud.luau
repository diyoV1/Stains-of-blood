--!strict
-- InventoryHud (client, 2026-12-04; second redesign 2026-12-05 after the owner found the hotbar "crap and unclear").
-- Clear, separate pieces, nothing on the crowded bottom centre (stamina, adrenaline, power-up timers live there):
--   * ITEM CARDS (bottom right, right above the gun panel, so ammo and items are read together): three big square
--     cards, BANDAGE / MEDKIT / FRAG. Each card shows its key (top left, follows SETTINGS > KEY BINDS), how many you
--     carry (big number, top right; red 0 when out), an icon and the name. An empty card is dimmed.
--   * ARMOR BAR (bottom left, on top of the health bar): blue bar with "ARMOR 75" while you wear a kevlar vest.
--   * USE BAR: "Using Medkit..." progress under the crosshair while the server says UsingItem.
--   * PICKUP: "+ MEDKIT" flash, and the card that got it pulses gold.
--   * BACKPACK (inventory key, default B; gamepad View): a list, one row per thing you carry, with its icon, name, what
--     it does, how many (out of the max) and its key, including both guns' ammo and your active hexballs.
-- Presentation + intent only; counts, armor, ammo and healing are server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LootConfig = require(Shared:WaitForChild("LootConfig"))
local GumConfig = require(Shared:WaitForChild("GumConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local GrenadeConfig = require(Shared:WaitForChild("GrenadeConfig"))
local LureConfig = require(Shared:WaitForChild("LureConfig")).config -- gap step 8: Wailing Doll
local ShieldConfig = require(Shared:WaitForChild("ShieldConfig")).config -- gap step 14: Coffin Lid
local MeleeConfig = require(Shared:WaitForChild("MeleeConfig"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local InventoryHud = {}
InventoryHud.togglePack = nil :: (() -> ())? -- set by InventoryHud.new

local COLOR_CARD = Color3.fromRGB(18, 12, 12)
local COLOR_EDGE_OFF = Color3.fromRGB(60, 44, 40)
local COLOR_KEVLAR = Color3.fromRGB(90, 150, 235)
local COLOR_FRAG = Color3.fromRGB(120, 140, 80)
local COLOR_DOLL = Color3.fromRGB(196, 152, 62)
local COLOR_GUN = Color3.fromRGB(200, 170, 120)
local COLOR_KNIFE = Color3.fromRGB(190, 192, 198)
local COLOR_GUM = Color3.fromRGB(220, 60, 170)
local FONT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local FONT_BODY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function n(player: Player, attr: string): number
	local v = player:GetAttribute(attr)
	return if type(v) == "number" then v else 0
end

local function text(
	parent: Instance,
	name: string,
	value: string,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	font: Font,
	z: number,
	alignX: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Text = value
	l.TextColor3 = color
	l.FontFace = font
	l.TextScaled = true
	l.TextXAlignment = alignX or Enum.TextXAlignment.Center
	l.ZIndex = z
	l.TextStrokeTransparency = 0.5
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 40
	c.MinTextSize = 6
	c.Parent = l
	return l
end

-- Small icons drawn with frames (no image assets needed). Returns the holder (fill `size` of the parent at `pos`).
local function icon(kind: string, parent: GuiObject, color: Color3, pos: UDim2, size: UDim2, z: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = pos
	holder.Size = size
	holder.ZIndex = z
	holder.Parent = parent
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1.2
	ar.Parent = holder
	local function bar(x: number, y: number, w: number, h: number, c: Color3, rot: number?, round: number?)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = c
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.ZIndex = z + 1
		f.Parent = holder
		if round then
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(round, 0)
			cr.Parent = f
		end
	end
	if kind == "gun" then
		bar(0.5, 0.38, 0.9, 0.2, color, 0, 0.2)
		bar(0.3, 0.65, 0.16, 0.42, color, 12, 0.2)
		bar(0.55, 0.58, 0.12, 0.3, color, 0, 0.2)
	elseif kind == "bandage" then
		bar(0.5, 0.5, 0.95, 0.42, color, -20, 0.4)
		bar(0.5, 0.5, 0.22, 0.32, Color3.fromRGB(200, 40, 40), -20, 0.2)
	elseif kind == "medkit" then
		bar(0.5, 0.55, 0.78, 0.8, color, 0, 0.15)
		bar(0.5, 0.15, 0.3, 0.18, color, 0, 0.3)
		bar(0.5, 0.55, 0.12, 0.5, Color3.new(1, 1, 1))
		bar(0.5, 0.55, 0.36, 0.17, Color3.new(1, 1, 1))
	elseif kind == "grenade" then
		bar(0.5, 0.58, 0.5, 0.8, color, 0, 0.5)
		bar(0.5, 0.12, 0.22, 0.18, Color3.fromRGB(150, 150, 150), 0, 0.2)
		bar(0.68, 0.18, 0.08, 0.3, Color3.fromRGB(150, 150, 150), 35)
	elseif kind == "doll" then
		bar(0.5, 0.66, 0.42, 0.5, Color3.fromRGB(122, 92, 62), 0, 0.2)
		bar(0.5, 0.3, 0.42, 0.38, Color3.fromRGB(214, 200, 176), 0, 0.5)
		bar(0.42, 0.3, 0.07, 0.08, Color3.new(0, 0, 0), 0, 0.5)
		bar(0.58, 0.3, 0.07, 0.08, Color3.new(0, 0, 0), 0, 0.5)
		bar(0.5, 0.08, 0.14, 0.14, color, 0, 0.5)
	elseif kind == "shield" then
		bar(0.5, 0.5, 0.55, 0.85, color, 0, 0.2)
		bar(0.5, 0.35, 0.6, 0.08, Color3.fromRGB(60, 58, 56))
		bar(0.5, 0.65, 0.6, 0.08, Color3.fromRGB(60, 58, 56))
	elseif kind == "knife" then
		bar(0.4, 0.62, 0.72, 0.13, color, -35, 0.5)
		bar(0.75, 0.3, 0.3, 0.17, Color3.fromRGB(40, 36, 34), -35, 0.3)
	elseif kind == "kevlar" then
		bar(0.5, 0.5, 0.7, 0.92, color, 0, 0.25)
		bar(0.5, 0.12, 0.35, 0.22, COLOR_CARD, 0, 0.5)
		bar(0.5, 0.55, 0.06, 0.6, color:Lerp(Color3.new(0, 0, 0), 0.35))
	elseif kind == "gum" then
		bar(0.5, 0.5, 0.7, 0.85, color, 0, 0.5)
		bar(0.38, 0.35, 0.16, 0.18, Color3.new(1, 1, 1), 0, 0.5)
	end
	return holder
end

local function setIconFaded(holder: Frame, faded: boolean)
	for _, d in holder:GetDescendants() do
		if d:IsA("Frame") then
			d.BackgroundTransparency = if faded then 0.75 else 0
		end
	end
end

type Card = {
	frame: Frame,
	stroke: UIStroke,
	key: TextLabel,
	count: TextLabel,
	name: TextLabel,
	icon: Frame,
	color: Color3,
}

local function makeCard(parent: GuiObject, order: number, kind: string, color: Color3, title: string): Card
	local f = Instance.new("Frame")
	f.Name = "Card_" .. kind
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = COLOR_CARD
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	f.ZIndex = 4
	f.Parent = parent
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = f
	HudUi.corner(f, 0.12)
	local stroke = HudUi.stroke(f, color, 2, 0)
	-- key badge
	local badge = Instance.new("Frame")
	badge.Name = "KeyBadge"
	badge.Position = UDim2.fromScale(0.06, 0.06)
	badge.Size = UDim2.fromScale(0.34, 0.28)
	badge.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
	badge.BorderSizePixel = 0
	badge.ZIndex = 5
	badge.Parent = f
	HudUi.corner(badge, 0.2)
	HudUi.stroke(badge, HudConfig.COLOR_ASH, 1, 0.3)
	local key = text(
		badge,
		"Key",
		"",
		UDim2.fromScale(0.9, 0.86),
		UDim2.fromScale(0.05, 0.07),
		HudConfig.COLOR_BONE,
		FONT_BOLD,
		6
	)
	local count = text(
		f,
		"Count",
		"",
		UDim2.fromScale(0.5, 0.34),
		UDim2.fromScale(0.46, 0.03),
		HudConfig.COLOR_BONE,
		HudUi.FONT_NUMBER,
		6,
		Enum.TextXAlignment.Right
	)
	local ic = icon(kind, f, color, UDim2.fromScale(0.5, 0.55), UDim2.fromScale(0.62, 0.36), 5)
	local name = text(
		f,
		"Name",
		title,
		UDim2.fromScale(0.92, 0.17),
		UDim2.fromScale(0.04, 0.79),
		HudConfig.COLOR_BONE,
		FONT_BOLD,
		6
	)
	return { frame = f, stroke = stroke, key = key, count = count, name = name, icon = ic, color = color }
end

function InventoryHud.new(root: GuiObject, ctx: HudUi.Ctx)
	local player = Players.LocalPlayer
	local k = if ctx.touch then HudConfig.TOUCH_SCALE else 1
	local panelTop = 1 - HudConfig.MARGIN * 1.8 - 0.15 * k -- top edge of the health panel and the gun panel

	-------------------------------------------------------------------- armor bar (on the health panel)
	local armorBar = Instance.new("Frame")
	armorBar.Name = "ArmorBar"
	armorBar.AnchorPoint = Vector2.new(0, 1)
	armorBar.Position = UDim2.fromScale(HudConfig.MARGIN, panelTop - 0.006)
	armorBar.Size = UDim2.fromScale(0.24 * k, 0.022 * k)
	armorBar.BackgroundColor3 = Color3.fromRGB(12, 18, 30)
	armorBar.BackgroundTransparency = 0.2
	armorBar.BorderSizePixel = 0
	armorBar.ZIndex = 3
	armorBar.ClipsDescendants = true
	armorBar.Visible = false
	armorBar.Parent = root
	HudUi.corner(armorBar, 0.3)
	local armorFill = Instance.new("Frame")
	armorFill.Name = "Fill"
	armorFill.Size = UDim2.fromScale(0, 1)
	armorFill.BackgroundColor3 = COLOR_KEVLAR
	armorFill.BorderSizePixel = 0
	armorFill.ZIndex = 4
	armorFill.Parent = armorBar
	local armorText = text(
		armorBar,
		"Label",
		"",
		UDim2.fromScale(0.96, 0.9),
		UDim2.fromScale(0.02, 0.05),
		Color3.new(1, 1, 1),
		FONT_BOLD,
		5,
		Enum.TextXAlignment.Left
	)

	-------------------------------------------------------------------- item cards (above the gun panel)
	local row = Instance.new("Frame")
	row.Name = "ItemCards"
	row.AnchorPoint = Vector2.new(1, 1)
	row.Position = UDim2.fromScale(1 - HudConfig.MARGIN, panelTop - 0.012)
	row.Size = UDim2.fromScale(0.23 * k, 0.1 * k)
	row.BackgroundTransparency = 1
	row.ZIndex = 3
	row.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0.025, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local bandage = makeCard(row, 1, "bandage", rgb(LootConfig.ITEMS.bandage.color), "BANDAGE")
	local medkit = makeCard(row, 2, "medkit", rgb(LootConfig.ITEMS.medkit.color), "MEDKIT")
	local frag = makeCard(row, 3, "grenade", COLOR_FRAG, "FRAG")
	local doll = makeCard(row, 4, "doll", COLOR_DOLL, "DOLL") -- only while you carry dolls
	local hex = makeCard(row, 5, "gum", COLOR_GUM, "HEX") -- gap step 16: activated hexball in hand
	local lid = makeCard(row, 0, "shield", Color3.fromRGB(120, 80, 52), "LID %") -- gap step 14: shield health

	local function setCard(c: Card, keyName: string, count: number)
		c.key.Text = keyName
		c.count.Text = tostring(count)
		local empty = count <= 0
		c.count.TextColor3 = if empty then HudConfig.COLOR_BLOOD_BRIGHT else HudConfig.COLOR_BONE
		c.stroke.Color = if empty then COLOR_EDGE_OFF else c.color
		c.stroke.Thickness = 2
		c.frame.BackgroundTransparency = if empty then 0.45 else 0.15
		c.name.TextTransparency = if empty then 0.5 else 0
		setIconFaded(c.icon, empty)
	end

	local function refresh()
		setCard(bandage, KeyBind.label("bandage"), n(player, LootConfig.ITEM_PREFIX .. "bandage"))
		setCard(medkit, KeyBind.label("medkit"), n(player, LootConfig.ITEM_PREFIX .. "medkit"))
		setCard(frag, KeyBind.label("grenade"), n(player, GrenadeConfig.config.ATTRIBUTE))
		local dolls = n(player, LureConfig.ATTRIBUTE)
		setCard(doll, KeyBind.label(LureConfig.KEY_ACTION), dolls)
		doll.frame.Visible = dolls > 0
		local heldRaw = player:GetAttribute(GumConfig.HELD_ATTRIBUTE)
		local heldParts = if type(heldRaw) == "string" then string.split(heldRaw, "|") else {}
		local heldGum = if heldParts[1] then GumConfig.get(heldParts[1]) else nil
		hex.frame.Visible = heldGum ~= nil
		local lidHealth = player:GetAttribute(ShieldConfig.HEALTH_ATTRIBUTE)
		lid.frame.Visible = type(lidHealth) == "number" and lidHealth > 0
		if type(lidHealth) == "number" then
			setCard(lid, "", math.ceil(100 * lidHealth / ShieldConfig.MAX_HEALTH))
		end
		if heldGum then
			hex.name.Text = string.upper(string.split(heldGum.name, " ")[1])
			setCard(hex, KeyBind.label(GumConfig.KEY_ACTION), tonumber(heldParts[2]) or 0)
		end
		local armor = n(player, LootConfig.ARMOR_ATTRIBUTE)
		armorBar.Visible = armor > 0
		armorText.Text = string.format("ARMOR  %d", armor)
		TweenService:Create(armorFill, TweenInfo.new(0.2), {
			Size = UDim2.fromScale(math.clamp(armor / LootConfig.ARMOR_MAX, 0, 1), 1),
		}):Play()
	end

	-------------------------------------------------------------------- use progress (under the crosshair)
	local useBack = HudUi.panel({
		name = "UseProgress",
		parent = root,
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.14, 0.014),
		position = UDim2.fromScale(0.5, 0.56),
		transparency = 0.2,
		zindex = 6,
	})
	useBack.Visible = false
	local useFill = HudUi.frame({
		name = "Fill",
		parent = useBack,
		size = UDim2.fromScale(0, 1),
		color = Color3.fromRGB(120, 220, 120),
		zindex = 7,
	})
	local useLabel = text(
		useBack,
		"Label",
		"",
		UDim2.fromScale(1.4, 1.9),
		UDim2.fromScale(-0.2, -2.2),
		HudConfig.COLOR_BONE,
		FONT_BOLD,
		7
	)
	local useTween: Tween? = nil
	local function onUsing()
		local id = player:GetAttribute(LootConfig.USING_ATTRIBUTE)
		if useTween then
			useTween:Cancel()
			useTween = nil
		end
		if type(id) ~= "string" or LootConfig.ITEMS[id] == nil then
			useBack.Visible = false
			return
		end
		local def = LootConfig.ITEMS[id]
		useBack.Visible = true
		useLabel.Text = "Using " .. def.name .. "..."
		useFill.Size = UDim2.fromScale(0, 1)
		local t = TweenService:Create(useFill, TweenInfo.new(def.useTime, Enum.EasingStyle.Linear), {
			Size = UDim2.fromScale(1, 1),
		})
		useTween = t
		t:Play()
	end

	-------------------------------------------------------------------- pickup flash
	local pickLabel = HudUi.label({
		name = "LootPicked",
		parent = root,
		text = "",
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.3, 0.035),
		position = UDim2.fromScale(0.5, 0.62),
		color = HudConfig.COLOR_GOLD,
		zindex = 6,
		minSize = 10,
		maxSize = 24,
		stroke = 2,
	})
	pickLabel.TextXAlignment = Enum.TextXAlignment.Center
	pickLabel.TextTransparency = 1
	pickLabel.TextStrokeTransparency = 1
	local function onPicked()
		local raw = player:GetAttribute("LootPicked")
		if type(raw) ~= "string" then
			return
		end
		local id = string.split(raw, "|")[1]
		local def = LootConfig.ITEMS[id]
		if def == nil then
			return
		end
		pickLabel.Text = "+ " .. string.upper(def.name)
		pickLabel.TextColor3 = rgb(def.color):Lerp(Color3.new(1, 1, 1), 0.3)
		pickLabel.TextTransparency = 0
		pickLabel.TextStrokeTransparency = 0.3
		TweenService:Create(
			pickLabel,
			TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		):Play()
		local card = if id == "bandage" then bandage elseif id == "medkit" then medkit else nil
		if card then
			card.stroke.Color = HudConfig.COLOR_GOLD
			card.stroke.Thickness = 4
			task.delay(0.6, refresh)
		end
	end

	-------------------------------------------------------------------- backpack (inventory key): a clear list
	local pack = Instance.new("Frame")
	pack.Name = "Backpack"
	pack.AnchorPoint = Vector2.new(0.5, 0.5)
	pack.Position = UDim2.fromScale(0.5, 0.47)
	pack.Size = UDim2.fromScale(0.44, 0.66)
	pack.BackgroundColor3 = HudConfig.COLOR_PANEL
	pack.BackgroundTransparency = 0.05
	pack.BorderSizePixel = 0
	pack.ZIndex = 30
	pack.Visible = false
	pack.Parent = root
	HudUi.corner(pack, 0.03)
	HudUi.stroke(pack, HudConfig.COLOR_BLOOD, 2, 0)
	local title = text(
		pack,
		"Title",
		"BACKPACK",
		UDim2.fromScale(0.9, 0.075),
		UDim2.fromScale(0.05, 0.02),
		HudConfig.COLOR_EMBER,
		HudUi.FONT_DISPLAY,
		31
	)
	title.TextStrokeTransparency = 1
	local closeHint = text(
		pack,
		"Hint",
		"",
		UDim2.fromScale(0.9, 0.035),
		UDim2.fromScale(0.05, 0.945),
		HudConfig.COLOR_ASH,
		FONT_BODY,
		31
	)
	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0.04, 0.11)
	list.Size = UDim2.fromScale(0.92, 0.82)
	list.ZIndex = 31
	list.Parent = pack
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0.012, 0)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list

	type Row = { frame: Frame, name: TextLabel, desc: TextLabel, count: TextLabel, key: TextLabel, icon: Frame }
	local function makeRow(order: number, kind: string, color: Color3, title_: string, desc: string): Row
		local r = Instance.new("Frame")
		r.Name = "Row_" .. title_
		r.LayoutOrder = order
		r.Size = UDim2.fromScale(1, 0.1)
		r.BackgroundColor3 = if order % 2 == 0 then Color3.fromRGB(28, 19, 18) else Color3.fromRGB(22, 15, 14)
		r.BorderSizePixel = 0
		r.ZIndex = 32
		r.Parent = list
		HudUi.corner(r, 0.15)
		local accent = Instance.new("Frame")
		accent.Size = UDim2.fromScale(0.008, 1)
		accent.BackgroundColor3 = color
		accent.BorderSizePixel = 0
		accent.ZIndex = 33
		accent.Parent = r
		local ic = icon(kind, r, color, UDim2.fromScale(0.07, 0.5), UDim2.fromScale(0.09, 0.7), 33)
		local name = text(
			r,
			"Name",
			title_,
			UDim2.fromScale(0.5, 0.42),
			UDim2.fromScale(0.14, 0.08),
			HudConfig.COLOR_BONE,
			FONT_BOLD,
			34,
			Enum.TextXAlignment.Left
		)
		local d = text(
			r,
			"Desc",
			desc,
			UDim2.fromScale(0.56, 0.36),
			UDim2.fromScale(0.14, 0.54),
			HudConfig.COLOR_ASH,
			FONT_BODY,
			34,
			Enum.TextXAlignment.Left
		)
		d.TextStrokeTransparency = 1
		local count = text(
			r,
			"Count",
			"",
			UDim2.fromScale(0.17, 0.6),
			UDim2.fromScale(0.71, 0.2),
			HudConfig.COLOR_BONE,
			HudUi.FONT_NUMBER,
			34,
			Enum.TextXAlignment.Right
		)
		local badge = Instance.new("Frame")
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.fromScale(0.985, 0.5)
		badge.Size = UDim2.fromScale(0.08, 0.62)
		badge.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
		badge.BorderSizePixel = 0
		badge.ZIndex = 33
		badge.Parent = r
		HudUi.corner(badge, 0.2)
		HudUi.stroke(badge, HudConfig.COLOR_ASH, 1, 0.3)
		local key = text(
			badge,
			"Key",
			"",
			UDim2.fromScale(0.9, 0.8),
			UDim2.fromScale(0.05, 0.1),
			HudConfig.COLOR_BONE,
			FONT_BOLD,
			34
		)
		return { frame = r, name = name, desc = d, count = count, key = key, icon = ic }
	end

	local items = LootConfig.ITEMS
	local rBand =
		makeRow(1, "bandage", rgb(items.bandage.color), "Bandage", items.bandage.blurb .. " Zombies drop them.")
	local rMed = makeRow(2, "medkit", rgb(items.medkit.color), "Medkit", items.medkit.blurb .. " A rare drop.")
	local rKev = makeRow(3, "kevlar", COLOR_KEVLAR, "Kevlar vest", items.vest.blurb)
	local rFrag = makeRow(
		4,
		"grenade",
		COLOR_FRAG,
		"Frag grenade",
		"Hold to aim (shows where it lands), release to throw. +2 each round."
	)
	local rKnife = makeRow(
		5,
		"knife",
		COLOR_KNIFE,
		"Knife",
		string.format("Quick slash, %d damage. A cut zombie can't hit you back.", MeleeConfig.DAMAGE)
	)
	local rGun1 = makeRow(6, "gun", COLOR_GUN, "Gun 1", "")
	local rGun2 = makeRow(7, "gun", COLOR_GUN, "Gun 2", "")
	local rGun3 = makeRow(8, "gun", COLOR_GUN, "Gun 3", "")
	local rGum = makeRow(9, "gum", COLOR_GUM, "Hexballs", "")
	local rDoll = makeRow(
		10,
		"doll",
		COLOR_DOLL,
		LureConfig.DISPLAY_NAME,
		"Throw it: it wails and every zombie near it goes to it instead of you, then it blows up. From the Reliquary."
	)

	local function gunName(id: any): string
		if type(id) ~= "string" then
			return "Empty slot"
		end
		local def = WeaponConfig.get(id)
		return if def then def.displayName else id
	end

	local function refreshPack()
		local function itemRow(r: Row, keyAction: string?, have: number, max: number?)
			r.key.Text = if keyAction then KeyBind.label(keyAction) else "-"
			r.count.Text = if max then string.format("%d / %d", have, max) else tostring(have)
			r.count.TextColor3 = if have <= 0 then HudConfig.COLOR_BLOOD_BRIGHT else HudConfig.COLOR_BONE
			setIconFaded(r.icon, have <= 0)
		end
		itemRow(rBand, "bandage", n(player, LootConfig.ITEM_PREFIX .. "bandage"), items.bandage.max)
		itemRow(rMed, "medkit", n(player, LootConfig.ITEM_PREFIX .. "medkit"), items.medkit.max)
		itemRow(rKev, nil, n(player, LootConfig.ARMOR_ATTRIBUTE), LootConfig.ARMOR_MAX)
		itemRow(rFrag, "grenade", n(player, GrenadeConfig.config.ATTRIBUTE), GrenadeConfig.config.MAX_COUNT)
		local dolls = n(player, LureConfig.ATTRIBUTE)
		itemRow(rDoll, LureConfig.KEY_ACTION, dolls, LureConfig.MAX_COUNT)
		rDoll.frame.Visible = dolls > 0
		rKnife.key.Text = KeyBind.label("melee")
		rKnife.count.Text = ""
		local equipped = player:GetAttribute("WeaponSlot")
		rGun3.frame.Visible = player:GetAttribute("Slot3Id") ~= nil or n(player, "SlotLimit") >= 3 -- Spare Holster
		for i, r in { rGun1, rGun2, rGun3 } do
			local id = player:GetAttribute("Slot" .. i .. "Id")
			r.key.Text = if i <= 2 then tostring(i) else "Wheel"
			r.name.Text = gunName(id)
			setIconFaded(r.icon, id == nil)
			if id ~= nil and equipped == i then
				r.desc.Text = "In your hands. Buy ammo at its wall."
				r.count.Text = string.format("%d / %d", n(player, "AmmoMag"), n(player, "AmmoReserve"))
				r.count.TextColor3 = if n(player, "AmmoMag") == 0
					then HudConfig.COLOR_BLOOD_BRIGHT
					else HudConfig.COLOR_BONE
			else
				r.desc.Text = if id then "On your back. Press " .. i .. " to switch." else "Buy a gun from a wall."
				r.count.Text = ""
			end
		end
		local raw = player:GetAttribute(GumConfig.ACTIVE_ATTRIBUTE)
		local names: { string } = {}
		if type(raw) == "string" and raw ~= "" then
			for _, id in string.split(raw, ",") do
				local g = GumConfig.get(id)
				if g then
					table.insert(names, g.name)
				end
			end
		end
		rGum.desc.Text = if #names > 0
			then "Active: " .. table.concat(names, ", ")
			else "None active. Find a hexball machine."
		rGum.count.Text = tostring(#names)
		rGum.key.Text = "-"
		setIconFaded(rGum.icon, #names == 0)
		closeHint.Text = "Press " .. KeyBind.label("inventory") .. " to close"
	end

	-------------------------------------------------------------------- input
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(LootConfig.REMOTES_FOLDER, 60)
		local r = folder and folder:WaitForChild(LootConfig.USE_REMOTE, 10)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)
	for _, id in LootConfig.USABLE do
		KeyBind.bind(
			"SoB_Use_" .. id,
			id,
			function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
				if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
					return Enum.ContextActionResult.Pass
				end
				-- gap step 25: the D-pad uses items only while the pack is open; otherwise it goes on to the next
				-- action bound to that button (adrenaline, hexball)
				if input.UserInputType == Enum.UserInputType.Gamepad1 and not pack.Visible then
					return Enum.ContextActionResult.Pass
				end
				if remote then
					remote:FireServer(id)
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			{ (Enum.KeyCode :: any)[LootConfig.PAD_KEYS[id]] },
			Enum.ContextActionPriority.High.Value + 10
		)
	end
	local function togglePack()
		pack.Visible = not pack.Visible
		if pack.Visible then
			refreshPack()
		end
	end
	InventoryHud.togglePack = togglePack -- gap step 25: TeamHud's Select tap (Select hold = scoreboard)
	KeyBind.bind(
		"SoB_Inventory",
		"inventory",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			togglePack()
			return Enum.ContextActionResult.Sink
		end,
		false,
		{}
	)

	local function anyChanged()
		refresh()
		if pack.Visible then
			refreshPack()
		end
	end
	for _, attr in
		{
			LootConfig.ITEM_PREFIX .. "bandage",
			LootConfig.ITEM_PREFIX .. "medkit",
			LootConfig.ARMOR_ATTRIBUTE,
			GrenadeConfig.config.ATTRIBUTE,
			LureConfig.ATTRIBUTE,
			GumConfig.HELD_ATTRIBUTE,
			ShieldConfig.HEALTH_ATTRIBUTE,
			GumConfig.ACTIVE_ATTRIBUTE,
			"WeaponSlot",
			"Slot1Id",
			"Slot2Id",
			"Slot3Id",
			"SlotLimit",
			"AmmoMag",
			"AmmoReserve",
		}
	do
		player:GetAttributeChangedSignal(attr):Connect(anyChanged)
	end
	player:GetAttributeChangedSignal(LootConfig.USING_ATTRIBUTE):Connect(onUsing)
	player:GetAttributeChangedSignal("LootPicked"):Connect(onPicked)
	KeyBind.onChanged(anyChanged)
end

return InventoryHud
