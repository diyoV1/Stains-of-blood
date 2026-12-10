--!strict
-- LobbyHud (D-117, lobby place only, after WALK IN LOBBY): what you see while walking around the 3D hub.
--   * a SERVER (P) button, top left, with "3/4 · Zone-7" for your party; P or the button reopens LobbyScreens
--   * party members get an orange outline (Highlight, client-only) so you find your friends in the hub
--   * the Map Table sign shows your party's pick (client-only text on Workspace.LobbyHub.MapTableSign)
--   * standing on the Gate pad sets you READY (sends the same "ready" intent as the button; the server decides)
-- Presentation only.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LobbyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LobbyConfig"))
local LobbyScreens = require(script.Parent:WaitForChild("LobbyScreens"))

local player = Players.LocalPlayer
local LobbyHud = {}
local started = false

local function myParty(): Instance?
	local id = player:GetAttribute("PartyId")
	local parties = ReplicatedStorage:FindFirstChild(LobbyConfig.PARTIES_FOLDER)
	return if type(id) == "string" and parties then parties:FindFirstChild(id) else nil
end

local function members(p: Instance?): { number }
	local v = p and p:GetAttribute("Members")
	if type(v) ~= "string" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v)
	return if ok and type(t) == "table" then t else {}
end

local function mapName(id: any): string
	for _, m in LobbyConfig.MAPS do
		if m.id == id then
			return m.name
		end
	end
	return "no map yet"
end

function LobbyHud.start()
	if started then
		return
	end
	started = true
	local gui = Instance.new("ScreenGui")
	gui.Name = "LobbyHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	local btn = Instance.new("TextButton")
	btn.Position = UDim2.fromScale(0.015, 0.1)
	btn.Size = UDim2.fromScale(0.2, 0.07)
	btn.BackgroundColor3 = Color3.fromRGB(30, 10, 8)
	btn.BackgroundTransparency = 0.15
	btn.TextColor3 = Color3.fromRGB(235, 225, 210)
	btn.Font = Enum.Font.GothamBold
	btn.TextScaled = true
	btn.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = btn
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(235, 95, 25)
	stroke.Thickness = 2
	stroke.Parent = btn
	gui.Parent = player:WaitForChild("PlayerGui")

	local highlights: { [Player]: Highlight } = {}
	local hub = Workspace:FindFirstChild("LobbyHub")
	local sign = hub and hub:FindFirstChild("MapTableSign")
	local signText: TextLabel? = nil
	if sign and sign:IsA("BasePart") then
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back -- faces the spawn (+Z)
		sg.Parent = sign
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.Font = Enum.Font.Creepster
		t.TextColor3 = Color3.fromRGB(235, 95, 25)
		t.Parent = sg
		signText = t
	end

	local function refresh()
		local p = myParty()
		local list = members(p)
		if p then
			btn.Text = string.format(
				"SERVER (P) · %d/%d · %s",
				#list,
				(p:GetAttribute("Max") :: number?) or 4,
				mapName(p:GetAttribute("Map"))
			)
		else
			btn.Text = "PLAY (P)"
		end
		if signText then
			signText.Text = if p
				then string.upper(tostring(p:GetAttribute("Mode"))) .. "\n" .. mapName(p:GetAttribute("Map"))
				else "CREATE A SERVER"
		end
		-- D-135: press E on a player who has a party (and you are not in it) to join them
		local parties = ReplicatedStorage:FindFirstChild(LobbyConfig.PARTIES_FOLDER)
		for _, other in Players:GetPlayers() do
			local root = other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if not root then
				continue
			end
			local id = other:GetAttribute("PartyId")
			local theirs = if type(id) == "string" and parties then parties:FindFirstChild(id) else nil
			local joinable = theirs ~= nil
				and theirs ~= p
				and #members(theirs) < ((theirs:GetAttribute("Max") :: number?) or 4)
			local pp = root:FindFirstChild("SoB_Join")
			if joinable and pp == nil then
				local np = Instance.new("ProximityPrompt")
				np.Name = "SoB_Join"
				np.ActionText = "Join"
				np.ObjectText = other.DisplayName
				np.MaxActivationDistance = 9
				np.RequiresLineOfSight = false
				np.Triggered:Connect(function()
					local f = ReplicatedStorage:FindFirstChild(LobbyConfig.REMOTES_FOLDER)
					local r = f and f:FindFirstChild("Action")
					if r and r:IsA("RemoteEvent") then
						r:FireServer("joinPlayer", other.UserId)
					end
				end)
				np.Parent = root
			elseif pp and not joinable then
				pp:Destroy()
			end
		end
		-- outlines on my party members (not me)
		for _, other in Players:GetPlayers() do
			local inParty = other ~= player and table.find(list, other.UserId) ~= nil and other.Character ~= nil
			local h = highlights[other]
			if inParty and (h == nil or h.Adornee ~= other.Character) then
				if h then
					h:Destroy()
				end
				local nh = Instance.new("Highlight")
				nh.FillTransparency = 1
				nh.OutlineColor = Color3.fromRGB(235, 95, 25)
				nh.Adornee = other.Character
				nh.Parent = gui
				highlights[other] = nh
			elseif not inParty and h then
				h:Destroy()
				highlights[other] = nil
			end
		end
	end

	local function open()
		if not LobbyScreens.isOpen() then
			LobbyScreens.open(nil)
		end
	end
	btn.Activated:Connect(open)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.P then
			open()
		end
	end)

	-- Gate pad: stepping on it = READY (once per visit)
	local gate = hub and hub:FindFirstChild("GatePad")
	local onGate = false
	task.spawn(function()
		while gui.Parent do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if gate and gate:IsA("BasePart") and root and root:IsA("BasePart") then
				local rel = gate.CFrame:PointToObjectSpace(root.Position)
				local inside = math.abs(rel.X) <= gate.Size.X / 2 and math.abs(rel.Z) <= gate.Size.Z / 2 and rel.Y < 6
				if inside and not onGate and myParty() then
					local f = ReplicatedStorage:FindFirstChild(LobbyConfig.REMOTES_FOLDER)
					local r = f and f:FindFirstChild("Action")
					if r and r:IsA("RemoteEvent") then
						r:FireServer("ready", true)
					end
				end
				onGate = inside
			end
			refresh()
			task.wait(0.5)
		end
	end)
	refresh()
end

return LobbyHud
