--!strict
-- WeaponAssetLoader: puts the uploaded weapon models (WeaponModels.IMPORT_ASSET_IDS) into ReplicatedStorage.SoBWeapons
-- at server start, so WeaponModels.build finds them on the server (wall guns, third-person gun) and on clients (viewmodel).
-- Loads run in parallel during init() and init() waits for them (max LOAD_TIMEOUT s), so the services started after it
-- already see the models. A failed load only warns: that weapon keeps its built-in stand-in model.
-- [ROBLOX] InsertService:LoadAsset works for assets owned by the place's creator (user 1785825656 owns both).

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponModels"))
local AttachmentModels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AttachmentModels")) -- D-122

local WeaponAssetLoader = {}

local LOAD_TIMEOUT = 20

-- A SurfaceAppearance whose texture ids are tiny numbers (rbxassetid://6, ://12) is a broken upload reference: Studio
-- spams "Failed to upload TexturePack" for it and the gun shows untextured anyway. [ROBLOX] observed 2026-12-05.
local function brokenAppearance(sa: SurfaceAppearance): boolean
	for _, prop in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap", "EmissiveMap" } do
		local ok, value = pcall(function()
			return (sa :: any)[prop]
		end)
		if ok and type(value) == "string" then
			local id = tonumber(string.match(value, "^rbxassetid://(%d+)$") or "")
			if id and id < 100000 then
				return true
			end
		end
	end
	-- D-140: the emissive slot has its own name and type on this engine (EmissiveMaskContent)
	local ok, uri = pcall(function()
		return (sa :: any).EmissiveMaskContent.Uri
	end)
	if ok and type(uri) == "string" then
		local id = tonumber(string.match(uri, "^rbxassetid://(%d+)$") or "")
		if id and id < 100000 then
			return true
		end
	end
	return false
end

local function loadOne(folder: Folder, weaponId: string, assetId: number)
	local ok, result = pcall(InsertService.LoadAsset, InsertService, assetId)
	if not ok then
		warn(string.format("[WeaponAssetLoader] %s (%d) failed to load: %s", weaponId, assetId, tostring(result)))
		return
	end
	local container = result :: Model
	local model = container:FindFirstChildWhichIsA("Model")
	if model == nil then
		warn(string.format("[WeaponAssetLoader] %s (%d) has no Model inside", weaponId, assetId))
		container:Destroy()
		return
	end
	for _, d in model:GetDescendants() do
		-- never run code that came with a model; 2026-12-05: drop SurfaceAppearances pointing at missing textures
		if d:IsA("LuaSourceContainer") or (d:IsA("SurfaceAppearance") and brokenAppearance(d)) then
			d:Destroy()
		end
	end
	if folder:FindFirstChild(weaponId) == nil then -- a hand-imported model wins
		model.Name = weaponId
		model.Parent = folder
	end
	container:Destroy()
end

local pending = 0
local kicked = false

-- Starts every model download (no waiting). Main calls it at server start, before the map pick (D-065).
function WeaponAssetLoader.preload()
	if kicked then
		return
	end
	kicked = true
	local folder = ReplicatedStorage:FindFirstChild(WeaponModels.IMPORT_FOLDER)
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = WeaponModels.IMPORT_FOLDER
		folder.Parent = ReplicatedStorage
	end
	local target = folder :: Folder
	for weaponId, assetId in WeaponModels.IMPORT_ASSET_IDS do
		if target:FindFirstChild(weaponId) == nil then
			pending += 1
			task.spawn(function()
				loadOne(target, weaponId, assetId)
				pending -= 1
			end)
		end
	end
	-- D-122: the real attachment meshes (ReplicatedStorage.SoBAttachments), same rules
	local attFolder = ReplicatedStorage:FindFirstChild(AttachmentModels.FOLDER)
	if attFolder == nil then
		attFolder = Instance.new("Folder")
		attFolder.Name = AttachmentModels.FOLDER
		attFolder.Parent = ReplicatedStorage
	end
	local attTarget = attFolder :: Folder
	for key, assetId in AttachmentModels.ASSETS do
		if attTarget:FindFirstChild(key) == nil then
			pending += 1
			task.spawn(function()
				loadOne(attTarget, key, assetId)
				pending -= 1
			end)
		end
	end
end

-- Waits (up to LOAD_TIMEOUT) for the downloads preload() started.
function WeaponAssetLoader.init()
	WeaponAssetLoader.preload()
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < LOAD_TIMEOUT do
		task.wait(0.1)
	end
	if pending > 0 then
		warn(
			string.format(
				"[WeaponAssetLoader] %d model(s) still loading after %ds; stand-ins used until then",
				pending,
				LOAD_TIMEOUT
			)
		)
	end
end

function WeaponAssetLoader.start() end

return WeaponAssetLoader
