--!strict
-- ThermalSight (client, D-122): the Cold Eye scope's view. While you aim with it, the world goes cold blue-grey and
-- the dead (zombies in Workspace.Zombies) and other players glow as pale shapes, so they read through dark rooms,
-- smoke and fog. Walls still hide them (Highlight DepthMode Occluded): no seeing through walls.
--   ThermalSight.update(on)   call every frame from WeaponController (on = thermal sight and mostly aimed in)
-- Roblox draws at most 31 Highlights at once [ROBLOX], so only the nearest MAX_SHOWN targets glow.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ThermalSight = {}

local MAX_SHOWN = 24
local RANGE = 300 -- studs
local SCAN_EVERY = 0.2 -- seconds
local HOT = Color3.fromRGB(235, 245, 255)

local on = false
local lastScan = 0
local shown: { [Model]: Highlight } = {}
local tint: ColorCorrectionEffect? = nil

local function clear()
	for _, h in shown do
		h:Destroy()
	end
	table.clear(shown)
	if tint then
		tint:Destroy()
		tint = nil
	end
end

local function targets(origin: Vector3): { Model }
	local list: { { m: Model, d: number } } = {}
	local function consider(m: Instance)
		if not m:IsA("Model") or m:GetAttribute("Dead") == true then
			return
		end
		local root = m:FindFirstChild("HumanoidRootPart")
		local hum = m:FindFirstChildOfClass("Humanoid")
		if root == nil or not root:IsA("BasePart") or (hum and hum.Health <= 0) then
			return
		end
		local d = (root.Position - origin).Magnitude
		if d <= RANGE then
			table.insert(list, { m = m, d = d })
		end
	end
	local zombies = Workspace:FindFirstChild("Zombies")
	if zombies then
		for _, m in zombies:GetChildren() do
			consider(m)
		end
	end
	local me = Players.LocalPlayer
	for _, p in Players:GetPlayers() do
		if p ~= me and p.Character then
			consider(p.Character)
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local out = {}
	for i = 1, math.min(#list, MAX_SHOWN) do
		out[i] = list[i].m
	end
	return out
end

function ThermalSight.update(want: boolean)
	if want ~= on then
		on = want
		if not on then
			clear()
			return
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SoB_ThermalTint"
		cc.TintColor = Color3.fromRGB(165, 200, 235)
		cc.Saturation = -0.85
		cc.Contrast = 0.3
		cc.Brightness = -0.05
		cc.Parent = Lighting
		tint = cc
		lastScan = 0
	end
	if not on then
		return
	end
	local now = os.clock()
	if now - lastScan < SCAN_EVERY then
		return
	end
	lastScan = now
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local keep: { [Model]: boolean } = {}
	for _, m in targets(camera.CFrame.Position) do
		keep[m] = true
		if shown[m] == nil or shown[m].Parent == nil then
			local h = Instance.new("Highlight")
			h.Name = "SoB_Thermal"
			h.FillColor = HOT
			h.FillTransparency = 0.1
			h.OutlineColor = Color3.new(1, 1, 1)
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = m
			h.Parent = m
			shown[m] = h
		end
	end
	for m, h in shown do
		if not keep[m] then
			h:Destroy()
			shown[m] = nil
		end
	end
end

return ThermalSight
