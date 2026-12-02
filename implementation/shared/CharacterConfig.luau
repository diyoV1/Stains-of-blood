--!strict
-- CharacterConfig (run item 3, AUTO-DECIDED owner to review): which body players get, and the first-person arms.
-- Nothing here needs an asset: until the owner imports a model, players spawn as an in-code placeholder survivor
-- (HumanoidDescription: realistic R15 proportions + muted survivor colours) and the viewmodel uses in-house arms.
-- Import steps: content/character-import.md.
--
--   MODE "survivor": everyone gets the survivor look (imported model if present, else the placeholder description).
--   MODE "avatar":   everyone keeps their own Roblox avatar (plain LoadCharacter).
-- Imported bodies live in ServerStorage.SoBCharacters.<SURVIVOR_MODEL> (an R15 rig: Humanoid + HumanoidRootPart + the 15
-- standard R15 part names). At server start it is copied to StarterPlayer.StarterCharacter, so Roblox uses it for every
-- spawn (one look for all players in v1; per-player models later).
-- Imported first-person arms: ReplicatedStorage.SoBCharacters.ViewmodelArms with two BaseParts "ArmR" and "ArmL" (a
-- forearm+hand mesh each, modelled along -Z: shoulder end at +Z, hand at -Z). Each arm is stretched from the shoulder
-- anchor to the gun grip every frame, like the built-in arms.

local CharacterConfig = {
	MODE = "survivor",
	SURVIVOR_MODEL = "Survivor_A", -- name of the imported model in ServerStorage.SoBCharacters
	ASSET_FOLDER = "SoBCharacters",
	VIEWMODEL_ARMS = "ViewmodelArms",

	-- Placeholder survivor (R15 HumanoidDescription; on R6 places only the colours apply). [ROBLOX] HYPOTHESIS values.
	PLACEHOLDER = {
		HEIGHT = 1.03,
		WIDTH = 0.95,
		DEPTH = 0.95,
		HEAD = 0.92,
		BODY_TYPE = 0.6, -- 0 classic blocky ... 1 full "realistic" body proportions
		PROPORTION = 0.2, -- 0 normal ... 1 slender
		SKIN = { 168, 128, 102 },
		JACKET = { 58, 64, 52 }, -- torso + arms: worn olive field jacket
		TROUSERS = { 46, 46, 50 }, -- legs: dark work trousers
		SHIRT_TEMPLATE = 0, -- optional Shirt asset id (0 = none) once the owner uploads original clothing
		PANTS_TEMPLATE = 0,
	},

	-- Built-in viewmodel arms (used when no imported arms exist)
	ARM = {
		SLEEVE = { 58, 64, 52 },
		GLOVE = { 32, 30, 28 },
		THICKNESS = 0.34,
		HAND_SIZE = { 0.3, 0.34, 0.42 },
	},
}

return table.freeze(CharacterConfig)
