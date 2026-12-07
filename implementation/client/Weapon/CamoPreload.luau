--!strict
-- CamoPreload (client, owner 2026-12-06: "the camos take too long to load fully"). Camo images (CamoTextures, 58
-- uploaded Image assets) used to download the first time a gun wore them, so a camo showed flat for a while. This
-- downloads them in the background from the main menu on: first the camos this player wears (Camos attribute), then
-- every other one, a few at a time so the menu stays smooth. Presentation only.

local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CamoTextures = require(Shared:WaitForChild("CamoTextures"))
local CamoConfig = require(Shared:WaitForChild("CamoConfig"))

local CamoPreload = {}

local BATCH = 20 -- 2026-12-07: was 6 with a 0.2 s pause; all 58 images now load in 3 requests
local done: { [string]: boolean } = {}

local function load(ids: { string })
	local list = {}
	for _, id in ids do
		if id ~= "" and not done[id] then
			done[id] = true
			local t = Instance.new("Decal") -- an Image asset is preloaded through anything that shows it
			t.Texture = id
			table.insert(list, t)
		end
	end
	if #list > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		for _, t in list do
			t:Destroy()
		end
	end
end

local function worn(player: Player): { string }
	local out = {}
	local raw = player:GetAttribute(CamoConfig.ATTRIBUTE)
	if type(raw) == "string" then
		local ok, map = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and type(map) == "table" then
			for _, index in map do
				if type(index) == "number" then
					table.insert(out, CamoTextures.get(index))
				end
			end
		end
	end
	return out
end

function CamoPreload.start()
	local player = Players.LocalPlayer
	task.spawn(function()
		task.wait(0.3) -- let the menu draw first
		load(worn(player))
		local batch = {}
		for i = 1, #CamoConfig.CAMOS do
			table.insert(batch, CamoTextures.get(i))
			if #batch >= BATCH then
				load(batch)
				batch = {}
				task.wait()
			end
		end
		load(batch)
	end)
	-- a camo put on later (or another player's, seen in the match) is fetched right away
	player:GetAttributeChangedSignal(CamoConfig.ATTRIBUTE):Connect(function()
		task.spawn(load, worn(player))
	end)
end

return CamoPreload
