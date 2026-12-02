--!strict
-- Offline map check (D-030): runs the server's MarkerSchema on a Rojo map folder WITHOUT Studio.
-- Usage (repo root):  lune run tests/tools/validate_map.luau maps/chernobyl/map
-- Reads every *.model.json / init.meta.json under <map>/Markers (and the map root), finds tagged instances, rebuilds the
-- same RawMarker tables MapMarkers.describe makes, and prints MarkerSchema errors. Exit code 1 on errors.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Config = require("../../implementation/shared/Config")
local MarkerSchema = require("../../implementation/shared/MarkerSchema")

local mapDir = process.args[1] or error("usage: lune run tests/tools/validate_map.luau <map folder>")

local markers: { any } = {}

local function classMap(children: { any }?): { [string]: string }
	local out: { [string]: string } = {}
	for _, c in children or {} do
		out[c.name] = c.className or "Folder"
	end
	return out
end

local function visit(node: any, name: string, children: { any }?)
	local props = node.properties or {}
	local tags = props.Tags or {}
	for _, tag in tags do
		local raw: any = {
			tag = tag,
			name = name,
			className = node.className or "Folder",
			attributes = node.attributes or {},
		}
		if raw.className == "Part" then
			raw.isBlock = props.Shape == nil or props.Shape == "Block"
		end
		if tag == "Barricade" then
			raw.children = classMap(children)
			local target = (node.attributes or {}).Rojo_Target_PrimaryPart
			for _, c in children or {} do
				if c.id ~= nil and c.id == target then
					raw.frameChildren = classMap(c.children)
				end
			end
		end
		table.insert(markers, raw)
	end
	for _, c in node.children or {} do
		visit(c, c.name or "?", c.children)
	end
end

-- A directory with init.meta.json is one instance whose children are the other files in it.
local function readDir(path: string, name: string)
	local entries = fs.readDir(path)
	local meta: any = nil
	local children: { any } = {}
	for _, entry in entries do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			readDir(full, entry)
		elseif entry == "init.meta.json" then
			meta = serde.decode("json", fs.readFile(full))
		elseif string.sub(entry, -11) == ".model.json" then
			local node = serde.decode("json", fs.readFile(full))
			node.name = string.sub(entry, 1, -12)
			table.insert(children, node)
		end
	end
	if meta then
		meta.children = children
		visit(meta, name, children)
	else
		for _, c in children do
			visit(c, c.name, c.children)
		end
	end
end

readDir(mapDir, "Map")
local result = MarkerSchema.validate(markers, Config :: any)
local counts: { [string]: number } = {}
for _, m in markers do
	counts[m.tag] = (counts[m.tag] or 0) + 1
end
for tag, n in counts do
	print(string.format("  %-13s %d", tag, n))
end
if result.ok then
	print("OK: " .. mapDir .. " passes MarkerSchema")
else
	for _, e in result.errors do
		print("ERROR: " .. e)
	end
	process.exit(1)
end
