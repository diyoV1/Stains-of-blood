--!strict
-- Signal: minimal synchronous event (no external libraries, no Roblox APIs, so it runs under Lune).
-- Handlers run in connection order on the firing thread, over a snapshot of the connection list, so
-- connecting/disconnecting inside a handler is safe. A handler that errors is reported with warn() and does
-- not stop the other handlers or the caller. Handlers must not yield (use task.spawn inside if needed).
--
-- Usage:
--   local died = Signal.new()
--   local conn = died.connect(function(id, source, position) ... end)
--   died.fire(7, nil, Vector3.zero)
--   conn.disconnect()

export type Connection = {
	disconnect: () -> (),
	isConnected: () -> boolean,
}

export type Signal = {
	connect: (handler: (...any) -> ()) -> Connection,
	fire: (...any) -> (),
	disconnectAll: () -> (),
	connectionCount: () -> number,
}

local Signal = {}

type Entry = { handler: (...any) -> (), connected: boolean }

function Signal.new(): Signal
	local entries: { Entry } = {}

	local function remove(entry: Entry)
		entry.connected = false
		local index = table.find(entries, entry)
		if index then
			table.remove(entries, index)
		end
	end

	local function connect(handler: (...any) -> ()): Connection
		if type(handler) ~= "function" then
			error("Signal.connect: handler must be a function", 2)
		end
		local entry: Entry = { handler = handler, connected = true }
		table.insert(entries, entry)
		return table.freeze({
			disconnect = function()
				if entry.connected then
					remove(entry)
				end
			end,
			isConnected = function(): boolean
				return entry.connected
			end,
		})
	end

	local function fire(...: any)
		local snapshot = table.clone(entries)
		for _, entry in snapshot do
			if entry.connected then
				local ok, err = pcall(entry.handler, ...)
				if not ok then
					warn("[Signal] handler error: " .. tostring(err))
				end
			end
		end
	end

	local function disconnectAll()
		for _, entry in entries do
			entry.connected = false
		end
		table.clear(entries)
	end

	return table.freeze({
		connect = connect,
		fire = fire,
		disconnectAll = disconnectAll,
		connectionCount = function(): number
			return #entries
		end,
	})
end

return table.freeze(Signal)
