--!strict
-- KeyBind (client, 2026-12-05): binds a ContextActionService action to the player's chosen key for a rebindable action
-- (KeybindConfig / MenuState.keys) plus fixed gamepad buttons, and re-binds it when the player changes the key in
-- SETTINGS > KEY BINDS. Also gives the current key name for HUD hints.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KeybindConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("KeybindConfig"))
local MenuState = require(script.Parent:WaitForChild("MenuState"))

local KeyBind = {}

type Handler = (string, Enum.UserInputState, InputObject) -> Enum.ContextActionResult?

-- extraKeys: other inputs always bound with it (gamepad buttons, a fixed second key). priority: nil = BindAction.
-- onRebound: called after every (re)bind, e.g. to restore SetTitle / SetPosition of a touch button.
function KeyBind.bind(
	casName: string,
	actionId: string,
	handler: Handler,
	createTouch: boolean,
	extraKeys: { any },
	priority: number?,
	onRebound: (() -> ())?
)
	local bound: Enum.KeyCode? = nil
	local function apply()
		local key = MenuState.key(actionId)
		if key == bound then
			return
		end
		bound = key
		ContextActionService:UnbindAction(casName)
		local inputs: { any } = { key }
		for _, k in extraKeys do
			if k ~= key then
				table.insert(inputs, k)
			end
		end
		if priority then
			ContextActionService:BindActionAtPriority(
				casName,
				handler :: any,
				createTouch,
				priority,
				table.unpack(inputs)
			)
		else
			ContextActionService:BindAction(casName, handler :: any, createTouch, table.unpack(inputs))
		end
		if onRebound then
			onRebound()
		end
	end
	apply()
	MenuState.changed.connect(apply)
end

-- Current Enum.KeyCode of an action.
function KeyBind.key(actionId: string): Enum.KeyCode
	return MenuState.key(actionId)
end

-- Short text for the action's key, e.g. "H", "3", "L-Shift".
function KeyBind.label(actionId: string): string
	return KeybindConfig.keyLabel(MenuState.key(actionId).Name)
end

-- Calls fn() now and whenever the bindings change (for HUD hint text).
function KeyBind.onChanged(fn: () -> ())
	fn()
	MenuState.changed.connect(fn)
end

return KeyBind
