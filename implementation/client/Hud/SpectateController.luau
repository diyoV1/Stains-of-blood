--!strict
-- SpectateController (client, gap step 6, owner go 2026-12-05): while you are "Dead" (until the next round brings you
-- back), the camera follows a teammate who is still in the game (Alive first, then Downed), from behind their shoulder,
-- pulled in so it never goes through a wall. Click (gamepad R1 / L1) to watch the next / previous one. A label at the
-- top says who you are watching. With nobody left it says so (solo: the game-over screen takes over anyway).
-- Presentation only; the camera goes back to normal as soon as you are alive again.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpectateController = {}

local BACK = 9 -- studs behind the target
local UP = 3.2 -- studs above the target's root
local SIDE = 1.6 -- studs to the right (over-the-shoulder)
local SMOOTH = 0.18 -- 0..1 per frame toward the wanted camera

local started = false

local function candidates(me: Player): { Player }
	local alive, downed = {}, {}
	for _, p in Players:GetPlayers() do
		if p ~= me then
			local life = p:GetAttribute("LifeState")
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if root then
				if life == nil or life == "Alive" then
					table.insert(alive, p)
				elseif life == "Downed" then
					table.insert(downed, p)
				end
			end
		end
	end
	table.sort(alive, function(a, b)
		return a.UserId < b.UserId
	end)
	table.sort(downed, function(a, b)
		return a.UserId < b.UserId
	end)
	for _, p in downed do
		table.insert(alive, p)
	end
	return alive
end

function SpectateController.start(gui: ScreenGui?)
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	local screen = gui
	if screen == nil then
		local s = Instance.new("ScreenGui")
		s.Name = "SoB_Spectate"
		s.ResetOnSpawn = false
		s.IgnoreGuiInset = true
		s.DisplayOrder = 7
		s.Parent = player:WaitForChild("PlayerGui")
		screen = s
	end
	local label = Instance.new("TextLabel")
	label.Name = "Spectating"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.06)
	label.Size = UDim2.fromScale(0.5, 0.04)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(232, 222, 205)
	label.TextStrokeTransparency = 0.4
	label.Visible = false
	label.Parent = screen

	local watching: Player? = nil
	local active = false
	local camCF: CFrame? = nil
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	local function cycle(step: number)
		local list = candidates(player)
		if #list == 0 then
			watching = nil
			return
		end
		local idx = 0
		for i, p in list do
			if p == watching then
				idx = i
			end
		end
		idx = ((idx - 1 + step) % #list) + 1
		watching = list[idx]
	end

	local function onAction(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local back = input.KeyCode == Enum.KeyCode.ButtonL1 or input.UserInputType == Enum.UserInputType.MouseButton2
		cycle(if back then -1 else 1)
		return Enum.ContextActionResult.Sink
	end

	local function setActive(on: boolean)
		if on == active then
			return
		end
		active = on
		local cam = Workspace.CurrentCamera
		if on then
			watching = nil
			cycle(1)
			camCF = nil
			ContextActionService:BindActionAtPriority(
				"SoB_SpectateNext",
				onAction,
				false,
				Enum.ContextActionPriority.High.Value,
				Enum.UserInputType.MouseButton1,
				Enum.UserInputType.MouseButton2,
				Enum.KeyCode.ButtonR1,
				Enum.KeyCode.ButtonL1
			)
			if cam then
				cam.CameraType = Enum.CameraType.Scriptable
			end
		else
			ContextActionService:UnbindAction("SoB_SpectateNext")
			label.Visible = false
			watching = nil
			if cam then
				cam.CameraType = Enum.CameraType.Custom
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					cam.CameraSubject = humanoid
				end
			end
		end
	end

	RunService:BindToRenderStep("SoB_Spectate", Enum.RenderPriority.Camera.Value + 20, function()
		local dead = player:GetAttribute("LifeState") == "Dead" and player:GetAttribute("MenuOpen") ~= true
		setActive(dead)
		if not active then
			return
		end
		local cam = Workspace.CurrentCamera
		if cam == nil then
			return
		end
		cam.CameraType = Enum.CameraType.Scriptable
		-- the watched player left / died: pick another
		local w = watching
		local wLife = w and w:GetAttribute("LifeState")
		if w == nil or w.Parent == nil or wLife == "Dead" or w.Character == nil then
			cycle(1)
			w = watching
		end
		local root = w and w.Character and w.Character:FindFirstChild("HumanoidRootPart")
		if w == nil or root == nil or not root:IsA("BasePart") then
			label.Text = "NO ONE LEFT TO WATCH"
			label.Visible = true
			return
		end
		label.Text = string.format("SPECTATING %s   ·   CLICK FOR NEXT", string.upper(w.DisplayName))
		label.Visible = true
		local yaw = CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
		local focus = root.Position + Vector3.new(0, 1.8, 0)
		local wanted = root.Position + yaw:VectorToWorldSpace(Vector3.new(SIDE, UP, BACK))
		local ignore: { Instance } = { cam, w.Character :: Model }
		if player.Character then
			table.insert(ignore, player.Character)
		end
		rayParams.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(focus, wanted - focus, rayParams)
		if hit then
			wanted = hit.Position + (focus - hit.Position).Unit * 0.6
		end
		local target = CFrame.lookAt(wanted, focus)
		camCF = if camCF then (camCF :: CFrame):Lerp(target, SMOOTH) else target
		cam.CFrame = camCF :: CFrame
	end)
end

return SpectateController
