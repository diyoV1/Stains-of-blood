--!strict
-- OwnerConfig (D-111, owner request 2026-12-06: "my account only has access to everything in the game to test").
-- The game's owner (the place creator, the owning group's rank 255, or anyone playing in Studio) gets:
--   * every camo, attachment and banner unlocked (the server allows the equip; menus show nothing locked);
--   * the OWNER panel in a match (key F8): points, open doors, power, kill all, skip to a round, give any weapon,
--     god mode, and teleport to any mission target the phone tracks.
-- The server decides (OwnerService) and sets the Player attribute ATTRIBUTE; clients only read it for the UI.

local Players = game:GetService("Players")

local OwnerConfig = {
	ATTRIBUTE = "IsOwner", -- Player attribute (boolean), server-set
	GOD_ATTRIBUTE = "OwnerGod", -- Player attribute (boolean): god mode on
	REMOTE = "OwnerCommand", -- C->S (command: string, arg: any), ReplicatedStorage
	PANEL_KEY = Enum.KeyCode.F8,
	POINTS = 50000,
	MAX_ROUND = 100,
	COMMANDS = table.freeze({
		points = true,
		doors = true,
		power = true,
		killall = true,
		round = true,
		weapon = true,
		god = true,
		teleport = true,
		heal = true,
		soulseal = true, -- D-114: start the next Soul Seal trial now
		soulaltar = true, -- D-114: mark all five items taken and raise the Soul Altar
	}),
}

-- Client or server: is this player the owner? (reads the server-set attribute)
function OwnerConfig.isOwner(player: Player?): boolean
	local p = player or Players.LocalPlayer
	return p ~= nil and p:GetAttribute(OwnerConfig.ATTRIBUTE) == true
end

return OwnerConfig
