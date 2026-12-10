--!strict
-- SafeStore (D-129): the one safe way to load and save a player's data. Used by every service that keeps player data.
--   * A FAILED LOAD NEVER LEADS TO A SAVE: load returns nil and the caller keeps no handle, so a fresh empty profile can
--     never be written over the real one (https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing).
--   * ONE SERVER AT A TIME: load writes a lock (in the key's metadata, the value itself is unchanged) and save only
--     writes while the lock is still ours. Moving from the lobby to a match therefore waits until the old server has
--     finished saving instead of reading old data. A lock whose server crashed is taken over after LOCK_TRIES.
-- Pure: the store, the wait function and the token come from the caller (Lune: SafeStore.spec).

export type Handle = { store: any, key: string, userId: number, token: string, lost: boolean, released: boolean }

local SafeStore = {
	LOAD_TRIES = 4, -- tries when the DataStore errors
	LOCK_TRIES = 6, -- tries while another server still holds the data, then it is taken over
	SAVE_TRIES = 3,
	WAIT = 2, -- s between tries
	LOCK = "lock", -- metadata field
	pending = 0, -- saves under way right now (flush waits for them)
	ATTRIBUTE = "SaveOff", -- Player attribute: true when this session cannot be saved
}

-- Returns (handle, value, nil), or (nil, nil, problem). A key never written before gives the value {}.
function SafeStore.load(
	store: any,
	key: string,
	userId: number,
	token: string,
	wait: (number) -> any
): (Handle?, any, string?)
	local errors, busy = 0, 0
	while true do
		local locked = false
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old: any, info: any)
				local meta = (info and info:GetMetadata()) or {}
				local holder = meta[SafeStore.LOCK]
				if holder ~= nil and holder ~= token and busy < SafeStore.LOCK_TRIES then
					locked = true
					return nil -- cancels the write
				end
				locked = false
				local new = table.clone(meta)
				new[SafeStore.LOCK] = token
				return if old == nil then {} else old, { userId }, new
			end)
		end)
		if ok and not locked then
			return {
				store = store,
				key = key,
				userId = userId,
				token = token,
				lost = false,
				released = false,
			},
				result,
				nil
		elseif ok then
			busy += 1
		else
			errors += 1
			if errors >= SafeStore.LOAD_TRIES then
				return nil, nil, tostring(result)
			end
		end
		wait(SafeStore.WAIT)
	end
end

-- Writes `value` (nil = keep what is stored). release = the player is leaving: the lock is given up too.
-- False + problem when it was not written. handle.lost = another server owns the data now; nothing more is written.
local function write(handle: Handle, value: any, release: boolean, wait: (number) -> any): (boolean, string?)
	if handle.lost then
		return false, "another server has this player's data"
	elseif handle.released then
		return false, "already released"
	end
	if release then
		handle.released = true
	end
	local problem: string? = nil
	for attempt = 1, SafeStore.SAVE_TRIES do
		local mine = false
		local ok, result = pcall(function()
			return handle.store:UpdateAsync(handle.key, function(old: any, info: any)
				local meta = (info and info:GetMetadata()) or {}
				mine = meta[SafeStore.LOCK] == handle.token
				if not mine then
					return nil
				end
				local new = table.clone(meta)
				if release then
					new[SafeStore.LOCK] = nil
				end
				return if value == nil then old else value, { handle.userId }, new
			end)
		end)
		if ok then
			if mine then
				return true, nil
			end
			handle.lost = true
			return false, "another server has this player's data"
		end
		problem = tostring(result)
		if attempt < SafeStore.SAVE_TRIES then
			wait(SafeStore.WAIT)
		end
	end
	return false, problem
end

function SafeStore.save(handle: Handle, value: any, release: boolean, wait: (number) -> any): (boolean, string?)
	SafeStore.pending += 1
	local ok, done, problem = pcall(write, handle, value, release, wait)
	SafeStore.pending -= 1
	if not ok then
		return false, tostring(done)
	end
	return done, problem
end

-- Shutdown (game:BindToClose): waits until every save has finished, at most `limit` s.
function SafeStore.flush(wait: (number) -> any, limit: number)
	local left = limit
	while SafeStore.pending > 0 and left > 0 do
		wait(0.2)
		left -= 0.2
	end
end

return SafeStore
