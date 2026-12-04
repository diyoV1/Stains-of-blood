--!strict
-- GrenadeController (client, 2026-12-04): T (gamepad R1) throws a frag grenade where you look. Sends intent only
-- (camera position + look direction); GrenadeService checks everything and runs the grenade. Ignored in menus, while
-- typing, or with no grenades left (the server re-checks anyway).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Grenade = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GrenadeConfig"))
local C = Grenade.config

local GrenadeController = {}

local started = false

function GrenadeController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 30)
		local remote = folder and folder:WaitForChild(C.THROW_REMOTE, 10)
		if remote == nil or not remote:IsA("RemoteEvent") then
			warn("[GrenadeController] no throw remote")
			return
		end
		local throw = remote :: RemoteEvent
		local lastLocal = 0
		ContextActionService:BindAction(
			"SoB_Grenade",
			function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
				if state ~= Enum.UserInputState.Begin then
					return Enum.ContextActionResult.Pass
				end
				if player:GetAttribute("MenuOpen") == true then
					return Enum.ContextActionResult.Pass
				end
				local count = player:GetAttribute(C.ATTRIBUTE)
				if type(count) ~= "number" or count < 1 or os.clock() - lastLocal < C.COOLDOWN then
					return Enum.ContextActionResult.Sink
				end
				local cam = Workspace.CurrentCamera
				if cam == nil then
					return Enum.ContextActionResult.Sink
				end
				lastLocal = os.clock()
				throw:FireServer(cam.CFrame.Position, cam.CFrame.LookVector)
				return Enum.ContextActionResult.Sink
			end,
			false,
			(Enum.KeyCode :: any)[C.KEY],
			(Enum.KeyCode :: any)[C.GAMEPAD_KEY]
		)
	end)
end

return GrenadeController
