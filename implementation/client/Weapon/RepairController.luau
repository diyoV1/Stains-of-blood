--!strict
-- RepairController (client, 2026-12-05, owner: "holding F for repair ... add an animation for repairing").
-- While the server's "Repairing" attribute is set (BarricadeService repair loop, one board per REPAIR_INTERVAL):
--   * the gun is lowered (ViewmodelHide "repair") and a board + hammer come up in first person: the board lifts into
--     place, the hammer strikes twice per board, in step with the server's "RepairBoardAt" time;
--   * a centre line "REPAIRING — keep holding F" with a bar that fills once per board, so it is clear the hold
--     continues (Roblox's prompt fades out once its short hold completes, which made it look finished).
-- Presentation only; the server decides every board.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BarricadeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BarricadeConfig"))
local ViewmodelHide = require(script.Parent:WaitForChild("ViewmodelHide"))

local RepairController = {}
local started = false

local function part(model: Model, name: string, size: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

local function buildTools(): (Model, Part, Part, Part)
	local m = Instance.new("Model")
	m.Name = "RepairTools"
	local board = part(m, "Board", Vector3.new(1.2, 0.2, 0.06), Color3.fromRGB(110, 78, 48), Enum.Material.WoodPlanks)
	local handle = part(m, "Handle", Vector3.new(0.07, 0.07, 0.55), Color3.fromRGB(86, 58, 34), Enum.Material.Wood)
	local head = part(m, "Head", Vector3.new(0.2, 0.09, 0.09), Color3.fromRGB(70, 70, 74), Enum.Material.Metal)
	return m, board, handle, head
end

function RepairController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	-- centre prompt
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Repair"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.56)
	label.Size = UDim2.fromScale(0.4, 0.035)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(240, 225, 210)
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
	local barBack = Instance.new("Frame")
	barBack.AnchorPoint = Vector2.new(0.5, 0)
	barBack.Position = UDim2.fromScale(0.5, 0.585)
	barBack.Size = UDim2.fromScale(0.16, 0.008)
	barBack.BackgroundColor3 = Color3.fromRGB(30, 14, 12)
	barBack.BorderSizePixel = 0
	barBack.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(214, 150, 70)
	bar.BorderSizePixel = 0
	bar.Parent = barBack
	gui.Parent = player:WaitForChild("PlayerGui")

	local tools: Model? = nil
	local board: Part?, handle: Part?, head: Part? = nil, nil, nil

	local function keyText(): string
		local t = UserInputService:GetLastInputType()
		if t == Enum.UserInputType.Touch then
			return "the button"
		end
		if string.sub(t.Name, 1, 7) == "Gamepad" then
			return "X"
		end
		return "F"
	end

	RunService:BindToRenderStep("SoB_Repair", Enum.RenderPriority.Camera.Value + 5, function()
		local repairing = player:GetAttribute("Repairing") ~= nil
		local cam = Workspace.CurrentCamera
		if not repairing or cam == nil then
			if tools then
				tools:Destroy()
				tools = nil
				ViewmodelHide.set("repair", false)
			end
			gui.Enabled = false
			return
		end
		if tools == nil then
			local m, b, h, hd = buildTools()
			tools, board, handle, head = m, b, h, hd
			m.Parent = cam
			ViewmodelHide.set("repair", true)
		end
		gui.Enabled = true
		label.Text = "REPAIRING — keep holding " .. keyText()
		local at = player:GetAttribute("RepairBoardAt")
		local interval = BarricadeConfig.REPAIR_INTERVAL
		local since = if type(at) == "number" then Workspace:GetServerTimeNow() - at else 0
		local f = math.clamp(since / interval, 0, 1)
		bar.Size = UDim2.fromScale(f, 1)
		-- board: lifts up into place over the first 40 % of a board, then held while it is nailed
		local lift = math.clamp(f / 0.4, 0, 1)
		local eased = 1 - (1 - lift) ^ 3
		local base = cam.CFrame;
		(board :: Part).CFrame = base
			* CFrame.new(-0.1, -1.2 + 0.45 * eased, -2.4)
			* CFrame.Angles(math.rad(-10 * (1 - eased)), 0, math.rad(6 - 6 * eased))
		-- hammer: two strikes per board (after the lift), wrist pivot at the bottom right
		local strike = if f < 0.4 then 0 else math.abs(math.sin((f - 0.4) / 0.6 * math.pi * 2))
		local swing = math.rad(-70 + 75 * (1 - strike))
		local pivot = base * CFrame.new(0.55, -0.75, -1.35) * CFrame.Angles(swing, math.rad(-20), 0);
		(handle :: Part).CFrame = pivot * CFrame.new(0, 0, -0.27);
		(head :: Part).CFrame = pivot * CFrame.new(0, 0, -0.55)
	end)
end

return RepairController
