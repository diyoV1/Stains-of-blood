--!strict
-- CamoTextures (D-108): the uploaded camo images, one per CamoConfig.CAMOS index, in the same order as the PNG files in
-- content/camos/png (01_rust.png ... 58_devil.png, made by content/camos/tools/gen_camos.py, our own art).
-- An empty id = not uploaded yet: CamoPaint then falls back to the flat colour + material look.
-- Uploaded 2026-12-06 (Open Cloud Image assets, ROBLOX_API_KEY); see content/asset-register.md section 6e.

local CamoTextures = {
	-- studs per texture tile on the gun (smaller = finer pattern). Mastery camos may override below.
	STUDS_PER_TILE = 1.4,
	TILE = { [57] = 2.2, [58] = 1.8, [65] = 1.1 } :: { [number]: number }, -- Ultra, Devil: bigger features
	-- texture scroll speed in studs per second (animated camos; CamoFx moves the Texture offset)
	SCROLL = { [57] = 0.12, [58] = 0.08, [65] = 0.1 } :: { [number]: number },
	-- uploaded 2026-12-06 as Image assets (Open Cloud), all moderation Approved
	IDS = {
		[1] = "rbxassetid://106034270965129", -- 01_rust
		[2] = "rbxassetid://103900937202534", -- 02_bone
		[3] = "rbxassetid://72259904263759", -- 03_ash
		[4] = "rbxassetid://74453696648285", -- 04_moss
		[5] = "rbxassetid://92633970434067", -- 05_bog
		[6] = "rbxassetid://96075511077134", -- 06_tar
		[7] = "rbxassetid://115680362654224", -- 07_kiln_clay
		[8] = "rbxassetid://82060511790267", -- 08_grave_dirt
		[9] = "rbxassetid://86626291936393", -- 09_coffin_oak
		[10] = "rbxassetid://135235339704622", -- 10_tomb_marble
		[11] = "rbxassetid://116947708758409", -- 11_red_granite
		[12] = "rbxassetid://131480356350244", -- 12_basalt
		[13] = "rbxassetid://132157684914498", -- 13_desert_grave
		[14] = "rbxassetid://125176475362038", -- 14_blue_slate
		[15] = "rbxassetid://90930938419092", -- 15_crypt_cobble
		[16] = "rbxassetid://137108468695532", -- 16_river_pebble
		[17] = "rbxassetid://70535692218951", -- 17_old_road
		[18] = "rbxassetid://76725927873105", -- 18_obsidian
		[19] = "rbxassetid://113377632686837", -- 19_tanned_hide
		[20] = "rbxassetid://107150285635294", -- 20_stitched_skin
		[21] = "rbxassetid://126546278697420", -- 21_scale
		[22] = "rbxassetid://110860295263620", -- 22_venom
		[23] = "rbxassetid://114261475682832", -- 23_bile
		[24] = "rbxassetid://76572890399749", -- 24_acid
		[25] = "rbxassetid://132556633272022", -- 25_ironhide
		[26] = "rbxassetid://111912411600768", -- 26_crawler
		[27] = "rbxassetid://84112522703641", -- 27_hound
		[28] = "rbxassetid://123078115227404", -- 28_ember
		[29] = "rbxassetid://122196044487293", -- 29_cinder
		[30] = "rbxassetid://104702416411279", -- 30_char
		[31] = "rbxassetid://73802128262143", -- 31_flame
		[32] = "rbxassetid://95811124361314", -- 32_smoke
		[33] = "rbxassetid://108898416307933", -- 33_brimstone
		[34] = "rbxassetid://107290539459139", -- 34_magma
		[35] = "rbxassetid://138534792576065", -- 35_furnace_brick
		[36] = "rbxassetid://87465937880952", -- 36_forge_steel
		[37] = "rbxassetid://126946313747896", -- 37_blood
		[38] = "rbxassetid://103761295390365", -- 38_clot
		[39] = "rbxassetid://110925339863950", -- 39_vein
		[40] = "rbxassetid://90767620061667", -- 40_gore
		[41] = "rbxassetid://119615275910178", -- 41_butcher_tile
		[42] = "rbxassetid://140630783824036", -- 42_scab
		[43] = "rbxassetid://107052628382496", -- 43_flesh
		[44] = "rbxassetid://108305951960469", -- 44_bruise
		[45] = "rbxassetid://99904435866511", -- 45_crimson
		[46] = "rbxassetid://84534778368922", -- 46_frost
		[47] = "rbxassetid://77010726204700", -- 47_glacier
		[48] = "rbxassetid://134368272851136", -- 48_snowfall
		[49] = "rbxassetid://137593933599375", -- 49_salt
		[50] = "rbxassetid://124101081002202", -- 50_steel
		[51] = "rbxassetid://79919777222793", -- 51_gunmetal
		[52] = "rbxassetid://128033397424629", -- 52_night
		[53] = "rbxassetid://111282136607471", -- 53_ghost
		[54] = "rbxassetid://112439691703234", -- 54_moonlight
		[55] = "rbxassetid://138510384348304", -- 55_silver
		[56] = "rbxassetid://115035647491816", -- 56_gold
		[57] = "rbxassetid://70373027698873", -- 57_ultra
		[58] = "rbxassetid://140196532666011", -- 58_devil
		[65] = "rbxassetid://93127474583919", -- 65_satans_blood (D-140)
	} :: { [number]: string },
}

function CamoTextures.get(index: number): string
	local id = CamoTextures.IDS[index]
	return if type(id) == "string" then id else ""
end

return CamoTextures
