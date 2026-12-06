--!strict
-- CamoPaint (shared, Roblox API, D-100): paints a built weapon model with a camo tier (CamoConfig.TIERS[tier]).
-- Painted: every visible, non-glowing part of the gun body. Kept: Neon parts (coils, cells, sights), invisible parts,
-- the muzzle flash, decals / logos. Imported meshes lose their texture on the painted copy only (a camo replaces the
-- skin, like any camo); the shared original model is never touched.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CamoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CamoConfig"))

local CamoPaint = {}

local SKIP = { MuzzleFlash = true, Logo = true }

function CamoPaint.apply(model: Model, tier: number)
	local t = CamoConfig.TIERS[tier]
	if t == nil then
		return
	end
	local color = Color3.fromRGB(t.color[1], t.color[2], t.color[3])
	local material = (Enum.Material :: any)[t.material] or Enum.Material.SmoothPlastic
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Transparency < 0.95 and not SKIP[d.Name] then
			d.Color = color
			d.Material = material
			d.Reflectance = t.reflectance or 0
			if d:IsA("MeshPart") then
				d.TextureID = ""
				local sa = d:FindFirstChildOfClass("SurfaceAppearance")
				if sa then
					sa:Destroy()
				end
			end
		end
	end
	model:SetAttribute("Camo", t.name)
end

-- The tier a player wears on `weaponId` (from the server-owned Player attribute; 0 = none).
function CamoPaint.tierFor(player: Player, weaponId: string): number
	local raw = player:GetAttribute(CamoConfig.ATTRIBUTE)
	if type(raw) ~= "string" then
		return 0
	end
	local ok, map = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(map) ~= "table" then
		return 0
	end
	local v = map[CamoConfig.logic.baseId(weaponId)]
	return if type(v) == "number" then math.floor(v) else 0
end

return CamoPaint
