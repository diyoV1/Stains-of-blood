--!strict
-- SettingsSync (D-049): loads the player's saved settings from SettingsService on join and sends every change back
-- (debounced). If the player changes something before the saved copy arrives, the local change wins and is saved.
-- Without the server remotes (e.g. a menu-only place) settings simply stay local.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MenuState = require(script.Parent:WaitForChild("MenuState"))

local SettingsSync = {}

local SEND_DELAY = 1.5 -- s after the last change before sending — [ROBLOX]
local REMOTE_WAIT = 15

local started = false

function SettingsSync.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("SettingsRemotes", REMOTE_WAIT)
		local get = folder and folder:WaitForChild("GetSettings", 5)
		local put = folder and folder:WaitForChild("SaveSettings", 5)
		if get == nil or put == nil or not get:IsA("RemoteFunction") or not put:IsA("RemoteEvent") then
			return
		end

		local loading = true
		local changedWhileLoading = false
		local pendingId = 0
		MenuState.changed.connect(function()
			if loading then
				changedWhileLoading = true
				return
			end
			pendingId += 1
			local id = pendingId
			task.delay(SEND_DELAY, function()
				if id == pendingId then
					put:FireServer(MenuState.get())
				end
			end)
		end)

		local ok, saved = pcall(function()
			return get:InvokeServer()
		end)
		if ok and type(saved) == "table" and not changedWhileLoading then
			MenuState.load(saved) -- fires `changed` while loading = true: not sent back
		end
		loading = false
		if changedWhileLoading then
			put:FireServer(MenuState.get())
		end
	end)
end

return SettingsSync
