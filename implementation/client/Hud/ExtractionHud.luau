--!strict
-- ExtractionHud (client, D-124): one line under the top of the screen while a rescue matters
-- (ReplicatedStorage.Extraction, server ExtractionService):
--   Inbound  -> "RESCUE INBOUND  1:42  ·  landing zone 86 m"
--   Boarding -> "BOARD NOW  0:12  ·  landing zone 9 m"  (green when you are inside the circle)
-- plus a small hint the first rounds the radio is ready. Display only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ex = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ExtractionConfig"))
local C, L = Ex.config, Ex.logic

local ExtractionHud = {}
local started = false

function ExtractionHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local folder = ReplicatedStorage:WaitForChild(C.FOLDER, 60)
	if folder == nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Extraction"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 52
	gui.IgnoreGuiInset = true
	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0.115)
	line.Size = UDim2.fromScale(0.5, 0.04)
	line.BackgroundColor3 = Color3.fromRGB(16, 8, 6)
	line.BackgroundTransparency = 0.35
	line.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	line.TextScaled = true
	line.TextColor3 = Color3.fromRGB(255, 170, 110)
	line.TextStrokeTransparency = 0.4
	line.Visible = false
	line.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = line
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.02, 0)
	pad.PaddingRight = UDim.new(0.02, 0)
	pad.Parent = line
	gui.Parent = player:WaitForChild("PlayerGui")

	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local state = folder:GetAttribute("State")
		local showMenu = player:GetAttribute("MenuOpen") == true
		if showMenu or (state ~= "Inbound" and state ~= "Boarding") then
			line.Visible = false
			return
		end
		local endsAt = folder:GetAttribute("EndsAt")
		local left = if type(endsAt) == "number" then endsAt - Workspace:GetServerTimeNow() else 0
		local point = folder:GetAttribute("Point")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local distText = ""
		local inside = false
		if typeof(point) == "Vector3" and root and root:IsA("BasePart") then
			local d = root.Position - point
			inside = L.inside(d.X, d.Y, d.Z)
			distText = if inside
				then "  ·  YOU ARE IN"
				else string.format("  ·  landing zone %d m", math.floor(Vector3.new(d.X, 0, d.Z).Magnitude + 0.5))
		end
		line.Visible = true
		if state == "Inbound" then
			line.Text = "RESCUE INBOUND  " .. L.clock(left) .. distText
			line.TextColor3 = Color3.fromRGB(255, 170, 110)
		else
			line.Text = "BOARD NOW  " .. L.clock(left) .. distText
			line.TextColor3 = if inside then Color3.fromRGB(130, 255, 150) else Color3.fromRGB(255, 90, 70)
		end
	end)
end

return ExtractionHud
