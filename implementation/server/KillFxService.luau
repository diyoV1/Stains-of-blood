--!strict
-- KillFxService (D-120, server): makes everyone's worn kill FX actually play. When a kill is credited to a player
-- (a zombie in DamageService, a player in DeathmatchService) and that player wears a kill FX (Cos_killfx, published
-- by CosmeticsService) other than Plain, it fires one RemoteEvent to every client:
--   CosmeticsRemotes.KillFx (itemId: string, position: Vector3, headshot: boolean)
-- Clients draw it (client Cosmetics/KillFx). Server sends results only; clients send nothing here.
-- Rate cap: RATE_PER_SECOND per killer (explosive multi-kills never flood the network).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticsConfig"))

local KillFxService = {}

local RATE_PER_SECOND = 8

local remote: RemoteEvent? = nil
local window: { [Player]: { at: number, n: number } } = {}

local function getRemote(): RemoteEvent
	if remote and remote.Parent then
		return remote
	end
	local folder = ReplicatedStorage:FindFirstChild(C.REMOTES_FOLDER)
	if folder == nil then
		local f = Instance.new("Folder")
		f.Name = C.REMOTES_FOLDER
		f.Parent = ReplicatedStorage
		folder = f
	end
	local r = (folder :: Instance):FindFirstChild("KillFx")
	if r == nil or not r:IsA("RemoteEvent") then
		local n = Instance.new("RemoteEvent")
		n.Name = "KillFx"
		n.Parent = folder
		r = n
	end
	remote = r :: RemoteEvent
	return r :: RemoteEvent
end

-- A kill by `killer` at `position`. Safe to call with anything; ignores non-players and Plain.
function KillFxService.play(killer: any, position: any, headshot: boolean?)
	if typeof(killer) ~= "Instance" or not killer:IsA("Player") or killer.Parent == nil then
		return
	end
	if typeof(position) ~= "Vector3" then
		return
	end
	local id = killer:GetAttribute(C.ATTRIBUTE_PREFIX .. "killfx")
	local item = C.logic.get(id)
	if item == nil or item.kind ~= "killfx" or item.style == nil then
		return
	end
	local now = os.clock()
	local w = window[killer]
	if w == nil or now - w.at >= 1 then
		w = { at = now, n = 0 }
		window[killer] = w
	end
	local slot = w :: { at: number, n: number }
	if slot.n >= RATE_PER_SECOND then
		return
	end
	slot.n += 1
	getRemote():FireAllClients(item.id, position, headshot == true)
end

-- DamageService.ZombieDamaged handler.
function KillFxService.onZombieDamaged(info: any)
	if info.killed then
		KillFxService.play(info.attacker, info.position, info.hitLocation == "head")
	end
end

function KillFxService.init()
	getRemote()
	Players.PlayerRemoving:Connect(function(p: Player)
		window[p] = nil
	end)
end

function KillFxService.start() end

return KillFxService
