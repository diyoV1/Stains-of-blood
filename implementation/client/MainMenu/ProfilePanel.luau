--!strict
-- ProfilePanel (client, D-109): the PROFILE menu. Left: the player's card — equipped banner with name and rank, avatar,
-- lifetime numbers and camo mastery — plus a row to look at anyone else in the server. Right: every banner (normal
-- and legendary); unlocked ones equip on click (BannerEquip remote, the server re-checks), locked ones show what
-- unlocks them and how far you are. Reads only replicated Player attributes (Life_*, Rank, RankTitle, CamoProgress,
-- Banner). Presentation only.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Banner = require(Shared:WaitForChild("BannerConfig"))
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))
local ProfileConfig = require(Shared:WaitForChild("ProfileConfig"))
local BannerView = require(script.Parent:WaitForChild("BannerView"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))

local BC, BL = Banner.config, Banner.logic
local PREFIX = ProfileConfig.config.ATTRIBUTE_PREFIX

local ProfilePanel = {}

export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
}

local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(0.5, 1.6)

local function text(parent: Instance, size: UDim2, pos: UDim2, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = font or Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.ZIndex = 22
	l.Text = ""
	l.Parent = parent
	return l
end

local function num(player: Player, name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

-- The banner facts for any player, from their replicated attributes.
local function factsOf(player: Player): Banner.Facts
	local stats: { [string]: number } = {}
	for _, k in BC.STAT_FACTS do
		stats[k] = num(player, PREFIX .. k)
	end
	local camo: { [string]: any } = {}
	local raw = player:GetAttribute(CamoConfig.PROGRESS_ATTRIBUTE)
	if type(raw) == "string" then
		local ok, v = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(v) == "table" then
			camo = v
		end
	end
	return BL.facts(
		stats,
		math.max(1, num(player, "Rank")),
		camo,
		CamoConfig.logic.best,
		CamoConfig.GOLD,
		CamoConfig.ULTRA,
		CamoConfig.DEVIL
	)
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function ProfilePanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> ()): Panel
	local me = Players.LocalPlayer
	local panel = Instance.new("Frame")
	panel.Name = "ProfilePanel"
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
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 12)
	pc.Parent = panel
	local ps = Instance.new("UIStroke")
	ps.Color = MenuConfig.COLOR_BLOOD
	ps.Thickness = 3
	ps.Parent = panel

	local title = text(panel, UDim2.fromScale(0.4, 0.07), UDim2.fromScale(0.03, 0.02), MenuConfig.COLOR_EMBER)
	title.Font = Enum.Font.Creepster
	title.Text = "PROFILE"
	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.1, 0.065), 1, deps)
	back.AnchorPoint = Vector2.new(1, 0)
	back.Position = UDim2.fromScale(0.98, 0.02)

	------------------------------------------------------------------------------------------------ left: the card
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromScale(0.03, 0.11)
	card.Size = UDim2.fromScale(0.42, 0.86)
	card.ZIndex = 21
	card.Parent = panel
	local bannerHolder = Instance.new("Frame")
	bannerHolder.BackgroundTransparency = 1
	bannerHolder.Size = UDim2.fromScale(1, 0.2)
	bannerHolder.ZIndex = 21
	bannerHolder.Parent = card
	local avatar = Instance.new("ImageLabel")
	avatar.BackgroundColor3 = Color3.fromRGB(30, 22, 22)
	avatar.Position = UDim2.fromScale(0, 0.23)
	avatar.Size = UDim2.fromScale(0.26, 0.26)
	avatar.SizeConstraint = Enum.SizeConstraint.RelativeXX
	avatar.ZIndex = 22
	avatar.Parent = card
	local ac = Instance.new("UICorner")
	ac.CornerRadius = UDim.new(0.15, 0)
	ac.Parent = avatar
	local rankText = text(card, UDim2.fromScale(0.7, 0.07), UDim2.fromScale(0.3, 0.24), MenuConfig.COLOR_FLASH)
	rankText.Font = Enum.Font.GothamBlack
	local titleText = text(card, UDim2.fromScale(0.7, 0.05), UDim2.fromScale(0.3, 0.315), MenuConfig.COLOR_EMBER)
	local xpBack = Instance.new("Frame")
	xpBack.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
	xpBack.BorderSizePixel = 0
	xpBack.Position = UDim2.fromScale(0.3, 0.38)
	xpBack.Size = UDim2.fromScale(0.68, 0.018)
	xpBack.ZIndex = 22
	xpBack.Parent = card
	local xpFill = Instance.new("Frame")
	xpFill.BackgroundColor3 = MenuConfig.COLOR_EMBER
	xpFill.BorderSizePixel = 0
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.ZIndex = 23
	xpFill.Parent = xpBack
	local xpText = text(card, UDim2.fromScale(0.68, 0.035), UDim2.fromScale(0.3, 0.405), MenuConfig.COLOR_ASH)

	-- stats grid: 2 columns x 5 rows
	local STATS = {
		{ "KILLS", "Kills" },
		{ "HEADSHOTS", "Headshots" },
		{ "REVIVES", "Revives" },
		{ "DOWNS", "Downs" },
		{ "GAMES", "Games" },
		{ "VICTORIES", "Victories" },
		{ "BEST ROUND", "HighestRound" },
		{ "GOLD GUNS", "#GoldGuns" },
		{ "ULTRA GUNS", "#UltraGuns" },
		{ "DEVIL GUNS", "#DevilGuns" },
	}
	local statValues: { TextLabel } = {}
	for i, s in STATS do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x, y = col * 0.5, 0.5 + row * 0.085
		local cell = Instance.new("Frame")
		cell.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
		cell.BackgroundTransparency = 0.2
		cell.BorderSizePixel = 0
		cell.Position = UDim2.fromScale(x, y)
		cell.Size = UDim2.fromScale(0.48, 0.075)
		cell.ZIndex = 21
		cell.Parent = card
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(0.2, 0)
		cc.Parent = cell
		local name = text(cell, UDim2.fromScale(0.55, 0.5), UDim2.fromScale(0.05, 0.25), MenuConfig.COLOR_ASH)
		name.Text = s[1]
		local v = text(cell, UDim2.fromScale(0.38, 0.6), UDim2.fromScale(0.58, 0.2), MenuConfig.COLOR_FLASH)
		v.Font = Enum.Font.GothamBlack
		v.TextXAlignment = Enum.TextXAlignment.Right
		statValues[i] = v
	end

	-- the players in this server (look at their cards)
	local who = Instance.new("Frame")
	who.BackgroundTransparency = 1
	who.Position = UDim2.fromScale(0, 0.93)
	who.Size = UDim2.fromScale(1, 0.07)
	who.ZIndex = 21
	who.Parent = card
	local wl = Instance.new("UIListLayout")
	wl.FillDirection = Enum.FillDirection.Horizontal
	wl.Padding = UDim.new(0.01, 0)
	wl.Parent = who

	------------------------------------------------------------------------------------------------ right: banners
	local galleryTitle = text(panel, UDim2.fromScale(0.5, 0.045), UDim2.fromScale(0.48, 0.115), MenuConfig.COLOR_FLASH)
	galleryTitle.Font = Enum.Font.GothamBlack
	galleryTitle.Text = "BANNERS"
	local gallery = Instance.new("ScrollingFrame")
	gallery.Name = "Gallery"
	gallery.BackgroundTransparency = 1
	gallery.BorderSizePixel = 0
	gallery.Position = UDim2.fromScale(0.48, 0.17)
	gallery.Size = UDim2.fromScale(0.5, 0.8)
	gallery.CanvasSize = UDim2.new()
	gallery.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gallery.ScrollBarThickness = 6
	gallery.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	gallery.ZIndex = 21
	gallery.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.48, 0, 0, 96)
	grid.CellPadding = UDim2.new(0.02, 0, 0, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gallery

	------------------------------------------------------------------------------------------------ state
	local viewing: Player = me
	local isOpen = false
	local equipRemote: RemoteEvent? = nil

	local function sendEquip(id: number)
		local r = equipRemote or ReplicatedStorage:FindFirstChild(BC.REMOTE)
		if r and r:IsA("RemoteEvent") then
			equipRemote = r
			r:FireServer(id)
		end
	end

	local function refreshCard()
		local p = viewing
		for _, c in bannerHolder:GetChildren() do
			c:Destroy()
		end
		local f = BannerView.make(bannerHolder, BannerView.idOf(p), {
			title = p.DisplayName,
			sub = "@" .. p.Name,
			zIndex = 22,
		})
		f.Size = UDim2.fromScale(1, 1)
		local level = math.max(1, num(p, "Rank"))
		rankText.Text = "RANK " .. level
		local t = p:GetAttribute("RankTitle")
		titleText.Text = if type(t) == "string" then string.upper(t) else ""
		local into, need = num(p, "RankXp"), num(p, "RankXpNeed")
		xpFill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0, 1) else 1, 1)
		xpText.Text = if need > 0 then string.format("%s / %s XP", fmt(into), fmt(need)) else "MAX RANK"
		local facts = factsOf(p)
		for i, s in STATS do
			local key = s[2]
			local v = if string.sub(key, 1, 1) == "#" then facts[string.sub(key, 2)] or 0 else num(p, PREFIX .. key)
			statValues[i].Text = fmt(v)
		end
		task.spawn(function()
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(
					p.UserId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size180x180
				)
			end)
			if ok and viewing == p then
				avatar.Image = img
			end
		end)
	end

	local function refreshGallery()
		for _, c in gallery:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local facts = factsOf(me)
		local equipped = BannerView.idOf(me)
		local have, total = 0, #BC.BANNERS
		for i, b in BC.BANNERS do
			local open = me:GetAttribute("IsOwner") == true or BL.unlocked(b, facts) -- D-111 owner has all
			if open then
				have += 1
			end
			local got, need = BL.progress(b, facts)
			local cell = Instance.new("TextButton")
			cell.Name = "B" .. b.id
			cell.Text = ""
			cell.BackgroundTransparency = 1
			cell.AutoButtonColor = false
			cell.LayoutOrder = i
			cell.ZIndex = 21
			cell.Parent = gallery
			local f = BannerView.make(cell, b.id, {
				sub = if open
					then (if b.id == equipped then "EQUIPPED" else if b.legendary then "Legendary" else "Click to equip")
					else string.format("%s  (%s / %s)", b.hint, fmt(got), fmt(need)),
				zIndex = 22,
				locked = not open,
			})
			f.Size = UDim2.fromScale(1, 1)
			if b.id == equipped then
				local sel = Instance.new("UIStroke")
				sel.Color = MenuConfig.COLOR_FLASH
				sel.Thickness = 4
				sel.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				sel.Parent = cell
				local scc = Instance.new("UICorner")
				scc.CornerRadius = UDim.new(0.12, 0)
				scc.Parent = cell
			end
			cell.Activated:Connect(function()
				if open and b.id ~= BannerView.idOf(me) then
					sendEquip(b.id)
				end
			end)
		end
		galleryTitle.Text = string.format("BANNERS  %d / %d", have, total)
	end

	local function refreshWho()
		for _, c in who:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for _, p in Players:GetPlayers() do
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromScale(0.24, 1)
			b.BackgroundColor3 = if p == viewing then MenuConfig.COLOR_BLOOD else Color3.fromRGB(34, 24, 24)
			b.BorderSizePixel = 0
			b.Font = Enum.Font.GothamBold
			b.TextScaled = true
			b.TextColor3 = MenuConfig.COLOR_FLASH
			b.Text = if p == me then "YOU" else p.DisplayName
			b.ZIndex = 22
			local bc = Instance.new("UICorner")
			bc.CornerRadius = UDim.new(0.25, 0)
			bc.Parent = b
			b.Parent = who
			b.Activated:Connect(function()
				viewing = p
				refreshWho()
				refreshCard()
			end)
		end
	end

	local function refreshAll()
		if not isOpen then
			return
		end
		if viewing.Parent == nil then
			viewing = me
		end
		refreshCard()
		refreshGallery()
		refreshWho()
	end

	-- live updates while open (equip confirmed, rank up, camo unlock, players joining / leaving)
	for _, attr in { BC.ATTRIBUTE, "Rank", CamoConfig.PROGRESS_ATTRIBUTE } do
		me:GetAttributeChangedSignal(attr):Connect(refreshAll)
	end
	Players.PlayerAdded:Connect(refreshAll)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshAll)
	end)

	------------------------------------------------------------------------------------------------ open / close
	local slide: Tween? = nil
	local function slideTo(target: UDim2, dir: Enum.EasingDirection): Tween
		if slide then
			slide:Cancel()
		end
		local tw = TweenService:Create(
			panel,
			TweenInfo.new(MenuConfig.PANEL_SLIDE_TIME, Enum.EasingStyle.Back, dir),
			{ Position = target }
		)
		slide = tw
		tw:Play()
		return tw
	end
	local api = {} :: Panel
	function api.isOpen()
		return isOpen
	end
	function api.open()
		if isOpen then
			return
		end
		isOpen = true
		viewing = me
		panel.Visible = true
		refreshAll()
		slideTo(SHOWN, Enum.EasingDirection.Out)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = back
		end
	end
	function api.close()
		if not isOpen then
			return
		end
		isOpen = false
		local tw = slideTo(HIDDEN, Enum.EasingDirection.In)
		tw.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not isOpen then
				panel.Visible = false
			end
		end)
	end
	back.Activated:Connect(onBack)
	return api
end

return ProfilePanel
