--!strict
-- PingHud (client, 2026-12-07): ping to mark (PingConfig / server PingService).
--   Tap the ping key (J, middle mouse, gamepad D-pad right, touch "Ping") = smart ping where the screen centre looks;
--   hold it PingConfig.HOLD_TIME = "help" at your position. Sends intent only; the server picks kind and label.
--   Every ping from the server shows as a marker seen through walls: glyph + word, who pinged, distance. A zombie
--   ping follows the zombie and goes when it dies. At most MAX_ACTIVE markers per player; each fades after its time.
-- Presentation + input only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Ping = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PingConfig"))
local KeyBind = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("KeyBind"))
local C = Ping.config

local PingHud = {}
local started = false

local FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)

type Marker = { gui: BillboardGui, anchor: Instance?, target: Model?, dist: TextLabel, born: number, life: number }

function PingHud.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local folder = ReplicatedStorage:WaitForChild(C.REMOTES_FOLDER, 30)
	if folder == nil then
		return
	end
	local pingRemote = folder:WaitForChild("Ping", 10) :: RemoteEvent?
	local showRemote = folder:WaitForChild("Show", 10) :: RemoteEvent?
	if pingRemote == nil or showRemote == nil then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")

	-- a short tick so a ping is heard as well as seen (Roblox's built-in UI click, no upload needed)
	local tick = Instance.new("Sound")
	tick.Name = "SoB_PingTick"
	tick.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	tick.Volume = 0.5
	tick.Parent = SoundService

	---------------------------------------------------------------- sending
	local function aimPing()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: any, camera }
		local origin = camera.CFrame.Position
		local result = Workspace:Raycast(origin, camera.CFrame.LookVector * C.MAX_RANGE, params)
		if result == nil then
			return
		end
		pingRemote:FireServer("auto", result.Position, result.Instance)
	end

	local heldToken = 0
	local helpSent = false
	KeyBind.bind(
		"SoB_Ping",
		"ping",
		function(_n: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
			if player:GetAttribute("MenuOpen") == true then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				heldToken += 1
				local token = heldToken
				helpSent = false
				task.delay(C.HOLD_TIME, function()
					if heldToken == token then
						helpSent = true
						pingRemote:FireServer("help")
					end
				end)
			elseif state == Enum.UserInputState.End then
				heldToken += 1 -- cancels the hold
				if not helpSent then
					aimPing()
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		{ Enum.UserInputType.MouseButton3, Enum.KeyCode.DPadRight }
	)

	---------------------------------------------------------------- showing
	local byPlayer: { [string]: { Marker } } = {}
	local all: { Marker } = {}

	local function remove(m: Marker)
		m.gui:Destroy()
		if m.anchor and m.anchor:IsA("Attachment") then
			m.anchor:Destroy()
		end
		local i = table.find(all, m)
		if i then
			table.remove(all, i)
		end
	end

	showRemote.OnClientEvent:Connect(function(who: any, kind: any, position: any, target: any, text: any, life: any)
		if type(who) ~= "string" or type(kind) ~= "string" or typeof(position) ~= "Vector3" then
			return
		end
		local col = C.COLOR[kind] or C.COLOR.spot
		local color = Color3.fromRGB(col[1], col[2], col[3])
		local gui = Instance.new("BillboardGui")
		gui.Name = "SoB_Ping"
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Size = UDim2.fromOffset(150, 58)
		gui.MaxDistance = C.MAX_RANGE * 1.5
		local anchor: Instance? = nil
		local zombie: Model? = nil
		if typeof(target) == "Instance" and target:IsA("Model") and target.Parent then
			zombie = target
			local head = target:FindFirstChild("Head") or target.PrimaryPart
			gui.Adornee = head :: any
			gui.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
		else
			local a = Instance.new("Attachment")
			a.Name = "SoB_PingPoint"
			a.WorldPosition = position
			a.Parent = Workspace.Terrain
			anchor = a
			gui.Adornee = a
			gui.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
		end
		local main = Instance.new("TextLabel")
		main.BackgroundTransparency = 1
		main.Size = UDim2.fromScale(1, 0.5)
		main.FontFace = FONT
		main.TextScaled = true
		main.TextColor3 = color
		main.TextStrokeTransparency = 0.2
		main.Text = if type(text) == "string" then text else kind
		main.Parent = gui
		local sub = Instance.new("TextLabel")
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromScale(0, 0.52)
		sub.Size = UDim2.fromScale(1, 0.36)
		sub.FontFace = FONT
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(236, 222, 206)
		sub.TextStrokeTransparency = 0.3
		sub.Text = who
		sub.Parent = gui
		gui.Parent = playerGui
		local m: Marker = {
			gui = gui,
			anchor = anchor,
			target = zombie,
			dist = sub,
			born = os.clock(),
			life = if type(life) == "number" then math.clamp(life, 1, 20) else C.LIFETIME,
		}
		local mine = byPlayer[who] or {}
		byPlayer[who] = mine
		table.insert(mine, m)
		while #mine > C.MAX_ACTIVE do
			remove(table.remove(mine, 1) :: Marker)
		end
		table.insert(all, m)
		tick:Play()
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		local now = os.clock()
		local camera = Workspace.CurrentCamera
		for i = #all, 1, -1 do
			local m = all[i]
			local z = m.target
			local gone = now - m.born > m.life
				or (z ~= nil and (z.Parent == nil or z:GetAttribute("Dead") == true))
				or m.gui.Parent == nil
			if gone then
				remove(m)
			else
				local adornee = m.gui.Adornee
				local pos = if adornee == nil
					then nil
					elseif adornee:IsA("Attachment") then adornee.WorldPosition
					elseif adornee:IsA("BasePart") then adornee.Position
					else nil
				if camera and pos then
					local d = math.floor((pos - camera.CFrame.Position).Magnitude + 0.5)
					local who = string.match(m.dist.Text, "^(.-)  ·") or m.dist.Text
					m.dist.Text = string.format("%s  ·  %dm", who, d)
				end
				-- fade in the last second
				local left = m.life - (now - m.born)
				if left < 1 then
					for _, c in m.gui:GetChildren() do
						if c:IsA("TextLabel") then
							c.TextTransparency = 1 - left
							c.TextStrokeTransparency = 1 - left * 0.8
						end
					end
				end
			end
		end
	end)
end

return PingHud
