--!strict
-- PowerLights (client, D-133): the map's electric lamps react to the power switch. On maps with a switch (GameState
-- PowerOn is set) every lamp in Workspace.Map.Lights burns low until the power is on (OFF_SCALE, with a few of them
-- flickering), then they come up one by one. Moonlight, glows and fires are not electric and never change.
-- Local light instances only: nothing replicates and no gameplay reads it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PowerLights = {}

local OFF_SCALE = 0.4 -- still bright enough to play by
local RISE = 3 -- s for every lamp to come up
local FLICKER_SHARE = 4 -- one lamp in this many flickers while the power is off
local started = false

type Lamp = { light: Light, base: number, part: BasePart?, neon: boolean }

local function isElectric(light: Instance): boolean
	local node: Instance? = light.Parent
	for _ = 1, 2 do
		if node and string.find(node.Name, "Lamp") then
			return true
		end
		node = node and node.Parent
	end
	return false
end

function PowerLights.start()
	if started then
		return
	end
	started = true
	local map = Workspace:WaitForChild("Map", 60)
	local folder = map and map:WaitForChild("Lights", 10)
	local state = ReplicatedStorage:WaitForChild("GameState", 60)
	if folder == nil or state == nil then
		return
	end
	local lamps: { Lamp } = {}
	local function add(d: Instance)
		if d:IsA("Light") and isElectric(d) then
			local part = d.Parent
			local p = if part and part:IsA("BasePart") then part else nil
			table.insert(lamps, {
				light = d,
				base = d.Brightness,
				part = p,
				neon = p ~= nil and p.Material == Enum.Material.Neon,
			})
		end
	end
	for _, d in folder:GetDescendants() do
		add(d)
	end
	local token = 0

	local function set(lamp: Lamp, scale: number)
		lamp.light.Brightness = lamp.base * scale
		local p = lamp.part
		if lamp.neon and p then
			p.Material = if scale < 0.7 then Enum.Material.Glass else Enum.Material.Neon
		end
	end

	local function apply()
		local on = state:GetAttribute("PowerOn")
		token += 1
		local my = token
		if on == nil then
			return -- this map has no power switch
		end
		if on == true then
			for _, lamp in lamps do
				task.delay(math.random() * RISE, function()
					for _, k in { 1, 0.2, 1.3, 0.5, 1 } do
						if my ~= token then
							return
						end
						set(lamp, k)
						task.wait(0.07)
					end
				end)
			end
			return
		end
		for i, lamp in lamps do
			set(lamp, OFF_SCALE)
			if i % FLICKER_SHARE == 0 then
				task.spawn(function()
					while my == token and lamp.light.Parent do
						task.wait(2 + math.random() * 5)
						for _ = 1, 3 do
							if my ~= token then
								return
							end
							lamp.light.Brightness = lamp.base * (0.1 + math.random() * 0.5)
							task.wait(0.06)
						end
						if my == token then
							lamp.light.Brightness = lamp.base * OFF_SCALE
						end
					end
				end)
			end
		end
	end
	state:GetAttributeChangedSignal("PowerOn"):Connect(apply)
	apply()
end

return PowerLights
