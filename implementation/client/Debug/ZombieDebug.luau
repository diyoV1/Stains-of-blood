--!strict
-- ZombieDebug (client, run item 1): "spawned vs visible" zombie counter for hunting invisible zombies.
--   F7 (Studio) toggles a small overlay that refreshes twice a second.
--   Chat "/zombies" prints one line to the output and shows it for 6 s.
-- Server numbers come from attributes on Workspace.Zombies written by NPCService (Alive, SpawnedTotal, Pooled); client
-- numbers from ZombieFxController.countVisible (models present, living, drawable, hidden by our own ragdoll hand-off,
-- missing Head/Torso = not replicated / streamed). Live servers: only when ZombieBodyConfig.DEBUG_COMMANDS_LIVE is true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZombieBodyConfig = require(Shared:WaitForChild("ZombieBodyConfig"))
local ZombieBodyLogic = require(Shared:WaitForChild("ZombieBodyLogic"))
local ZombieFx = require(script.Parent.Parent:WaitForChild("Zombies"):WaitForChild("ZombieFxController"))

local ZombieDebug = {}
local started = false
local label: TextLabel? = nil
local overlayOn = false
local hideAt = 0

local function line(): string
	local folder = Workspace:FindFirstChild("Zombies")
	local server = if folder then folder:GetAttribute("Alive") else nil
	local c = ZombieFx.countVisible()
	local text = ZombieBodyLogic.countLine(
		if type(server) == "number" then server else nil,
		c.models,
		c.living,
		c.visible,
		c.hiddenByFx,
		c.missingParts
	)
	local total = folder and folder:GetAttribute("SpawnedTotal")
	if type(total) == "number" then
		text ..= string.format(" | spawned total %d", total)
	end
	return text
end

local function show(seconds: number?)
	if label == nil then
		return
	end
	label.Text = line()
	label.Visible = true
	if seconds then
		hideAt = os.clock() + seconds
	end
end

function ZombieDebug.start()
	if started then
		return
	end
	if not RunService:IsStudio() and not ZombieBodyConfig.DEBUG_COMMANDS_LIVE then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "ZombieDebug"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, 4)
	l.Size = UDim2.new(0.9, 0, 0, 22)
	l.BackgroundTransparency = 0.35
	l.BackgroundColor3 = Color3.new(0, 0, 0)
	l.TextColor3 = Color3.fromRGB(120, 255, 190)
	l.Font = Enum.Font.Code
	l.TextSize = 14
	l.Visible = false
	l.Parent = gui
	label = l
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.F7 then
			overlayOn = not overlayOn
			l.Visible = overlayOn
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if overlayOn then
				show(nil)
			elseif l.Visible and os.clock() >= hideAt then
				l.Visible = false
			end
		end
	end)
	-- chat command (TextChatService); pcall: legacy chat places have no TextChatCommand support
	pcall(function()
		local cmd = Instance.new("TextChatCommand")
		cmd.Name = "SoB_ZombieCount"
		cmd.PrimaryAlias = "/zombies"
		cmd.SecondaryAlias = "/zcount"
		cmd.Triggered:Connect(function()
			print("[ZombieDebug] " .. line())
			show(6)
		end)
		cmd.Parent = TextChatService
	end)
end

return ZombieDebug
