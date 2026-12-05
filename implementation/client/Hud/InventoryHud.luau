--!strict
-- InventoryHud (client, 2026-12-04): everything the player carries, shown and used.
--   * Above the health bar: a blue armor bar (Kevlar Vest) and two item slots, [3] Bandage and [4] Medkit, with counts.
--   * Keys 3 / 4 (gamepad DPadLeft / DPadRight) ask the server to use the item (LootRemotes.UseItem); while the server
--     says UsingItem, a progress ring-bar fills under the crosshair.
--   * A short "+ Medkit" line flashes when you pick something up (attribute LootPicked).
--   * B (bag) opens the inventory card: items, armor, grenades, flashlight key, active hexballs and how to get more.
-- Presentation + intent only; counts, armor and healing are server-side (LootService).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LootConfig = require(Shared:WaitForChild("LootConfig"))
local GumConfig = require(Shared:WaitForChild("GumConfig"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local InventoryHud = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

function InventoryHud.new(root: GuiObject, ctx: HudUi.Ctx)
	local player = Players.LocalPlayer
	local k = if ctx.touch then HudConfig.TOUCH_SCALE else 1
	local statusTop = 1 - HudConfig.MARGIN * 1.8 - 0.15 * k

	-------------------------------------------------------------------- armor bar + item slots
	local strip = HudUi.frame({
		name = "Inventory",
		parent = root,
		size = UDim2.fromScale(0.24 * k, 0.075 * k),
		position = UDim2.fromScale(HudConfig.MARGIN, statusTop - 0.07), -- above the ADRENALINE line
		anchor = Vector2.new(0, 1),
		transparency = 1,
		zindex = 2,
	})
	local armorBar = HudUi.panel({
		name = "ArmorBar",
		parent = strip,
		size = UDim2.fromScale(1, 0.18),
		position = UDim2.fromScale(0, 0.82),
		transparency = 0.3,
		zindex = 3,
	})
	armorBar.ClipsDescendants = true
	local armorFill = HudUi.frame({
		name = "Fill",
		parent = armorBar,
		size = UDim2.fromScale(0, 1),
		color = Color3.fromRGB(90, 150, 235),
		zindex = 4,
	})
	local armorText = HudUi.label({
		name = "ArmorText",
		parent = armorBar,
		text = "",
		size = UDim2.fromScale(0.5, 1),
		position = UDim2.fromScale(0.02, 0),
		color = HudConfig.COLOR_BONE,
		zindex = 5,
		minSize = 6,
		maxSize = 14,
		stroke = 1,
		alignX = Enum.TextXAlignment.Left,
	})

	type Slot = { frame: Frame, count: TextLabel, icon: Frame }
	local slots: { [string]: Slot } = {}
	for i, id in LootConfig.USABLE do
		local def = LootConfig.ITEMS[id]
		local f = HudUi.panel({
			name = "Slot_" .. id,
			parent = strip,
			size = UDim2.fromScale(0.36, 0.7),
			position = UDim2.fromScale((i - 1) * 0.38, 0.04),
			transparency = 0.25,
			zindex = 3,
		})
		local icon = HudUi.frame({
			name = "Icon",
			parent = f,
			size = UDim2.fromScale(0.2, 0.62),
			position = UDim2.fromScale(0.05, 0.19),
			color = rgb(def.color),
			zindex = 4,
		})
		HudUi.corner(icon, 4)
		local cross = HudUi.label({
			name = "Cross",
			parent = icon,
			text = "+",
			size = UDim2.fromScale(1, 1),
			color = if id == "medkit" then Color3.new(1, 1, 1) else Color3.fromRGB(200, 30, 30),
			zindex = 5,
			minSize = 8,
			maxSize = 22,
		})
		cross.TextXAlignment = Enum.TextXAlignment.Center
		HudUi.label({
			name = "Key",
			parent = f,
			text = string.format("[%d] %s", i + 2, def.name),
			size = UDim2.fromScale(0.58, 0.5),
			position = UDim2.fromScale(0.3, 0.05),
			color = HudConfig.COLOR_ASH,
			zindex = 4,
			minSize = 6,
			maxSize = 14,
			alignX = Enum.TextXAlignment.Left,
		})
		local cnt = HudUi.label({
			name = "Count",
			parent = f,
			text = "0",
			size = UDim2.fromScale(0.58, 0.5),
			position = UDim2.fromScale(0.3, 0.48),
			color = HudConfig.COLOR_BONE,
			zindex = 4,
			minSize = 8,
			maxSize = 18,
			stroke = 1,
			alignX = Enum.TextXAlignment.Left,
		})
		slots[id] = { frame = f, count = cnt, icon = icon }
	end

	local function refresh()
		for id, s in slots do
			local n = player:GetAttribute(LootConfig.ITEM_PREFIX .. id)
			local c = if type(n) == "number" then n else 0
			s.count.Text = string.format("x%d / %d", c, LootConfig.ITEMS[id].max)
			s.frame.BackgroundTransparency = if c > 0 then 0.2 else 0.55
			s.icon.BackgroundTransparency = if c > 0 then 0 else 0.6
		end
		local a = player:GetAttribute(LootConfig.ARMOR_ATTRIBUTE)
		local armor = if type(a) == "number" then a else 0
		armorBar.Visible = armor > 0
		armorText.Text = string.format("KEVLAR %d", armor)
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
		local def = LootConfig.ITEMS[string.split(raw, "|")[1]]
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
	end

	-------------------------------------------------------------------- bag card (B)
	local card = HudUi.panel({
		name = "InventoryCard",
		parent = root,
		anchor = Vector2.new(0.5, 0.5),
		size = UDim2.fromScale(0.42, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		transparency = 0.08,
		zindex = 30,
	})
	card.Visible = false
	HudUi.stroke(card, HudConfig.COLOR_BLOOD, 2, 0)
	local cardTitle = HudUi.label({
		name = "Title",
		parent = card,
		text = "INVENTORY",
		size = UDim2.fromScale(0.9, 0.1),
		position = UDim2.fromScale(0.05, 0.03),
		color = HudConfig.COLOR_EMBER,
		zindex = 31,
		minSize = 12,
		maxSize = 34,
		stroke = 1,
	})
	cardTitle.TextXAlignment = Enum.TextXAlignment.Center
	local cardBody = HudUi.label({
		name = "Body",
		parent = card,
		text = "",
		size = UDim2.fromScale(0.9, 0.82),
		position = UDim2.fromScale(0.05, 0.15),
		color = HudConfig.COLOR_BONE,
		zindex = 31,
		minSize = 8,
		maxSize = 20,
		alignX = Enum.TextXAlignment.Left,
		alignY = Enum.TextYAlignment.Top,
	})
	cardBody.TextWrapped = true
	cardBody.RichText = true
	local function cardText(): string
		local lines: { string } = {}
		local function n(attr: string): number
			local v = player:GetAttribute(attr)
			return if type(v) == "number" then v else 0
		end
		table.insert(lines, "<b>ITEMS</b>  <font color='#968a80'>(dropped by zombies, walk over to pick up)</font>")
		for i, id in LootConfig.USABLE do
			local def = LootConfig.ITEMS[id]
			table.insert(
				lines,
				string.format(
					"  [%d]  %s  x%d/%d  <font color='#968a80'>%s</font>",
					i + 2,
					def.name,
					n(LootConfig.ITEM_PREFIX .. id),
					def.max,
					def.blurb
				)
			)
		end
		table.insert(
			lines,
			string.format(
				"  Kevlar Vest  %d/%d  <font color='#968a80'>%s</font>",
				n(LootConfig.ARMOR_ATTRIBUTE),
				LootConfig.ARMOR_MAX,
				LootConfig.ITEMS.vest.blurb
			)
		)
		table.insert(lines, "")
		table.insert(lines, "<b>GEAR</b>")
		table.insert(lines, string.format("  [T]  Frag grenades  x%d", n("Grenades")))
		table.insert(lines, "  [V]  Flashlight (off hand)")
		table.insert(lines, "  [G]  Adrenaline shot")
		table.insert(lines, "")
		table.insert(lines, "<b>HEXBALLS ACTIVE</b>")
		local raw = player:GetAttribute(GumConfig.ACTIVE_ATTRIBUTE)
		local any = false
		if type(raw) == "string" and raw ~= "" then
			for _, id in string.split(raw, ",") do
				local g = GumConfig.get(id)
				if g then
					any = true
					table.insert(lines, string.format("  %s  <font color='#968a80'>%s</font>", g.name, g.blurb))
				end
			end
		end
		if not any then
			table.insert(lines, "  <font color='#968a80'>none (find a Hexball machine)</font>")
		end
		return table.concat(lines, "\n")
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
		ContextActionService:BindAction(
			"SoB_Use_" .. id,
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
			(Enum.KeyCode :: any)[LootConfig.KEYS[id]],
			(Enum.KeyCode :: any)[LootConfig.PAD_KEYS[id]]
		)
	end
	ContextActionService:BindAction(
		"SoB_Inventory",
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			card.Visible = not card.Visible
			if card.Visible then
				cardBody.Text = cardText()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		(Enum.KeyCode :: any)[LootConfig.INVENTORY_KEY],
		Enum.KeyCode.ButtonSelect
	)

	local function anyChanged()
		refresh()
		if card.Visible then
			cardBody.Text = cardText()
		end
	end
	for _, id in LootConfig.USABLE do
		player:GetAttributeChangedSignal(LootConfig.ITEM_PREFIX .. id):Connect(anyChanged)
	end
	player:GetAttributeChangedSignal(LootConfig.ARMOR_ATTRIBUTE):Connect(anyChanged)
	player:GetAttributeChangedSignal("Grenades"):Connect(anyChanged)
	player:GetAttributeChangedSignal(GumConfig.ACTIVE_ATTRIBUTE):Connect(anyChanged)
	player:GetAttributeChangedSignal(LootConfig.USING_ATTRIBUTE):Connect(onUsing)
	player:GetAttributeChangedSignal("LootPicked"):Connect(onPicked)
	refresh()
end

return InventoryHud
