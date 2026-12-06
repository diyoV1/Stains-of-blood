--!strict
-- Minimap (top-left): top-down, north up. The map shape is built at runtime from the map's own markers
-- (tags "Zone" and "Door" under Workspace.Map, architecture/map-markers.md), so it works on any map.
-- The local player is an arrow (rotates with the character's facing); live zombies are red dots (models in
-- Workspace.Zombies without the Dead attribute). No Workspace.Map / no zones -> the minimap stays hidden.
-- Dots and doors update at ~10 Hz; the arrow every frame. Dot count is capped (nearest zombies win).
-- Client presentation only: reads positions and attributes the server already replicated.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HudMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudMath"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local Minimap = {}

export type Instance_ = {
	step: (dt: number) -> (),
	destroy: () -> (),
}

type Shape = {
	instance: Instance,
	isDoor: boolean,
	cx: number,
	cz: number,
	sx: number,
	sz: number,
	rotation: number,
	hx: number, -- half extent in world X of the rotated rectangle
	hz: number,
}

local player = Players.LocalPlayer

local function describeShape(inst: Instance, isDoor: boolean): Shape?
	local cf: CFrame
	local size: Vector3
	if inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	elseif inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	else
		return nil
	end
	local r, l = cf.RightVector, cf.LookVector
	return {
		instance = inst,
		isDoor = isDoor,
		cx = cf.Position.X,
		cz = cf.Position.Z,
		sx = size.X,
		sz = size.Z,
		rotation = HudMath.rectRotationDegrees(r.X, r.Z),
		hx = (math.abs(r.X) * size.X + math.abs(l.X) * size.Z) / 2,
		hz = (math.abs(r.Z) * size.X + math.abs(l.Z) * size.Z) / 2,
	}
end

local function collectShapes(map: Instance): { Shape }
	local shapes: { Shape } = {}
	for _, tag in { HudConfig.TAG_ZONE, HudConfig.TAG_DOOR } do
		local isDoor = tag == HudConfig.TAG_DOOR
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsDescendantOf(map) then
				local shape = describeShape(inst, isDoor)
				if shape then
					table.insert(shapes, shape)
				end
			end
		end
	end
	return shapes
end

function Minimap.new(root: Frame, touch: boolean): Instance_
	local sizeY = if touch then HudConfig.MINIMAP_TOUCH_SIZE_Y else HudConfig.MINIMAP_SIZE_Y
	local box = HudUi.panel({
		name = "Minimap",
		parent = root,
		size = UDim2.fromScale(sizeY, sizeY),
		position = UDim2.fromScale(1 - HudConfig.MARGIN, HudConfig.MARGIN * 1.8), -- D-116: top-right
		anchor = Vector2.new(1, 0),
		transparency = 0.25,
		zindex = 2,
	})
	box.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = box

	local content = HudUi.frame({ name = "Content", parent = box, transparency = 1, zindex = 3 })
	content.ClipsDescendants = true
	local shapeLayer = HudUi.frame({ name = "Shapes", parent = content, transparency = 1, zindex = 3 })
	local dotLayer = HudUi.frame({ name = "Dots", parent = content, transparency = 1, zindex = 5 })

	-- player arrow: a kite (diamond head + short tail) that points up at rotation 0
	local arrow = HudUi.frame({
		name = "Arrow",
		parent = content,
		size = UDim2.fromScale(HudConfig.MINIMAP_ARROW_SIZE, HudConfig.MINIMAP_ARROW_SIZE),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		transparency = 1,
		zindex = 7,
	})
	local head = HudUi.frame({
		name = "Head",
		parent = arrow,
		size = UDim2.fromScale(0.55, 0.55),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.3),
		color = HudConfig.COLOR_BONE,
		zindex = 8,
		rotation = 45,
	})
	HudUi.stroke(head, Color3.fromRGB(8, 3, 3), 1)
	HudUi.frame({
		name = "Tail",
		parent = arrow,
		size = UDim2.fromScale(0.18, 0.5),
		anchor = Vector2.new(0.5, 0),
		position = UDim2.fromScale(0.5, 0.45),
		color = HudConfig.COLOR_BONE,
		zindex = 8,
	})

	local shapes: { Shape } = {}
	local shapeFrames: { Frame } = {}
	local fit: HudMath.Fit? = nil
	local minX, minZ = 0, 0
	local dots: { Frame } = {}
	local retryTimer = 0
	local retries = 0
	local tickAcc = 0
	local alive = true

	local function build(): boolean
		local map = Workspace:FindFirstChild(HudConfig.MAP_FOLDER_NAME)
		if not map then
			return false
		end
		local found = collectShapes(map)
		local hasZone = false
		for _, s in found do
			if not s.isDoor then
				hasZone = true
				break
			end
		end
		if not hasZone then
			return false
		end
		local loX, loZ, hiX, hiZ = math.huge, math.huge, -math.huge, -math.huge
		for _, s in found do
			loX, hiX = math.min(loX, s.cx - s.hx), math.max(hiX, s.cx + s.hx)
			loZ, hiZ = math.min(loZ, s.cz - s.hz), math.max(hiZ, s.cz + s.hz)
		end
		minX, minZ = loX, loZ
		local f = HudMath.fitBounds(loX, loZ, hiX, hiZ, HudConfig.MINIMAP_PADDING)
		fit = f
		shapes = found
		for _, s in found do
			local u, v = HudMath.project(f, minX, minZ, s.cx, s.cz)
			local frame = HudUi.frame({
				name = if s.isDoor then "Door" else "Zone",
				parent = shapeLayer,
				size = UDim2.fromScale(HudMath.studsToMap(f, s.sx), HudMath.studsToMap(f, s.sz)),
				position = UDim2.fromScale(u, v),
				anchor = Vector2.new(0.5, 0.5),
				color = if s.isDoor then HudConfig.COLOR_EMBER else HudConfig.COLOR_ASH,
				transparency = if s.isDoor then 0.7 else 0.88,
				zindex = if s.isDoor then 4 else 3,
				rotation = s.rotation,
			})
			HudUi.stroke(
				frame,
				if s.isDoor then HudConfig.COLOR_EMBER else HudConfig.COLOR_ASH,
				if s.isDoor then 2 else 1,
				if s.isDoor then 0 else 0.35
			)
			table.insert(shapeFrames, frame)
		end
		box.Visible = true
		return true
	end

	for i = 1, HudConfig.MINIMAP_MAX_ZOMBIE_DOTS do
		local d = HudUi.frame({
			name = "Zombie",
			parent = dotLayer,
			size = UDim2.fromScale(HudConfig.MINIMAP_DOT_SIZE, HudConfig.MINIMAP_DOT_SIZE),
			anchor = Vector2.new(0.5, 0.5),
			color = HudConfig.COLOR_BLOOD_BRIGHT,
			zindex = 6,
		})
		HudUi.corner(d, 0.5)
		d.Visible = false
		dots[i] = d
	end

	local function playerPosition(): (Vector3?, Vector3?)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position, hrp.CFrame.LookVector
		end
		return nil, nil
	end

	local function updateArrow()
		local f = fit
		local pos, look = playerPosition()
		if not f or not pos or not look then
			arrow.Visible = false
			return
		end
		local u, v = HudMath.project(f, minX, minZ, pos.X, pos.Z)
		arrow.Visible = true
		arrow.Position = UDim2.fromScale(math.clamp(u, 0.02, 0.98), math.clamp(v, 0.02, 0.98))
		arrow.Rotation = HudMath.headingDegrees(look.X, look.Z)
	end

	local function updateSlow()
		local f = fit
		if not f then
			return
		end
		for i, s in shapes do
			if s.isDoor then
				local inst = s.instance
				local open = inst.Parent == nil or inst:GetAttribute(HudConfig.DOOR_OPEN_ATTRIBUTE) == true
				shapeFrames[i].Visible = not open
			end
		end

		local pos = playerPosition()
		local list: { { u: number, v: number, d2: number } } = {}
		local folder = Workspace:FindFirstChild(HudConfig.ZOMBIE_FOLDER_NAME)
		if folder then
			for _, model in folder:GetChildren() do
				if model:IsA("Model") and model:GetAttribute(HudConfig.DEAD_ATTRIBUTE) ~= true then
					local p = model:GetPivot().Position
					local u, v = HudMath.project(f, minX, minZ, p.X, p.Z)
					if HudMath.insideMap(u, v) then
						local d2 = if pos then (p.X - pos.X) ^ 2 + (p.Z - pos.Z) ^ 2 else 0
						table.insert(list, { u = u, v = v, d2 = d2 })
					end
				end
			end
		end
		if #list > #dots then
			table.sort(list, function(a, b)
				return a.d2 < b.d2
			end)
		end
		for i, dot in dots do
			local z = list[i]
			if z then
				dot.Position = UDim2.fromScale(z.u, z.v)
				dot.Visible = true
			else
				dot.Visible = false
			end
		end
	end

	local self: Instance_ = {
		step = function(dt: number)
			if not alive then
				return
			end
			if not fit then
				retryTimer += dt
				if retryTimer >= HudConfig.MINIMAP_RETRY_INTERVAL and retries < HudConfig.MINIMAP_MAX_RETRIES then
					retryTimer = 0
					retries += 1
					build()
				end
				return
			end
			updateArrow()
			tickAcc += dt
			if tickAcc >= HudConfig.MINIMAP_UPDATE_INTERVAL then
				tickAcc = 0
				updateSlow()
			end
		end,
		destroy = function()
			alive = false
			box:Destroy()
		end,
	}
	-- first attempt immediately; later attempts are retried from step()
	build()
	return self
end

return Minimap
