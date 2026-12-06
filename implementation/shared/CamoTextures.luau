--!strict
-- CamoTextures (D-108): the uploaded camo images, one per CamoConfig.CAMOS index, in the same order as the PNG files in
-- content/camos/png (01_rust.png ... 58_devil.png, made by content/camos/tools/gen_camos.py, our own art).
-- An empty id = not uploaded yet: CamoPaint then falls back to the flat colour + material look.
-- Filled by the upload step (Open Cloud, ROBLOX_API_KEY) — see content/asset-register.md.

local CamoTextures = {
	-- studs per texture tile on the gun (smaller = finer pattern). Mastery camos may override below.
	STUDS_PER_TILE = 1.4,
	TILE = { [57] = 2.2, [58] = 1.8 } :: { [number]: number }, -- Ultra, Devil: bigger features
	-- texture scroll speed in studs per second (animated camos; CamoFx moves the Texture offset)
	SCROLL = { [57] = 0.12, [58] = 0.08 } :: { [number]: number },
	IDS = {} :: { [number]: string },
}

function CamoTextures.get(index: number): string
	local id = CamoTextures.IDS[index]
	return if type(id) == "string" then id else ""
end

return CamoTextures
