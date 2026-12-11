--!strict
-- KeybindConfig (owner request 2026-12-05: "add the keybinds in the settings so you can change the binds").
-- The rebindable keyboard actions, their default keys, and the rules for a saved / client-sent binding table.
-- Values are Enum.KeyCode NAMES (strings) so the table is plain data (DataStore-safe, testable in Lune).
-- Gamepad buttons are fixed (not rebindable). Movement (W A S D, Space) and Escape are reserved. Interact (F) is a
-- ProximityPrompt key and stays F. Pure data + rules, no Roblox APIs.

export type Action = { id: string, label: string, default: string }

local ACTIONS: { Action } = {
	{ id = "sprint", label = "Sprint", default = "LeftShift" },
	{ id = "crouch", label = "Crouch / slide", default = "C" },
	{ id = "reload", label = "Reload", default = "R" },
	{ id = "melee", label = "Knife (melee)", default = "H" },
	{ id = "grenade", label = "Throw grenade", default = "T" },
	{ id = "lure", label = "Throw Wailing Doll", default = "Z" },
	{ id = "hexball", label = "Use hexball", default = "X" },
	{ id = "specialist", label = "Unleash Wrath", default = "Y" },
	{ id = "flashlight", label = "Flashlight", default = "V" },
	{ id = "adrenaline", label = "Adrenaline shot", default = "G" },
	{ id = "bandage", label = "Use bandage", default = "Three" },
	{ id = "medkit", label = "Use medkit", default = "Four" },
	{ id = "mine", label = "Plant Grave Charge", default = "Five" },
	{ id = "inventory", label = "Inventory", default = "B" },
	{ id = "phone", label = "Tracker phone", default = "M" }, -- D-104
	{ id = "scoreboard", label = "Team scoreboard (hold)", default = "Tab" },
	{ id = "peekLeft", label = "Peek left", default = "Q" },
	{ id = "peekRight", label = "Peek right", default = "E" },
	{ id = "sightSwap", label = "Switch sight", default = "N" }, -- D-122 Ironwork / Flip Glass
	{ id = "thirdPerson", label = "Third person view", default = "K" }, -- D-138
	{ id = "ping", label = "Ping (hold = help)", default = "J" }, -- 2026-12-07 ping to mark
}

-- Keys a player may bind. Anything else (mouse, W A S D, Space, Escape, F, 1 / 2 weapon slots, F7 debug) is refused.
local ALLOWED_LIST = {
	"B",
	"C",
	"E",
	"G",
	"H",
	"I",
	"J",
	"K",
	"L",
	"M",
	"N",
	"O",
	"P",
	"Q",
	"R",
	"T",
	"U",
	"V",
	"X",
	"Y",
	"Z",
	"Three",
	"Four",
	"Five",
	"Six",
	"Seven",
	"Eight",
	"Nine",
	"Zero",
	"LeftShift",
	"RightShift",
	"LeftControl",
	"RightControl",
	"LeftAlt",
	"RightAlt",
	"Tab",
	"CapsLock",
	"Backquote",
	"Minus",
	"Equals",
	"LeftBracket",
	"RightBracket",
	"Semicolon",
	"Quote",
	"Comma",
	"Period",
	"Slash",
}
local ALLOWED: { [string]: boolean } = {}
for _, k in ALLOWED_LIST do
	ALLOWED[k] = true
end

local byId: { [string]: Action } = {}
for _, a in ACTIONS do
	byId[a.id] = a
end

local KeybindConfig = {
	ACTIONS = ACTIONS,
	ALLOWED = ALLOWED,
}

function KeybindConfig.defaults(): { [string]: string }
	local out: { [string]: string } = {}
	for _, a in ACTIONS do
		out[a.id] = a.default
	end
	return out
end

function KeybindConfig.isAllowed(keyName: any): boolean
	return type(keyName) == "string" and ALLOWED[keyName] == true
end

-- Any value -> a complete binding table. Unknown actions are dropped, bad keys fall back to the default.
function KeybindConfig.normalize(raw: any): { [string]: string }
	local out = KeybindConfig.defaults()
	if type(raw) ~= "table" then
		return out
	end
	for _, a in ACTIONS do
		local ok, v = pcall(function()
			return raw[a.id]
		end)
		if ok and KeybindConfig.isAllowed(v) then
			out[a.id] = v
		end
	end
	return out
end

-- Assign `keyName` to `actionId`. If another action already uses that key, it gets this action's old key (swap),
-- so two actions never share a key. Returns the new table (input untouched) or nil when the request is invalid.
function KeybindConfig.assign(binds: { [string]: string }, actionId: string, keyName: string): { [string]: string }?
	if byId[actionId] == nil or not KeybindConfig.isAllowed(keyName) then
		return nil
	end
	local out = table.clone(binds)
	local old = out[actionId]
	for id, k in out do
		if k == keyName and id ~= actionId then
			out[id] = old
		end
	end
	out[actionId] = keyName
	return out
end

-- Short label for a key name, for buttons and HUD hints.
function KeybindConfig.keyLabel(keyName: string): string
	local short: { [string]: string } = {
		Three = "3",
		Four = "4",
		Five = "5",
		Six = "6",
		Seven = "7",
		Eight = "8",
		Nine = "9",
		Zero = "0",
		LeftShift = "L-Shift",
		RightShift = "R-Shift",
		LeftControl = "L-Ctrl",
		RightControl = "R-Ctrl",
		LeftAlt = "L-Alt",
		RightAlt = "R-Alt",
		CapsLock = "Caps",
		Backquote = "`",
		Minus = "-",
		Equals = "=",
		LeftBracket = "[",
		RightBracket = "]",
		Semicolon = ";",
		Quote = "'",
		Comma = ",",
		Period = ".",
		Slash = "/",
	}
	return short[keyName] or keyName
end

function KeybindConfig.get(actionId: string): Action?
	return byId[actionId]
end

for _, a in ACTIONS do
	table.freeze(a)
end
table.freeze(ACTIONS)
table.freeze(ALLOWED)

return KeybindConfig
