--!strict
-- ThirdPerson (client, D-138): a key that switches the camera to over the shoulder and back.
-- The whole game aims from the first-person camera, so that stays the truth: the camera moves behind the shoulder only
-- for drawing (last render step) and goes back to the eyes before anything else runs (PreAnimation). The moved camera
-- looks at what the eyes look at, so the crosshair stays right. Off in Versus (no looking round corners), in cutscenes,
-- in the menu and while down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
local ViewmodelHide = require(script.Parent.Parent:WaitForChild("Weapon"):WaitForChild("ViewmodelHide"))

local ThirdPerson = {}

local SIDE, UP, BACK = 1.7, 0.7, 6.5 -- studs behind the eyes
local AIM_SIDE, AIM_BACK = 1.4, 3.2 -- closer while aiming
local WALL = 0.4 -- studs kept from a wall
local MIN_AIM = 12 -- studs: the crosshair never converges closer than this

local started = false
local wanted = false
local showing = false
local eye: CFrame? = nil
local back = 0
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

local me = Players.LocalPlayer

local function allowed(): boolean
	local cam = Workspace.CurrentCamera
	local life = me:GetAttribute("LifeState")
	return wanted
		and cam ~= nil
		and cam.CameraType == Enum.CameraType.Custom
		and me:GetAttribute("MenuOpen") ~= true
		and (life == nil or life == "Alive")
end

-- Your own body: drawn (true) or hidden like in first person (false).
local function body(visible: boolean)
	local character = me.Character
	if character == nil then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if visible then 0 else 1
		end
	end
end

local function stop()
	if showing then
		showing = false
		back = 0
		ViewmodelHide.set("third", false)
		me:SetAttribute("ThirdPerson", nil)
		body(false)
	end
end

local function onFrame(dt: number)
	eye = nil
	if not allowed() then
		stop()
		return
	end
	showing = true
	ViewmodelHide.set("third", true)
	me:SetAttribute("ThirdPerson", true) -- read by TurnedController (its hands hide)
	body(true)
	local cam = Workspace.CurrentCamera :: Camera
	local from = cam.CFrame
	eye = from
	rp.FilterDescendantsInstances = { cam, me.Character :: any }
	local aiming = me:GetAttribute("Aiming") == true
	back += ((if aiming then AIM_BACK else BACK) - back) * math.min(1, dt * 12)
	local offset = from:VectorToWorldSpace(Vector3.new(if aiming then AIM_SIDE else SIDE, UP, back))
	local wall = Workspace:Spherecast(from.Position, WALL, offset, rp)
	local at = from.Position + (if wall then offset.Unit * math.max(wall.Distance - 0.1, 0) else offset)
	local hit = Workspace:Raycast(from.Position, from.LookVector * 500, rp)
	local goal = from.Position + from.LookVector * math.max(if hit then hit.Distance else 500, MIN_AIM)
	cam.CFrame = CFrame.lookAt(at, goal, from.UpVector)
end

function ThirdPerson.start()
	if started or ReplicatedStorage:GetAttribute("GameMode") == "Deathmatch" then
		return
	end
	started = true
	KeyBind.bind("SoB_ThirdPerson", "thirdPerson", function(_name, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			wanted = not wanted
		end
		return Enum.ContextActionResult.Pass
	end, false, {})
	RunService:BindToRenderStep("SoB_ThirdPerson", Enum.RenderPriority.Last.Value + 1, onFrame)
	RunService.PreAnimation:Connect(function()
		local cf = eye
		local cam = Workspace.CurrentCamera
		if cf and cam and cam.CameraType == Enum.CameraType.Custom then
			eye = nil
			cam.CFrame = cf
		end
	end)
end

return ThirdPerson
