--!strict
-- ViewmodelHide (client, 2026-12-05): one place that hides the first-person gun while something else is in your hands
-- (the knife, a grenade). Each user sets its own token on/off; the gun is hidden while any token is on, and shown again
-- when the last one goes off. Re-applied every frame while hidden, because the viewmodel is rebuilt on weapon switch.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ViewmodelHide = {}

local tokens: { [string]: boolean } = {}
local wasHidden = false

local function apply(hidden: boolean)
	local cam = Workspace.CurrentCamera
	local vm = cam and cam:FindFirstChild("Viewmodel")
	if vm == nil then
		return
	end
	for _, d in vm:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

function ViewmodelHide.set(token: string, on: boolean)
	tokens[token] = if on then true else nil
end

function ViewmodelHide.isHidden(): boolean
	return next(tokens) ~= nil
end

RunService:BindToRenderStep("SoB_ViewmodelHide", Enum.RenderPriority.Camera.Value + 5, function()
	local hidden = next(tokens) ~= nil
	if hidden then
		apply(true)
	elseif wasHidden then
		apply(false)
	end
	wasHidden = hidden
end)

return ViewmodelHide
