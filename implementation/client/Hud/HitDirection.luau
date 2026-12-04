--!strict
-- HitDirection (UI pass 2026-12-04): when a zombie hits you, a red arc on a ring around the crosshair points toward
-- where the hit came from, and turns with the camera while it fades (so it keeps pointing at the zombie). The server
-- writes Player attributes HitFrom (attacker position, Vector3) and HitFromCount (bumped every hit, so the same
-- position still triggers). Presentation only. Pooled arcs, no image assets. Sizes / times [ROBLOX] HYPOTHESIS.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HitDirection = {}

local POOL = 4
local LIFETIME = 1.6 -- s, fully visible for the first 40 %
local RADIUS = 0.17 -- of screen height
local ARC_SIZE = Vector2.new(0.09, 0.022) -- of screen height
local COLOR = Color3.fromRGB(210, 24, 18)

export type Instance_ = { destroy: () -> () }

type Arc = { frame: Frame, born: number, from: Vector3? }

function HitDirection.new(overlay: Frame): Instance_
	local player = Players.LocalPlayer
	local holder = Instance.new("Frame")
	holder.Name = "HitDirection"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 30
	holder.Parent = overlay
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = holder

	local arcs: { Arc } = {}
	for i = 1, POOL do
		local f = Instance.new("Frame")
		f.Name = "Arc" .. i
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromScale(ARC_SIZE.X, ARC_SIZE.Y)
		f.BackgroundColor3 = COLOR
		f.BorderSizePixel = 0
		f.Visible = false
		f.ZIndex = 30
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = f
		local grad = Instance.new("UIGradient") -- brighter centre, fading tips
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = f
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(40, 0, 0)
		stroke.Thickness = 1
		stroke.Transparency = 0.4
		stroke.Parent = f
		f.Parent = holder
		table.insert(arcs, { frame = f, born = -math.huge, from = nil })
	end
	local nextArc = 1

	local function onHit()
		local from = player:GetAttribute("HitFrom")
		if typeof(from) ~= "Vector3" then
			return
		end
		local a = arcs[nextArc]
		nextArc = nextArc % POOL + 1
		a.from = from
		a.born = os.clock()
	end

	local conns: { RBXScriptConnection } = {}
	table.insert(conns, player:GetAttributeChangedSignal("HitFromCount"):Connect(onHit))
	table.insert(
		conns,
		RunService.RenderStepped:Connect(function()
			local cam = Workspace.CurrentCamera
			local now = os.clock()
			for _, a in arcs do
				local age = now - a.born
				if a.from == nil or age > LIFETIME or cam == nil then
					a.frame.Visible = false
					continue
				end
				-- angle of the attacker around the view, on the ground plane: 0 = in front (top of the ring)
				local cf = cam.CFrame
				local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				local to = (a.from :: Vector3) - cf.Position
				local flatTo = Vector3.new(to.X, 0, to.Z)
				if flatLook.Magnitude < 1e-3 or flatTo.Magnitude < 1e-3 then
					a.frame.Visible = false
					continue
				end
				local fl, ft = flatLook.Unit, flatTo.Unit
				local angle = math.atan2(fl:Cross(ft).Y, fl:Dot(ft)) -- + = to the left
				local x = 0.5 - math.sin(angle) * RADIUS * 1.0
				local y = 0.5 - math.cos(angle) * RADIUS
				a.frame.Position = UDim2.fromScale(x, y)
				a.frame.Rotation = -math.deg(angle)
				local fade = math.clamp((age - LIFETIME * 0.4) / (LIFETIME * 0.6), 0, 1)
				a.frame.BackgroundTransparency = 0.05 + 0.95 * fade
				a.frame.Visible = true
			end
		end)
	)

	return {
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			holder:Destroy()
		end,
	}
end

return HitDirection
