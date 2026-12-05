--!strict
-- HexballKey (client, gap step 16, 2026-12-05): the hexball key (SETTINGS > KEY BINDS, default X; gamepad D-pad right)
-- asks the server to use the activated hexball you hold (GumRemotes.Activate, no arguments). The server checks
-- everything (GumService). Stone Skin shows a grey screen edge while it lasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GumConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GumConfig"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))

local HexballKey = {}
local started = false

function HexballKey.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote: RemoteEvent? = nil
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(GumConfig.REMOTES_FOLDER, 60)
		local r = folder and folder:WaitForChild(GumConfig.ACTIVATE_REMOTE, 30)
		if r and r:IsA("RemoteEvent") then
			remote = r
		end
	end)
	KeyBind.bind(
		"SoB_Hexball",
		GumConfig.KEY_ACTION,
		function(_n: string, state: Enum.UserInputState, _i: InputObject): Enum.ContextActionResult
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				if player:GetAttribute(GumConfig.HELD_ATTRIBUTE) == nil then
					return Enum.ContextActionResult.Pass
				end
				if remote then
					remote:FireServer()
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ (Enum.KeyCode :: any)[GumConfig.GAMEPAD_KEY] }
	)

	-- Stone Skin: grey vignette while active
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_StoneSkin"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	local edge = Instance.new("Frame")
	edge.Size = UDim2.fromScale(1, 1)
	edge.BackgroundTransparency = 1
	edge.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(170, 170, 180)
	stroke.Thickness = 18
	stroke.Transparency = 1
	stroke.Parent = edge
	RunService.RenderStepped:Connect(function()
		local untilAt = player:GetAttribute("StoneSkinUntil")
		local left = if type(untilAt) == "number" then untilAt - Workspace:GetServerTimeNow() else 0
		stroke.Transparency = if left > 0 then 0.35 + 0.25 * math.sin(os.clock() * 6) else 1
	end)
end

return HexballKey
