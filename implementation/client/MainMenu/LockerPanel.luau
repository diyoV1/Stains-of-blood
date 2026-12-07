--!strict
-- LockerPanel (client, D-118): the LOCKER menu. Tabs AURAS · BLADES · TITLES · KILL FX · EMBLEMS; a grid of items
-- (rarity frame + label, ✔ worn, 🔒 progress, sigil or R$ price); the picked item's name, rarity, text, unlock and
-- progress bar; EQUIP / BUY (Blood Sigils) / BUY R$ (Roblox pass prompt). Reads only replicated Player attributes
-- (Cos_<kind>, Cos_Owned, Cos_Facts, Sigils) and sends intents (CosmeticsRemotes); the server decides everything.
-- D-119 3D preview: the left of the screen shows YOU (AvatarRig) on a small lit stage in Workspace (particles do not
-- draw inside a ViewportFrame). Clicking any item, locked ones too, tries it on: aura, blade (held katana), title and
-- emblem (plaque). STREAK ▶ plays an aura's flare and pressure burst. Drag the left side to turn yourself.
-- D-120 LOCKER v2: animated tiles (tinted particle textures, MYTHIC / INFERNAL shimmer, extras listed); a CODEX tab
-- (Infernal Codex pages -> their items); preview controls under the stage: CALM / STREAK / PRESSURE hold the aura
-- stage (pressure repeats the burst), WALK (auto circle), views FULL / CLOSE / FEET; WASD or arrows walk you around
-- the stage, scroll / pinch zooms; the KILL FX tab "kills" a dummy zombie with the picked effect every few seconds.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))
local Banner = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BannerConfig"))
local AvatarRig = require(script.Parent.Parent:WaitForChild("Cosmetics"):WaitForChild("AvatarRig"))
local KillFx = require(script.Parent.Parent:WaitForChild("Cosmetics"):WaitForChild("KillFx"))

local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local ART_TEX: { [string]: string } = {
	fire = FIRE_TEX,
	blood = FIRE_TEX,
	void = SMOKE_TEX,
	ash = SMOKE_TEX,
	rot = SMOKE_TEX,
	sovereign = SMOKE_TEX,
	steel = SPARK_TEX,
	storm = SPARK_TEX,
	spirit = SPARK_TEX,
	bone = SPARK_TEX,
	light = SPARK_TEX,
}
local WALK_R15 = "rbxassetid://507777826" -- Roblox's default R15 walk (standard Animate asset)

local STAGE = Vector3.new(400, 2500, 0) -- away from the gunsmith stage (0, 2500, 0)

local L = C.logic
local LockerPanel = {}

export type Panel = { open: () -> (), close: () -> (), isOpen: () -> boolean, destroy: () -> () }

local SHOWN = UDim2.fromScale(0.7, 0.5) -- D-119: the left side is the 3D preview
local HIDDEN = UDim2.fromScale(1.7, 0.5)
local TAB_NAMES =
	{ aura = "AURAS", blade = "BLADES", title = "TITLES", killfx = "KILL FX", emblem = "EMBLEMS", codex = "CODEX" }
local TABS = { "aura", "blade", "title", "killfx", "emblem", "codex" }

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

function LockerPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> (), setCamera: ((CFrame?) -> ())?): Panel
	local me = Players.LocalPlayer
	local panel = Instance.new("Frame")
	panel.Name = "LockerPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.58, 0.92)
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
	local tryOn: (any) -> () = function() end
	local isOpenRef: () -> boolean = function()
		return false
	end
	local tabs: { [string]: TextButton } = {}
	local tiles: { [string]: { frame: TextButton, stroke: UIStroke, state: TextLabel } } = {}
	local codexPage: string? = nil -- D-120: CODEX tab, the open page (nil = the list of pages)

	-- D-120 tile / swatch art: tinted particle textures that slowly turn and pulse, the item's glyph or name on top
	type Anim = { img: ImageLabel, spin: number, base: number, phase: number }
	local animated: { Anim } = {}
	local function paintArt(box: GuiObject, item: any, big: boolean)
		for _, c in box:GetChildren() do
			if c:IsA("ImageLabel") or c:IsA("UIGradient") or c.Name == "Art" then
				c:Destroy()
			end
		end
		local cols = item.colors or { C.RARITY_COLOR[item.rarity], { 20, 14, 12 }, C.RARITY_COLOR[item.rarity] }
		box.BackgroundColor3 = Color3.new(1, 1, 1)
		box.ClipsDescendants = true
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(rgb(cols[2]):Lerp(Color3.new(0, 0, 0), 0.35), Color3.fromRGB(6, 4, 4))
		g.Rotation = 90
		g.Parent = box
		local z = box.ZIndex + 1
		if item.kind == "aura" or item.kind == "blade" or item.kind == "killfx" then
			local tex = ART_TEX[item.theme or ""] or SMOKE_TEX
			local layers = {
				{ 2.8, cols[1], 0.05, 22, tex },
				{ 1.9, cols[3], 0.15, -38, tex },
				{ 1.2, cols[3], 0, 70, SPARK_TEX },
			}
			for i, spec in layers do
				local img = Instance.new("ImageLabel")
				img.BackgroundTransparency = 1
				img.AnchorPoint = Vector2.new(0.5, 0.5)
				img.Position = UDim2.fromScale(0.5, if big then 0.55 else 0.62)
				img.SizeConstraint = Enum.SizeConstraint.RelativeYY
				img.Size = UDim2.fromScale(spec[1], spec[1])
				img.Image = spec[5]
				img.ImageColor3 = rgb(spec[2])
				img.ImageTransparency = spec[3]
				img.ZIndex = z
				img.Parent = box
				table.insert(animated, { img = img, spin = spec[4], base = spec[1], phase = i * 1.7 })
			end
		end
		local label: string? = nil
		if item.glyph then
			label = item.glyph
		elseif item.kind == "title" then
			label = string.upper(item.name)
		end
		if label then
			local t = text(
				box,
				label,
				UDim2.fromScale(0.08, 0.1),
				UDim2.fromScale(0.84, 0.8),
				Color3.new(1, 1, 1),
				if item.kind == "title" then Enum.Font.Creepster else Enum.Font.GothamBlack
			)
			t.Name = "Art"
			t.ZIndex = z + 1
			t.TextStrokeTransparency = 0.2
			t.TextStrokeColor3 = rgb(cols[2])
			local tg = Instance.new("UIGradient")
			tg.Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(cols[3] or cols[1]))
			tg.Rotation = 90
			tg.Parent = t
		end
		local tags = {}
		for _, x in item.fx or {} do
			table.insert(tags, string.upper(x))
		end
		if item.style then
			table.insert(tags, string.upper(item.style))
		end
		if #tags > 0 then
			local cap = text(
				box,
				table.concat(tags, " · "),
				UDim2.fromScale(0.04, if big then 0.82 else 0.04),
				UDim2.fromScale(0.92, if big then 0.14 else 0.2),
				Color3.fromRGB(255, 230, 200),
				Enum.Font.GothamBold
			)
			cap.Name = "Art"
			cap.ZIndex = z + 2
			cap.TextStrokeTransparency = 0.3
		end
	end
	-- MYTHIC / INFERNAL tiles: a light sweeps around the frame
	local shimmers: { UIGradient } = {}
	local function shimmer(st: UIStroke, item: any)
		if item.rarity ~= "MYTHIC" and item.rarity ~= "INFERNAL" then
			return
		end
		local c = rgb(C.RARITY_COLOR[item.rarity])
		local sg = Instance.new("UIGradient")
		sg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, c),
			ColorSequenceKeypoint.new(0.45, c),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.55, c),
			ColorSequenceKeypoint.new(1, c),
		})
		sg.Parent = st
		table.insert(shimmers, sg)
	end

	local grid = Instance.new("ScrollingFrame")
	grid.Position = UDim2.fromScale(0.02, 0.2)
	grid.Size = UDim2.fromScale(0.56, 0.69)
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
		if swatch:GetAttribute("Item") ~= item.id then
			swatch:SetAttribute("Item", item.id)
			paintArt(swatch, item, true)
		end
		nameL.Text = string.upper(item.name) .. (if worn then "  (WORN)" else "")
		rarityL.Text = item.rarity .. (if item.set then "  ·  CODEX: " .. string.upper(item.set) else "")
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
		local facts = decode(me:GetAttribute("Cos_Facts"))
		for id, t in tiles do
			local item = L.get(id) :: any
			if item == nil then
				-- D-120 codex page tile: "done / total" earned
				if string.sub(id, 1, 5) ~= "page:" then
					continue
				end
				local page = string.sub(id, 6)
				local done, total = 0, 0
				for _, it in L.setItems(page) do
					total += 1
					if own[it.id] then
						done += 1
					end
				end
				t.state.Text = string.format("%d / %d", done, total)
				t.stroke.Color = if L.pageDone(page, facts) then MenuConfig.COLOR_EMBER else Color3.fromRGB(90, 30, 20)
				continue
			end
			local worn = me:GetAttribute(C.ATTRIBUTE_PREFIX .. item.kind)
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

	local function tileFrame(order: number): (TextButton, UIStroke)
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
		return b, st
	end

	local function artBand(b: TextButton): Frame
		local band = Instance.new("Frame")
		band.Size = UDim2.fromScale(1, 0.48)
		band.ZIndex = 23
		band.Parent = b
		local bcorner = Instance.new("UICorner")
		bcorner.CornerRadius = UDim.new(0, 8)
		bcorner.Parent = band
		return band
	end

	local function itemTile(order: number, item: any)
		local b, st = tileFrame(order)
		paintArt(artBand(b), item, false)
		shimmer(st, item)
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
			tryOn(item)
			deps.play("thud")
			renderTiles()
		end)
		tiles[item.id] = { frame = b, stroke = st, state = state }
	end

	local function buildTiles()
		for _, t in tiles do
			t.frame:Destroy()
		end
		tiles = {}
		animated = {}
		shimmers = {}
		local list: { any } = {}
		if kind == "codex" and codexPage == nil then
			-- the pages: each tile shows its demon's aura art, name, epithet and how many rewards you own
			local pages = table.clone(C.CODEX)
			table.insert(pages, C.CODEX_FINAL)
			for order, page in pages do
				local first = L.setItems(page.id)[1]
				local b, st = tileFrame(order)
				local band = artBand(b)
				if first then
					paintArt(band, first, false)
					shimmer(st, first)
				end
				local nm = text(
					b,
					string.upper(page.name),
					UDim2.fromScale(0.05, 0.5),
					UDim2.fromScale(0.9, 0.2),
					nil,
					Enum.Font.GothamBlack
				)
				nm.ZIndex = 24
				local ep = text(
					b,
					page.epithet,
					UDim2.fromScale(0.05, 0.72),
					UDim2.fromScale(0.6, 0.15),
					Color3.fromRGB(190, 170, 160),
					Enum.Font.Gotham
				)
				ep.ZIndex = 24
				ep.TextXAlignment = Enum.TextXAlignment.Left
				local state =
					text(b, "", UDim2.fromScale(0.62, 0.72), UDim2.fromScale(0.34, 0.15), MenuConfig.COLOR_FLASH)
				state.ZIndex = 24
				state.TextXAlignment = Enum.TextXAlignment.Right
				b.Activated:Connect(function()
					codexPage = page.id
					deps.play("thud")
					buildTiles()
				end)
				tiles["page:" .. page.id] = { frame = b, stroke = st, state = state }
			end
			renderTiles()
			return
		elseif kind == "codex" then
			-- an open page: a back tile, then the page's rewards
			local b, st = tileFrame(0)
			local backLabel = text(
				b,
				"◀ ALL PAGES",
				UDim2.fromScale(0.05, 0.3),
				UDim2.fromScale(0.9, 0.4),
				MenuConfig.COLOR_EMBER,
				Enum.Font.GothamBlack
			)
			backLabel.ZIndex = 24
			b.Activated:Connect(function()
				codexPage = nil
				buildTiles()
			end)
			tiles["back:"] = { frame = b, stroke = st, state = backLabel }
			list = L.setItems(codexPage :: string)
		else
			list = L.ofKind(kind)
		end
		for order, item in list do
			itemTile(order, item)
		end
		if kind ~= "codex" then
			selected = me:GetAttribute(C.ATTRIBUTE_PREFIX .. kind) :: string? or (list[1] or {} :: any).id
		else
			selected = (list[1] or {} :: any).id
		end
		local it = L.get(selected)
		if it then
			tryOn(it)
		end
		renderTiles()
	end

	for i, k in TABS do
		local t = ButtonFx.create(panel, TAB_NAMES[k], UDim2.fromScale(0.15, 0.065), 10 + i, deps)
		t.AnchorPoint = Vector2.new(0, 0)
		t.Position = UDim2.fromScale(0.02 + (i - 1) * 0.16, 0.11)
		t.ZIndex = 24
		t.Activated:Connect(function()
			kind = k
			codexPage = nil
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

	---------------------------------------------------------------- D-119 / D-120 3D preview
	local stageFolder: Folder? = nil
	local rig: AvatarRig.Rig? = nil
	local rigLift = 0 -- pivot height above the stage floor
	local yaw = 0
	local dragging = false
	local stepConn: RBXScriptConnection? = nil
	local tried: { [string]: string } = {} -- kind -> item id being tried on
	local stageHold = 1 -- 1 calm · 2 streak · 3 pressure (the burst repeats)
	local pressureAt = 0
	local autoWalk = false
	local view = "full"
	local zoom = 1
	local pinchBase = 1
	local pos = Vector3.zero -- where you stand on the stage (x, z)
	local lastInput = -100
	local walkTrack: AnimationTrack? = nil
	local dummy: Model? = nil
	local dummyNext = 0
	local dummyDown = false
	local RADIUS = 9

	local dragArea = Instance.new("Frame")
	dragArea.Name = "LockerPreviewDrag"
	dragArea.BackgroundTransparency = 1
	dragArea.Size = UDim2.fromScale(0.4, 0.66)
	dragArea.Position = UDim2.fromScale(0, 0.12)
	dragArea.Active = true
	dragArea.Visible = false
	dragArea.Parent = parent
	dragArea.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			lastInput = os.clock()
		end
	end)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = false
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if not dragArea.Visible then
				return
			end
			if
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				yaw += input.Delta.X * 0.012
				lastInput = os.clock()
			elseif
				input.UserInputType == Enum.UserInputType.MouseWheel and input.Position.X < panel.AbsolutePosition.X
			then
				zoom = math.clamp(zoom - input.Position.Z * 0.1, 0.35, 1.6)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.TouchPinch:Connect(function(_touches, scale: number, _velocity, state: Enum.UserInputState)
			if not dragArea.Visible then
				return
			end
			if state == Enum.UserInputState.Begin then
				pinchBase = zoom
			end
			zoom = math.clamp(pinchBase / math.max(scale, 0.1), 0.35, 1.6)
		end)
	)

	-- controls under the stage (left of the panel)
	local controls = Instance.new("Frame")
	controls.Name = "LockerPreviewControls"
	controls.BackgroundTransparency = 1
	controls.Position = UDim2.fromScale(0.015, 0.79)
	controls.Size = UDim2.fromScale(0.38, 0.2)
	controls.Visible = false
	controls.ZIndex = 30
	controls.Parent = parent
	local hint = text(
		controls,
		"WASD / ARROWS walk  ·  DRAG turn  ·  SCROLL zoom",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 0.18),
		Color3.fromRGB(220, 200, 190),
		Enum.Font.GothamBold
	)
	hint.ZIndex = 31
	hint.TextStrokeTransparency = 0.4
	local stageButtons: { [number]: TextButton } = {}
	local viewButtons: { [string]: TextButton } = {}
	local walkButton: TextButton
	local function small(label: string, x: number, y: number, w: number, order: number): TextButton
		local b = ButtonFx.create(controls, label, UDim2.fromScale(w, 0.34), order, deps)
		b.AnchorPoint = Vector2.new(0, 0)
		b.Position = UDim2.fromScale(x, y)
		b.ZIndex = 31
		for _, d in b:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 32
			end
		end
		return b
	end
	local function paintControls()
		for s, b in stageButtons do
			b.BackgroundColor3 = if s == stageHold then MenuConfig.COLOR_BLOOD else MenuConfig.COLOR_CHAR
		end
		for v, b in viewButtons do
			b.BackgroundColor3 = if v == view then MenuConfig.COLOR_BLOOD else MenuConfig.COLOR_CHAR
		end
		walkButton.BackgroundColor3 = if autoWalk then MenuConfig.COLOR_BLOOD else MenuConfig.COLOR_CHAR
	end

	local function stagePart(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Parent = stageFolder
		return p
	end

	local function wornOrTried(k: string): any
		return tried[k] or me:GetAttribute(C.ATTRIBUTE_PREFIX .. k)
	end

	local function wearTried()
		local r = rig
		if r == nil then
			return
		end
		r.setAura(wornOrTried("aura"), stageHold)
		pressureAt = os.clock()
		local showBlade = tried.blade ~= nil or kind == "blade"
		local mainGun = me:GetAttribute(C.MAIN_GUN_ATTRIBUTE)
		if showBlade then
			r.setGun(C.KATANA_ID, 0, {}, wornOrTried("blade"))
		elseif type(mainGun) == "string" then
			local camo, kit = AvatarRig.gunLook(me, mainGun)
			r.setGun(mainGun, camo, kit, wornOrTried("blade"))
		else
			r.setGun(nil)
		end
		local title = L.get(wornOrTried("title"))
		local emblem = L.get(wornOrTried("emblem"))
		local rank = me:GetAttribute("Rank")
		r.setPlaque({
			name = me.DisplayName,
			title = if title then title.name else nil,
			emblem = if emblem then emblem.glyph else nil,
			rank = if type(rank) == "number" then rank else nil,
			banner = me:GetAttribute(Banner.config.ATTRIBUTE),
		})
	end

	-- a plain grey-green dummy zombie for the kill FX preview (our own block figure)
	local function buildDummy(): Model
		local m = Instance.new("Model")
		m.Name = "KillFxDummy"
		local skin = Color3.fromRGB(96, 110, 84)
		local cloth = Color3.fromRGB(52, 44, 40)
		local parts = {
			{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), cloth },
			{ "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), skin },
			{ "LArm", Vector3.new(0.9, 2, 0.9), Vector3.new(-1.45, 3.3, -0.6), skin },
			{ "RArm", Vector3.new(0.9, 2, 0.9), Vector3.new(1.45, 3.3, -0.6), skin },
			{ "LLeg", Vector3.new(0.95, 2, 0.95), Vector3.new(-0.5, 1, 0), cloth },
			{ "RLeg", Vector3.new(0.95, 2, 0.95), Vector3.new(0.5, 1, 0), cloth },
		}
		for _, spec in parts do
			local p = Instance.new("Part")
			p.Name = spec[1]
			p.Size = spec[2]
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Color = spec[4]
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(STAGE + Vector3.new(4.5, 0, 1.5) + spec[3])
				* (if spec[1] == "LArm" or spec[1] == "RArm" then CFrame.Angles(math.rad(70), 0, 0) else CFrame.new())
			p.Parent = m
			if spec[1] == "Torso" then
				m.PrimaryPart = p
			end
		end
		m.Parent = stageFolder
		return m
	end

	local function setDummyVisible(m: Model, on: boolean)
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") then
				d.Transparency = if on then 0 else 1
			end
		end
	end

	local function buildPreview()
		if stageFolder == nil then
			local f = Instance.new("Folder")
			f.Name = "SoB_LockerStage"
			f.Parent = Workspace
			stageFolder = f
			stagePart(
				"Floor",
				Vector3.new(60, 1, 60),
				CFrame.new(STAGE + Vector3.new(0, -0.5, 0)),
				Color3.fromRGB(14, 9, 9),
				Enum.Material.Slate
			)
			stagePart(
				"Wall",
				Vector3.new(60, 30, 1),
				CFrame.new(STAGE + Vector3.new(0, 10, -12)),
				Color3.fromRGB(18, 10, 10),
				Enum.Material.Concrete
			)
			local ring = stagePart(
				"Ring",
				Vector3.new(0.2, RADIUS * 2 + 1, RADIUS * 2 + 1),
				CFrame.new(STAGE + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(70, 12, 8),
				Enum.Material.Neon
			)
			ring.Shape = Enum.PartType.Cylinder
			ring.Transparency = 0.75
			local key = stagePart(
				"Key",
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.lookAt(STAGE + Vector3.new(6, 12, 12), STAGE + Vector3.new(0, 2, 0)),
				Color3.new(),
				Enum.Material.SmoothPlastic
			)
			key.Transparency = 1
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Angle = 70
			spot.Range = 40
			spot.Brightness = 6 -- the menu Lighting is midnight with a near-black ambient
			spot.Color = Color3.fromRGB(255, 232, 210)
			spot.Parent = key
			for i, at in { Vector3.new(-6, 4, -6), Vector3.new(6, 4, -6) } do
				local rim = stagePart(
					"Rim" .. i,
					Vector3.new(0.2, 0.2, 0.2),
					CFrame.new(STAGE + at),
					Color3.new(),
					Enum.Material.SmoothPlastic
				)
				rim.Transparency = 1
				local rl = Instance.new("PointLight")
				rl.Color = Color3.fromRGB(255, 50, 35)
				rl.Range = 16
				rl.Brightness = 2.5
				rl.Parent = rim
			end
			local fillLamp = stagePart(
				"Fill",
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.new(STAGE + Vector3.new(0, 5, 9)),
				Color3.new(),
				Enum.Material.SmoothPlastic
			)
			fillLamp.Transparency = 1
			local fl = Instance.new("PointLight")
			fl.Color = Color3.fromRGB(255, 225, 205)
			fl.Range = 18
			fl.Brightness = 1.2
			fl.Parent = fillLamp
		end
		if rig == nil then
			task.spawn(function()
				local r = AvatarRig.build(me, CFrame.new(STAGE + Vector3.new(0, 3, 0)), stageFolder :: Folder)
				if r == nil then
					return
				end
				if not isOpenRef() then
					r.destroy()
					return
				end
				local box, size = r.model:GetBoundingBox()
				rigLift = r.model:GetPivot().Y - (box.Position.Y - size.Y / 2)
				rig = r
				local hum = r.model:FindFirstChildOfClass("Humanoid")
				local animator = hum and hum:FindFirstChildOfClass("Animator")
				if animator and hum and hum.RigType == Enum.HumanoidRigType.R15 then
					local anim = Instance.new("Animation")
					anim.AnimationId = WALK_R15
					local ok, track = pcall(function()
						return animator:LoadAnimation(anim)
					end)
					if ok and track then
						track.Looped = true
						walkTrack = track
					end
				end
				wearTried()
			end)
		end
		if stepConn == nil then
			local walkAngle = 0
			stepConn = RunService.RenderStepped:Connect(function(dt: number)
				local t = os.clock()
				-- spin / pulse the tile art and sweep the MYTHIC shimmers
				for i = #animated, 1, -1 do
					local a = animated[i]
					if a.img.Parent == nil then
						table.remove(animated, i)
					else
						a.img.Rotation += a.spin * dt
						local k = a.base * (1 + 0.09 * math.sin(t * 2.2 + a.phase))
						a.img.Size = UDim2.fromScale(k, k)
					end
				end
				for _, sg in shimmers do
					sg.Rotation = (t * 90) % 360
				end
				-- walking: keys first, else the auto circle
				local dir = Vector3.zero
				if UserInputService:GetFocusedTextBox() == nil then
					local function down(a: Enum.KeyCode, b: Enum.KeyCode): boolean
						return UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b)
					end
					if down(Enum.KeyCode.W, Enum.KeyCode.Up) then
						dir += Vector3.new(0, 0, -1)
					end
					if down(Enum.KeyCode.S, Enum.KeyCode.Down) then
						dir += Vector3.new(0, 0, 1)
					end
					if down(Enum.KeyCode.A, Enum.KeyCode.Left) then
						dir += Vector3.new(-1, 0, 0)
					end
					if down(Enum.KeyCode.D, Enum.KeyCode.Right) then
						dir += Vector3.new(1, 0, 0)
					end
				end
				local moving = false
				if dir.Magnitude > 0 then
					autoWalk = false
					dir = dir.Unit
					pos += dir * 9 * dt
					moving = true
					lastInput = t
				elseif autoWalk then
					walkAngle += dt * 0.9
					local target = Vector3.new(math.cos(walkAngle) * 4, 0, math.sin(walkAngle) * 4)
					local step = target - pos
					if step.Magnitude > 0.01 then
						dir = step.Unit
						pos += dir * math.min(step.Magnitude, 9 * dt)
						moving = true
					end
				end
				if pos.Magnitude > RADIUS then
					pos = pos.Unit * RADIUS
				end
				if moving then
					yaw = math.atan2(-dir.X, -dir.Z)
				elseif not dragging and t - lastInput > 3 then
					yaw += dt * math.rad(12)
				end
				local wt = walkTrack
				if wt then
					if moving and not wt.IsPlaying then
						wt:Play(0.15)
					elseif not moving and wt.IsPlaying then
						wt:Stop(0.2)
					end
				end
				local r = rig
				if r then
					r.model:PivotTo(CFrame.new(STAGE + pos + Vector3.new(0, rigLift, 0)) * CFrame.Angles(0, yaw, 0))
					-- PRESSURE holds: the burst comes back every 3 s
					if stageHold >= 3 and t - pressureAt > 3 then
						pressureAt = t
						r.setAura(wornOrTried("aura"), 3)
					end
				end
				-- KILL FX tab: the dummy drops with the picked effect, then stands back up
				local fxId = if kind == "killfx"
					then selected
					else (if L.get(selected) and (L.get(selected) :: any).kind == "killfx" then selected else nil)
				if fxId then
					if dummy == nil then
						dummy = buildDummy()
						dummyNext = t + 1
					end
					local d = dummy :: Model
					if t >= dummyNext then
						if dummyDown then
							setDummyVisible(d, true)
							dummyDown = false
							dummyNext = t + 1.4
						else
							local center = (d.PrimaryPart :: BasePart).Position
							KillFx.playAt(fxId, center, false)
							if fxId ~= "kfx_none" then
								setDummyVisible(d, false)
							end
							dummyDown = true
							dummyNext = t + 1.6
						end
					end
				elseif dummy then
					dummy:Destroy()
					dummy = nil
					dummyDown = false
				end
				-- camera: follows you; the stage sits in the free left part of the screen
				local cam = Workspace.CurrentCamera
				if setCamera and cam then
					local vp = cam.ViewportSize
					local tanV = math.tan(math.rad(cam.FieldOfView / 2))
					local tanH = tanV * vp.X / math.max(vp.Y, 1)
					local nx = -0.6 -- screen x 0.2 (the area left of the panel)
					local look = if view == "close"
						then Vector3.new(0, 4.6, 0)
						elseif view == "feet" then Vector3.new(0, 1.2, 0)
						else Vector3.new(0, 4.2, 0)
					local dist = (if view == "close" then 7 elseif view == "feet" then 9 else 22) * zoom
					local up = if view == "feet" then 1.2 elseif view == "close" then 0.3 else 0.6
					local focus = STAGE + Vector3.new(pos.X, 0, pos.Z) + look
					if kind == "killfx" and view == "full" then
						focus += Vector3.new(2.2, 0, 0.7) -- you and the dummy both in frame
					end
					local eye = focus + Vector3.new(0, up, dist)
					setCamera(CFrame.lookAt(eye, focus) * CFrame.Angles(0, math.atan(nx * tanH), 0))
				end
			end)
		end
	end

	local function destroyPreview()
		if stepConn then
			stepConn:Disconnect()
			stepConn = nil
		end
		if rig then
			rig.destroy()
			rig = nil
		end
		walkTrack = nil
		dummy = nil
		dummyDown = false
		if stageFolder then
			stageFolder:Destroy()
			stageFolder = nil
		end
		tried = {}
		pos = Vector3.zero
		autoWalk = false
		if setCamera then
			setCamera(nil)
		end
	end

	-- try-on (D-119: every item, locked ones too; D-120: kill FX play on the dummy)
	tryOn = function(item: any)
		if item.kind == "killfx" then
			dummyNext = 0
			return
		end
		tried[item.kind] = item.id
		if item.kind == "aura" and stageHold < 2 then
			-- show a new aura at full strength once, then settle back to the held stage
			wearTried()
			local r = rig
			if r then
				r.setAura(item.id, 3)
				task.delay(2.5, function()
					if rig == r and tried.aura == item.id then
						r.setAura(item.id, stageHold)
					end
				end)
			end
			return
		end
		wearTried()
	end

	for i, label in { "CALM", "STREAK", "PRESSURE" } do
		local b = small(label, (i - 1) * 0.25, 0.22, 0.24, 40 + i)
		b.Activated:Connect(function()
			stageHold = i
			paintControls()
			wearTried()
		end)
		stageButtons[i] = b
	end
	walkButton = small("WALK", 0.75, 0.22, 0.24, 44)
	walkButton.Activated:Connect(function()
		autoWalk = not autoWalk
		lastInput = os.clock()
		paintControls()
	end)
	for i, v in { "full", "close", "feet" } do
		local b = small(string.upper(v), (i - 1) * 0.25, 0.6, 0.24, 50 + i)
		b.Activated:Connect(function()
			view = v
			zoom = 1
			paintControls()
		end)
		viewButtons[v] = b
	end
	local reset = small("CENTER", 0.75, 0.6, 0.24, 54)
	reset.Activated:Connect(function()
		pos = Vector3.zero
		autoWalk = false
		zoom = 1
		paintControls()
	end)
	paintControls()

	local isOpen = false
	isOpenRef = function()
		return isOpen
	end
	local api: Panel =
		{
			open = function()
				if isOpen then
					return
				end
				isOpen = true
				panel.Visible = true
				dragArea.Visible = true
				controls.Visible = true
				buildPreview()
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
				dragArea.Visible = false
				controls.Visible = false
				destroyPreview()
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
				destroyPreview()
				dragArea:Destroy()
				controls:Destroy()
				panel:Destroy()
			end,
		}
	return api
end

return LockerPanel
