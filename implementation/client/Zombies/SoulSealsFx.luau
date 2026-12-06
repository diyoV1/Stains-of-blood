--!strict
-- SoulSealsFx (client, D-114): what the Soul Seals mission looks like. Everything here is presentation; the server
-- (SoulSealsService) decides. Listens to ReplicatedStorage.SoulSeals.Event and the Player attribute InSoulRoom.
--   room     aura lighting (ambient, fog, colour tint) in the seal's colours while in its room; rune rings turn
--   zombies  room zombies (model attribute SoulAura) get an aura highlight; the warden a stronger one
--   pulse    a warning ring that fills, then a burst column
--   item     a spinning glow column where the item lies; a flash when it is taken
--   altar    a light pillar when it rises; a big flash when the soul is summoned
--   shot     the companion's beam (a short neon line in violet / gold)
--   banner   a centre line for the big moments (seal broken, wave n, warden, item taken)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local S = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoulSealsConfig"))
local C = S.config

local SoulSealsFx = {}

local player = Players.LocalPlayer

local function fxFolder(): Folder
	local f = Workspace:FindFirstChild("SoB_SoulFx")
	if f == nil then
		f = Instance.new("Folder")
		f.Name = "SoB_SoulFx"
		f.Parent = Workspace
	end
	return f :: Folder
end

local function neon(size: Vector3, cf: CFrame, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Parent = fxFolder()
	return p
end

local function fade(p: BasePart, t: number, grow: Vector3?)
	local goal: { [string]: any } = { Transparency = 1 }
	if grow then
		goal.Size = grow
	end
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	task.delay(t + 0.05, function()
		p:Destroy()
	end)
end

local function disc(at: Vector3, radius: number, color: Color3, transparency: number): Part
	return neon(
		Vector3.new(0.08, radius * 2, radius * 2),
		CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		transparency,
		Enum.PartType.Cylinder
	)
end

------------------------------------------------------------------------------------------------- banner

local bannerLabel: TextLabel? = nil
local bannerToken = 0

local function banner(text: string, color: Color3)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui == nil then
		return
	end
	if bannerLabel == nil or bannerLabel.Parent == nil then
		local sg = Instance.new("ScreenGui")
		sg.Name = "SoB_SoulBanner"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 40
		sg.Parent = gui
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, 0.3)
		l.Size = UDim2.fromScale(0.8, 0.07)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Fondamento
		l.TextScaled = true
		l.TextStrokeTransparency = 0.3
		l.TextStrokeColor3 = Color3.new(0, 0, 0)
		l.Parent = sg
		bannerLabel = l
	end
	local l = bannerLabel :: TextLabel
	bannerToken += 1
	local my = bannerToken
	l.Text = text
	l.TextColor3 = color
	l.TextTransparency = 1
	l.TextStrokeTransparency = 1
	TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	task.delay(3, function()
		if my == bannerToken then
			TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

------------------------------------------------------------------------------------------------- room lighting

local saved: { [string]: any }? = nil
local tint: ColorCorrectionEffect? = nil
local roomSeal = 0

local function enterRoom(i: number)
	local seal = C.SEALS[i]
	if seal == nil then
		return
	end
	if saved == nil then
		local s: { [string]: any } = {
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
			atmos.Parent = nil
			s.atmos = atmos
		end
		saved = s
	end
	roomSeal = i
	local aura, glow = C.rgb(seal.aura), C.rgb(seal.glow)
	Lighting.Ambient = aura:Lerp(Color3.new(1, 1, 1), 0.25)
	Lighting.OutdoorAmbient = aura:Lerp(Color3.new(1, 1, 1), 0.3)
	Lighting.ClockTime = 0
	Lighting.Brightness = 1
	Lighting.FogColor = aura
	Lighting.FogStart = 30
	Lighting.FogEnd = 190
	if tint == nil then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SoB_SoulTint"
		cc.Parent = Lighting
		tint = cc
	end
	local cc = tint :: ColorCorrectionEffect
	cc.TintColor = Color3.new(1, 1, 1):Lerp(glow, 0.3)
	cc.Saturation = if seal.id == "void" then -0.5 else 0.1
	cc.Contrast = 0.25
	cc.Brightness = if seal.id == "void" then -0.05 else 0
end

local function leaveRoom()
	local s = saved
	roomSeal = 0
	if s == nil then
		return
	end
	for k, v in s do
		if k ~= "atmos" then
			(Lighting :: any)[k] = v
		end
	end
	if s.atmos then
		pcall(function() -- the menu may have destroyed its atmosphere meanwhile
			s.atmos.Parent = Lighting
		end)
	end
	saved = nil
	if tint then
		tint:Destroy()
		tint = nil
	end
end

------------------------------------------------------------------------------------------------- zombie auras

local auraMarks: { [Model]: Highlight } = {}

local function markZombies(folder: Instance, wardenId: number)
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			local i = m:GetAttribute("SoulAura")
			local hl = auraMarks[m]
			if typeof(i) == "number" and C.SEALS[i] and m:GetAttribute("Health") ~= 0 then
				if hl == nil or hl.Parent == nil then
					local h = Instance.new("Highlight")
					h.Name = "SoB_SoulAura"
					h.DepthMode = Enum.HighlightDepthMode.Occluded
					h.Parent = m
					auraMarks[m] = h
					hl = h
				end
				local seal = C.SEALS[i]
				local h = hl :: Highlight
				local boss = m:GetAttribute("ZombieId") == wardenId or m:GetAttribute("BossName") ~= nil
				h.FillColor = C.rgb(seal.aura)
				h.OutlineColor = C.rgb(seal.glow)
				h.FillTransparency = if boss then 0.35 else 0.6
				h.OutlineTransparency = if boss then 0 else 0.3
			elseif hl then
				hl:Destroy()
				auraMarks[m] = nil
			end
		end
	end
	for m, h in auraMarks do
		if m.Parent == nil then
			h:Destroy()
			auraMarks[m] = nil
		end
	end
end

------------------------------------------------------------------------------------------------- events

local function pulse(at: Vector3, radius: number, warn: number, i: number)
	local seal = C.SEALS[i] or C.SEALS[1]
	local glow, aura = C.rgb(seal.glow), C.rgb(seal.aura)
	local ring = disc(at, radius, glow, 0.55)
	local fill = disc(at, 0.3, aura, 0.25)
	TweenService:Create(fill, TweenInfo.new(warn, Enum.EasingStyle.Linear), {
		Size = Vector3.new(0.1, radius * 2, radius * 2),
	}):Play()
	task.delay(warn, function()
		ring:Destroy()
		fill:Destroy()
		local col = neon(
			Vector3.new(26, radius * 2, radius * 2),
			CFrame.new(at + Vector3.new(0, 13, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			glow,
			0.35,
			Enum.PartType.Cylinder
		)
		fade(col, 0.5, Vector3.new(34, radius * 2.2, radius * 2.2))
		local wave = disc(at, radius, glow, 0.1)
		fade(wave, 0.6, Vector3.new(0.08, radius * 3, radius * 3))
	end)
end

local itemGlow: Part? = nil

local function itemAppear(i: number, at: Vector3)
	local seal = C.SEALS[i] or C.SEALS[1]
	local glow = C.rgb(seal.glow)
	if itemGlow then
		itemGlow:Destroy()
	end
	local col = neon(
		Vector3.new(14, 3, 3),
		CFrame.new(at + Vector3.new(0, 6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		glow,
		0.75,
		Enum.PartType.Cylinder
	)
	local l = Instance.new("PointLight")
	l.Color = glow
	l.Range = 18
	l.Brightness = 3
	l.Parent = col
	itemGlow = col
	local flash = neon(Vector3.one * 2, CFrame.new(at), glow, 0, Enum.PartType.Ball)
	fade(flash, 0.7, Vector3.one * 14)
	banner("The " .. seal.item .. " lies on the altar", glow)
end

local function itemTaken(i: number, who: string)
	local seal = C.SEALS[i] or C.SEALS[1]
	local glow = C.rgb(seal.glow)
	if itemGlow then
		local at = itemGlow.Position
		itemGlow:Destroy()
		itemGlow = nil
		local flash = neon(Vector3.one * 2, CFrame.new(at), glow, 0, Enum.PartType.Ball)
		fade(flash, 0.9, Vector3.one * 26)
	end
	banner(string.format("%s took the %s", who, seal.item), glow)
end

local function beam(from: Vector3, to: Vector3)
	local d = (to - from).Magnitude
	if d < 0.1 then
		return
	end
	local cf = CFrame.lookAt(from, to) * CFrame.new(0, 0, -d / 2)
	local core = neon(Vector3.new(0.12, 0.12, d), cf, Color3.fromRGB(255, 225, 140), 0)
	local glowLine = neon(Vector3.new(0.4, 0.4, d), cf, Color3.fromRGB(160, 110, 255), 0.5)
	fade(core, 0.12)
	fade(glowLine, 0.2, Vector3.new(0.05, 0.05, d))
	local hit = neon(Vector3.one * 0.6, CFrame.new(to), Color3.fromRGB(200, 170, 255), 0.1, Enum.PartType.Ball)
	fade(hit, 0.25, Vector3.one * 2.4)
end

local function altarRise(at: Vector3)
	local col = neon(
		Vector3.new(400, 4, 4),
		CFrame.new(at + Vector3.new(0, 200, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(180, 140, 255),
		0.6,
		Enum.PartType.Cylinder
	)
	task.delay(25, function()
		fade(col, 2)
	end)
	banner("The Soul Altar has risen", Color3.fromRGB(200, 170, 255))
end

function SoulSealsFx.start()
	local folder = ReplicatedStorage:WaitForChild(C.FOLDER, 86400)
	if folder == nil then
		return
	end
	local event = folder:WaitForChild("Event", 86400) :: RemoteEvent
	event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
		if kind == "broken" then
			local seal = C.SEALS[a]
			if seal then
				banner(seal.name .. " breaks... the soul room opens", C.rgb(seal.glow))
			end
		elseif kind == "pulled" then
			local seal = C.SEALS[a]
			if seal then
				banner(seal.name:upper(), C.rgb(seal.glow))
			end
		elseif kind == "wave" then
			local seal = C.SEALS[folder:GetAttribute("Active") or 0]
			banner(string.format("WAVE %d / %d", a, C.WAVES), if seal then C.rgb(seal.glow) else Color3.new(1, 1, 1))
		elseif kind == "warden" then
			local seal = C.SEALS[a]
			if seal then
				banner(seal.warden:upper(), C.rgb(seal.glow))
			end
		elseif kind == "pulse" and typeof(a) == "Vector3" then
			pulse(a, b, c, d)
		elseif kind == "item" and typeof(b) == "Vector3" then
			itemAppear(a, b)
		elseif kind == "taken" then
			itemTaken(a, tostring(b))
		elseif kind == "home" then
			if itemGlow then
				itemGlow:Destroy()
				itemGlow = nil
			end
		elseif kind == "altar" and typeof(a) == "Vector3" then
			altarRise(a)
		elseif kind == "summon" then
			banner("THE SOUL ANSWERS", Color3.fromRGB(255, 215, 110))
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Brightness = 0.6
			cc.TintColor = Color3.fromRGB(220, 200, 255)
			cc.Parent = Lighting
			TweenService:Create(cc, TweenInfo.new(1.5), { Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
			task.delay(1.6, function()
				cc:Destroy()
			end)
		elseif kind == "shot" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			beam(a, b)
		end
	end)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local i = player:GetAttribute(C.ROOM_ATTRIBUTE)
		if typeof(i) == "number" and i > 0 then
			if roomSeal ~= i then
				enterRoom(i)
			end
			-- turn the room's rune rings
			local room = Workspace:FindFirstChild("SoulRoom_" .. C.SEALS[i].id)
			if room then
				for _, p in room:GetChildren() do
					local spin = p:GetAttribute("Spin")
					if p:IsA("BasePart") and typeof(spin) == "number" then
						p.CFrame = p.CFrame * CFrame.Angles(math.rad(spin) * dt, 0, 0)
					end
				end
			end
		elseif roomSeal ~= 0 then
			leaveRoom()
		end
		if itemGlow then
			itemGlow.CFrame = itemGlow.CFrame * CFrame.Angles(math.rad(40) * dt, 0, 0)
		end
		acc += dt
		if acc >= 0.25 then
			acc = 0
			local zombies = Workspace:FindFirstChild("Zombies")
			if zombies and (folder:GetAttribute("Active") or 0) ~= 0 then
				markZombies(zombies, folder:GetAttribute("WardenId") or 0)
			elseif next(auraMarks) then
				for _, h in auraMarks do
					h:Destroy()
				end
				table.clear(auraMarks)
			end
		end
	end)
end

return SoulSealsFx
