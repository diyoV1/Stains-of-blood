--!strict
-- InventoryHud (client, 2026-12-04; redesigned 2026-12-05, owner: "update the UI for the inventory, a real inventory
-- system that shows the kevlar, the heals and the ammo"):
--   * HOTBAR (bottom centre): square slots with an icon, the key, and a count:
--       [1] [2] your two guns (name; the equipped one is lit and shows mag / reserve)
--       [3] Bandage x n   [4] Medkit x n   [T] Grenades x n   [H] Knife   KEVLAR (armor bar + value)
--     Keys follow SETTINGS > KEY BINDS. Empty item slots are dimmed.
--   * A thin blue armor bar sits on top of the health bar while you wear a vest.
--   * Use keys (bandage / medkit, gamepad DPadLeft / DPadRight) ask LootService to use the item; a progress bar fills
--     under the crosshair while the server says UsingItem. "+ MEDKIT" flashes on pickup (attribute LootPicked).
--   * BACKPACK (inventory key, default B; gamepad View/Select): a grid of big tiles with every item, what it does and
--     how to get more, plus your active hexballs.
-- Presentation + intent only; counts, armor, ammo and healing are server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LootConfig = require(Shared:WaitForChild("LootConfig"))
local GumConfig = require(Shared:WaitForChild("GumConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local GrenadeConfig = require(Shared:WaitForChild("GrenadeConfig"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local InventoryHud = {}

local COLOR_SLOT = Color3.fromRGB(16, 11, 11)
local COLOR_EDGE = Color3.fromRGB(70, 30, 28)
local COLOR_LIT = HudConfig.COLOR_EMBER
local COLOR_KEVLAR = Color3.fromRGB(90, 150, 235)

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function n(player: Player, attr: string): number
	local v = player:GetAttribute(attr)
	return if type(v) == "number" then v else 0
end

-- Small icons drawn with frames (no image assets needed).
local function icon(kind: string, parent: GuiObject, color: Color3)
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.47)
	holder.Size = UDim2.fromScale(0.6, 0.45)
	holder.ZIndex = 5
	holder.Parent = parent
	local function bar(x: number, y: number, w: number, h: number, c: Color3, rot: number?, round: number?)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = c
		f.BorderSizePixel = 0
		f.Rotation = rot or 0
		f.ZIndex = 6
		f.Parent = holder
		if round then
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(round, 0)
			cr.Parent = f
		end
		return f
	end
	if kind == "gun" then
		bar(0.5, 0.38, 0.9, 0.2, color, 0, 0.2) -- barrel / body
		bar(0.3, 0.65, 0.16, 0.42, color, 12, 0.2) -- grip
		bar(0.55, 0.58, 0.12, 0.3, color, 0, 0.2) -- magazine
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
	elseif kind == "knife" then
		bar(0.4, 0.62, 0.72, 0.13, Color3.fromRGB(190, 192, 198), -35, 0.5)
		bar(0.75, 0.3, 0.3, 0.17, Color3.fromRGB(40, 36, 34), -35, 0.3)
	elseif kind == "kevlar" then
		bar(0.5, 0.5, 0.7, 0.92, color, 0, 0.25)
		bar(0.5, 0.12, 0.35, 0.22, COLOR_SLOT, 0, 0.5) -- neck cut
		bar(0.5, 0.55, 0.06, 0.6, color:Lerp(Color3.new(0, 0, 0), 0.35))
	end
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1.3
	ar.Parent = holder
	return holder
end

type Slot = {
	frame: Frame,
	stroke: UIStroke,
	key: TextLabel,
	name: TextLabel,
	count: TextLabel,
	icon: Frame,
	fill: Frame?,
}

local function makeSlot(parent: GuiObject, order: number, kind: string, color: Color3, wide: boolean?): Slot
	local f = Instance.new("Frame")
	f.Name = "Slot_" .. kind .. order
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(if wide then 0.17 else 0.115, 1)
	f.BackgroundColor3 = COLOR_SLOT
	f.BackgroundTransparency = 0.12
	f.BorderSizePixel = 0
	f.ZIndex = 4
	f.Parent = parent
	HudUi.corner(f, 6)
	local stroke = HudUi.stroke(f, COLOR_EDGE, 1.5, 0)
	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.Size = UDim2.fromScale(1, 0.05)
	accent.BackgroundColor3 = color
	accent.BorderSizePixel = 0
	accent.ZIndex = 5
	accent.Parent = f
	local ic = icon(kind, f, color)
	local key = HudUi.label({
		name = "Key",
		parent = f,
		text = "",
		size = UDim2.fromScale(0.5, 0.22),
		position = UDim2.fromScale(0.06, 0.07),
		color = HudConfig.COLOR_ASH,
		zindex = 7,
		minSize = 6,
		maxSize = 13,
		alignX = Enum.TextXAlignment.Left,
	})
	local count = HudUi.label({
		name = "Count",
		parent = f,
		text = "",
		size = UDim2.fromScale(0.5, 0.24),
		position = UDim2.fromScale(0.46, 0.06),
		color = HudConfig.COLOR_BONE,
		zindex = 7,
		minSize = 7,
		maxSize = 16,
		stroke = 1,
		alignX = Enum.TextXAlignment.Right,
	})
	local name = HudUi.label({
		name = "Name",
		parent = f,
		text = "",
		size = UDim2.fromScale(0.92, 0.2),
		position = UDim2.fromScale(0.04, 0.76),
		color = HudConfig.COLOR_BONE,
		zindex = 7,
		minSize = 6,
		maxSize = 12,
	})
	name.TextXAlignment = Enum.TextXAlignment.Center
	return { frame = f, stroke = stroke, key = key, name = name, count = count, icon = ic, fill = nil }
end

function InventoryHud.new(root: GuiObject, ctx: HudUi.Ctx)
	local player = Players.LocalPlayer
	local k = if ctx.touch then HudConfig.TOUCH_SCALE else 1
	local statusTop = 1 - HudConfig.MARGIN * 1.8 - 0.15 * k

	-------------------------------------------------------------------- armor strip on the health bar
	local armorBar = HudUi.panel({
		name = "ArmorBar",
		parent = root,
		size = UDim2.fromScale(0.24 * k, 0.011),
		position = UDim2.fromScale(HudConfig.MARGIN, statusTop - 0.002),
		anchor = Vector2.new(0, 1),
		transparency = 0.35,
		zindex = 3,
	})
	armorBar.ClipsDescendants = true
	local armorFill = HudUi.frame({
		name = "Fill",
		parent = armorBar,
		size = UDim2.fromScale(0, 1),
		color = COLOR_KEVLAR,
		zindex = 4,
	})

	-------------------------------------------------------------------- hotbar
	local bar = Instance.new("Frame")
	bar.Name = "Hotbar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 0.905)
	bar.Size = UDim2.fromScale(0.44 * k, 0.085 * k)
	bar.BackgroundTransparency = 1
	bar.ZIndex = 3
	bar.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0.012, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local gun1 = makeSlot(bar, 1, "gun", Color3.fromRGB(200, 170, 120), true)
	local gun2 = makeSlot(bar, 2, "gun", Color3.fromRGB(200, 170, 120), true)
	local bandage = makeSlot(bar, 3, "bandage", rgb(LootConfig.ITEMS.bandage.color))
	local medkit = makeSlot(bar, 4, "medkit", rgb(LootConfig.ITEMS.medkit.color))
	local grenade = makeSlot(bar, 5, "grenade", Color3.fromRGB(95, 110, 70))
	local knife = makeSlot(bar, 6, "knife", Color3.fromRGB(190, 192, 198))
	local kevlar = makeSlot(bar, 7, "kevlar", COLOR_KEVLAR)
	gun1.key.Text, gun2.key.Text = "1", "2"
	knife.name.Text = "KNIFE"
	bandage.name.Text = "BANDAGE"
	medkit.name.Text = "MEDKIT"
	grenade.name.Text = "FRAG"
	kevlar.name.Text = "KEVLAR"
	local kevFill = Instance.new("Frame")
	kevFill.Name = "ArmorFill"
	kevFill.AnchorPoint = Vector2.new(0, 1)
	kevFill.Position = UDim2.fromScale(0, 1)
	kevFill.Size = UDim2.fromScale(0, 0.06)
	kevFill.BackgroundColor3 = COLOR_KEVLAR
	kevFill.BorderSizePixel = 0
	kevFill.ZIndex = 8
	kevFill.Parent = kevlar.frame
	kevlar.fill = kevFill

	local function setDim(s: Slot, dim: boolean)
		s.frame.BackgroundTransparency = if dim then 0.45 else 0.12
		for _, d in s.icon:GetDescendants() do
			if d:IsA("Frame") then
				d.BackgroundTransparency = if dim then 0.7 else 0
			end
		end
		s.name.TextTransparency = if dim then 0.5 else 0
	end

	local function gunName(id: any): string
		if type(id) ~= "string" then
			return "EMPTY"
		end
		local def = WeaponConfig.get(id)
		return string.upper(if def then def.displayName else id)
	end

	local function refresh()
		-- guns
		local equipped = player:GetAttribute("WeaponSlot")
		for i, s in { gun1, gun2 } do
			local id = player:GetAttribute("Slot" .. i .. "Id")
			s.name.Text = gunName(id)
			local on = equipped == i and id ~= nil
			s.stroke.Color = if on then COLOR_LIT else COLOR_EDGE
			s.stroke.Thickness = if on then 2.5 else 1.5
			if on then
				s.count.Text = string.format("%d/%d", n(player, "AmmoMag"), n(player, "AmmoReserve"))
				s.count.TextColor3 = if n(player, "AmmoMag") == 0
					then HudConfig.COLOR_BLOOD_BRIGHT
					else HudConfig.COLOR_BONE
			else
				s.count.Text = ""
			end
			setDim(s, id == nil)
		end
		-- items
		for _, pair in { { bandage, "bandage" }, { medkit, "medkit" } } do
			local s, id = pair[1] :: Slot, pair[2] :: string
			local c = n(player, LootConfig.ITEM_PREFIX .. id)
			s.key.Text = KeyBind.label(id)
			s.count.Text = string.format("x%d", c)
			setDim(s, c == 0)
		end
		local g = n(player, GrenadeConfig.config.ATTRIBUTE)
		grenade.key.Text = KeyBind.label("grenade")
		grenade.count.Text = string.format("x%d", g)
		setDim(grenade, g == 0)
		knife.key.Text = KeyBind.label("melee")
		knife.count.Text = ""
		local armor = n(player, LootConfig.ARMOR_ATTRIBUTE)
		kevlar.key.Text = ""
		kevlar.count.Text = if armor > 0 then tostring(armor) else ""
		setDim(kevlar, armor <= 0)
		TweenService:Create(kevFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(armor / LootConfig.ARMOR_MAX, 0.06) })
			:Play()
		armorBar.Visible = armor > 0
		TweenService:Create(armorFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(armor / LootConfig.ARMOR_MAX, 1) })
			:Play()
	end

	-------------------------------------------------------------------- use progress (under the crosshair)
	local useBack = HudUi.panel({
		name = "UseProgress",
		parent = root,
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.12, 0.012),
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
	local useLabel = HudUi.label({
		name = "Label",
		parent = useBack,
		text = "",
		anchor = Vector2.new(0.5, 1),
		size = UDim2.fromScale(1.4, 1.8),
		position = UDim2.fromScale(0.5, -0.3),
		color = HudConfig.COLOR_BONE,
		zindex = 7,
		minSize = 8,
		maxSize = 16,
		stroke = 1,
	})
	useLabel.TextXAlignment = Enum.TextXAlignment.Center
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
		-- pulse the slot that got it
		local slot = if id == "bandage" then bandage elseif id == "medkit" then medkit else kevlar
		slot.stroke.Color = HudConfig.COLOR_GOLD
		slot.stroke.Thickness = 3
		task.delay(0.6, refresh)
	end

	-------------------------------------------------------------------- backpack (inventory key)
	local pack = HudUi.panel({
		name = "Backpack",
		parent = root,
		anchor = Vector2.new(0.5, 0.5),
		size = UDim2.fromScale(0.5, 0.56),
		position = UDim2.fromScale(0.5, 0.47),
		transparency = 0.06,
		zindex = 30,
	})
	pack.Visible = false
	HudUi.stroke(pack, HudConfig.COLOR_BLOOD, 2, 0)
	local packTitle = HudUi.label({
		name = "Title",
		parent = pack,
		text = "BACKPACK",
		size = UDim2.fromScale(0.9, 0.09),
		position = UDim2.fromScale(0.05, 0.025),
		color = HudConfig.COLOR_EMBER,
		zindex = 31,
		minSize = 12,
		maxSize = 32,
		stroke = 1,
	})
	packTitle.TextXAlignment = Enum.TextXAlignment.Center
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromScale(0.04, 0.13)
	grid.Size = UDim2.fromScale(0.92, 0.66)
	grid.ZIndex = 31
	grid.Parent = pack
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromScale(0.235, 0.475)
	gl.CellPadding = UDim2.fromScale(0.02, 0.04)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.Parent = grid
	type Tile = { slot: Slot, desc: TextLabel }
	local function tile(order: number, kind: string, color: Color3, title: string, blurb: string): Tile
		local s = makeSlot(grid, order, kind, color)
		s.frame.ZIndex = 32
		for _, d in s.frame:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex += 28
			end
		end
		s.icon.Position = UDim2.fromScale(0.5, 0.32)
		s.icon.Size = UDim2.fromScale(0.5, 0.32)
		s.name.Text = title
		s.name.Position = UDim2.fromScale(0.04, 0.5)
		s.name.Size = UDim2.fromScale(0.92, 0.13)
		local desc = HudUi.label({
			name = "Desc",
			parent = s.frame,
			text = blurb,
			size = UDim2.fromScale(0.9, 0.3),
			position = UDim2.fromScale(0.05, 0.65),
			color = HudConfig.COLOR_ASH,
			zindex = 36,
			minSize = 6,
			maxSize = 12,
		})
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Center
		desc.TextYAlignment = Enum.TextYAlignment.Top
		return { slot = s, desc = desc }
	end
	local tBand = tile(
		1,
		"bandage",
		rgb(LootConfig.ITEMS.bandage.color),
		"BANDAGE",
		LootConfig.ITEMS.bandage.blurb .. " Dropped by zombies."
	)
	local tMed =
		tile(2, "medkit", rgb(LootConfig.ITEMS.medkit.color), "MEDKIT", LootConfig.ITEMS.medkit.blurb .. " Rare drop.")
	local tKev = tile(3, "kevlar", COLOR_KEVLAR, "KEVLAR VEST", LootConfig.ITEMS.vest.blurb)
	local tGren = tile(4, "grenade", Color3.fromRGB(95, 110, 70), "FRAG", "Throw it. +2 every round.")
	local tKnife = tile(5, "knife", Color3.fromRGB(190, 192, 198), "KNIFE", "Quick slash. Kills round 1 in one cut.")
	local tGun1 = tile(6, "gun", Color3.fromRGB(200, 170, 120), "GUN 1", "")
	local tGun2 = tile(7, "gun", Color3.fromRGB(200, 170, 120), "GUN 2", "")
	local tGum = tile(8, "grenade", Color3.fromRGB(220, 60, 170), "HEXBALLS", "")
	local function refreshPack()
		tBand.slot.key.Text = KeyBind.label("bandage")
		tBand.slot.count.Text =
			string.format("x%d/%d", n(player, LootConfig.ITEM_PREFIX .. "bandage"), LootConfig.ITEMS.bandage.max)
		tMed.slot.key.Text = KeyBind.label("medkit")
		tMed.slot.count.Text =
			string.format("x%d/%d", n(player, LootConfig.ITEM_PREFIX .. "medkit"), LootConfig.ITEMS.medkit.max)
		tKev.slot.count.Text = string.format("%d/%d", n(player, LootConfig.ARMOR_ATTRIBUTE), LootConfig.ARMOR_MAX)
		tGren.slot.key.Text = KeyBind.label("grenade")
		tGren.slot.count.Text = string.format("x%d", n(player, GrenadeConfig.config.ATTRIBUTE))
		tKnife.slot.key.Text = KeyBind.label("melee")
		for i, t in { tGun1, tGun2 } do
			local id = player:GetAttribute("Slot" .. i .. "Id")
			t.slot.key.Text = tostring(i)
			t.slot.name.Text = gunName(id)
			t.desc.Text = if player:GetAttribute("WeaponSlot") == i and id
				then string.format("In hand: %d in the mag, %d spare", n(player, "AmmoMag"), n(player, "AmmoReserve"))
				else "Ammo: buy it at the wall."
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
		tGum.desc.Text = if #names > 0 then "Active: " .. table.concat(names, ", ") else "None active. Find a machine."
		tGum.slot.count.Text = if #names > 0 then tostring(#names) else ""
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
			function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
				if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
					return Enum.ContextActionResult.Pass
				end
				if remote then
					remote:FireServer(id)
				end
				return Enum.ContextActionResult.Sink
			end,
			false,
			{ (Enum.KeyCode :: any)[LootConfig.PAD_KEYS[id]] }
		)
	end
	KeyBind.bind(
		"SoB_Inventory",
		"inventory",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			pack.Visible = not pack.Visible
			if pack.Visible then
				refreshPack()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ Enum.KeyCode.ButtonSelect }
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
			GumConfig.ACTIVE_ATTRIBUTE,
			"WeaponSlot",
			"Slot1Id",
			"Slot2Id",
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
