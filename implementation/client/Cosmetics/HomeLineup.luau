--!strict
-- HomeLineup (D-119, client): the party lineup on the HOME (main menu) stage. Up to 4 pads (8 in Versus, two rows)
-- in front of the menu camera; you stand on the first pad, then your party (Lobby place: ReplicatedStorage.Parties) or
-- the other players on this server (match place). Each one is an AvatarRig with their aura, MAIN GUN (camo + kit) and
-- banner plaque (name, title, emblem, rank, READY). Empty pads glow and say "+ INVITE". Rebuilds a pad only when what it
-- shows changes (checked every second). Client-only presentation.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local C = require(Shared:WaitForChild("CosmeticsConfig"))
local AvatarRig = require(script.Parent:WaitForChild("AvatarRig"))

local HomeLineup = {}

export type Lineup = { destroy: () -> () }

local me = Players.LocalPlayer

local function decode(v: any): { number }
	if type(v) ~= "string" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v)
	return if ok and type(t) == "table" then t else {}
end

-- who stands where: list of { player, ready, leader }, and how many pads
local function members(): ({ { player: Player, ready: string?, leader: boolean } }, number)
	local out = {}
	local isLobby = ReplicatedStorage:GetAttribute("GameMode") == "Lobby"
	local partyId = me:GetAttribute("PartyId")
	local parties = ReplicatedStorage:FindFirstChild(LobbyConfig.PARTIES_FOLDER)
	local party = if isLobby and type(partyId) == "string" and parties then parties:FindFirstChild(partyId) else nil
	if party then
		local ids = decode(party:GetAttribute("Members"))
		local ready = decode(party:GetAttribute("Ready"))
		local leader = party:GetAttribute("Leader")
		local order = { me.UserId }
		for _, uid in ids do
			if uid ~= me.UserId then
				table.insert(order, uid)
			end
		end
		for _, uid in order do
			local p = Players:GetPlayerByUserId(uid)
			if p then
				table.insert(out, {
					player = p,
					ready = if uid == leader
						then "LEADER"
						elseif table.find(ready, uid) then "READY ✔"
						else "not ready",
					leader = uid == leader,
				})
			end
		end
		local max = party:GetAttribute("Max")
		return out, if type(max) == "number" then math.min(max, 8) else 4
	end
	table.insert(out, { player = me, ready = nil, leader = false })
	for _, p in Players:GetPlayers() do
		if p ~= me and #out < 4 then
			table.insert(out, { player = p, ready = nil, leader = false })
		end
	end
	return out, 4
end

local function signature(p: Player, ready: string?): string
	local parts = { tostring(p.UserId), tostring(ready) }
	for _, k in { "aura", "title", "emblem" } do
		table.insert(parts, tostring(p:GetAttribute(C.ATTRIBUTE_PREFIX .. k)))
	end
	for _, k in { C.MAIN_GUN_ATTRIBUTE, "Camos", "Kits", "Banner", "Rank" } do
		table.insert(parts, tostring(p:GetAttribute(k)))
	end
	return table.concat(parts, "|")
end

-- pad position i (1..8): front row of 4 left-to-right, back row behind and shifted
local function padPosition(origin: Vector3, i: number): Vector3
	local row = if i <= 4 then 0 else 1
	local col = (i - 1) % 4
	-- between the menu column (left) and the records panel (right), close to the camera (it sits at z ~ +26)
	return origin + Vector3.new(-3.2 + col * 3.4 + row * 1.7, 0, 10 - row * 4)
end

function HomeLineup.start(origin: Vector3): Lineup
	local folder = Instance.new("Folder")
	folder.Name = "SoB_HomeLineup"
	folder.Parent = Workspace
	local pads: { [number]: { part: BasePart, label: BillboardGui } } = {}
	local rigs: { [number]: { rig: AvatarRig.Rig?, sig: string } } = {}
	local alive = true
	-- D-134: a click near someone in the line-up opens their profile card (MenuController watches ViewProfile)
	local clicks = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local tap = input.UserInputType == Enum.UserInputType.Touch
		if processed or not (tap or input.UserInputType == Enum.UserInputType.MouseButton1) then
			return
		end
		local camera = Workspace.CurrentCamera
		for i, slot in rigs do
			local uid = slot.rig and tonumber(string.match(slot.sig, "^%d+"))
			if camera and uid then
				local at, seen = camera:WorldToScreenPoint(padPosition(origin, i) + Vector3.new(0, 3.5, 0))
				local dx = math.abs(at.X - input.Position.X)
				local dy = math.abs(at.Y - input.Position.Y)
				if seen and dx < camera.ViewportSize.X * 0.06 and dy < camera.ViewportSize.Y * 0.28 then
					me:SetAttribute("ViewProfile", uid)
					return
				end
			end
		end
	end)

	local function makePad(i: number)
		local pos = padPosition(origin, i)
		local p = Instance.new("Part")
		p.Name = "Pad" .. i
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.4, 3.2, 3.2)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Slate
		p.Color = Color3.fromRGB(45, 38, 36)
		p.Parent = folder
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.42, 3.45, 3.45)
		ring.CFrame = p.CFrame
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(200, 40, 25)
		ring.Transparency = 0.35
		ring.Parent = folder
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 90, 40)
		l.Range = 7
		l.Brightness = 1.2
		l.Parent = p
		-- D-138: a soft warm-white lamp in front, so whoever stands here is seen in their own colours
		local lamp = Instance.new("Part")
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanQuery = false
		lamp.CanTouch = false
		lamp.Transparency = 1
		lamp.Size = Vector3.one * 0.2
		lamp.CFrame = CFrame.lookAt(pos + Vector3.new(1, 6, 7), pos + Vector3.new(0, 3.2, 0))
		lamp.Parent = p
		local key = Instance.new("SpotLight")
		key.Face = Enum.NormalId.Front
		key.Angle = 40
		key.Range = 14
		key.Brightness = 1.1
		key.Color = Color3.fromRGB(255, 228, 205)
		key.Parent = lamp
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromScale(2.6, 0.7)
		b.StudsOffset = Vector3.new(0, 2.2, 0)
		b.Adornee = p
		b.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "+ INVITE"
		t.TextScaled = true
		t.Font = Enum.Font.GothamBlack
		t.TextColor3 = Color3.fromRGB(255, 120, 60)
		t.TextStrokeTransparency = 0.3
		t.Parent = b
		b.Parent = folder
		pads[i] = { part = p, label = b }
	end

	local function refresh()
		local list, count = members()
		for i = 1, 8 do
			if i <= count and pads[i] == nil then
				makePad(i)
			elseif i > count and pads[i] then
				pads[i].part:Destroy()
				pads[i].label:Destroy()
				pads[i] = nil
			end
			local m = list[i]
			local slot = rigs[i] or { rig = nil, sig = "" }
			rigs[i] = slot
			local sig = if m and i <= count then signature(m.player, m.ready) else ""
			if sig ~= slot.sig then
				if slot.rig then
					(slot.rig :: AvatarRig.Rig).destroy()
					slot.rig = nil
				end
				slot.sig = sig
				if sig ~= "" and m then
					local pos = padPosition(origin, i)
					local cf = CFrame.lookAt(pos + Vector3.new(0, 3, 0), pos + Vector3.new(0, 3, 30))
					local rig = AvatarRig.build(m.player, cf, folder)
					if rig and alive and slot.sig == sig then
						-- stand on the pad: move the model so its lowest point sits on the pad top
						local box, size = rig.model:GetBoundingBox()
						local bottom = box.Position.Y - size.Y / 2
						rig.model:PivotTo(rig.model:GetPivot() + Vector3.new(0, pos.Y + 0.4 - bottom, 0))
						AvatarRig.dressFromPlayer(rig, m.player, m.ready, m.leader)
						slot.rig = rig
					elseif rig then
						rig.destroy()
					end
				end
			end
			if pads[i] then
				pads[i].label.Enabled = slot.sig == ""
			end
		end
	end

	task.spawn(function()
		while alive do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[HomeLineup] " .. tostring(err))
			end
			task.wait(1)
		end
	end)

	return {
		destroy = function()
			alive = false
			clicks:Disconnect()
			for _, slot in rigs do
				if slot.rig then
					(slot.rig :: AvatarRig.Rig).destroy()
				end
			end
			folder:Destroy()
		end,
	}
end

return HomeLineup
