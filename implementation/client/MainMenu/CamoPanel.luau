--!strict
-- CamoPanel (client, D-105): main menu > CAMOS. Left: every gun (base guns, no test or forged twins) with how many
-- camos it has. Right: that gun's 54 base camos in 6 challenge rows of 9, then the mastery row (Silver, Gold, Ultra,
-- Devil, animated while the panel is open). Pick a swatch to see its name, challenge and progress; EQUIP wears it
-- (ReplicatedStorage.CamoEquip, the server checks it is unlocked), AUTO wears the best one, NONE wears no camo.
-- Reads the server-owned Player attributes CamoProgress / Camos. Same open / close behaviour as CreditsPanel.

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))
local WeaponConfig = require(Shared:WaitForChild("WeaponConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local CamoPaint = require(Shared:WaitForChild("CamoPaint"))
local AttachmentConfig = require(Shared:WaitForChild("AttachmentConfig")) -- D-110
local WeaponKits = require(Shared:WaitForChild("WeaponKits"))
local ButtonFx = require(script.Parent:WaitForChild("ButtonFx"))
local MenuConfig = require(script.Parent:WaitForChild("MenuConfig"))
local UiGlow = require(script.Parent:WaitForChild("UiGlow"))

local L = CamoConfig.logic
local function isOwner(): boolean
	return Players.LocalPlayer:GetAttribute("IsOwner") == true -- D-111: the owner has every camo and attachment
end
local function camoOpen(st: any, i: number): boolean
	return isOwner() or L.unlocked(st, i)
end

local CamoPanel = {}

export type Panel = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	destroy: () -> (),
}

local FONT_TITLE = Font.fromEnum(Enum.Font.Creepster)
local FONT_BODY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local SHOWN = UDim2.fromScale(0.5, 0.5)
local HIDDEN = UDim2.fromScale(0.5, 1.6) -- comes up from below
local MASTERY_COLOR: { [string]: Color3 } = {
	silver = Color3.fromRGB(225, 232, 240),
	gold = Color3.fromRGB(255, 200, 60),
	ultra = Color3.fromRGB(170, 120, 255),
	devil = Color3.fromRGB(255, 40, 30),
	goat = Color3.fromRGB(255, 225, 120), -- 2026-12-06
	void = Color3.fromRGB(170, 120, 255), -- 2026-12-06 elemental camos
	fire = Color3.fromRGB(255, 140, 40),
	water = Color3.fromRGB(120, 200, 255),
	light = Color3.fromRGB(255, 245, 200),
	storm = Color3.fromRGB(180, 195, 255),
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function text(parent: Instance, size: UDim2, pos: UDim2, color: Color3, font: Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.FontFace = font or FONT_BODY
	l.TextScaled = true
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.ZIndex = 22
	l.Text = ""
	l.Parent = parent
	return l
end

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

-- the guns that wear camos, by rarity then name
local function gunList(): { string }
	local out = {}
	for _, id in WeaponConfig.ids() do
		local def = WeaponConfig.get(id) :: any
		if def and not def.FORGED and string.sub(id, 1, 5) ~= "test_" then
			table.insert(out, id)
		end
	end
	table.sort(out, function(a: string, b: string)
		local da, db = WeaponConfig.get(a) :: any, WeaponConfig.get(b) :: any
		return da.displayName < db.displayName
	end)
	return out
end

local function decode(raw: any): { [string]: any }
	if type(raw) ~= "string" then
		return {}
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and type(v) == "table" then v else {}
end

-- setCamera: the menu scene's camera override (D-108 gunsmith view); nil CFrame = back to the menu camera.
function CamoPanel.new(parent: GuiObject, deps: ButtonFx.Deps, onBack: () -> (), setCamera: ((CFrame?) -> ())?): Panel
	local player = Players.LocalPlayer
	local panel = Instance.new("Frame")
	panel.Name = "CamoPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.92)
	panel.Position = HIDDEN
	panel.BackgroundTransparency = 1 -- D-108: the right side shows the 3D gunsmith scene behind the menu
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = parent
	local left = Instance.new("Frame")
	left.Name = "Back"
	left.Size = UDim2.fromScale(0.69, 1)
	left.BackgroundColor3 = Color3.fromRGB(14, 10, 10)
	left.BackgroundTransparency = 0.04
	left.BorderSizePixel = 0
	left.ZIndex = 20
	left.Active = true
	left.Parent = panel
	corner(left, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = MenuConfig.COLOR_BLOOD
	stroke.Thickness = 3
	stroke.Parent = left

	local title =
		text(panel, UDim2.fromScale(0.5, 0.07), UDim2.fromScale(0.03, 0.02), MenuConfig.COLOR_EMBER, FONT_TITLE)
	title.Text = "CAMOS"

	-- gun list
	local guns = Instance.new("ScrollingFrame")
	guns.Name = "Guns"
	guns.BackgroundTransparency = 1
	guns.BorderSizePixel = 0
	guns.Position = UDim2.fromScale(0.02, 0.11)
	guns.Size = UDim2.fromScale(0.2, 0.74)
	guns.CanvasSize = UDim2.new()
	guns.AutomaticCanvasSize = Enum.AutomaticSize.Y
	guns.ScrollBarThickness = 6
	guns.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	guns.ZIndex = 21
	guns.Parent = panel
	local gl = Instance.new("UIListLayout")
	gl.Padding = UDim.new(0, 4)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = guns

	-- camo grid
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromScale(0.24, 0.1)
	grid.Size = UDim2.fromScale(0.44, 0.76)
	grid.ZIndex = 21
	grid.Parent = panel

	-- 3D preview (owner request 2026-12-06: "a 3d preview model you can drag … so people can watch their gun before
	-- they apply the camo"). D-108: shown in the real world (a gunsmith stage far above the menu scene, its own
	-- lights), so particles, trails, glow and lights all show; this frame only catches the drag input.
	local view = Instance.new("Frame")
	view.Name = "Preview"
	view.BackgroundTransparency = 1
	view.Position = UDim2.fromScale(0.7, 0.08)
	view.Size = UDim2.fromScale(0.3, 0.78)
	view.Active = true
	view.ZIndex = 22
	view.Parent = panel
	local viewHint = text(panel, UDim2.fromScale(0.285, 0.025), UDim2.fromScale(0.695, 0.865), MenuConfig.COLOR_ASH)
	viewHint.TextXAlignment = Enum.TextXAlignment.Center
	viewHint.Text = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		then "DRAG TO TURN"
		else "DRAG TO TURN  -  SCROLL TO ZOOM  -  RIGHT STICK"

	-- info bar
	local infoName =
		text(panel, UDim2.fromScale(0.36, 0.045), UDim2.fromScale(0.24, 0.87), MenuConfig.COLOR_FLASH, FONT_TITLE)
	local infoText = text(panel, UDim2.fromScale(0.36, 0.03), UDim2.fromScale(0.24, 0.92), MenuConfig.COLOR_ASH)
	local barBack = Instance.new("Frame")
	barBack.BackgroundColor3 = Color3.fromRGB(40, 30, 28)
	barBack.BorderSizePixel = 0
	barBack.Position = UDim2.fromScale(0.24, 0.955)
	barBack.Size = UDim2.fromScale(0.36, 0.012)
	barBack.ZIndex = 22
	barBack.Parent = panel
	local barFill = Instance.new("Frame")
	barFill.BackgroundColor3 = MenuConfig.COLOR_EMBER
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.ZIndex = 23
	barFill.Parent = barBack

	-- D-116: fixed action bar under the 3D preview (right side), drawn above every panel so EQUIP is never covered
	local actionBar = Instance.new("Frame")
	actionBar.Name = "ActionBar"
	actionBar.AnchorPoint = Vector2.new(0, 1)
	actionBar.Position = UDim2.fromScale(0.705, 1)
	actionBar.Size = UDim2.fromScale(0.295, 0.095)
	actionBar.BackgroundColor3 = Color3.fromRGB(8, 3, 3)
	actionBar.BackgroundTransparency = 0.12
	actionBar.BorderSizePixel = 0
	actionBar.ZIndex = 24
	actionBar.Parent = panel
	corner(actionBar, 10)
	UiGlow.add(
		panel,
		UDim2.fromScale(0.85, 0.45),
		UDim2.fromScale(0.34, 0.6),
		Color3.fromRGB(255, 90, 30),
		0.22,
		19,
		true
	)
	local function onTop(b: GuiObject)
		b.ZIndex = 25
		for _, d in b:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 26
			end
		end
	end
	local equip = ButtonFx.create(panel, "EQUIP", UDim2.fromScale(0.1, 0.065), 1, deps)
	equip:SetAttribute("Primary", true)
	equip.AnchorPoint = Vector2.new(0, 1)
	equip.Position = UDim2.fromScale(0.715, 0.985)
	local auto = ButtonFx.create(panel, "AUTO", UDim2.fromScale(0.08, 0.065), 2, deps)
	auto.AnchorPoint = Vector2.new(0, 1)
	auto.Position = UDim2.fromScale(0.825, 0.985)
	local none = ButtonFx.create(panel, "NONE", UDim2.fromScale(0.075, 0.065), 3, deps)
	none.AnchorPoint = Vector2.new(0, 1)
	none.Position = UDim2.fromScale(0.915, 0.985)
	for _, b in { equip, auto, none } do
		onTop(b)
	end
	local back = ButtonFx.create(panel, "BACK", UDim2.fromScale(0.1, 0.065), 4, deps)
	back.AnchorPoint = Vector2.new(1, 0)
	back.Position = UDim2.fromScale(0.98, 0.02)

	------------------------------------------------------------------------------------------------ state
	local gunIds = gunList()
	local selectedGun = gunIds[1] or ""
	local selectedCamo = 1
	local progress: { [string]: any } = {}
	local swatches: { [number]: { button: TextButton, stroke: UIStroke, lock: TextLabel, grad: UIGradient } } = {}
	local gunButtons: { [string]: TextButton } = {}
	-- 2026-12-06 (owner: "make it preview in the attachment section so user can see before unlocking"): the attachment
	-- picked in the ATTACHMENTS tab is shown on the preview gun, locked or not (it replaces the one in its slot).
	local previewAttach: string? = nil
	local updateMain: () -> () = function() end -- D-119 SET AS MAIN label (set below, after the tabs)

	-- preview state (D-108 gunsmith stage)
	local STAGE = Vector3.new(0, 2500, 0)
	local stage: Folder? = nil
	local previewModel: Model? = nil
	local previewKey = ""
	local centerToPivot = CFrame.new()
	local previewSize = 3
	local yaw, pitch, zoom = math.rad(-30), math.rad(10), 1
	local dragging = false
	local lastDrag = Vector2.zero
	local lastTouch = 0
	local stick = Vector2.zero

	local function stagePart(name: string, size: Vector3, color: Color3, material: Enum.Material, at: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.CFrame = at
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = stage
		return p
	end

	local function buildStage()
		if stage and stage.Parent then
			return
		end
		local f = Instance.new("Folder")
		f.Name = "SoB_Gunsmith"
		f.Parent = Workspace
		stage = f
		-- a dark room: back wall, floor with a blood-red rim light, warm key light, red rim lights
		stagePart(
			"Wall",
			Vector3.new(2, 40, 60),
			Color3.fromRGB(16, 10, 10),
			Enum.Material.Concrete,
			CFrame.new(STAGE + Vector3.new(-14, 0, 0))
		)
		stagePart(
			"Floor",
			Vector3.new(60, 1, 60),
			Color3.fromRGB(12, 8, 8),
			Enum.Material.Slate,
			CFrame.new(STAGE + Vector3.new(0, -4, 0))
		)
		local ring = stagePart(
			"Ring",
			Vector3.new(0.2, 7, 7),
			Color3.fromRGB(200, 20, 12),
			Enum.Material.Neon,
			CFrame.new(STAGE + Vector3.new(0, -3.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
		)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.5
		local key = stagePart(
			"Key",
			Vector3.new(0.2, 0.2, 0.2),
			Color3.new(),
			Enum.Material.SmoothPlastic,
			CFrame.lookAt(STAGE + Vector3.new(8, 7, 5), STAGE)
		)
		key.Transparency = 1
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = 50
		spot.Range = 30
		spot.Brightness = 6
		spot.Color = Color3.fromRGB(255, 236, 214)
		spot.Shadows = true
		spot.Parent = key
		for i, at in { Vector3.new(-6, 3, 7), Vector3.new(-6, 3, -7) } do
			local rim = stagePart(
				"Rim" .. i,
				Vector3.new(0.2, 0.2, 0.2),
				Color3.new(),
				Enum.Material.SmoothPlastic,
				CFrame.new(STAGE + at)
			)
			rim.Transparency = 1
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 40, 30)
			l.Range = 14
			l.Brightness = 3
			l.Parent = rim
		end
		local fill = stagePart(
			"Fill",
			Vector3.new(0.2, 0.2, 0.2),
			Color3.new(),
			Enum.Material.SmoothPlastic,
			CFrame.new(STAGE + Vector3.new(6, 1, 0))
		)
		fill.Transparency = 1
		local fl = Instance.new("PointLight")
		fl.Color = Color3.fromRGB(200, 210, 255)
		fl.Range = 12
		fl.Brightness = 1.2
		fl.Parent = fill
	end

	local function destroyStage()
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		previewKey = ""
		if stage then
			stage:Destroy()
			stage = nil
		end
		if setCamera then
			setCamera(nil)
		end
	end

	local function buildPreview()
		buildStage()
		local kit = WeaponKits.kitOf(player, selectedGun) -- D-110 attachments on the preview
		local pa = previewAttach and AttachmentConfig.logic.get(previewAttach)
		if pa and not table.find(kit, pa.id) then
			local shown = {}
			for _, k in kit do
				local b = AttachmentConfig.logic.get(k)
				if b and b.slot ~= pa.slot then
					table.insert(shown, k)
				end
			end
			table.insert(shown, pa.id)
			kit = shown
		end
		local key = selectedGun .. "#" .. selectedCamo .. "#" .. table.concat(kit, ",")
		if key == previewKey and previewModel and previewModel.Parent then
			return
		end
		previewKey = key
		if previewModel then
			previewModel:Destroy()
			previewModel = nil
		end
		local ok, model = pcall(WeaponModels.build, selectedGun)
		if not ok or typeof(model) ~= "Instance" then
			return
		end
		local m = model :: Model
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		if selectedCamo > 0 then
			CamoPaint.apply(m, selectedCamo)
		end
		WeaponKits.addVisuals(m, kit)
		m:PivotTo(CFrame.new())
		local box, size = m:GetBoundingBox()
		centerToPivot = box:Inverse() * m:GetPivot()
		previewSize = math.max(size.X, size.Y, size.Z, 0.5)
		m:PivotTo(CFrame.new(STAGE) * centerToPivot)
		m.Parent = stage -- in the world: CamoFx animates it like any gun
		previewModel = m
	end

	local function stepPreview(dt: number)
		local m = previewModel
		if m == nil then
			return
		end
		yaw += stick.X * dt * 2.5
		pitch = math.clamp(pitch - stick.Y * dt * 2, math.rad(-70), math.rad(70))
		if not dragging and os.clock() - lastTouch > 2.5 and stick.Magnitude < 0.1 then
			yaw += dt * math.rad(18) -- slow turntable when nobody touches it
		end
		m:PivotTo(CFrame.new(STAGE) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * centerToPivot)
		-- Aim the camera so the gun lands on the centre of the Preview frame (the clear area right of the camo list),
		-- whatever the screen shape or FOV, and back off far enough that the whole gun fits inside that frame
		-- (owner bug 2026-12-06: the gun sat behind the camo menu with a fixed 17 degree turn).
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
		local tanV = math.tan(math.rad((if cam then cam.FieldOfView else 70) / 2))
		local tanH = tanV * vp.X / math.max(vp.Y, 1)
		local c = view.AbsolutePosition + view.AbsoluteSize / 2 -- the menu ScreenGui ignores the top inset
		local nx = math.clamp(c.X / math.max(vp.X, 1) * 2 - 1, -0.95, 0.95)
		local ny = math.clamp(c.Y / math.max(vp.Y, 1) * 2 - 1, -0.95, 0.95)
		local frameTan = math.max(tanH * view.AbsoluteSize.X / math.max(vp.X, 1), 0.05)
		-- 0.95: margin, the near end of the turning gun swings toward the camera
		local dist = math.max(previewSize * 0.95 / frameTan, previewSize * 1.2) / zoom
		local eye = STAGE + Vector3.new(dist, dist * 0.15, 0)
		if setCamera then
			setCamera(
				CFrame.lookAt(eye, STAGE)
					* CFrame.Angles(0, math.atan(nx * tanH), 0)
					* CFrame.Angles(math.atan(ny * tanV), 0, 0)
			)
		end
	end

	local function stats(): CamoConfig.Stats
		local s = progress[selectedGun]
		return if type(s) == "table" then s else {}
	end

	local function sendEquip(index: number)
		local r = ReplicatedStorage:FindFirstChild("CamoEquip")
		if r and r:IsA("RemoteEvent") then
			r:FireServer(selectedGun, index)
		end
	end

	local kitMode = "camos" -- D-110: mirrors `mode` below (refresh is defined before the tab code)
	local refreshKitHook: (() -> ())? = nil
	local function refresh()
		progress = decode(player:GetAttribute(CamoConfig.PROGRESS_ATTRIBUTE))
		local st = stats()
		local worn = L.worn(st, isOwner())
		for i, sw in swatches do
			local open = camoOpen(st, i)
			sw.lock.Visible = not open
			if not open then
				local have, need = L.progress(st, i)
				sw.lock.Text = string.format("%d/%d", have, need)
			end
			sw.stroke.Color = if i == worn
				then MenuConfig.COLOR_EMBER
				elseif i == selectedCamo then MenuConfig.COLOR_FLASH
				else Color3.fromRGB(40, 30, 30)
			sw.stroke.Thickness = if i == worn or i == selectedCamo then 3 else 1
		end
		for id, b in gunButtons do
			local s = progress[id]
			local count = if isOwner() then #CamoConfig.CAMOS else 0
			if type(s) == "table" and not isOwner() then
				for i = 1, #CamoConfig.CAMOS do
					if camoOpen(s, i) then
						count += 1
					end
				end
			end
			local def = WeaponConfig.get(id) :: any
			b.Text = string.format("%s  %d/%d", def.displayName, count, #CamoConfig.CAMOS)
			b.BackgroundColor3 = if id == selectedGun then MenuConfig.COLOR_BLOOD else Color3.fromRGB(28, 22, 22)
		end
		local camo = CamoConfig.CAMOS[selectedCamo]
		if camo then
			local have, need, challenge = L.progress(st, selectedCamo)
			local open = camoOpen(st, selectedCamo)
			infoName.Text = string.upper(camo.name) .. (if worn == selectedCamo then "  (WORN)" else "")
			infoName.TextColor3 = if camo.mastery then MASTERY_COLOR[camo.mastery] else MenuConfig.COLOR_FLASH
			infoText.Text = if open
				then challenge .. "  -  UNLOCKED"
				else string.format("%s  (%d/%d)", challenge, have, need)
			barFill.Size = UDim2.fromScale(if need > 0 then math.clamp(have / need, 0, 1) else 1, 1)
			equip.Visible = open and kitMode ~= "kits"
		end
		if refreshKitHook then
			refreshKitHook()
		end
	end

	-- build the gun buttons
	for order, id in gunIds do
		local def = WeaponConfig.get(id) :: any
		local b = Instance.new("TextButton")
		b.Name = id
		b.LayoutOrder = order
		b.Size = UDim2.new(1, -8, 0, 34)
		b.BackgroundColor3 = Color3.fromRGB(28, 22, 22)
		b.BorderSizePixel = 0
		b.AutoButtonColor = true
		b.FontFace = FONT_BODY
		b.TextScaled = true
		b.TextColor3 = MenuConfig.COLOR_ASH
		b.Text = def.displayName
		b.ZIndex = 22
		corner(b, 6)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = b
		b.Parent = guns
		gunButtons[id] = b
		b.Activated:Connect(function()
			selectedGun = id
			previewAttach = nil
			updateMain()
			refresh()
			buildPreview()
		end)
	end

	-- build the swatches: 6 rows of 9, then the mastery row
	local rows = #CamoConfig.TRACKS + 2 -- + mastery row + elemental row (2026-12-06)
	local rowH = 1 / rows
	local function swatch(index: number, x: number, y: number, w: number, h: number)
		local camo = CamoConfig.CAMOS[index]
		local b = Instance.new("TextButton")
		b.Name = "Camo" .. index
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Position = UDim2.fromScale(x, y)
		b.Size = UDim2.fromScale(w, h)
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.ZIndex = 22
		corner(b, 6)
		local grad = Instance.new("UIGradient")
		local c1 = rgb(camo.color)
		local c2 = if camo.color2 then rgb(camo.color2) else c1:Lerp(Color3.new(0, 0, 0), 0.35)
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, c1),
			ColorSequenceKeypoint.new(0.5, c2),
			ColorSequenceKeypoint.new(1, c1),
		})
		grad.Rotation = 35
		grad.Parent = b
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = b
		local lock = Instance.new("TextLabel")
		lock.Size = UDim2.fromScale(1, 1)
		lock.BackgroundColor3 = Color3.new(0, 0, 0)
		lock.BackgroundTransparency = 0.45
		lock.TextColor3 = MenuConfig.COLOR_ASH
		lock.FontFace = FONT_BODY
		lock.TextScaled = true
		lock.ZIndex = 23
		corner(lock, 6)
		local lp = Instance.new("UIPadding")
		lp.PaddingTop = UDim.new(0.25, 0)
		lp.PaddingBottom = UDim.new(0.25, 0)
		lp.Parent = lock
		lock.Parent = b
		b.Parent = grid
		swatches[index] = { button = b, stroke = st, lock = lock, grad = grad }
		b.Activated:Connect(function()
			selectedCamo = index
			refresh()
			buildPreview()
		end)
	end
	for t, track in CamoConfig.TRACKS do
		local y = (t - 1) * rowH
		local head = text(grid, UDim2.fromScale(1, rowH * 0.28), UDim2.fromScale(0, y), MenuConfig.COLOR_ASH)
		head.Text = string.format("%s  -  %s", string.upper(track.name), track.text)
		for i = 1, #track.steps do
			local index = (t - 1) * #track.steps + i
			swatch(index, (i - 1) / 9 + 0.004, y + rowH * 0.3, 1 / 9 - 0.008, rowH * 0.66)
		end
	end
	do
		local y = (rows - 2) * rowH
		local head = text(grid, UDim2.fromScale(1, rowH * 0.28), UDim2.fromScale(0, y), MenuConfig.COLOR_EMBER)
		head.Text = "MASTERY  -  each one unlocks the next   |   GOAT: Soul Seals + rank 60"
		local order = { CamoConfig.SILVER, CamoConfig.GOLD, CamoConfig.ULTRA, CamoConfig.DEVIL, CamoConfig.GOAT }
		for i, index in order do
			swatch(index, (i - 1) / 5 + 0.006, y + rowH * 0.3, 1 / 5 - 0.012, rowH * 0.66)
			local name = text(
				swatches[index].button,
				UDim2.fromScale(0.9, 0.4),
				UDim2.fromScale(0.05, 0.05),
				MASTERY_COLOR[CamoConfig.CAMOS[index].mastery :: string]
			)
			name.Text = string.upper(CamoConfig.CAMOS[index].name)
			name.TextStrokeTransparency = 0.3
			name.ZIndex = 24
		end
	end
	do -- 2026-12-06 elemental camos: void, fire, water, light, storm
		local y = (rows - 1) * rowH
		local head = text(grid, UDim2.fromScale(1, rowH * 0.28), UDim2.fromScale(0, y), MenuConfig.COLOR_EMBER)
		head.Text = "ELEMENTAL  -  after Devil, each one unlocks the next"
		for i, index in CamoConfig.ELEMENTS do
			swatch(index, (i - 1) / 5 + 0.006, y + rowH * 0.3, 1 / 5 - 0.012, rowH * 0.66)
			local name = text(
				swatches[index].button,
				UDim2.fromScale(0.9, 0.4),
				UDim2.fromScale(0.05, 0.05),
				MASTERY_COLOR[CamoConfig.CAMOS[index].mastery :: string]
			)
			name.Text = string.upper(CamoConfig.CAMOS[index].name)
			name.TextStrokeTransparency = 0.3
			name.ZIndex = 24
		end
	end

	------------------------------------------------------------------------------------------------ D-110 attachments
	-- Two tabs: CAMOS (the grid above) and ATTACHMENTS (this frame, same place). One row per slot; a button per
	-- attachment that fits the gun: click to put on / take off (KitEquip remote; the server re-checks everything).
	local AC, AL = AttachmentConfig.config, AttachmentConfig.logic
	local function gunKills(): number
		if isOwner() then
			return math.huge
		end
		local st = stats()
		return if type(st.k) == "number" then st.k else 0
	end
	-- the action button for the picked attachment: EQUIP / REMOVE / LOCKED (kills) / KIT FULL
	local kitAct = ButtonFx.create(panel, "EQUIP", UDim2.fromScale(0.2, 0.065), 5, deps)
	kitAct.AnchorPoint = Vector2.new(0, 1)
	kitAct.Position = UDim2.fromScale(0.715, 0.985)
	kitAct.Size = UDim2.fromScale(0.275, 0.065)
	kitAct:SetAttribute("Primary", true)
	onTop(kitAct)
	kitAct.Visible = false
	kitAct.Name = "KitActionButton"
	local kitActState = "none" -- "equip" | "remove" | "locked" | "full" | "none"
	local MOD_NAMES: { [string]: string } = {
		SPREAD_ADS = "aim spread",
		SPREAD_HIP = "hip spread",
		SPREAD_MOVE = "moving spread",
		SPREAD_BLOOM_PER_SHOT = "spread per shot",
		ADS_FOV = "zoom view",
		ADS_TIME = "aim time",
		RECOIL = "recoil",
		RECOIL_ADS_MULT = "aimed recoil",
		FALLOFF_START = "full-damage range",
		FALLOFF_END = "damage range",
		MAX_RANGE = "max range",
		RPM = "fire rate",
		MAG_SIZE = "mag size",
		RELOAD_TIME = "reload time",
		RELOAD_EMPTY_TIME = "",
		RESERVE_MAX = "spare ammo",
		SPRINT_OUT_TIME = "sprint-out time",
		VM_SWAY_GAIN = "sway",
		PELLET_SPREAD = "pellet spread",
	}
	local function modsText(a: AttachmentConfig.Attachment): string
		local parts = {}
		for field, m in a.mods do
			local n = MOD_NAMES[field]
			if n and n ~= "" then
				local pct = math.round((m - 1) * 100)
				table.insert(parts, string.format("%s%d%% %s", if pct >= 0 then "+" else "", pct, n))
			end
		end
		table.sort(parts)
		return table.concat(parts, ",  ")
	end

	local mode = "camos"
	local tabCamos = ButtonFx.create(panel, "CAMOS", UDim2.fromScale(0.11, 0.055), 5, deps)
	tabCamos.Position = UDim2.fromScale(0.24, 0.025)
	local tabKits = ButtonFx.create(panel, "ATTACHMENTS", UDim2.fromScale(0.16, 0.055), 6, deps)
	tabKits.Position = UDim2.fromScale(0.36, 0.025)
	-- D-119 MAIN GUN: the gun shown on HOME / PROFILE / the lineup, and your Versus starting gun when allowed
	local setMain = ButtonFx.create(panel, "SET AS MAIN", UDim2.fromScale(0.14, 0.055), 7, deps)
	setMain.Position = UDim2.fromScale(0.53, 0.025)
	updateMain = function()
		local isMain = player:GetAttribute("MainGun") == selectedGun
		setMain.Text = if isMain then "★ MAIN GUN" else "SET AS MAIN"
		setMain.TextColor3 = if isMain then MenuConfig.COLOR_EMBER else MenuConfig.COLOR_ASH
	end
	setMain.Activated:Connect(function()
		local folder = ReplicatedStorage:FindFirstChild("CosmeticsRemotes")
		local remote = folder and folder:FindFirstChild("SetMainGun")
		if remote and remote:IsA("RemoteEvent") and selectedGun ~= "" then
			remote:FireServer(selectedGun) -- the server checks it is a real base gun
		end
	end)
	player:GetAttributeChangedSignal("MainGun"):Connect(updateMain)
	updateMain()
	for _, t in { tabCamos, tabKits, setMain } do -- above the panel background
		t.ZIndex = 22
		for _, d in t:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 23
			end
		end
	end
	title.Text = "GUNSMITH"
	title.Size = UDim2.fromScale(0.2, 0.07)

	local kitFrame = Instance.new("Frame")
	kitFrame.Name = "Kit"
	kitFrame.BackgroundTransparency = 1
	kitFrame.Position = UDim2.fromScale(0.24, 0.1)
	kitFrame.Size = UDim2.fromScale(0.44, 0.88)
	kitFrame.Visible = false
	kitFrame.ZIndex = 21
	kitFrame.Parent = panel
	local kitHead = text(kitFrame, UDim2.fromScale(1, 0.045), UDim2.fromScale(0, 0), MenuConfig.COLOR_FLASH, FONT_TITLE)
	local kitInfoName =
		text(kitFrame, UDim2.fromScale(1, 0.045), UDim2.fromScale(0, 0.86), MenuConfig.COLOR_EMBER, FONT_TITLE)
	local kitInfo = text(kitFrame, UDim2.fromScale(1, 0.075), UDim2.fromScale(0, 0.91), MenuConfig.COLOR_ASH)
	kitInfo.TextWrapped = true
	local slotRows: { [string]: Frame } = {}
	local kitButtons: { [string]: { b: TextButton, name: TextLabel, sub: TextLabel, stroke: UIStroke } } = {}
	for i, slot in AC.SLOTS do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromScale(0, 0.06 + (i - 1) * 0.133)
		row.Size = UDim2.fromScale(1, 0.12)
		row.ZIndex = 21
		row.Parent = kitFrame
		slotRows[slot] = row
		local l = text(row, UDim2.fromScale(0.19, 0.35), UDim2.fromScale(0, 0.32), MenuConfig.COLOR_ASH)
		l.Text = AC.SLOT_NAMES[slot]
	end
	local slotCount: { [string]: number } = {}
	for _, a in AC.LIST do
		local row = slotRows[a.slot]
		local n = (slotCount[a.slot] or 0) + 1
		slotCount[a.slot] = n
		local b = Instance.new("TextButton")
		b.Name = a.id
		b.Text = ""
		b.AutoButtonColor = true
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Color3.fromRGB(30, 22, 22)
		b.Position = UDim2.fromScale(0.2 + (n - 1) * 0.27, 0.04)
		b.Size = UDim2.fromScale(0.26, 0.92)
		b.ZIndex = 22
		corner(b, 6)
		local kStroke = Instance.new("UIStroke")
		kStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		kStroke.Thickness = 1
		kStroke.Color = Color3.fromRGB(60, 40, 40)
		kStroke.Parent = b
		local name = text(b, UDim2.fromScale(0.9, 0.42), UDim2.fromScale(0.05, 0.08), MenuConfig.COLOR_FLASH)
		name.Text = a.name
		name.ZIndex = 23
		local sub = text(b, UDim2.fromScale(0.9, 0.32), UDim2.fromScale(0.05, 0.58), MenuConfig.COLOR_ASH)
		sub.ZIndex = 23
		b.Parent = row
		kitButtons[a.id] = { b = b, name = name, sub = sub, stroke = kStroke }
		b.Activated:Connect(function()
			-- pick = preview it on the gun (locked or not); the action button below equips / removes it
			previewAttach = a.id
			if refreshKitHook then
				refreshKitHook()
			end
			buildPreview()
		end)
	end

	local function refreshKit()
		local def = WeaponConfig.get(selectedGun) :: any
		local kit = WeaponKits.kitOf(player, selectedGun)
		local kills = gunKills()
		local takes = AL.takesKits(def)
		kitHead.Text = if takes
			then string.format(
				"%s KIT  %d/%d   -   %d kills with it",
				string.upper(def.displayName),
				#kit,
				AC.MAX_PER_GUN,
				if type(stats().k) == "number" then stats().k else 0
			) .. (if isOwner() then "  (OWNER: ALL OPEN)" else "")
			else string.upper(def.displayName) .. " TAKES NO ATTACHMENTS"
		for _, row in slotRows do
			row.Visible = takes
		end
		-- hide attachments that do not fit this gun; pack the rest to the left of their row
		local shown: { [string]: number } = {}
		local perSlot: { [string]: number } = {} -- buttons in each row: 4 in a row get narrower
		for _, a in AC.LIST do
			if takes and AL.fits(a, def) then
				perSlot[a.slot] = (perSlot[a.slot] or 0) + 1
			end
		end
		for _, a in AC.LIST do
			local kb = kitButtons[a.id]
			local fits = takes and AL.fits(a, def)
			kb.b.Visible = fits
			if fits then
				local n = (shown[a.slot] or 0) + 1
				shown[a.slot] = n
				local w = math.min(0.27, 0.8 / math.max(perSlot[a.slot] or 1, 1))
				kb.b.Position = UDim2.fromScale(0.2 + (n - 1) * w, 0.04)
				kb.b.Size = UDim2.fromScale(w - 0.01, 0.92)
				local on = table.find(kit, a.id) ~= nil
				local open = kills >= a.kills
				local picked = previewAttach == a.id
				kb.sub.Text = if on
					then "EQUIPPED"
					elseif open then "Unlocked"
					else string.format("LOCKED %d/%d kills", kills, a.kills)
				kb.sub.TextColor3 = if on then MenuConfig.COLOR_EMBER else MenuConfig.COLOR_ASH
				kb.name.TextTransparency = if open then 0 else 0.45
				kb.stroke.Color = if picked
					then MenuConfig.COLOR_FLASH
					elseif on then MenuConfig.COLOR_EMBER
					else Color3.fromRGB(60, 40, 40)
				kb.stroke.Thickness = if on or picked then 3 else 1
				kb.b.BackgroundColor3 = if on then Color3.fromRGB(70, 22, 16) else Color3.fromRGB(30, 22, 22)
			end
		end
		-- the picked attachment: info + action button
		local pa = previewAttach and AL.get(previewAttach)
		if pa and takes and AL.fits(pa, def) then
			kitInfoName.Text = string.upper(pa.name) .. "  -  " .. AC.SLOT_NAMES[pa.slot]
			kitInfo.Text = pa.blurb .. "   (" .. modsText(pa) .. ")"
			local on = table.find(kit, pa.id) ~= nil
			local sameSlot = false
			for _, k in kit do
				local b = AL.get(k)
				if b and b.slot == pa.slot then
					sameSlot = true
				end
			end
			if on then
				kitActState, kitAct.Text = "remove", "REMOVE"
			elseif kills < pa.kills then
				kitActState, kitAct.Text = "locked", string.format("LOCKED  %d/%d KILLS", kills, pa.kills)
			elseif #kit >= AC.MAX_PER_GUN and not sameSlot then
				kitActState, kitAct.Text = "full", string.format("KIT FULL %d/%d", #kit, AC.MAX_PER_GUN)
			else
				kitActState, kitAct.Text = "equip", if sameSlot then "SWAP IN" else "EQUIP"
			end
			kitAct.Visible = true
			kitAct.TextTransparency = if kitActState == "locked" or kitActState == "full" then 0.4 else 0
		else
			kitActState = "none"
			kitAct.Visible = false
		end
	end
	kitAct.Activated:Connect(function()
		local id = previewAttach
		if id == nil or (kitActState ~= "equip" and kitActState ~= "remove") then
			return
		end
		local r = ReplicatedStorage:FindFirstChild(AC.REMOTE)
		if r and r:IsA("RemoteEvent") then
			r:FireServer(selectedGun, id, kitActState == "equip")
		end
	end)

	refreshKitHook = function()
		if mode == "kits" then
			refreshKit()
		end
	end
	local function setMode(m: string)
		mode = m
		kitMode = m
		local kits = m == "kits"
		kitFrame.Visible = kits
		grid.Visible = not kits
		for _, g in { infoName, infoText, barBack } :: { GuiObject } do
			g.Visible = not kits
		end
		auto.Visible = not kits
		none.Visible = not kits
		tabCamos.BackgroundColor3 = if kits then Color3.fromRGB(28, 22, 22) else MenuConfig.COLOR_BLOOD
		tabKits.BackgroundColor3 = if kits then MenuConfig.COLOR_BLOOD else Color3.fromRGB(28, 22, 22)
		if not kits then
			kitAct.Visible = false
			if previewAttach then
				previewAttach = nil
				buildPreview()
			end
		end
		if kits then
			equip.Visible = false
			kitInfoName.Text = ""
			kitInfo.Text = "Kills with a gun unlock its attachments. Up to "
				.. AC.MAX_PER_GUN
				.. " per gun, one per slot. Pick one to see it on the gun, then EQUIP. Your kit is on the gun whenever you get it."
			refreshKit()
		else
			refresh()
		end
	end
	tabCamos.Activated:Connect(function()
		setMode("camos")
	end)
	tabKits.Activated:Connect(function()
		setMode("kits")
	end)

	------------------------------------------------------------------------------------------------ animation
	local anim: RBXScriptConnection? = nil
	local function animate(dt: number)
		stepPreview(dt)
		local t = os.clock()
		for _, index in { CamoConfig.SILVER, CamoConfig.GOLD } do
			local g = swatches[index].grad
			g.Offset = Vector2.new(((t * 0.6) % 2) - 1, 0)
			local base = rgb(CamoConfig.CAMOS[index].color)
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, base:Lerp(Color3.new(0, 0, 0), 0.3)),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, base:Lerp(Color3.new(0, 0, 0), 0.3)),
			})
		end
		local u = swatches[CamoConfig.ULTRA].grad
		local h = 0.62 + 0.14 * (1 + math.sin(t * 0.9))
		u.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(h % 1, 0.9, 0.25)),
			ColorSequenceKeypoint.new(0.5, Color3.fromHSV((h + 0.12) % 1, 0.8, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV((h + 0.25) % 1, 0.9, 0.3)),
		})
		u.Rotation = (t * 25) % 360
		local d = swatches[CamoConfig.DEVIL].grad
		local beat = t % 1.1
		local pulse = math.max(0, 1 - math.abs(beat - 0.1) / 0.1) + 0.6 * math.max(0, 1 - math.abs(beat - 0.35) / 0.1)
		d.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 2, 2)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 0, 0):Lerp(Color3.fromRGB(255, 30, 10), pulse * 0.8)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 2, 2)),
		})
	end

	------------------------------------------------------------------------------------------------ open / close
	local connections: { RBXScriptConnection } = {}
	local isOpen = false
	local slide: Tween? = nil
	local function slideTo(target: UDim2, style: Enum.EasingDirection): Tween
		if slide then
			slide:Cancel()
		end
		local tw = TweenService:Create(
			panel,
			TweenInfo.new(MenuConfig.PANEL_SLIDE_TIME, Enum.EasingStyle.Back, style),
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
		panel.Visible = true
		refresh()
		-- start on the camo this gun wears
		local worn = L.worn(stats(), isOwner())
		if worn > 0 then
			selectedCamo = worn
			refresh()
		end
		buildPreview()
		slideTo(SHOWN, Enum.EasingDirection.Out)
		if anim == nil then
			anim = RunService.RenderStepped:Connect(animate)
		end
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = gunButtons[selectedGun] or back
		end
	end
	function api.close()
		if not isOpen then
			return
		end
		isOpen = false
		local a = anim
		if a then
			a:Disconnect()
			anim = nil
		end
		destroyStage()
		local tw = slideTo(HIDDEN, Enum.EasingDirection.In)
		tw.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed and not isOpen then
				panel.Visible = false
			end
		end)
	end
	table.insert(connections, back.Activated:Connect(onBack))
	-- preview: drag (mouse / finger) turns, the wheel zooms, the right stick turns
	table.insert(
		connections,
		view.InputBegan:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = true
				lastDrag = Vector2.new(input.Position.X, input.Position.Y)
				lastTouch = os.clock()
			end
		end)
	)
	table.insert(
		connections,
		view.InputChanged:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				zoom = math.clamp(zoom * (1 + 0.12 * input.Position.Z), 0.6, 2.6)
				lastTouch = os.clock()
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if not isOpen then
				return
			end
			if input.KeyCode == Enum.KeyCode.Thumbstick2 then
				local v = Vector2.new(input.Position.X, input.Position.Y)
				stick = if v.Magnitude > 0.15 then v else Vector2.zero
				lastTouch = os.clock()
			elseif
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				local d = p - lastDrag
				lastDrag = p
				yaw += math.rad(d.X * 0.5)
				pitch = math.clamp(pitch + math.rad(d.Y * 0.4), math.rad(-70), math.rad(70))
				lastTouch = os.clock()
			end
		end)
	)
	table.insert(
		connections,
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
		connections,
		equip.Activated:Connect(function()
			if camoOpen(stats(), selectedCamo) then
				sendEquip(selectedCamo)
			end
		end)
	)
	table.insert(
		connections,
		auto.Activated:Connect(function()
			sendEquip(0)
		end)
	)
	table.insert(
		connections,
		none.Activated:Connect(function()
			sendEquip(-1)
		end)
	)
	table.insert(
		connections,
		player:GetAttributeChangedSignal(CamoConfig.PROGRESS_ATTRIBUTE):Connect(function()
			if isOpen then
				refresh()
			end
		end)
	)
	table.insert(
		connections,
		player:GetAttributeChangedSignal(AttachmentConfig.config.ATTRIBUTE):Connect(function()
			if isOpen then
				refresh()
				buildPreview() -- D-110: show the new attachment on the gun
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if isOpen and input.KeyCode == Enum.KeyCode.ButtonB then
				onBack()
			end
		end)
	)
	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		local a = anim
		if a then
			a:Disconnect()
		end
		destroyStage()
		if slide then
			slide:Cancel()
		end
		panel:Destroy()
	end
	return api
end

return CamoPanel
