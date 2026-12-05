--!strict
-- RitualFx (client, D-092): everything you SEE of the blood rite (RitualService sends the events; nothing here affects
-- gameplay).
--   souls    each freed soul rises out of the body, flies to the gathering point and kneels in the rings there with
--            its arms raised, all of them bowing to the centre together (the "praising").
--   rite     the souls spiral into the centre and up into a column of red light; the Heart falls (server part).
--   banners  big centre lines for each step (+ the pull countdown and the soul count).
--   pit      while Player.InRitual: red sky / fog / tint and blood rain around the camera.
--   attacks  geyser = red ring filling on the floor, then a blood column; charge = a red lane on the floor.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local RitualConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RitualConfig"))
local L = RitualConfig.logic

local RitualFx = {}
local started = false

local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local SOUL = Color3.fromRGB(255, 110, 100)

type Soul = { model: Model, parts: { BasePart }, offsets: { CFrame }, base: CFrame, mode: string, slot: number }

local function fxFolder(): Folder
	local f = Workspace:FindFirstChild("SoB_RitualFx")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "SoB_RitualFx"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function ghostPart(model: Model, size: Vector3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = SOUL
	p.Transparency = 0.45
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- A kneeling ghost: head, body, two raised arms. Offsets are from the knee pivot (bowing rotates about it).
local function buildSoul(): (Model, { BasePart }, { CFrame })
	local m = Instance.new("Model")
	m.Name = "Soul"
	local parts, offs = {}, {}
	local function add(p: BasePart, off: CFrame)
		table.insert(parts, p)
		table.insert(offs, off)
	end
	add(ghostPart(m, Vector3.one * 1.1, Enum.PartType.Ball), CFrame.new(0, 3.1, 0))
	add(ghostPart(m, Vector3.new(1.3, 2.2, 0.8)), CFrame.new(0, 1.6, 0))
	add(ghostPart(m, Vector3.new(0.35, 1.7, 0.35)), CFrame.new(-0.75, 3.1, 0) * CFrame.Angles(0, 0, math.rad(-25)))
	add(ghostPart(m, Vector3.new(0.35, 1.7, 0.35)), CFrame.new(0.75, 3.1, 0) * CFrame.Angles(0, 0, math.rad(25)))
	add(ghostPart(m, Vector3.new(1.2, 0.5, 1.6)), CFrame.new(0, 0.3, 0.3)) -- folded legs
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 50)
	light.Range = 6
	light.Brightness = 0.8
	light.Parent = parts[1]
	return m, parts, offs
end

function RitualFx.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local folder = ReplicatedStorage:WaitForChild("Ritual", 30)
	if folder == nil then
		return
	end
	local event = folder:WaitForChild("Event", 10)
	if event == nil or not event:IsA("RemoteEvent") then
		return
	end

	-- banner ---------------------------------------------------------------------------------------------------
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Ritual"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 7
	local big = Instance.new("TextLabel")
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.24)
	big.Size = UDim2.fromScale(0.8, 0.08)
	big.BackgroundTransparency = 1
	big.FontFace = FONT
	big.TextScaled = true
	big.TextColor3 = Color3.fromRGB(200, 10, 14)
	big.TextStrokeColor3 = Color3.new(0, 0, 0)
	big.TextStrokeTransparency = 0.2
	big.TextTransparency = 1
	big.Parent = gui
	local small = big:Clone()
	small.Position = UDim2.fromScale(0.5, 0.3)
	small.Size = UDim2.fromScale(0.6, 0.035)
	small.TextColor3 = Color3.fromRGB(236, 210, 200)
	small.Parent = gui
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local bannerToken = 0
	local function banner(title: string, sub: string, seconds: number?)
		bannerToken += 1
		local my = bannerToken
		big.Text, small.Text = title, sub
		big.TextTransparency, small.TextTransparency = 0, 0
		if seconds then
			task.delay(seconds, function()
				if my == bannerToken then
					TweenService:Create(big, TweenInfo.new(1), { TextTransparency = 1 }):Play()
					TweenService:Create(small, TweenInfo.new(1), { TextTransparency = 1 }):Play()
				end
			end)
		end
	end
	local function redFlash(strength: number)
		flash.BackgroundTransparency = 1 - strength
		TweenService:Create(flash, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	end

	-- souls ----------------------------------------------------------------------------------------------------
	local souls: { Soul } = {}
	local point: Vector3? = nil
	local count = 0
	local spiralAt = 0
	local function clearSouls()
		for _, s in souls do
			s.model:Destroy()
		end
		table.clear(souls)
		count = 0
	end
	local function slotCFrame(slot: number): CFrame
		local off = L.soulSlot(slot)
		local p = point :: Vector3
		local at = p + Vector3.new(off[1], 0, off[2])
		return CFrame.lookAt(at, Vector3.new(p.X, at.Y, p.Z))
	end
	local function addSoul(from: Vector3)
		if point == nil then
			return
		end
		count += 1
		if #souls >= RitualConfig.SOUL_CAP then
			return
		end
		local m, parts, offs = buildSoul()
		m.Parent = fxFolder()
		local s: Soul =
			{ model = m, parts = parts, offsets = offs, base = CFrame.new(from), mode = "rise", slot = #souls + 1 }
		table.insert(souls, s)
		task.spawn(function()
			-- rise out of the body, then glide to the rings
			local t0 = os.clock()
			while os.clock() - t0 < 0.9 and m.Parent do
				local k = (os.clock() - t0) / 0.9
				s.base = CFrame.new(from + Vector3.new(0, 5 * k, 0))
				RunService.Heartbeat:Wait()
			end
			local start = s.base.Position
			local goal = slotCFrame(s.slot)
			local dist = (goal.Position - start).Magnitude
			local dur = math.clamp(dist / 45, 1, 6)
			t0 = os.clock()
			while os.clock() - t0 < dur and m.Parent and s.mode == "rise" do
				local k = (os.clock() - t0) / dur
				local e = k * k * (3 - 2 * k)
				local p = start:Lerp(goal.Position, e) + Vector3.new(0, math.sin(k * math.pi) * 14, 0)
				s.base = CFrame.lookAt(p, p + (goal.Position - start) * Vector3.new(1, 0, 1) + Vector3.new(0, 0, 0.001))
				RunService.Heartbeat:Wait()
			end
			if s.mode == "rise" then
				s.mode = "kneel"
			end
		end)
	end

	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		-- the whole circle bows together toward the centre (and the arms are raised between bows)
		local bow = math.rad(10 + 30 * (0.5 + 0.5 * math.sin(t * 2.2)))
		for _, s in souls do
			local base: CFrame
			if s.mode == "kneel" and point then
				base = slotCFrame(s.slot) * CFrame.Angles(-bow, 0, 0)
			elseif s.mode == "spiral" and point then
				local k = math.clamp((t - spiralAt) / 3, 0, 1)
				local off = L.soulSlot(s.slot)
				local r = math.sqrt(off[1] ^ 2 + off[2] ^ 2) * (1 - k)
				local a = math.atan2(off[2], off[1]) + k * 8
				local p = (point :: Vector3) + Vector3.new(r * math.cos(a), k * 30, r * math.sin(a))
				base = CFrame.new(p) * CFrame.Angles(0, -a, 0)
			else
				base = s.base
			end
			for i, part in s.parts do
				part.CFrame = base * s.offsets[i]
			end
		end
		if folder:GetAttribute("State") == "Harvest" and count > 0 then
			small.Text = string.format("SOULS GATHERED  %d", count)
		end
		local pullAt = folder:GetAttribute("PullAt")
		if folder:GetAttribute("State") == "Rite" and type(pullAt) == "number" then
			local left = math.max(0, pullAt - Workspace:GetServerTimeNow())
			if left > 0 then
				small.Text = string.format("IT IS PULLING YOU IN  %d", math.ceil(left))
			end
		end
	end)

	-- the pit's sky ----------------------------------------------------------------------------------------------
	local saved: { [string]: any }? = nil
	local tint: ColorCorrectionEffect? = nil
	local rain: Part? = nil
	local function enterPit()
		if saved then
			return
		end
		saved = {
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			ClockTime = Lighting.ClockTime,
			FogColor = Lighting.FogColor,
			FogEnd = Lighting.FogEnd,
			FogStart = Lighting.FogStart,
			Brightness = Lighting.Brightness,
		}
		local atmos = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmos then
			atmos:SetAttribute("SoB_PitSaved", atmos.Density)
			atmos.Parent = nil
			atmos:SetAttribute("SoB_PitHidden", true);
			(saved :: any).atmos = atmos
		end
		Lighting.Ambient = Color3.fromRGB(120, 40, 38)
		Lighting.OutdoorAmbient = Color3.fromRGB(130, 44, 40)
		Lighting.ClockTime = 0
		Lighting.Brightness = 1
		Lighting.FogColor = Color3.fromRGB(60, 0, 0)
		Lighting.FogStart = 40
		Lighting.FogEnd = 220
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SoB_PitTint"
		cc.TintColor = Color3.fromRGB(255, 170, 160)
		cc.Saturation = 0.15
		cc.Contrast = 0.2
		cc.Parent = Lighting
		tint = cc
		local r = Instance.new("Part")
		r.Name = "SoB_BloodRain"
		r.Anchored = true
		r.CanCollide = false
		r.CanQuery = false
		r.CanTouch = false
		r.Transparency = 1
		r.Size = Vector3.new(90, 1, 90)
		r.Parent = fxFolder()
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(Color3.fromRGB(110, 0, 0))
		e.Size = NumberSequence.new(0.12)
		e.Lifetime = NumberRange.new(1.2, 1.6)
		e.Rate = 260
		e.Speed = NumberRange.new(45, 55)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		e.Squash = NumberSequence.new(3)
		e.Parent = r
		rain = r
	end
	local function leavePit()
		local s = saved
		if s == nil then
			return
		end
		for k, v in s do
			if k ~= "atmos" then
				(Lighting :: any)[k] = v
			end
		end
		local atmos = (s :: any).atmos
		if atmos then
			atmos.Parent = Lighting
		end
		saved = nil
		if tint then
			tint:Destroy()
			tint = nil
		end
		if rain then
			rain:Destroy()
			rain = nil
		end
	end
	RunService.RenderStepped:Connect(function()
		local inPit = player:GetAttribute("InRitual") == true
		if inPit then
			enterPit()
			local cam = Workspace.CurrentCamera
			if rain and cam then
				rain.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 40, 0))
			end
		elseif saved then
			leavePit()
		end
	end)

	-- attack telegraphs --------------------------------------------------------------------------------------------
	local function disc(at: Vector3, radius: number, color: Color3, transparency: number): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = transparency
		p.Size = Vector3.new(0.08, radius * 2, radius * 2)
		p.CFrame = CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
		p.Parent = fxFolder()
		return p
	end
	local function geyser(at: Vector3, warn: number, radius: number)
		local ring = disc(at, radius, Color3.fromRGB(255, 20, 20), 0.6)
		local fill = disc(at, 0.2, Color3.fromRGB(150, 0, 0), 0.2)
		TweenService:Create(fill, TweenInfo.new(warn, Enum.EasingStyle.Linear), {
			Size = Vector3.new(0.1, radius * 2, radius * 2),
		}):Play()
		task.delay(warn, function()
			ring:Destroy()
			fill:Destroy()
			local col = Instance.new("Part")
			col.Anchored = true
			col.CanCollide = false
			col.CanQuery = false
			col.CanTouch = false
			col.Shape = Enum.PartType.Cylinder
			col.Material = Enum.Material.Neon
			col.Color = Color3.fromRGB(170, 0, 0)
			col.Size = Vector3.new(18, radius * 1.6, radius * 1.6)
			col.CFrame = CFrame.new(at + Vector3.new(0, 9, 0)) * CFrame.Angles(0, 0, math.rad(90))
			col.Parent = fxFolder()
			local spray = Instance.new("ParticleEmitter")
			spray.Color = ColorSequence.new(Color3.fromRGB(130, 0, 0))
			spray.Size = NumberSequence.new(0.6, 0.2)
			spray.Lifetime = NumberRange.new(0.8, 1.3)
			spray.Speed = NumberRange.new(20, 35)
			spray.SpreadAngle = Vector2.new(30, 30)
			spray.Acceleration = Vector3.new(0, -60, 0)
			spray.EmissionDirection = Enum.NormalId.Right
			spray.Parent = col
			spray:Emit(40)
			TweenService:Create(col, TweenInfo.new(0.7), { Transparency = 1 }):Play()
			task.delay(1.4, function()
				col:Destroy()
			end)
			local cam = Workspace.CurrentCamera
			if cam and (cam.CFrame.Position - at).Magnitude < 25 then
				redFlash(0.25)
			end
		end)
	end
	local function lane(from: Vector3, to: Vector3, warn: number, width: number)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 20, 20)
		p.Transparency = 0.55
		local len = (to - from).Magnitude
		p.Size = Vector3.new(width, 0.08, len)
		p.CFrame = CFrame.lookAt((from + to) / 2 + Vector3.new(0, 0.12, 0), to + Vector3.new(0, 0.12, 0))
		p.Parent = fxFolder()
		TweenService:Create(p, TweenInfo.new(warn, Enum.EasingStyle.Linear), { Transparency = 0.15 }):Play()
		task.delay(warn + 0.9, function()
			p:Destroy()
		end)
	end

	-- events -------------------------------------------------------------------------------------------------------
	local column: Part? = nil
	event.OnClientEvent:Connect(function(kind: any, a: any, b: any, c: any, d: any)
		if kind == "harvest" and typeof(a) == "Vector3" then
			point = a
			clearSouls()
			banner("THE DEAD ARE LISTENING", "every kill sets a soul free", 6)
		elseif kind == "soul" and typeof(a) == "Vector3" then
			addSoul(a)
		elseif kind == "rite" and typeof(a) == "Vector3" then
			point = a
			spiralAt = os.clock()
			for _, s in souls do
				s.mode = "spiral"
			end
			banner("THE SOULS KNEEL", "the rite begins", nil)
			local col = Instance.new("Part")
			col.Anchored = true
			col.CanCollide = false
			col.CanQuery = false
			col.CanTouch = false
			col.Shape = Enum.PartType.Cylinder
			col.Material = Enum.Material.Neon
			col.Color = Color3.fromRGB(170, 0, 0)
			col.Transparency = 0.4
			col.Size = Vector3.new(200, 3, 3)
			col.CFrame = CFrame.new(a + Vector3.new(0, 100, 0)) * CFrame.Angles(0, 0, math.rad(90))
			col.Parent = fxFolder()
			column = col
			task.delay(3.2, clearSouls)
		elseif kind == "land" then
			banner("THE BLOOD HEART CALLS", "", nil)
			redFlash(0.6)
		elseif kind == "pulled" then
			if column then
				column:Destroy()
				column = nil
			end
			redFlash(1)
			banner("THE BLOOD PIT", "no walls to hide behind. keep moving.", 4)
		elseif kind == "risen" then
			banner(RitualConfig.NAME .. " RISES", "", 4)
		elseif kind == "phase" then
			if a == 2 then
				banner("IT BLEEDS", "and now it hunts", 3)
			else
				banner("BLOOD RAIN", "the Abbot will not die quietly", 3)
			end
			redFlash(0.4)
		elseif kind == "geyser" and typeof(a) == "Vector3" and type(b) == "number" and type(c) == "number" then
			geyser(a, b, c)
		elseif
			kind == "charge"
			and typeof(a) == "Vector3"
			and typeof(b) == "Vector3"
			and type(c) == "number"
			and type(d) == "number"
		then
			lane(a, b, c, d)
		elseif kind == "broken" then
			banner("THE RITE IS BROKEN", "you are going back", 6)
			redFlash(0.8)
		elseif kind == "return" or kind == "reset" then
			clearSouls()
			if column then
				column:Destroy()
				column = nil
			end
			point = nil
			if kind == "reset" then
				big.TextTransparency, small.TextTransparency = 1, 1
			end
		end
	end)
end

return RitualFx
