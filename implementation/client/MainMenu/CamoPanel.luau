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
local GunStats = require(Shared:WaitForChild("GunStats")) -- D-121 gunsmith stat bars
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
	satan = Color3.fromRGB(255, 30, 20), -- D-140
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
-- D-138: the gun list is grouped by class, in this order (an unknown class goes last).
local CLASSES = { "pistol", "smg", "rifle", "shotgun", "marksman", "lmg", "heavy", "launcher", "energy", "melee" }
local function classOrder(class: string): number
	return table.find(CLASSES, class) or #CLASSES + 1
end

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
		local ca, cb = classOrder(da.CLASS), classOrder(db.CLASS)
		if ca ~= cb then
			return ca < cb
		end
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
	-- D-138: the whole screen on a phone
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	panel.Size = if phone then UDim2.fromScale(1, 1) else UDim2.fromScale(0.9, 0.92)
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
	-- D-121 gunsmith hooks (set below, in the ATTACHMENTS section)
	local afterPreview: (Model) -> () = function(_m: Model) end -- finds the slot sockets on a new preview gun
	local focusPoint: () -> Vector3? = function(): Vector3?
		return nil
	end -- the focused slot's socket (the camera moves to it)
	local kitsFrame: () -> () = function() end -- per-frame threads
	local turntable = true -- the slow spin (off in the ATTACHMENTS tab: the gun stays side-on under its cards)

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
	local camAt, camDist = STAGE, 10 -- D-121: the camera's look point and distance, eased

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
		WeaponKits.addVisuals(m, kit)
		if selectedCamo > 0 then
			CamoPaint.apply(m, selectedCamo)
		end
		m:PivotTo(CFrame.new())
		local box, size = m:GetBoundingBox()
		centerToPivot = box:Inverse() * m:GetPivot()
		previewSize = math.max(size.X, size.Y, size.Z, 0.5)
		m:PivotTo(CFrame.new(STAGE) * centerToPivot)
		m.Parent = stage -- in the world: CamoFx animates it like any gun
		previewModel = m
		afterPreview(m)
	end

	local function stepPreview(dt: number)
		local m = previewModel
		if m == nil then
			return
		end
		yaw += stick.X * dt * 2.5
		pitch = math.clamp(pitch - stick.Y * dt * 2, math.rad(-70), math.rad(70))
		if turntable and not dragging and os.clock() - lastTouch > 2.5 and stick.Magnitude < 0.1 then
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
		-- AbsolutePosition leaves out the top inset; the viewport does not (D-121 fix)
		local c = view.AbsolutePosition + view.AbsoluteSize / 2 + GuiService:GetGuiInset()
		local nx = math.clamp(c.X / math.max(vp.X, 1) * 2 - 1, -0.95, 0.95)
		local ny = math.clamp(c.Y / math.max(vp.Y, 1) * 2 - 1, -0.95, 0.95)
		local frameTan = math.max(tanH * view.AbsoluteSize.X / math.max(vp.X, 1), 0.05)
		-- 0.95: margin, the near end of the turning gun swings toward the camera
		local dist = math.max(previewSize * 0.95 / frameTan, previewSize * 1.2) / zoom
		-- D-121: a focused slot pulls the camera in to its socket; both glide there
		local want = focusPoint()
		if want then
			dist = math.max(previewSize * 0.85, 1.6) / zoom
		end
		local k = math.min(dt * 6, 1)
		camAt = camAt:Lerp(want or STAGE, k)
		camDist += (dist - camDist) * k
		local eye = camAt + Vector3.new(camDist, camDist * 0.15, 0)
		if setCamera then
			setCamera(
				CFrame.lookAt(eye, camAt)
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
	local lastClass = ""
	for order, id in gunIds do
		local def = WeaponConfig.get(id) :: any
		if def.CLASS ~= lastClass then
			lastClass = def.CLASS
			local head = text(guns, UDim2.new(1, -8, 0, 20), UDim2.new(), MenuConfig.COLOR_EMBER, FONT_TITLE)
			head.Name = "Class_" .. lastClass
			head.LayoutOrder = order * 2 - 1
			head.Text = string.upper(lastClass)
			head.ZIndex = 22
		end
		local b = Instance.new("TextButton")
		b.Name = id
		b.LayoutOrder = order * 2
		b.Size = UDim2.new(1, -8, 0, if phone then 44 else 34)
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
		head.Text =
			"MASTERY  -  each one unlocks the next   |   GOAT: Soul Seals + rank 60   |   SATAN'S BLOOD: beat the story"
		local order = {
			CamoConfig.SILVER,
			CamoConfig.GOLD,
			CamoConfig.ULTRA,
			CamoConfig.DEVIL,
			CamoConfig.GOAT,
			CamoConfig.SATAN,
		}
		for i, index in order do
			swatch(index, (i - 1) / 6 + 0.005, y + rowH * 0.3, 1 / 6 - 0.01, rowH * 0.66)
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

	------------------------------------------------------------------------------------------------ D-121 gunsmith
	-- Two tabs: CAMOS (the grid above) and ATTACHMENTS. D-121 (owner 2026-12-07: "the layout of the weapons like cod",
	-- research/game-design/gunsmith-layout.md 9.2): OVERVIEW = the gun large in the middle, a card per slot around it,
	-- each tied by a glowing thread to its socket on the gun, a MODS n/5 counter and 8 stat bars. Click a card to FOCUS
	-- that slot: the camera moves to the part, the slot's list opens on the left; picking one tries it on the gun (locked
	-- ones too) and the bars show what it would change (▲ ember / ▼ red, always with a signed %); pros / cons sit under
	-- the gun; the action button equips or removes it (KitEquip remote; the server re-checks everything).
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

	local DIM = Color3.fromRGB(60, 40, 40)
	local PLATE = Color3.fromRGB(16, 9, 8)
	local BAD = Color3.fromRGB(200, 40, 30)
	local focusSlot: string? = nil
	local kitLayer = Instance.new("Frame")
	kitLayer.Name = "Kit"
	kitLayer.BackgroundTransparency = 1
	kitLayer.Size = UDim2.fromScale(1, 1)
	kitLayer.Visible = false
	kitLayer.ZIndex = 21
	kitLayer.Parent = panel
	local function plate(host: Instance, name: string, size: UDim2, pos: UDim2, alpha: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.Size = size
		f.Position = pos
		f.BackgroundColor3 = PLATE
		f.BackgroundTransparency = alpha
		f.BorderSizePixel = 0
		f.ZIndex = 22
		f.Parent = host
		corner(f, 8)
		local st = Instance.new("UIStroke")
		st.Color = MenuConfig.COLOR_BLOOD
		st.Thickness = 1.5
		st.Parent = f
		return f
	end
	local function button(host: Instance, label: string, size: UDim2, pos: UDim2): TextButton
		local b = Instance.new("TextButton")
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(30, 16, 14)
		b.BackgroundTransparency = 0.15
		b.BorderSizePixel = 0
		b.AutoButtonColor = true
		b.FontFace = FONT_BODY
		b.TextScaled = true
		b.TextColor3 = MenuConfig.COLOR_FLASH
		b.Text = label
		b.ZIndex = 24
		b.Parent = host
		corner(b, 6)
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = MenuConfig.COLOR_BLOOD
		st.Thickness = 1.5
		st.Parent = b
		return b
	end
	local function z(g: GuiObject, n: number): GuiObject
		g.ZIndex = n
		return g
	end

	-- header: ◀ gun ▶ (overview) or ◀ ALL SLOTS + slot name (focus); the MODS counter
	local gunPrev = button(kitLayer, "◀", UDim2.fromScale(0.035, 0.055), UDim2.fromScale(0.02, 0.1))
	gunPrev.Name = "GunPrev"
	local gunNext = button(kitLayer, "▶", UDim2.fromScale(0.035, 0.055), UDim2.fromScale(0.3, 0.1))
	gunNext.Name = "GunNext"
	local gunName = z(
		text(kitLayer, UDim2.fromScale(0.235, 0.055), UDim2.fromScale(0.06, 0.1), MenuConfig.COLOR_FLASH, FONT_TITLE),
		23
	) :: TextLabel
	gunName.TextXAlignment = Enum.TextXAlignment.Center
	local allSlots = button(kitLayer, "◀ ALL SLOTS", UDim2.fromScale(0.13, 0.055), UDim2.fromScale(0.02, 0.1))
	allSlots.Name = "AllSlots"
	allSlots.Visible = false
	local focusTitle = z(
		text(kitLayer, UDim2.fromScale(0.36, 0.055), UDim2.fromScale(0.16, 0.1), MenuConfig.COLOR_FLASH, FONT_TITLE),
		23
	) :: TextLabel
	focusTitle.Visible = false
	local modsLabel = z(
		text(kitLayer, UDim2.fromScale(0.22, 0.045), UDim2.fromScale(0.5, 0.105), MenuConfig.COLOR_EMBER, FONT_BODY),
		23
	) :: TextLabel
	modsLabel.TextXAlignment = Enum.TextXAlignment.Right
	local kitHint = z(
		text(kitLayer, UDim2.fromScale(0.66, 0.028), UDim2.fromScale(0.02, 0.965), MenuConfig.COLOR_ASH),
		23
	) :: TextLabel
	kitHint.TextXAlignment = Enum.TextXAlignment.Left

	-- threads + socket markers (under the cards)
	type Thread = { line: Frame, dot: Frame, ring: UIStroke }
	local threads: { [string]: Thread } = {}
	-- slot cards: top row over the gun, bottom row under it (the gun shows side-on, muzzle to the right)
	local CARD_SIZE = Vector2.new(0.125, 0.09)
	local CARD_POS: { [string]: Vector2 } = {
		stock = Vector2.new(0.1, 0.18),
		optic = Vector2.new(0.26, 0.18),
		laser = Vector2.new(0.42, 0.18),
		muzzle = Vector2.new(0.58, 0.18),
		reargrip = Vector2.new(0.04, 0.775),
		magazine = Vector2.new(0.18, 0.775),
		rounds = Vector2.new(0.32, 0.775),
		underbarrel = Vector2.new(0.46, 0.775),
		barrel = Vector2.new(0.6, 0.775),
	}
	type Card = { b: TextButton, slotL: TextLabel, item: TextLabel, stroke: UIStroke }
	local cards: { [string]: Card } = {}
	local openFocus: (string) -> () = function() end
	for _, slot in AC.SLOTS do
		local line = Instance.new("Frame")
		line.Name = "Thread_" .. slot
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = MenuConfig.COLOR_EMBER
		line.BackgroundTransparency = 0.35
		line.ZIndex = 22
		line.Parent = kitLayer
		local dot = Instance.new("Frame")
		dot.Name = "Socket_" .. slot
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(12, 12)
		dot.BackgroundColor3 = Color3.fromRGB(20, 8, 6)
		dot.ZIndex = 23
		dot.Parent = kitLayer
		corner(dot, 6)
		local ring = Instance.new("UIStroke")
		ring.Color = MenuConfig.COLOR_EMBER
		ring.Thickness = 2
		ring.Parent = dot
		threads[slot] = { line = line, dot = dot, ring = ring }

		local p = CARD_POS[slot]
		local b = Instance.new("TextButton")
		b.Name = "Card_" .. slot
		b.Text = ""
		b.Size = UDim2.fromScale(CARD_SIZE.X, CARD_SIZE.Y)
		b.Position = UDim2.fromScale(p.X, p.Y)
		b.BackgroundColor3 = PLATE
		b.BackgroundTransparency = 0.12
		b.BorderSizePixel = 0
		b.AutoButtonColor = true
		b.ZIndex = 24
		b.Parent = kitLayer
		corner(b, 8)
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Thickness = 1.5
		st.Color = DIM
		st.Parent = b
		local sl = z(
			text(b, UDim2.fromScale(0.9, 0.34), UDim2.fromScale(0.05, 0.06), MenuConfig.COLOR_ASH, FONT_BODY),
			25
		) :: TextLabel
		sl.Text = AC.SLOT_NAMES[slot]
		local it = z(
			text(b, UDim2.fromScale(0.9, 0.46), UDim2.fromScale(0.05, 0.46), MenuConfig.COLOR_FLASH, FONT_BODY),
			25
		) :: TextLabel
		cards[slot] = { b = b, slotL = sl, item = it, stroke = st }
		b.Activated:Connect(function()
			openFocus(slot)
		end)
	end

	-- stat bars (right): the gun with its kit; the picked attachment's change as ▲ / ▼ with a signed %
	local statPlate = plate(kitLayer, "Stats", UDim2.fromScale(0.215, 0.56), UDim2.fromScale(0.775, 0.17), 0.15)
	local statTitle = z(
		text(statPlate, UDim2.fromScale(0.9, 0.07), UDim2.fromScale(0.05, 0.02), MenuConfig.COLOR_EMBER, FONT_TITLE),
		23
	) :: TextLabel
	statTitle.Text = "STATS"
	type StatRow = { fill: Frame, gain: Frame, loss: Frame, delta: TextLabel }
	local statRows: { [string]: StatRow } = {}
	for i, k in GunStats.ORDER do
		local y = 0.11 + (i - 1) * 0.108
		local name = z(
			text(statPlate, UDim2.fromScale(0.6, 0.045), UDim2.fromScale(0.05, y), MenuConfig.COLOR_ASH, FONT_BODY),
			23
		) :: TextLabel
		name.Text = GunStats.NAMES[k]
		local delta = z(
			text(statPlate, UDim2.fromScale(0.34, 0.045), UDim2.fromScale(0.61, y), MenuConfig.COLOR_FLASH, FONT_BODY),
			23
		) :: TextLabel
		delta.TextXAlignment = Enum.TextXAlignment.Right
		local track = Instance.new("Frame")
		track.BackgroundColor3 = Color3.fromRGB(40, 28, 26)
		track.BorderSizePixel = 0
		track.Position = UDim2.fromScale(0.05, y + 0.052)
		track.Size = UDim2.fromScale(0.9, 0.028)
		track.ZIndex = 23
		track.Parent = statPlate
		local function bar(color: Color3, zi: number): Frame
			local f = Instance.new("Frame")
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			f.Size = UDim2.fromScale(0, 1)
			f.ZIndex = zi
			f.Parent = track
			return f
		end
		local fill = bar(Color3.fromRGB(235, 220, 205), 24)
		local gain = bar(Color3.fromRGB(255, 170, 40), 24)
		local loss = bar(BAD, 25)
		local hatch = Instance.new("UIGradient") -- a striped (hatched) loss, so it never reads by colour alone
		local keys = {}
		for s = 0, 8 do
			table.insert(keys, NumberSequenceKeypoint.new(s / 8, if s % 2 == 0 then 0 else 0.55))
		end
		hatch.Transparency = NumberSequence.new(keys)
		hatch.Parent = loss
		statRows[k] = { fill = fill, gain = gain, loss = loss, delta = delta }
	end
	local bestScores: GunStats.Scores = {}
	do
		local defs = {}
		for _, id in gunIds do
			local d = WeaponConfig.get(id)
			if d and AL.takesKits(d) then
				table.insert(defs, d)
			end
		end
		bestScores = GunStats.maxOf(defs)
	end

	-- focus view: the slot's list (left) and the picked attachment's pros / cons (under the gun)
	local listPlate = plate(kitLayer, "SlotList", UDim2.fromScale(0.25, 0.7), UDim2.fromScale(0.02, 0.17), 0.1)
	listPlate.Visible = false
	local listHead = z(
		text(listPlate, UDim2.fromScale(0.92, 0.06), UDim2.fromScale(0.04, 0.015), MenuConfig.COLOR_ASH, FONT_BODY),
		23
	) :: TextLabel
	local list = Instance.new("ScrollingFrame")
	list.Name = "Items"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromScale(0.03, 0.09)
	list.Size = UDim2.fromScale(0.94, 0.89)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = MenuConfig.COLOR_BLOOD
	list.ZIndex = 23
	list.Parent = listPlate
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 4)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list
	local proPlate = plate(kitLayer, "ProsCons", UDim2.fromScale(0.44, 0.175), UDim2.fromScale(0.3, 0.7), 0.1)
	proPlate.Visible = false
	local proName = z(
		text(proPlate, UDim2.fromScale(0.94, 0.22), UDim2.fromScale(0.03, 0.04), MenuConfig.COLOR_EMBER, FONT_TITLE),
		23
	) :: TextLabel
	local proBlurb = z(
		text(proPlate, UDim2.fromScale(0.94, 0.17), UDim2.fromScale(0.03, 0.28), MenuConfig.COLOR_ASH),
		23
	) :: TextLabel
	local proGood = z(
		text(proPlate, UDim2.fromScale(0.46, 0.5), UDim2.fromScale(0.03, 0.47), Color3.fromRGB(255, 190, 80)),
		23
	) :: TextLabel
	proGood.TextWrapped = true
	proGood.TextScaled = false
	proGood.TextSize = 19
	proGood.TextYAlignment = Enum.TextYAlignment.Top
	local proBad = z(
		text(proPlate, UDim2.fromScale(0.46, 0.5), UDim2.fromScale(0.51, 0.47), Color3.fromRGB(255, 110, 95)),
		23
	) :: TextLabel
	proBad.TextWrapped = true
	proBad.TextScaled = false
	proBad.TextSize = 19
	proBad.TextYAlignment = Enum.TextYAlignment.Top
	type Row = { b: TextButton, name: TextLabel, state: TextLabel, lockBack: Frame, lockFill: Frame, stroke: UIStroke }
	local listRows: { [string]: Row } = {}

	-- where each slot sits on the gun (in the preview model's pivot space), found after every rebuild
	local socketLocal: { [string]: Vector3 } = {}
	afterPreview = function(m: Model)
		table.clear(socketLocal)
		local pivot = m:GetPivot()
		local handle = m.PrimaryPart
		local box, size = m:GetBoundingBox()
		local bl = pivot:ToObjectSpace(box)
		local function at(name: string, fallback: Vector3): Vector3
			local a = handle and handle:FindFirstChild(name)
			return if a and a:IsA("Attachment") then pivot:PointToObjectSpace(a.WorldPosition) else fallback
		end
		local c = bl.Position
		local h = if handle then pivot:PointToObjectSpace(handle.Position) else c
		local mz = at("Muzzle", c + Vector3.new(0, 0, -size.Z / 2))
		local aim = at("AimPoint", c + Vector3.new(0, size.Y / 2, 0))
		local gripL = at("GripL", h:Lerp(mz, 0.35))
		local gr = at("GripR", h + Vector3.new(0, -size.Y / 3, 0))
		local bottom = c.Y - size.Y / 2
		socketLocal.optic = aim
		socketLocal.muzzle = mz
		socketLocal.barrel = h:Lerp(mz, 0.8)
		socketLocal.laser = h:Lerp(mz, 0.6) + Vector3.new(0, -size.Y * 0.05, 0)
		socketLocal.underbarrel = gripL
		socketLocal.magazine = Vector3.new(h.X, h.Y + (bottom - h.Y) * 0.6, gr.Z + (gripL.Z - gr.Z) * 0.35)
		socketLocal.rounds = Vector3.new(h.X, h.Y + size.Y * 0.05, gr.Z + (gripL.Z - gr.Z) * 0.2)
		socketLocal.reargrip = gr
		socketLocal.stock = Vector3.new(c.X, (c.Y + aim.Y) / 2, math.max(c.Z + size.Z / 2 * 0.85, gr.Z))
	end
	local function socketWorld(slot: string): Vector3?
		local m = previewModel
		local lp = socketLocal[slot]
		if m == nil or lp == nil then
			return nil
		end
		return m:GetPivot() * lp
	end
	focusPoint = function(): Vector3?
		if mode ~= "kits" or focusSlot == nil then
			return nil
		end
		return socketWorld(focusSlot)
	end

	local function slotOf(kit: { string }, slot: string): string?
		for _, id in kit do
			local a = AL.get(id)
			if a and a.slot == slot then
				return id
			end
		end
		return nil
	end
	local function tryKit(kit: { string }): { string }
		local pa = previewAttach and AL.get(previewAttach)
		if pa == nil or table.find(kit, pa.id) then
			return kit
		end
		local out = {}
		for _, k in kit do
			local b = AL.get(k)
			if b and b.slot ~= pa.slot then
				table.insert(out, k)
			end
		end
		table.insert(out, pa.id)
		return out
	end

	local function refreshStats(def: any, kit: { string })
		local cur = GunStats.of(AL.apply(def, kit))
		local new = GunStats.of(AL.apply(def, tryKit(kit)))
		for _, k in GunStats.ORDER do
			local r = statRows[k]
			local a = GunStats.bar(cur[k], bestScores[k] or cur[k])
			local b = GunStats.bar(new[k], bestScores[k] or new[k])
			local pct = GunStats.delta(cur[k], new[k])
			r.fill.Size = UDim2.fromScale(math.min(a, b), 1)
			r.gain.Position = UDim2.fromScale(a, 0)
			r.gain.Size = UDim2.fromScale(math.max(b - a, 0), 1)
			r.loss.Position = UDim2.fromScale(b, 0)
			r.loss.Size = UDim2.fromScale(math.max(a - b, 0), 1)
			r.delta.Text = if pct > 0
				then string.format("▲ +%d%%", pct)
				elseif pct < 0 then string.format("▼ %d%%", pct)
				else ""
			r.delta.TextColor3 = if pct > 0 then Color3.fromRGB(255, 190, 80) else Color3.fromRGB(255, 110, 95)
		end
	end

	local function rebuildList(def: any)
		for _, r in listRows do
			r.b:Destroy()
		end
		table.clear(listRows)
		local slot = focusSlot
		if slot == nil then
			return
		end
		local fit, order = 0, 0
		for _, a in AC.LIST do
			if a.slot == slot and AL.fits(a, def) then
				fit += 1
				order += 1
				local b = Instance.new("TextButton")
				b.Name = a.id
				b.LayoutOrder = a.kills -- cheapest first: the list reads as the unlock path
				b.Text = ""
				b.Size = UDim2.new(1, -6, 0, 46)
				b.BackgroundColor3 = Color3.fromRGB(30, 18, 16)
				b.BorderSizePixel = 0
				b.AutoButtonColor = true
				b.ZIndex = 24
				b.Parent = list
				corner(b, 6)
				local st = Instance.new("UIStroke")
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Thickness = 1
				st.Color = DIM
				st.Parent = b
				local name = z(
					text(b, UDim2.fromScale(0.62, 0.5), UDim2.fromScale(0.04, 0.1), MenuConfig.COLOR_FLASH, FONT_BODY),
					25
				) :: TextLabel
				name.Text = a.name
				local state = z(
					text(b, UDim2.fromScale(0.34, 0.42), UDim2.fromScale(0.62, 0.12), MenuConfig.COLOR_EMBER, FONT_BODY),
					25
				) :: TextLabel
				state.TextXAlignment = Enum.TextXAlignment.Right
				local lockBack = Instance.new("Frame")
				lockBack.BackgroundColor3 = Color3.fromRGB(45, 30, 28)
				lockBack.BorderSizePixel = 0
				lockBack.Position = UDim2.fromScale(0.04, 0.72)
				lockBack.Size = UDim2.fromScale(0.92, 0.12)
				lockBack.ZIndex = 25
				lockBack.Parent = b
				local lockFill = Instance.new("Frame")
				lockFill.BackgroundColor3 = MenuConfig.COLOR_EMBER
				lockFill.BorderSizePixel = 0
				lockFill.ZIndex = 26
				lockFill.Parent = lockBack
				listRows[a.id] =
					{ b = b, name = name, state = state, lockBack = lockBack, lockFill = lockFill, stroke = st }
				b.Activated:Connect(function()
					previewAttach = a.id -- try it on (locked or not); the action button equips / removes
					if refreshKitHook then
						refreshKitHook()
					end
					buildPreview()
				end)
			end
		end
		listHead.Text = string.format("%s  ·  %d FIT THIS GUN", AC.SLOT_NAMES[slot], fit)
	end
	local listFor = ""

	local function refreshKit()
		local def = WeaponConfig.get(selectedGun) :: any
		local kit = WeaponKits.kitOf(player, selectedGun)
		local kills = gunKills()
		local takes = AL.takesKits(def)
		local focused = focusSlot ~= nil and takes
		gunName.Text = string.upper(def.displayName)
		local pips = ""
		for i = 1, AC.MAX_PER_GUN do
			pips ..= if i <= #kit then "■" else "□"
		end
		modsLabel.Text = if takes
			then string.format("MODS  %s  %d/%d", pips, #kit, AC.MAX_PER_GUN)
			else "NO ATTACHMENTS"
		gunPrev.Visible, gunNext.Visible, gunName.Visible = not focused, not focused, not focused
		allSlots.Visible, focusTitle.Visible = focused, focused
		listPlate.Visible = focused
		statPlate.Visible = takes
		kitHint.Text = if not takes
			then string.upper(def.displayName) .. " TAKES NO ATTACHMENTS - pick another gun with ◀ ▶"
			elseif focused then "Pick one to try it on the gun  ·  EQUIP puts it on  ·  ◀ ALL SLOTS goes back"
			else string.format(
				"Click a slot to open it  ·  drag the gun to turn, scroll to zoom  ·  %d kills with this gun%s",
				if type(stats().k) == "number" then stats().k else 0,
				if isOwner() then "  (OWNER: ALL OPEN)" else ""
			)
		-- slot cards + threads (overview); a slot this gun cannot use at all is hidden
		for _, slot in AC.SLOTS do
			local any = false
			if takes then
				for _, a in AC.LIST do
					if a.slot == slot and AL.fits(a, def) then
						any = true
						break
					end
				end
			end
			local c = cards[slot]
			local on = slotOf(kit, slot)
			local onA = on and AL.get(on)
			c.b.Visible = any and not focused
			c.item.Text = if onA then onA.name else "+ empty"
			c.item.TextColor3 = if onA then MenuConfig.COLOR_FLASH else MenuConfig.COLOR_ASH
			c.stroke.Color = if onA then MenuConfig.COLOR_EMBER else DIM
			c.stroke.Thickness = if onA then 2.5 else 1.5
			threads[slot].dot.Visible = any and (not focused or slot == focusSlot)
			threads[slot].line.Visible = any and not focused
			threads[slot].ring.Color = if onA then MenuConfig.COLOR_EMBER else DIM
			threads[slot].line.BackgroundColor3 = if onA then MenuConfig.COLOR_EMBER else Color3.fromRGB(120, 60, 50)
		end
		refreshStats(def, kit)
		-- focus: the list, then the picked attachment's pros / cons + action button
		if focused then
			focusTitle.Text = AC.SLOT_NAMES[focusSlot :: string] .. "  ·  " .. string.upper(def.displayName)
			if listFor ~= selectedGun .. "|" .. (focusSlot :: string) then
				listFor = selectedGun .. "|" .. (focusSlot :: string)
				rebuildList(def)
			end
			for id, r in listRows do
				local a = AL.get(id) :: AttachmentConfig.Attachment
				local on = table.find(kit, id) ~= nil
				local open = kills >= a.kills
				r.state.Text = if on
					then "✔ EQUIPPED"
					elseif open then ""
					else string.format("🔒 %d/%d", math.min(kills, a.kills), a.kills)
				r.state.TextColor3 = if on then MenuConfig.COLOR_EMBER else MenuConfig.COLOR_ASH
				r.name.TextTransparency = if open then 0 else 0.4
				r.lockBack.Visible = not open
				r.lockFill.Size = UDim2.fromScale(math.clamp(kills / math.max(a.kills, 1), 0, 1), 1)
				r.stroke.Color = if previewAttach == id
					then MenuConfig.COLOR_FLASH
					elseif on then MenuConfig.COLOR_EMBER
					else DIM
				r.stroke.Thickness = if previewAttach == id or on then 2.5 else 1
				r.b.BackgroundColor3 = if on then Color3.fromRGB(70, 24, 16) else Color3.fromRGB(30, 18, 16)
			end
		end
		local pa = previewAttach and AL.get(previewAttach)
		if focused and pa and AL.fits(pa, def) then
			proPlate.Visible = true
			proName.Text = string.upper(pa.name)
			proBlurb.Text = pa.blurb
			local pros, cons = AL.prosCons(pa)
			proGood.Text = "+ " .. table.concat(pros, "\n+ ")
			proBad.Text = if #cons > 0 then "− " .. table.concat(cons, "\n− ") else ""
			local on = table.find(kit, pa.id) ~= nil
			local sameSlot = slotOf(kit, pa.slot) ~= nil
			if on then
				kitActState, kitAct.Text = "remove", "REMOVE"
			elseif kills < pa.kills then
				kitActState, kitAct.Text = "locked", string.format("🔒 %d/%d KILLS", kills, pa.kills)
			elseif #kit >= AC.MAX_PER_GUN and not sameSlot then
				kitActState, kitAct.Text = "full", string.format("%d OF %d USED - REMOVE ONE", #kit, AC.MAX_PER_GUN)
			else
				kitActState, kitAct.Text = "equip", if sameSlot then "SWAP IN" else "EQUIP"
			end
			kitAct.Visible = true
			kitAct.TextTransparency = if kitActState == "locked" or kitActState == "full" then 0.4 else 0
		else
			proPlate.Visible = false
			kitActState = "none"
			kitAct.Visible = false
		end
	end
	kitAct.Activated:Connect(function()
		local id = previewAttach
		if id == nil or (kitActState ~= "equip" and kitActState ~= "remove") then
			if kitActState == "full" then
				for _, c in cards do -- the equipped cards pulse: one has to go
					if c.stroke.Color == MenuConfig.COLOR_EMBER then
						TweenService:Create(
							c.stroke,
							TweenInfo.new(0.18, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 3, true),
							{ Thickness = 5 }
						):Play()
					end
				end
			end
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

	-- where the gun is drawn: big in the middle (overview), centred over the pros / cons (focus), right (camos)
	local function placeView()
		if mode ~= "kits" then
			view.Position = UDim2.fromScale(0.7, 0.08)
			view.Size = UDim2.fromScale(0.3, 0.78)
		elseif focusSlot then
			view.Position = UDim2.fromScale(0.3, 0.17)
			view.Size = UDim2.fromScale(0.44, 0.5)
		else
			view.Position = UDim2.fromScale(0.15, 0.3)
			view.Size = UDim2.fromScale(0.6, 0.44)
		end
	end
	-- the camera looks along X at a side-on gun; a little yaw shows the part's face (pitch would roll the gun on screen)
	local FOCUS_YAW: { [string]: number } = { muzzle = 25, barrel = 15, stock = -25, laser = 20 }
	openFocus = function(slot: string)
		focusSlot = slot
		local def = WeaponConfig.get(selectedGun) :: any
		local on = slotOf(WeaponKits.kitOf(player, selectedGun), slot)
		previewAttach = on -- start on what is equipped there (nothing picked when empty)
		yaw, pitch, zoom = math.rad(FOCUS_YAW[slot] or 0), 0, 1.15
		lastTouch = os.clock()
		listFor = ""
		placeView()
		refreshKit()
		buildPreview()
		local first = listRows[on or ""]
		if first == nil then
			for _, a in AC.LIST do
				if a.slot == slot and AL.fits(a, def) then
					first = listRows[a.id]
					break
				end
			end
		end
		if UserInputService.GamepadEnabled and first then
			GuiService.SelectedObject = first.b
		end
	end
	local function closeFocus()
		focusSlot = nil
		previewAttach = nil
		yaw, pitch, zoom = 0, 0, 1
		placeView()
		refreshKit()
		buildPreview()
	end
	allSlots.Activated:Connect(closeFocus)
	local function stepGun(dir: number)
		local kitGuns = {}
		for _, id in gunIds do
			if AL.takesKits(WeaponConfig.get(id)) then
				table.insert(kitGuns, id)
			end
		end
		if #kitGuns == 0 then
			return
		end
		local i = table.find(kitGuns, selectedGun) or 0
		selectedGun = kitGuns[((i - 1 + dir) % #kitGuns) + 1]
		previewAttach = nil
		updateMain()
		refresh()
		buildPreview()
	end
	gunPrev.Activated:Connect(function()
		stepGun(-1)
	end)
	gunNext.Activated:Connect(function()
		stepGun(1)
	end)

	-- every frame in the ATTACHMENTS tab: threads from each card to its socket on the (turning) gun
	local function updateThreads()
		local cam = Workspace.CurrentCamera
		if cam == nil or previewModel == nil then
			return
		end
		local origin, span = kitLayer.AbsolutePosition, kitLayer.AbsoluteSize
		if span.X < 1 or span.Y < 1 then
			return
		end
		for _, slot in AC.SLOTS do
			local t = threads[slot]
			local w = socketWorld(slot)
			if w == nil or not t.dot.Visible then
				t.line.Visible = false
				continue
			end
			local v = cam:WorldToScreenPoint(w) -- GUI AbsolutePosition leaves out the top inset; ScreenPoint does too
			local s = Vector2.new(v.X, v.Y)
			t.dot.Position = UDim2.fromScale((s.X - origin.X) / span.X, (s.Y - origin.Y) / span.Y)
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3 + #slot)
			t.ring.Thickness = 2 + pulse * 1.5
			local c = cards[slot]
			if focusSlot == nil and c.b.Visible then
				local cp, cs = c.b.AbsolutePosition, c.b.AbsoluteSize
				local top = cp.Y + cs.Y / 2 < s.Y -- the card is above the socket: leave from its bottom edge
				local a = Vector2.new(cp.X + cs.X / 2, if top then cp.Y + cs.Y else cp.Y)
				local d = s - a
				local mid = (a + s) / 2 - origin
				t.line.Visible = true
				t.line.Position = UDim2.fromScale(mid.X / span.X, mid.Y / span.Y)
				t.line.Size = UDim2.new(d.Magnitude / span.X, 0, 0, 2)
				t.line.Rotation = math.deg(math.atan2(d.Y, d.X))
				t.line.BackgroundTransparency = 0.25 + 0.3 * (1 - pulse)
			else
				t.line.Visible = false
			end
		end
	end
	kitsFrame = updateThreads

	local function setMode(m: string)
		mode = m
		kitMode = m
		local kits = m == "kits"
		kitLayer.Visible = kits
		grid.Visible = not kits
		guns.Visible = not kits
		left.Visible = not kits -- the gun stands in the open scene, the cards float over it
		viewHint.Visible = not kits
		for _, g in { infoName, infoText, barBack } :: { GuiObject } do
			g.Visible = not kits
		end
		auto.Visible = not kits
		none.Visible = not kits
		tabCamos.BackgroundColor3 = if kits then Color3.fromRGB(28, 22, 22) else MenuConfig.COLOR_BLOOD
		tabKits.BackgroundColor3 = if kits then MenuConfig.COLOR_BLOOD else Color3.fromRGB(28, 22, 22)
		focusSlot = nil
		turntable = not kits
		placeView()
		if not kits then
			kitAct.Visible = false
			if previewAttach then
				previewAttach = nil
				buildPreview()
			end
			yaw, pitch, zoom = math.rad(-30), math.rad(10), 1
			refresh()
		else
			equip.Visible = false
			previewAttach = nil
			yaw, pitch, zoom = 0, 0, 1 -- side-on, muzzle to the right
			if not AL.takesKits(WeaponConfig.get(selectedGun)) then
				stepGun(1) -- start on a gun that takes attachments
			end
			buildPreview()
			refreshKit()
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
		if kitMode == "kits" then
			kitsFrame()
		end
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
			if isOpen and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then
				if focusSlot then
					closeFocus() -- D-121: back out of a slot first
				else
					onBack()
				end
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
